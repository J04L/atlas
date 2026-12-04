#!/usr/bin/env bash
# Shared part of all atlas hooks. Source it; it has no side effects and does
# not change shell options. Hooks fire in every session, so each hook first
# uses these helpers to decide whether it has to act at all.

ATLAS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Reads all of stdin into ATLAS_RAW; sets ATLAS_HAS_JQ to 1 or 0.
atlas_read_input() {
  ATLAS_RAW="$(cat)"
  if command -v jq >/dev/null 2>&1; then ATLAS_HAS_JQ=1; else ATLAS_HAS_JQ=0; fi
}

# Prints a field of ATLAS_RAW; empty if missing or null, or without jq.
atlas_field() {
  [ "${ATLAS_HAS_JQ:-0}" = 1 ] || return 0
  printf '%s' "${ATLAS_RAW:-}" | jq -r "($1) // empty" 2>/dev/null
  return 0
}

# Prints the repo root of a folder; empty and non-zero if not a repo.
atlas_repo_root() {
  git -C "$1" rev-parse --show-toplevel 2>/dev/null
}

# Prints .atlas/<topic> of the design in progress (BRIEF.md tracked by git).
atlas_design_dir() {
  local root="$1" branch topic first="" f
  branch="$(git -C "$root" symbolic-ref --short -q HEAD 2>/dev/null)"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    topic="${f#.atlas/}"
    topic="${topic%/BRIEF.md}"
    [ -n "$first" ] || first=".atlas/$topic"
    if [ "$branch" = "atlas/$topic" ]; then
      printf '%s\n' ".atlas/$topic"
      return 0
    fi
  done < <(git -C "$root" ls-files -- ':(glob).atlas/*/BRIEF.md' 2>/dev/null)
  if [ -n "$first" ]; then printf '%s\n' "$first"; fi
  return 0
}

# Prints a key of <root>/.claude/atlas.json; non-zero if file or jq is missing.
atlas_config() {
  local file="$1/.claude/atlas.json"
  [ -f "$file" ] || return 1
  command -v jq >/dev/null 2>&1 || return 1
  jq -r --arg k "$2" '.[$k] | if type == "object" or type == "array" then tojson else (. // "null") end | tostring' "$file" 2>/dev/null
}

# Prints the plugin root (scripts/hooks/lib.sh -> two levels up).
atlas_plugin_root() {
  (cd "$ATLAS_LIB_DIR/../.." && pwd)
}

# Success if the folder is a linked git worktree.
atlas_in_worktree() {
  local gd cd_
  gd="$(git -C "$1" rev-parse --absolute-git-dir 2>/dev/null)" || return 1
  cd_="$(git -C "$1" rev-parse --git-common-dir 2>/dev/null)" || return 1
  case "$cd_" in /*) ;; *) cd_="$1/$cd_" ;; esac
  cd_="$(cd "$cd_" 2>/dev/null && pwd -P)" || return 1
  gd="$(cd "$gd" && pwd -P)"
  [ "$gd" != "$cd_" ]
}

# Prints an extended regex for a skip glob: ** crosses folders, * and ? do not.
atlas_glob_regex() {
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
