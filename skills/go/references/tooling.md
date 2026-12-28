# Tooling — pinned, official, reproducible

Loaded for the **tools** entry point (and whenever a Makefile/CI recipe is
involved). Run `scripts/check-prereqs.sh` to see what is already present;
install nothing yourself — print the pinned command for the user to run
(`references/install.md`, "Who runs what"), and make sure it carries a pinned
version.

## The two rules

1. **Project tools run through the module proxy at a recorded version:**
   `go run <official-module>@<version> …`. The version lives in the Makefile
   (or Taskfile) next to the target, so CI, a teammate's machine, and your
   machine run byte-identical analyzers. This also bypasses stale binaries
   elsewhere on `PATH`.
2. **Personal tools install pinned too:** `go install <official-module>@<version>`
   — a command the user runs; the agent prints it. Never `@latest` in project
   automation. `@latest` floats: one tool's
   release can break `go install …@latest` for unrelated tools overnight.
   Pin, then bump deliberately (one tool at a time, re-run the gates).

For the lint/inspection tools, also pin the toolchain that *builds* them:
some tool modules declare a `go` directive one release behind, so a lagging
local Go silently builds a too-old binary that cannot read the project's
export data. The Makefile pattern (`templates/Makefile.tmpl`):

```make
GOTOOLCHAIN_VERSION := go1.27.5   # keep in sync with the toolchain line in go.mod

lint:
	GOTOOLCHAIN=$(GOTOOLCHAIN_VERSION) go run github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.14.0 run
```

## Built into every Go distribution (nothing to install)

- `gofmt` — formatting. `gofmt` ships inside the toolchain; there is no
  separate install step. Check with `gofmt -l .`, apply with `gofmt -w`.
- `go vet` — the standard checks; `go test` runs a vet subset by default.
- `go fix` — since Go 1.26, the home of the modernizers (the same analyzer
  framework as `go vet`, plus `//go:fix inline` migrations). This is the
  supported modernize path on current toolchains; see
  `references/modern-go.md`. On older toolchains use the standalone command
  below.
- `go doc`, `go tool cover`, `go tool pprof`, `-race` in `go test` — all
  bundled.

## Pinned toolset

Versions below are ones verified against the live module proxy and in
production Makefiles when this skill was written. Bump them one at a time and re-run
`make lint && make test && make vulncheck` after each bump.

| Tool | Purpose | Official module | Pinned example |
|---|---|---|---|
| golangci-lint | Aggregated lint (built-ins + `intrange`, `usestdlibvars`, …) | `github.com/golangci/golangci-lint/v2/cmd/golangci-lint` | `…@v2.14.0` |
| modernize (standalone, pre-1.26 toolchains) | Same analyzers as `go fix`, for older Go | `golang.org/x/tools/go/analysis/passes/modernize/cmd/modernize` | `…@v0.54.0` |
| govulncheck | Reachable-vulnerability scan of the module graph | `golang.org/x/vuln/cmd/govulncheck` | `…@v1.10.0` |
| mockery | Generate `testify/mock` mocks from interfaces | `github.com/vektra/mockery/v3` | `…@v3.8.1` |
| gopls | Language server; editor diagnostics and modernize code actions | `golang.org/x/tools/gopls` | `…@v0.24.0` |
| dlv (Delve) | Debugger: `dlv debug`, `dlv test` | `github.com/go-delve/delve/cmd/dlv` | `…@v1.27.2` |
| goimports | Import grouping/fixing beyond `gofmt` | `golang.org/x/tools/cmd/goimports` | `…@v0.54.0` |
| gofumpt | Stricter formatting superset of `gofmt` | `mvdan.cc/gofumpt` | `…@v0.12.0` |
| gotestsum | Readable test output, JUnit XML for CI | `gotest.tools/gotestsum` | `…@v1.13.0` |
| task | Taskfile runner (Makefile alternative) | `github.com/go-task/task/v3/cmd/task` | `…@v3.55.0` |
| benchstat | Benchmark before/after comparison | `golang.org/x/perf/cmd/benchstat` | pin the pseudo-version resolved at adoption time, then record it |

Notes that bite in practice:

- The old gopls-internal modernize path
  (`golang.org/x/tools/gopls/internal/analysis/modernize/cmd/modernize`) is
  deprecated in favour of the `go/analysis/passes` path above and `go fix`.
  Older Makefiles that pin the old path still work; migrate when you next
  touch the pin.
- `templates/.golangci.yml.tmpl` enables `testpackage` with no exemptions:
  `skip-regexp: "^$"` skips nothing, and the `allow-packages` sentinel is
  deliberately not a valid identifier (an empty list is ignored by the
  config loader and would keep the linter's `main` default). Test files
  must live in the `_test` package — which keeps the default `unused`
  linter honest about private code (a private helper only an in-package
  test calls would otherwise look used). `make test-pkg-check` (and
  vendored stylecheck) enforce test placement in both directions without
  golangci-lint. See `references/testing.md`.
- Keep the editor's gopls version equal to the gopls version the modernize
  pin was cut from, so editor suggestions and CI agree.
- `gofumpt` is a style choice, not a requirement: `gofmt` is the floor.
  Adopt `gofumpt` project-wide or not at all; mixing them creates churn.
- `benchstat` has no tagged releases; resolve its current pseudo-version
  once (`go list -m golang.org/x/perf/cmd/benchstat@<that-version>`), record
  that exact version in the Makefile, and never float thereafter.
- mockery must run under the project's pinned toolchain (see the
  `GOTOOLCHAIN` note above): a mockery binary built with an older Go fails
  mid-run on newer export data — and can delete existing mocks first. Run it
  via `go run …@version` like every other tool.

