package memory

import (
	"slices"
	"sync"

	"example.com/shapes/shape"
	"example.com/shapes/user"
)

// Memory is an in-memory Repository: shapes by user, with statistics
// derived from the shapes themselves — never accumulated in parallel
// maps that can drift from the list they summarise.
type Memory struct {
	mu     sync.RWMutex
	shapes map[uint32][]shape.Shape
}

var _ user.Repository = (*Memory)(nil)

// AddShape appends s to the user's shapes.
func (m *Memory) AddShape(userID uint32, s shape.Shape) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.shapes[userID] = append(m.shapes[userID], s)
}

// Shapes returns a copy of the user's shapes, so callers cannot mutate
// the stored slice.
func (m *Memory) Shapes(userID uint32) []shape.Shape {
	m.mu.RLock()
	defer m.mu.RUnlock()
	return slices.Clone(m.shapes[userID])
}

// ShapeAreas returns the total area of the user's shapes.
func (m *Memory) ShapeAreas(userID uint32) float64 {
	total := 0.0
	for _, s := range m.Shapes(userID) {
		total += s.Area()
	}
	return total
}

// ShapePerimeters returns the total perimeter of the user's shapes.
func (m *Memory) ShapePerimeters(userID uint32) float64 {
	total := 0.0
	for _, s := range m.Shapes(userID) {
		total += s.Perimeter()
	}
	return total
}

// NewMemory creates an empty in-memory repository.
func NewMemory() *Memory {
	return &Memory{shapes: make(map[uint32][]shape.Shape)}
}
