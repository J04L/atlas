setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "merger: opus and cannot launch agents" {
  run assert_agent merger 'name: merger
model: opus
disallowedTools: Agent'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "merger: no tools list (it needs Monitor and everything else)" {
  run assert_no_key merger tools
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "merger: body carries its fixed rules and markers" {
  body="$(_body "$PLUGIN_ROOT/agents/merger.md")"
  for s in 'atlas-test' 'Monitor' 'pregunta' 'Estado:' \
    '${CLAUDE_PLUGIN_ROOT}/protocols/debugging.md'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}
