package shape_test

import (
	"math"
	"testing"

	"example.com/shapes/shape"
	"example.com/shapes/shape/circle"
	"example.com/shapes/shape/rectangle"
	"example.com/shapes/shape/square"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

// TestShapeContract runs one behavioural contract against every Shape
// implementation: same operations, same guarantees, any implementation.
// This is Liskov in Go — a shared table test instead of a type hierarchy.
func TestShapeContract(t *testing.T) {
	tests := []struct {
		name      string
		newShape  func(t *testing.T) shape.Shape
		wantArea  float64
		wantPerim float64
	}{
		{
			name: "circle radius 3",
			newShape: func(t *testing.T) shape.Shape {
				s, err := circle.NewCircle(3)
				require.NoError(t, err)
				return s
			},
			wantArea:  9 * math.Pi,
			wantPerim: 6 * math.Pi,
		},
		{
			name: "square side 4",
			newShape: func(t *testing.T) shape.Shape {
				s, err := square.NewSquare(4)
				require.NoError(t, err)
				return s
			},
			wantArea:  16,
			wantPerim: 16,
		},
		{
			name: "rectangle 3 by 4",
			newShape: func(t *testing.T) shape.Shape {
				s, err := rectangle.NewRectangle(3, 4)
				require.NoError(t, err)
				return s
			},
			wantArea:  12,
			wantPerim: 14,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			s := tt.newShape(t)
			assert.InDelta(t, tt.wantArea, s.Area(), 1e-9)
			assert.InDelta(t, tt.wantPerim, s.Perimeter(), 1e-9)
		})
	}
}

// TestEquilateralSetA is the equilateral contract: SetA must resize
// every implementation through the interface alone.
func TestEquilateralSetA(t *testing.T) {
	tests := []struct {
		name     string
		newShape func(t *testing.T) shape.Equilateral
		wantArea float64
	}{
		{
			name: "circle set to 2",
			newShape: func(t *testing.T) shape.Equilateral {
				s, err := circle.NewCircle(1)
				require.NoError(t, err)
				return s
			},
			wantArea: 4 * math.Pi,
		},
		{
			name: "square set to 2",
			newShape: func(t *testing.T) shape.Equilateral {
				s, err := square.NewSquare(1)
				require.NoError(t, err)
				return s
			},
			wantArea: 4,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			s := tt.newShape(t)
			s.SetA(2)
			assert.InDelta(t, tt.wantArea, s.Area(), 1e-9)
		})
	}
}

func TestConstructorsRejectInvalidDimensions(t *testing.T) {
	tests := []struct {
		name    string
		newErr  func() error
		wantErr error
	}{
		{
			name: "circle radius zero",
			newErr: func() error {
				_, err := circle.NewCircle(0)
				return err
			},
			wantErr: circle.ErrInvalidRadius,
		},
		{
			name: "square side negative",
			newErr: func() error {
				_, err := square.NewSquare(-1)
				return err
			},
			wantErr: square.ErrInvalidSide,
		},
		{
			name: "rectangle width zero",
			newErr: func() error {
				_, err := rectangle.NewRectangle(3, 0)
				return err
			},
			wantErr: rectangle.ErrInvalidDimension,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			assert.ErrorIs(t, tt.newErr(), tt.wantErr)
		})
	}
}
