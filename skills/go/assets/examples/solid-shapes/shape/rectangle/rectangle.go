package rectangle

import (
	"errors"

	"example.com/shapes/shape"
)

var (
	// ErrInvalidDimension is returned when a rectangle dimension is not positive.
	ErrInvalidDimension = errors.New("rectangle dimensions must be positive")
)

// Rectangle is a shape with two dimensions: length and width.
type Rectangle struct {
	length float64
	width  float64
}

var _ shape.NonEquilateral = (*Rectangle)(nil)

// SetA sets the length.
func (r *Rectangle) SetA(a float64) {
	r.length = a
}

// SetB sets the width.
func (r *Rectangle) SetB(b float64) {
	r.width = b
}

// Area returns the enclosed area.
func (r *Rectangle) Area() float64 {
	return r.length * r.width
}

// Perimeter returns the total edge length.
func (r *Rectangle) Perimeter() float64 {
	return 2 * (r.length + r.width)
}

// NewRectangle creates a rectangle with the given dimensions.
func NewRectangle(length, width float64) (*Rectangle, error) {
	if length <= 0 || width <= 0 {
		return nil, ErrInvalidDimension
	}
	return &Rectangle{length: length, width: width}, nil
}
