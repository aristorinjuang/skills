// Command fetch demonstrates bounded concurrent fetching against the
// public Go site. It needs network access; the tests do not.
package main

import (
	"context"
	"fmt"
	"net/http"
	"os"
	"time"

	"example.com/concurrency/fetch"
)

func main() {
	client := &http.Client{Timeout: 10 * time.Second}
	fetcher, err := fetch.NewFetcher(client, 4)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(2)
	}

	urls := []string{"https://go.dev/", "https://pkg.go.dev/", "https://go.dev/doc/"}
	pages, err := fetcher.Fetch(context.Background(), urls)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	for _, page := range pages {
		fmt.Printf("%s: %d bytes\n", page.URL, len(page.Body))
	}
}
