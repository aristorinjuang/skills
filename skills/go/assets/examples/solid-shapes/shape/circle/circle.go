package circle

import (
	"errors"
	"math"

	"example.com/shapes/shape"
)

var (
	// ErrInvalidRadius is returned when a circle radius is not positive.
	ErrInvalidRadius = errors.New("circle radius must be positive")
)

// Circle is a shape with one dimension: its radius.
type Circle struct {
	radius float64
}

var _ shape.Equilateral = (*Circle)(nil)

// SetA sets the radius.
func (c *Circle) SetA(a float64) {
	c.radius = a
}

// Area returns the enclosed area.
func (c *Circle) Area() float64 {
	return math.Pi * c.radius * c.radius
}

// Perimeter returns the circumference.
func (c *Circle) Perimeter() float64 {
	return 2 * math.Pi * c.radius
}

// NewCircle creates a circle with the given radius.
func NewCircle(radius float64) (*Circle, error) {
	if radius <= 0 {
		return nil, ErrInvalidRadius
	}
	return &Circle{radius: radius}, nil
}
