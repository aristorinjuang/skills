// Command stylecheck enforces the Go file-layout contract
// (see the go skill's references/style.md). It walks a tree of .go files
// and reports every violation: errors (layout, test placement, more than
// one object per file) exit non-zero, warnings (file length, methods per
// object) are reported but never fail the run.
//
// Usage: stylecheck [flags] [root]
//
//	-max-objects N     method-bearing structs allowed per file (0=off, default 1)
//	-max-file-lines N  warn above N lines per file (0=off, default 500)
//	-max-methods N     warn above N methods per object (0=off, default 12)
//	-legacy-tests      in-package _test.go files warn instead of failing
package main

import (
	"flag"
	"fmt"
	"os"

	"stylecheck"
)

func main() {
	maxObjects := flag.Int("max-objects", stylecheck.DefaultMaxObjects, "method-bearing structs allowed per file (0 disables)")
	maxFileLines := flag.Int("max-file-lines", stylecheck.DefaultMaxFileLines, "warn on files longer than this many lines (0 disables)")
	maxMethods := flag.Int("max-methods", stylecheck.DefaultMaxMethods, "warn on objects with more methods than this (0 disables)")
	legacyTests := flag.Bool("legacy-tests", false, "in-package _test.go files warn instead of failing (adoption ratchet)")
	flag.Parse()

	root := "."
	if flag.NArg() > 0 {
		root = flag.Arg(0)
	}

	checker := stylecheck.NewChecker()
	checker.MaxObjects = *maxObjects
	checker.MaxFileLines = *maxFileLines
	checker.MaxMethods = *maxMethods
	checker.LegacyTests = *legacyTests

	findings, err := checker.CheckDir(root)
	if err != nil {
		fmt.Fprintf(os.Stderr, "stylecheck: %v\n", err)
		os.Exit(2)
	}
	for _, finding := range findings {
		fmt.Println(finding)
	}
	if len(findings) > 0 {
		warnings := stylecheck.CountWarnings(findings)
		fmt.Fprintf(os.Stderr, "stylecheck: %d error(s), %d warning(s)\n", len(findings)-warnings, warnings)
	}
	if stylecheck.HasErrors(findings) {
		os.Exit(1)
	}
}
