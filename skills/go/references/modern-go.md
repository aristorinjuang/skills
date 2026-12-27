# Modern Go — write the current form, gated by the `go` directive

Loaded for the **modernize / audit** entry point. The rule above all rules:
**never suggest a feature newer than the module's `go` directive.** Read it
from `go.mod` first (a `//go:build go1.X` constraint can raise a single file).
On Go 1.26+ toolchains, `go test` also runs the `stdversion` vet check, which
flags standard-library symbols too new for the file's language version — let
it catch you instead of discovering it in CI.

## How to apply

- **Go 1.26+:** `go fix ./...` is the modernizer suite (same analysis
  framework as `go vet`). Run it, review the diff like any other change, then
  run the tests. Newer releases add fixers (Go 1.27 added `atomictypes`,
  `embedlit`, `slicesbackward`, `unsafefuncs`, and renamed `waitgroup` to
  `waitgroupgo`); `go fix` only offers fixes valid for each file's language
  version.
- **Older toolchains:** the standalone command at its pinned version —
  `go run golang.org/x/tools/go/analysis/passes/modernize/cmd/modernize@v0.54.0 -test ./...`
  reports (non-zero exit = findings remain); add `-fix` to apply. The older
  gopls-internal path is deprecated; migrate pins when you touch them.
- **Editors:** gopls code actions mirror the same analyzers — but a fix is
  only “done” when `go fix`/CI agrees, not when the editor stops squiggling.
- Fixes must be behaviour-preserving. If a rewrite changes semantics, it is
  not a modernization — do it as a deliberate, tested change and say so.

## The rewrite table (minimum language/toolchain version)

| Older form | Modern form | Since |
|---|---|---|
| `interface{}` | `any` | 1.18 |
| `errors.New(fmt.Sprintf(...))`, stringly errors | sentinel `var ErrX` + `fmt.Errorf("…: %w", err)`; `errors.Join` for multi-error | 1.13 / 1.20 |
| manual min/max `if` blocks | `min` / `max` builtins | 1.21 |
| hand-rolled Contains / sort loops | `slices.Contains`, `slices.Sort`, `slices.SortFunc`, `slices.Sorted` | 1.21 |
| loop-built maps to copy/collect | `maps.Copy`, `maps.Keys`, `maps.Values` (+ `slices.Sorted(maps.Keys(m))`) | 1.21 |
| `for i := 0; i < n; i++` counting loop | `for i := range n` | 1.22 |
| loop variable capture surprises | per-iteration variables (semantics changed; rely on it, don't copy `i := i`) | 1.22 |
| `sort.Slice`/`sort.Strings` | `slices.SortFunc` / `slices.Sort` | 1.21 |
| `strings.Split(s, sep)` + loop over parts | `strings.SplitSeq` / `strings.FieldsSeq` (lazy) | 1.24 |
| `strings.HasPrefix` + `TrimPrefix` pair | `strings.CutPrefix` (and `CutSuffix`); `strings.Cut` for index+slicing | 1.18 / 1.20 |
| `s += part` in a loop | `strings.Builder` (`Grow` when the size is known) | timeless |
| `wg.Add(1); go func() { defer wg.Done(); … }()` | `wg.Go(func() { … })` | 1.25 |
| `time.Tick(...)` (leaks), `time.After` parked in a loop | `time.NewTicker` + `Stop()`; loop-scoped timer that is reset | timeless (timers are synchronous since 1.23) |
| sleep-based concurrent tests, goroutine-count guessing | `testing/synctest.Test` bubbles + `synctest.Wait()`; stack-scan leak assertions | 1.25 |
| hunting leaked goroutines by hand in production | `goroutineleak` pprof profile (`runtime/pprof`, `/debug/pprof/goroutineleak`) | 1.27 (experiment 1.26) |
| `os.Setenv` in tests | `t.Setenv` (auto-restores; not in `TestMain`/`t.Parallel`) | 1.17 |
| `for i := 0; i < b.N; i++` in benchmarks | `for b.Loop() { … }` | 1.24 |
| `func ptr(v T) *T { return &v }` helpers | `new(expr)` builtin | 1.26 |
| `errors.As` with a throwaway target | `errors.AsType[T](err)` where it reads better | 1.26 |
| generic helper that should be a method | generic methods on the type | 1.27 |
| `omitempty` on a nested struct field | remove it — it has no effect on struct values | timeless (lint) |

Also current, use deliberately rather than by reflex: `iter.Seq`/`Seq2`
(1.23), `testing/synctest` for deterministic concurrency tests (general
availability 1.25), the experimental SIMD packages (opt-in only), and
`encoding/json/v2` (1.27 — the v1 API remains supported and is backed by v2;
migrate deliberately with tests, not as a drive-by modernization).

## Raising a module's Go version

`go get go@1.27.5` updates the `go` line (and the `toolchain` line) the way
`go get` manages any dependency; then `go mod tidy`, `go fix ./...`, full
tests, `govulncheck`. Minimum-version selection handles dependencies that
require newer Go by raising the line automatically. Do the bump as its own
change — never mixed with feature work, so a regression bisects cleanly.

## Audit mode

Asked to “modernize/audit this code”? Report per finding: location, the
rewrite, the minimum version it needs, and whether the module qualifies.
Apply only with consent (drive-by rewrites in feature work are how diffs
become unreviewable), then re-run `go fix`/`make modernize` to a clean exit
and the test ladder from `references/testing.md`.
