#!/usr/bin/env bash
# SessionStart hook: reminds the main agent of the topic, the phase and what to
# read before continuing. Never blocks: always exits 0.
#
# Output: JSON with hookSpecificOutput.additionalContext (built with jq).
# Without jq it cannot read its input or build JSON safely, so it falls back to
# plain stdout text (SessionStart adds plain stdout to the context) and uses
# the repo of the current folder.

. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

atlas_read_input

main() {
  local cwd source root design topic phase plugin read_list msg warn="" rootnote=""
  cwd="$(atlas_field '.cwd')"
  [ -n "$cwd" ] || cwd="$PWD"
  source="$(atlas_field '.source')"

  root="$(atlas_repo_root "$cwd")" || return 0
  [ -n "$root" ] || return 0
  design="$(atlas_design_dir "$root")"
  [ -n "$design" ] || return 0

  if [ "$ATLAS_HAS_JQ" != 1 ]; then
    printf '%s\n' "atlas: a design is in progress (\`$design\`) but \`jq\` is not installed, so the atlas hooks cannot work. Tell the user to install it (e.g. \`sudo apt install jq\` or \`brew install jq\`)."
    return 0
  fi

  topic="${design#.atlas/}"
  phase="$(sed -n 's/^phase:[[:space:]]*//p' "$root/$design/_work.yaml" 2>/dev/null | head -n 1 | tr -d "\"' \r")"
  plugin="$(atlas_plugin_root)"

  case "$phase" in
    understand)
      read_list="\`$plugin/skills/understand/SKILL.md\` (or \`$plugin/skills/debug/SKILL.md\` if this brief came from \`/atlas:debug\`)"
      [ -f "$root/$design/BRIEF.md" ] && read_list="$read_list and \`$design/BRIEF.md\`" ;;
    design)  read_list="\`$plugin/skills/design/SKILL.md\` and \`$design/_work.yaml\`" ;;
    plan)    read_list="\`$plugin/skills/plan/SKILL.md\`" ;;
    execute) read_list="\`$plugin/protocols/execute.md\` and \`$design/plan.md\`" ;;
    review)  read_list="\`$plugin/skills/review/SKILL.md\` and \`$design/plan.md\`" ;;
    close)   read_list="\`$plugin/skills/close/SKILL.md\`" ;;
    *)       read_list="\`$design/_work.yaml\` (unknown phase)" ;;
  esac
  case "$phase" in
    understand|design|plan|execute|review|close)
      rootnote=" In those files, \`\${CLAUDE_PLUGIN_ROOT}\` stands for \`$plugin\`." ;;
  esac
  msg="atlas: topic \`$topic\`, phase \`${phase:-unknown}\`. Read $read_list before continuing.$rootnote"

  if [ "$source" = startup ]; then
    command -v jq >/dev/null 2>&1 || warn="$warn Warning: \`jq\` is not installed; install it (e.g. \`sudo apt install jq\` or \`brew install jq\`)."
    if ! command -v gh >/dev/null 2>&1; then
      warn="$warn Warning: \`gh\` is not installed; install it and run \`gh auth login\`."
    elif ! gh auth status >/dev/null 2>&1; then
      warn="$warn Warning: \`gh\` is not signed in; run \`gh auth login\`."
    fi
    msg="$msg$warn"
  fi

  jq -n --arg c "$msg" '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}'
}

main 2>/dev/null
exit 0
