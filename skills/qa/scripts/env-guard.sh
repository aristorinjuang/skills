#!/usr/bin/env bash
# env-guard.sh — production-signal and dedicated-database checks for QA runs.
#
# Usage:
#   scripts/env-guard.sh <project-root> [--profile local|staging|unknown]
#                        [--env-file <path>]... [--base-url <url>]... [--strict] [--json]
#
# Reads env files WITHOUT sourcing them and reports (masked):
#   - production-looking environment values, base URLs, or live payment keys
#   - whether a local run has a dedicated test database (TEST_DATABASE_URL
#     distinct from DATABASE_URL, or a test/qa/scratch/staging-marked database;
#     a shared "dev" database does not qualify)
#   - real-looking outbound mail hosts and paid provider keys needing caps
# By default exactly one known env file (.env.test, .env.qa, .env.staging,
# .env.local, .env.development, .env) may exist: files are never merged, so a
# later file cannot hide an earlier file's production signal. If several
# exist the guard REFUSES and asks for --env-file naming the file the test
# stack will actually load — launch the stack with that same file.
# Values are never printed: hosts/ports/db names only, credentials stripped.
#
# Exit codes: 0 = no FAIL findings, 1 = FAIL (or WARN with --strict),
# 2 = usage error. Exit 0 alone is NOT a safety verdict on staging: run with
# --strict there, or get the user's explicit acknowledgement per WARN.
set -u
if [ "${BASH_VERSINFO[0]:-0}" -lt 4 ]; then
  printf 'env-guard.sh: requires bash >= 4 (this is %s); macOS ships bash 3.2 — use Homebrew bash or another host.\n' "${BASH_VERSION:-unknown}" >&2
  exit 2
fi

usage() { awk 'NR==1{next} /^set -u/{exit} {sub(/^# ?/,""); print}' "$0"; }

ROOT="" PROFILE=unknown JSON=0 STRICT=0
ENV_FILES=()
BASE_URLS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --profile)    PROFILE="${2:-}"; shift 2 ;;
    --profile=*)  PROFILE="${1#--profile=}"; shift ;;
    --env-file)   ENV_FILES+=("${2:-}"); shift 2 ;;
    --base-url)   BASE_URLS+=("${2:-}"); shift 2 ;;
    --base-url=*) BASE_URLS+=("${1#--base-url=}"); shift ;;
    --strict)     STRICT=1; shift ;;
    --json)       JSON=1; shift ;;
    -h|--help)    usage; exit 0 ;;
    -*) printf 'env-guard.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      if [ -z "$ROOT" ]; then ROOT="$1"
      else printf 'env-guard.sh: unexpected argument: %s\n' "$1" >&2; exit 2
      fi
      shift ;;
  esac
done
case "$PROFILE" in
  local|staging|unknown) ;;
  *) printf 'env-guard.sh: --profile must be local, staging, or unknown (got "%s")\n' "$PROFILE" >&2; exit 2 ;;
esac
[ -n "$ROOT" ] || { usage >&2; exit 2; }
[ -d "$ROOT" ] || { printf 'env-guard.sh: not a directory: %s\n' "$ROOT" >&2; exit 2; }

declare -A VAL=()
text_lines=()
json_rows=()
n_fail=0 n_warn=0 n_ok=0
any_prod_signal=0 any_live_key=0 live_key_found=0 env_ambiguous=0
selected_env_files=()

json_escape() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }

finding() {
  # $1 level OK|WARN|FAIL, $2 code, $3 message (already secret-free)
  local level="$1" code="$2" msg="$3"
  case "$level" in
    FAIL) n_fail=$((n_fail + 1)) ;;
    WARN) n_warn=$((n_warn + 1)) ;;
    *)    n_ok=$((n_ok + 1)) ;;
  esac
  text_lines+=("$(printf '%-4s %-22s %s' "$level" "$code" "$msg")")
  json_rows+=("{\"level\":\"$level\",\"code\":\"$(json_escape "$code")\",\"message\":\"$(json_escape "$msg")\"}")
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

trim_left()  { local s="$1"; while [ "${s}" != "${s# }" ] || [ "${s}" != "${s#	}" ]; do s="${s#?}"; done; printf '%s' "$s"; }
trim_right() { local s="$1"; while [ "${s}" != "${s% }" ] || [ "${s}" != "${s%	}" ]; do s="${s%?}"; done; printf '%s' "$s"; }

