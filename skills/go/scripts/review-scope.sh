#!/usr/bin/env bash
# review-scope.sh — decide what a code review covers. Read-only.
#
# Usage:
#   scripts/review-scope.sh [--json] [--root <dir>] [--diff-file <path>]
#                           [--max-lines N] [--max-files N] [SCOPE]
#
#   SCOPE   (empty)  auto: uncommitted changes first; if none, commits not yet
#                    pushed; if none, commits not yet merged into the default
#                    branch
#           branch   everything since the fork point with the upstream (or the
#                    default branch), uncommitted changes included
#           <ref>    everything since the fork point with <ref>, uncommitted
#                    changes included
#           <a>..<b> the committed changes from a to b only
#
# Prints the mode, base/head, the commit range (SHAs and dates only — commit
# messages are never read), the changed and untracked files, what was excluded
# from reading (generated, vendored, binary, and credential-looking files —
# skipped by NAME, never opened), Go facts that affect the review gates
# (booleans only: no value that could hold a credential is printed), and two
# fingerprints — diff_hash (tracked diff) and tree_hash (working-tree state) —
# to compare before and after a review.
#
#   --json           machine-readable output
#   --root <dir>     repository root (default: the one containing the cwd)
#   --diff-file <p>  also write the tracked diff to <p>, leaving out the files
#                    that are skipped from reading; writes nothing else
#   --max-lines N    "large" threshold in changed lines (default 3000)
#   --max-files N    "large" threshold in reviewable files (default 40)
#
# Changes nothing: read-only git plumbing (no external diff drivers, no
# textconv, no optional index locks), no network, no Go command that builds,
# downloads, or writes.
#
# Exit codes: 0 = scope determined, 1 = nothing to review / not a git
#             repository, 2 = usage error.
set -u

usage() {
  cat <<'EOF'
review-scope.sh [--json] [--root <dir>] [--diff-file <path>] [--max-lines N] [--max-files N] [SCOPE]

  SCOPE     (empty) auto — uncommitted, else unpushed, else unmerged
            branch | <ref> | <a>..<b>
  --json          machine-readable output
  --root <dir>    repository root (default: the one containing the cwd)
  --diff-file <p> also write the tracked diff to <p> (skipped files left out)
  --max-lines N   "large" threshold in changed lines (default 3000)
  --max-files N   "large" threshold in reviewable files (default 40)
  -h, --help      this text
EOF
}

need_value() { printf 'review-scope.sh: %s needs a value\n\n' "$1" >&2; usage >&2; exit 2; }
is_uint() { case "$1" in ''|*[!0-9]*) return 1 ;; *) return 0 ;; esac; }

JSON=0 ROOT="" DIFF_FILE="" MAX_LINES=3000 MAX_FILES=40 SCOPE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --json) JSON=1; shift ;;
    --root)
      [ $# -ge 2 ] || need_value "$1"; ROOT="$2"; shift 2 ;;
    --root=*) ROOT="${1#--root=}"; shift ;;
    --diff-file)
      [ $# -ge 2 ] || need_value "$1"; DIFF_FILE="$2"; shift 2 ;;
    --diff-file=*) DIFF_FILE="${1#--diff-file=}"; shift ;;
    --max-lines)
      [ $# -ge 2 ] || need_value "$1"; MAX_LINES="$2"; shift 2 ;;
    --max-lines=*) MAX_LINES="${1#--max-lines=}"; shift ;;
    --max-files)
      [ $# -ge 2 ] || need_value "$1"; MAX_FILES="$2"; shift 2 ;;
    --max-files=*) MAX_FILES="${1#--max-files=}"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) printf 'review-scope.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
    *)
      [ -z "$SCOPE" ] || { printf 'review-scope.sh: one SCOPE at a time (got "%s" and "%s")\n\n' "$SCOPE" "$1" >&2; exit 2; }
      SCOPE="$1"; shift ;;
  esac
done
is_uint "$MAX_LINES" || { printf 'review-scope.sh: --max-lines must be a number\n' >&2; exit 2; }
is_uint "$MAX_FILES" || { printf 'review-scope.sh: --max-files must be a number\n' >&2; exit 2; }

