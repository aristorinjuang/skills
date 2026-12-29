#!/usr/bin/env bash
# check-prereqs.sh — detect the tools a web front-end needs. Installs nothing.
#
# Usage:
#   scripts/check-prereqs.sh [--profile static|node|auto] [--json]
#                            [--strict] [--versions]
#
#   --profile   static (plain HTML/CSS) or node (framework/TypeScript app);
#               auto (default) picks node when package.json is present
#   --strict    exit 1 when a recommended tool is missing too
#   --versions  try "<tool> --version" for every tool that is present
#   --json      machine-readable output
#
# Exit codes: 0 = every required tool present, 1 = something missing,
# 2 = usage error.
#
# A tool you only have as a wrapper counts as present when you describe it:
#   WEB_PLAYWRIGHT_CLI_CMD="npx playwright-cli" scripts/check-prereqs.sh
# The variable is WEB_<TOOL>_CMD, with dashes turned into underscores.
# Install hints are pinned (exact versions recorded in the project, never a
# floating tag); this script prints them and runs none of them.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

PROFILE=auto STRICT=0 VERSIONS=0 JSON=0
while [ $# -gt 0 ]; do
  case "$1" in
    --profile)    PROFILE="${2:-}"; shift 2 ;;
    --profile=*)  PROFILE="${1#--profile=}"; shift ;;
    --strict)     STRICT=1; shift ;;
    --versions)   VERSIONS=1; shift ;;
    --json)       JSON=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    *) printf 'check-prereqs.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
case "$PROFILE" in
  static|node|auto) ;;
  *) printf 'check-prereqs.sh: --profile must be static, node, or auto (got "%s")\n' "$PROFILE" >&2; exit 2 ;;
esac
if [ "$PROFILE" = auto ]; then
  if [ -f package.json ]; then PROFILE=node; else PROFILE=static; fi
fi

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\r\n'; }

req_missing=0 rec_missing=0 opt_missing=0
rows="" jrows=""
emit_row() {
  local id="$1" cmd="$2" tier="$3" purpose="$4" install="$5"
  local var="WEB_$(printf '%s' "$id" | tr '[:lower:]-' '[:upper:]_' | sed 's/[^A-Z0-9]/_/g')_CMD"
  local status="" version=""
  if [ -n "${!var:-}" ]; then
    status="ok"
  elif command -v "$cmd" >/dev/null 2>&1; then
    status="ok"
    if [ "$VERSIONS" = 1 ]; then
      version="$("$cmd" --version </dev/null 2>/dev/null | grep -m1 '[[:alnum:]]' | cut -c1-60 | tr -d '\r')"
    fi
  else
    status="missing"
    case "$tier" in
      required)    req_missing=$((req_missing + 1)) ;;
      recommended) rec_missing=$((rec_missing + 1)) ;;
      optional)    opt_missing=$((opt_missing + 1)) ;;
    esac
  fi
  if [ "$JSON" = 1 ]; then
    [ -n "$jrows" ] && jrows="$jrows,"
    jrows="$jrows{\"id\":\"$(json_escape "$id")\",\"status\":\"$status\",\"tier\":\"$tier\",\"purpose\":\"$(json_escape "$purpose")\",\"version\":\"$(json_escape "$version")\",\"install\":\"$(json_escape "$install")\"}"
  else
    local line
    line="$(printf '  %-8s %-11s %-18s %s' "$status" "$tier" "$id" "$purpose")"
    [ -n "$version" ] && line="$line  ($version)"
    rows="$rows$line
"
    if [ "$status" = missing ]; then
      rows="$rows$(printf '           install: %s' "$install")
"
    fi
  fi
}

# id|command|tier-static|tier-node|version-arg(-)|purpose|install hint (pinned)
while IFS='|' read -r id cmd tstatic tnode varg purpose install; do
  [ -z "$id" ] && continue
  case "$id" in \#*) continue ;; esac
  if [ "$PROFILE" = static ]; then tier="$tstatic"; else tier="$tnode"; fi
  emit_row "$id" "$cmd" "$tier" "$purpose" "$install"
done <<'TOOLS'
git|git|recommended|recommended|-|project history and scaffolds|your package manager
node|node|optional|required|-|Node.js runtime for framework apps and tooling|https://nodejs.org/en/download (record the exact version in engines/package.json)
npm|npm|optional|required|-|package manager (comes with Node)|comes with Node.js
npx|npx|optional|recommended|-|run locally pinned tools without a global install|comes with Node.js
playwright-cli|playwright-cli|required|required|-|browser driver for UI tests and audits|npm install --save-dev @playwright/cli@0.1.27 (record the exact version in package.json; then run via npx playwright-cli or a WEB_PLAYWRIGHT_CLI_CMD wrapper)
lighthouse|lighthouse|recommended|recommended|-|Lighthouse CLI performance gate (production build)|npm install --save-dev lighthouse@13.9.1 (record the exact version in package.json)
google-chrome|google-chrome|optional|optional|-|Chrome for Lighthouse|https://www.google.com/chrome/ (or your OS Chromium package)
chromium|chromium|optional|optional|-|Chromium alternative for Lighthouse|your OS package manager
python3|python3|recommended|optional|-|serve a static specimen locally|your package manager
lightningcss|lightningcss|optional|optional|-|CSS minifier option A (or use your bundler)|npm install --save-dev lightningcss@1.33.0 (record it in package.json)
minify|minify|optional|optional|-|CSS/JS minifier option B (tdewolff/minify)|go install github.com/tdewolff/minify/v2/cmd/minify@<exact-version> (record it in your Makefile/tooling)
cwebp|cwebp|optional|optional|-|PNG/JPEG to WebP conversion|libwebp via your OS package manager (brew install webp / apt install webp)
avifenc|avifenc|optional|optional|-|AVIF encoding where it beats WebP|libavif-apps via your OS package manager
magick|magick|optional|optional|-|image inspection and conversion fallback|https://imagemagick.org/script/download.php
prettier|prettier|optional|optional|-|formatter (when the project uses it)|npm install --save-dev prettier@3.10.3 (or the project's pinned version)
stylelint|stylelint|optional|optional|-|CSS linter (when the project uses it)|npm install --save-dev stylelint@18.3.0 (record it in package.json)
shellcheck|shellcheck|optional|optional|-|lint the skill scripts themselves|your package manager
TOOLS

if [ "$JSON" = 1 ]; then
  printf '{"profile":"%s","required_missing":%d,"recommended_missing":%d,"optional_missing":%d,"tools":[%s]}\n' \
    "$PROFILE" "$req_missing" "$rec_missing" "$opt_missing" "$jrows"
else
  printf 'Web prerequisites — profile: %s\n\n' "$PROFILE"
  printf '%s' "$rows"
  printf '\nsummary: required missing: %d, recommended missing: %d, optional missing: %d\n' \
    "$req_missing" "$rec_missing" "$opt_missing"
  printf 'Nothing was installed. Run the printed pinned commands yourself, then re-run.\n'
fi

if [ "$req_missing" -gt 0 ]; then exit 1; fi
if [ "$STRICT" = 1 ] && [ "$rec_missing" -gt 0 ]; then exit 1; fi
exit 0
