# SOLID in Go — size signals, responsibility splits, no duplication

Loaded when an object or file grows unwieldy, when splitting work, or for
the **code**/**modernize** entry points on oversized code. The worked
example is `assets/examples/solid-shapes/` (runnable; files named below).

SOLID applies to Go because a “class” is really a coupled grouping of
functions and data — every Go struct with methods is such a grouping,
whatever it is called. The goal is mid-level structure that tolerates
change, is easy to understand, and forms reusable components. Go has no
classes, inheritance, or overriding, so each principle arrives through a
different mechanism:

| Principle | In Go it means |
|---|---|
| **S**ingle responsibility | one reason to change per struct; at function level *and* object level — an oversized object becomes collaborating objects, one file each |
| **O**pen-closed | interfaces: new behaviour is a new type in a new file; strategies as small injected objects; unexported fields keep invariants closed |
| **L**iskov | no subtyping — every implementation must honour the interface's *behavioural* contract everywhere it is used; embedding promotes, it never overrides |
| **I**nterface segregation | small interfaces declared **at the consumer** with only the methods that caller uses |
| **D**ependency inversion | the inversion is an import direction: interface lives with the consumer, implementation imports the consumer, wiring only in the composition root (`main`); constructors return structs |

## Size signals first (SOLID is reactive, not ceremony)

Split when a signal fires — never speculatively. Defaults are enforced by
vendored stylecheck (`make stylecheck`); warnings never fail a build.

| Signal | Limit | Response |
|---|---|---|
| Method-bearing structs in one file | > 1 (**error**) | a file for an object: one file per object, named after the type |
| Methods on one object | > 12, private included (**warning**) | split along responsibility lines into collaborating objects |
| Lines in one file | > 500 (**warning**) | split objects/responsibilities into separate files |

On an existing codebase, ratchet: `-max-objects=0` (or raise a limit)
until the backlog is split, then tighten. A signal is a prompt to look,
not an order to fragment: a cohesive 600-line file with one responsibility
may stay — but be ready to say why.

## S — one reason to change

At function level, extract the second responsibility (the classic case:
permission-checking inside `AddShape` becomes a named `HasPermission`).
At object level, when methods cluster into groups that change for
different reasons, split the object:

1. List the object's methods and group them by *reason to change*
   (e.g. a god `Service`: CRUD vs. rendering vs. notifications).
2. Each group becomes its own object with its own file, depending on
   the others through small consumer-side interfaces if needed.
3. Promote to its own **package** only when the group is a cohesive
   capability with its own dependencies and tests (`pricing/`,
   `notify/`) — never a package per struct by default, and never a
   `Manager`/`Helper`/`Util` grab-bag.

In the example, `Guest` coordinates; judging is the policy's one job
(`user/add_policy.go`); persisting is the repository's (`infra/memory`).

```go
// AddPolicy decides whether a user may add a shape. Declared here, where
// it is consumed, with the single method AddShape needs.
type AddPolicy interface {
	CanAdd(s shape.Shape) bool
}
```

Evaluator rule of thumb: if you cannot name the actor whose change would
touch this object (a policy rule, a storage engine, a pricing table),
it has more than one responsibility.

## O — open for extension via new types

Adding a shape or a rule never edits existing types: `Circle` joins by
implementing `Shape` in `shape/circle/circle.go`; a new admission rule
joins as a new `AddPolicy` in its own file. What stays closed is the
invariant surface: unexported fields, validating constructors.

```go
var _ shape.Equilateral = (*Circle)(nil)
```

The compile-time witness is part of the bargain: the day `Circle` stops
satisfying the interface, the build fails at the type, not in a caller.

## L — contracts, not hierarchies

Go embedding promotes methods and fields; a same-named method on the
outer type *shadows* the inner one — it is not virtual dispatch, and
callers holding the inner type never see the override. So:

- Never embed to “inherit and override”. Embed to reuse behaviour
  wholesale (see `references/style.md`), or don't embed.
- An implementation must be substitutable in **every** use of the
  interface without surprising its callers: no panics where the contract
  implies a value, no silent zero-value fallbacks (`return 0, nil` for an
  unsupported operation is an LSP violation wearing a stub's clothes).
- Prove it with one contract table against every implementation
  (`shape/shape_test.go` runs the same area/perimeter and `SetA`
  contracts over circle, square, and rectangle). New implementation →
  add a row; contract drift fails in one place.

```go
func (c *Circle) Area() float64 {
	return math.Pi * c.radius * c.radius
}
```

## I — segregate at the consumer

“Objects only have methods that they need” is the consumer's job in Go:
each caller declares the smallest interface it uses, where it uses it
(`user/shape_repository.go` has one method for `Guest`;
`user/premium.go` declares a wider unexported view because Premium
genuinely reads shapes back). The implementation satisfies all of them
structurally — no registration, no adapter classes.

Anti-signals: one fat `Service`/`Repository` interface every consumer
must swallow (implementations returning stubs for methods they never
use), and interfaces declared beside implementations “for completeness”.

## D — invert the import, wire in main

Dependencies point at abstractions owned by the consumer:

```text
infra/memory ──imports──▶ user ──imports──▶ shape
                              ▲
cmd/shapes (composition root)┘  wires memory.Memory into user.NewGuest/NewPremium
```

- The interface lives in the consumer's package; the concrete type
  (`infra/memory.Memory`) imports the consumer. If the arrow ever points
  the other way, the inversion is broken.
- Constructors return **structs** (`NewMemory() *Memory`), never
  interfaces — abstraction comes from where the value is used.
- Only `main` (or the composition root) names concretions. A hand-rolled
  service-locator or DI container is over-engineering until a second
  composition root appears.

## DRY — eliminate duplicated *knowledge*

Duplicated code is duplicated knowledge: the same fact expressed in two
places will drift. Extract when the *reason* is shared (one helper,
≥2 call sites — see `references/style.md`), not merely when text repeats:

- **Parallel state is duplication.** `Memory` keeps one list per user
  and derives areas/perimeters from it — not three maps that must be
  kept in sync by hand.
- **Structure may repeat; knowledge may not.** Table-driven tests repeat
  shape by design (excluded from the `dupl` gate); three repository
  adapters repeating the same validation rule do not.
- The gate: golangci-lint `dupl` at 150 tokens fails `make lint` on
  production files (`templates/.golangci.yml.tmpl`). A finding means
  “extract or justify in the commit/PR” — never silence it by tweaking
  a token.

## Anti-patterns (smells that SOLID-by-rote produces)

- `type Service struct { Repository }` — embedding an interface to fake
  inheritance; the field is nil until wired and shadows nothing.
- Constructors returning interfaces (`func NewMemory() Repository`).
- Runtime type-name matching (`fmt.Sprintf("%T", x)`) to branch on
  behaviour — use an interface assertion or a policy object.
- A package per struct, an interface per method “just in case”, options
  structs and factories for factories: ceremony without a size signal.
- Splitting a cohesive object because a warning fired, then re-joining
  the pieces with a pass-through facade nobody asked for.

## Self-check before handing back

1. Any file with >1 method-bearing struct, >500 lines, or an object
   with >12 methods? Stylecheck output addressed (error fixed; warning
   fixed or consciously justified).
2. `dupl` clean on production code? New shared logic has ≥2 callers?
3. New behaviour added without editing a closed type? New implementation
   added to the contract table?
4. Every interface declared at its consumer, ≤ what that caller uses?
   Concretions named only in the composition root?
