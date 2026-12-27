package state_test

import (
	"context"
	"errors"
	"sync"
	"testing"
	"testing/synctest"
	"time"

	"example.com/concurrency/state"
	"example.com/concurrency/state/mocks"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/mock"
	"github.com/stretchr/testify/require"
)

// errLoad is the loader failure.
var errLoad = errors.New("load failed")

func TestCache_GetDeduplicatesLoads(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		loader := mocks.NewMockLoader(t)
		loader.EXPECT().
			Load(mock.Anything, "shared").
			Run(func(_ context.Context, _ string) {
				time.Sleep(time.Second) // fake clock: one shared slow load
			}).
			Return("value:shared", nil)

		cache, err := state.NewCache(loader)
		require.NoError(t, err)

		const callers = 50
		results := make([]string, callers)
		errs := make([]error, callers)

		var wg sync.WaitGroup
		for i := range callers {
			wg.Go(func() {
				results[i], errs[i] = cache.Get(t.Context(), "shared")
			})
		}
		wg.Wait()

		// The single EXPECT above is verified on cleanup: exactly one
		// load served all 50 concurrent misses.
		for i := range callers {
			assert.NoError(t, errs[i])
			assert.Equal(t, "value:shared", results[i])
		}
		assert.Equal(t, 1, cache.Len())
	})
}

func TestCache_GetLoadErrorIsNotCached(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		loader := mocks.NewMockLoader(t)
		loader.EXPECT().Load(mock.Anything, "k").Return("", errLoad).Once()
		loader.EXPECT().Load(mock.Anything, "k").Return("recovered", nil)

		cache, err := state.NewCache(loader)
		require.NoError(t, err)

		_, err = cache.Get(t.Context(), "k")
		assert.ErrorIs(t, err, errLoad)
		assert.Equal(t, 0, cache.Len(), "a failed load must not be cached")

		value, err := cache.Get(t.Context(), "k")
		require.NoError(t, err)
		assert.Equal(t, "recovered", value)
	})
}

func TestCache_SetShortCircuitsLoader(t *testing.T) {
	tests := []struct {
		name    string
		key     string
		value   string
		wantErr error
	}{
		{
			name:  "success - set then get without loading",
			key:   "k",
			value: "preset",
		},
		{
			name:    "error - empty key rejected",
			key:     "",
			value:   "preset",
			wantErr: state.ErrEmptyKey,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			loader := mocks.NewMockLoader(t)
			cache, err := state.NewCache(loader)
			require.NoError(t, err)

			err = cache.Set(tt.key, tt.value)
			if tt.wantErr != nil {
				assert.ErrorIs(t, err, tt.wantErr)
				return
			}
			require.NoError(t, err)

			value, err := cache.Get(t.Context(), tt.key)
			require.NoError(t, err)
			assert.Equal(t, tt.value, value)
			loader.AssertNumberOfCalls(t, "Load", 0)
		})
	}
}

func TestCache_GetEmptyKey(t *testing.T) {
	cache, err := state.NewCache(mocks.NewMockLoader(t))
	require.NoError(t, err)

	_, err = cache.Get(t.Context(), "")
	assert.ErrorIs(t, err, state.ErrEmptyKey)
}

func TestNewCache_MissingLoader(t *testing.T) {
	cache, err := state.NewCache(nil)
	assert.ErrorIs(t, err, state.ErrMissingLoader)
	assert.Nil(t, cache)
}
