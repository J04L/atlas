setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/format.sh"
  make_repo
}

# edit <file> [cwd]: runs the hook as Claude Code would after Edit.
edit() {
  local json
  json="$(jq -n --arg f "$1" --arg d "${2:-$REPO}" \
    '{cwd:$d, hook_event_name:"PostToolUse", tool_name:"Edit", tool_input:{file_path:$f}}')"
  run_hook "$HOOK" "$json"
}

@test "a file in src/ is formatted with its absolute path" {
  write_atlas_json '{"format": "echo {file} >> formatted"}'
  start_design csv implement
  mkdir -p src
  echo x > src/a.js
  edit "$REPO/src/a.js"
  [ "$status" -eq 0 ]
  grep -qx "$(realpath "$REPO")/src/a.js" formatted
}

@test "a path with spaces and quotes is passed as one safe argument" {
  write_atlas_json '{"format": "printf \"%s\\n\" {file} >> formatted"}'
  start_design csv implement
  mkdir -p "src/a b"
  echo x > "src/a b/it's.js"
  edit "$REPO/src/a b/it's.js"
  [ "$status" -eq 0 ]
  grep -qxF "$(realpath "$REPO")/src/a b/it's.js" formatted
}

@test "files under .atlas/ and matching skip are not formatted" {
  write_atlas_json '{"format": "echo {file} >> formatted", "skip": ["docs/**"]}'
  start_design csv implement
  mkdir -p docs/sub
  echo x > docs/sub/a.md
  edit "$REPO/.atlas/csv/BRIEF.md"
  [ "$status" -eq 0 ]
  edit "$REPO/docs/sub/a.md"
  [ "$status" -eq 0 ]
  [ ! -e formatted ]
}

@test "a failing formatter still exits 0" {
  write_atlas_json '{"format": "false"}'
  start_design csv implement
  echo x > a.js
  edit "$REPO/a.js"
  [ "$status" -eq 0 ]
}

@test "a missing formatter still exits 0" {
  write_atlas_json '{"format": "no-such-formatter-xyz {file}"}'
  start_design csv implement
  echo x > a.js
  edit "$REPO/a.js"
  [ "$status" -eq 0 ]
}

@test "in a worktree still preparing, it waits and then formats" {
  write_atlas_json '{"format": "echo {file} >> formatted"}'
  start_design csv implement
  git add .claude/atlas.json
  git commit -q -m cfg
  WT="$BATS_TEST_TMPDIR/wt"
  git worktree add -q "$WT" -b task1
  gd="$(git -C "$WT" rev-parse --absolute-git-dir)"
  mkdir -p "$gd/atlas"
  echo running > "$gd/atlas/prepare"
  (sleep 2; echo ok > "$gd/atlas/prepare") &
  echo x > "$WT/a.js"
  start=$SECONDS
  edit "$WT/a.js" "$WT"
  [ "$status" -eq 0 ]
  [ $((SECONDS - start)) -ge 1 ]
  grep -qx "$(realpath "$WT")/a.js" "$WT/formatted"
}

@test "in a worktree whose preparation failed, nothing is formatted" {
  write_atlas_json '{"format": "echo {file} >> formatted"}'
  start_design csv implement
  git add .claude/atlas.json
  git commit -q -m cfg
  WT="$BATS_TEST_TMPDIR/wt"
  git worktree add -q "$WT" -b task1
  gd="$(git -C "$WT" rev-parse --absolute-git-dir)"
  mkdir -p "$gd/atlas"
  echo "failed npm ci" > "$gd/atlas/prepare"
  echo x > "$WT/a.js"
  edit "$WT/a.js" "$WT"
  [ "$status" -eq 0 ]
  [ ! -e "$WT/formatted" ]
}

@test "no tracked design: nothing, exit 0" {
  write_atlas_json '{"format": "echo {file} >> formatted"}'
  echo x > a.js
  edit "$REPO/a.js"
  [ "$status" -eq 0 ]
  [ ! -e formatted ]
}

@test "format null: nothing, exit 0" {
  write_atlas_json '{"format": null}'
  start_design csv implement
  echo x > a.js
  edit "$REPO/a.js"
  [ "$status" -eq 0 ]
  [ ! -e formatted ]
}
