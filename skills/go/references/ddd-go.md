# Go — DDD idioms (tactical)

Loaded when the work is domain modeling in Go. This is the tactical half of
DDD only: how aggregates, entities, value objects, events, and repositories
take shape in Go. Strategic design (bounded contexts, context maps, the
DDD-worthiness gate) belongs to the **[`ddd` skill](../../ddd/SKILL.md)** — if the project warrants
modeling at all is its call, not this file's. Adapt to the model; never copy
an example verbatim into a different domain.

## Tactical shapes

- **Aggregate root** — struct with unexported fields; a `NewOrder(…)` constructor enforces invariants; command methods (`func (o *Order) Confirm()`) enforce rules and record events. Reuse via **struct embedding**: embed an `AggregateRoot` base whose `record`/`PullEvents` methods are promoted (composition-as-inheritance, see `references/style.md`).
- **Entity (internal)** — a mutable struct **owned by** its root, identity **local to the aggregate** (`lineID` unique only within its `Order`); no repository of its own; addressed only via root commands (`o.ChangeLineQuantity(lineID, …)`). Always a **pointer type** (`*OrderLine`): looked up, shared, mutated in place. Equality by id.
- **Value object** — immutable struct with a value-equality method, or a typed wrapper around a primitive for single-value VOs. Passed **by value**, never mutated in place.
- **Repository** — domain interface `FindByID(ctx, id) (*Order, error)` / `Save(ctx, *Order) error`; a concrete adapter (database/sql, sqlc, GORM) in `infrastructure/`. Interfaces belong to the **consumer** side.
- **Domain events** — collected on the embedded base; pulled and published by the application/use-case layer after `Save` (ports-and-adapters; the domain never imports a broker).

## AggregateRoot base

Embedded, not inherited — methods are promoted onto the embedding aggregate:

```go
type DomainEvent interface{ OccurredAt() time.Time }

type AggregateRoot struct {
	events []DomainEvent
}

func (a *AggregateRoot) record(e DomainEvent) { a.events = append(a.events, e) }

func (a *AggregateRoot) PullEvents() []DomainEvent {
	out := make([]DomainEvent, len(a.events))
	copy(out, a.events)
	a.events = a.events[:0]
	return out
}
```

Note the layout: private helper (`record`) before the exported method, per
`references/style.md`. Money is the canonical VO example: minor-units
`int64` amount + currency, validated by `NewMoney`, never a float.

## Pitfalls

- Embed `AggregateRoot` for promotion; don't build OOP class hierarchies.
- Roots and internal entities are **pointers**; value objects are **values**. Command methods use pointer receivers and return `error`; don't mutate through value receivers.
- Only roots get repositories — never one for an internal entity.
- Store money as integer minor units (or an exact decimal type); floats drift.
- Define repository interfaces where they are **consumed** (application layer), not in the aggregate's package.
- Exported accessors (`ID()`, `Lines()`) replace public fields; hand out snapshots/copies of internal entities, never the live `*OrderLine`.
- The `types.go` / `repository.go` / `service.go` grammar (`style.md`) is where these shapes live in a domain package; services orchestrate, aggregates enforce.
- Domain structs carry no serialization/persistence tags (`json`, `xml`, `db`, `gorm`): DTOs live at the transport edge, adapter models in infrastructure, mappers between them are unexported functions.
- A file for an object applies to aggregates too: an aggregate that outgrows its file splits into collaborating objects (pricing, notification) in their own files/packages — see `references/solid-in-go.md`. One aggregate per file is the starting shape, not a straitjacket.

When the task becomes strategic — carving contexts, event storming a new
system, deciding Full vs Light DDD vs plain CRUD — hand off to the `ddd`
skill and let it run its lifecycle. If it is not installed, recommend
`npx skills add aristorinjuang/skills --skill ddd` (recommend only — never
auto-install).