# --- locate the repository ---------------------------------------------------
if [ -z "$ROOT" ]; then
  ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    printf 'review-scope.sh: not a git repository — run inside one or pass --root <dir>\n' >&2; exit 1; }
elif [ ! -d "$ROOT" ]; then
  printf 'review-scope.sh: not a directory: %s\n' "$ROOT" >&2; exit 2
fi
git() { GIT_OPTIONAL_LOCKS=0 command git -C "$ROOT" "$@"; }
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  printf 'review-scope.sh: %s is not a git working tree\n' "$ROOT" >&2; exit 1; }

sha256_stdin() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1
  else shasum -a 256 | cut -d' ' -f1; fi
}
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# --- repository state --------------------------------------------------------
GITDIR="$(git rev-parse --git-dir 2>/dev/null || true)"
case "$GITDIR" in /*) ;; *) GITDIR="$ROOT/$GITDIR" ;; esac
WARN=""
for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG rebase-merge rebase-apply; do
  [ -e "$GITDIR/$marker" ] && WARN="${WARN}git operation in progress ($marker); "
done
HEAD_REF="$(git symbolic-ref -q --short HEAD 2>/dev/null || true)"
[ -z "$HEAD_REF" ] && WARN="${WARN}detached HEAD; "
HEAD_SHA="$(git rev-parse HEAD 2>/dev/null || true)"
[ -n "$HEAD_SHA" ] || { printf 'review-scope.sh: no commits yet in %s — nothing to diff against\n' "$ROOT" >&2; exit 1; }

UPSTREAM=""
[ -n "$HEAD_REF" ] && UPSTREAM="$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
# The default branch to compare against when there is no upstream: origin/HEAD
# (or main/master/trunk/develop on origin, then on the first remote, then local).
DEFAULT_REF=""
first_remote="$(git remote 2>/dev/null | head -n 1)"
for remote in origin "$first_remote"; do
  [ -n "$remote" ] || continue
  for branch in HEAD main master trunk develop; do
    if git rev-parse --verify --quiet "$remote/$branch" >/dev/null 2>&1; then DEFAULT_REF="$remote/$branch"; break 2; fi
  done
done
if [ -z "$DEFAULT_REF" ]; then
  for branch in main master; do
    if git rev-parse --verify --quiet "$branch" >/dev/null 2>&1; then DEFAULT_REF="$branch"; break; fi
  done
fi
ahead() { git rev-list --count "$1..$HEAD_SHA" 2>/dev/null || printf '0'; }
AHEAD_UPSTREAM=0; [ -n "$UPSTREAM" ] && AHEAD_UPSTREAM="$(ahead "$UPSTREAM")"
AHEAD_DEFAULT=0; [ -n "$DEFAULT_REF" ] && AHEAD_DEFAULT="$(ahead "$DEFAULT_REF")"

STATUS="$(git status --porcelain=v1 --untracked-files=all 2>/dev/null || true)"
HAS_UNCOMMITTED=0; [ -n "$STATUS" ] && HAS_UNCOMMITTED=1

# --- mode & base -------------------------------------------------------------
BASE="" BASE_LABEL="" RANGE_HEAD="" MODE=""
case "$SCOPE" in
  '')
    if [ "$HAS_UNCOMMITTED" = 1 ]; then
      MODE=uncommitted; BASE="$HEAD_SHA"; BASE_LABEL="HEAD (working tree)"
    elif [ -n "$UPSTREAM" ] && [ "$AHEAD_UPSTREAM" -gt 0 ]; then
      MODE=unpushed; BASE="$(git merge-base "$UPSTREAM" "$HEAD_SHA")"; BASE_LABEL="$UPSTREAM"
    elif [ -n "$DEFAULT_REF" ] && [ "$AHEAD_DEFAULT" -gt 0 ]; then
      MODE=unmerged; BASE="$(git merge-base "$DEFAULT_REF" "$HEAD_SHA")"; BASE_LABEL="$DEFAULT_REF"
    else
      MODE=none
    fi ;;
  branch)
    ref="$UPSTREAM"; [ -n "$ref" ] || ref="$DEFAULT_REF"
    [ -n "$ref" ] || { printf 'review-scope.sh: no upstream and no default branch found — pass a ref (e.g. origin/main) or a range a..b\n' >&2; exit 1; }
    MODE=branch; BASE="$(git merge-base "$ref" "$HEAD_SHA")"; BASE_LABEL="$ref" ;;
  *..*)
    a="${SCOPE%%..*}"; b="${SCOPE#*..}"
    for r in "$a" "$b"; do
      git rev-parse --verify --quiet "$r^{commit}" >/dev/null 2>&1 || { printf 'review-scope.sh: unknown ref in range: %s\n' "$r" >&2; exit 1; }
    done
    MODE=explicit-range; BASE_LABEL="$a"
    RANGE_HEAD="$(git rev-parse "$b^{commit}")"
    BASE="$(git merge-base "$a" "$b" 2>/dev/null || true)"
    if [ -z "$BASE" ]; then BASE="$(git rev-parse "$a^{commit}")"; WARN="${WARN}no merge base for $SCOPE — diffing from $a; "; fi ;;
  *)
    git rev-parse --verify --quiet "$SCOPE^{commit}" >/dev/null 2>&1 || { printf 'review-scope.sh: unknown ref: %s\n' "$SCOPE" >&2; exit 1; }
    MODE=explicit-ref; BASE="$(git merge-base "$SCOPE" "$HEAD_SHA")"; BASE_LABEL="$SCOPE" ;;
esac

# git diff arguments: working tree vs BASE, or the two commits of a range.
DIFF_ARGS=("$BASE")
[ -n "$RANGE_HEAD" ] && DIFF_ARGS+=("$RANGE_HEAD")
GITDIFF=(git diff --no-ext-diff --no-textconv --no-color)

# --- changed & untracked files ----------------------------------------------
NAME_STATUS="$("${GITDIFF[@]}" --name-status --no-renames "${DIFF_ARGS[@]}" 2>/dev/null || true)"
NUMSTAT="$("${GITDIFF[@]}" --numstat "${DIFF_ARGS[@]}" 2>/dev/null || true)"
UNTRACKED=""
[ -z "$RANGE_HEAD" ] && UNTRACKED="$(git ls-files --others --exclude-standard 2>/dev/null || true)"

# Credential-looking files are skipped by name and never opened, so their
# contents never reach the review. Example templates stay reviewable.
is_sensitive() {
  lc="$(lower "$1")"; b="${lc##*/}"
  case "$lc" in .ssh/*|*/.ssh/*|.aws/*|*/.aws/*|.gnupg/*|*/.gnupg/*) return 0 ;; esac
  case "$b" in
    .env) return 0 ;;
    .env.*) case "$b" in .env.example|.env.sample|.env.template|.env.dist|.env.defaults) return 1 ;; *) return 0 ;; esac ;;
    *.pem|*.key|*.p12|*.pfx|*.jks|*.keystore|*.kdbx) return 0 ;;
    id_rsa*|id_dsa*|id_ecdsa*|id_ed25519*) return 0 ;;
    .netrc|_netrc|.git-credentials|.pgpass|.htpasswd|credentials.json|*service-account*.json) return 0 ;;
  esac
  return 1
}
# Generated and vendored code is covered by the gates, not read line by line.
is_generated_path() {
  lc="$(lower "$1")"; b="${lc##*/}"
  case "$lc" in vendor/*|*/vendor/*|mocks/*|*/mocks/*) return 0 ;; esac
  case "$b" in *.pb.go|*.pb.gw.go|*.pb.validate.go|*_mock.go|mock_*.go|*_gen.go|*_string.go|go.sum) return 0 ;; esac
  return 1
}
has_generated_header() { head -n 5 -- "$1" 2>/dev/null | grep -Eq '^// Code generated .* DO NOT EDIT\.'; }
is_binary_file() { [ ! -s "$1" ] || ! grep -Iq . -- "$1" 2>/dev/null; }

REVIEW="" REVIEWABLE_COUNT=0 SKIPPED_SENSITIVE="" EXCLUDED_GENERATED="" EXCLUDED_BINARY=""
ADDED=0 MODIFIED=0 DELETED=0 OTHER=0 LINES_ADDED=0 LINES_DELETED=0
n_go=0
while IFS=$'\t' read -r status path; do
  [ -n "$path" ] || continue
  case "$status" in A) ADDED=$((ADDED + 1)) ;; M) MODIFIED=$((MODIFIED + 1)) ;; D) DELETED=$((DELETED + 1)) ;; *) OTHER=$((OTHER + 1)) ;; esac
  nums="$(printf '%s\n' "$NUMSTAT" | awk -F'\t' -v p="$path" '$3 == p { print $1 " " $2; exit }')"
  a="${nums%% *}"; d="${nums##* }"
  if [ "$a" != "-" ]; then LINES_ADDED=$((LINES_ADDED + a)); LINES_DELETED=$((LINES_DELETED + d)); fi
  if is_sensitive "$path"; then SKIPPED_SENSITIVE="$SKIPPED_SENSITIVE$path
"; continue; fi
  if [ "$a" = "-" ]; then EXCLUDED_BINARY="$EXCLUDED_BINARY$path
"; continue; fi
  if is_generated_path "$path" || { [ "$status" != D ] && [ -f "$ROOT/$path" ] && has_generated_header "$ROOT/$path"; }; then
    EXCLUDED_GENERATED="$EXCLUDED_GENERATED$path
"; continue
  fi
  case "$path" in *.go) n_go=$((n_go + 1)) ;; esac
  REVIEW="$REVIEW$status	$path
"
  REVIEWABLE_COUNT=$((REVIEWABLE_COUNT + 1))
done <<< "$NAME_STATUS"

UNTRACKED_COUNT=0
while IFS= read -r path; do
  [ -n "$path" ] || continue
  UNTRACKED_COUNT=$((UNTRACKED_COUNT + 1)); ADDED=$((ADDED + 1))
  full="$ROOT/$path"
  if is_sensitive "$path"; then SKIPPED_SENSITIVE="$SKIPPED_SENSITIVE$path
"; continue; fi
  if [ ! -f "$full" ] || is_binary_file "$full"; then EXCLUDED_BINARY="$EXCLUDED_BINARY$path
"; continue; fi
  if is_generated_path "$path" || has_generated_header "$full"; then EXCLUDED_GENERATED="$EXCLUDED_GENERATED$path
"; continue; fi
  lines="$(wc -l < "$full" 2>/dev/null | tr -d ' ')"
  [ -n "$lines" ] && LINES_ADDED=$((LINES_ADDED + lines))
  case "$path" in *.go) n_go=$((n_go + 1)) ;; esac
  REVIEW="$REVIEW?	$path
"
  REVIEWABLE_COUNT=$((REVIEWABLE_COUNT + 1))
done <<< "$UNTRACKED"

if [ "$REVIEWABLE_COUNT" -eq 0 ] && [ "$OTHER" -eq 0 ] && [ "$DELETED" -eq 0 ]; then
  if [ -n "$SKIPPED_SENSITIVE$EXCLUDED_GENERATED$EXCLUDED_BINARY" ]; then
    MODE="skipped-only"
  else
    MODE=none
  fi
fi

# --- commits (SHAs and dates only — messages are never read) -------------------
COMMITS="$([ "$BASE" = "${RANGE_HEAD:-$HEAD_SHA}" ] && printf '' || git log --format='%h %ad' --date=short "$BASE..${RANGE_HEAD:-$HEAD_SHA}" 2>/dev/null || true)"
COMMIT_COUNT="$(printf '%s' "$COMMITS" | grep -c . || true)"
COMMITS_OUTSIDE=0
[ "$MODE" = uncommitted ] && COMMITS_OUTSIDE="$([ -n "$UPSTREAM" ] && printf '%s' "$AHEAD_UPSTREAM" || printf '%s' "$AHEAD_DEFAULT")"

# --- supply-chain facts from go.mod / build config -----------------------------
MODULES_ADDED="" DIRECTIVES_CHANGED="" BUILD_CONFIG=""
if printf '%s\n' "$NAME_STATUS" | awk -F'\t' '$2 == "go.mod" { found=1 } END { exit !found }'; then
  mod="$( "${GITDIFF[@]}" -- go.mod "${DIFF_ARGS[@]}" 2>/dev/null || true)"
  MODULES_ADDED="$(printf '%s\n' "$mod" | sed -n -E 's/^\+[[:space:]]*([A-Za-z0-9._/~*-]+\/[A-Za-z0-9._~-]+)[[:space:]]+(v[0-9][^[:space:]]*).*/\1@\2/p')"
  DIRECTIVES_CHANGED="$(printf '%s\n' "$mod" | sed -n -E 's/^\+(go|toolchain)[[:space:]].*/\1/p' | tr '\n' ' ')"
