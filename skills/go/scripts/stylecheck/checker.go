// Package stylecheck enforces the Go file-layout contract from the go skill
// (references/style.md): methods stay with the struct that owns them,
// constructors close their type, package-level helpers precede public
// declarations, test code is placed where go test actually runs it
// (only *_test.go files declaring the _test package), and files stay
// object-sized (a file for an object, short files, split oversized
// objects along responsibility lines). Standard library only, so it can
// be vendored into any project as tools/stylecheck without new
// dependencies.
package stylecheck

import (
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strings"
)

const (
	// DefaultMaxObjects is the default objects-per-file limit: a file for
	// an object. Zero disables the rule.
	DefaultMaxObjects = 1
	// DefaultMaxFileLines is the default advisory file-length limit.
	// Zero disables the rule.
	DefaultMaxFileLines = 500
	// DefaultMaxMethods is the advisory methods-per-object limit above
	// which an object should be split along responsibility lines
	// (see the go skill's references/solid-in-go.md). Zero disables it.
	DefaultMaxMethods = 12
)

// Checker holds the parser state and rule limits shared by one run.
type Checker struct {
	fset *token.FileSet

	// MaxObjects fails a non-test file holding more method-bearing
	// structs than this (0 disables). Default DefaultMaxObjects.
	MaxObjects int
	// MaxFileLines warns (never fails) on files longer than this,
	// test files included (0 disables). Default DefaultMaxFileLines.
	MaxFileLines int
	// MaxMethods warns (never fails) on objects with more methods than
	// this, private methods included (0 disables). Default DefaultMaxMethods.
	MaxMethods int
	// LegacyTests downgrades in-package test files (a _test.go declaring
	// the plain package) from errors to warnings — the ratchet for
	// adopting the _test-package rule in a project with legacy tests.
	// Test entry points in plain .go files stay errors regardless.
	LegacyTests bool
}

// checkAST runs every rule against one parsed file. Test placement and
// file length apply to every file; layout and object-size rules apply
// only to non-test files, so test files keep their layout freedom
// (stubs, helpers at the bottom).
func (c *Checker) checkAST(file *ast.File, filename string) []Finding {
	findings := c.checkTestPlacement(file, filename)
	findings = append(findings, c.checkFileSize(file, filename)...)
	if strings.HasSuffix(filename, "_test.go") {
		return findings
	}
	for _, layout := range collectTypeLayouts(file) {
		findings = append(findings, c.checkMethodBlock(file, layout)...)
		findings = append(findings, c.checkConstructorLast(file, layout)...)
	}
	findings = append(findings, c.checkHelpersBeforePublic(file)...)
	findings = append(findings, c.checkObjectsPerFile(file, filename)...)
	findings = append(findings, c.checkMethodsPerObject(file)...)
	return findings
}

// checkMethodBlock requires every declaration between a type and its last
// method to be a method of that type (witnesses and constructors excepted —
// constructor placement is checkConstructorLast's concern).
func (c *Checker) checkMethodBlock(file *ast.File, layout *typeLayout) []Finding {
	if len(layout.methods) == 0 {
		return nil
	}
	lastMethod := layout.methods[len(layout.methods)-1]
	for i := layout.declIndex + 1; i <= lastMethod; i++ {
		decl := file.Decls[i]
		if isWitness(decl) || slices.Contains(layout.methods, i) || slices.Contains(layout.ctors, i) {
			continue
		}
		return []Finding{{
			Pos: c.fset.Position(decl.Pos()).String(),
			Message: fmt.Sprintf(
				"%s breaks the method block of type %s — methods must immediately follow their struct",
				declName(decl),
				layout.name,
			),
		}}
	}
	return nil
}

// checkConstructorLast requires every method of a type to precede that type's
// first constructor.
func (c *Checker) checkConstructorLast(file *ast.File, layout *typeLayout) []Finding {
	if len(layout.methods) == 0 || len(layout.ctors) == 0 {
		return nil
	}
	firstCtor := layout.ctors[0]
	findings := make([]Finding, 0)
	for _, idx := range layout.methods {
		if idx < firstCtor {
			continue
		}
		findings = append(findings, Finding{
			Pos: c.fset.Position(file.Decls[idx].Pos()).String(),
			Message: fmt.Sprintf(
				"method %s of type %s appears after its constructor %s — constructors go last",
				declName(file.Decls[idx]),
				layout.name,
				declName(file.Decls[firstCtor]),
			),
		})
	}
	return findings
}

// checkHelpersBeforePublic requires package-level unexported functions to
// precede the first exported type or function. init and main are lifecycle
// hooks, not helpers, and are exempt.
func (c *Checker) checkHelpersBeforePublic(file *ast.File) []Finding {
	firstPublic := slices.IndexFunc(file.Decls, isPublicDecl)
	if firstPublic < 0 {
		return nil
	}
	findings := make([]Finding, 0)
	for _, decl := range file.Decls[firstPublic+1:] {
		fd, ok := decl.(*ast.FuncDecl)
		if !ok || fd.Recv != nil || fd.Name.IsExported() {
			continue
		}
		if fd.Name.Name == "init" || fd.Name.Name == "main" {
			continue
		}
		findings = append(findings, Finding{
			Pos: c.fset.Position(fd.Pos()).String(),
			Message: fmt.Sprintf(
				"package-level helper %s must precede public declarations",
				fd.Name.Name,
			),
		})
	}
	return findings
}

