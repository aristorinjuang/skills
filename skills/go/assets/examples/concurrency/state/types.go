package state

import "errors"

var (
	// ErrEmptyKey is returned when an empty cache key is used.
	ErrEmptyKey = errors.New("cache key must not be empty")
	// ErrMissingLoader is returned when a Cache is created without a Loader.
	ErrMissingLoader = errors.New("cache requires a Loader")
)
