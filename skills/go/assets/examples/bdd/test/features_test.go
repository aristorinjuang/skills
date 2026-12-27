package features_test

import (
	"testing"

	"github.com/cucumber/godog"
)

// TestFeatures runs the Gherkin features under test/features as
// subtests. A non-zero suite status fails the test even if a step
// package compiles cleanly.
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
