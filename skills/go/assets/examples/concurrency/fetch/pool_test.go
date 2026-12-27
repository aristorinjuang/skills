package fetch_test

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"testing/synctest"
	"time"

	"example.com/concurrency/fetch"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestPool_RunPreservesOrder(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		pool, err := fetch.NewPool[int, int](3)
		require.NoError(t, err)

		jobs := []int{1, 2, 3, 4, 5}
		results, err := pool.Run(t.Context(), jobs, func(ctx context.Context, job int) (int, error) {
			// Later jobs finish first; results must still be in job order.
			time.Sleep(time.Duration(6-job) * time.Second)
			return job * 10, nil
		})

		require.NoError(t, err)
		assert.Equal(t, []int{10, 20, 30, 40, 50}, results)
	})
}

func TestPool_RunRespectsLimit(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		pool, err := fetch.NewPool[int, int](2)
		require.NoError(t, err)

		var inFlight, peak atomic.Int64
		results, err := pool.Run(t.Context(), []int{1, 2, 3, 4, 5, 6, 7, 8, 9, 10}, func(ctx context.Context, job int) (int, error) {
			current := inFlight.Add(1)
			for {
				seen := peak.Load()
				if current <= seen || peak.CompareAndSwap(seen, current) {
					break
				}
			}
			time.Sleep(time.Second) // fake clock: advances only while blocked
			inFlight.Add(-1)
			return job, nil
		})

		require.NoError(t, err)
		assert.Len(t, results, 10)
		assert.Equal(t, int64(2), peak.Load(), "in-flight jobs must never exceed the limit")
	})
}

func TestPool_RunFirstErrorCancels(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		pool, err := fetch.NewPool[string, string](1)
		require.NoError(t, err)

		errBoom := errors.New("boom")
		var processed []string
		results, err := pool.Run(t.Context(), []string{"ok", "boom", "never"}, func(ctx context.Context, job string) (string, error) {
			if err := ctx.Err(); err != nil {
				return "", err
			}
			processed = append(processed, job)
			if job == "boom" {
				return "", errBoom
			}
			return job, nil
		})

		assert.ErrorIs(t, err, errBoom)
		assert.Nil(t, results)
		assert.Equal(t, []string{"ok", "boom"}, processed, "jobs after the failure must not run")
	})
}

func TestNewPool_RejectsInvalidLimit(t *testing.T) {
	pool, err := fetch.NewPool[int, int](0)
	assert.ErrorIs(t, err, fetch.ErrInvalidLimit)
	assert.Nil(t, pool)
}
