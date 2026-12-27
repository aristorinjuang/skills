#!/usr/bin/env bash
# new-run.sh — scaffold a QA run under <project-root>/docs/qa-reports/.
#
# Usage:
#   scripts/new-run.sh <project-root> [YYYYMMDD] [--type smoke|sanity|regression]
#                      [--create-docs] [--reset-state] [--missing-only]
#
# Creates (never overwrites existing files):
#   findings-ledger.md                 from templates/findings-ledger.md, if missing
#   state.md                           the active run's stage / next-action record
#   test-cases-<type>-<date>.md        from templates/test-cases.md
#   report-<type>-<date>.md            from templates/report.md
#   ui-baseline.md                     from templates/ui-baseline.md, if missing
#   evidence/<type>-<date>/            empty, with a .gitkeep
# Adds docs/qa-reports/evidence/ to .gitignore when the project looks like a
# git checkout, then prints the next free QA-F id (scanning the ledger, prior
# reports, and a legacy docs/qa/findings-qa.md when present).
#
# state.md is protected: if one exists the script stops. Pass --reset-state to
# start a new run (ledger and old reports stay). --missing-only creates only
# missing pieces of the active/older run (using the filenames state.md names)
# and never touches state.md.
#
# If the project has no docs/ folder the script stops: ask the user where
# artifacts should live, or re-run with --create-docs.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

ROOT="" DATE="" TYPE="" CREATE_DOCS=0 RESET_STATE=0 MISSING_ONLY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --type)       TYPE="${2:-}"; shift 2 ;;
    --type=*)     TYPE="${1#--type=}"; shift ;;
    --create-docs) CREATE_DOCS=1; shift ;;
    --reset-state) RESET_STATE=1; shift ;;
    --missing-only) MISSING_ONLY=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    -*) printf 'new-run.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$ROOT" ]; then ROOT="$1"
      elif [ -z "$DATE" ]; then DATE="$1"
      else printf 'new-run.sh: unexpected argument: %s\n' "$1" >&2; exit 2
      fi
      shift ;;
  esac
done
if [ "$RESET_STATE" = 1 ] && [ "$MISSING_ONLY" = 1 ]; then
  printf 'new-run.sh: --reset-state and --missing-only cannot be combined\n\n' >&2; usage >&2; exit 2
fi
case "${TYPE:-smoke}" in
  smoke)    TYPE_TITLE="Smoke test" ;;
  sanity)   TYPE_TITLE="Sanity test" ;;
  regression) TYPE_TITLE="Regression test" ;;
  *) printf 'new-run.sh: --type must be smoke, sanity, or regression (got "%s")\n' "$TYPE" >&2; exit 2 ;;
esac
[ -n "$ROOT" ] || { usage >&2; exit 2; }
[ -d "$ROOT" ] || { printf 'new-run.sh: not a directory: %s\n' "$ROOT" >&2; exit 2; }
case "$DATE" in
  '')            DATE="$(date +%Y%m%d)" ;;
  *[!0-9]*|?????????*) printf 'new-run.sh: date must be YYYYMMDD, got "%s"\n' "$DATE" >&2; exit 2 ;;
esac

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TEMPLATES="$SCRIPT_DIR/../templates"
DOCS="$ROOT/docs"
REPORTS="$DOCS/qa-reports"

if [ ! -d "$DOCS" ]; then
  if [ "$CREATE_DOCS" = 1 ]; then
    mkdir -p "$DOCS" || exit 1
  else
    printf 'new-run.sh: no docs/ folder in %s\n' "$ROOT" >&2
    printf 'Ask the user where the reports should live. To create docs/ here, re-run with --create-docs.\n' >&2
    exit 1
  fi
fi
for t in state.md test-cases.md report.md findings-ledger.md ui-baseline.md; do
  [ -f "$TEMPLATES/$t" ] || { printf 'new-run.sh: template not found: %s\n' "$TEMPLATES/$t" >&2; exit 1; }
done

