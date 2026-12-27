package pipeline

import (
	"context"
	"sync"
)

// Pipeline transforms a slice of inputs with a fixed worker pool.
// Completion order is unspecified: results come back in whatever order
// the workers finish. Use fetch.Pool instead when input order matters.
type Pipeline[I, O any] struct {
	workers   int
	transform func(ctx context.Context, input I) (O, error)
}

// produce feeds jobs into in and owns closing it: the sender closes.
func (p *Pipeline[I, O]) produce(ctx context.Context, jobs []I, in chan<- I) {
	defer close(in)
	for _, job := range jobs {
		select {
		case in <- job:
		case <-ctx.Done():
			return
		}
	}
}

// work transforms inputs until in is closed or ctx ends. The first
// error is reported (buffered, non-blocking) and cancels the run.
func (p *Pipeline[I, O]) work(ctx context.Context, cancel context.CancelFunc, in <-chan I, out chan<- O, errs chan<- error) {
	for job := range in {
		value, err := p.transform(ctx, job)
		if err != nil {
			select {
			case errs <- err:
			default:
			}
			cancel()
			return
		}
		select {
		case out <- value:
		case <-ctx.Done():
			return
		}
	}
}

// Run transforms every job and collects the results. On the first
// transform error — or when ctx ends — the run's context is cancelled,
// every goroutine exits, and the first error is returned with no results.
func (p *Pipeline[I, O]) Run(ctx context.Context, jobs []I) ([]O, error) {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()

	in := make(chan I)
	out := make(chan O)
	errs := make(chan error, 1)

	var wg sync.WaitGroup
	wg.Go(func() { p.produce(ctx, jobs, in) })

	var workers sync.WaitGroup
	for range p.workers {
		workers.Go(func() { p.work(ctx, cancel, in, out, errs) })
	}
	wg.Go(func() {
		workers.Wait()
		close(out)
	})

	results := make([]O, 0, len(jobs))
	for value := range out {
		results = append(results, value)
	}
	wg.Wait()

	select {
	case err := <-errs:
		return nil, err
	default:
	}
	if err := ctx.Err(); err != nil {
		// A transform error was already returned above via errs; what
		// remains is the caller's own cancellation.
		return nil, err
	}
	return results, nil
}

// NewPipeline creates a Pipeline with the given worker count and
// transform. Both are required; the worker count must be at least 1.
func NewPipeline[I, O any](workers int, transform func(ctx context.Context, input I) (O, error)) (*Pipeline[I, O], error) {
	if workers < 1 {
		return nil, ErrInvalidWorkers
	}
	if transform == nil {
		return nil, ErrMissingTransform
	}
	return &Pipeline[I, O]{workers: workers, transform: transform}, nil
}
