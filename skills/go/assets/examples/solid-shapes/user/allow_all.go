package user

import "example.com/shapes/shape"

// AllowAll is the permissive policy: every shape may be added.
type AllowAll struct{}

// CanAdd always reports true.
func (AllowAll) CanAdd(shape.Shape) bool {
	return true
}

// NewAllowAll creates the permissive policy.
func NewAllowAll() AllowAll {
	return AllowAll{}
}
