#!/usr/bin/env bash
# lighthouse.sh — run Lighthouse (lab) against local/staging or, with an
# explicit flag, a deployed URL. Read-only: it only loads pages.
#
# Usage:
#   scripts/lighthouse.sh <url>... [--preset mobile|desktop|both]
#                       [--pages /,/about] [--runs N] [--median]
#                       [--min-performance N] [--out <dir>] [--chrome <path>]
#                       [--allow-remote] [--psi] [--dry-run|--list]
#
#   <url>...          one or more full http(s) URLs (no credentials, no
#                     query string — tokens in URLs must never be logged)
#   --pages           comma-separated paths appended to the first URL's
#                     origin (so one base URL can cover several pages)
#   --preset          mobile (default), desktop, or both
#   --runs N          runs per target/preset (1-5, default 1); sequential,
#                     with a pause between runs
#   --median          report the median score/metrics across runs (use
#                     with --runs 3 for deployed sites: lab scores vary)
#   --min-performance exit 1 when any median Performance score is below N
#   --out             report directory (default: docs/ui-tests/evidence/
#                     lighthouse-<timestamp>/ under the current directory)
#   --chrome          Chrome/Chromium executable (else Lighthouse finds one;
#                     sandbox-disabling flags are never passed)
#   --chrome-flags    extra Chrome flags, e.g. "--disable-gpu" when headless
#                     runs fail with NO_FCP; sandbox-disabling, debugging-
#                     port, and web-security flags are refused
#   --allow-remote    required for non-local hosts (production measurement
#                     is the explicit /web-improve-pagespeed flow: public
#                     pages only, after per-session authorization)
#   --psi             also query the PageSpeed Insights API for CrUX field
#                     data (sends the public URL to Google; consent handled
#                     by the caller, off by default; public URLs only)
#   --dry-run/--list  print the exact commands, run nothing
#
# Requires an already-installed `lighthouse` binary (plus Chrome/Chromium);
# jq is used for the summary when present. Installs nothing: printed hints
# carry exact pinned versions for the user to run.
#
# Exit codes: 0 = ran (and passed --min-performance when set),
# 1 = refused / tool missing / run failed / below threshold, 2 = usage.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

PRESET=mobile RUNS=1 MEDIAN=0 OUT="" CHROME="" CHROME_FLAGS="" ALLOW_REMOTE=0 PSI=0 LIST=0 MIN_PERF=0
TARGETS="" PAGES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --preset)      PRESET="${2:-}"; shift 2 ;;
    --preset=*)    PRESET="${1#--preset=}"; shift ;;
    --pages)       PAGES="${2:-}"; shift 2 ;;
    --pages=*)     PAGES="${1#--pages=}"; shift ;;
    --runs)        RUNS="${2:-}"; shift 2 ;;
    --runs=*)      RUNS="${1#--runs=}"; shift ;;
    --median)      MEDIAN=1; shift ;;
    --min-performance) MIN_PERF="${2:-}"; shift 2 ;;
    --min-performance=*) MIN_PERF="${1#--min-performance=}"; shift ;;
    --out)         OUT="${2:-}"; shift 2 ;;
    --out=*)       OUT="${1#--out=}"; shift ;;
    --chrome)      CHROME="${2:-}"; shift 2 ;;
    --chrome=*)    CHROME="${1#--chrome=}"; shift ;;
    --chrome-flags) CHROME_FLAGS="${2:-}"; shift 2 ;;
    --chrome-flags=*) CHROME_FLAGS="${1#--chrome-flags=}"; shift ;;
    --allow-remote) ALLOW_REMOTE=1; shift ;;
    --psi)         PSI=1; shift ;;
    --dry-run|--list) LIST=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    -*) printf 'lighthouse.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *) TARGETS="$TARGETS$1
"; shift ;;
  esac
done
[ -n "$TARGETS" ] || { printf 'lighthouse.sh: at least one URL is required\n\n' >&2; usage >&2; exit 2; }
case "$PRESET" in
  mobile|desktop|both) ;;
  *) printf 'lighthouse.sh: --preset must be mobile, desktop, or both (got "%s")\n' "$PRESET" >&2; exit 2 ;;
esac
case "$RUNS" in
  *[!0-9]*|'') printf 'lighthouse.sh: --runs must be an integer 1-5\n' >&2; exit 2 ;;
esac
if [ "$RUNS" -lt 1 ] || [ "$RUNS" -gt 5 ]; then
  printf 'lighthouse.sh: --runs must be an integer 1-5\n' >&2; exit 2
