package pipeline

import "errors"

var (
	// ErrInvalidWorkers is returned when a Pipeline is created with
	// fewer than 1 worker.
	ErrInvalidWorkers = errors.New("pipeline workers must be at least 1")
	// ErrMissingTransform is returned when a Pipeline is created
	// without a transform function.
	ErrMissingTransform = errors.New("pipeline requires a transform function")
)
