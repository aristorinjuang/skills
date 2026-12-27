#!/usr/bin/env bash
# check-prereqs.sh — detect the tools a QA run needs. Installs nothing.
#
# Usage:
#   scripts/check-prereqs.sh [--profile local|staging] [--front-end web|mobile|none|auto]
#                            [--all] [--strict] [--versions] [--json]
#
#   --profile    environment you test: local (default) or staging
#   --front-end  ui surface in scope: web, mobile, none (default), or auto
#                (auto inspects the current directory for web/mobile markers)
#   --all        also list tools that do not apply to the profile/front-end
#   --strict     exit 1 when a recommended tool is missing too
#   --versions   try "<tool> --version" for every tool that is present
#   --json       machine-readable output
#
# Exit codes: 0 = every required tool is present, 1 = something is missing,
# 2 = usage error.
#
# A tool you only have as a wrapper counts as present when you describe it:
#   QA_PLAYWRIGHT_CLI_CMD="npx playwright-cli" scripts/check-prereqs.sh --front-end web
# The variable is QA_<TOOL>_CMD, with dashes turned into underscores.
set -u

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

PROFILE=local FRONTEND=none ALL=0 STRICT=0 VERSIONS=0 JSON=0
while [ $# -gt 0 ]; do
  case "$1" in
    --profile)    PROFILE="${2:-}"; shift 2 ;;
    --profile=*)  PROFILE="${1#--profile=}"; shift ;;
    --front-end)  FRONTEND="${2:-}"; shift 2 ;;
    --front-end=*) FRONTEND="${1#--front-end=}"; shift ;;
    --all)        ALL=1; shift ;;
    --strict)     STRICT=1; shift ;;
    --versions)   VERSIONS=1; shift ;;
    --json)       JSON=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    *) printf 'check-prereqs.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done
case "$PROFILE" in
  local|staging) ;;
  *) printf 'check-prereqs.sh: --profile must be "local" or "staging" (got "%s")\n' "$PROFILE" >&2; exit 2 ;;
esac
case "$FRONTEND" in
  web|mobile|none|auto) ;;
  *) printf 'check-prereqs.sh: --front-end must be web, mobile, none, or auto (got "%s")\n' "$FRONTEND" >&2; exit 2 ;;
esac

if [ "$FRONTEND" = auto ]; then
  FRONTEND=none
  if [ -f pubspec.yaml ] || [ -f android/app/build.gradle ] || [ -f settings.gradle ] || [ -f settings.gradle.kts ] \
     || find . -maxdepth 2 -name 'AndroidManifest.xml' -o -maxdepth 2 -name '*.xcodeproj' 2>/dev/null | grep -q .; then
    FRONTEND=mobile
  elif [ -f package.json ] || [ -d web ]; then
    FRONTEND=web
  fi
fi

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }

req_missing=0 rec_missing=0 opt_missing=0
rows="" jrows=""
emit_row() {
  # $1 id $2 cmd $3 tier(local|staging|fe tier) $4 purpose $5 install-hint
  local id="$1" cmd="$2" tier="$3" purpose="$4" install="$5"
  local var="QA_$(printf '%s' "$id" | tr '[:lower:]-' '[:upper:]_' | sed 's/[^A-Z0-9]/_/g')_CMD"
  local status="" detail="" version=""
  if [ -n "${!var:-}" ]; then
    status="ok"; detail="via $var"
  elif command -v "$cmd" >/dev/null 2>&1; then
    status="ok"; detail="$(command -v "$cmd")"
    if [ "$VERSIONS" = 1 ]; then
      case "$cmd" in
        ffmpeg)        version="$("$cmd" -version </dev/null 2>/dev/null | head -n 1 | cut -c1-60 | tr -d '\r')" ;;
        npx|adb|xcrun) version="$("$cmd" --version </dev/null 2>/dev/null | head -n 1 | cut -c1-60 | tr -d '\r')" ;;
        *)             version="$("$cmd" --version </dev/null 2>/dev/null | grep -m1 '[[:alnum:]]' | cut -c1-60 | tr -d '\r')" ;;
      esac
    fi
  else
    status="missing"; detail="$install"
    case "$tier" in
      required)    req_missing=$((req_missing + 1)) ;;
      recommended) rec_missing=$((rec_missing + 1)) ;;
      optional)    opt_missing=$((opt_missing + 1)) ;;
    esac
  fi
  if [ "$JSON" = 1 ]; then
    [ -n "$jrows" ] && jrows="$jrows,"
    jrows="$jrows{\"id\":\"$(json_escape "$id")\",\"status\":\"$status\",\"tier\":\"$tier\",\"purpose\":\"$(json_escape "$purpose")\",\"version\":\"$(json_escape "$version")\",\"detail\":\"$(json_escape "$detail")\"}"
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