fi
case "$MIN_PERF" in
  *[!0-9]*|'') printf 'lighthouse.sh: --min-performance must be an integer 0-100\n' >&2; exit 2 ;;
esac
if [ "$MIN_PERF" -gt 100 ]; then
  printf 'lighthouse.sh: --min-performance must be an integer 0-100\n' >&2; exit 2
fi
case "$CHROME_FLAGS" in
  *--no-sandbox*|*--remote-debugging*|*--disable-web-security*|*--allow*)
    printf 'lighthouse.sh: --chrome-flags must not disable the sandbox, open debugging ports, or weaken web security\n' >&2
    exit 2 ;;
esac

slugify() {
  printf '%s' "$1" | sed -e 's#^[a-z][a-z0-9+.-]*://##i' -e 's/[^A-Za-z0-9._-]/-/g' -e 's/^-*//;s/-*$//' | cut -c1-60
}
authority_of() {
  printf '%s' "$1" | sed -E 's#^[a-z][a-z0-9+.-]*://([^/]+).*#\1#i'
}
origin_of() {
  printf '%s' "$1" | sed -E 's#^(https?://[^/]+).*#\1#i'
}
is_local_url() {
  local auth
  auth="$(authority_of "$1")"
  case "$auth" in
    localhost|localhost:*|127.0.0.1|127.0.0.1:*|'[::1]'|'[::1]':*|*.local|*.local:*) return 0 ;;
    *) return 1 ;;
  esac
}
check_url() {
  local u="$1" auth
  case "$u" in
    ' '*|*' '*) printf 'lighthouse.sh: URLs must not contain spaces: %s\n' "$u" >&2; return 2 ;;
  esac
  case "$u" in
    http://*|https://*) ;;
    *) printf 'lighthouse.sh: URL must start with http:// or https://: %s\n' "$u" >&2; return 2 ;;
  esac
  case "$u" in
    *\?*) printf 'lighthouse.sh: URLs with a query string are refused (tokens must never enter logs): %s\n' "$u" >&2; return 2 ;;
    *#*) printf 'lighthouse.sh: URLs with a fragment are refused: %s\n' "$u" >&2; return 2 ;;
  esac
  auth="$(authority_of "$u")"
  case "$auth" in
    *@*) printf 'lighthouse.sh: URLs with embedded credentials are refused\n' >&2; return 2 ;;
  esac
  return 0
}

