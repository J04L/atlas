#!/usr/bin/env bash
# PreToolUse hook on Bash: asks the person (Claude Code's permission dialog)
# before a `git merge` or `git push` that brings atlas into the main branch
# (`base` in .claude/atlas.json). Those are the final merge and push of
# /atlas:close, hard to undo. It never blocks: "ask" is the strongest it does.
#
# Acts only when the repo where the git call runs (`cwd`, or `git -C`) has
# .claude/atlas.json. It asks when:
#   - `git merge <branch…>` runs on `base` and a merged branch has `.atlas/`;
#   - `git push` sends to `base` commits that touch `.atlas/`
#     (`git log --full-history <remote>/<base>..<source> -- .atlas`);
#   - it cannot know: the command has something atlas_git_calls cannot read
#     safely and mentions push or merge, or it changes branch (switch,
#     checkout) before the push or merge, since the hook sees the branch as it
#     is before anything runs.
# Without jq it cannot read the command: in an atlas project (repo of the
# current folder) it asks if the raw input mentions push or merge.
#
# Output: {"hookSpecificOutput":{"hookEventName":"PreToolUse",
#          "permissionDecision":"ask","permissionDecisionReason":"…"}}

. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
. "$(dirname "${BASH_SOURCE[0]}")/cmd.sh"

atlas_read_input

# Escapes a string for a JSON string literal (used only without jq).
json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  printf '%s' "$s" | LC_ALL=C tr -d '\000-\037'
}

ask() {
  if [ "$ATLAS_HAS_JQ" = 1 ]; then
    jq -nc --arg r "$1" \
      '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: $r}}'
  else
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' \
      "$(json_escape "$1")"
  fi
  exit 0
}

# Success if the repo root has .claude/atlas.json.
is_atlas() {
  [ -n "$1" ] && [ -f "$1/.claude/atlas.json" ]
}

# Prints the base branch of a root (default main).
base_of() {
  local b
  b="$(atlas_config "$1" base)"
  case "$b" in "" | null) b=main ;; esac
  printf '%s\n' "$b"
}

current_branch() {
  git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null
}

# Strips refs/heads/ from a ref name.
short_ref() {
  printf '%s\n' "${1#refs/heads/}"
}

# check_merge <root> <rest>: asks if on base a merged branch has .atlas/.
check_merge() {
  local root="$1" rest="$2" base cur w skip=0 b
  local -a words branches=()
  base="$(base_of "$root")"
  cur="$(current_branch "$root")"
  [ "$cur" = "$base" ] || return 0
  read -r -a words <<< "$rest"
  for w in "${words[@]}"; do
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    case "$w" in
      --abort | --quit | --continue) return 0 ;;
      -m | -F | -s | -X | --strategy | --strategy-option | --file | --into-name | --cleanup) skip=1 ;;
      -*) ;;
      *) branches+=("$w") ;;
    esac
  done
  if [ "${#branches[@]}" -eq 0 ]; then
    b="$(git -C "$root" rev-parse --abbrev-ref '@{upstream}' 2>/dev/null)" || return 0
    branches=("$b")
  fi
  for b in "${branches[@]}"; do
    if [ -n "$(git -C "$root" ls-tree -d "$b" -- .atlas 2>/dev/null)" ]; then
      ask "atlas: this merges \`$b\`, which carries the atlas design (.atlas/), into the main branch \`$base\`. The final merge needs your approval."
    fi
  done
  return 0
}

# pushes_atlas <root> <remote> <src> <base>: asks if src brings .atlas/ commits.
pushes_atlas() {
  local root="$1" remote="$2" src="$3" base="$4" range out
  range="$src"
  if git -C "$root" rev-parse -q --verify "refs/remotes/$remote/$base" >/dev/null 2>&1; then
    range="$remote/$base..$src"
  fi
  if ! out="$(git -C "$root" log --full-history --format=%H "$range" -- .atlas 2>/dev/null)"; then
    ask "atlas: cannot tell whether this push sends atlas design commits (.atlas/) to the main branch \`$base\`. The final push needs your approval."
  fi
  if [ -n "$out" ]; then
    ask "atlas: this push sends commits that touch the atlas design (.atlas/) to the main branch \`$base\`. The final push needs your approval."
  fi
  return 0
}

