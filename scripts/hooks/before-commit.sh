#!/usr/bin/env bash
# PreToolUse hook on every Bash command: before an agent commit in a repo with
# a design in progress, run the project's check and tests (bin/atlas-test) on
# the whole project and block the commit if they fail.
# Exit 0 lets the command run; exit 2 blocks it, with the reason on stderr.
# When unsure whether the command commits, it runs the tests. Outside a design
# it blocks nothing, except in an atlas project (the repo of the session's
# folder has .claude/atlas.json), where it also blocks, before running any
# test, when it cannot know where a commit happens:
#   - a commit whose folder is unknown (a variable, $(...), `cd -`, a cd that
#     may not have run): the whole command is blocked, even if other commits in
#     it are fine, and the message asks to repeat it with the folder written
#     out (`git -C /path/to/repo commit ...` or `cd /path/to/repo && git commit
#     ...`), with no variables;
#   - a command that cannot be read to the end (an open quote, too many nested
#     levels) with the words git and commit: blocked, asking for a simpler one;
#   - without jq, an input with the word `commit`, design or not: blocked, and
#     the message says jq is missing and how to install it.
# In a session outside an atlas project all of these go through. With the
# folder known, the tests run in that folder's repo if it has a design in
# progress, and if not the commit goes through.

HOOK_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$HOOK_DIR/lib.sh"
source "$HOOK_DIR/cmd.sh"

TAIL_LINES=200

atlas_read_input

# Is the session's folder in an atlas project? Only looks at the file.
session_is_atlas() {
  local root
  root="$(atlas_repo_root "$1")" || return 1
  [ -n "$root" ] && [ -f "$root/.claude/atlas.json" ]
}

# Without jq the command and cwd cannot be read: decide on the raw text.
if [ "$ATLAS_HAS_JQ" != 1 ]; then
  session_is_atlas "$PWD" || exit 0
  case "$ATLAS_RAW" in
    *commit*)
      {
        echo "atlas: commit blocked. The commit guard needs jq to read the command, and jq is not installed."
        echo "Install jq (Debian/Ubuntu: sudo apt install jq; macOS: brew install jq) and try again."
      } >&2
      exit 2
      ;;
  esac
  exit 0
fi

command_text="$(atlas_field '.tool_input.command')"
[ -n "$command_text" ] || exit 0
cwd="$(atlas_field '.cwd')"
[ -n "$cwd" ] || cwd="$PWD"

# Folders whose repo the commit touches (as written; resolved below).
folders=()
unknown=0
unread=0
while IFS= read -r line; do
  [ -n "$line" ] || continue
  if [ "$line" = "?" ]; then unread=1; continue; fi
  sub="${line%%$'\t'*}"
  rest="${line#*$'\t'}"
  dir="${rest%%$'\t'*}"
  if [ "$sub" = commit ]; then
    if [ "$dir" = "?" ]; then unknown=1; else folders+=("$dir"); fi
  fi
done < <(atlas_git_calls "$command_text" "$cwd")

unreadable=0
if [ "$unread" = 1 ] &&
  printf '%s' "$command_text" | grep -qw git &&
  printf '%s' "$command_text" | grep -qw commit; then
  unreadable=1
fi

# Decided before running any test, and only in an atlas project.
if { [ "$unknown" = 1 ] || [ "$unreadable" = 1 ]; } && session_is_atlas "$cwd"; then
  if [ "$unknown" = 1 ]; then
    {
      echo "atlas: commit blocked. The guard cannot tell in which folder this command commits (it uses a variable, a substitution, cd - or a cd that may not run), so it cannot run the tests of the right repo."
      echo "Repeat the command with the folder written out as it is, with no variables: git -C /path/to/repo commit ... or cd /path/to/repo && git commit ..."
    } >&2
  else
    {
      echo "atlas: commit blocked. The guard could not read this command to the end (an open quote or too many nested levels), so it cannot tell in which folder it commits."
      echo "Repeat it as a simpler command, with the folder written out: git -C /path/to/repo commit ... or cd /path/to/repo && git commit ..."
    } >&2
  fi
  exit 2
fi
[ "${#folders[@]}" -gt 0 ] || exit 0

# Resolves a folder given by the reader against cwd.
resolve_folder() {
  local d="$1"
  case "$d" in
    "") printf '%s\n' "$cwd" ;;
    /*) printf '%s\n' "$d" ;;
    *) printf '%s\n' "$cwd/$d" ;;
  esac
}

# Success if every changed path in <root> is under .atlas/ or in skip.
only_skipped_changes() {
  local root="$1" entry path g
  local -a regexes=()
  if [ -f "$root/.claude/atlas.json" ]; then
    while IFS= read -r g; do
      [ -n "$g" ] && regexes+=("$(atlas_glob_regex "$g")")
    done < <(jq -r '(.skip // []) | if type == "array" then .[] else . end | strings' \
      "$root/.claude/atlas.json" 2>/dev/null)
  fi
  local status_out
  status_out="$(git -C "$root" status --porcelain=v1 -z --untracked-files=all --no-renames 2>/dev/null | tr '\0' '\n')" || return 1
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    path="${entry:3}"
    case "$path" in .atlas/*) continue ;; esac
    local matched=0 re
    for re in "${regexes[@]}"; do
      if [[ $path =~ $re ]]; then matched=1; break; fi
    done
    [ "$matched" = 1 ] || return 1
  done <<< "$status_out"
  return 0
}

# Checks one repo; exits 2 when the commit has to be blocked.
check_repo() {
  local root="$1" config out rc lines
  [ -n "$(atlas_design_dir "$root")" ] || return 0
  only_skipped_changes "$root" && return 0

  config="$root/.claude/atlas.json"
  if [ ! -f "$config" ]; then
    {
      echo "atlas: commit blocked. This repo has a design in progress but no .claude/atlas.json, so the tests cannot be run before the commit."
      echo "Run /atlas:init to set it up, then commit again."
    } >&2
    exit 2
  fi
  if ! jq -e 'type == "object"' "$config" >/dev/null 2>&1; then
    {
      echo "atlas: commit blocked. $config is not a valid JSON object."
      echo "Fix it or run /atlas:init again, then commit again."
    } >&2
    exit 2
  fi
  if [ "$(jq -r 'has("test")' "$config")" != true ]; then
    {
      echo "atlas: commit blocked. $config has no \"test\" key, so atlas does not know how to run the tests."
      echo "Run /atlas:init to set it (use \"test\": null if the project has no tests), then commit again."
    } >&2
    exit 2
  fi

  out="$(cd "$root" && "$(atlas_plugin_root)/bin/atlas-test" </dev/null 2>&1)"
  rc=$?
  [ "$rc" -eq 0 ] && return 0
  {
    echo "atlas: commit blocked. The check or the tests failed in $root (bin/atlas-test, exit $rc)."
    echo "Fix the failure and commit again. Output:"
    lines="$(printf '%s\n' "$out" | wc -l)"
    if [ "$lines" -gt "$TAIL_LINES" ]; then
      echo "[... $((lines - TAIL_LINES)) earlier lines cut ...]"
      printf '%s\n' "$out" | tail -n "$TAIL_LINES"
    else
      printf '%s\n' "$out"
    fi
  } >&2
  exit 2
}

seen=$'\n'
for f in "${folders[@]}"; do
  root="$(atlas_repo_root "$(resolve_folder "$f")")" || continue
  [ -n "$root" ] || continue
  case "$seen" in *$'\n'"$root"$'\n'*) continue ;; esac
  seen+="$root"$'\n'
  check_repo "$root"
done
exit 0
