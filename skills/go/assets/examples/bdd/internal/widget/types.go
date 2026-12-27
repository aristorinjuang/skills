package widget

import (
	"errors"
	"strings"
	"time"
	"unicode/utf8"
)

const maxWidgetNameLen = 120

var (
	// ErrInvalidWidgetName is returned when a widget name fails validation.
	ErrInvalidWidgetName = errors.New("widget name is required and must be between 1 and 120 characters")
	// ErrDuplicateWidgetName is returned when a widget with the same name already exists.
	ErrDuplicateWidgetName = errors.New("a widget with this name already exists")
	// ErrWidgetNotFound is returned when no widget matches the given id.
	ErrWidgetNotFound = errors.New("widget not found")
)

// Widget is the entity the BDD scenarios drive.
type Widget struct {
	ID        int
	Name      string
	CreatedAt time.Time
}

// ValidateWidgetName validates a widget name.
func ValidateWidgetName(name string) error {
	name = strings.TrimSpace(name)
	if name == "" || utf8.RuneCountInString(name) > maxWidgetNameLen {
		return ErrInvalidWidgetName
	}
	return nil
}

// NewWidget creates a widget with the given name.
func NewWidget(name string) (Widget, error) {
	name = strings.TrimSpace(name)
	if err := ValidateWidgetName(name); err != nil {
		return Widget{}, err
	}
	return Widget{Name: name, CreatedAt: time.Now().UTC()}, nil
}
