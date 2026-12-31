# Testing — table tests that compile and mean something

Loaded for the **tests** entry point. The **sentinel form below is
canonical** (`wantErr error` + `assert.ErrorIs`); a `wantErr bool` is
acceptable only when *any* error qualifies (see Assertions). Everything is
`github.com/stretchr/testify` (assert + require + mock). Never verify work with
`go build`/`go run` — only `go test`.

## Test-first is the workflow (TDD)

Write new code only if an automated test has failed, and eliminate
duplication — that order (Red → Green → Refactor) is the default for
every behaviour change:

1. **Red:** write the failing table test through the public API first —
   even if the type or method does not exist yet. Run it: it must fail
   for the right reason (missing behaviour or wrong result), not because
   the setup is broken. One behaviour at a time; each table case is the
   next Red.
2. **Green:** the minimum production code to pass. Nothing speculative.
3. **Refactor:** eliminate duplication and apply the style/size rules
   with the tests green throughout.

Edges: a bug fix starts with the failing regression test. Pure
refactors, comments, config, and generated code add no new test — the
existing tests are the net. An explicit user instruction to skip tests
wins. Business-logic packages target 100% coverage.

## Non-negotiables

- **Every `_test.go` declares the `<pkg>_test` package** and tests through
  the **public** API only. Never write an in-package test file, an
  `export_test.go` bridge, or an export that exists only for tests, and
  never call a private function/helper/method directly from a test. Private
  code is covered via its public callers (`make test-pkg-check` and the
  `testpackage` linter enforce the package rule mechanically).
- **Test code lives only in `*_test.go` files** — the mirror image of the
  rule above. `go test` and `go vet` collect `Test*`/`Benchmark*`/`Fuzz*`/
  `Example*` only from `*_test.go` files, so the same function in a plain
  `.go` file compiles into production code and **silently never runs** —
  and no default checker can see it. Stylecheck, `test-pkg-check`, and the
  compiler (mixed packages) cover the placement in both directions.
  Known false positive: a package exporting a conformance suite for other
  packages' tests — name those entry points `Run*`/`Check*` instead.
- All tests are table-driven with a named struct slice; loop variable is
  always `tt`; subtests run as `t.Run(tt.name, …)`.
- `name string` is always the **first** field. Names read as
  `"success - …"` / `"error - …"`.
- Domain packages target **100% coverage**: cover the branch through a
  public entry point, or delete the code. A branch no public entry point can
  reach is dead code — remove it, or (for a genuinely impossible error)
  acknowledge it explicitly with `_` and a why-comment
  (`_, _ = mac.Write(…)`). Never keep dead code alive with an in-package
  test: in-package test usage counts as a use, so it also blinds the
  `unused` linter to private helpers only tests call.
- **One test file per object**, mirroring production files
  (`service_test.go` for `service.go`). Stylecheck warns above 500 lines
  in test files too: split a giant test file by object, then by aspect
  (`issuer_test.go`, `issuer_revoke_test.go`) — never by deleting cases.

## Private code is tested through public APIs — never directly

Private functions, helpers, and methods are covered by driving their
**public caller** with inputs that reach them, with concrete dependencies
faked through seams (repository interfaces, exported seam variables like
`Reader`, injected clocks). If a private function seems to need its own
test, diagnose before reaching for a bridge:

1. **No public caller reaches it** → it is dead or speculative code. Delete
   or inline it (`references/style.md`, “Private helpers earn their name”).
2. **A public caller reaches it, but awkwardly** → restructure: pass the
   seam (reader, clock, repository) as a dependency, or table-drive the
   public caller with the reaching inputs.
3. **It is a pure kernel behind a public wrapper** → table-drive the
   wrapper; the cases exercise the kernel through the API that owns it.

Forbidden bridges: in-package test files (`package foo` in a `_test.go`),
`export_test.go` re-exports, exported aliases/variables that exist only for
tests, and test-only build-tagged hooks in production files. They all share
one failure mode beyond the rule itself: a test-only reference counts as a
use, so dead private code survives `unused`/coverage checks that exist to
delete it. An uncovered private branch is therefore a design smell to
resolve (delete, inline, or promote deliberately as documented public API) —
never a reason to test from inside the package.

