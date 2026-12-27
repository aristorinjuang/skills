# Concurrency — worked examples

The objects `references/concurrency.md` describes, as runnable code.
One file per object; dependencies pinned in `go.mod`; built test-first
(failing test, then the minimum code to pass it).

```bash
go run ./cmd/fetch     # bounded fan-out over example.com (needs network)
go test ./...
go test -race ./...    # always for concurrency work
```

| Package | Object | Rule it demonstrates |
|---|---|---|
| `fetch/` | `Pool` — `errgroup.WithContext` + `SetLimit`, results by index | concurrency is **bounded**; first error cancels the rest |
| `fetch/` | `Fetcher` — shared `*http.Client`, context-aware requests, capped bodies | one client, pooled connections; bodies always closed |
| `state/` | `Counter` (`atomic.Int64`), `Cache` (`RWMutex` + `singleflight`) | confine state or guard it; concurrent misses load **once** |
| `pipeline/` | `Pipeline` — sender closes, workers `select` on `ctx.Done()`, `wg.Go` lifecycle | every goroutine has an owner, an exit condition, and a waiter |
