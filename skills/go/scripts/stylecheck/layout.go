package stylecheck

import (
	"bytes"
	"go/ast"
	"go/token"
	"slices"
	"strings"
)

const generatedWindow = 2048

var skipDirs = map[string]bool{
	"bin":          true,
	"node_modules": true,
	"testdata":     true,
	"vendor":       true,
	"web":          true,
}

// typeLayout records where a type and the functions that belong to it sit in
// one file.
type typeLayout struct {
	name      string
	declIndex int
	ctors     []int
	methods   []int
}

// baseTypeName unwraps pointers, generics, and parentheses down to the base
// identifier.
func baseTypeName(expr ast.Expr) string {
	switch t := expr.(type) {
	case *ast.Ident:
		return t.Name
	case *ast.StarExpr:
		return baseTypeName(t.X)
	case *ast.ParenExpr:
		return baseTypeName(t.X)
	case *ast.IndexExpr:
		return baseTypeName(t.X)
	case *ast.IndexListExpr:
		return baseTypeName(t.X)
	default:
		return ""
	}
}

// collectTypeLayouts indexes every single-spec struct declaration in file and
// the methods and constructors that belong to it. Named non-struct types
// (enums) are skipped: their const blocks sit between the type and its
// methods, and constructors return structs by definition.
func collectTypeLayouts(file *ast.File) []*typeLayout {
	layouts := make([]*typeLayout, 0)
	byName := make(map[string]*typeLayout)

	for i, decl := range file.Decls {
		gd, ok := decl.(*ast.GenDecl)
		if !ok || gd.Tok != token.TYPE || len(gd.Specs) != 1 {
			continue
		}
		ts, ok := gd.Specs[0].(*ast.TypeSpec)
		if !ok {
			continue
		}
		if _, isStruct := ts.Type.(*ast.StructType); !isStruct {
			continue
		}
		layout := &typeLayout{name: ts.Name.Name, declIndex: i}
		byName[layout.name] = layout
		layouts = append(layouts, layout)
	}

	for i, decl := range file.Decls {
		fd, ok := decl.(*ast.FuncDecl)
		if !ok {
			continue
		}
		if fd.Recv != nil {
			if recv := baseTypeName(fd.Recv.List[0].Type); recv != "" {
				if layout, ok := byName[recv]; ok {
					layout.methods = append(layout.methods, i)
				}
			}
			continue
		}
		if fd.Type.Results == nil || len(fd.Type.Results.List) == 0 {
			continue
		}
		if result := baseTypeName(fd.Type.Results.List[0].Type); result != "" {
			if layout, ok := byName[result]; ok {
				layout.ctors = append(layout.ctors, i)
			}
		}
	}

	return layouts
}

// declName returns a human-readable name for a top-level declaration.
func declName(decl ast.Decl) string {
	switch d := decl.(type) {
	case *ast.FuncDecl:
		return d.Name.Name
	case *ast.GenDecl:
		if len(d.Specs) > 0 {
			if ts, ok := d.Specs[0].(*ast.TypeSpec); ok {
				return ts.Name.Name
			}
		}
	}
	return "declaration"
}

// isWitness reports whether decl is a compile-time interface witness
// (`var _ kernel.Module = (*Module)(nil)`), which may sit beside its type.
func isWitness(decl ast.Decl) bool {
	gd, ok := decl.(*ast.GenDecl)
	if !ok || gd.Tok != token.VAR {
		return false
	}
	for _, spec := range gd.Specs {
		vs, ok := spec.(*ast.ValueSpec)
		if !ok {
			return false
		}
		for _, name := range vs.Names {
			if name.Name != "_" {
				return false
			}
		}
	}
	return true
}

// isPublicDecl reports whether decl starts the public section: an exported
// type or an exported package-level function. Exported consts and vars live
// in the top blocks and do not start it.
func isPublicDecl(decl ast.Decl) bool {
	switch d := decl.(type) {
	case *ast.FuncDecl:
		return d.Recv == nil && d.Name.IsExported()
	case *ast.GenDecl:
		if d.Tok != token.TYPE {
			return false
		}
		return slices.ContainsFunc(d.Specs, func(spec ast.Spec) bool {
			ts, ok := spec.(*ast.TypeSpec)
			return ok && ts.Name.IsExported()
		})
	default:
		return false
	}
}

// isGenerated reports whether src carries a code-generation header. Generated
// files are exempt from the layout contract.
func isGenerated(src []byte) bool {
	head := src
	if len(head) > generatedWindow {
		head = head[:generatedWindow]
	}
	return bytes.Contains(head, []byte("Code generated")) &&
		bytes.Contains(head, []byte("DO NOT EDIT."))
}

// shouldSkipDir reports whether the walker must not descend into a directory.
func shouldSkipDir(name string) bool {
	if strings.HasPrefix(name, ".") || strings.HasPrefix(name, "_") {
		return true
	}
	return skipDirs[name]
}
