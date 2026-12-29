#!/usr/bin/env bash
# new-slicing.sh — scaffold a /web-slicing run under <project-root>/docs/slicing/.
#
# Usage:
#   scripts/new-slicing.sh <project-root> [--create-docs] [--reset-state]
#                          [--dry-run|--list]
#
# Creates (never overwrites existing files except state.md with
# --reset-state):
#   state.md              the active slicing run's stage / next-action record
#   ledger.md             every Figma node: sliced / new / changed / removed
#   evidence/.gitkeep     exports and pixel diffs (git-ignored whole dir)
# If the project has no docs/ folder the script stops: ask the user where
# artifacts should live, or re-run with --create-docs.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

ROOT="" CREATE_DOCS=0 RESET_STATE=0 LIST=0
while [ $# -gt 0 ]; do
  case "$1" in
    --create-docs) CREATE_DOCS=1; shift ;;
    --reset-state) RESET_STATE=1; shift ;;
    --dry-run|--list) LIST=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'new-slicing.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$ROOT" ]; then ROOT="$1"; shift
      else printf 'new-slicing.sh: unexpected argument: %s\n\n' "$1" >&2; usage >&2; exit 2
      fi ;;
  esac
done
[ -n "$ROOT" ] || { usage >&2; exit 2; }
[ -d "$ROOT" ] || { printf 'new-slicing.sh: not a directory: %s\n' "$ROOT" >&2; exit 1; }

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)"
TEMPLATES="$SCRIPT_DIR/../templates"
DOCS="$ROOT/docs"
SLICING="$DOCS/slicing"

for t in slicing-state.md slicing-ledger.md; do
  [ -f "$TEMPLATES/$t" ] || { printf 'new-slicing.sh: template not found: %s\n' "$TEMPLATES/$t" >&2; exit 1; }
done

TARGET="$(printf '%s' "${ROOT%/}" | sed -e 's#.*/##' -e 's#[^A-Za-z0-9._-]#-#g')"
[ -n "$TARGET" ] || TARGET="target"
ISO_DATE="$(date +%Y-%m-%d)"

if [ "$LIST" = 1 ]; then
  printf '%s -> %s\n' "$TEMPLATES/slicing-state.md" "$SLICING/state.md"
  printf '%s -> %s\n' "$TEMPLATES/slicing-ledger.md" "$SLICING/ledger.md"
  printf '(mkdir) %s/evidence/\n' "$SLICING"
  printf '(dry run — nothing created)\n'
  exit 0
fi

if [ ! -d "$DOCS" ]; then
  if [ "$CREATE_DOCS" = 1 ]; then
    mkdir -p "$DOCS" || exit 1
  else
    printf 'new-slicing.sh: no docs/ folder in %s\n' "$ROOT" >&2
    printf 'Ask the user where the slicing artifacts should live. To create docs/ here, re-run with --create-docs.\n' >&2
    exit 1
  fi
fi

if [ -e "$SLICING/state.md" ] && [ "$RESET_STATE" != 1 ]; then
  printf 'new-slicing.sh: %s/state.md already exists — a slicing run state file is present.\n' "$SLICING" >&2
  printf 'Nothing was changed. To start a new run, re-run with --reset-state (the ledger is kept).\n' >&2
  printf 'To continue it, just resume it — the web skill reads state.md first.\n' >&2
  exit 1
fi

fill() {
  # $1 template, $2 dest
  sed -e "s|{{TARGET}}|$TARGET|g" \
      -e "s|{{DATE_ISO}}|$ISO_DATE|g" \
      "$1" > "$2"
}

mkdir -p "$SLICING/evidence" || exit 1
created=""
if [ ! -e "$SLICING/ledger.md" ]; then
  fill "$TEMPLATES/slicing-ledger.md" "$SLICING/ledger.md" || exit 1
  created="$created  docs/slicing/ledger.md
"
fi
: > "$SLICING/evidence/.gitkeep"
fill "$TEMPLATES/slicing-state.md" "$SLICING/state.md" || exit 1
created="$created  docs/slicing/state.md
"

# Raw exports/diffs stay out of git.
if [ -d "$ROOT/.git" ] || [ -f "$ROOT/.git" ] || [ -f "$ROOT/.gitignore" ]; then
  LINE="docs/slicing/evidence/"
  if ! grep -qxF "$LINE" "$ROOT/.gitignore" 2>/dev/null; then
    printf '\n# Slicing raw exports and diffs\n%s\n' "$LINE" >> "$ROOT/.gitignore"
    created="$created  .gitignore: added $LINE
"
  fi
fi

printf 'Slicing run scaffolded in %s (target: %s, date: %s)\n\n' "$ROOT" "$TARGET" "$ISO_DATE"
printf 'Created:\n%s' "$created"
printf 'Next: confirm Figma MCP access with the user, enumerate the file, and diff against docs/slicing/ledger.md (references/slicing.md).\n'
exit 0