load_env_file() {
  local file="$1" line key value
  [ -f "$file" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    line="$(trim_left "$line")"
    [ -z "$line" ] && continue
    case "$line" in \#*) continue ;; esac
    case "$line" in export\ *) line="${line#export }" ;; esac
    case "$line" in *=*) ;; *) continue ;; esac
    key="$(trim_right "$(trim_left "${line%%=*}")")"
    value="$(trim_right "$(trim_left "${line#*=}")")"
    case "$key" in ''|*[!A-Za-z0-9_]*|[0-9]*) continue ;; esac
    # Strip one level of surrounding quotes.
    if [ "${#value}" -ge 2 ]; then
      case "$value" in
        \"*\") value="${value:1:${#value}-2}" ;;
        \'*\') value="${value:1:${#value}-2}" ;;
      esac
    fi
    VAL["$key"]="$value"
    # Remember signals even if a later explicit file overrides them (fail closed).
    case "$key" in
      APP_ENV|ENV|ENVIRONMENT|NODE_ENV|GO_ENV|RUNTIME_ENV|ENV_NAME)
        case "$(lower "$value")" in prod|production|live) any_prod_signal=1 ;; esac ;;
    esac
    case "$value" in sk_live_*) any_live_key=1 ;; esac
  done < "$file"
  return 0
}

getval() { printf '%s' "${VAL[$1]:-}"; }

# --- URL parsing (masked output only) -------------------------------------
P_SCHEME="" P_HOST="" P_PORT="" P_DB="" P_PATH="" P_USERINFO=0
parse_url() {
  local url="$1" rest auth pathpart hostport after tmp
  P_SCHEME=""; P_HOST=""; P_PORT=""; P_DB=""; P_PATH=""; P_USERINFO=0
  case "$url" in
    *://*) P_SCHEME="${url%%://*}"; rest="${url#*://}" ;;
    *) rest="$url" ;;
  esac
  # Split authority from path FIRST, then strip userinfo from the authority
  # only (longest match: passwords may contain '@' or '?'). Stripping the
  # query first would leak a password fragment into the "host" output.
  case "$rest" in
    */*) auth="${rest%%/*}"; pathpart="${rest#*/}" ;;
    *)   auth="$rest"; pathpart="" ;;
  esac
  case "$auth" in
    *@*) P_USERINFO=1; auth="${auth##*@}" ;;
  esac
  auth="${auth%%\?*}"; auth="${auth%%#*}"
  pathpart="${pathpart%%\?*}"; pathpart="${pathpart%%#*}"
  hostport="$auth"
  P_PATH="$pathpart"
  P_DB="${P_PATH%%/*}"
  if [ "${hostport#\[}" != "$hostport" ]; then
    tmp="${hostport#\[}"; P_HOST="${tmp%%]*}"; after="${tmp#*]}"
    case "$after" in :*) P_PORT="${after#:}" ;; esac
  elif [ "${hostport#*:}" != "$hostport" ]; then
    P_HOST="${hostport%%:*}"; P_PORT="${hostport#*:}"
  else
    P_HOST="$hostport"
  fi
  P_PORT="${P_PORT%%/*}"
}
masked_endpoint() {
  parse_url "$1"
  local out=""
  [ -n "$P_HOST" ] && out="$P_HOST"
  [ -n "$P_PORT" ] && out="$out:$P_PORT"
  [ -n "$P_DB" ] && out="$out/$P_DB"
  [ -z "$out" ] && out="(path only)"
  printf '%s' "$out"
}
is_local_host() {
  local h; h="$(lower "$1")"
  case "$h" in
    localhost|::1|127.*|10.*|192.168.*|172.16.*|172.17.*|172.18.*|172.19.*|172.2[0-9].*|172.3[01].*|*.local|*.test|*.internal)
      return 0 ;;
  esac
  case "$h" in
    *.*) return 1 ;;
    *)
      # Single-label service name (db, redis, mailpit, …) — unless it itself
      # looks production-labelled (prod-db, production-mysql, live-redis).
      case "$h" in *prod*|*production*|*live*) return 1 ;; *) return 0 ;; esac ;;
  esac
}
marker_present() {
  # $1 string, $2 term. True when the term appears at a word boundary, so
  # "latest" does not match "test" and "qatar" does not match "qa".
  local s re
  s="$(lower "$1")"
  re="(^|[^a-z0-9])${2}([^a-z0-9]|$)"
  [[ "$s" =~ $re ]]
}
has_test_marker() {
  local s; s="$(lower "$1")"
  case "$s" in localhost) return 0 ;; esac
  local term
  for term in staging test testing qa dev scratch local internal; do
    marker_present "$s" "$term" && return 0
  done
  return 1
}
has_dedicated_marker() {
  # Stricter than has_test_marker: a shared "dev" (or plain localhost) database
  # is NOT a dedicated test database. Only explicit test markings qualify.
  local term
  for term in staging test testing qa scratch e2e rehearsal; do
    marker_present "$1" "$term" && return 0
  done
  return 1
}
looks_production_host() {
  local h; h="$(lower "$1")"
  is_local_host "$h" && return 1
  case "$h" in
    *prod*|*production*|*live*) return 0 ;;
  esac
  return 1
}

