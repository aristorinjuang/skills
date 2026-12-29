#!/usr/bin/env bash
# minify-css.sh — minify one CSS file with a minifier you already have.
#
# Usage:
#   scripts/minify-css.sh <in.css> [out.css] [--dry-run] [--force]
#
# Default output: the twin of the input —
#   base.src.css -> base.css      app.css -> app.min.css
# Refuses to overwrite the input itself and refuses an existing output
# unless --force. The minified file is written via a temp file in the
# output directory, so a failed run never leaves a partial output.
#
# Minifier resolution (first found): ./node_modules/.bin/lightningcss,
# lightningcss on PATH, minify (tdewolff/minify) on PATH. When none is
# found the script prints the pinned install commands and exits 1 —
# it installs nothing itself.
#
# Exit codes: 0 = minified or listed, 1 = no minifier / refused / failed,
# 2 = usage error.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

IN="" OUT="" LIST=0 FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run|--list) LIST=1; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'minify-css.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$IN" ]; then IN="$1"
      elif [ -z "$OUT" ]; then OUT="$1"
      else printf 'minify-css.sh: unexpected argument: %s\n\n' "$1" >&2; usage >&2; exit 2
      fi
      shift ;;
  esac
done
[ -n "$IN" ] || { usage >&2; exit 2; }
[ -f "$IN" ] || { printf 'minify-css.sh: not a file: %s\n' "$IN" >&2; exit 1; }
case "$IN" in
  *.css) ;;
  *) printf 'minify-css.sh: input must be a .css file: %s\n' "$IN" >&2; exit 2 ;;
esac

if [ -z "$OUT" ]; then
  case "$IN" in
    *.src.css) OUT="${IN%.src.css}.css" ;;
    *)         OUT="${IN%.css}.min.css" ;;
  esac
fi
case "$OUT" in
  *.css) ;;
  *) printf 'minify-css.sh: output must be a .css file: %s\n' "$OUT" >&2; exit 2 ;;
esac
if [ "$IN" = "$OUT" ]; then
  printf 'minify-css.sh: refusing to overwrite the input source: %s\n' "$IN" >&2
  printf 'Name a different output (keep the readable source beside its minified twin).\n' >&2
  exit 1
fi

LIGHTNING=""
if [ -x "./node_modules/.bin/lightningcss" ]; then LIGHTNING="./node_modules/.bin/lightningcss"
elif command -v lightningcss >/dev/null 2>&1; then LIGHTNING="lightningcss"
fi
MINIFY=""
command -v minify >/dev/null 2>&1 && MINIFY="minify"

if [ -z "$LIGHTNING" ] && [ -z "$MINIFY" ]; then
  printf 'minify-css.sh: no CSS minifier found.\n' >&2
  printf 'Install one yourself and record the exact version in the project (never a floating tag):\n' >&2
  printf '  npm install --save-dev lightningcss@<exact-version>\n' >&2
  printf '  go install github.com/tdewolff/minify/v2/cmd/minify@<exact-version>\n' >&2
  printf 'Or use your framework bundler'\''s CSS minification and skip this script.\n' >&2
  exit 1
fi
if [ -n "$LIGHTNING" ]; then TOOL="lightningcss ($LIGHTNING)"; else TOOL="minify ($MINIFY)"; fi

if [ "$LIST" = 1 ]; then
  printf 'would minify: %s -> %s\n' "$IN" "$OUT"
  printf 'tool: %s\n' "$TOOL"
  printf 'input size: %s bytes\n' "$(wc -c < "$IN" | tr -d ' ')"
  exit 0
fi

if [ -e "$OUT" ] && [ "$FORCE" != 1 ]; then
  printf 'minify-css.sh: output exists: %s\n' "$OUT" >&2
  printf 'Re-run with --force to regenerate the minified twin.\n' >&2
  exit 1
fi

OUT_DIR="$(dirname -- "$OUT")"
mkdir -p "$OUT_DIR" || exit 1
TMP="$(mktemp "$OUT_DIR/.minify-css.tmp.XXXXXX")" || exit 1
trap 'rm -f -- "$TMP"' EXIT

if [ -n "$LIGHTNING" ]; then
  "$LIGHTNING" --minify -o "$TMP" "$IN" || exit 1
else
  "$MINIFY" -o "$TMP" "$IN" || exit 1
fi
[ -s "$TMP" ] || { printf 'minify-css.sh: minifier produced no output for %s\n' "$IN" >&2; exit 1; }
mv -- "$TMP" "$OUT" || exit 1
trap - EXIT

printf 'minified %s -> %s (%s bytes -> %s bytes, %s)\n' \
  "$IN" "$OUT" "$(wc -c < "$IN" | tr -d ' ')" "$(wc -c < "$OUT" | tr -d ' ')" "$TOOL"
exit 0
