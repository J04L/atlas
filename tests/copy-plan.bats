setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/copy-plan.sh"
  make_repo
}

@test "copies the plan text byte for byte, special characters included" {
  start_design csv plan
  PLAN=$'# Plan: csv\n\n## Tareas\n- run `echo "$HOME"` and \'quotes\' \\n \\\\ é\n'
  json="$(jq -n --arg p "$PLAN" --arg c "$REPO" '{cwd:$c, tool_name:"ExitPlanMode", tool_input:{plan:$p}}')"
  run_hook "$HOOK" "$json"
  [ "$status" -eq 0 ]
  [ -f .atlas/csv/plan.md ]
  printf '%s' "$PLAN" > "$BATS_TEST_TMPDIR/expected"
  cmp .atlas/csv/plan.md "$BATS_TEST_TMPDIR/expected"
}

@test "only the path given: copies the file content" {
  start_design csv plan
  printf '# Plan: csv\n\nfrom file $x `y`\n' > "$BATS_TEST_TMPDIR/p.md"
  json="$(jq -n --arg f "$BATS_TEST_TMPDIR/p.md" --arg c "$REPO" '{cwd:$c, tool_input:{planFilePath:$f}}')"
  run_hook "$HOOK" "$json"
  [ "$status" -eq 0 ]
  cmp .atlas/csv/plan.md "$BATS_TEST_TMPDIR/p.md"
}

@test "path in tool_response is also read" {
  start_design csv plan
  printf '# P\n' > "$BATS_TEST_TMPDIR/p.md"
  json="$(jq -n --arg f "$BATS_TEST_TMPDIR/p.md" --arg c "$REPO" '{cwd:$c, tool_input:{}, tool_response:{filePath:$f}}')"
  run_hook "$HOOK" "$json"
  [ "$status" -eq 0 ]
  cmp .atlas/csv/plan.md "$BATS_TEST_TMPDIR/p.md"
}

@test "no tracked design (untracked leftovers): writes nothing, exit 0" {
  mkdir -p .atlas/old
  echo "# b" > .atlas/old/BRIEF.md
  json="$(jq -n --arg c "$REPO" '{cwd:$c, tool_input:{plan:"# Plan"}}')"
  run_hook "$HOOK" "$json"
  [ "$status" -eq 0 ]
  [ -z "$(find . -name plan.md -not -path './.git/*')" ]
}

@test "not a repo: writes nothing, exit 0" {
  mkdir -p "$BATS_TEST_TMPDIR/plain"
  json="$(jq -n --arg c "$BATS_TEST_TMPDIR/plain" '{cwd:$c, tool_input:{plan:"# Plan"}}')"
  run_hook "$HOOK" "$json"
  [ "$status" -eq 0 ]
  [ -z "$(find "$BATS_TEST_TMPDIR/plain" -name plan.md)" ]
}

@test "without jq: nothing written, exit 0" {
  start_design csv plan
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"plan\":\"# Plan\"}}"
  [ "$status" -eq 0 ]
  [ ! -e .atlas/csv/plan.md ]
}
