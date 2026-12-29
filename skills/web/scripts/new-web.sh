#!/usr/bin/env bash
# new-web.sh — scaffold a static web front-end from this skill's templates.
#
# Usage:
#   scripts/new-web.sh <target-dir> [--with-vite-ts]
#                      [--dry-run|--list] [--force]
#
# Copies templates/ into <target-dir>:
#   base.css  app.css  index.html  fonts.css  README.md
# Refuses a non-empty target and never overwrites a differing file unless
# --force is given (identical files are left unchanged). --dry-run/--list
# prints the mapping and copies nothing.
#
# --with-vite-ts does not run any installer: it prints the exact pinned
# commands for the user to create the Vite + TypeScript variant next to
# (or instead of) the static scaffold.
#
# Exit codes: 0 = scaffolded or listed, 1 = refused (non-empty/differing
# target or missing template), 2 = usage error.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

TARGET="" WITH_VITE=0 LIST=0 FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --with-vite-ts) WITH_VITE=1; shift ;;
    --list|--dry-run) LIST=1; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'new-web.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$TARGET" ]; then TARGET="$1"; shift
      else printf 'new-web.sh: unexpected argument: %s\n\n' "$1" >&2; usage >&2; exit 2
      fi ;;
  esac
done
[ -n "$TARGET" ] || { printf 'new-web.sh: target directory required\n\n' >&2; usage >&2; exit 2; }

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)"
TEMPLATES="$SCRIPT_DIR/../templates"

PAIRS="base.css base.css
app.css app.css
index.html index.html
app.js app.js
fonts.css fonts.css
README.md README.md"

while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  [ -f "$TEMPLATES/$src" ] || { printf 'new-web.sh: template not found: %s\n' "$TEMPLATES/$src" >&2; exit 1; }
done <<< "$PAIRS"

# Non-empty target without --force: refuse before touching anything.
if [ -e "$TARGET" ] && [ -d "$TARGET" ] && [ -n "$(ls -A "$TARGET" 2>/dev/null)" ] && [ "$FORCE" != 1 ] && [ "$LIST" != 1 ]; then
  printf 'new-web.sh: %s exists and is not empty — refusing to overwrite.\n' "$TARGET" >&2
  printf 'Re-run with --force to copy only the template destinations (differing files are refused unless --force), or pick an empty directory.\n' >&2
  exit 1
fi

PRESENT="" CONFLICTS=""
while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  PRESENT="$PRESENT$src $dst
"
  if [ -e "$TARGET/$dst" ] && ! cmp -s -- "$TEMPLATES/$src" "$TARGET/$dst"; then
    CONFLICTS="$CONFLICTS$TARGET/$dst
"
  fi
done <<< "$PAIRS"

if [ "$LIST" = 1 ]; then
  printf '%s' "$PRESENT" | while IFS=' ' read -r src dst; do
    [ -n "$src" ] || continue
    note=""
    if [ -e "$TARGET/$dst" ]; then
      if cmp -s -- "$TEMPLATES/$src" "$TARGET/$dst"; then note=" (identical — unchanged)"
      else note=" (differs — needs --force)"; fi
    fi
    printf '%s -> %s%s\n' "$TEMPLATES/$src" "$TARGET/$dst" "$note"
  done
  printf '\n(dry run — nothing copied)\n'
  [ "$WITH_VITE" = 1 ] && printf 'with-vite-ts: prints the pinned Vite commands at the end; installs nothing.\n'
  exit 0
fi

if [ -n "$CONFLICTS" ] && [ "$FORCE" != 1 ]; then
  printf 'new-web.sh: refusing to overwrite differing files:\n%s' "$CONFLICTS" >&2
  printf 'Re-run with --force to overwrite them.\n' >&2
  exit 1
fi

mkdir -p "$TARGET" || exit 1
printf '%s' "$PRESENT" | while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  if [ -e "$TARGET/$dst" ] && cmp -s -- "$TEMPLATES/$src" "$TARGET/$dst"; then
    printf 'unchanged %s\n' "$TARGET/$dst"
  elif [ -e "$TARGET/$dst" ]; then
    cp -- "$TEMPLATES/$src" "$TARGET/$dst" || exit 1
    printf 'updated %s\n' "$TARGET/$dst"
  else
    cp -- "$TEMPLATES/$src" "$TARGET/$dst" || exit 1
    printf 'created %s\n' "$TARGET/$dst"
  fi
done || exit 1

cat <<EOF

Scaffold ready in $TARGET (base.css + app.css + specimen index.html).
Next steps (run them yourself; this script installs nothing):
  1. Set the brand tokens at the top of app.css (colors, fonts).
  2. Delete the app.css example components your project does not use.
  3. Serve and test the typography:
       python3 -m http.server --directory "$TARGET" 8000
       open http://localhost:8000/ and check it at phone widths too.
  4. Replace the specimen image with WebP renditions:
       scripts/to-webp.sh <image>
  5. Run the UI tests (references/ui-tests.md) before calling it done.
EOF

if [ "$WITH_VITE" = 1 ]; then
  cat <<'EOF'

Vite + TypeScript variant (prints only — run yourself, pin recorded in
the generated package.json; adjust the version deliberately):
  npm create vite@<exact-create-vite-version> -- --template vanilla-ts my-web-app
  cd my-web-app && npm install
  # then copy base.css/app.css from this scaffold over the Vite defaults,
  # keep the exact devDependency versions npm wrote, and build with:
  npm run build
EOF
fi
exit 0
