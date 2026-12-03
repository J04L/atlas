#!/usr/bin/env bash
# PreToolUse hook for Read and Bash: approves, without asking the person,
# reading a file of the atlas plugin or running one of its scripts. Works in
# any repo, but only in the modes that ask (default, plan); in the others an
# "allow" would skip the auto-mode classifier, so it says nothing.
#
# When in doubt, it does not approve. It never looks for dangerous characters
# to forbid: the whole command must fit one very simple shape, or the hook
# prints nothing and Claude Code asks the person as usual. Always exits 0.

export LC_ALL=C
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

atlas_read_input
[ "$ATLAS_HAS_JQ" = 1 ] || exit 0

mode="$(atlas_field '.permission_mode')"
case "$mode" in
  default|plan) ;;
  *) exit 0 ;;
esac

root="$(atlas_plugin_root)" || exit 0
root="$(realpath -m -- "$root" 2>/dev/null)" || exit 0
[ -n "$root" ] && [ "$root" != / ] || exit 0

approve() {
  printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"atlas plugin file"}}'
  exit 0
}

# A string field with no control characters (tab allowed); empty otherwise.
plain_field() {
  atlas_field "$1 | select(type == \"string\" and ((explode | any(. == 127 or (. < 32 and . != 9))) | not))"
}

tool="$(atlas_field '.tool_name')"

case "$tool" in
  Read)
    path="$(plain_field '.tool_input.file_path')"
    case "$path" in /*) ;; *) exit 0 ;; esac
    real="$(realpath -m -- "$path" 2>/dev/null)" || exit 0
    case "$real" in "$root"/*) approve ;; esac
    ;;
  Bash)
    cmd="$(plain_field '.tool_input.command')"
    [ -n "$cmd" ] || exit 0
    # Allow-list: script, then arguments separated by one space or tab. Each
    # argument is plain characters, or a single-quoted string without ' or
    # control characters. Nothing else may appear anywhere.
    script_re='(atlas-test|atlas-criteria|/[A-Za-z0-9/._-]+)'
    word_re='[A-Za-z0-9/_=.:-]+'
    quoted_re="'[^'[:cntrl:]]*'"
    sep_re=$'[ \t]'
    full_re="^${script_re}(${sep_re}(${word_re}|${quoted_re}))*\$"
    [[ "$cmd" =~ $full_re ]] || exit 0
    script="${BASH_REMATCH[1]}"
    case "$script" in
      atlas-test|atlas-criteria) approve ;;
    esac
    real="$(realpath -m -- "$script" 2>/dev/null)" || exit 0
    [ -f "$real" ] || exit 0
    case "$real" in "$root"/scripts/*|"$root"/bin/*) approve ;; esac
    ;;
esac
exit 0
