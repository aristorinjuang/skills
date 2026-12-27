#!/usr/bin/env bash
# install-commands.sh — copy the OpenCode command files bundled with the
# pentest and qa skills into an OpenCode commands directory.
#
# Usage:
#   scripts/install-commands.sh [--project [<dir>] | --project=<dir>]
#                               [--skills-dir <dir>] [--list|--dry-run]
#
#   --project [<dir>]   install into <dir>/.opencode/commands/ (default dir:
#                       the current directory) for one project only
#   --project=<dir>     same, with the directory attached
#   --skills-dir <dir>  directory containing the skill folders (ddd, go,
#                       pentest, qa) — e.g. ~/.agents/skills after
#                       `npx skills add aristorinjuang/skills`, or this repo's
#                       root (its skills/ subfolder is used)
#   --list, --dry-run   print the source -> destination mapping, copy nothing
#
# Without --project the commands go to ~/.config/opencode/commands/
# ($XDG_CONFIG_HOME/opencode/commands/ when set), i.e. globally.
# Installed skills are found next to this script (a repo checkout) or under
# ~/.agents/skills (then ~/.claude/skills). The copies overwrite existing
# command files, so re-run this after updating the skills.
#
# Exit codes: 0 = installed (or listed), 1 = a skill/command file is missing,
# 2 = usage error.
set -u

usage() { sed -n '2,25p' "$0" | sed -e 's/^# \{0,1\}//'; }

PROJECT="."
PROJECT_SET=0
SKILLS_DIR=""
LIST=0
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
    -h|--help) usage; exit 0 ;;
    *) printf 'install-commands.sh: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" 2>/dev/null && pwd || pwd)"

# Locate the skill folders: explicit flag, this checkout, or an installed
# copy. Accept either the folder holding the skills or the repo root.
if [ -z "$SKILLS_DIR" ]; then
  if [ -f "$SCRIPT_DIR/../skills/pentest/commands/pentest.md" ]; then
    SKILLS_DIR="$SCRIPT_DIR/../skills"
  elif [ -f "$HOME/.agents/skills/pentest/commands/pentest.md" ]; then
    SKILLS_DIR="$HOME/.agents/skills"
  elif [ -f "$HOME/.claude/skills/pentest/commands/pentest.md" ]; then
    SKILLS_DIR="$HOME/.claude/skills"
  else
    SKILLS_DIR="$SCRIPT_DIR/../skills"
  fi
fi
if [ -f "$SKILLS_DIR/skills/pentest/commands/pentest.md" ] && [ ! -f "$SKILLS_DIR/pentest/commands/pentest.md" ]; then
  SKILLS_DIR="$SKILLS_DIR/skills"
fi

if [ "$PROJECT_SET" = 1 ]; then
  TARGET="$PROJECT/.opencode/commands"
else
  TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/commands"
fi

# source (relative to the skills dir) | destination basename
PAIRS="pentest/commands/pentest.md pentest.md
qa/commands/smoke-test.md smoke-test.md
qa/commands/sanity-test.md sanity-test.md
qa/commands/regression-test.md regression-test.md"

missing=""
# Pre-check: refuse to copy anything when a source file is missing.
missing_count=0
for src in pentest/commands/pentest.md qa/commands/smoke-test.md qa/commands/sanity-test.md qa/commands/regression-test.md; do
  if [ ! -f "$SKILLS_DIR/$src" ]; then
    missing="$missing  $SKILLS_DIR/$src
"
    missing_count=$((missing_count + 1))
  fi
done
if [ "$missing_count" -gt 0 ]; then
  printf 'install-commands.sh: cannot find all command files under %s:\n%s' "$SKILLS_DIR" "$missing" >&2
  printf 'Install the skills first (npx skills add aristorinjuang/skills),\n' >&2
  printf 'run this from a repo checkout, or pass --skills-dir <dir>.\n' >&2
  exit 1
fi

if [ "$LIST" = 1 ]; then
  printf '%s\n' "$PAIRS" | while IFS=' ' read -r src dst; do
    [ -n "$src" ] || continue
    printf '%s -> %s\n' "$SKILLS_DIR/$src" "$TARGET/$dst"
  done
  printf '\n(dry run — nothing copied)\n'
  exit 0
fi

mkdir -p "$TARGET" || exit 1
count=0
printf '%s\n' "$PAIRS" | while IFS=' ' read -r src dst; do
  [ -n "$src" ] || continue
  cp -- "$SKILLS_DIR/$src" "$TARGET/$dst" || exit 1
  printf 'installed %s\n' "$TARGET/$dst"
done || exit 1
count=$(printf '%s\n' "$PAIRS" | grep -c .)
printf '\nDone: %s OpenCode commands in %s\n' "$count" "$TARGET"
printf 'Re-run this script after updating the skills to refresh the copies.\n'
