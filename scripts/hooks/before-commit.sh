#!/usr/bin/env bash
# PreToolUse hook on every Bash command: before an agent commit in a repo with
# a design in progress, run the project's check and tests (bin/atlas-test) on
# the whole project and block the commit if they fail.
# Exit 0 lets the command run; exit 2 blocks it, with the reason on stderr.
# When unsure whether the command commits, it runs the tests. Outside a design
# it never blocks anything.

HOOK_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$HOOK_DIR/lib.sh"
source "$HOOK_DIR/cmd.sh"

TAIL_LINES=200

atlas_read_input

# Without jq the command and cwd cannot be read: decide on the raw text.
if [ "$ATLAS_HAS_JQ" != 1 ]; then
  root="$(atlas_repo_root "$PWD")" || exit 0
  [ -n "$root" ] || exit 0
  [ -n "$(atlas_design_dir "$root")" ] || exit 0
  case "$ATLAS_RAW" in
    *commit*)
      {
        echo "atlas: this repo has a design in progress, and the commit guard needs jq to read the command, so the commit was blocked."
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
unsafe=0
while IFS= read -r line; do
  [ -n "$line" ] || continue
  if [ "$line" = "?" ]; then unsafe=1; continue; fi
  sub="${line%%$'\t'*}"
  rest="${line#*$'\t'}"
  dir="${rest%%$'\t'*}"
  if [ "$sub" = commit ]; then folders+=("$dir"); fi
done < <(atlas_git_calls "$command_text" "$cwd")

if [ "$unsafe" = 1 ] &&
  printf '%s' "$command_text" | grep -qw git &&
  printf '%s' "$command_text" | grep -qw commit; then
  folders+=("")
fi
[ "${#folders[@]}" -gt 0 ] || exit 0

# Resolves a -C folder against cwd; what cannot be read stays on cwd.
resolve_folder() {
  local d="$1"
  case "$d" in
    "") printf '%s\n' "$cwd" ;;
    *'$'* | *'`'*) printf '%s\n' "$cwd" ;;
    '~') printf '%s\n' "$HOME" ;;
    '~/'*) printf '%s\n' "$HOME/${d#'~/'}" ;;
    /*) printf '%s\n' "$d" ;;
    *) printf '%s\n' "$cwd/$d" ;;
  esac
}

# Prints an extended regex for a skip glob: ** crosses folders, * and ? do not.
glob_regex() {
  local g="$1" re="" c i=0 n
  local LC_ALL=C
  g="${g#./}"
  g="${g%/}"
  n=${#g}
  while [ "$i" -lt "$n" ]; do
    c="${g:i:1}"
    if [ "$c" = '*' ] && [ "${g:i+1:1}" = '*' ]; then
      if [ "${g:i+2:1}" = / ]; then
        re+='(.*/)?'; i=$((i + 3))
      else
        re+='.*'; i=$((i + 2))
      fi
      continue
    fi
    case "$c" in
      '*') re+='[^/]*' ;;
      '?') re+='[^/]' ;;
      '[')
        local inner="${g:i+1}"
        if [[ $inner == *']'* ]]; then
          inner="${inner%%]*}"
          i=$((i + ${#inner} + 2))
          case "$inner" in '!'*) inner="^${inner#!}" ;; esac
          re+="[$inner]"
          continue
        fi
        re+='\[' ;;
      '.' | '+' | '(' | ')' | '|' | '^' | '$' | '{' | '}' | ']' | '\')
        re+="\\$c" ;;
      *) re+="$c" ;;
    esac
    i=$((i + 1))
  done
  # A glob that names a folder also covers what is inside it.
  printf '^%s(/.*)?$\n' "$re"
}

# Success if every changed path in <root> is under .atlas/ or in skip.
only_skipped_changes() {
  local root="$1" entry path g
  local -a regexes=()
  if [ -f "$root/.claude/atlas.json" ]; then
    while IFS= read -r g; do
      [ -n "$g" ] && regexes+=("$(glob_regex "$g")")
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
