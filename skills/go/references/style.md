# Style — the file-layout contract and daily rules

Loaded for every code change. This file is
the source of truth for **how Go is written and tested** in any project
that adopts this skill: where an older written style rule in the project
disagrees, this file supersedes it. The project still decides where code
lives, its architecture, and everything it documents beyond Go style
(see `SKILL.md`). Enforced where mechanical by `scripts/stylecheck`,
golangci-lint, and `go fix`.

## File layout order (top to bottom)

1. **`const (...)`** — all file-level constants, grouped in one block. A lone
   constant may be bare (`const maxCreateAttempts = 3`); from the second one
   on, group them. Name bounds and explain them in a comment (see why-comments
   below) instead of scattering magic numbers.
2. **`var (...)`** — all file-level variables, including exported test seams
   (`var Reader io.Reader = …`) and sentinel errors, grouped in one block.
   Exemption: compile-time interface witnesses
   (`var _ Repository = (*SQLRepository)(nil)`) sit beside the type they assert.
   Private sentinel/error types precede the `var (...)` block that uses them.
3. **Private structs and functions.** Package-level unexported helpers live
   here even when their only callers are exported methods.
4. **Public declarations** — each struct followed immediately by its methods
   (private methods first, then exported, as one contiguous block), then its
   constructor **last**. Nothing of that type follows the constructor.

This is mechanically enforced by the bundled checker (see
`scripts/stylecheck/`): methods stay with their struct, constructors close
their type, package-level helpers precede public declarations. Wire it into
`make lint` exactly as `templates/Makefile.tmpl` does.

### Structs, methods, constructors

- Treat a `struct` with method receivers like an object: receivers go
  immediately after their struct — including private structs.
- **Constructor definition (mechanical):** any function whose *first* return
  value is the struct that owns the methods. `New*` is common, but `Open`,
  `Load`, and `LoadRoles` are equally constructors. Methods first, constructor
  last, nothing after — for every type, handlers and adapters included.
- **One receiver style per type, never mixed.** Services, handlers, adapters,
  and anything holding mutable state or dependencies use pointer receivers
  (`func (s *Service) …`). Small immutable value types may use value receivers.
- Naming and comments follow the constructor: `NewName(first, last string)
  (Name, error)` validates, returns `(Name{}, err)` on failure.

### Structs are objects (OOP, the Go way)

- **Abstraction:** a `struct` is the object — fields are data, methods are
  behaviour. Callers use behaviour (`Confirm`, `Total`), not field plumbing.
- **Encapsulation:** fields are unexported; invariants live in the type
  via validating constructors. Read accessors (`ID()`, `Lines()`) only
  where callers genuinely need the data. No getter/setter pair per field —
  mutations are **commands** that enforce the rule (`Revoke`,
  `ChangeLineQuantity`), never bare setters. Hand out snapshots/copies of
  internal state, never the live mutable pointer.
- **Reuse by embedding, not inheritance:** embedding a struct promotes its
  fields and methods (composition). No class hierarchies, no `extends`.
  A same-named outer method *shadows* the inner one — that is not
  overriding, and interface callers never see it (see
  `references/solid-in-go.md` on Liskov).
- **Polymorphism via consumer-side interfaces:** declare interfaces where
  they are consumed, with only the methods that caller needs. Satisfaction
  is implicit; assert it where it matters:
  `var _ Repository = (*SQLRepository)(nil)`. Never declare an interface
  beside its implementation “for testing” — mocks are generated from the
  consumer-side interface.
- **Role names, no transplants:** `Repository`, `Service`,
  `DiscountPolicy` — never `IUserService`, `UserServiceImpl`, or
  `RepositoryImpl`.

### Private helpers earn their name

Section 3 above is where private helpers *live*; this is when one may
*exist*. Keep a private function or method only when at least one holds:

- it has **two or more call sites** in non-test code;
- it is a **substantial named step** (a multi-step parse/validate/wrap
  boundary, a named invariant) whose name teaches the reader something;
