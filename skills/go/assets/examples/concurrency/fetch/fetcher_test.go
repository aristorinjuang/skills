package fetch_test

import (
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"testing"
	"testing/synctest"

	"example.com/concurrency/fetch"
	"example.com/concurrency/fetch/mocks"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/mock"
	"github.com/stretchr/testify/require"
)

// errTransport is the fake transport failure.
var errTransport = errors.New("connection refused")

func fakeResponse(status int, body string) *http.Response {
	return &http.Response{
		Status:     fmt.Sprintf("%d %s", status, http.StatusText(status)),
		StatusCode: status,
		Header:     make(http.Header),
		Body:       io.NopCloser(strings.NewReader(body)),
	}
}

func TestFetcher_Fetch(t *testing.T) {
	tests := []struct {
		name      string
		setupMock func(*mocks.MockDoer)
		urls      []string
		wantBody  []string
		wantErr   error
	}{
		{
			name: "success - both pages, in order",
			setupMock: func(m *mocks.MockDoer) {
				m.EXPECT().
					Do(mock.MatchedBy(func(req *http.Request) bool { return req.URL.Path == "/a" })).
					Return(fakeResponse(http.StatusOK, "body of /a"), nil)
				m.EXPECT().
					Do(mock.MatchedBy(func(req *http.Request) bool { return req.URL.Path == "/b" })).
					Return(fakeResponse(http.StatusOK, "body of /b"), nil)
			},
			urls:     []string{"https://example.com/a", "https://example.com/b"},
			wantBody: []string{"body of /a", "body of /b"},
		},
		{
			name: "error - non-2xx status",
			setupMock: func(m *mocks.MockDoer) {
				m.EXPECT().Do(mock.Anything).Return(fakeResponse(http.StatusInternalServerError, "oops"), nil)
			},
			urls:    []string{"https://example.com/a"},
			wantErr: fetch.ErrUnexpectedStatus,
		},
		{
			name: "error - transport failure is wrapped",
			setupMock: func(m *mocks.MockDoer) {
				m.EXPECT().Do(mock.Anything).Return(nil, errTransport)
			},
			urls:    []string{"https://example.com/a"},
			wantErr: errTransport,
		},
		{
			name: "error - body over the limit",
			setupMock: func(m *mocks.MockDoer) {
				m.EXPECT().Do(mock.Anything).Return(fakeResponse(http.StatusOK, strings.Repeat("x", (1<<20)+1)), nil)
			},
			urls:    []string{"https://example.com/a"},
			wantErr: fetch.ErrBodyTooLarge,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			synctest.Test(t, func(t *testing.T) {
				mockDoer := mocks.NewMockDoer(t)
				if tt.setupMock != nil {
					tt.setupMock(mockDoer)
				}

				fetcher, err := fetch.NewFetcher(mockDoer, 2)
				require.NoError(t, err)

				pages, err := fetcher.Fetch(t.Context(), tt.urls)

				if tt.wantErr != nil {
					require.Error(t, err)
					assert.ErrorIs(t, err, tt.wantErr)
					assert.Nil(t, pages)
					return
				}

				require.NoError(t, err)
				require.Len(t, pages, len(tt.wantBody))
				for i, page := range pages {
					assert.Equal(t, tt.urls[i], page.URL)
					assert.Equal(t, tt.wantBody[i], string(page.Body))
				}
			})
		})
	}
}

func TestNewFetcher_Validation(t *testing.T) {
	tests := []struct {
		name     string
		makeDoer func(t *testing.T) fetch.Doer
		limit    int
		wantErr  error
	}{
		{
			name: "error - missing doer",
			makeDoer: func(t *testing.T) fetch.Doer {
				return nil
			},
			limit:   1,
			wantErr: fetch.ErrMissingDoer,
		},
		{
			name: "error - invalid limit",
			makeDoer: func(t *testing.T) fetch.Doer {
				return mocks.NewMockDoer(t)
			},
			limit:   0,
			wantErr: fetch.ErrInvalidLimit,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			fetcher, err := fetch.NewFetcher(tt.makeDoer(t), tt.limit)
			assert.ErrorIs(t, err, tt.wantErr)
			assert.Nil(t, fetcher)
		})
	}
}
