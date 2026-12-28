#!/usr/bin/env bash
# new-review.sh — scaffold one code review.
#
# Usage:
#   scripts/new-review.sh <project-root> [YYYYMMDD-HHMM] [--create-docs]
#
# Inside <project-root>/docs/code-reviews/ it creates (never overwrites):
#   findings-ledger.md   from templates/review-findings-ledger.md, if missing
#   review-<stamp>.md    from templates/review-report.md  (-02, -03 … when a
#                        review already exists for the same minute)
# then prints the report path and the next free CR- id.
#
# If the project has no docs/ folder, the script stops: ask the user where the
# reviews should live. Pass --create-docs to create docs/ in <project-root>.
# Nothing else is touched — no .gitignore edits, no evidence folder.
set -u

usage() { sed -n '2,15p' "$0" | sed -e 's/^# \{0,1\}//'; }

ROOT="" STAMP="" CREATE_DOCS=0
while [ $# -gt 0 ]; do
  case "$1" in
    --create-docs) CREATE_DOCS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'new-review.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$ROOT" ]; then ROOT="$1"
      elif [ -z "$STAMP" ]; then STAMP="$1"
      else printf 'new-review.sh: unexpected argument: %s\n' "$1" >&2; exit 2
      fi
      shift ;;
  esac
done
[ -n "$ROOT" ] || { usage >&2; exit 2; }
[ -d "$ROOT" ] || { printf 'new-review.sh: not a directory: %s\n' "$ROOT" >&2; exit 2; }
case "$STAMP" in '') STAMP="$(date +%Y%m%d-%H%M)" ;; esac
stamp_ok=0
case "$STAMP" in *[!0-9-]*) ;; ????????-????) stamp_ok=1 ;; esac
[ "$stamp_ok" = 1 ] || { printf 'new-review.sh: stamp must be YYYYMMDD-HHMM, got "%s"\n' "$STAMP" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TEMPLATES="$SCRIPT_DIR/../templates"
DOCS="$ROOT/docs"
REPORTS="$DOCS/code-reviews"

if [ ! -d "$DOCS" ]; then
  if [ "$CREATE_DOCS" = 1 ]; then
    mkdir -p "$DOCS" || exit 1
  else
    printf 'new-review.sh: no docs/ folder in %s\n' "$ROOT" >&2
    printf 'Ask the user where the reviews should live. To create docs/ here, re-run with --create-docs.\n' >&2
    exit 1
  fi
fi
for t in review-report.md review-findings-ledger.md; do
  [ -f "$TEMPLATES/$t" ] || { printf 'new-review.sh: template not found: %s\n' "$TEMPLATES/$t" >&2; exit 1; }
done

TARGET="$(printf '%s' "${ROOT%/}" | sed -e 's#.*/##' -e 's#[^A-Za-z0-9._-]#-#g')"
[ -n "$TARGET" ] || TARGET="project"

mkdir -p "$REPORTS" || exit 1

# Next free ID: scan the ledger and every existing report.
next_id() {
  local max=""
  max="$(grep -ohE 'CR-[0-9]+' "$REPORTS"/findings-ledger.md "$REPORTS"/review-*.md 2>/dev/null \
        | sed 's/^CR-//' | sort -n | tail -n 1)"
  if [ -n "$max" ]; then printf 'CR-%03d' "$((10#$max + 1))"; else printf 'CR-001'; fi
}
NEXT_CR="$(next_id)"

# A second review in the same minute gets -02, the third -03 …
SUFFIX=""; n=2
while [ -e "$REPORTS/review-$STAMP$SUFFIX.md" ]; do
  SUFFIX="$(printf -- '-%02d' "$n")"
  n=$((n + 1))
  [ "$n" -gt 99 ] && { printf 'new-review.sh: too many reviews for one minute\n' >&2; exit 1; }
done
REPORT_STAMP="$STAMP$SUFFIX"

fill() {
  local iso="${STAMP:0:4}-${STAMP:4:2}-${STAMP:6:2}"
  sed -e "s|{{TARGET}}|$TARGET|g" -e "s|{{STAMP}}|$STAMP|g" -e "s|{{DATE_ISO}}|$iso|g" \
      -e "s|{{NEXT_CR_ID}}|$NEXT_CR|g" "$1" > "$2"
}

created=""
if [ ! -e "$REPORTS/findings-ledger.md" ]; then
  fill "$TEMPLATES/review-findings-ledger.md" "$REPORTS/findings-ledger.md" || exit 1
  created="$created  docs/code-reviews/findings-ledger.md
"
fi
fill "$TEMPLATES/review-report.md" "$REPORTS/review-$REPORT_STAMP.md" || exit 1
created="$created  docs/code-reviews/review-$REPORT_STAMP.md
"

printf 'Review scaffolded in %s (project: %s, stamp: %s)\n\n' "$ROOT" "$TARGET" "$REPORT_STAMP"
printf 'Created:\n%s\n' "$created"
printf 'Report:  %s\n' "$REPORTS/review-$REPORT_STAMP.md"
printf 'Next free finding ID: %s\n\n' "$NEXT_CR"
printf 'Before hand-off: scripts/redact.sh --check %s\n' "$REPORTS"
exit 0
