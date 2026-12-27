#!/usr/bin/env bash
# new-project.sh — scaffold a new Go project from this skill's templates,
# then verify it (gofmt, vet, tests, stylecheck) before declaring done.
#
# Usage:
#   scripts/new-project.sh <module-path> [target-dir] [--no-vendor-checker]
#
# Example:
#   scripts/new-project.sh example.com/myapp
#   scripts/new-project.sh github.com/you/myapp ~/projects/myapp
#
# The scaffolded code is the compiling Widget exemplar from templates/:
# rename or delete it as the project grows. The script refuses a
# non-empty target directory and never overwrites existing files.
set -euo pipefail

usage() {
  cat <<'EOF'
new-project.sh <module-path> [target-dir] [--no-vendor-checker]

Scaffolds a single-module project from templates/ (Widget domain +
handlers + Makefile/Taskfile, lint and mock configs, CI, AGENTS.md),
optionally vendors scripts/stylecheck into tools/stylecheck, then runs
gofmt/vet/test/stylecheck verification. Next steps printed at the end:
make lint && make vulncheck.
EOF
}

MODULE="" DIR="" VENDOR=1
while [ $# -gt 0 ]; do
  case "$1" in
    --no-vendor-checker) VENDOR=0; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'new-project.sh: unknown option: %s\n' "$1" >&2; exit 2 ;;
    *)
      if [ -z "$MODULE" ]; then MODULE="$1";
      elif [ -z "$DIR" ]; then DIR="$1";
      else printf 'new-project.sh: too many arguments\n' >&2; exit 2; fi
      shift ;;
  esac
done

if [ -z "$MODULE" ]; then
  printf 'new-project.sh: module path required, e.g. example.com/myapp\n\n' >&2
  usage >&2
  exit 2
fi
if ! grep -Eq '^[A-Za-z0-9][A-Za-z0-9._/-]*$' <<< "$MODULE"; then
  printf 'new-project.sh: invalid module path "%s"\n' "$MODULE" >&2
  exit 2
fi

PROJECT="$(basename "$MODULE")"
[ -n "$DIR" ] || DIR="$PROJECT"

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
SKILL_ROOT="$(dirname "$SCRIPT_DIR")"
TEMPLATES="$SKILL_ROOT/templates"

for dep in go sed; do
  command -v "$dep" >/dev/null 2>&1 || { printf 'new-project.sh: required command not found: %s\n' "$dep" >&2; exit 1; }
done
[ -d "$TEMPLATES" ] || { printf 'new-project.sh: templates not found at %s\n' "$TEMPLATES" >&2; exit 1; }

if [ -e "$DIR" ] && [ -n "$(ls -A "$DIR" 2>/dev/null)" ]; then
  printf 'new-project.sh: %s exists and is not empty — refusing to overwrite\n' "$DIR" >&2
  exit 1
fi

PKG="widget"
NAME="Widget"
HANDLER_PKG="handlers"
DOMAIN_PATH="$MODULE/internal/domain/$PKG"
HANDLER_PATH="$MODULE/internal/api/handlers"

# copy_template <template> <destination>: substitute only this skill's
# tokens. Mockery's and Taskfile's own {{...}} variables are untouched
# (see templates/README.md).
copy_template() {
  src="$TEMPLATES/$1"
  dst="$2"
  mkdir -p "$(dirname "$dst")"
  sed -E \
    -e "s|\{\{\.HandlerModulePath\}\}|$HANDLER_PATH|g" \
    -e "s|\{\{\.ModulePath\}\}|$DOMAIN_PATH|g" \
    -e "s|\{\{\.HandlerPackage\}\}|$HANDLER_PKG|g" \
    -e "s|\{\{\.Package\}\}|$PKG|g" \
    -e "s|\{\{\.Name\}\}|$NAME|g" \
    -e "s|\{\{\.Module\}\}|$MODULE|g" \
    -e "s|\{\{\.Project\}\}|$PROJECT|g" \
    "$src" > "$dst"
  printf '  %s\n' "$dst"
}

