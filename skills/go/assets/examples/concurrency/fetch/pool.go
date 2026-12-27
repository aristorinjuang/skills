package fetch

import (
	"context"

	"golang.org/x/sync/errgroup"
)

// Pool runs jobs with bounded concurrency. It is safe for concurrent use:
// Run may be called from several goroutines, each bounded by the limit.
type Pool[J, R any] struct {
	limit int
}

// Run applies fn to every job with at most limit concurrent calls,
// preserving job order in the results. The first error cancels ctx for
// the remaining jobs and is returned; results are nil on any error.
func (p *Pool[J, R]) Run(ctx context.Context, jobs []J, fn func(ctx context.Context, job J) (R, error)) ([]R, error) {
	if p.limit < 1 {
		return nil, ErrInvalidLimit
	}

	results := make([]R, len(jobs))

	g, ctx := errgroup.WithContext(ctx)
	g.SetLimit(p.limit)
	for i, job := range jobs {
		g.Go(func() error {
			value, err := fn(ctx, job)
			if err != nil {
				return err
			}
			results[i] = value
			return nil
		})
	}
	if err := g.Wait(); err != nil {
		return nil, err
	}
	return results, nil
}

// NewPool creates a Pool allowing at most limit concurrent jobs.
func NewPool[J, R any](limit int) (*Pool[J, R], error) {
	if limit < 1 {
		return nil, ErrInvalidLimit
	}
	return &Pool[J, R]{limit: limit}, nil
}
