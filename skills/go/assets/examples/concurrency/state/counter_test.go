package state_test

import (
	"sync"
	"testing"
	"testing/synctest"

	"example.com/concurrency/state"

	"github.com/stretchr/testify/assert"
)

func TestCounter_ConcurrentIncrements(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		counter := state.NewCounter(0)

		var wg sync.WaitGroup
		for range 1000 {
			wg.Go(counter.Increment)
		}
		wg.Wait()

		assert.Equal(t, int64(1000), counter.Value(), "every increment must land exactly once")
	})
}

func TestCounter_Add(t *testing.T) {
	tests := []struct {
		name    string
		initial int64
		delta   int64
		want    int64
	}{
		{
			name:    "success - add positive",
			initial: 10,
			delta:   5,
			want:    15,
		},
		{
			name:    "success - add negative",
			initial: 10,
			delta:   -3,
			want:    7,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			counter := state.NewCounter(tt.initial)
			counter.Add(tt.delta)
			assert.Equal(t, tt.want, counter.Value())
		})
	}
}
