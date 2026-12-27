package widget

import (
	"context"
	"errors"
	"fmt"
	"strings"
)

// Service creates and reads Widgets: validation, duplicate-checking, and
// error wrapping live here and nowhere else.
type Service struct {
	repo Repository
}

// Create validates name, rejects duplicates, persists a new Widget, and
// returns it with its assigned ID.
func (s *Service) Create(ctx context.Context, name string) (*Widget, error) {
	created, err := NewWidget(strings.TrimSpace(name))
	if err != nil {
		return nil, fmt.Errorf("widget name validation failed: %w", err)
	}

	count, err := s.repo.CountByName(ctx, created.Name)
	if err != nil {
		return nil, fmt.Errorf("failed to check duplicate widget name: %w", err)
	}
	if count > 0 {
		return nil, ErrDuplicateWidgetName
	}

	if err := s.repo.Create(ctx, &created); err != nil {
		return nil, fmt.Errorf("failed to create widget: %w", err)
	}
	return &created, nil
}

// Get returns the widget with the given id, or ErrWidgetNotFound.
func (s *Service) Get(ctx context.Context, id int) (*Widget, error) {
	widget, err := s.repo.FindByID(ctx, id)
	if err != nil {
		if errors.Is(err, ErrWidgetNotFound) {
			return nil, ErrWidgetNotFound
		}
		return nil, fmt.Errorf("failed to find widget: %w", err)
	}
	return widget, nil
}

// NewService creates a Service backed by repo, which must not be nil.
func NewService(repo Repository) *Service {
	return &Service{repo: repo}
}
