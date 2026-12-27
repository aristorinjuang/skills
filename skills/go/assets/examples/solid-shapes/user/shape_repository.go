package user

import "example.com/shapes/shape"

// Repository persists a user's shapes. Declared here, where it is consumed,
// with only the method Guest needs — the implementation (infra/memory)
// imports this package, never the other way round.
type Repository interface {
	AddShape(userID uint32, s shape.Shape)
}
