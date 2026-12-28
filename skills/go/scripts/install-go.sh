#!/usr/bin/env bash
# install-go.sh — download one Go toolchain from go.dev/dl, verify its
# SHA-256 against go.dev's published sum, and extract it into ~/sdk.
# Works for any released version, including legacy ones (the checksum feed
# is fetched with include=all).
#
# Run by the USER. An agent only previews it with --dry-run (no network, no
# writes) and prints the real command — see references/install.md.
#
# Usage:
#   scripts/install-go.sh <go1.27.5> [--dry-run]
#
# Safety contract (see references/install.md):
#   - talks only to go.dev/dl and dl.google.com, both operated by the Go
#     project (archive download + the ?mode=json&include=all feed that
#     publishes each file's SHA-256)
#   - verifies the archive against go.dev's published sum before extracting
#   - refuses to overwrite an existing ~/sdk/<version>
#   - never uses sudo, never touches /usr/local/go or shell files;
#     it prints the commands the USER runs to finish the install
set -euo pipefail

usage() {
  cat <<'EOF'
install-go.sh <go1.27.5> [--dry-run]

Downloads https://go.dev/dl/<version>.<os>-<arch>.tar.gz, verifies its
SHA-256 against the published sum in go.dev's JSON feed (include=all, so
legacy versions work), extracts into ~/sdk/<version>,
and prints the remaining commands for the user to run.
EOF
}

VERSION="" DRY_RUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'install-go.sh: unknown option: %s\n' "$1" >&2; exit 2 ;;
    *)
      [ -z "$VERSION" ] || { printf 'install-go.sh: exactly one version required\n' >&2; exit 2; }
      VERSION="$1"; shift ;;
  esac
done

if [ -z "$VERSION" ]; then
  printf 'install-go.sh: version required, e.g. go1.27.5\n\n' >&2
  usage >&2
  exit 2
fi
if ! grep -Eq '^go[0-9]+\.[0-9]+\.[0-9]+$' <<< "$VERSION"; then
  printf 'install-go.sh: version must look like go1.27.5 (got "%s")\n' "$VERSION" >&2
  exit 2
fi

# Platform: prefer `go env` when a Go already exists, else uname mapping.
if command -v go >/dev/null 2>&1; then
  GOOS="$(go env GOOS)"
  GOARCH="$(go env GOARCH)"
else
  case "$(uname -s)" in
    Linux) GOOS=linux ;;
    Darwin) GOOS=darwin ;;
    *) printf 'install-go.sh: unsupported OS "%s" — install manually from https://go.dev/dl/\n' "$(uname -s)" >&2; exit 1 ;;
  esac
  case "$(uname -m)" in
    x86_64|amd64) GOARCH=amd64 ;;
    aarch64|arm64) GOARCH=arm64 ;;
    *) printf 'install-go.sh: unsupported arch "%s" — install manually from https://go.dev/dl/\n' "$(uname -m)" >&2; exit 1 ;;
  esac
fi

DEST="$HOME/sdk/$VERSION"
FILENAME="${VERSION}.${GOOS}-${GOARCH}.tar.gz"
BASE="https://go.dev/dl/${FILENAME}"
JSON_URL='https://go.dev/dl/?mode=json&include=all'

print_user_steps() {
  cat <<EOF
Done. Now run these yourself — this script never touches system paths:

  # 1. Point /usr/local/go at the new toolchain (check first that
  #    /usr/local/go is a symlink or absent: ls -ld /usr/local/go):
  sudo ln -sfn "$DEST" /usr/local/go

  # 2. Verify (bundled toolchain, ignoring any project go lines):
  GOTOOLCHAIN=local go version

  # 3. PATH, if not already set up (references/install.md section 4):
  #    export PATH="\$GOROOT/bin:\$PATH"
EOF
}

if [ -e "$DEST" ]; then
  printf 'install-go.sh: %s already exists — refusing to overwrite.\n' "$DEST" >&2
  printf 'To use it: scripts/switch-go-version.sh %s\n' "$VERSION" >&2
  exit 1
fi

if [ "$DRY_RUN" = 1 ]; then
  printf 'dry-run: would download %s\n' "$BASE"
  printf 'dry-run: would verify against the %s entry in %s\n' "$FILENAME" "$JSON_URL"
  printf 'dry-run: would extract into   %s\n' "$DEST"
  print_user_steps
  exit 0
fi

for dep in curl tar; do
  command -v "$dep" >/dev/null 2>&1 || { printf 'install-go.sh: required command not found: %s\n' "$dep" >&2; exit 1; }
done
if command -v sha256sum >/dev/null 2>&1; then
  sha256_of() { sha256sum "$1" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha256_of() { shasum -a 256 "$1" | awk '{print $1}'; }
else
  printf 'install-go.sh: need sha256sum or shasum to verify the download\n' >&2
  exit 1
fi

ARCHIVE="$(mktemp)"
SUMS="$(mktemp)"
STAGE=""
trap 'rm -f "$ARCHIVE" "$SUMS"; [ -z "$STAGE" ] || rm -rf "$STAGE"' EXIT

printf 'downloading %s\n' "$BASE"
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --output "$ARCHIVE" "$BASE"
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --output "$SUMS" "$JSON_URL"

EXPECTED="$(awk -v f="$FILENAME" '
  index($0, "\"" f "\"") { found=1; next }
  found && index($0, "\"sha256\"") {
    line=$0
    sub(/.*"sha256"[[:space:]]*:[[:space:]]*"/, "", line)
    sub(/".*/, "", line)
    print line
    exit
  }' "$SUMS")"
ACTUAL="$(sha256_of "$ARCHIVE")"
if [ "${#EXPECTED}" -ne 64 ]; then
  printf 'install-go.sh: unexpected checksum file content; refusing\n' >&2
  exit 1
fi
if [ "$EXPECTED" != "$ACTUAL" ]; then
  printf 'install-go.sh: SHA-256 mismatch — refusing to extract.\n  expected %s\n  got      %s\n' "$EXPECTED" "$ACTUAL" >&2
  exit 1
fi
printf 'checksum verified (%s)\n' "$EXPECTED"

# Extract into a staging directory and rename into place only on success,
# so a failed download/extract never leaves a partial install that blocks
# a retry with "already exists".
mkdir -p "$HOME/sdk"
STAGE="$HOME/sdk/.tmp-$VERSION-$$"
mkdir "$STAGE"
tar -xzf "$ARCHIVE" -C "$STAGE" --strip-components=1

[ -x "$STAGE/bin/go" ] || { printf 'install-go.sh: %s missing after extract\n' "$STAGE/bin/go" >&2; exit 1; }
if [ -e "$DEST" ]; then
  printf 'install-go.sh: %s appeared during install — refusing to move staging over it\n' "$DEST" >&2
  exit 1
fi
mv "$STAGE" "$DEST"
STAGE=""
"$DEST/bin/go" version
printf 'installed into %s\n\n' "$DEST"
print_user_steps