## The canonical table shape (sentinel `wantErr error`)

```go
func TestService_Create(t *testing.T) {
	tests := []struct {
		name      string
		userID    int
		keyName   string
		pepper    string
		setupMock func(*mocks.MockRepository)
		wantErr   error
	}{
		{
			name:    "success - valid name, no pepper",
			userID:  1,
			keyName: "My CI Key",
			pepper:  "",
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					CountByUserAndName(mock.Anything, 1, "My CI Key").
					Return(0, nil)
				m.EXPECT().
					Create(mock.Anything, mock.AnythingOfType("*apikey.APIKey")).
					Run(func(_ context.Context, key *apikey.APIKey) { key.ID = 42 }).
					Return(nil)
			},
			wantErr: nil,
		},
		{
			name:    "error - empty name returns ErrInvalidKeyName",
			userID:  1,
			keyName: "",
			pepper:  "",
			setupMock: func(m *mocks.MockRepository) {},
			wantErr: apikey.ErrInvalidKeyName,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			mockRepo := mocks.NewMockRepository(t)
			if tt.setupMock != nil {
				tt.setupMock(mockRepo)
			}

			svc := apikey.NewService(mockRepo, tt.pepper)
			keyStr, key, err := svc.Create(context.Background(), identity.New(tt.userID, "testuser", ""), tt.keyName)

			if tt.wantErr != nil {
				require.Error(t, err)
				assert.ErrorIs(t, err, tt.wantErr)
				assert.Empty(t, keyStr)
				assert.Nil(t, key)
				return
			}

			require.NoError(t, err)
			require.NotEmpty(t, keyStr)
			assert.Equal(t, tt.userID, key.UserID)
		})
	}
}
```

Field order is part of the contract: once a table exists, **never reorder its
fields** — diffs and muscle memory depend on it.

## Editing test tables without breaking them

- **Rewrite the entire `tests := []struct{…}{…}` block** when adding/updating
  cases. Never insert or patch single lines inside it. Preserve every existing
  case unless told to remove one.
- **Trailing commas everywhere** — after the last field value in each entry
  and after the last entry. A missing trailing comma is the single most
  common cause of “my test file won't parse”.
- **Read the entire test file first** and identify the exact field names
  before writing. If the code under test uses factories, read their
  signatures before using them.
- **Construct objects with factories** (`NewX(…)`), never raw struct literals.
  If no factory exists, ask before inventing a literal. Many-arg factories use
  the one-argument-per-line rule from `references/style.md`.
- **Never edit `.go` files with shell text tools** — full-block rewrites or
  exact string replacement only.

## Assertions

- `require.*` when the test cannot meaningfully continue (after an error
  check); `assert.*` for everything else.
- `expected` before `actual`, always: `assert.Equal(t, tt.expected, result)`.
- Specific errors: `assert.ErrorIs(t, err, ErrSomething)`. Plain
  `assert.Error` only when *any* error is acceptable — then say so in the
  table (`wantErr` sentinel left nil but a `wantAnyErr bool` field added).
- Never `assert.True(t, a == b)` — use `assert.Equal`.
- Ordered results: `assert.Equal`. Unordered (map-derived, registry dumps):
  `assert.ElementsMatch`. Lengths: `assert.Len`; emptiness: `assert.Empty`
  (matches both nil and empty — pick deliberately, see checklist).
- `testifylint` enforces these forms in `make lint`: expected before actual,
  `assert.Equal` over `assert.True(t, a == b)`, `ErrorIs` for sentinels,
  `JSONEq` over encoded strings, no `require` inside http handlers. Its
  `require-error` checker is off: the canonical `require.Error` →
  `assert.ErrorIs` pair is deliberate, so the remaining assertions still
  report.

## Mocks

- **TDD ordering:** declare the consumer-side interface first, run
  `make mock`, then write the failing test against the generated mock —
  never hand-write a stub or fake for an interface the project mocks.
  (Exceptions are real implementations used as collaborators — e.g. the
  in-memory repository in the BDD example — and transport fakes where a
  generated mock cannot express the behaviour, justified in the test.)
