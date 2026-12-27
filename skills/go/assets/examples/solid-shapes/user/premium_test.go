package user_test

import (
	"testing"

	"example.com/shapes/infra/memory"
	"example.com/shapes/user"

	"github.com/stretchr/testify/assert"
)

func TestPremium_Statistics(t *testing.T) {
	tests := []struct {
		name         string
		setup        func(t *testing.T, p *user.Premium)
		wantAreas    float64
		wantPerims   float64
		wantAvgArea  float64
		wantAvgPerim float64
	}{
		{
			name: "no shapes yet",
			setup: func(t *testing.T, p *user.Premium) {
			},
		},
		{
			name: "rectangle and circle",
			setup: func(t *testing.T, p *user.Premium) {
				assert.True(t, p.AddShape(mustRectangle(t, 3, 4))) // 12 area, 14 perimeter
				assert.True(t, p.AddShape(mustCircle(t, 1)))       // π area, 2π perimeter
			},
			wantAreas:    12 + 3.141592653589793,
			wantPerims:   14 + 6.283185307179586,
			wantAvgArea:  (12 + 3.141592653589793) / 2,
			wantAvgPerim: (14 + 6.283185307179586) / 2,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			// Statistics over real stored shapes: the real in-memory
			// repository, not a mock — its own behaviour is covered in
			// infra/memory/memory_test.go.
			premium := user.NewPremium(7, memory.NewMemory())
			tt.setup(t, premium)

			assert.InDelta(t, tt.wantAreas, premium.ShapeAreas(), 1e-9)
			assert.InDelta(t, tt.wantPerims, premium.ShapePerimeters(), 1e-9)
			assert.InDelta(t, tt.wantAvgArea, premium.AverageShapeArea(), 1e-9)
			assert.InDelta(t, tt.wantAvgPerim, premium.AverageShapePerimeter(), 1e-9)
			assert.Equal(t, uint32(7), premium.ID())
		})
	}
}