# --- collect env files -----------------------------------------------------
explicit_files=0
if [ "${#ENV_FILES[@]}" -gt 0 ]; then
  explicit_files=1
  kept=()
  for f in "${ENV_FILES[@]}"; do
    [ -n "$f" ] || continue
    if [ -f "$f" ]; then kept+=("$f"); else finding FAIL env-file-missing "env file not found: $f"; fi
  done
  ENV_FILES=("${kept[@]:-}")
  [ "${#ENV_FILES[@]}" -eq 1 ] && [ -z "${ENV_FILES[0]}" ] && ENV_FILES=()
  selected_env_files=("${ENV_FILES[@]:-}")
  [ "${#selected_env_files[@]}" -eq 1 ] && [ -z "${selected_env_files[0]}" ] && selected_env_files=()
else
  # Judge exactly ONE file. Merging several env files lets a later benign
  # value hide an earlier production signal, and guessing which file the
  # stack loads is unsafe — so several candidates = refuse, ask for explicit.
  found_files=()
  for cand in "$ROOT/.env.test" "$ROOT/.env.qa" "$ROOT/.env.staging" \
              "$ROOT/.env.local" "$ROOT/.env.development" "$ROOT/.env"; do
    [ -f "$cand" ] && found_files+=("$cand")
  done
  if [ "${#found_files[@]}" -eq 1 ]; then
    ENV_FILES=("${found_files[@]}"); selected_env_files=("${found_files[@]}")
  elif [ "${#found_files[@]}" -gt 1 ]; then
    found_list=""
    for cand in "${found_files[@]}"; do
      [ -n "$found_list" ] && found_list="$found_list, "
      found_list="$found_list$cand"
    done
    env_ambiguous=1
    finding FAIL env-ambiguous "multiple env files present ($found_list) — pass --env-file <the file the test stack will load> and launch the stack with that same file"
  fi
fi

loaded=0
for f in "${ENV_FILES[@]:-}"; do
  [ -n "$f" ] || continue
  if load_env_file "$f"; then loaded=$((loaded + 1)); fi
done

if [ "$loaded" -eq 0 ] && [ "$explicit_files" = 0 ] && [ "$env_ambiguous" = 0 ]; then
  if [ "$PROFILE" = local ]; then
    finding FAIL env-unverified "no env file found under $ROOT — cannot prove a dedicated test environment; create one (e.g. .env.test) or pass --env-file"
  else
    finding WARN env-unverified "no env file found under $ROOT — environment signals are unverified; pass --env-file or confirm manually"
  fi
fi

# --- production environment values ----------------------------------------
prod_env=0
for k in APP_ENV ENV ENVIRONMENT NODE_ENV GO_ENV RUNTIME_ENV ENV_NAME; do
  v="$(lower "$(getval "$k")")"
  case "$v" in
    prod|production|live)
      finding FAIL prod-env "environment variable $k marks this as production"
      prod_env=1 ;;
  esac
done

# --- live-looking payment keys / sandbox flags (key names only) -----------
# (Count-guarded key expansion: safe for empty maps under `set -u` on bash 4.0–4.3,
# and avoids indirect-expansion syntax whose error messages can echo values.)
if [ "${#VAL[@]}" -gt 0 ]; then
for k in "${!VAL[@]}"; do
  v="${VAL[$k]}"
  ku="$(printf '%s' "$k" | tr '[:lower:]' '[:upper:]')"
  case "$v" in
    sk_live_*)
      live_key_found=1
      finding FAIL live-payment-key "live-looking payment secret present in $k (value not shown)" ;;
  esac
  case "$ku" in
    *SANDBOX*)
      vl="$(lower "$v")"
      case "$vl" in
        false|0|no|off)
          case "$ku" in
            *PAYMENT*|*MIDTRANS*|*STRIPE*|*PAYPAL*|*BILLING*)
              finding WARN payments-livepossible "$k=false — payments may be live; sandbox them or agree a spend cap" ;;
          esac ;;
      esac ;;
  esac