// checkTestPlacement enforces both directions of test placement: a
// _test.go file must declare the _test package, and test entry points
// (Test/Benchmark/Fuzz/Example functions with a real testing signature)
// must live in a _test.go file — anywhere else go test never collects
// them, so they compile into production code and silently never run.
func (c *Checker) checkTestPlacement(file *ast.File, filename string) []Finding {
	findings := make([]Finding, 0)
	pkg := file.Name.Name
	isTestFile := strings.HasSuffix(filename, "_test.go")
	isTestPackage := strings.HasSuffix(pkg, "_test")

	if isTestFile && !isTestPackage {
		findings = append(findings, Finding{
			Pos:     c.fset.Position(file.Name.Pos()).String(),
			Warning: c.LegacyTests,
			Message: fmt.Sprintf("%s declares package %s — every _test.go file must declare the _test package (package %s_test)", filename, pkg, pkg),
		})
	}
	if !isTestFile && isTestPackage {
		findings = append(findings, Finding{
			Pos:     c.fset.Position(file.Name.Pos()).String(),
			Message: fmt.Sprintf("%s declares package %s but is not a _test.go file — external test package files must end in _test.go", filename, pkg),
		})
	}
	if isTestFile {
		return findings
	}
	for _, decl := range file.Decls {
		fd, ok := decl.(*ast.FuncDecl)
		if !ok || fd.Recv != nil {
			continue
		}
		prefix := testFuncPrefix(fd.Name.Name)
		if prefix == "" || !hasTestSignature(fd, prefix) {
			continue
		}
		findings = append(findings, Finding{
			Pos:     c.fset.Position(fd.Pos()).String(),
			Message: fmt.Sprintf("%s in %s is not a _test.go file — go test will never run it; move test entry points into _test.go files", fd.Name.Name, filename),
		})
	}
	return findings
}

// checkObjectsPerFile enforces a file for an object: at most MaxObjects
// method-bearing structs per (non-test) file. This is an error, not a
// warning — splitting files is mechanical and touches no behaviour.
func (c *Checker) checkObjectsPerFile(file *ast.File, filename string) []Finding {
	if c.MaxObjects <= 0 {
		return nil
	}
	objects := methodBearingTypes(file)
	if len(objects) <= c.MaxObjects {
		return nil
	}
	names := make([]string, len(objects))
	for i, obj := range objects {
		names[i] = obj.name
	}
	return []Finding{{
		Pos:     c.fset.Position(objects[c.MaxObjects].pos).String(),
		Message: fmt.Sprintf("%s contains %d objects with methods (%s) — a file for an object: split each object into its own file", filename, len(objects), strings.Join(names, ", ")),
	}}
}

// checkMethodsPerObject warns when an object grows past MaxMethods
// (private methods included): a signal to split it along responsibility
// lines into collaborating objects, each in its own file — SOLID as a
// response to size, not ceremony.
func (c *Checker) checkMethodsPerObject(file *ast.File) []Finding {
	if c.MaxMethods <= 0 {
		return nil
	}
	findings := make([]Finding, 0)
	for _, obj := range methodBearingTypes(file) {
		if obj.methods <= c.MaxMethods {
			continue
		}
		findings = append(findings, Finding{
			Pos:     c.fset.Position(obj.pos).String(),
			Warning: true,
			Message: fmt.Sprintf("%s has %d methods (limit %d) — split oversized objects along responsibility lines into collaborating objects, each in its own file", obj.name, obj.methods, c.MaxMethods),
		})
	}
	return findings
}

// checkFileSize warns (never fails) on files longer than MaxFileLines,
// test files included: long files are where unrelated objects and
// responsibilities accumulate. The count is physical lines in the token
// file, comments and blanks included.
func (c *Checker) checkFileSize(file *ast.File, filename string) []Finding {
	if c.MaxFileLines <= 0 {
		return nil
	}
	lines := c.fset.File(file.Pos()).LineCount()
	if lines <= c.MaxFileLines {
		return nil
	}
	return []Finding{{
		Pos:     c.fset.Position(file.Pos()).String(),
		Warning: true,
		Message: fmt.Sprintf("%s has %d lines (limit %d) — split objects and responsibilities into separate files", filename, lines, c.MaxFileLines),
	}}
}

// CheckSource parses and checks one source blob named path.
func (c *Checker) CheckSource(path string, src []byte) ([]Finding, error) {
	if isGenerated(src) {
		return nil, nil
	}
	file, err := parser.ParseFile(c.fset, path, src, parser.ParseComments)
	if err != nil {
		return nil, fmt.Errorf("parse %s: %w", path, err)
	}
	return c.checkAST(file, filepath.Base(path)), nil
}

// CheckFile checks one .go file.
func (c *Checker) CheckFile(path string) ([]Finding, error) {
	src, err := os.ReadFile(path) // #nosec G304 -- reads the project file it was asked to check
	if err != nil {
		return nil, fmt.Errorf("read %s: %w", path, err)
	}
	return c.CheckSource(path, src)
}

// CheckDir checks every non-generated .go file under root (layout and
// object-size rules skip _test.go files; test-placement and file-size
// rules apply to all files).
func (c *Checker) CheckDir(root string) ([]Finding, error) {
	findings := make([]Finding, 0)
	err := filepath.WalkDir(root, func(path string, entry fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if entry.IsDir() {
			if path != root && shouldSkipDir(entry.Name()) {
				return filepath.SkipDir
			}
			return nil
		}
		if !strings.HasSuffix(path, ".go") {
			return nil
		}
		fileFindings, err := c.CheckFile(path)
		if err != nil {
			return err
		}
		findings = append(findings, fileFindings...)
		return nil
	})
	if err != nil {
		return nil, err
	}
	return findings, nil
}

// NewChecker returns a checker with the default limits (see the
// DefaultMax* constants) and a fresh file set.
func NewChecker() *Checker {
	return &Checker{
		fset:         token.NewFileSet(),
		MaxObjects:   DefaultMaxObjects,
		MaxFileLines: DefaultMaxFileLines,
		MaxMethods:   DefaultMaxMethods,
	}
}
