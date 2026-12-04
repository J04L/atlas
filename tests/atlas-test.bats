bats_require_minimum_version 1.5.0
setup() {
  load helpers/common
  make_repo
  T="$PLUGIN_ROOT/bin/atlas-test"
}

@test "check only: test null runs no tests" {
  write_atlas_json '{"check": "true", "test": null}'
  run "$T"
  [ "$status" -eq 0 ]
  [ ! -e ran-marker ]
}

@test "test gets the args appended" {
  write_atlas_json '{"check": null, "test": "echo ran >> out"}'
  run "$T" export
  [ "$status" -eq 0 ]
  grep -q 'ran export' out
}

@test "failing check stops before test" {
  write_atlas_json '{"check": "false", "test": "touch ran-marker"}'
  run "$T"
  [ "$status" -ne 0 ]
  [ ! -e ran-marker ]
}

@test "time limit kills the run" {
  write_atlas_json '{"check": null, "test": "sleep 5"}'
  start=$SECONDS
  ATLAS_TEST_LIMIT=1 run --separate-stderr "$T"
  [ "$status" -ne 0 ]
  [ $((SECONDS - start)) -lt 3 ]
  [[ "$stderr" == *"took longer than"* ]]
}

@test "default limit is 540" {
  run grep -n '540' "$PLUGIN_ROOT/bin/atlas-test"
  [ "$status" -eq 0 ]
}

@test "waits while prepare is running, then runs" {
  write_atlas_json '{"check": null, "test": "true"}'
  mkdir -p .git/atlas
  echo running > .git/atlas/prepare
  (sleep 2; echo ok > .git/atlas/prepare) &
  start=$SECONDS
  run "$T"
  [ "$status" -eq 0 ]
  [ $((SECONDS - start)) -ge 1 ]
}

@test "prepare failed fails with the reason" {
  write_atlas_json '{"check": null, "test": "touch ran-marker"}'
  mkdir -p .git/atlas
  echo "failed npm ci exited 1" > .git/atlas/prepare
  run --separate-stderr "$T"
  [ "$status" -ne 0 ]
  [[ "$stderr" == *"worktree preparation failed: npm ci exited 1"* ]]
  [ ! -e ran-marker ]
}

@test "prepare no-slot fails" {
  write_atlas_json '{"check": null, "test": "touch ran-marker"}'
  mkdir -p .git/atlas
  echo no-slot > .git/atlas/prepare
  run --separate-stderr "$T"
  [ "$status" -ne 0 ]
  [[ "$stderr" == *"no free slot"* ]]
  [ ! -e ran-marker ]
}

@test "the limit is one budget for waiting on prepare and for the tests" {
  write_atlas_json '{"check": null, "test": "sleep 5"}'
  mkdir -p .git/atlas
  echo running > .git/atlas/prepare
  (sleep 2; echo ok > .git/atlas/prepare) &
  start=$SECONDS
  ATLAS_TEST_LIMIT=4 run --separate-stderr "$T"
  [ "$status" -ne 0 ]
  [ $((SECONDS - start)) -lt 5 ]
  [[ "$stderr" == *"took longer than"* ]]
}

@test "works from a subfolder, running at the root" {
  write_atlas_json '{"check": null, "test": "echo here >> out"}'
  mkdir -p sub/dir
  cd sub/dir
  run "$T"
  [ "$status" -eq 0 ]
  [ -f "$REPO/out" ]
}

@test "missing atlas.json fails mentioning /atlas:init" {
  run --separate-stderr "$T"
  [ "$status" -ne 0 ]
  [[ "$stderr" == *"/atlas:init"* ]]
}