# An existing state.md belongs to an active (or just-finished) run. Never
# clobber it implicitly — a new run passes --reset-state.
if [ -e "$REPORTS/state.md" ] && [ "$RESET_STATE" != 1 ] && [ "$MISSING_ONLY" != 1 ]; then
  printf 'new-run.sh: %s/state.md already exists — a QA run state file is present.\n' "$REPORTS" >&2
  grep -E '^\| (Type|Stage|Status) ' "$REPORTS/state.md" >&2 2>/dev/null || true
  printf 'Nothing was changed. To start a new run, re-run with --reset-state (the ledger and old reports are kept).\n' >&2
  printf 'To fill in missing pieces of the existing run instead, re-run with --missing-only.\n' >&2
  printf 'To continue it, just resume it — the qa skill reads state.md first.\n' >&2
  exit 1
fi

TARGET="$(printf '%s' "${ROOT%/}" | sed -e 's#.*/##' -e 's#[^A-Za-z0-9._-]#-#g')"
[ -n "$TARGET" ] || TARGET="target"

mkdir -p "$REPORTS" || exit 1

# Next free QA-F id: scan the ledger, prior reports, and a legacy findings file.
scan_files=()
[ -f "$REPORTS/findings-ledger.md" ] && scan_files+=("$REPORTS/findings-ledger.md")
for f in "$REPORTS"/report-*.md; do [ -f "$f" ] && scan_files+=("$f"); done
[ -f "$DOCS/qa/findings-qa.md" ] && scan_files+=("$DOCS/qa/findings-qa.md")
next_qa_f() {
  local max=""
  if [ "${#scan_files[@]}" -gt 0 ]; then
    max="$(grep -ohE 'QA-F-[0-9]+' "${scan_files[@]}" 2>/dev/null | sed 's/^QA-F-//' | sort -n | tail -n 1)" || max=""
  fi
  if [ -n "$max" ]; then printf 'QA-F-%03d' "$((10#$max + 1))"; else printf 'QA-F-001'; fi
}
NEXT_QA_F="$(next_qa_f)"

# Which case/report filenames? Normally this date, with a -02 suffix for a
# second run on the same day. With --missing-only: exactly the filenames
# state.md names (validated plain basenames), else canonical for the date/type.
CASE_FILE="" REPORT_FILE="" RUN_TYPE="$TYPE" RUN_STAMP=""
if [ "$MISSING_ONLY" = 1 ]; then
  if [ -f "$REPORTS/state.md" ]; then
    CASE_FILE="$(sed -n 's/^| Test cases | `\(test-cases-[^`]*\.md\)`.*/\1/p' "$REPORTS/state.md" | head -n 1)"
    REPORT_FILE="$(sed -n 's/^| Report | `\(report-[^`]*\.md\)`.*/\1/p' "$REPORTS/state.md" | head -n 1)"
    printf '%s' "$CASE_FILE"   | grep -Eq '^test-cases-(smoke|sanity|regression)-[0-9]{8}(-[0-9]{2})?\.md$' || CASE_FILE=""
    printf '%s' "$REPORT_FILE" | grep -Eq '^report-(smoke|sanity|regression)-[0-9]{8}(-[0-9]{2})?\.md$' || REPORT_FILE=""
    STATE_TYPE="$(sed -n 's/^| Type | \([a-z]*\).*/\1/p' "$REPORTS/state.md" | head -n 1)"
    case "$STATE_TYPE" in smoke|sanity|regression) RUN_TYPE="$STATE_TYPE" ;; esac
  fi
  [ -n "$CASE_FILE" ]   || CASE_FILE="test-cases-$RUN_TYPE-$DATE.md"
  [ -n "$REPORT_FILE" ] || REPORT_FILE="report-$RUN_TYPE-$DATE.md"
  RUN_STAMP="$(printf '%s' "$REPORT_FILE" | sed -e 's/^report-[a-z]*-//' -e 's/\.md$//')"
else
  SUFFIX=""
  n=2
  while [ -e "$REPORTS/report-$TYPE-$DATE$SUFFIX.md" ]; do
    SUFFIX="$(printf -- '-%02d' "$n")"
    n=$((n + 1))
    [ "$n" -gt 99 ] && { printf 'new-run.sh: too many reports for one day\n' >&2; exit 1; }
  done
  CASE_FILE="test-cases-$TYPE-$DATE$SUFFIX.md"
  REPORT_FILE="report-$TYPE-$DATE$SUFFIX.md"
  RUN_STAMP="$DATE$SUFFIX"
fi
case "$RUN_TYPE" in
  smoke)    RUN_TYPE_TITLE="Smoke test" ;;
  sanity)   RUN_TYPE_TITLE="Sanity test" ;;
  *)        RUN_TYPE_TITLE="Regression test" ;;