## Recipes

Full, copyable versions live in `templates/Makefile.tmpl` and
`templates/Taskfile.yml.tmpl`. The target set that matters:

```make
lint:        # golangci-lint + stylecheck (if vendored) + modernize check
modernize:   # report old syntax (non-zero exit when findings remain)
modernize-apply:  # go fix ./...   (Go 1.26+; review the diff, then test)
stylecheck:  # cd tools/stylecheck && go run ./cmd/stylecheck ../..   (if vendored)
mock:        # regenerate testify mocks (force-file-write overwrites)
test:        # go test ./...
test-race:   # go test ./... -race -cover   (concurrency-touching changes)
vulncheck:   # govulncheck ./...
```

CI (`.github/workflows/ci.yml` template) is the same targets on a clean
machine: `actions/setup-go` with `go-version-file: go.mod`, then
`make lint`, `make test`, `make vulncheck`. The race detector runs in CI on
every push, which is why locally it is reserved for concurrency changes.

Formatting in CI: `test -z "$(gofmt -l .)"` (add `gofumpt` only if adopted).

This skill's own shell scripts are gated the same way — ShellCheck (via
`go run`, no install) must be clean at style severity, and the failure
branches are exercised with fake binaries in a scratch `HOME`:

```bash
go run github.com/wasilibs/go-shellcheck/cmd/shellcheck@v0.12.0 -S style scripts/*.sh
```

Script behaviour is tested on Linux; the macOS branches (`shasum`,
`uname` mapping) are untested.

## Offline and slow-network CI

When runners are slow or offline, pick one way to get modules there —
in increasing order of effort:

| Strategy | How | Watch out for |
|---|---|---|
| **Module cache** (default) | Let `actions/setup-go` cache (`cache: true`), keyed on `go.sum` | Key on `go.sum`, never on a hand-maintained list; a miss just re-downloads |
| **Vendoring** | `go mod vendor`, commit `vendor/`; builds then use `-mod=vendor` automatically | A stale `vendor/` compiles happily with old code — gate it with `make vendor-check` (`go mod vendor && git diff --exit-code vendor`) |
| **Intranet proxy** | Serve a populated cache/download tree (below) and point `GOPROXY` at it | Plain HTTP is intranet-only etiquette; scope private modules with `GOPRIVATE`, never disable the checksum DB |

The proxy is smaller than it looks — the cache/download tree already
speaks the protocol (`references/install.md` §8):

```go
package main

import (
	"log"
	"net/http"
	"os"
	"path/filepath"
)

func main() {
	home, err := os.UserHomeDir()
	if err != nil {
		log.Fatal(err)
	}
	dir := filepath.Join(home, "go", "pkg", "mod", "cache", "download")
	log.Fatal(http.ListenAndServe(":8080", http.FileServer(http.Dir(dir))))
}
```

Runners then use `GOPROXY=http://proxy-host:8080 go mod download` (or
`go env -w GOPROXY=…` on a dedicated build image). For anything beyond
a demo, run a maintained proxy such as Athens instead of this snippet.

## Modules and workspaces

Start with **one module**. Split only when a part is independently
versioned, published, or consumed by other repos. Then each module gets
its own `go.mod`, gates (`lint`, `test`, `vulncheck`) run **per module**
(a root Makefile loops over the module list explicitly), and a root
`go.work` (`go work use ./...`) is a *development* convenience only — CI
proves each module builds standalone (`GOWORK=off`).

Never publish filesystem `replace` directives as a release mechanism:
the module proxy rejects them, which breaks `go install …@version` for
consumers. Pin sibling modules by version in `require`, exactly like any
external dependency.

## Adopting into an existing project

This skill is the source of truth for how Go is written and tested; the
project keeps its layout, architecture, docs, and tooling specifics.
Adopt it as a ratchet, never a rewrite:

1. **Report first (read-only):** where the project's written rules differ
   from this skill, and counts of existing code below the *new* bars
   (multi-object files, in-package tests, oversized objects, duplicated
   blocks, stale tool pins). Apply nothing yet.
2. **Gate new code immediately:** add `testpackage` + `dupl` to the
   project's lint config with `issues.new-from-rev` set to the adoption
   commit, so legacy findings stay hidden and every new line is fully
   gated. Keep the project's checker/linters/Makefile — propose
   additions, never overwrite config wholesale.
3. **Ratchet the checker:** run stylecheck with `-max-objects=0` and
   `-legacy-tests` (in-package tests warn) until legacy files are split
   or migrated, then tighten to the defaults.
4. **Migrate on touch:** when a file is edited anyway, bring it to the
   current standard (split objects, move tests to the `_test` package,
   sentinel `wantErr`). Scheduled pay-down of the rest only on request.
5. **Repoint the contract:** replace the style/testing sections of the
   project's `AGENTS.md` with the pointer block in
   `templates/agents-pointer.md.tmpl`; project-specific sections stay.

```yaml
linters:
  enable: [testpackage, dupl]   # merge into the project's existing config
issues:
  new-from-rev: <adoption-commit-sha>
```

## What not to do

- No `go install …@latest`, no `curl`-piped installers, no project tool
  fetched from an unpinned URL. Toolchains come from `go.dev/dl` with
  SHA-256 verification (`references/install.md`); tools from the module
  proxy at recorded versions.
- No checksum-disabling flags to “make it install”. If a checksum fails,
  fix the proxy/sumdb configuration in scope; a blanket bypass also breaks
  toolchain downloads.
- No committing tool binaries to the repo. Pins in the Makefile/CI are the
  reproducibility mechanism.
