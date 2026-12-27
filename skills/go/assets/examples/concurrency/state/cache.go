package state

import (
	"context"
	"sync"

	"golang.org/x/sync/singleflight"
)

// Loader loads a value on a cache miss. Declared here, where it is
// consumed; the loading implementation lives outside this package.
type Loader interface {
	Load(ctx context.Context, key string) (string, error)
}

// Cache is a goroutine-safe read-through cache. Concurrent misses on
// the same key are de-duplicated by singleflight: one load, many waiters.
type Cache struct {
	loader Loader

	mu     sync.RWMutex
	values map[string]string
	group  singleflight.Group
}

// getCached returns the cached value for key, if present.
func (c *Cache) getCached(key string) (string, bool) {
	c.mu.RLock()
	defer c.mu.RUnlock()
	value, ok := c.values[key]
	return value, ok
}

// Get returns the value for key: cached if present, loaded (once, even
// under concurrent misses) otherwise. A caller whose ctx is cancelled
// stops waiting; the load itself continues for the other waiters.
func (c *Cache) Get(ctx context.Context, key string) (string, error) {
	if key == "" {
		return "", ErrEmptyKey
	}

	if value, ok := c.getCached(key); ok {
		return value, nil
	}

	// DoChan + WithoutCancel: the load must not inherit the first
	// caller's cancellation, or every waiter would fail with it.
	ch := c.group.DoChan(key, func() (any, error) {
		if value, ok := c.getCached(key); ok {
			return value, nil
		}
		value, err := c.loader.Load(context.WithoutCancel(ctx), key)
		if err != nil {
			return nil, err
		}
		c.mu.Lock()
		c.values[key] = value
		c.mu.Unlock()
		return value, nil
	})

	select {
	case res := <-ch:
		if res.Err != nil {
			return "", res.Err
		}
		return res.Val.(string), nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}

// Set stores value under key, replacing any cached entry.
func (c *Cache) Set(key, value string) error {
	if key == "" {
		return ErrEmptyKey
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	c.values[key] = value
	return nil
}

// Len returns how many values are cached.
func (c *Cache) Len() int {
	c.mu.RLock()
	defer c.mu.RUnlock()
	return len(c.values)
}

// NewCache creates a Cache backed by loader, which must not be nil.
func NewCache(loader Loader) (*Cache, error) {
	if loader == nil {
		return nil, ErrMissingLoader
	}
	return &Cache{loader: loader, values: make(map[string]string)}, nil
}
