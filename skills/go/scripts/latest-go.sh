#!/usr/bin/env bash
# latest-go.sh — is this machine (and the cwd project, if any) on the
# latest stable Go?
#
# Daily cadence: the network check runs at most once per local day per
# machine. The result is cached in
#   ${XDG_CACHE_HOME:-~/.cache}/go-skill/latest-check
# so running this at the start of every session is cheap: same-day runs
# print "already checked today" and make no network call. --force always
# re-checks. Nothing is installed or changed.
#
# Usage:
#   scripts/latest-go.sh [--force] [--json]
#
# Exit codes: 0 = bundled toolchain is latest (project pins agree),
#             1 = an update is available (see output), 2 = usage/network error.
set -u

usage() {
  cat <<'EOF'
latest-go.sh [--force] [--json]
  --force  re-check now, ignoring today's cached result
  --json   machine-readable output
EOF
}

FORCE=0 JSON=0
while [ $# -gt 0 ]; do
  case "$1" in
    --force) FORCE=1; shift ;;
    --json) JSON=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'latest-go.sh: unknown option: %s\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/go-skill"
STATE_FILE="$CACHE_DIR/latest-check"
TODAY="$(date +%F)"

# version_gt A B: true when A > B (both like go1.27.5 or 1.27.5).
version_gt() {
  a="${1#go}"; b="${2#go}"
  [ "$a" != "$b" ] && [ "$(printf '%s\n%s\n' "$a" "$b" | sort -V | tail -1)" = "$a" ]
}

bundled=""
if command -v go >/dev/null 2>&1; then
  bundled="$(GOTOOLCHAIN=local go version 2>/dev/null | awk '{print $3}')"
fi

checked_today=0
latest=""
state_latest=""
if [ "$FORCE" = 0 ] && [ -f "$STATE_FILE" ]; then
  state_date="$(sed -n 's/^date=//p' "$STATE_FILE" | head -1)"
  state_latest="$(sed -n 's/^latest=//p' "$STATE_FILE" | head -1)"
  if [ "$state_date" = "$TODAY" ] && [ -n "$state_latest" ]; then
    checked_today=1
    latest="$state_latest"
  fi
fi

network_error=0
if [ "$checked_today" = 0 ]; then
  # Resolve through the configured GOPROXY: works behind mirrors, and
  # respects GOPRIVATE/proxy settings the user already chose.
  latest="$(GOTOOLCHAIN=local go list -m -json go@latest 2>/dev/null | sed -n 's/.*"Version": *"\([^"]*\)".*/go\1/p' | head -1)"
  if [ -z "$latest" ]; then
    # Fallback: go.dev's release feed (redirects stay on Go project hosts).
    latest="$(curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 'https://go.dev/dl/?mode=json' 2>/dev/null | grep -m1 '"version"' | sed -E 's/.*"version": "([^"]+)".*/\1/')"
  fi
  if [ -z "$latest" ]; then
    network_error=1
  else
    mkdir -p "$CACHE_DIR" 2>/dev/null && {
      printf 'date=%s\nlatest=%s\nbundled=%s\n' "$TODAY" "$latest" "$bundled" > "$STATE_FILE"
    } || true
  fi
fi

# Project pins (cwd go.mod / Makefile), when present.
proj_go="" proj_toolchain="" make_pin=""
if [ -f go.mod ]; then
  proj_go="$(sed -n 's/^go //p' go.mod | head -1)"
  proj_toolchain="$(sed -n 's/^toolchain //p' go.mod | head -1)"
fi
if [ -f Makefile ]; then
  make_pin="$(sed -n 's/^GOTOOLCHAIN_VERSION[[:space:]]*:= *\(go[0-9][^[:space:]]*\).*/\1/p' Makefile | head -1)"
fi

update_available=0
if [ -n "$bundled" ] && [ -n "$latest" ] && version_gt "$latest" "$bundled"; then
  update_available=1
fi
if [ -n "$proj_toolchain" ] && [ -n "$latest" ] && version_gt "$latest" "$proj_toolchain"; then
  update_available=1
fi
if [ -n "$make_pin" ] && [ -n "$latest" ] && version_gt "$latest" "$make_pin"; then
  update_available=1
fi

if [ "$JSON" = 1 ]; then
  printf '{"checked_today":%s,"forced":%s,"latest":"%s","bundled":"%s","go_mod_go":"%s","go_mod_toolchain":"%s","makefile_pin":"%s","update_available":%s,"network_error":%s}\n' \
    "$([ "$checked_today" = 1 ] && echo true || echo false)" \
    "$([ "$FORCE" = 1 ] && echo true || echo false)" \
    "$latest" "$bundled" "$proj_go" "$proj_toolchain" "$make_pin" \
    "$([ "$update_available" = 1 ] && echo true || echo false)" \
    "$([ "$network_error" = 1 ] && echo true || echo false)"
else
  if [ "$checked_today" = 1 ]; then
    printf 'latest Go: %s (already checked today — no network call; use --force to re-check)\n' "$latest"
  elif [ "$network_error" = 1 ]; then
    printf 'latest-go.sh: could not resolve the latest Go release (network/proxy problem)\n' >&2
  else
    printf 'latest Go release: %s\n' "$latest"
  fi
  [ -n "$bundled" ] && printf 'bundled toolchain: %s\n' "$bundled"
  [ -n "$proj_go" ] && printf 'project go directive: %s\n' "$proj_go"
  [ -n "$proj_toolchain" ] && printf 'project toolchain pin: %s\n' "$proj_toolchain"
  [ -n "$make_pin" ] && printf 'Makefile GOTOOLCHAIN_VERSION: %s\n' "$make_pin"
  if [ "$update_available" = 1 ]; then
    printf '\nAn update is available. Offer it (never bump unasked):\n'
    printf '  machine:  scripts/install-go.sh %s, then switch-go-version.sh %s\n' "$latest" "$latest"
    printf '  project:  go get go@%s && go mod tidy && make test && make vulncheck\n' "${latest#go}"
    printf '            then update GOTOOLCHAIN_VERSION pins (Makefile/Taskfile) to %s\n' "$latest"
  elif [ "$network_error" = 0 ]; then
    printf '\nUp to date.\n'
  fi
fi

[ "$network_error" = 1 ] && exit 2
[ "$update_available" = 1 ] && exit 1
exit 0
