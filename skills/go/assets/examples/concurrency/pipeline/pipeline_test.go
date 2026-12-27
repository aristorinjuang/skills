package pipeline_test

import (
	"context"
	"errors"
	"runtime"
	"strings"
	"testing"
	"testing/synctest"
	"time"

	"example.com/concurrency/pipeline"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

// errBoom is the transform failure used below.
var errBoom = errors.New("boom")

func rangeJobs(n int) []int {
	jobs := make([]int, n)
	for i := range jobs {
		jobs[i] = i + 1
	}
	return jobs
}

func TestPipeline_ProcessAll(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		pipe, err := pipeline.NewPipeline[int, int](3, func(ctx context.Context, input int) (int, error) {
			return input * 2, nil
		})
		require.NoError(t, err)

		results, err := pipe.Run(t.Context(), rangeJobs(20))

		require.NoError(t, err)
		// Completion order is unspecified: compare as a set.
		want := make([]int, 20)
		for i := range want {
			want[i] = (i + 1) * 2
		}
		assert.ElementsMatch(t, want, results)
	})
}

func TestPipeline_TransformErrorStopsEarly(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		var processed []int
		pipe, err := pipeline.NewPipeline[int, int](1, func(ctx context.Context, input int) (int, error) {
			processed = append(processed, input)
			if input == 3 {
				return 0, errBoom
			}
			return input, nil
		})
		require.NoError(t, err)

		results, err := pipe.Run(t.Context(), rangeJobs(10))

		assert.ErrorIs(t, err, errBoom)
		assert.Nil(t, results)
		assert.Equal(t, []int{1, 2, 3}, processed, "one worker: nothing after the failure may run")
	})
}

func TestPipeline_PreCancelledContext(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		pipe, err := pipeline.NewPipeline[int, int](2, func(ctx context.Context, input int) (int, error) {
			return input, nil
		})
		require.NoError(t, err)

		ctx, cancel := context.WithCancel(t.Context())
		cancel()

		results, err := pipe.Run(ctx, rangeJobs(5))
		assert.ErrorIs(t, err, context.Canceled)
		assert.Nil(t, results)
	})
}

// pipelineGoroutines counts goroutines whose stack mentions this
// package. Raw NumGoroutine counts are unusable here: runtime GC workers
// legitimately appear once allocation starts. Counting by stack frame
// is the technique goleak automates for whole suites.
func pipelineGoroutines() int {
	buf := make([]byte, 1<<20)
	n := runtime.Stack(buf, true)
	return strings.Count(string(buf[:n]), "example.com/concurrency/pipeline.")
}

// TestPipeline_NoGoroutineLeak runs outside a bubble (no sleeps involved,
// so no fake time needed) and polls until no pipeline goroutine remains.
func TestPipeline_NoGoroutineLeak(t *testing.T) {
	pipe, err := pipeline.NewPipeline[int, int](4, func(ctx context.Context, input int) (int, error) {
		return input * 2, nil
	})
	require.NoError(t, err)

	_, err = pipe.Run(t.Context(), rangeJobs(100))
	require.NoError(t, err)

	require.Eventually(t, func() bool {
		return pipelineGoroutines() == 0
	}, 2*time.Second, 5*time.Millisecond, "pipeline goroutines must all exit after Run")
}

func TestNewPipeline_Validation(t *testing.T) {
	tests := []struct {
		name      string
		workers   int
		transform func(ctx context.Context, input int) (int, error)
		wantErr   error
	}{
		{
			name:    "error - zero workers",
			workers: 0,
			transform: func(ctx context.Context, input int) (int, error) {
				return input, nil
			},
			wantErr: pipeline.ErrInvalidWorkers,
		},
		{
			name:    "error - missing transform",
			workers: 1,
			wantErr: pipeline.ErrMissingTransform,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			pipe, err := pipeline.NewPipeline(tt.workers, tt.transform)
			assert.ErrorIs(t, err, tt.wantErr)
			assert.Nil(t, pipe)
		})
	}
}
