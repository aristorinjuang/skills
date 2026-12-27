package state

import "sync/atomic"

// Counter is a goroutine-safe counter. Its state is a single atomic, so
// no mutex and no lock ordering to get wrong.
type Counter struct {
	value atomic.Int64
}

// Increment adds 1 to the counter.
func (c *Counter) Increment() {
	c.value.Add(1)
}

// Add adds delta (which may be negative) to the counter.
func (c *Counter) Add(delta int64) {
	c.value.Add(delta)
}

// Value returns the current count.
func (c *Counter) Value() int64 {
	return c.value.Load()
}

// NewCounter creates a counter starting at initial.
func NewCounter(initial int64) *Counter {
	c := &Counter{}
	c.value.Store(initial)
	return c
}