# Core tools. Columns: id|command|profile-tier|front-end scope|front-end tier|purpose|hint
# profile-tier is for --profile; fe fields apply when --front-end matches.
while IFS='|' read -r id cmd ptier fescope fetier purpose install; do
  [ -z "$id" ] && continue
  case "$id" in \#*) continue ;; esac
  if [ "$fescope" != "-" ] && [ "$fescope" != "both" ]; then
    if [ "$FRONTEND" != "$fescope" ]; then
      [ "$ALL" = 1 ] || continue
      emit_row "$id" "$cmd" "n/a" "$purpose" "$install"
      continue
    fi
    emit_row "$id" "$cmd" "$fetier" "$purpose" "$install"
    continue
  fi
  # The heredoc packs profile tiers as local/staging in ptier via a '/' separator.
  tier="$ptier"
  case "$ptier" in
    */*)
      if [ "$PROFILE" = local ]; then tier="${ptier%%/*}"; else tier="${ptier#*/}"; fi ;;
  esac
  if [ "$tier" = "-" ]; then
    [ "$ALL" = 1 ] || continue
    tier="n/a"
  fi
  emit_row "$id" "$cmd" "$tier" "$purpose" "$install"
done <<'TOOLS'
# id|command|tiers local/staging|front-end scope|front-end tier|purpose|install hint
git|git|required/required|-|-|tested commit + regression delta|your package manager
curl|curl|required/required|-|-|API steps and assertions|your package manager
jq|jq|required/required|-|-|parse JSON responses|your package manager
perl|perl|required/required|-|-|run scripts/redact.sh|your package manager
docker|docker|recommended/optional|-|-|local stack, mail catcher, tool images|https://docs.docker.com/get-docker/
gitleaks|gitleaks|recommended/recommended|-|-|secrets scan of evidence and reports|brew install gitleaks or the binary from github.com/gitleaks/gitleaks/releases
node|node|optional/optional|web|recommended|Playwright fallback; front-end tooling|https://nodejs.org/
npx|npx|optional/optional|web|recommended|run playwright-cli without a global install|comes with Node.js
playwright-cli|playwright-cli|-|web|required|web UI driving, screenshots, audits|npm install -g @playwright/cli@latest
chromium|chromium|-|web|optional|browser binary for Playwright|playwright-cli install chromium (or use --browser=chrome)
adb|adb|-|mobile|recommended|Android device/emulator control and screenshots|Android platform-tools (developer.android.com)
maestro|maestro|-|mobile|optional|Android/iOS flows and screenshots|https://maestro.dev (only if this is your driver)
xcrun|xcrun|-|mobile|optional|iOS simulator control via xcrun simctl|comes with Xcode (macOS)
ffmpeg|ffmpeg|optional/optional|both|optional|screen recordings as video evidence|your package manager
python3|python3|optional/optional|-|-|fixtures and probes|your package manager
shellcheck|shellcheck|optional/optional|-|-|lint the skill scripts themselves|your package manager
TOOLS

if [ "$JSON" = 1 ]; then
  printf '{"profile":"%s","front_end":"%s","required_missing":%d,"recommended_missing":%d,"optional_missing":%d,"tools":[%s]}\n' \
    "$PROFILE" "$FRONTEND" "$req_missing" "$rec_missing" "$opt_missing" "$jrows"
else
  printf 'QA prerequisites — profile: %s, front-end: %s\n\n' "$PROFILE" "$FRONTEND"
  printf '%s' "$rows"
  printf '\nsummary: required missing: %d, recommended missing: %d, optional missing: %d\n' \
    "$req_missing" "$rec_missing" "$opt_missing"
fi

if [ "$req_missing" -gt 0 ]; then exit 1; fi
if [ "$STRICT" = 1 ] && [ "$rec_missing" -gt 0 ]; then exit 1; fi
exit 0
