package memory

import (
	"context"
	"sync"

	"example.com/bdd/internal/widget"
)

// Memory is a goroutine-safe in-memory widget.Repository.
type Memory struct {
	mu     sync.RWMutex
	nextID int
	byID   map[int]*widget.Widget
}

var _ widget.Repository = (*Memory)(nil)

// Create stores widget with the next sequential ID.
func (m *Memory) Create(_ context.Context, w *widget.Widget) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.nextID++
	w.ID = m.nextID
	stored := *w
	m.byID[w.ID] = &stored
	return nil
}

// CountByName returns how many widgets carry name.
func (m *Memory) CountByName(_ context.Context, name string) (int, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	count := 0
	for _, w := range m.byID {
		if w.Name == name {
			count++
		}
	}
	return count, nil
}

// FindByID returns a copy of the widget with id, or
// widget.ErrWidgetNotFound.
func (m *Memory) FindByID(_ context.Context, id int) (*widget.Widget, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	w, ok := m.byID[id]
	if !ok {
		return nil, widget.ErrWidgetNotFound
	}
	found := *w
	return &found, nil
}

// NewMemory creates an empty in-memory repository.
func NewMemory() *Memory {
	return &Memory{byID: make(map[int]*widget.Widget)}
}