fi
BUILD_CONFIG="$(printf '%s\n%s\n' "$NAME_STATUS" "$UNTRACKED" | awk -F'\t' '{ print $NF }' | grep -E '(^|/)(Makefile|Taskfile\.ya?ml|\.golangci\.ya?ml|Dockerfile[^/]*|docker-compose[^/]*\.ya?ml|go\.mod|go\.sum)$|^\.github/workflows/[^/]+\.ya?ml$' | sort -u | tr '\n' ' ')"
GO_LOCAL_VERSION=""; GO_MOD_GO=""; GO_MOD_TOOLCHAIN=""
if [ -f "$ROOT/go.mod" ]; then
  GO_MOD_GO="$(sed -n 's/^go //p' "$ROOT/go.mod" | head -n 1)"
  GO_MOD_TOOLCHAIN="$(sed -n 's/^toolchain //p' "$ROOT/go.mod" | head -n 1)"
  if command -v go >/dev/null 2>&1; then
    GO_LOCAL_VERSION="$(GOTOOLCHAIN=local go version 2>/dev/null | awk '{print $3}')"
  fi
fi
# Go environment facts, as booleans only — GOPROXY and friends can hold URLs
# with embedded credentials, so no such value is ever printed.
GOSUMDB_OFF=false GOFLAGS_MODMOD=false GOPROXY_DIRECT=false GOPRIVATE_SET=false
if command -v go >/dev/null 2>&1; then
  gosumdb="$(GOTOOLCHAIN=local go env GOSUMDB 2>/dev/null || true)"
  goflags="$(GOTOOLCHAIN=local go env GOFLAGS 2>/dev/null || true)"
  goproxy="$(GOTOOLCHAIN=local go env GOPROXY 2>/dev/null || true)"
  goprivate="$(GOTOOLCHAIN=local go env GOPRIVATE 2>/dev/null || true)"
  [ "$gosumdb" = off ] && GOSUMDB_OFF=true
  case " $goflags " in *' -mod=mod'*) GOFLAGS_MODMOD=true ;; esac
  case "$goproxy" in direct|direct,*) GOPROXY_DIRECT=true ;; esac
  [ -n "$goprivate" ] && GOPRIVATE_SET=true
