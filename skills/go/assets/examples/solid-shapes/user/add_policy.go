package user

import "example.com/shapes/shape"

// AddPolicy decides whether a user may add a shape. Declared here, where
// it is consumed, with the single method AddShape needs. A new rule is a
// new policy type — no existing object changes.
type AddPolicy interface {
	CanAdd(s shape.Shape) bool
}
