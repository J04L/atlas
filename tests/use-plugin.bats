setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/use-plugin.sh"
}

read_json() {
  jq -n --arg m "$1" --arg f "$2" \
    '{permission_mode:$m, hook_event_name:"PreToolUse", tool_name:"Read", tool_input:{file_path:$f}}'
}

bash_json() {
  jq -n --arg m "$1" --arg c "$2" \
    '{permission_mode:$m, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}}'
}

assert_allow() {
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecision')" = "allow" ]
  [ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')" = "PreToolUse" ]
}

assert_silent() {
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "Read of a plugin file in default and plan: allow" {
  for mode in default plan; do
    for f in "$PLUGIN_ROOT/protocols/debugging.md" "$PLUGIN_ROOT/protocols/../skills/plan/SKILL.md"; do
      run_hook "$HOOK" "$(read_json "$mode" "$f")"
      assert_allow
    done
  done
}

@test "Read of a plugin file in other modes or without a mode: no output" {
  for mode in acceptEdits auto bypassPermissions dontAsk ""; do
    run_hook "$HOOK" "$(read_json "$mode" "$PLUGIN_ROOT/protocols/debugging.md")"
    assert_silent
  done
  run_hook "$HOOK" "$(jq -n --arg f "$PLUGIN_ROOT/protocols/debugging.md" '{tool_name:"Read", tool_input:{file_path:$f}}')"
  assert_silent
}

@test "Read outside the plugin: no output" {
  for f in "$PLUGIN_ROOT/../etc/passwd" /etc/passwd "${PLUGIN_ROOT}x/a.md" "protocols/debugging.md"; do
    run_hook "$HOOK" "$(read_json default "$f")"
    assert_silent
  done
}

@test "Bash with only a plugin script and plain arguments: allow" {
  for c in "atlas-test export" "atlas-criteria .atlas/v1" "atlas-test" \
    "$PLUGIN_ROOT/scripts/design.sh new 'exportar csv'" \
    "$PLUGIN_ROOT/scripts/design.sh list" \
    "$PLUGIN_ROOT/bin/atlas-test a=b:c	-x"; do
    run_hook "$HOOK" "$(bash_json default "$c")"
    assert_allow
  done
}

@test "Bash in a mode that does not ask: no output" {
  for mode in acceptEdits auto bypassPermissions; do
    run_hook "$HOOK" "$(bash_json "$mode" "atlas-test export")"
    assert_silent
  done
}

@test "Bash with anything beyond the simple shape: no output" {
  for c in "atlas-test & rm -rf build" $'atlas-test\nls' "atlas-test; ls" "atlas-test | cat" \
    'atlas-test $(x)' 'atlas-test `x`' 'atlas-test "x"' "atlas-test > f" "atlas-test < f" \
    "atlas-test && ls" "atlas-test (x)" "atlas-test *" "atlas-test ?" "atlas-test ~" \
    'atlas-test $HOME' "atlas-test  x" " atlas-test" "atlas-test " \
    "/other/scripts/design.sh list" \
    "$PLUGIN_ROOT/scripts/../../evil.sh" \
    "$PLUGIN_ROOT/scripts/missing.sh" \
    "atlas-test 'a'b'c'" "atlas-test 'a" \
    "rm -rf /" "atlas-testx" "./atlas-test"; do
    run_hook "$HOOK" "$(bash_json default "$c")"
    assert_silent
  done
}

@test "a NUL character in the command: no output" {
  run_hook "$HOOK" '{"permission_mode":"default","tool_name":"Bash","tool_input":{"command":"atlas-test\u0000; rm -rf /"}}'
  assert_silent
}

@test "without jq: no output" {
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"permission_mode\":\"default\",\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"atlas-test export\"}}"
  assert_silent
}
