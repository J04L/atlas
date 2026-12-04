setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/compact.sh"
  make_repo
  MARKERS=("not yet in the brief" "part in progress" "still uncovered" "do not relaunch" "decision for each finding" "approval of the push or merge")
  PHASES=(understand design plan execute review close)
}

compact() { run_hook "$HOOK" "{\"trigger\":\"auto\",\"cwd\":\"$REPO\",\"hook_event_name\":\"PreCompact\"$1}"; }

@test "no design: no output, exit 0" {
  mkdir -p .atlas/old
  echo "# old" > .atlas/old/BRIEF.md
  compact ""
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "each phase: facts, common part, own marker only, under 3000 chars" {
  start_design csv understand
  for i in 0 1 2 3 4 5; do
    printf 'phase: %s\n' "${PHASES[$i]}" > .atlas/csv/_work.yaml
    compact ""
    [ "$status" -eq 0 ]
    [[ "$output" == *csv* ]]
    [[ "$output" == *"${PHASES[$i]}"* ]]
    [[ "$output" == *"atlas/csv"* ]]
    [[ "$output" == *".atlas/csv/"* ]]
    [[ "$output" == *"what the person said or decided"* ]]
    [[ "$output" == *"unanswered"* ]]
    [ "${#output}" -lt 3000 ]
    for j in 0 1 2 3 4 5; do
      if [ "$i" = "$j" ]; then [[ "$output" == *"${MARKERS[$j]}"* ]]
      else [[ "$output" != *"${MARKERS[$j]}"* ]]; fi
    done
  done
}

@test "custom instructions come first, literally" {
  start_design csv design
  compact ',"custom_instructions":"keep the CSV numbers"'
  [ "$status" -eq 0 ]
  [[ "$output" == "keep the CSV numbers"* ]]
}

@test "long custom instructions are repeated whole; atlas's part stays under 3000" {
  start_design csv execute
  long="$(printf 'x%.0s' $(seq 1 4000))"
  compact ",\"custom_instructions\":\"$long\""
  [[ "$output" == "$long"* ]]
  rest="${output:${#long}}"
  [ "${#rest}" -lt 3000 ]
  [[ "$rest" == *"do not relaunch"* ]]
}

@test "design: parts in progress and missing design_review" {
  start_design csv design
  printf 'phase: design\nparts:\n  01-a:\n    status: closed\n  02-b:\n    status: draft\n  03-c:\n    status: pending\n' > .atlas/csv/_work.yaml
  compact ""
  [[ "$output" == *02-b* ]]
  [[ "$output" != *01-a* ]]
  [[ "$output" != *03-c* ]]
  [[ "$output" == *"design_review"*missing* ]]
}

@test "execute: done tasks, live worktree, run entry, no other task" {
  start_design csv execute
  printf 'phase: execute\nrun:\n  "3": "bloqueada"\n' > .atlas/csv/_work.yaml
  git commit -q --allow-empty -m "Tarea 1 · a"
  git commit -q --allow-empty -m "Tarea 2 · b"
  git worktree add -q -b worktree-agent-abc "$BATS_TEST_TMPDIR/wt"
  compact ""
  [ "$status" -eq 0 ]
  [[ "$output" == *"Tarea 1"* ]]
  [[ "$output" == *"Tarea 2"* ]]
  [[ "$output" == *worktree-agent-abc* ]]
  [[ "$output" == *bloqueada* ]]
  [[ "$output" != *"Tarea 3"* ]]
  [[ "$output" != *"Tarea 4"* ]]
}

@test "close: mode from atlas.json and PR state" {
  start_design csv close
  write_atlas_json '{"close":"pr"}'
  fake_bin gh 'echo OPEN'
  compact ""
  [[ "$output" == *"close mode: pr"* ]]
  [[ "$output" == *"open"* ]]
  fake_bin gh 'exit 1'
  compact ""
  [[ "$output" == *unknown* ]]
}

@test "broken _work.yaml never exits 2" {
  start_design csv design
  printf '\x00\xff{{{: ::\n- garbage\n' > .atlas/csv/_work.yaml
  compact ""
  [ "$status" -ne 2 ]
  run_hook "$HOOK" "not json at all"
  [ "$status" -ne 2 ]
}
