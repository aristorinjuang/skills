package stylecheck

import (
	"go/ast"
	"strings"
)

// testFuncPrefix returns the test entry-point prefix of a function name
// ("Test", "Benchmark", "Fuzz", or "Example"), or "" when name does not
// start with one of them.
func testFuncPrefix(name string) string {
	for _, prefix := range []string{"Benchmark", "Example", "Fuzz", "Test"} {
		if strings.HasPrefix(name, prefix) {
			return prefix
		}
	}
	return ""
}

// hasTestSignature reports whether fd has the shape go test collects for
// the given prefix: Test/Benchmark take exactly one *T/*B parameter and no
// results, Fuzz takes *F first (more may follow), Example takes nothing.
// The signature gate keeps lookalikes such as a production
// `func Testify(v int) int` from being flagged.
func hasTestSignature(fd *ast.FuncDecl, prefix string) bool {
	if fd.Type.Results != nil && len(fd.Type.Results.List) > 0 {
		return false
	}
	if fd.Type.Params == nil || len(fd.Type.Params.List) == 0 {
		return prefix == "Example" && fd.Type.Params != nil && len(fd.Type.Params.List) == 0
	}
	if len(fd.Type.Params.List[0].Names) > 1 {
		return false
	}
	want := map[string]string{
		"Test":      "T",
		"Benchmark": "B",
		"Fuzz":      "F",
	}[prefix]
	if want == "" {
		return false // Example with parameters is not collected.
	}
	if prefix != "Fuzz" && len(fd.Type.Params.List) != 1 {
		return false
	}
	star, ok := fd.Type.Params.List[0].Type.(*ast.StarExpr)
	if !ok {
		return false
	}
	switch t := star.X.(type) {
	case *ast.Ident:
		return t.Name == want
	case *ast.SelectorExpr:
		return t.Sel.Name == want
	default:
		return false
	}
}