# Assemble final targets: positionals + --pages paths on the first origin.
FINAL="$TARGETS"
if [ -n "$PAGES" ]; then
  FIRST="$(printf '%s\n' "$TARGETS" | sed -n '1p')"
  ORIGIN="$(origin_of "$FIRST")"
  OLD_IFS="$IFS"; IFS=','
  for p in $PAGES; do
    IFS="$OLD_IFS"
    p="$(printf '%s' "$p" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    [ -n "$p" ] || continue
    case "$p" in /*) ;; *) p="/$p" ;; esac
    FINAL="$FINAL$ORIGIN$p
"
    IFS=','
  done
  IFS="$OLD_IFS"
fi

# De-duplicate targets (https://example.com and https://example.com/ are one target).
DEDUP=""
UNIQUE=""
while IFS= read -r u; do
  [ -n "$u" ] || continue
  key="$(printf '%s' "$u" | sed -E 's:/*$::')"
  case ",$DEDUP," in
    *",$key,"*) ;;
    *) DEDUP="${DEDUP:+$DEDUP,}$key"; UNIQUE="$UNIQUE$u
" ;;
  esac
done <<EOF
$FINAL
EOF
FINAL="$UNIQUE"

# Validate + remote guard + PSI guard.
ANY_REMOTE=0 ANY_LOCAL=0
while IFS= read -r u; do
  [ -n "$u" ] || continue
  check_url "$u" || exit 2
  if is_local_url "$u"; then ANY_LOCAL=1; else ANY_REMOTE=1; fi
done <<EOF
$FINAL
EOF
if [ "$ANY_REMOTE" = 1 ] && [ "$ALLOW_REMOTE" != 1 ]; then
  printf 'lighthouse.sh: refusing remote (non-local) targets without --allow-remote.\n' >&2
  printf 'Remote runs are the /web-improve-pagespeed flow: authorized, public pages only, read-only.\n' >&2
  exit 1
fi
if [ "$PSI" = 1 ] && [ "$ANY_LOCAL" = 1 ]; then
  printf 'lighthouse.sh: --psi needs public URLs (CrUX has no data for local hosts, and the URL is sent to Google).\n' >&2
  exit 2
fi

if [ -z "$OUT" ]; then
  OUT="docs/ui-tests/evidence/lighthouse-$(date +%Y%m%d-%H%M%S)"
fi

expand_presets() {
  case "$PRESET" in
    mobile) printf 'mobile\n' ;;
    desktop) printf 'desktop\n' ;;
    both) printf 'mobile\ndesktop\n' ;;
  esac
}

lh_command_for() {
  # $1 url $2 preset $3 outfile — prints the command (display form).
  local preset_flag=""
  [ "$2" = desktop ] && preset_flag=" --preset=desktop"
  local chrome_flag=""
  [ -n "$CHROME" ] && chrome_flag=" --chrome-path=$CHROME"
  [ -n "$CHROME_FLAGS" ] && chrome_flag="$chrome_flag --chrome-flags=\"$CHROME_FLAGS\""
  printf 'lighthouse %s --quiet --only-categories=performance,accessibility,best-practices,seo%s%s --output=json --output-path=%s' "$1" "$preset_flag" "$chrome_flag" "$3"
}

if [ "$LIST" = 1 ]; then
  printf 'targets:\n'
  while IFS= read -r u; do
    [ -n "$u" ] || continue
    printf '  %s\n' "$u"
    for preset in $(expand_presets); do
      i=1
      while [ "$i" -le "$RUNS" ]; do
        printf '  run %s/%s: %s\n' "$preset" "$i" "$(lh_command_for "$u" "$preset" "$OUT/$(slugify "$u")-$preset-run$i.json")"
        i=$((i + 1))
      done
      if [ "$PSI" = 1 ]; then
        printf '  psi (%s): GET https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=<encoded>&strategy=%s\n' "$preset" "$preset"
      fi
    done
  done <<EOF
$FINAL
EOF
  printf 'output dir: %s\n(dry run — nothing ran, nothing written)\n' "$OUT"
  exit 0
fi

command -v lighthouse >/dev/null 2>&1 || {
  printf 'lighthouse.sh: `lighthouse` not found on PATH.\n' >&2
  printf 'Install it yourself and record the exact version (never a floating tag):\n' >&2
  printf '  npm install --save-dev lighthouse@13.9.1\n' >&2
  printf 'Plus Chrome/Chromium (https://www.google.com/chrome/ or your OS chromium package).\n' >&2
  exit 1
}
if ! command -v jq >/dev/null 2>&1; then
  printf 'lighthouse.sh: note: jq not found — reports will be saved but not summarized. Install jq via your package manager.\n' >&2
fi
if [ -n "$CHROME" ] && [ ! -x "$CHROME" ]; then
  printf 'lighthouse.sh: --chrome is not executable: %s\n' "$CHROME" >&2; exit 1
fi

mkdir -p "$OUT" || exit 1

run_lighthouse() {
  # $1 url $2 preset $3 outfile
  local -a args=("$1" --quiet --only-categories=performance,accessibility,best-practices,seo)
  [ "$2" = desktop ] && args+=(--preset=desktop)
  [ -n "$CHROME" ] && args+=(--chrome-path="$CHROME")
  [ -n "$CHROME_FLAGS" ] && args+=(--chrome-flags="$CHROME_FLAGS")
  args+=(--output=json --output-path="$3")
  lighthouse "${args[@]}"
}

first_run=1
while IFS= read -r u; do
  [ -n "$u" ] || continue
  slug="$(slugify "$u")"
  for preset in $(expand_presets); do
    i=1
    while [ "$i" -le "$RUNS" ]; do
      outfile="$OUT/$slug-$preset-run$i.json"
      if [ "$first_run" = 0 ]; then sleep 2; fi
      first_run=0
      printf 'running lighthouse (%s, %s, run %s/%s) %s\n' "$preset" "$u" "$i" "$RUNS" >&2
      run_lighthouse "$u" "$preset" "$outfile" || { printf 'lighthouse.sh: lighthouse failed for %s\n' "$u" >&2; exit 1; }
      [ -s "$outfile" ] || { printf 'lighthouse.sh: no report produced for %s\n' "$u" >&2; exit 1; }
      i=$((i + 1))
    done
    if [ "$PSI" = 1 ]; then
      outfile="$OUT/$slug-$preset-psi.json"
      if [ "$first_run" = 0 ]; then sleep 2; fi
      first_run=0
      encoded="$(printf '%s' "$u" | jq -sRr @uri 2>/dev/null || printf '%s' "$u")"
      psi_url="https://www.googleapis.com/pagespeedonline/v5/runPagespeed?url=$encoded&strategy=$preset"
      [ -n "${PAGESPEED_API_KEY:-}" ] && psi_url="$psi_url&key=$PAGESPEED_API_KEY"
      printf 'running PSI (%s) %s\n' "$preset" "$u" >&2
      curl -fsS --max-time 60 --proto '=https' -o "$outfile" "$psi_url" || { printf 'lighthouse.sh: PSI request failed for %s\n' "$u" >&2; exit 1; }
    fi
  done
done <<EOF
$FINAL
EOF

# --- Summary (jq when available) ---
median_of() {
  # numbers on stdin, one per line -> median (empty when none)
  sort -n | awk 'NF{vals[NR]=$1; n=NR} END{if(n==0)exit; if(n%2) print vals[(n+1)/2]; else printf "%.2f", (vals[n/2]+vals[n/2+1])/2}'
}
jq_round() { awk -v v="$1" 'BEGIN{printf "%d", v+0.5}'; }

FAIL=0
if command -v jq >/dev/null 2>&1; then
  printf '\n%-28s %-8s %5s %5s %5s %5s %10s %7s %9s\n' "target" "preset" "perf" "a11y" "bp" "seo" "LCPms" "CLS" "TBTms"
  while IFS= read -r u; do
    [ -n "$u" ] || continue
    slug="$(slugify "$u")"
    for preset in $(expand_presets); do
      files=""
      i=1
      while [ "$i" -le "$RUNS" ]; do
        f="$OUT/$slug-$preset-run$i.json"
        [ -f "$f" ] && files="$files$f
"
        i=$((i + 1))
      done
      [ -n "$files" ] || continue
      getvals() {
        printf '%s\n' "$files" | while IFS= read -r f; do
          [ -n "$f" ] || continue
          jq -r "$1" "$f" 2>/dev/null
        done
      }
      if [ "$MEDIAN" = 1 ]; then
        perf="$(getvals '.categories.performance.score*100' | median_of)"
        a11y="$(getvals '.categories.accessibility.score*100' | median_of)"
        bp="$(getvals '.categories["best-practices"].score*100' | median_of)"
        seo="$(getvals '.categories.seo.score*100' | median_of)"
        lcp="$(getvals '.audits["largest-contentful-paint"].numericValue' | median_of)"
        cls="$(getvals '.audits["cumulative-layout-shift"].numericValue' | median_of)"
        tbt="$(getvals '.audits["total-blocking-time"].numericValue' | median_of)"
      else
        perf="$(getvals '.categories.performance.score*100' | sed -n '1p')"
        a11y="$(getvals '.categories.accessibility.score*100' | sed -n '1p')"
        bp="$(getvals '.categories["best-practices"].score*100' | sed -n '1p')"
        seo="$(getvals '.categories.seo.score*100' | sed -n '1p')"
        lcp="$(getvals '.audits["largest-contentful-paint"].numericValue' | sed -n '1p')"
        cls="$(getvals '.audits["cumulative-layout-shift"].numericValue' | sed -n '1p')"
        tbt="$(getvals '.audits["total-blocking-time"].numericValue' | sed -n '1p')"
      fi
      perf_r="$(jq_round "${perf:-0}")"; a11y_r="$(jq_round "${a11y:-0}")"; bp_r="$(jq_round "${bp:-0}")"; seo_r="$(jq_round "${seo:-0}")"
      printf '%-28s %-8s %5s %5s %5s %5s %10s %7s %9s\n' "$slug" "$preset" "$perf_r" "$a11y_r" "$bp_r" "$seo_r" "${lcp:-?}" "${cls:-?}" "${tbt:-?}"
      if [ "$MIN_PERF" -gt 0 ] && [ "$perf_r" -lt "$MIN_PERF" ]; then
        FAIL=1
      fi
      if [ "$PSI" = 1 ]; then
        psifile="$OUT/$slug-$preset-psi.json"
        if [ -f "$psifile" ]; then
          field="$(jq -r '.loadingExperience.overall_category // "INSUFFICIENT_DATA"' "$psifile" 2>/dev/null)"
          pscore="$(jq -r '.lighthouseResult.categories.performance.score*100' "$psifile" 2>/dev/null | sed -n '1p')"
          printf '  PSI field data (%s): %s (lab perf %s)\n' "$preset" "$field" "$(jq_round "${pscore:-0}")"
        fi
      fi
    done
  done <<EOF
$FINAL
EOF
fi

printf '\nreports in %s\n' "$OUT"
if [ "$FAIL" = 1 ]; then
  printf 'lighthouse.sh: a Performance score is below --min-performance %s\n' "$MIN_PERF" >&2
  exit 1
fi
exit 0
