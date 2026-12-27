package widget_test

import (
	"context"
	"strings"
	"testing"

	"example.com/bdd/internal/widget"
	"example.com/bdd/internal/widget/mocks"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/mock"
	"github.com/stretchr/testify/require"
)

// mustWidget builds a persisted widget through the factory.
func mustWidget(t *testing.T, name string, id int) *widget.Widget {
	t.Helper()
	w, err := widget.NewWidget(name)
	require.NoError(t, err)
	w.ID = id
	return &w
}

// Unit tests stay table-driven and precise (sentinels); the BDD scenarios
// layer stakeholder journeys on top of the same public API.
func TestService_Create(t *testing.T) {
	tests := []struct {
		name      string
		keyName   string
		setupMock func(*mocks.MockRepository)
		wantErr   error
	}{
		{
			name:    "success - valid name",
			keyName: "Alpha",
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					CountByName(mock.Anything, "Alpha").
					Return(0, nil)
				m.EXPECT().
					Create(mock.Anything, mock.AnythingOfType("*widget.Widget")).
					Run(func(_ context.Context, w *widget.Widget) { w.ID = 42 }).
					Return(nil)
			},
		},
		{
			name:    "error - empty name",
			keyName: "",
			wantErr: widget.ErrInvalidWidgetName,
		},
		{
			name:    "error - duplicate name",
			keyName: "Alpha",
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					CountByName(mock.Anything, "Alpha").
					Return(1, nil)
			},
			wantErr: widget.ErrDuplicateWidgetName,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			mockRepo := mocks.NewMockRepository(t)
			if tt.setupMock != nil {
				tt.setupMock(mockRepo)
			}

			svc := widget.NewService(mockRepo)
			created, err := svc.Create(context.Background(), tt.keyName)

			if tt.wantErr != nil {
				require.Error(t, err)
				assert.ErrorIs(t, err, tt.wantErr)
				assert.Nil(t, created)
				return
			}

			require.NoError(t, err)
			assert.Equal(t, strings.TrimSpace(tt.keyName), created.Name)
			assert.Equal(t, 42, created.ID)
		})
	}
}

func TestService_Get(t *testing.T) {
	found := mustWidget(t, "Alpha", 7)

	tests := []struct {
		name      string
		setupMock func(*mocks.MockRepository)
		wantErr   error
	}{
		{
			name: "success - found",
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					FindByID(mock.Anything, 7).
					Return(found, nil)
			},
		},
		{
			name: "error - not found",
			setupMock: func(m *mocks.MockRepository) {
				m.EXPECT().
					FindByID(mock.Anything, 7).
					Return(nil, widget.ErrWidgetNotFound)
			},
			wantErr: widget.ErrWidgetNotFound,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			mockRepo := mocks.NewMockRepository(t)
			if tt.setupMock != nil {
				tt.setupMock(mockRepo)
			}

			svc := widget.NewService(mockRepo)
			got, err := svc.Get(context.Background(), 7)

			if tt.wantErr != nil {
				require.Error(t, err)
				assert.ErrorIs(t, err, tt.wantErr)
				assert.Nil(t, got)
				return
			}

			require.NoError(t, err)
			assert.Equal(t, found, got)
		})
	}
}
