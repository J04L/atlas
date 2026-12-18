load helpers/common

F() { echo "$PLUGIN_ROOT/hooks/hooks.json"; }

# entry <event> <script>: the hook object, with its matcher merged in
entry() {
  jq -c --arg e "$1" --arg s "$2" '
    .hooks[$e][]? | . as $g | $g.hooks[]
    | select(.command | endswith("/scripts/hooks/" + $s + ".sh\""))
    | . + {matcher: $g.matcher}' "$(F)"
}

check() { # event script matcher
  local j; j=$(entry "$1" "$2")
  [ -n "$j" ]
  [ "$(jq -r '.matcher' <<<"$j")" = "$3" ]
  [ "$(jq -r '.type' <<<"$j")" = "command" ]
  [ "$(jq -r '.command' <<<"$j")" = "\"\${CLAUDE_PLUGIN_ROOT}/scripts/hooks/$2.sh\"" ]
}

@test "valid JSON" { jq -e . "$(F)" >/dev/null; }

@test "before-commit: PreToolUse Bash, no if, timeout 600, onFailure block" {
  check PreToolUse before-commit Bash
  j=$(entry PreToolUse before-commit)
  [ "$(jq -r '.timeout' <<<"$j")" = 600 ]
  [ "$(jq -r '.onFailure' <<<"$j")" = block ]
  [ "$(jq 'has("if")' <<<"$j")" = false ]
}

@test "approval: PreToolUse Bash, onFailure block" {
  check PreToolUse approval Bash
  [ "$(entry PreToolUse approval | jq -r '.onFailure')" = block ]
}

@test "copy-plan: PostToolUse ExitPlanMode" { check PostToolUse copy-plan ExitPlanMode; }

@test "phase: SessionStart, no matcher (all sources)" {
  j=$(entry SessionStart phase)
  [ -n "$j" ]
  [ "$(jq -r '.matcher' <<<"$j")" = null ]
}

@test "compact: PreCompact, no matcher, no onFailure" {
  j=$(entry PreCompact compact)
  [ -n "$j" ]
  [ "$(jq -r '.matcher' <<<"$j")" = null ]
  [ "$(jq 'has("onFailure")' <<<"$j")" = false ]
}

@test "prepare-worktree: SubagentStart implementer" { check SubagentStart prepare-worktree '^atlas:implementer$'; }
@test "use-plugin: PreToolUse Read and Bash" { check PreToolUse use-plugin 'Read|Bash'; }
@test "format: PostToolUse Edit and Write" { check PostToolUse format 'Edit|Write'; }

@test "only before-commit and approval have onFailure" {
  run jq -r '[.hooks[][] | .hooks[] | select(has("onFailure")) | .command | split("/") | last | rtrimstr("\"")] | sort | join(",")' "$(F)"
  [ "$output" = "approval.sh,before-commit.sh" ]
}

@test "git-control: SessionStart, no matcher, no onFailure" {
  j=$(entry SessionStart git-control)
  [ -n "$j" ]
  [ "$(jq -r '.matcher' <<<"$j")" = null ]
  [ "$(jq 'has("onFailure")' <<<"$j")" = false ]
  [ "$(jq -r '.command' <<<"$j")" = "\"\${CLAUDE_PLUGIN_ROOT}/scripts/hooks/git-control.sh\"" ]
}

@test "nine hooks, scripts exist and are executable" {
  [ "$(jq '[.hooks[][] | .hooks[]] | length' "$(F)")" = 9 ]
  for s in $(jq -r '.hooks[][] | .hooks[] | .command | split("/") | last | rtrimstr("\"")' "$(F)"); do
    [ -x "$PLUGIN_ROOT/scripts/hooks/$s" ]
  done
}

@test "modules: the mod, at the top level beside hooks" {
  [ "$(jq -c '.modules' "$(F)")" = '["./commands.ts"]' ]
  [ "$(jq -c '[keys[]] | sort' "$(F)")" = '["hooks","modules"]' ]
  [ "$(jq '.hooks | has("modules")' "$(F)")" = false ]
  [ -f "$PLUGIN_ROOT/hooks/commands.ts" ]
}
