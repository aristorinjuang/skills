package user_test

import (
	"testing"

	"example.com/shapes/shape"
	"example.com/shapes/shape/circle"
	"example.com/shapes/shape/rectangle"
	"example.com/shapes/user"
	"example.com/shapes/user/mocks"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/mock"
	"github.com/stretchr/testify/require"
)

func mustCircle(t *testing.T, radius float64) *circle.Circle {
	t.Helper()
	c, err := circle.NewCircle(radius)
	require.NoError(t, err)
	return c
}

func mustRectangle(t *testing.T, length, width float64) *rectangle.Rectangle {
	t.Helper()
	r, err := rectangle.NewRectangle(length, width)
	require.NoError(t, err)
	return r
}

func TestGuest_AddShape_Policy(t *testing.T) {
	tests := []struct {
		name      string
		policy    user.AddPolicy
		setupMock func(*mocks.MockRepository)
		newOne    func(t *testing.T) shape.Shape
		wantAdd   bool
	}{
		{
			name:   "equilateral-only policy allows a circle",
			policy: user.NewEquilateralOnly(),
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					AddShape(uint32(1), mock.AnythingOfType("*circle.Circle")).
					Return()
			},
			newOne: func(t *testing.T) shape.Shape {
				return mustCircle(t, 3)
			},
			wantAdd: true,
		},
		{
			name:   "equilateral-only policy denies a rectangle",
			policy: user.NewEquilateralOnly(),
			// No expectations: any repository call would panic the mock,
			// which is exactly the denial being asserted (cleanup also
			// verifies the mock was never called unexpectedly).
			newOne: func(t *testing.T) shape.Shape {
				return mustRectangle(t, 3, 4)
			},
			wantAdd: false,
		},
		{
			name:   "allow-all policy allows a rectangle",
			policy: user.NewAllowAll(),
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					AddShape(uint32(1), mock.AnythingOfType("*rectangle.Rectangle")).
					Return()
			},
			newOne: func(t *testing.T) shape.Shape {
				return mustRectangle(t, 3, 4)
			},
			wantAdd: true,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			mockRepo := mocks.NewMockRepository(t)
			if tt.setupMock != nil {
				tt.setupMock(mockRepo)
			}

			guest := user.NewGuest(1, mockRepo, tt.policy)
			added := guest.AddShape(tt.newOne(t))

			assert.Equal(t, tt.wantAdd, added)
			assert.Equal(t, uint32(1), guest.ID())
		})
	}
}
