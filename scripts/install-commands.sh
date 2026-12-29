#!/usr/bin/env bash
# install-commands.sh — copy the OpenCode command files bundled with the
# ddd, go, pentest, qa and web skills into an OpenCode commands directory.
#
# Usage:
#   scripts/install-commands.sh [--project [<dir>] | --project=<dir>]
#                               [--skills-dir <dir>] [--list|--dry-run] [--force]
#
#   --project [<dir>]   install into <dir>/.opencode/commands/ (default dir:
#                       the current directory) for one project only
#   --project=<dir>     same, with the directory attached
#   --skills-dir <dir>  directory containing the skill folders (ddd, go,
#                       pentest, qa, web) — e.g. <project>/.agents/skills or
#                       ~/.agents/skills after `npx skills add
#                       aristorinjuang/skills`, or this repo's root
#   --list, --dry-run   print the source -> destination mapping, copy nothing
#   --force             overwrite differing command files (default: refuse;
#                       identical files are unchanged). Missing skills are
#                       skipped and listed, so a partial install still works.
#
# Without --project the commands go to ~/.config/opencode/commands/
# ($XDG_CONFIG_HOME/opencode/commands/ when set), i.e. globally.
# Skills are searched for, in order: next to this script (a repo checkout,
# including --project pointing at one), <project>/.agents/skills (then
# .claude/skills), ./.agents/skills (then .claude/skills, ./skills), and
# ~/.agents/skills (then ~/.claude/skills).
#
# Exit codes: 0 = installed (or listed), 1 = no command files found, or a
# differing file needs --force, 2 = usage error.
set -u

usage() { sed -n '2,29p' "$0" | sed -e 's/^# \{0,1\}//'; }

PROJECT="."
PROJECT_SET=0
SKILLS_DIR=""
LIST=0
FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --project)
      PROJECT_SET=1
      case "${2:-}" in
        ""|-*) PROJECT="."; shift ;;
        *) PROJECT="$2"; shift 2 ;;
      esac
      ;;
    --project=*) PROJECT_SET=1; PROJECT="${1#--project=}"; shift ;;
    --skills-dir)
      [ $# -ge 2 ] || { printf 'install-commands.sh: --skills-dir needs a value\n\n' >&2; usage >&2; exit 2; }
      SKILLS_DIR="$2"; shift 2 ;;
    --skills-dir=*) SKILLS_DIR="${1#--skills-dir=}"; shift ;;
    --list|--dry-run) LIST=1; shift ;;
    --force) FORCE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'install-commands.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd || pwd)"

if [ "$PROJECT_SET" = 1 ]; then
  TARGET="$PROJECT/.opencode/commands"
else
  TARGET="${XDG_CONFIG_HOME:-${HOME:-}/.config}/opencode/commands"
fi

# Locate the skill folders: explicit flag first; otherwise a repo checkout,
# then — where `npx skills add` actually installs — a project's
# .agents/skills (or .claude/skills), the current directory's, and finally
# the global ~/.agents/skills (or ~/.claude/skills). A repo root passed
# explicitly is adjusted to its skills/ subfolder below.
has_commands() { [ -f "$1/pentest/commands/pentest.md" ] || [ -f "$1/qa/commands/smoke-test.md" ] || [ -f "$1/ddd/commands/ddd-extract.md" ] || [ -f "$1/go/commands/go-code-review.md" ] || [ -f "$1/web/commands/web-ui-test.md" ]; }

if [ -z "$SKILLS_DIR" ]; then
  CANDIDATES="$SCRIPT_DIR/../skills"
  if [ "$PROJECT_SET" = 1 ]; then
    CANDIDATES="$CANDIDATES
$PROJECT/.agents/skills
$PROJECT/.claude/skills
$PROJECT/skills"
  fi
  CANDIDATES="$CANDIDATES
./.agents/skills
./.claude/skills
./skills
${HOME:-}/.agents/skills
${HOME:-}/.claude/skills"
  while IFS= read -r cand; do
    [ -n "$cand" ] || continue
    if has_commands "$cand"; then SKILLS_DIR="$cand"; break; fi
  done < <(printf '%s\n' "$CANDIDATES")
  [ -n "$SKILLS_DIR" ] || SKILLS_DIR="$SCRIPT_DIR/../skills"
fi
if { [ -f "$SKILLS_DIR/skills/pentest/commands/pentest.md" ] && [ ! -f "$SKILLS_DIR/pentest/commands/pentest.md" ]; } || { [ -f "$SKILLS_DIR/skills/web/commands/web-ui-test.md" ] && [ ! -f "$SKILLS_DIR/web/commands/web-ui-test.md" ]; }; then
  SKILLS_DIR="$SKILLS_DIR/skills"
