#!/usr/bin/env bash
# check-prereqs.sh — detect Go installs, environment, and tools.
#
# Usage:
#   scripts/check-prereqs.sh [--json] [--strict] [--versions]
#
# Read-only: installs nothing, changes nothing, uses no network.
# Exit codes: 0 = required tool (go) present, 1 = required missing
#             (or recommended missing under --strict), 2 = usage error.
set -u

usage() {
  cat <<'EOF'
check-prereqs.sh [--json] [--strict] [--versions]

  --json      machine-readable output
  --strict    exit 1 when a recommended tool is missing too
  --versions  capture each present tool's version string
  -h, --help  this text
EOF
}

JSON=0 STRICT=0 VERSIONS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --json) JSON=1; shift ;;
    --strict) STRICT=1; shift ;;
    --versions) VERSIONS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'check-prereqs.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

json_escape() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\r\n'
}

req_missing=0 rec_missing=0 opt_missing=0
rows="" jrows=""

# id|command|tier|version-arg|purpose|install hint (pinned, official module)
while IFS='|' read -r id cmd tier varg purpose install; do
  [ -z "$id" ] && continue
  case "$id" in \#*) continue ;; esac
  version=""
  if command -v "$cmd" >/dev/null 2>&1; then
    status="ok"; detail="$(command -v "$cmd")"
    if [ "$VERSIONS" = 1 ] && [ "$varg" != "-" ]; then
      version="$("$cmd" "$varg" </dev/null 2>/dev/null | grep -m1 '[[:alnum:]]' | cut -c1-70 | tr -d '\r')"
    fi
  else
    status="missing"; detail="$install"
    case "$tier" in
      required) req_missing=$((req_missing + 1)) ;;
      recommended) rec_missing=$((rec_missing + 1)) ;;
      optional) opt_missing=$((opt_missing + 1)) ;;
    esac
  fi
  if [ "$JSON" = 1 ]; then
    [ -n "$jrows" ] && jrows="$jrows,"
    jrows="$jrows{\"id\":\"$(json_escape "$id")\",\"status\":\"$status\",\"tier\":\"$tier\",\"purpose\":\"$(json_escape "$purpose")\",\"version\":\"$(json_escape "$version")\",\"detail\":\"$(json_escape "$detail")\"}"
  else
    line="$(printf '  %-8s %-11s %-16s %s' "$status" "$tier" "$cmd" "$purpose")"
    [ -n "$version" ] && line="$line  ($version)"
    rows="$rows$line
"
    if [ "$status" = missing ]; then
      rows="$rows$(printf '           install: %s' "$install")
"
    fi
  fi
done <<'TOOLS'
# id|command|tier|version-arg|purpose|install hint
go|go|required|version|Go toolchain|scripts/install-go.sh <version> — see references/install.md
gofmt|gofmt|required|-|Formatter (bundled with Go)|comes with the Go toolchain; install Go first
golangci-lint|golangci-lint|recommended|--version|Aggregated lint|go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.14.0
govulncheck|govulncheck|recommended|-version|Vulnerability scan|go install golang.org/x/vuln/cmd/govulncheck@v1.10.0
mockery|mockery|recommended|version|Generate testify mocks|go install github.com/vektra/mockery/v3@v3.8.1
gopls|gopls|optional|version|Language server|go install golang.org/x/tools/gopls@v0.24.0
dlv|dlv|optional|version|Debugger|go install github.com/go-delve/delve/cmd/dlv@v1.27.2
goimports|goimports|optional|-|Import fixing|go install golang.org/x/tools/cmd/goimports@v0.54.0
gofumpt|gofumpt|optional|-version|Strict formatter|go install mvdan.cc/gofumpt@v0.12.0
gotestsum|gotestsum|optional|--version|Test runner output|go install gotest.tools/gotestsum@v1.13.0
task|task|optional|--version|Taskfile runner|go install github.com/go-task/task/v3/cmd/task@v3.55.0
benchstat|benchstat|optional|-|Benchmark comparison|go install golang.org/x/perf/cmd/benchstat@<pinned-pseudo-version>
TOOLS

# Go environment + ~/sdk installs (human output; JSON keeps tools only).
if [ "$JSON" = 0 ]; then
  printf 'Go prerequisites\n\n'
  printf '%s' "$rows"
  printf '\nRequired: %d missing   Recommended: %d missing   Optional: %d missing\n' "$req_missing" "$rec_missing" "$opt_missing"

  printf '\nEnvironment:\n'
  if command -v go >/dev/null 2>&1; then
    printf '  go:        %s\n' "$(go version 2>/dev/null)"
    printf '  bundled:   %s\n' "$(GOTOOLCHAIN=local go version 2>/dev/null)"
    for var in GOROOT GOPATH GOTOOLCHAIN GOPROXY; do
      val="$(go env "$var" 2>/dev/null)"
      # A proxy URL may embed credentials: never print them.
      [ "$var" = GOPROXY ] && val="$(printf '%s' "$val" | sed -E 's#://[^/@]+@#://[redacted]@#g')"
      printf '  %-11s %s\n' "$var" "$val"
    done
  else
    printf '  go: not found on PATH\n'
  fi
  printf '  ~/sdk installs:'
  found_sdk=0
  for d in "$HOME"/sdk/go*; do
    [ -d "$d" ] || continue
    printf ' %s' "$(basename "$d")"
    found_sdk=1
  done
  [ "$found_sdk" = 0 ] && printf ' (none)'
  printf '\n'
  for mgr in brew mise asdf; do
    if command -v "$mgr" >/dev/null 2>&1; then
      printf '  version manager present: %s (%s)\n' "$mgr" "$(command -v "$mgr")"
    fi
  done
  if [ -e /usr/local/go ] && [ ! -L /usr/local/go ]; then
    printf '  NOTE: /usr/local/go is a real directory, not a symlink — package-manager install; do not delete it.\n'
  elif [ -L /usr/local/go ]; then
    printf '  /usr/local/go -> %s\n' "$(readlink /usr/local/go)"
  fi
else
  printf '{"required_missing":%d,"recommended_missing":%d,"optional_missing":%d,"tools":[%s]}\n' \
    "$req_missing" "$rec_missing" "$opt_missing" "$jrows"
fi

if [ "$req_missing" -gt 0 ]; then
  [ "$JSON" = 0 ] && printf '\nInstall Go first (references/install.md) — agent stops at instructions the user runs.\n'
  exit 1
fi
if [ "$rec_missing" -gt 0 ] && [ "$STRICT" = 1 ]; then
  [ "$JSON" = 0 ] && printf '\nRecommended tools are missing and --strict is set.\n'
  exit 1
fi
exit 0
