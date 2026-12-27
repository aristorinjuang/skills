# BDD — a worked Godog example

Layers under the table-driven unit tests: `test/features/widget.feature`
holds the stakeholder journeys, the glue in `test/` drives the same
public `widget.Service` API the unit tests use.

```bash
go test ./...        # unit tests + TestFeatures (scenarios as subtests)
go test ./test/ -run TestFeatures -v -godog.format=pretty
```

Rules this example follows (see `references/testing.md`):

- Test-first (TDD): scenarios and unit tests were written failing first,
  then the minimum code to pass them.
- Glue lives in `_test.go` files in the `features_test` package — every
  gate (placement, stylecheck, lint) applies unchanged.
- Step functions are **private**: an unused step surfaces immediately.
- State is **per-scenario**: `ScenarioContext.Before` builds a fresh
  service over a fresh memory repository and stores it under a typed
  context key. No package-level mutable context, no scenario ordering.
- `BeforeSuite` is for expensive shared resources (containers,
  migrations) — not for state. It is deliberately unused here.
- The suite status is checked: a green compile with a red suite fails.
