package stylecheck

import (
	"go/ast"
	"go/token"
)

// objectInfo summarises one method-bearing struct in a file: an object
// in the "a file for an object" sense used by the size rules.
type objectInfo struct {
	name    string
	methods int
	pos     token.Pos
}

// methodBearingTypes lists every struct in file that declares at least
// one method, in declaration order.
func methodBearingTypes(file *ast.File) []objectInfo {
	objects := make([]objectInfo, 0)
	for _, layout := range collectTypeLayouts(file) {
		if len(layout.methods) == 0 {
			continue
		}
		objects = append(objects, objectInfo{
			name:    layout.name,
			methods: len(layout.methods),
			pos:     file.Decls[layout.declIndex].Pos(),
		})
	}
	return objects
}