done
fi

# Signals from an overridden earlier file still refuse the run (fail closed).
if [ "$any_prod_signal" = 1 ] && [ "$prod_env" = 0 ]; then
  finding FAIL prod-env "an earlier env file marked production (later overridden) — still refused"
  prod_env=1
fi
if [ "$any_live_key" = 1 ] && [ "$live_key_found" = 0 ]; then
  finding FAIL live-payment-key "a live-looking payment secret was present in an overridden env value (value not shown)"
fi

# --- paid provider keys present (spend-cap reminder; names only) ----------
for k in OPENAI_API_KEY ANTHROPIC_API_KEY GOOGLE_GENERATIVE_AI_API_KEY GOOGLE_API_KEY \
         META_API_KEY GROQ_API_KEY MISTRAL_API_KEY CEREBRAS_API_KEY ELEVENLABS_API_KEY \
         MIDTRANS_SERVER_KEY STRIPE_SECRET_KEY; do
  if [ -n "$(getval "$k")" ]; then
    finding WARN provider-key-present "$k is set — target-side spend needs an agreed cap (stage 3)"
  fi
done

# --- outbound mail ---------------------------------------------------------
for k in SMTP_HOST MAIL_HOST EMAIL_HOST; do
  v="$(getval "$k")"
  [ -n "$v" ] || continue
  mh="$v"
  case "$mh" in *://*) mh="${mh#*://}"; mh="${mh%%/*}" ;; esac
  mh="${mh%%:*}"
  if ! is_local_host "$mh" && ! has_test_marker "$mh"; then
    finding WARN mail-host-remote "$k points at a non-local host — confirm it is a sink/sandbox, not real mail"
  fi
done

# --- databases -------------------------------------------------------------
DB_KEYS="TEST_DATABASE_URL DATABASE_URL DB_URL POSTGRES_URL PSQL_URL MYSQL_URL MARIADB_URL"
chosen_db="" chosen_key=""
for k in $DB_KEYS; do
  if [ -n "$(getval "$k")" ]; then chosen_db="$(getval "$k")"; chosen_key="$k"; break; fi
done
test_db_url="$(getval TEST_DATABASE_URL)"
prod_db_url="$(getval DATABASE_URL)"

if [ "$PROFILE" = local ]; then
  sqlite_path=""
  for k in DATABASE_PATH DB_PATH SQLITE_PATH SQLITE_FILE; do
    [ -n "$(getval "$k")" ] && sqlite_path="$(getval "$k")" && break
  done
  if [ -n "$test_db_url" ] && [ -n "$prod_db_url" ] && [ "$test_db_url" != "$prod_db_url" ]; then
    finding OK db-dedicated "TEST_DATABASE_URL is distinct from DATABASE_URL ($(masked_endpoint "$test_db_url") vs $(masked_endpoint "$prod_db_url"))"
    parse_url "$test_db_url"
    if looks_production_host "$P_HOST"; then
      finding FAIL db-production-host "TEST_DATABASE_URL host looks production-like: $(masked_endpoint "$test_db_url")"
    fi
  elif [ -n "$chosen_db" ]; then
    parse_url "$chosen_db"
    if is_local_host "$P_HOST" && { has_dedicated_marker "$P_HOST" || has_dedicated_marker "$P_DB" || has_dedicated_marker "$P_PATH"; }; then
      finding OK db-dedicated "dedicated-looking test database: $(masked_endpoint "$chosen_db")"
    elif has_dedicated_marker "$P_HOST" || has_dedicated_marker "$P_DB"; then
      finding OK db-dedicated "dedicated-looking test database: $(masked_endpoint "$chosen_db")"
    else
      finding FAIL db-not-dedicated "local profile database $(masked_endpoint "$chosen_db") is not marked dedicated (staging/test/qa/scratch) — a shared dev database does not qualify; provide a dedicated test database or TEST_DATABASE_URL before testing locally"
    fi
    if looks_production_host "$P_HOST"; then
      finding FAIL db-production-host "database host looks like production: $(masked_endpoint "$chosen_db")"
    fi
  elif [ -n "$sqlite_path" ]; then
    if has_dedicated_marker "$sqlite_path"; then
      finding OK db-dedicated "dedicated-looking SQLite path (basename only): $(basename "$sqlite_path")"
    else
      finding FAIL db-not-dedicated "SQLite path $(basename "$sqlite_path") is not marked dedicated — use a copied/test file (e.g. *_test.db) for local runs"
    fi
  else
    finding FAIL db-unverified "no database URL found — cannot prove a dedicated local test database"
  fi
