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

# --- without atlas's git wrapper ---------------------------------------------

# A script that creates a repo with atlas.json and its own hooks, commits in
# .atlas/ and pushes to main of its own bare remote.
inner_script() {
  local s="$BATS_TEST_TMPDIR/inner.sh"
  printf '%s\n' \
    'set -e' \
    'echo "git=$(command -v git)" > "$OUT/which"' \
    'w="$OUT/w"; rm -rf "$w"; mkdir -p "$w"' \
    'git init -q --bare "$w/remote.git"' \
    'git init -q -b main "$w/r"; cd "$w/r"' \
    'git config user.name X; git config user.email x@example.com' \
    'git remote add origin "$w/remote.git"' \
    'mkdir -p .claude .git/hooks .atlas/t' \
    'echo "{}" > .claude/atlas.json' \
    'for h in pre-commit pre-push; do printf "#!/bin/sh\necho ran >> \"$OUT/$h\"\n" > .git/hooks/$h; chmod +x .git/hooks/$h; done' \
    'echo x > .atlas/t/BRIEF.md; git add .' \
    'git commit -q -m one' \
    'git push -q origin main' > "$s"
  echo "$s"
}

@test "test command runs without the wrapper: own hooks once, real git" {
  load helpers/control
  export OUT="$BATS_TEST_TMPDIR/out"; mkdir -p "$OUT"
  s="$(inner_script)"
  write_atlas_json "{\"check\": null, \"test\": \"bash $s\"}"
  with_control
  run "$T"
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$OUT/pre-commit")" -eq 1 ]
  [ "$(wc -l < "$OUT/pre-push")" -eq 1 ]
  ! grep -q "$PLUGIN_ROOT/control" "$OUT/which"
}

@test "check command runs without the wrapper: own hooks once, real git" {
  load helpers/control
  export OUT="$BATS_TEST_TMPDIR/out"; mkdir -p "$OUT"
  s="$(inner_script)"
  write_atlas_json "{\"check\": \"bash $s\", \"test\": null}"
  with_control
  run "$T"
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$OUT/pre-commit")" -eq 1 ]
  [ "$(wc -l < "$OUT/pre-push")" -eq 1 ]
  ! grep -q "$PLUGIN_ROOT/control" "$OUT/which"
}

@test "atlas's setting is removed and the others stay" {
  export GIT_CONFIG_COUNT=2
  export GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=Otra
  export GIT_CONFIG_KEY_1=core.hooksPath GIT_CONFIG_VALUE_1="$PLUGIN_ROOT/control/hooks"
  write_atlas_json '{"check": null, "test": "git config user.name > out; git config core.hooksPath >> out; echo $GIT_CONFIG_COUNT >> out"}'
  run "$T"
  [ "$status" -eq 0 ]
  [ "$(sed -n 1p out)" = "Otra" ]
  [ "$(sed -n 2p out)" = "1" ]
}

@test "a core.hooksPath that is not atlas's is kept" {
  export GIT_CONFIG_COUNT=1
  export GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0="$BATS_TEST_TMPDIR/mine"
  write_atlas_json '{"check": null, "test": "git config core.hooksPath > out"}'
  run "$T"
  [ "$status" -eq 0 ]
  [ "$(cat out)" = "$BATS_TEST_TMPDIR/mine" ]
}

@test "two wrapper folders are taken out of PATH, the rest keeps its order" {
  load helpers/control
  cp -R "$PLUGIN_ROOT/control" "$BATS_TEST_TMPDIR/ctl"
  mkdir -p "$BATS_TEST_TMPDIR/a" "$BATS_TEST_TMPDIR/b"
  PATH="$BATS_TEST_TMPDIR/a:$PLUGIN_ROOT/control/bin:$BATS_TEST_TMPDIR/b:$BATS_TEST_TMPDIR/ctl/bin:$PATH"
  write_atlas_json '{"check": null, "test": "echo \"$PATH\" > out"}'
  expected="$BATS_TEST_TMPDIR/a:$BATS_TEST_TMPDIR/b:${PATH#*"$BATS_TEST_TMPDIR/ctl/bin:"}"
  run "$T"
  [ "$status" -eq 0 ]
  [ "$(cat out)" = "$expected" ]
}

@test "common.bash takes the wrapper out of PATH and with_control puts it back" {
  f="$BATS_TEST_TMPDIR/inner.bats"
  printf '%s\n' \
    '@test "x" {' \
    "  load \"$PLUGIN_ROOT/tests/helpers/common\"" \
    "  load \"$PLUGIN_ROOT/tests/helpers/control\"" \
    '  [ "$(command -v git)" != "$PLUGIN_ROOT/control/bin/git" ]' \
    '  with_control' \
    '  [ "$(command -v git)" = "$PLUGIN_ROOT/control/bin/git" ]' \
    '}' > "$f"
  before="$(ls "$PLUGIN_ROOT/tests")"
  PATH="$PLUGIN_ROOT/control/bin:$PATH" run bats "$f"
  [ "$status" -eq 0 ]
  [ "$(ls "$PLUGIN_ROOT/tests")" = "$before" ]
  [ ! -e "$PLUGIN_ROOT/tests/zz_tmp_inner.bats" ]
}