fi

# source (relative to the skills dir) | destination basename
PAIRS="ddd/commands/ddd-extract.md ddd-extract.md
go/commands/go-code-review.md go-code-review.md
pentest/commands/pentest.md pentest.md
qa/commands/smoke-test.md smoke-test.md
qa/commands/sanity-test.md sanity-test.md
qa/commands/regression-test.md regression-test.md
web/commands/web-ui-test.md web-ui-test.md
web/commands/web-slicing.md web-slicing.md
web/commands/web-improve-pagespeed.md web-improve-pagespeed.md"

# Split the pairs into present (installable) and skipped (the skill carrying
# that command is not installed under $SKILLS_DIR — a partial install, e.g.
# only qa, still installs what is there).
PRESENT=""
SKIPPED=""
while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  if [ -f "$SKILLS_DIR/$src" ]; then
    PRESENT="$PRESENT$src $dst
"
  else
    SKIPPED="$SKIPPED$src $dst
"
  fi
done < <(printf '%s\n' "$PAIRS")

if [ -z "$PRESENT" ]; then
  printf 'install-commands.sh: no command files found under %s:\n' "$SKILLS_DIR" >&2
  printf '%s' "$SKIPPED" | while IFS=' ' read -r src dst; do
    [ -n "$src" ] || continue
    printf '  %s\n' "$SKILLS_DIR/$src" >&2
  done
  printf 'Install the skills first (npx skills add aristorinjuang/skills),\n' >&2
  printf 'run this from a repo checkout, or pass --skills-dir <dir>.\n' >&2
  exit 1
fi
if [ -n "$SKIPPED" ]; then
  printf 'install-commands.sh: skipped (skill not installed):\n' >&2
  printf '%s' "$SKIPPED" | while IFS=' ' read -r src dst; do
    [ -n "$src" ] || continue
    printf '  %s\n' "$SKILLS_DIR/$src" >&2
  done
fi

# Refuse to clobber a differing destination (a hand-edited or team-owned
# command file) unless --force; identical files are simply left unchanged.
CONFLICTS=""
while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  if [ -e "$TARGET/$dst" ] && ! cmp -s -- "$SKILLS_DIR/$src" "$TARGET/$dst"; then
    CONFLICTS="$CONFLICTS$TARGET/$dst
"
  fi
done < <(printf '%s\n' "$PRESENT")

if [ "$LIST" = 1 ]; then
  printf '%s\n' "$PRESENT" | while IFS=' ' read -r src dst; do
    [ -n "$src" ] || continue
    note=""
    if [ -e "$TARGET/$dst" ]; then
      if cmp -s -- "$SKILLS_DIR/$src" "$TARGET/$dst"; then
        note=" (identical — unchanged)"
      else
        note=" (differs — needs --force)"
      fi
    fi
    printf '%s -> %s%s\n' "$SKILLS_DIR/$src" "$TARGET/$dst" "$note"
  done
  if [ -n "$SKIPPED" ]; then
    printf '\nskipped (not installed):\n'
    printf '%s' "$SKIPPED" | while IFS=' ' read -r src dst; do
      [ -n "$src" ] || continue
      printf '  %s -> %s (missing)\n' "$SKILLS_DIR/$src" "$TARGET/$dst"
    done
  fi
  printf '\n(dry run — nothing copied)\n'
  exit 0
fi

if [ -n "$CONFLICTS" ] && [ "$FORCE" != 1 ]; then
  printf 'install-commands.sh: refusing to overwrite differing command files:\n%s' "$CONFLICTS" >&2
  printf 'Re-run with --force to overwrite them.\n' >&2
  exit 1
fi

mkdir -p "$TARGET" || exit 1
printf '%s\n' "$PRESENT" | while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  if [ -e "$TARGET/$dst" ] && cmp -s -- "$SKILLS_DIR/$src" "$TARGET/$dst"; then
    printf 'unchanged %s\n' "$TARGET/$dst"
  elif [ -e "$TARGET/$dst" ]; then
    cp -- "$SKILLS_DIR/$src" "$TARGET/$dst" || exit 1
    printf 'updated %s\n' "$TARGET/$dst"
  else
    cp -- "$SKILLS_DIR/$src" "$TARGET/$dst" || exit 1
    printf 'installed %s\n' "$TARGET/$dst"
  fi
done || exit 1
count=$(printf '%s\n' "$PRESENT" | grep -c .)
printf '\nDone: %s OpenCode commands in %s\n' "$count" "$TARGET"
printf 'Re-run this script after updating the skills to refresh the copies.\n'