# From here on the scaffold is partially written: name the retry path.
rc=0
trap 'rc=$?; [ "$rc" = 0 ] || printf "new-project.sh: scaffold incomplete — delete %s to retry\n" "$DIR" >&2' EXIT

mkdir -p "$DIR"
cd "$DIR"

printf 'scaffolding %s in %s\n' "$MODULE" "$PWD"
go mod init "$MODULE" >/dev/null

# Pin the go/toolchain lines to the toolchain in use: `go mod init` on
# Go 1.26+ deliberately defaults one release back for compatibility.
FULL_VERSION="$(go version | awk '{print $3}')"
LANG_VERSION="$(printf '%s' "$FULL_VERSION" | sed -E 's/^go([0-9]+\.[0-9]+).*/\1/')"
go mod edit -go="$LANG_VERSION" -toolchain="$FULL_VERSION"

printf 'templates:\n'
copy_template "types.go.tmpl" "internal/domain/$PKG/types.go"
copy_template "repository.go.tmpl" "internal/domain/$PKG/repository.go"
copy_template "service.go.tmpl" "internal/domain/$PKG/service.go"
copy_template "service_test.go.tmpl" "internal/domain/$PKG/service_test.go"
copy_template "benchmark_test.go.tmpl" "internal/domain/$PKG/benchmark_test.go"
copy_template "handler.go.tmpl" "internal/api/handlers/handler.go"
copy_template "handler_test.go.tmpl" "internal/api/handlers/handler_test.go"
copy_template "Makefile.tmpl" "Makefile"
copy_template "Taskfile.yml.tmpl" "Taskfile.yml"
copy_template ".golangci.yml.tmpl" ".golangci.yml"
copy_template ".mockery.yml.tmpl" ".mockery.yml"
copy_template "ci.yml.tmpl" ".github/workflows/ci.yml"
copy_template "AGENTS.md.tmpl" "AGENTS.md"

if [ "$VENDOR" = 1 ]; then
  mkdir -p tools
  cp -R "$SKILL_ROOT/scripts/stylecheck" tools/stylecheck
  rm -f tools/stylecheck/go.sum
  printf 'vendored stylecheck: tools/stylecheck\n'
fi

# Sync the toolchain pins to the toolchain in use, generate the mocks the
# template tests expect (mockery version must match MOCKERY_VERSION in the
# Makefile), and tidy again for the testify/mock dependency they import.
sed -E "s|^(GOTOOLCHAIN_VERSION := ).*|\1$FULL_VERSION|" Makefile > Makefile.tmp && mv Makefile.tmp Makefile
sed -E "s|^([[:space:]]*GOTOOLCHAIN_VERSION: ).*|\1$FULL_VERSION|" Taskfile.yml > Taskfile.yml.tmp && mv Taskfile.yml.tmp Taskfile.yml

# Generate mocks BEFORE the first tidy: the template tests already import
# the mocks packages, so tidy would fail trying to resolve them remotely.
GOTOOLCHAIN="$FULL_VERSION" go run github.com/vektra/mockery/v3@v3.8.1
go mod tidy

printf '\nverifying scaffold...\n'
unformatted="$(gofmt -l .)"
if [ -n "$unformatted" ]; then
  printf 'new-project.sh: gofmt reports unformatted files:\n%s\n' "$unformatted" >&2
  exit 1
fi
go vet ./...
go test ./...
if [ "$VENDOR" = 1 ]; then
  (cd tools/stylecheck && go run ./cmd/stylecheck ../..)
fi

cat <<EOF

scaffold ready in $PWD (module $MODULE, toolchain $FULL_VERSION).
The Widget exemplar under internal/ is a compiling starting point —
rename it to your domain or delete it.

Next steps:
  make lint        # golangci-lint + modernize + stylecheck (downloads pinned tools)
  make vulncheck   # vulnerability scan
  make mock        # generate mocks once interfaces change
If the toolchain line above is newer than GOTOOLCHAIN_VERSION in the
Makefile, update that pin to match go.mod.
EOF