fi

# --- fingerprints ------------------------------------------------------------
DIFF_HASH="$("${GITDIFF[@]}" "${DIFF_ARGS[@]}" 2>/dev/null | sha256_stdin)"
untracked_hashes=""
if [ -n "$UNTRACKED" ]; then
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    is_sensitive "$path" && continue
    [ -f "$ROOT/$path" ] || continue
    h=""
    if command -v sha256sum >/dev/null 2>&1; then h="$(sha256sum -- "$ROOT/$path" | cut -d' ' -f1)"
    else h="$(shasum -a 256 -- "$ROOT/$path" | cut -d' ' -f1)"; fi
    untracked_hashes="$untracked_hashes$h $path
"
  done <<< "$UNTRACKED"
fi
TREE_HASH="$( { printf '%s\n' "$STATUS"; printf '%s\n' "$DIFF_HASH"; printf '%s' "$untracked_hashes"; } | sha256_stdin)"

# --- optional diff file (skipped files left out) ------------------------------
DIFF_WRITTEN=false
if [ -n "$DIFF_FILE" ]; then
  EXCLUDE=(":(exclude)vendor")
  while IFS= read -r p; do [ -n "$p" ] && EXCLUDE+=(":(exclude)$p"); done <<< "$SKIPPED_SENSITIVE$EXCLUDED_GENERATED"
  "${GITDIFF[@]}" --unified=30 "${DIFF_ARGS[@]}" -- . "${EXCLUDE[@]}" > "$DIFF_FILE" 2>/dev/null || true
  DIFF_WRITTEN=true
