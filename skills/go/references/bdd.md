# Acceptance tests (BDD with Godog)

Loaded only when the task involves BDD, Gherkin, Godog, features, or
acceptance journeys. Worked example: `assets/examples/bdd/`.

Table tests prove units behave; BDD proves the *journeys* stakeholders
specified. Use [Godog](https://github.com/cucumber/godog) (pin
`github.com/cucumber/godog v0.16.0`, bump deliberately like every tool)
for the few scenarios that come from domain experts — the natural
hand-off from the `ddd` skill — and keep everything else table-driven.

- Feature files (`.feature`) hold the scenarios in business language;
  glue lives in `*_test.go` files in the `<pkg>_test` package like every
  other test, driven through the same public APIs. All gates apply
  unchanged: placement, stylecheck, lint, `-race`.
- **Step functions stay private** — an unused step surfaces immediately.
  Regex parameters collapse near-identical steps into one function.
- **State is per-scenario.** `ScenarioContext.Before` builds fresh
  state (service over a fresh repository) and stores it under a typed
  context key; steps read it through one small helper. No package-level
  mutable context, no pointer-to-global, no scenario ordering.
  `BeforeSuite` is for expensive *shared* resources (containers,
  migrations) — never for state.
- **Check the suite status.** `Run()` returns an int; a green compile
  with a red suite must fail the test.

```go
package features_test

import (
	"testing"

	"github.com/cucumber/godog"
)

func TestFeatures(t *testing.T) {
	suite := godog.TestSuite{
		ScenarioInitializer: initializeScenario,
		Options: &godog.Options{
			Format:   "pretty",
			Paths:    []string{"features"},
			TestingT: t,
		},
	}
	if status := suite.Run(); status != 0 {
		t.Fatalf("godog suite failed with status %d", status)
	}
}
```

With `TestingT` set, each scenario runs as a subtest
(`TestFeatures/Register_a_widget_successfully`), so failures point at
the journey, not the suite.
