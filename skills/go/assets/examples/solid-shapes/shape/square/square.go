package square

import (
	"errors"

	"example.com/shapes/shape"
)

var (
	// ErrInvalidSide is returned when a square side is not positive.
	ErrInvalidSide = errors.New("square side must be positive")
)

// Square is a shape with one dimension: its side.
type Square struct {
	side float64
}

var _ shape.Equilateral = (*Square)(nil)

// SetA sets the side.
func (s *Square) SetA(a float64) {
	s.side = a
}

// Area returns the enclosed area.
func (s *Square) Area() float64 {
	return s.side * s.side
}

// Perimeter returns the total edge length.
func (s *Square) Perimeter() float64 {
	return 4 * s.side
}

// NewSquare creates a square with the given side.
func NewSquare(side float64) (*Square, error) {
	if side <= 0 {
		return nil, ErrInvalidSide
	}
	return &Square{side: side}, nil
}