fi

LARGE=false
[ $((LINES_ADDED + LINES_DELETED)) -gt "$MAX_LINES" ] && LARGE=true
[ "$REVIEWABLE_COUNT" -gt "$MAX_FILES" ] && LARGE=true
[ "$REVIEWABLE_COUNT" -eq 0 ] && [ "$OTHER" -gt 0 ] && LARGE=true

list() { printf '%s' "$1" | sed '/^$/d'; }
trim() { printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }
j() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr -d '\r\n' | tr '\t' ' '; }
jlist() { local out="" first=1; while IFS= read -r line; do [ -n "$line" ] || continue; [ $first -eq 1 ] || out="$out,"; out="$out\"$(j "$line")\""; first=0; done <<< "$1"; printf '[%s]' "$out"; }

if [ "$JSON" = 1 ]; then
  printf '{"mode":"%s","base":"%s","base_label":"%s","head":"%s","branch":"%s","upstream":"%s","default_ref":"%s",' \
    "$MODE" "$BASE" "$(j "$BASE_LABEL")" "${RANGE_HEAD:-$HEAD_SHA}" "$(j "$HEAD_REF")" "$(j "$UPSTREAM")" "$(j "$DEFAULT_REF")"
  printf '"commits":%s,"commits_outside_scope":%s,"commit_list":%s,' "$COMMIT_COUNT" "$COMMITS_OUTSIDE" "$(jlist "$COMMITS")"
  printf '"changed_files":%s,"added":%s,"modified":%s,"deleted":%s,"other":%s,"untracked":%s,"go_files":%s,' \
    "$((ADDED + MODIFIED + DELETED + OTHER))" "$ADDED" "$MODIFIED" "$DELETED" "$OTHER" "$UNTRACKED_COUNT" "$n_go"
  printf '"reviewable":%s,"lines_added":%s,"lines_deleted":%s,"large":%s,"max_lines":%s,"max_files":%s,' \
    "$REVIEWABLE_COUNT" "$LINES_ADDED" "$LINES_DELETED" "$LARGE" "$MAX_LINES" "$MAX_FILES"
  printf '"files":%s,"skipped_sensitive":%s,"excluded_generated":%s,"excluded_binary":%s,' \
    "$(jlist "$REVIEW")" "$(jlist "$SKIPPED_SENSITIVE")" "$(jlist "$EXCLUDED_GENERATED")" "$(jlist "$EXCLUDED_BINARY")"
  printf '"modules_added":%s,"gomod_directives_changed":"%s","build_config_changed":"%s",' \
    "$(jlist "$MODULES_ADDED")" "$(j "$DIRECTIVES_CHANGED")" "$(j "$BUILD_CONFIG")"
  printf '"go_local_version":"%s","go_mod_go":"%s","go_mod_toolchain":"%s","gosumdb_off":%s,"goflags_modmod":%s,"goproxy_direct":%s,"goprivate_set":%s,' \
    "$(j "$GO_LOCAL_VERSION")" "$(j "$GO_MOD_GO")" "$(j "$GO_MOD_TOOLCHAIN")" "$GOSUMDB_OFF" "$GOFLAGS_MODMOD" "$GOPROXY_DIRECT" "$GOPRIVATE_SET"
  printf '"diff_hash":"%s","tree_hash":"%s","diff_file":"%s","diff_written":%s,"warnings":"%s"}\n' \
    "$DIFF_HASH" "$TREE_HASH" "$(j "$DIFF_FILE")" "$DIFF_WRITTEN" "$(trim "$WARN")"
  [ "$MODE" = none ] && exit 1
  exit 0
