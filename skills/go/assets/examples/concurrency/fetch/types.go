package fetch

import "errors"

var (
	// ErrInvalidLimit is returned when a Pool limit is less than 1.
	ErrInvalidLimit = errors.New("fetch pool limit must be at least 1")
	// ErrMissingDoer is returned when a Fetcher is created without a Doer.
	ErrMissingDoer = errors.New("fetch requires a Doer")
	// ErrUnexpectedStatus is returned when a response is not 2xx.
	ErrUnexpectedStatus = errors.New("unexpected HTTP status")
	// ErrBodyTooLarge is returned when a response body exceeds the limit.
	ErrBodyTooLarge = errors.New("response body too large")
)

// Page is one fetched URL and its body.
type Page struct {
	URL  string
	Body []byte
}