- it is the **natural home of a rule on a type** (a method encoding a domain
  rule used across that type's other methods).

Inline or delete it when it is a **single-use one-line wrapper**
(`trimmedName` around `strings.TrimSpace`), a **forwarding helper**
(`countExisting` around one repository call), **speculative** scaffolding
for a future caller, or a helper whose **only caller is a test**. Every
private function needs a caller in non-test code. Unreachable private code
is deleted, not preserved — and a branch no public entry point can reach is
dead code: remove it, or acknowledge a genuinely impossible error explicitly
with `_` and a why-comment. Unused parameters are a smell too (the
`unparam` linter flags them). The default `unused` linter catches unused
private identifiers — but only because tests live in the `_test` package and
cannot reference them (`references/testing.md`); an in-package test would
mask exactly this check, which is why that shape is banned.

### Objects, files, and size

- **A file for an object.** One method-bearing struct per file, the file
  named after the type (`issuer.go` holds `Issuer`, its methods, its
  constructor). Enforced as an error by stylecheck (`-max-objects=1`;
  set `0` only as a temporary ratchet on a legacy backlog).
- **Keep files short.** Stylecheck warns above 500 lines
  (`-max-file-lines`), tests included — long files are where unrelated
  objects accumulate. Move an object out; don't move a method across
  files (methods stay with their struct, always).
- **Oversized object → SOLID split.** Above 12 methods (private
  included; warning only), split along responsibility lines into
  collaborating objects, each in its own file — and its own package
  only when the group is a cohesive capability. Full method:
  `references/solid-in-go.md`, worked example in
  `assets/examples/solid-shapes/`.
- **Eliminate duplicated code.** Shared *knowledge* becomes one helper
  with ≥2 callers; parallel state that must be kept in sync is
  duplication too (derive, don't accumulate). Enforced on production
  files by golangci-lint `dupl` (150 tokens) in `make lint`; tests are
  excluded — table shape repeats by design.

```go
// Good — methods, then constructor, one receiver style.

type Name struct {
	First string
	Last  string
}

func (n Name) Full() string {
	if n.Last == "" {
		return n.First
	}
	return fmt.Sprintf("%s %s", n.First, n.Last)
}

func NewName(first, last string) (Name, error) {
	if first == "" {
		return Name{}, errors.New("first name cannot be empty")
	}
	return Name{First: first, Last: last}, nil
}
```

## Naming, comments, constants

- Every exported symbol carries a godoc comment beginning with the symbol's
  name: “`Create` generates …”, never “This function generates …”.
- Comments explain **why**: an invariant, a bound (“48-bit keyID space —
  collisions are astronomically rare; this is purely defensive”), a security
  decision, or a contract callers must honour. Never restate the code
  (“increment i”, “loop over items”). No emoji in comments.
- Never `interface{}` — use `any`.
- Prefer constants over typed strings, especially HTTP methods
  (`http.MethodDelete`, not `"DELETE"`) and status codes
  (`http.StatusNotFound`, not `404`).
- Unexported by default. Export only what another package must use; keep
  fields unexported and construct through validating constructors.
- Package names are short, lowercase, no underscores, and do not stutter
  (`role.Service`, not `roles.RoleService`). Initialisms keep their case:
  `ID`, `URL`, `HTTP`, `JSON` (staticcheck ST1003 is on in the template
  config, so `JobId` fails `make lint`). No `utils`/`common`/`helpers`
  packages — name a package by its responsibility.
- Locals carry domain names (`keyID`, `gross`, `attempt`), not
  placeholders (`data`, `result2`, `temp`, `obj`, `val`); very short names
  only for very small scopes.
- Plain parameters before options structs: an options struct earns its
  keep at the third call site or a real variation point, not pre-emptively.

## Arguments

If a call has many arguments, put one argument per line. A nine-argument
constructor call on one physical line is unreadable and diff-hostile.
Never `defer` inside a loop (it runs at function return, not iteration
end) — extract the iteration body into a helper function instead:

```go
// Good
authHandler := handlers.NewAuthHandler(
	authService,
	jwtManager,
	logger,
	firstLoginService,
	registrationService,
	verificationService,
	loginService,
	userRepo,
	failedLoginRepo,
	notificationRepo,
	emailService,
)
```

## Errors and logging

- Sentinel errors (`var ErrX = errors.New("…")`) in one grouped `var` block,
  documented with when they are returned. Wrap with `%w` and context:
  `fmt.Errorf("failed to create api key: %w", err)`. Callers test with
  `errors.Is` (or `errors.AsType` on Go 1.26+ where it fits). Never
  stringly errors — no `errors.New(fmt.Sprintf(…))`, no `fmt.Errorf`
  without `%w` when wrapping.
- Never `panic()` for control flow or expected failures. `log.Fatalf` /
  `os.Exit` belong in `main` only; libraries return errors and accept a
  logger when they must observe.
- Error strings are lowercase, no trailing punctuation, and say what failed
  from the caller's point of view.

## Package file grammar

Wherever a project keeps a domain/object package — `internal/domain/<name>/`,
`modules/<name>/domain/`, or its equivalent — its files follow one grammar
(the *location* is the project's choice; the file shapes are this skill's):

- `types.go` — pure domain entities and **all** `Err*` sentinels (one grouped
  `var (...)` block; constants above it). Domain structs carry **no
  serialization or persistence tags** (`json`, `xml`, `db`, `gorm`,
  `validate`): tags belong to transport DTOs in the handler layer and to
  adapter models in the repository layer, with small unexported mappers
  between them (pattern: the DTO structs + mapper in
  `templates/handler.go.tmpl`).
- `repository.go` — the repository interface, defined on the consumer side
  (see `references/ddd-go.md`).
- One file per object, named after the type: the service “class” starts as
  `service.go` (const → var → private helpers → struct → methods (private,
  then exported) → constructor last) and splits into collaborating objects
  as it grows (`references/solid-in-go.md`).
- `<object>_test.go` — table-driven tests in the `<name>_test` package
  (see `references/testing.md`).

Adapters/seams follow the same grammar one-seam-per-file: fields, seam
methods in the interface's declaration order, constructor last. `//go:embed`
directives go directly on the spec **inside** the `var (...)` block — outside
the block the directive is misplaced and fails the build. Handlers decoding
request bodies on unauthenticated routers cap the body first
(`r.Body = http.MaxBytesReader(w, r.Body, maxBodyBytes)`).

## Modern Go

Write the modern form directly, gated by the module's `go` directive — the
full rewrite table is `references/modern-go.md`. Headlines: `for i := range n`,
`slices.Contains`/`slices.SortFunc`, `maps.Copy`/`slices.Sorted`, `min`/`max`
builtins, `strings.CutPrefix`/`CutSuffix`/`Cut`, `strings.Builder` in loops,
`wg.Go` (1.25+), `t.Setenv` in tests, `new(expr)` (1.26+). `go fix`/`make
modernize` enforces this in CI; you still write it correctly the first time.

## Process rules

- **Read the whole file before editing it** — especially test files. Identify
  exact field names and factory signatures before writing anything.
- **Never edit `.go` files with shell text tools** (`sed`, `awk`, regex
  rewrites). Full-block rewrites or exact string replacement only.
- **Verify with `go test`**, targeted first, then the package, then the gates
  in `references/tooling.md`. Two unexplained failures → stop and report.
- **Docs are contracts:** when you change code a doc describes, update the doc
  in the same change. If the project has no obvious docs home, ask where
  artifacts live before writing any.
- **Concurrency changes load `references/concurrency.md`** and verify with
  `go test -race` on the touched packages — bounded, cancellable
  goroutines; never sleep-based synchronization.
- **Where new code goes** (the project decides the layout; ask in order):
  Is there an `AGENTS.md`/docs decision tree? Is there an exemplar of this
  layer? Does a package for this concept already exist? New packages go
  beside their siblings — never a new top-level tree invented for the
  occasion. Cross-layer changes work outside-in (handler → service →
  repository) with a test at each layer.
- **Before handing back:** re-read the diff as a reviewer would — could a
  maintainer mistake it for a colleague's commit? Delete comments that
  restate the code; rename anything the reader must decode. Gates passing
  is the bar; “it compiles” is not.
- **Git:** Conventional Commits (`feat:`, `fix:`, `refactor:`, `test:`, …),
  lowercase imperative summary, body explains what and why. No AI attribution
  trailers, ever.
- **Language:** follow the project's stated output language; default English.
