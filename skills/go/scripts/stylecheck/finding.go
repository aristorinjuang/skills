package stylecheck

import "fmt"

// Finding is one layout violation. Warning findings are advisory: they are
// printed with a [warning] prefix, counted separately, and do not fail
// the run. Errors fail it.
type Finding struct {
	Pos     string
	Message string
	Warning bool
}

// String renders the finding as `file:line:col: message`, with a
// `[warning]` marker for advisory findings.
func (f Finding) String() string {
	if f.Warning {
		return fmt.Sprintf("%s [warning]: %s", f.Pos, f.Message)
	}
	return fmt.Sprintf("%s: %s", f.Pos, f.Message)
}

// HasErrors reports whether any finding is an error (not a warning).
func HasErrors(findings []Finding) bool {
	for _, f := range findings {
		if !f.Warning {
			return true
		}
	}
	return false
}

// CountWarnings returns how many findings are warnings.
func CountWarnings(findings []Finding) int {
	n := 0
	for _, f := range findings {
		if f.Warning {
			n++
		}
	}
	return n
}
