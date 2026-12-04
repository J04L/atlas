bats_require_minimum_version 1.5.0
setup() {
  load helpers/common
  make_repo
  D="$PLUGIN_ROOT/scripts/design.sh"
}

commit_config() {
  write_atlas_json "$1"
  git add .claude/atlas.json
  git commit -q -m "atlas.json"
  git push -q origin main
}

@test "new cleans the topic, creates branch and folder, prints the path last" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  run --separate-stderr "$D" new 'Exportar CSV!'
  [ "$status" -eq 0 ]
  [ "$(git rev-parse --abbrev-ref HEAD)" = "atlas/exportar-csv" ]
  [ -d .atlas/exportar-csv ]
  [ "${lines[-1]}" = "$REPO/.atlas/exportar-csv" ]
}

@test "new branches from origin/base even if local base is behind" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  git clone -q "$BATS_TEST_TMPDIR/origin.git" "$BATS_TEST_TMPDIR/second"
  (
    cd "$BATS_TEST_TMPDIR/second" &&
    echo x > x.txt && git add x.txt && git commit -q -m "ahead" && git push -q origin main
  )
  git checkout -q -b other
  run "$D" new 'Exportar CSV!'
  [ "$status" -eq 0 ]
  [ "$(git rev-parse atlas/exportar-csv)" = "$(git rev-parse origin/main)" ]
  [ "$(git rev-parse atlas/exportar-csv)" != "$(git rev-parse main)" ]
}

@test "new creates the branch without tracking" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  run "$D" new 'Exportar CSV!'
  [ "$status" -eq 0 ]
  run git rev-parse --abbrev-ref 'atlas/exportar-csv@{upstream}'
  [ "$status" -ne 0 ]
}

@test "new refuses with uncommitted changes" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  echo dirty > dirty.txt
  run --separate-stderr "$D" new 'Exportar CSV!'
  [ "$status" -eq 1 ]
  [ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
  [ -n "$stderr" ]
}

@test "new with red tests exits 2 and leaves no branch" {
  commit_config '{"base": "main", "check": null, "test": "false"}'
  run --separate-stderr "$D" new 'Exportar CSV!'
  err="$stderr"
  [ "$status" -eq 2 ]
  [ "$(git rev-parse --abbrev-ref HEAD)" = "main" ]
  run git rev-parse --verify -q atlas/exportar-csv
  [ "$status" -ne 0 ]
  [[ "$err" == *"/atlas:debug"* ]]
}

@test "new --allow-red keeps the branch and says what fails" {
  commit_config '{"base": "main", "check": null, "test": "echo boom-failure; false"}'
  run --separate-stderr "$D" new --allow-red 'Exportar CSV!'
  [ "$status" -eq 0 ]
  [ "$(git rev-parse --abbrev-ref HEAD)" = "atlas/exportar-csv" ]
  [[ "$stderr" == *"boom-failure"* ]]
  [ "${lines[-1]}" = "$REPO/.atlas/exportar-csv" ]
}

@test "new fails if the branch already exists" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  git branch atlas/exportar-csv
  run "$D" new 'Exportar CSV!'
  [ "$status" -ne 0 ]
}

@test "new refuses when the branch exists only on origin" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  local other="$BATS_TEST_TMPDIR/other"
  git clone -q "$(git remote get-url origin)" "$other"
  git -C "$other" checkout -q -b atlas/exportar-csv
  git -C "$other" commit -q --allow-empty -m "otro ordenador"
  git -C "$other" push -q origin atlas/exportar-csv
  before="$(git rev-parse --abbrev-ref HEAD)"
  run --separate-stderr "$D" new 'Exportar CSV'
  [ "$status" -eq 1 ]
  [ "$(git rev-parse --abbrev-ref HEAD)" = "$before" ]
  ! git show-ref --verify --quiet refs/heads/atlas/exportar-csv
  [[ "$stderr" == *origin* ]]
}

@test "list shows only branches with a tracked design folder" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  git checkout -q -b atlas/a
  start_design a
  git checkout -q main
  git branch atlas/b
  run "$D" list
  [ "$status" -eq 0 ]
  [ "$output" = "$(printf 'atlas/a\t.atlas/a')" ]
}

@test "list includes remote-only branches once" {
  commit_config '{"base": "main", "check": null, "test": "true"}'
  git checkout -q -b atlas/a
  start_design a
  git push -q origin atlas/a
  git checkout -q main
  git branch -D atlas/a
  git fetch -q origin
  run "$D" list
  [ "$output" = "$(printf 'atlas/a\t.atlas/a')" ]
}
