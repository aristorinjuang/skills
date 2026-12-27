#!/usr/bin/env bash
# switch-go-version.sh — verify an installed ~/sdk toolchain and print
# the exact commands for the USER to switch to it.
#
# Usage:
#   scripts/switch-go-version.sh <go1.27.5> [--dry-run]
#
# Changes nothing itself: no sudo, no symlink edits, no shell files.
# (See references/install.md sections 3 and 5.)
set -euo pipefail

usage() {
  cat <<'EOF'
switch-go-version.sh <go1.27.5> [--dry-run]

Verifies ~/sdk/<version> exists and runs, then prints the commands the
user runs to point /usr/local/go at it.
EOF
}

VERSION="" DRY_RUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'switch-go-version.sh: unknown option: %s\n' "$1" >&2; exit 2 ;;
    *)
      [ -z "$VERSION" ] || { printf 'switch-go-version.sh: exactly one version required\n' >&2; exit 2; }
      VERSION="$1"; shift ;;
  esac
done

if [ -z "$VERSION" ]; then
  printf 'switch-go-version.sh: version required, e.g. go1.27.5\n\n' >&2
  usage >&2
  exit 2
fi
if ! grep -Eq '^go[0-9]+\.[0-9]+\.[0-9]+$' <<< "$VERSION"; then
  printf 'switch-go-version.sh: version must look like go1.27.5 (got "%s")\n' "$VERSION" >&2
  exit 2
fi

DEST="$HOME/sdk/$VERSION"
if [ ! -x "$DEST/bin/go" ]; then
  printf 'switch-go-version.sh: %s/bin/go not found.\n' "$DEST" >&2
  printf 'Installed versions in ~/sdk:\n' >&2
  found=0
  for d in "$HOME"/sdk/go*; do
    [ -d "$d" ] || continue
    printf '  %s\n' "$d" >&2
    found=1
  done
  [ "$found" = 0 ] && printf '  (none — install one with scripts/install-go.sh <version>)\n' >&2
  exit 1
fi

printf 'found: %s\n' "$("$DEST/bin/go" version)"

if [ -L /usr/local/go ]; then
  printf 'current: /usr/local/go -> %s\n' "$(readlink /usr/local/go)"
elif [ -e /usr/local/go ]; then
  printf 'ERROR: /usr/local/go exists and is not a symlink (package-manager install).\n' >&2
  printf 'Do not delete it. Migrate manually per references/install.md, or keep using that install.\n' >&2
  exit 1
else
  printf 'current: /usr/local/go does not exist yet\n'
fi

if [ "$DRY_RUN" = 1 ]; then
  printf 'dry-run: would print the switch commands below; nothing was changed.\n\n'
fi

cat <<EOF
Run these yourself to switch to $VERSION:

  sudo ln -sfn "$DEST" /usr/local/go
  GOTOOLCHAIN=local go version     # must print $VERSION
  go version                       # inside a project this may switch higher (install.md section 6)
EOF
