setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "implementer: works in a worktree and cannot launch agents" {
  run assert_agent implementer 'name: implementer
isolation: worktree
disallowedTools: Agent'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "implementer: no model and no tools list" {
  run assert_no_key implementer model
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  run assert_no_key implementer tools
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "implementer: body carries its fixed rules and markers" {
  body="$(_body "$PLUGIN_ROOT/agents/implementer.md")"
  for s in '${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md' 'Tarea N · ' 'Arreglo N · ' \
    'Estado:' 'atlas-test' 'Monitor'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}
