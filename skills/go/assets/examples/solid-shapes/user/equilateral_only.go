package user

import "example.com/shapes/shape"

// EquilateralOnly is the guest policy: single-dimension (equilateral)
// shapes only.
type EquilateralOnly struct{}

// CanAdd reports whether s has exactly one dimension. A NonEquilateral
// also satisfies Equilateral (it embeds the interface to gain SetA), so
// the two-dimension case must be excluded first.
func (EquilateralOnly) CanAdd(s shape.Shape) bool {
	if _, ok := s.(shape.NonEquilateral); ok {
		return false
	}
	_, ok := s.(shape.Equilateral)
	return ok
}

// NewEquilateralOnly creates the guest policy.
func NewEquilateralOnly() EquilateralOnly {
	return EquilateralOnly{}
}
