package features_test

import (
	"context"
	"fmt"
	"strconv"
	"strings"

	"example.com/bdd/internal/widget"
	"example.com/bdd/internal/widget/memory"

	"github.com/cucumber/godog"
)

// stateKey is the typed context key for per-scenario state. State is
// rebuilt by the Before hook for every scenario: no package-level
// mutable variables, no order dependence between scenarios.
type stateKey struct{}

// scenarioState is everything the steps of one scenario share.
type scenarioState struct {
	service *widget.Service
	lastErr error
	fetched *widget.Widget
}

// stateFrom returns the scenario state stored by the Before hook.
func stateFrom(ctx context.Context) *scenarioState {
	state, _ := ctx.Value(stateKey{}).(*scenarioState)
	return state
}

// registerWith registers a widget in the scenario's service and records
// the outcome for the assertion steps.
func registerWith(ctx context.Context, name string) (context.Context, error) {
	state := stateFrom(ctx)
	_, state.lastErr = state.service.Create(ctx, name)
	return ctx, nil
}

// givenExists creates a widget as scenario setup: a failure here fails
// the step loudly instead of poisoning the assertions.
func givenExists(ctx context.Context, name string) (context.Context, error) {
	if _, err := stateFrom(ctx).service.Create(ctx, name); err != nil {
		return ctx, fmt.Errorf("setup create %q: %w", name, err)
	}
	return ctx, nil
}

// fetchByID fetches a widget by its numeric ID.
func fetchByID(ctx context.Context, rawID string) (context.Context, error) {
	id, err := strconv.Atoi(rawID)
	if err != nil {
		return ctx, fmt.Errorf("parse widget id %q: %w", rawID, err)
	}
	state := stateFrom(ctx)
	state.fetched, state.lastErr = state.service.Get(ctx, id)
	return ctx, nil
}

// registrationOutcome asserts the recorded registration result. The
// optional message fragment keeps scenarios readable ("failed with …")
// while errors.Is precision stays in the unit tests.
func registrationOutcome(ctx context.Context, status, fragment string) error {
	lastErr := stateFrom(ctx).lastErr
	if status == "succeeded" {
		if lastErr != nil {
			return fmt.Errorf("expected registration to succeed, got: %w", lastErr)
		}
		return nil
	}
	if lastErr == nil {
		return fmt.Errorf("expected registration to fail, but it succeeded")
	}
	if fragment != "" && !strings.Contains(lastErr.Error(), fragment) {
		return fmt.Errorf("expected error containing %q, got: %w", fragment, lastErr)
	}
	return nil
}

// fetchedNamed asserts the fetched widget's name.
func fetchedNamed(ctx context.Context, want string) error {
	fetched := stateFrom(ctx).fetched
	if fetched == nil {
		if err := stateFrom(ctx).lastErr; err != nil {
			return fmt.Errorf("expected a fetched widget named %q, got none: %w", want, err)
		}
		return fmt.Errorf("expected a fetched widget named %q, got none", want)
	}
	if fetched.Name != want {
		return fmt.Errorf("expected fetched widget %q, got %q", want, fetched.Name)
	}
	return nil
}

// initializeScenario wires hooks and steps. Step functions stay private
// so an unused step surfaces immediately.
func initializeScenario(sc *godog.ScenarioContext) {
	sc.Before(func(ctx context.Context, _ *godog.Scenario) (context.Context, error) {
		state := &scenarioState{service: widget.NewService(memory.NewMemory())}
		return context.WithValue(ctx, stateKey{}, state), nil
	})

	sc.Step(`^I register a widget named "([^"]*)"$`, registerWith)
	sc.Step(`^a widget named "([^"]*)" exists$`, givenExists)
	sc.Step(`^I fetch widget (\d+)$`, fetchByID)
	sc.Step(`^the registration (succeeded|failed)(?: with "([^"]*)")?$`, registrationOutcome)
	sc.Step(`^the fetched widget is named "([^"]*)"$`, fetchedNamed)
}
