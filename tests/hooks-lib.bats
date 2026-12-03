setup() {
  load helpers/common
  LIB="$PLUGIN_ROOT/scripts/hooks/lib.sh"
  make_repo
}

@test "untracked BRIEF.md does not count; committed one does" {
  mkdir -p .atlas/x
  echo "# b" > .atlas/x/BRIEF.md
  run bash -c 'source "$1"; atlas_design_dir "$2"' _ "$LIB" "$REPO"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  git add .atlas/x/BRIEF.md && git commit -q -m x
  run bash -c 'source "$1"; atlas_design_dir "$2"' _ "$LIB" "$REPO"
  [ "$output" = ".atlas/x" ]
}

@test "two tracked designs: the one of the current atlas/<topic> branch wins" {
  start_design x
  start_design y
  git checkout -q -b atlas/y
  run bash -c 'source "$1"; atlas_design_dir "$2"' _ "$LIB" "$REPO"
  [ "$output" = ".atlas/y" ]
  git checkout -q -b other
  run bash -c 'source "$1"; atlas_design_dir "$2"' _ "$LIB" "$REPO"
  [ "$output" = ".atlas/x" ]
}

@test "atlas_repo_root from a subfolder and from a non-repo" {
  mkdir -p sub/deep
  run bash -c 'source "$1"; atlas_repo_root "$2"' _ "$LIB" "$REPO/sub/deep"
  [ "$status" -eq 0 ]
  [ "$output" = "$(cd "$REPO" && pwd -P)" ]
  mkdir -p "$BATS_TEST_TMPDIR/plain"
  run bash -c 'source "$1"; atlas_repo_root "$2"' _ "$LIB" "$BATS_TEST_TMPDIR/plain"
  [ "$status" -ne 0 ]
  [ -z "$output" ]
}

@test "worktree: root, design and atlas_in_worktree" {
  start_design w
  git checkout -q -b atlas/w
  git checkout -q main
  WT="$BATS_TEST_TMPDIR/wt"
  git worktree add -q "$WT" atlas/w
  mkdir -p "$WT/sub"
  run bash -c 'source "$1"; atlas_repo_root "$2"' _ "$LIB" "$WT/sub"
  [ "$output" = "$(cd "$WT" && pwd -P)" ]
  run bash -c 'source "$1"; atlas_design_dir "$2"' _ "$LIB" "$WT"
  [ "$output" = ".atlas/w" ]
  run bash -c 'source "$1"; atlas_in_worktree "$2"' _ "$LIB" "$WT"
  [ "$status" -eq 0 ]
  run bash -c 'source "$1"; atlas_in_worktree "$2"' _ "$LIB" "$REPO"
  [ "$status" -ne 0 ]
}

@test "without jq: ATLAS_HAS_JQ=0, raw kept, field empty" {
  PATH="$(path_without jq)"
  run bash -c 'source "$1"; printf "%s" "$2" | { atlas_read_input; echo "$ATLAS_HAS_JQ|$ATLAS_RAW|$(atlas_field .cwd)"; }' _ "$LIB" '{"cwd":"/a"}'
  [ "$output" = '0|{"cwd":"/a"}|' ]
}

@test "with jq: atlas_field prints the field, empty when missing or null" {
  run bash -c 'source "$1"; printf "%s" "$2" | { atlas_read_input; echo "$ATLAS_HAS_JQ|$(atlas_field .cwd)|$(atlas_field .nope)|$(atlas_field .n)"; }' _ "$LIB" '{"cwd":"/a","n":null}'
  [ "$output" = '1|/a||' ]
}

@test "atlas_config reads string, null and object" {
  write_atlas_json '{"base":"main","x":null,"parallel":{"env":{"A":"b"}}}'
  run bash -c 'source "$1"; atlas_config "$2" base' _ "$LIB" "$REPO"
  [ "$output" = "main" ]
  run bash -c 'source "$1"; atlas_config "$2" x' _ "$LIB" "$REPO"
  [ "$output" = "null" ]
  run bash -c 'source "$1"; atlas_config "$2" parallel' _ "$LIB" "$REPO"
  [ "$output" = '{"env":{"A":"b"}}' ]
  run bash -c 'source "$1"; atlas_config "$2" base' _ "$LIB" "$BATS_TEST_TMPDIR"
  [ "$status" -ne 0 ]
}

@test "atlas_plugin_root equals PLUGIN_ROOT" {
  run bash -c 'source "$1"; atlas_plugin_root' _ "$LIB"
  [ "$output" = "$PLUGIN_ROOT" ]
}

@test "sourcing has no side effects on shell options" {
  run bash -c 'set +e; set +u; source "$1"; echo "$-"' _ "$LIB"
  [[ "$output" != *e* ]]
  [[ "$output" != *u* ]]
}
