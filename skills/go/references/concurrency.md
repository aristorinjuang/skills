# Concurrency — bounded, cancellable, verified

Loaded whenever code touches goroutines, `sync`, channels, `select`, or
contexts. Concurrency is Go's signature feature and the area where
AI-generated code fails most subtly: a leaked goroutine or an unbounded
spawn passes ordinary tests and only shows up under load. The worked
example is `assets/examples/concurrency/` (`fetch/`, `state/`,
`pipeline/`); excerpts below match it.

## Lifetime and ownership

- **Every `go` statement has an owner** who can answer: when does it
  exit, and who waits for it? Use `sync.WaitGroup` — on Go 1.25+,
  `wg.Go(func() { … })` (Add/Done handled for you); before that, explicit
  `Add`/`Done`. Never fire-and-forget.
- **Waiting is deterministic.** Never `time.Sleep` to wait for work to
  finish — neither in production code nor in tests. Wait on the
  WaitGroup, the errgroup, the channel close, or the context.
- **Concurrency is always bounded.** One goroutine per item is a leak
  under load. Bound fan-out with `errgroup.SetLimit`, a semaphore
  channel, or a fixed worker pool (`assets/examples/concurrency/fetch.Pool`).
- **Cancellation flows through `ctx`.** `ctx context.Context` is the
  first parameter, named `ctx`; derivations use `WithTimeout`/
  `WithCancel` and **always** `defer cancel()`. Never store a context in
  a struct; never pass `context.Background()` below the top level (it
  belongs at edges: `main`, tests, adapters).
- **Request-scoped work stays scoped.** A handler's goroutines derive
  from `r.Context()`. Nothing request-scoped escapes into a background
  goroutine that outlives the request; detached work gets its own
  lifecycle (its own stop signal, its own waiter — ideally shutdown,
  see below).
- **Panics cross goroutine boundaries by crashing the process.** Only
  recover at the boundary of goroutines running plugin/user code, and
  convert the panic to an error there.

```go
// Bounded, cancellable fan-out: errgroup.WithContext + SetLimit.
g, ctx := errgroup.WithContext(ctx)
g.SetLimit(limit)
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
```

## Channels and shared state

- Prefer **confining** state to one goroutine (pipeline stages own their
  data) over locking it. When state must be shared: `sync.RWMutex` for
  read-mostly maps, `sync/atomic` types (`atomic.Int64`, `atomic.Bool`)
  for counters and flags, `sync.Map` only for disjoint write-once keys.
  State in the mutex comment: what it guards, and the lock discipline
  (always the same order; never call out to user code while holding it).
- Mutex-bearing structs are **never copied** — pointer receivers only
  (enforced by `go vet`'s `copylocks`).
- **Channels:** unbuffered by default; buffer only as a deliberate,
  sized decision (worker count, batch size). The **sender owns and
  closes** — never the receiver, never twice. Any send/receive that
  could block forever sits in a `select` with `<-ctx.Done()`. A `nil`
  channel disables a `select` case. Receivers `range` until close;
  they never count expected messages by hand.
- **Results:** write into a preallocated slice by index, or collect over
  a channel. Never append to a shared slice or write a shared map from
  goroutines — that is a race even when it "works".

```go
// Sender owns the close; every blocking op can abandon ship on ctx.
select {
case out <- value:
case <-ctx.Done():
	return
}
```

## I/O, timers, and shutdown

- **One shared `*http.Client`** (safe for concurrent use; it pools
  connections) with a `Timeout` set. Always `http.NewRequestWithContext`,
  always `defer resp.Body.Close()`, check `StatusCode`, cap bodies with
  `io.LimitReader` when sizes are untrusted.
- Timers: `time.NewTicker`/`NewTimer` with `Stop()`. Never `time.Tick`
  (it never stops) and avoid `time.After` inside loops (the timer lives
  until it fires).
- Servers shut down gracefully: `signal.NotifyContext` for `ctx`,
  `server.Shutdown(ctxWithTimeout)` to drain, and background workers
  that `select` on the same `ctx.Done()` and are waited for before exit.

## Use-case patterns (the example, object by object)

- **`fetch.Pool` / `Fetcher`** — fan-out where errors matter: bounded,
  order-preserving, first error cancels the rest (`fetch/pool.go`,
  `fetch/fetcher.go`). Plain `wg.Go` when no error needs collecting.
- **`state.Counter` / `state.Cache`** — shared state done right:
  atomics for counters; `RWMutex` + `singleflight` so 50 concurrent
  misses load exactly once (`state/cache.go`). Loading uses
  `context.WithoutCancel` so one caller's cancellation doesn't fail
  every waiter — and a caller that stops waiting still gets its own
  `ctx.Err()`.
- **`pipeline.Pipeline`** — streaming stages: producer owns the close,
  workers transform, a closer goroutine waits then closes results
  (`pipeline/pipeline.go`). Shut-down is a `ctx` cancel that every stage
  observes; the run's goroutines are all waited for before `Run` returns.

## Verification

Concurrency changes are verified differently from the rest of the ladder:

```bash
go test -race ./path/to/pkg/...     # mandatory when concurrency is touched
go test ./path/to/pkg/... -count=10 # flakes hide below count=1
```

- **`-race` is not optional** for concurrency code (the skill's ladder
  already says so); CI runs it on every push.
- **Deterministic time:** `testing/synctest` (Go 1.25+) puts the test in
  a bubble with a fake clock. `synctest.Test` + `synctest.Wait()` let
  you assert exact peaks, call counts, and orderings with no sleeps.
  Note its limits: mutex locks and network I/O are *not* durably
  blocking — fake the `Doer`, don't fake HTTP.
- **Leak checks:** poll until no goroutine of the package remains
  (stack-scan for your package's frames — raw `NumGoroutine` counts are
  polluted by runtime GC workers). For whole suites, use
  `go.uber.org/goleak`. Go 1.27 also ships the `goroutineleak` pprof
  profile for leaked-goroutine reports in production.
- **Benchmarks:** concurrency is structure, not speed. A `sync` change
  claiming performance needs `b.RunParallel` benchmarks and a benchstat
  verdict (`references/benchmarking.md`) — correctness first.

## Self-check before handing back

1. Every goroutine: owner, exit condition, waiter — name all three.
2. Bounded? What caps it at 10× today's input?
3. `ctx` first param, never stored, `cancel` deferred?
4. `-race` green a few runs in a row; leak assertion or `goleak` clean?
5. Any sleep-based waiting left? Replace with a real synchronization point.
