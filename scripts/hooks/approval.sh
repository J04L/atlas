#!/usr/bin/env bash
# PreToolUse hook on Bash: asks the person (Claude Code's permission dialog)
# when a command carries the mark ATLAS_TO_MAIN. Real git hooks stop whatever
# takes a feature to the main branch; the only way past them is to put
# `ATLAS_TO_MAIN=1` right before `git`, and this hook makes sure the person
# sees that command first. It never blocks: "ask" is the strongest it does.
#
# It looks for the name of the mark anywhere in the text, whatever its value
# or form. It does not call git, does not check whether the project uses atlas
# and does not look at where the command goes: working that out means
# interpreting commands, which is what used to make this hook ask far too
# often (a commit message, the word "emergencia"). An extra question when a
# text only mentions the mark is accepted. Without the mark it prints nothing.
# Without jq it looks for the mark in the raw input and still prints valid JSON.
#
# Output: {"hookSpecificOutput":{"hookEventName":"PreToolUse",
#          "permissionDecision":"ask","permissionDecisionReason":"…"}}

. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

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

main() {
  local text
  if [ "$ATLAS_HAS_JQ" = 1 ]; then
    text="$(atlas_field '.tool_input.command')"
  else
    text="$ATLAS_RAW"
  fi
  case "$text" in
    *ATLAS_TO_MAIN*)
      ask "atlas: this command carries ATLAS_TO_MAIN, so it takes a feature into the main branch. Please approve or deny it." ;;
  esac
  return 0
}

main 2>/dev/null
exit 0
