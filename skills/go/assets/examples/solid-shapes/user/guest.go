package user

import "example.com/shapes/shape"

// Guest is a user who may add shapes only when the injected AddPolicy
// allows it. Permission is the policy's one responsibility; persisting
// is the repository's; Guest coordinates the two.
type Guest struct {
	id     uint32
	repo   Repository
	policy AddPolicy
}

// ID returns the guest's identifier.
func (g *Guest) ID() uint32 {
	return g.id
}

// AddShape persists s when the policy allows it, and reports whether it
// did. A denied shape is a normal outcome, not an error.
func (g *Guest) AddShape(s shape.Shape) bool {
	if !g.policy.CanAdd(s) {
		return false
	}
	g.repo.AddShape(g.id, s)
	return true
}

// NewGuest creates a Guest with the given repository and policy.
// Both dependencies are required and must not be nil.
func NewGuest(id uint32, repo Repository, policy AddPolicy) *Guest {
	return &Guest{id: id, repo: repo, policy: policy}
}
