setup() { load helpers/common; load helpers/text; }

@test "make_repo creates a repo with origin and main pushed" {
  make_repo
  [ "$PWD" = "$REPO" ]
  [ "$(git branch --show-current)" = "main" ]
  [ "$(git rev-parse main)" = "$(git rev-parse origin/main)" ]
  [ "$(git log --format=%an -1)" = "Test" ]
}

@test "start_design commits brief and work file" {
  make_repo
  start_design topic
  grep -q 'phase: design' .atlas/topic/_work.yaml
  start_design other plan
  grep -q 'phase: plan' .atlas/other/_work.yaml
  [ -z "$(git status --porcelain)" ]
}

@test "write_atlas_json writes the file" {
  make_repo
  write_atlas_json '{"base":"main"}'
  [ "$(jq -r .base .claude/atlas.json)" = "main" ]
}

@test "path_without jq hides jq but keeps other tools" {
  p="$(path_without jq)"
  run env PATH="$p" bash -c 'command -v jq'
  [ "$status" -ne 0 ]
  run env PATH="$p" bash -c 'command -v git'
  [ "$status" -eq 0 ]
}

@test "fake_bin puts a fake command first in PATH" {
  fake_bin mything 'echo fake-out'
  run mything
  [ "$output" = "fake-out" ]
}

@test "run_hook feeds JSON on stdin" {
  printf '#!/usr/bin/env bash\njq -r .x\n' > "$BATS_TEST_TMPDIR/h.sh"
  run_hook "$BATS_TEST_TMPDIR/h.sh" '{"x":"hi"}'
  [ "$status" -eq 0 ]
  [ "$output" = "hi" ]
}
