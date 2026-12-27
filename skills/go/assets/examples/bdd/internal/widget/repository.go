package widget

import "context"

// Repository persists Widgets. Declared here, on the consumer side;
// the in-memory implementation lives in internal/widget/memory.
type Repository interface {
	// Create persists a new widget, assigning its ID.
	Create(ctx context.Context, widget *Widget) error
	// CountByName returns how many widgets carry the given name.
	CountByName(ctx context.Context, name string) (int, error)
	// FindByID returns the widget with the given id, or ErrWidgetNotFound.
	FindByID(ctx context.Context, id int) (*Widget, error)
}
