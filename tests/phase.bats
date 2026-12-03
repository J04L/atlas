setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/phase.sh"
  make_repo
}

ctx() { printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext'; }

@test "execute phase: every source names topic, phase and files" {
  start_design csv execute
  for src in startup resume compact clear; do
    run_hook "$HOOK" "{\"source\":\"$src\",\"cwd\":\"$REPO\",\"hook_event_name\":\"SessionStart\"}"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')" = "SessionStart" ]
    c="$(ctx)"
    [[ "$c" == *csv* ]]
    [[ "$c" == *execute* ]]
    [[ "$c" == *"$PLUGIN_ROOT/protocols/execute.md"* ]]
    [[ "$c" == *".atlas/csv/plan.md"* ]]
  done
}

@test "each other phase names its file" {
  start_design csv understand
  for pair in understand:skills/understand/SKILL.md design:skills/design/SKILL.md \
              plan:skills/plan/SKILL.md review:skills/review/SKILL.md close:skills/close/SKILL.md; do
    printf 'phase: %s\n' "${pair%%:*}" > .atlas/csv/_work.yaml
    run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
    [ "$status" -eq 0 ]
    c="$(ctx)"
    [[ "$c" == *"${pair%%:*}"* ]]
    [[ "$c" == *"$PLUGIN_ROOT/${pair#*:}"* ]]
  done
}

@test "understand also names BRIEF.md; design names _work.yaml; review names plan.md" {
  start_design csv understand
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" == *".atlas/csv/BRIEF.md"* ]]
  printf 'phase: design\n' > .atlas/csv/_work.yaml
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" == *".atlas/csv/_work.yaml"* ]]
  printf 'phase: review\n' > .atlas/csv/_work.yaml
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" == *".atlas/csv/plan.md"* ]]
}

@test "understand names both the understand and the debug skill" {
  start_design csv understand
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" == *"$PLUGIN_ROOT/skills/understand/SKILL.md"* ]]
  [[ "$(ctx)" == *"$PLUGIN_ROOT/skills/debug/SKILL.md"* ]]
}

@test "works from a subfolder of the repo" {
  start_design csv plan
  mkdir -p sub
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO/sub\"}"
  [[ "$(ctx)" == *"skills/plan/SKILL.md"* ]]
}

@test "no design: no output, exit 0, even with untracked leftovers" {
  mkdir -p .atlas/old
  echo "# old" > .atlas/old/BRIEF.md
  echo "phase: execute" > .atlas/old/_work.yaml
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$REPO\"}"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "not a repo: no output, exit 0" {
  mkdir -p "$BATS_TEST_TMPDIR/plain"
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$BATS_TEST_TMPDIR/plain\"}"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "design but no jq: warns about jq and how to install it" {
  start_design csv execute
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$REPO\"}"
  [ "$status" -eq 0 ]
  [[ "$output" == *jq* ]]
  [[ "$output" == *"apt install jq"* ]]
  [[ "$output" == *"brew install jq"* ]]
}

@test "no jq and no design: no output" {
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$REPO\"}"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "startup with a failing gh: warns with gh auth login" {
  start_design csv execute
  fake_bin gh 'exit 1'
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$REPO\"}"
  [ "$status" -eq 0 ]
  c="$(ctx)"
  [[ "$c" == *"gh auth login"* ]]
  [[ "$c" == *"protocols/execute.md"* ]]
}

@test "startup with a working gh: no warning; resume never checks gh" {
  start_design csv execute
  fake_bin gh 'exit 0'
  run_hook "$HOOK" "{\"source\":\"startup\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" != *"gh auth login"* ]]
  fake_bin gh 'exit 1'
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [[ "$(ctx)" != *"gh auth login"* ]]
}

@test "garbage input never blocks" {
  start_design csv execute
  run_hook "$HOOK" "not json"
  [ "$status" -eq 0 ]
}

@test "reminder says what CLAUDE_PLUGIN_ROOT stands for" {
  start_design csv execute
  run_hook "$HOOK" "{\"source\":\"resume\",\"cwd\":\"$REPO\"}"
  [ "$status" -eq 0 ]
  [[ "$(ctx)" == *'${CLAUDE_PLUGIN_ROOT}'*"$PLUGIN_ROOT"* ]]
}