- Interfaces get **generated** mocks: `make mock` (mockery v3, testify
  template, `mocks/` package, `MockX` names — see `templates/.mockery.yml.tmpl`
  and `references/tooling.md`). Never hand-write a mock of a generated spec,
  and never edit generated files.
- Construct with `mocks.NewMockX(t)` so expectations are asserted on cleanup.
- Use the fluent `m.EXPECT().Method(args…).Return(…)` form; `.Run(…)` when a
  call must have a side effect (assign an ID, capture an argument). Matchers:
  `mock.Anything` for ctx/irrelevant args, `mock.AnythingOfType("*pkg.T")` for
  captured structs.
- A mock panic (“mock: I don't know what to return because the method call
  was unexpected”) almost always means the code changed shape — regenerate,
  don't loosen matchers until the test passes.

## HTTP handler tests

`httptest.NewRecorder` + `httptest.NewRequest`, table fields for user/body/
setupMock/wantStatus/wantErrCode. Assert the status **and** the envelope error
code, and decode the body instead of string-matching JSON. Enrich with the
handler template in `templates/handler_test.go.tmpl`.

## Global state, env, and parallelism

- Exported test seams (`var Reader io.Reader`) are swapped with restore:
  save, assign, `t.Cleanup(func() { pkg.Reader = orig })`.
- Env changes in tests use `t.Setenv` (auto-restore) — never `os.Setenv`,
  except in `TestMain` or parallel tests where `t.Setenv` is unavailable.
- **No blanket `t.Parallel()`.** Default to sequential tests: shared
  seams, env, and clocks make parallel tests flaky. Add `t.Parallel()` only when the
  test is provably independent (no globals, env, files, or shared mocks) —
  and never to imitate “best practice” by default.

## Beyond table tests

- **Concurrency:** `-race`, deterministic time (`testing/synctest`), and
  leak assertions live in `references/concurrency.md` (load it whenever
  the code under test uses goroutines, channels, or shared state).
- **Acceptance (BDD):** stakeholder journeys with Godog live in
  `references/bdd.md` (load it for BDD/Gherkin/feature work). Unit tests
  stay table-driven either way.

## The failure-prevention checklist

Run through this before `go test`; it is every recurring way these tests
break, in roughly the order they happen:

1. **Syntax:** trailing comma after last field/entry; brackets balanced;
   composite literal entries end `},`; imports all used (an unused import is
   a compile error, not a warning).
2. **Variables:** `:=` vs `=` — a second `:=` redeclares only if at least one
   variable on the left is new **in the same scope**; inside `if err := …`
   the `err` shadows the outer one and vanishes after the block.
3. **Factories:** a factory returning `(T, error)` cannot be dropped into a
   table literal blindly — build it in a helper or inside the subtest with
   `require.NoError`, per case.
4. **Nil vs empty:** `assert.Equal` distinguishes `nil` slices from `[]T{}`;
   use `assert.Empty`/`assert.Len` when emptiness is the contract, and make
   the production code match the documented contract.
5. **Order:** map iteration and registries are unordered — `ElementsMatch`
   or sort before comparing; never assert on `time.Now()` values, inject or
   freeze via a seam instead.
6. **Mocks:** every call the code makes is expected, with matching args;
   `.Return` arity matches the method exactly; regenerate after any
   interface change.
7. **Cleanup:** global seams and env restored via `t.Cleanup`; temp dirs via
   `t.TempDir()` (auto-cleaned); servers closed.

## Running and fixing

```bash
go test ./path/to/pkg/... -v -run '^TestService_Create$'
go test ./path/to/pkg/...        # package green?
make test                        # everything
go test ./path/to/pkg/... -cover # business-logic packages: aim 100%
```

Run `make test-race` **only** when you touched concurrency (goroutines,
`sync`, channels, handlers sharing state) — CI runs `-race` on every push, so
a local full run is slow and redundant otherwise; scope it:
`go test -race ./path/to/pkg/...`.

If a targeted test fails, fix it before moving on. Two failures with no clear
cause → stop, explain what you observe (exact output, what you ruled out),
and ask — do not keep guessing.

Known-answer tests (hashing, encoding) compute the expected value
**independently in the test** (digest the pinned input yourself) rather than
comparing the code against its own output — that is what pins pepper handling,
argument order, and double-hashing bugs.