esac
STAMP_DATE="${RUN_STAMP:0:8}"
STAMP_ISO="${STAMP_DATE:0:4}-${STAMP_DATE:4:2}-${STAMP_DATE:6:2}"
EVIDENCE_DIR="$REPORTS/evidence/$RUN_TYPE-$RUN_STAMP"

fill() {
  # $1 template, $2 dest, $3 stamp (YYYYMMDD[-NN])
  local stamp="${3:-$RUN_STAMP}" iso=""
  iso="${stamp:0:4}-${stamp:4:2}-${stamp:6:2}"
  sed -e "s|{{TARGET}}|$TARGET|g" \
      -e "s|{{DATE_YYYYMMDD}}|$stamp|g" \
      -e "s|{{DATE_ISO}}|$iso|g" \
      -e "s|{{TYPE}}|$RUN_TYPE|g" \
      -e "s|{{TYPE_TITLE}}|$RUN_TYPE_TITLE|g" \
      -e "s|{{NEXT_QA_F_ID}}|$NEXT_QA_F|g" \
      -e "s|{{PLANNER_MODEL}}|not recorded yet|g" \
      -e "s|{{EXECUTOR_MODEL}}|not recorded yet|g" \
      -e "s|{{VISION_PROBE}}|not recorded yet|g" \
      "$1" > "$2"
}

created=""
if [ ! -e "$REPORTS/findings-ledger.md" ]; then
  fill "$TEMPLATES/findings-ledger.md" "$REPORTS/findings-ledger.md" || exit 1
  created="$created  docs/qa-reports/findings-ledger.md
"
fi
if [ ! -e "$REPORTS/ui-baseline.md" ]; then
  fill "$TEMPLATES/ui-baseline.md" "$REPORTS/ui-baseline.md" || exit 1
  created="$created  docs/qa-reports/ui-baseline.md
"
fi
if [ ! -e "$REPORTS/$CASE_FILE" ]; then
  fill "$TEMPLATES/test-cases.md" "$REPORTS/$CASE_FILE" || exit 1
  created="$created  docs/qa-reports/$CASE_FILE
"
fi
if [ ! -e "$REPORTS/$REPORT_FILE" ]; then
  fill "$TEMPLATES/report.md" "$REPORTS/$REPORT_FILE" || exit 1
  created="$created  docs/qa-reports/$REPORT_FILE
"
fi
if [ ! -d "$EVIDENCE_DIR" ]; then
  mkdir -p "$EVIDENCE_DIR" || exit 1
  created="$created  docs/qa-reports/evidence/$RUN_TYPE-$RUN_STAMP/
"
fi
: > "$EVIDENCE_DIR/.gitkeep"
# state.md goes last: if anything above failed, an in-progress state is intact.
# --missing-only never touches it at all.
if [ "$MISSING_ONLY" != 1 ]; then
  STATE_NOTE=""
  [ "$RESET_STATE" = 1 ] && [ -e "$REPORTS/state.md" ] && STATE_NOTE=" (reset for the new run)"
  fill "$TEMPLATES/state.md" "$REPORTS/state.md" || exit 1
  created="$created  docs/qa-reports/state.md$STATE_NOTE
"
fi

# Raw evidence stays out of git.
if [ -d "$ROOT/.git" ] || [ -f "$ROOT/.git" ] || [ -f "$ROOT/.gitignore" ]; then
  LINE="docs/qa-reports/evidence/"
  if ! grep -qxF "$LINE" "$ROOT/.gitignore" 2>/dev/null; then
    printf '\n# QA raw evidence\n%s\n' "$LINE" >> "$ROOT/.gitignore"
    created="$created  .gitignore: added $LINE
"
  fi
fi

printf 'QA run scaffolded in %s (target: %s, type: %s, date: %s)\n\n' "$ROOT" "$TARGET" "$RUN_TYPE" "$RUN_STAMP"
printf 'Created:\n%s' "$created"
printf '\nNext free finding ID: %s\n\n' "$NEXT_QA_F"
[ "$MISSING_ONLY" = 1 ] && printf 'Missing-only mode: nothing existing was modified; state.md untouched.\n\n'
printf 'Before finalizing: scripts/redact.sh --check <project-root>/docs/qa-reports\n'
exit 0
