package memory_test

import (
	"testing"

	"example.com/shapes/infra/memory"
	"example.com/shapes/shape/circle"
	"example.com/shapes/shape/rectangle"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestMemory_AddShapeAndStatistics(t *testing.T) {
	tests := []struct {
		name       string
		userID     uint32
		wantShapes int
		wantAreas  float64
		wantPerims float64
	}{
		{
			name:       "unknown user has nothing",
			userID:     99,
			wantShapes: 0,
		},
		{
			name:       "one rectangle and one circle",
			userID:     1,
			wantShapes: 2,
			wantAreas:  12 + 3.141592653589793,
			wantPerims: 14 + 6.283185307179586,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			repo := memory.NewMemory()

			rect, err := rectangle.NewRectangle(3, 4)
			require.NoError(t, err)
			repo.AddShape(1, rect)

			circ, err := circle.NewCircle(1)
			require.NoError(t, err)
			repo.AddShape(1, circ)

			assert.Len(t, repo.Shapes(tt.userID), tt.wantShapes)
			assert.InDelta(t, tt.wantAreas, repo.ShapeAreas(tt.userID), 1e-9)
			assert.InDelta(t, tt.wantPerims, repo.ShapePerimeters(tt.userID), 1e-9)
		})
	}
}

func TestMemory_ShapesReturnsACopy(t *testing.T) {
	repo := memory.NewMemory()

	circ, err := circle.NewCircle(2)
	require.NoError(t, err)
	repo.AddShape(1, circ)

	got := repo.Shapes(1)
	require.Len(t, got, 1)
	got[0] = nil

	assert.NotNil(t, repo.Shapes(1)[0], "mutating the returned slice must not affect storage")
}