fi

printf 'mode:              %s\n' "$MODE"
printf 'base:              %s (%s)\n' "$BASE" "$BASE_LABEL"
printf 'head:              %s\n' "${RANGE_HEAD:-$HEAD_SHA}"
printf 'branch:            %s\n' "${HEAD_REF:-(detached)}"
printf 'upstream:          %s\n' "${UPSTREAM:-(none)}"
printf 'default branch:    %s\n' "${DEFAULT_REF:-(none)}"
printf 'commits:           %s\n' "$COMMIT_COUNT"
[ "$COMMITS_OUTSIDE" -gt 0 ] && printf '  not in scope:    %s commit(s) ahead of %s — use SCOPE=branch to include them\n' "$COMMITS_OUTSIDE" "${UPSTREAM:-$DEFAULT_REF}"
[ -n "$COMMITS" ] && printf '%s\n' "$COMMITS" | sed 's/^/  /'
printf 'changed files:     %s (added %s, modified %s, deleted %s, other %s) + %s untracked\n' "$((ADDED + MODIFIED + DELETED + OTHER))" "$ADDED" "$MODIFIED" "$DELETED" "$OTHER" "$UNTRACKED_COUNT"
printf 'reviewable:        %s files, %s Go files, +%s/-%s lines\n' "$REVIEWABLE_COUNT" "$n_go" "$LINES_ADDED" "$LINES_DELETED"
printf 'large:             %s (thresholds: %s lines, %s files)\n' "$LARGE" "$MAX_LINES" "$MAX_FILES"
printf 'files to review:\n'; list "$REVIEW" | sed 's/^/  /'
[ -n "$SKIPPED_SENSITIVE" ] && { printf 'skipped — credential-looking, never opened (by name):\n'; list "$SKIPPED_SENSITIVE" | sed 's/^/  /'; }
[ -n "$EXCLUDED_GENERATED" ] && { printf 'excluded from reading — generated/vendored (gates still cover them):\n'; list "$EXCLUDED_GENERATED" | sed 's/^/  /'; }
[ -n "$EXCLUDED_BINARY" ] && { printf 'excluded from reading — binary or empty:\n'; list "$EXCLUDED_BINARY" | sed 's/^/  /'; }
[ -n "$MODULES_ADDED" ] && { printf 'modules added (go.mod):\n'; list "$MODULES_ADDED" | sed 's/^/  /'; }
[ -n "$DIRECTIVES_CHANGED" ] && printf 'go.mod directives changed: %s\n' "$(trim "$DIRECTIVES_CHANGED")"
[ -n "$BUILD_CONFIG" ] && printf 'build config changed: %s\n' "$(trim "$BUILD_CONFIG")"
printf 'go (local):        %s   go.mod: go %s%s\n' "${GO_LOCAL_VERSION:-not installed}" "$GO_MOD_GO" "${GO_MOD_TOOLCHAIN:+, toolchain $GO_MOD_TOOLCHAIN}"
printf 'go env flags:      gosumdb_off=%s goflags_modmod=%s goproxy_direct=%s goprivate_set=%s\n' "$GOSUMDB_OFF" "$GOFLAGS_MODMOD" "$GOPROXY_DIRECT" "$GOPRIVATE_SET"
printf 'diff_hash:         %s\ntree_hash:         %s\n' "$DIFF_HASH" "$TREE_HASH"
[ "$DIFF_WRITTEN" = true ] && printf 'diff file:         %s\n' "$DIFF_FILE"
[ -n "$WARN" ] && printf 'warnings:          %s\n' "$(trim "$WARN")"
if [ "$MODE" = none ]; then
  printf '\nNothing to review: no uncommitted changes and no commits ahead of %s.\n' "${UPSTREAM:-$DEFAULT_REF}" >&2
  exit 1
fi
if [ "$MODE" = skipped-only ]; then
  printf '\nOnly credential-looking, generated, or binary files changed — nothing to read. Run the gates; report "no code read".\n'
fi
exit 0
