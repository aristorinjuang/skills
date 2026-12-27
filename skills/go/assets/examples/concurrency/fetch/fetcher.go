package fetch

import (
	"context"
	"fmt"
	"io"
	"net/http"
)

const maxBodyBytes = 1 << 20

// Doer performs an HTTP request. Declared here, where it is consumed;
// *http.Client satisfies it, and tests substitute a fake.
type Doer interface {
	Do(req *http.Request) (*http.Response, error)
}

// Fetcher fetches many URLs concurrently through one shared Doer.
// *http.Client is safe for concurrent use and pools connections — one
// client, never one per goroutine.
type Fetcher struct {
	doer Doer
	pool *Pool[string, Page]
}

var _ Doer = (*http.Client)(nil)

// fetchOne fetches a single URL with its body capped at maxBodyBytes.
func (f *Fetcher) fetchOne(ctx context.Context, url string) (Page, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return Page{}, fmt.Errorf("fetch %s: %w", url, err)
	}

	resp, err := f.doer.Do(req)
	if err != nil {
		return Page{}, fmt.Errorf("fetch %s: %w", url, err)
	}
	defer func() { _ = resp.Body.Close() }()

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return Page{}, fmt.Errorf("%w: %s", ErrUnexpectedStatus, resp.Status)
	}

	body, err := io.ReadAll(io.LimitReader(resp.Body, maxBodyBytes+1))
	if err != nil {
		return Page{}, fmt.Errorf("fetch %s: %w", url, err)
	}
	if len(body) > maxBodyBytes {
		return Page{}, ErrBodyTooLarge
	}
	return Page{URL: url, Body: body}, nil
}

// Fetch retrieves every URL concurrently (bounded by the pool limit),
// in input order. On any failure the remaining fetches are cancelled
// and the first error is returned.
func (f *Fetcher) Fetch(ctx context.Context, urls []string) ([]Page, error) {
	return f.pool.Run(ctx, urls, f.fetchOne)
}

// NewFetcher creates a Fetcher using doer with at most limit concurrent
// requests. Both arguments are required.
func NewFetcher(doer Doer, limit int) (*Fetcher, error) {
	if doer == nil {
		return nil, ErrMissingDoer
	}
	pool, err := NewPool[string, Page](limit)
	if err != nil {
		return nil, err
	}
	return &Fetcher{doer: doer, pool: pool}, nil
}