# check_push <root> <rest>: asks if the push goes to base and brings atlas.
check_push() {
  local root="$1" rest="$2" base cur w skip=0 all=0 remote="" spec src dst merge
  local -a words pos=() specs=()
  base="$(base_of "$root")"
  cur="$(current_branch "$root")"
  read -r -a words <<< "$rest"
  for w in "${words[@]}"; do
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    case "$w" in
      --all | --mirror | --branches) all=1 ;;
      -d | --delete) return 0 ;;
      -o | --push-option | --repo | --receive-pack | --exec) skip=1 ;;
      -*) ;;
      *) pos+=("$w") ;;
    esac
  done
  if [ "${#pos[@]}" -gt 0 ]; then
    remote="${pos[0]}"
    specs=("${pos[@]:1}")
  fi
  if [ -z "$remote" ]; then
    remote="$(git -C "$root" config --get "branch.$cur.pushRemote" 2>/dev/null)" ||
      remote="$(git -C "$root" config --get remote.pushDefault 2>/dev/null)" ||
      remote="$(git -C "$root" config --get "branch.$cur.remote" 2>/dev/null)" ||
      remote=origin
  fi
  if [ "$all" = 1 ]; then
    pushes_atlas "$root" "$remote" "refs/heads/$base" "$base"
    return 0
  fi
  if [ "${#specs[@]}" -eq 0 ]; then
    # No refspec: the current branch goes to its upstream (or its own name).
    [ -n "$cur" ] || return 0
    merge="$(git -C "$root" config --get "branch.$cur.merge" 2>/dev/null)"
    dst="$(short_ref "${merge:-$cur}")"
    [ "$dst" = "$base" ] && pushes_atlas "$root" "$remote" "$cur" "$base"
    return 0
  fi
  for spec in "${specs[@]}"; do
    spec="${spec#+}"
    case "$spec" in
      *:*) src="${spec%%:*}"; dst="${spec#*:}" ;;
      *) src="$spec"; dst="$spec" ;;
    esac
    [ -n "$src" ] || continue
    if [ "$dst" = HEAD ] || [ "$dst" = "@" ]; then dst="$cur"; fi
    dst="$(short_ref "$dst")"
    [ "$dst" = "$base" ] || continue
    pushes_atlas "$root" "$remote" "$src" "$base"
  done
  return 0
}

main() {
  local cwd cmd root line sub dir rest folder switched=0 first=1
  local -a lines=()

  if [ "$ATLAS_HAS_JQ" != 1 ]; then
    root="$(atlas_repo_root "$PWD")" || return 0
    is_atlas "$root" || return 0
    case "$ATLAS_RAW" in
      *push* | *merge*)
        ask "atlas: \`jq\` is not installed, so this hook cannot read the command and cannot know whether it pushes or merges atlas into the main branch. Install jq (e.g. \`sudo apt install jq\` or \`brew install jq\`)." ;;
    esac
    return 0
  fi

  cwd="$(atlas_field '.cwd')"
  [ -n "$cwd" ] || cwd="$PWD"
  cmd="$(atlas_field '.tool_input.command')"
  [ -n "$cmd" ] || return 0

  mapfile -t lines < <(atlas_git_calls "$cmd" "$cwd")
  for line in "${lines[@]}"; do
    if [ "$first" = 1 ] && [ "$line" = "?" ]; then
      first=0
      root="$(atlas_repo_root "$cwd")"
      if is_atlas "$root" && [[ "$cmd" == *push* || "$cmd" == *merge* ]]; then
        ask "atlas: this command has parts the hook cannot read safely and it mentions push or merge, so it cannot know whether it brings atlas into the main branch. Please approve or deny it."
      fi
      continue
    fi
    first=0
    # Split by hand: with IFS=tab, read would merge an empty folder field.
    sub="${line%%$'\t'*}"
    rest="${line#*$'\t'}"
    dir="${rest%%$'\t'*}"
    rest="${rest#*$'\t'}"
    case "$dir" in
      "") folder="$cwd" ;;
      /*) folder="$dir" ;;
      *) folder="$cwd/$dir" ;;
    esac
    case "$sub" in
      switch | checkout) switched=1; continue ;;
      push | merge) ;;
      *) continue ;;
    esac
    root="$(atlas_repo_root "$folder")" || continue
    is_atlas "$root" || continue
    if [ "$switched" = 1 ]; then
      ask "atlas: this command changes branch before \`git $sub\`, so the hook cannot know whether it brings atlas into the main branch. Please approve or deny it."
    fi
    if [ "$sub" = merge ]; then
      check_merge "$root" "$rest"
    else
      check_push "$root" "$rest"
    fi
  done
  return 0
}

main 2>/dev/null
exit 0