else
  for k in $DB_KEYS; do
    v="$(getval "$k")"
    [ -n "$v" ] || continue
    parse_url "$v"
    if looks_production_host "$P_HOST"; then
      finding WARN db-production-host "$k host looks production-like: $(masked_endpoint "$v") — confirm this is staging, not production"
    fi
  done
fi

# --- base URLs --------------------------------------------------------------
url_list=()
for u in "${BASE_URLS[@]:-}"; do [ -n "$u" ] && url_list+=("$u"); done
for k in BASE_URL APP_URL PUBLIC_URL SITE_URL FRONTEND_URL API_BASE_URL; do
  v="$(getval "$k")"
  [ -n "$v" ] && url_list+=("$v")
done
for u in "${url_list[@]:-}"; do
  [ -n "$u" ] || continue
  parse_url "$u"
  if [ -z "$P_HOST" ]; then
    finding FAIL base-url-malformed "could not parse a host from a base URL"
    continue
  fi
  if [ "$P_USERINFO" = 1 ]; then
    finding WARN base-url-userinfo "base URL embeds credentials (host: $(masked_endpoint "$u")) — move them to the secrets dir"
  fi
  if is_local_host "$P_HOST"; then
    finding OK base-url-local "base URL host is local/test: $(masked_endpoint "$u")"
    continue
  fi
  if has_test_marker "$P_HOST"; then
    finding OK base-url-test "base URL host is marked testing/staging: $(masked_endpoint "$u")"
    continue
  fi
  if [ "$PROFILE" = local ]; then
    finding FAIL base-url-remote "local profile with a non-local base URL: $(masked_endpoint "$u") — a local run must target the dedicated local stack"
  elif [ "$prod_env" = 1 ]; then
    finding FAIL base-url-production "production-marked environment with base URL: $(masked_endpoint "$u")"
  else
    finding WARN base-url-productionlike "base URL host looks like a bare production domain: $(masked_endpoint "$u") — confirm it is staging/testing"
  fi
done

# --- report -----------------------------------------------------------------
judged_csv=""
for f in "${selected_env_files[@]:-}"; do
  [ -n "$f" ] || continue
  [ -n "$judged_csv" ] && judged_csv="$judged_csv,"
  judged_csv="$judged_csv$f"
done
[ -n "$judged_csv" ] || judged_csv="none"

status="pass"
[ "$n_warn" -gt 0 ] && status="warn"
[ "$n_fail" -gt 0 ] && status="fail"

if [ "$JSON" = 1 ]; then
  joined=""
  for row in "${json_rows[@]:-}"; do
    [ -n "$row" ] || continue
    [ -n "$joined" ] && joined="$joined,"
    joined="$joined$row"
  done
  printf '{"profile":"%s","status":"%s","fail":%d,"warn":%d,"ok":%d,"env_files_loaded":%d,"judged_env_files":"%s","findings":[%s]}\n' \
    "$PROFILE" "$status" "$n_fail" "$n_warn" "$n_ok" "$loaded" "$(json_escape "$judged_csv")" "$joined"
else
  printf 'env-guard — profile: %s, env files loaded: %d, judged: %s\n\n' "$PROFILE" "$loaded" "$judged_csv"
  for line in "${text_lines[@]:-}"; do [ -n "$line" ] && printf '%s\n' "$line"; done
  printf '\nsummary: %d FAIL, %d WARN, %d OK — status: %s\n' "$n_fail" "$n_warn" "$n_ok" "$status"
  if [ "$n_fail" -gt 0 ]; then
    printf 'Production or unverified environments are refused. Fix the FAIL items or confirm manually with the user before any traffic.\n'
  fi
fi

if [ "$n_fail" -gt 0 ]; then exit 1; fi
if [ "$STRICT" = 1 ] && [ "$n_warn" -gt 0 ]; then exit 1; fi
exit 0
