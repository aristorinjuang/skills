#!/usr/bin/env bash
# check-html.sh — read-only source lint for the web skill's HTML rules.
#
# Usage:
#   scripts/check-html.sh <file|dir>...
#
# Walks .html/.htm/.gohtml files (directories recursively) and reports,
# with file:line, the source-level rules the DOM cannot see:
#   E_ENTITY   raw symbols that should be HTML entities (&copy; &mdash; …)
#   E_INLINE   inline style= attributes
#   E_HANDLER  inline event handlers (onclick= …) and javascript: URLs
#   E_IMG_ALT  <img> without alt
#   E_IMG_DIM  <img> without width/height (layout shift)
#   E_BLANK    target="_blank" without rel="noopener"
#   E_FONT_CDN third-party font CDN (fonts.googleapis.com / gstatic)
#   E_ICONFONT icon-font classes instead of SVG
#   E_SCRIPT   render-blocking <script src> (no defer/async/module)
#   W_EMOJI    emoji inside a button/link line (icons must be SVG)
#
# Multi-line tags are linted line by line, so an <img> whose attributes
# span lines can false-positive on dimensions — open the flagged line
# and judge. Project contracts (e.g. a test-asserted style="display:none"
# in a server template) are known exceptions: note them, do not churn.
#
# Exit codes: 0 = clean, 1 = findings, 2 = usage error / no files.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac
[ $# -gt 0 ] || { usage >&2; exit 2; }
for p in "$@"; do
  [ -e "$p" ] || { printf 'check-html.sh: no such file or directory: %s\n' "$p" >&2; exit 2; }
done

FINDINGS=0
report() { # file line code message text
  FINDINGS=$((FINDINGS + 1))
  printf '%s:%s: %s %s: %s\n' "$1" "$2" "$3" "$4" "$(printf '%s' "$5" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | cut -c1-120)"
}

lint_file() {
  local f="$1" line_no=0 line=""
  while IFS= read -r line || [ -n "$line" ]; do
    line_no=$((line_no + 1))

    # Raw symbols that belong in entities (source must stay ASCII-safe).
    if printf '%s' "$line" | grep -qE '©|®|™|—|–|“|”|‘|’|«|»|…|→|←|↑|↓|·|×|÷|≤|≥|±'; then
      report "$f" "$line_no" E_ENTITY "raw symbol, use an HTML entity" "$line"
    fi
    if printf '%s' "$line" | grep -qE ' style[[:space:]]*='; then
      report "$f" "$line_no" E_INLINE "inline style attribute" "$line"
    fi
    if printf '%s' "$line" | grep -qE ' on[a-z]+[[:space:]]*='; then
      report "$f" "$line_no" E_HANDLER "inline event handler" "$line"
    fi
    if printf '%s' "$line" | grep -qiE '(href|src)[[:space:]]*=[[:space:]]*["'\'']?[[:space:]]*javascript:'; then
      report "$f" "$line_no" E_HANDLER "javascript: URL" "$line"
    fi
    if printf '%s' "$line" | grep -qE '<img[[:space:]]'; then
      printf '%s' "$line" | grep -qE ' alt[[:space:]]*=' || report "$f" "$line_no" E_IMG_ALT "<img> without alt" "$line"
      { printf '%s' "$line" | grep -qE ' width[[:space:]]*=' && printf '%s' "$line" | grep -qE ' height[[:space:]]*='; } || \
        report "$f" "$line_no" E_IMG_DIM "<img> without width/height" "$line"
    fi
    if printf '%s' "$line" | grep -qE 'target[[:space:]]*=[[:space:]]*"_blank"'; then
      printf '%s' "$line" | grep -qE 'rel[[:space:]]*="[^"]*noopener' || report "$f" "$line_no" E_BLANK 'target="_blank" without rel="noopener noreferrer"' "$line"
    fi
    if printf '%s' "$line" | grep -qE 'fonts\.(googleapis|gstatic)\.com'; then
      report "$f" "$line_no" E_FONT_CDN "third-party font CDN; self-host instead" "$line"
    fi
    if printf '%s' "$line" | grep -qE 'class="[^"]*\b(fa|fas|far|fab|material-icons|icon-font)\b'; then
      report "$f" "$line_no" E_ICONFONT "icon font; use SVG" "$line"
    fi
    if printf '%s' "$line" | grep -qE '<script[[:space:]].*src='; then
      printf '%s' "$line" | grep -qE '(defer|async)([[:space:]>]|$)|type="module"' || report "$f" "$line_no" E_SCRIPT "render-blocking script (add defer)" "$line"
    fi
    # Emoji on a button/link line (best effort; needs grep -P + UTF-8).
    if printf '%s' "$line" | grep -qE '<(button|a)([[:space:]>])'; then
      if printf '%s' "$line" | grep -qP '[\x{1F000}-\x{1FAFF}\x{2600}-\x{27BF}\x{FE0F}]' 2>/dev/null; then
        report "$f" "$line_no" W_EMOJI "emoji icon in control; use SVG" "$line"
      fi
    fi
  done < "$f"
}

FILES=""
for p in "$@"; do
  if [ -d "$p" ]; then
    found="$(find "$p" -type f \( -name '*.html' -o -name '*.htm' -o -name '*.gohtml' \) -print 2>/dev/null | sort)"
    [ -n "$found" ] || { printf 'check-html.sh: no HTML files under %s\n' "$p" >&2; exit 2; }
    FILES="$FILES$found
"
  else
    FILES="$FILES$p
"
  fi
done

# Process substitution (not a pipe) keeps FINDINGS in this shell.
while IFS= read -r f; do
  [ -n "$f" ] || continue
  lint_file "$f"
done < <(printf '%s\n' "$FILES")

if [ "$FINDINGS" -gt 0 ]; then
  printf '\ncheck-html.sh: %s finding(s) (see header for known exceptions)\n' "$FINDINGS" >&2
  exit 1
fi
printf 'check-html.sh: clean (%s file(s))\n' "$(printf '%s\n' "$FILES" | grep -c .)"
exit 0
