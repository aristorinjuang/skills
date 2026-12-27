# Benchmarks — prove performance, don't assert it

Loaded for the **benchmarks** part of the tests entry point. A benchmark is a
regression guard for a hot or allocation-sensitive path, not decoration.
Write one when: a change claims a speedup, a path is known-hot (hashing,
parsing, serialization, query building), allocations matter (gc-heavy
services), or a future refactor must not silently regress. Don't benchmark
trivial getters or one-off setup code.

## Shape

Benchmarks live in `*_test.go` files in the `<pkg>_test` package (public API,
like tests). Follow this exemplar shape:

```go
// BenchmarkVerifyPassword benchmarks Argon2id password verification performance.
func BenchmarkVerifyPassword(b *testing.B) {
	password := "BenchmarkPassword123!"
	hash, _ := appauth.VerifyPasswordSetup(password) // setup, outside the loop

	b.ResetTimer()
	for b.Loop() {
		_ = appauth.VerifyPassword(hash, password)
	}
}
```

Rules:

- **Setup outside the loop.** Anything needed per iteration is built once,
  before the loop. `b.ResetTimer()` after expensive setup keeps setup out of
  the measurement (it also resets the reported timer baseline).
- **Keep the result alive.** Assign to `_` only for calls with no result; for
  pure functions, accumulate into a package-level sink or return value the
  compiler cannot prove unused — otherwise the compiler may optimize the
  work away and you benchmark nothing. (`for b.Loop()` bodies keep their
  values alive by design; `for i := 0; i < b.N; i++` bodies do not.)
- **`b.Loop()` is the modern form (Go 1.24+).** Gate it on the module's `go`
  directive: below 1.24 write `for i := 0; i < b.N; i++ { … }`. Never mix.
- **`b.ReportAllocs()`** when allocations are part of the claim (call it once,
  before the loop). Prefer `-benchmem` on the command line for one-offs.
- **Table benchmarks** for size-dependent work: `b.Run(name, …)` per input
  size/shape, `b.SetBytes(int64(n))` when throughput (MB/s) is the metric.
- **`b.RunParallel`** only when the question is concurrency scaling of a
  thread-safe path; it changes the measurement (contention included), so say
  so in the benchmark's comment.

## Running and comparing

```bash
go test ./path/to/pkg/ -run '^$' -bench 'BenchmarkVerifyPassword' -benchmem -count=6
go test ./path/to/pkg/ -run '^$' -bench . -benchmem -count=6 > new.txt
go test ./path/to/pkg/ -run '^$' -bench . -benchmem -count=6 > old.txt   # before the change
go run golang.org/x/perf/cmd/benchstat@<pinned-version> old.txt new.txt
```

- `-run '^$'` skips tests; `-count=6` gives benchstat enough samples to
  judge significance. Report `benchstat` output in the PR/change summary —
  “faster” without numbers is an assertion, not a result.
- The benchstat pin follows `references/tooling.md`: resolve the current
  pseudo-version once, record it, never float. Keep raw outputs out of git
  (or under an evidence folder) — they are machine-specific.
- Sanity-check the loop count is meaningful: if a benchmark runs in
  nanoseconds total, the harness may not have measured what you think.

## Profiling from a benchmark

```bash
go test ./... -run '^$' -bench BenchmarkX -cpuprofile cpu.out -memprofile mem.out
go tool pprof -top cpu.out
go tool pprof -alloc_space mem.out
```

Use profiles to find the hotspot *before* optimizing; a benchmark without a
profile that motivated the change is usually measuring the wrong thing.

## Pitfalls

- Work inside the loop that isn't the unit under test (setup, I/O, sleeps,
  formatting for logs) — move it out or subtract it explicitly.
- Benchmarking through mocks or real time/network — benchmark the pure core;
  keep integration timing out of it.
- Comparing runs across machines, commits, or `-count=1` noise — same
  machine, same flags, `-count≥6`, benchstat verdict.
- Leaving benchmarks that assert nothing and guard nothing: each benchmark
  should name, in its doc comment, the path and the property it protects
  (see the exemplar's one-liner above).
