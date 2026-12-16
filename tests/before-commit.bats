setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/before-commit.sh"
  make_repo
}

# hook '<command>' [cwd]: runs the hook as Claude Code would before Bash.
hook() {
  local json
  json="$(jq -n --arg c "$1" --arg d "${2:-$REPO}" \
    '{cwd:$d, hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$c}}')"
  run_hook "$HOOK" "$json"
}

# A design with atlas.json committed, so only the next changes count.
design_with() {
  write_atlas_json "$1"
  git add .claude/atlas.json
  git commit -q -m "atlas.json"
  start_design csv implement
}

change_src() {
  mkdir -p src
  echo "x" > src/a.sh
}

@test "no tracked design (untracked leftovers): exit 0, nothing runs" {
  write_atlas_json '{"test": "touch ran"}'
  mkdir -p .atlas/old
  echo "# b" > .atlas/old/BRIEF.md
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 0 ]
  [ ! -e ran ]
}

@test "changes only in .atlas/: exit 0, nothing runs" {
  design_with '{"test": "touch ran"}'
  echo "more" >> .atlas/csv/BRIEF.md
  echo "new" > .atlas/csv/notes.md
  hook 'git commit -am x'
  [ "$status" -eq 0 ]
  [ ! -e ran ]
}

@test "changes only in skip globs (and .atlas/): exit 0, nothing runs" {
  design_with '{"test": "touch ran", "skip": ["docs/**", "**/*.md"]}'
  mkdir -p docs/deep sub/dir
  echo "d" > docs/deep/x.txt
  echo "r" > README.md
  echo "m" > sub/dir/notes.md
  echo "a" >> .atlas/csv/BRIEF.md
  hook 'git commit -am x'
  [ "$status" -eq 0 ]
  [ ! -e ran ]
}

@test "a change outside .atlas/ and skip: tests run" {
  design_with '{"test": "touch ran", "skip": ["docs/**", "**/*.md"]}'
  echo "d" > README.md
  change_src
  hook 'git commit -am x'
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "a staged change counts too" {
  design_with '{"test": "touch ran"}'
  change_src
  git add src/a.sh
  hook 'git commit -m x'
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "failing tests: exit 2 with the failure output on stderr" {
  design_with '{"test": "echo boom-from-tests >&2; false"}'
  change_src
  json="$(jq -n --arg d "$REPO" '{cwd:$d, tool_input:{command:"git commit -m x"}}')"
  bats_require_minimum_version 1.5.0
  run --separate-stderr bash -c 'printf "%s" "$2" | bash "$1"' _ "$HOOK" "$json"
  [ "$status" -eq 2 ]
  [[ "$stderr" == *"boom-from-tests"* ]]
  [ -z "$output" ]
}

@test "test: false blocks" {
  design_with '{"test": "false"}'
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 2 ]
}

@test "very long failure output is trimmed to its tail" {
  design_with '{"test": "seq 1 5000; echo last-line; false"}'
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 2 ]
  [[ "$output" == *"last-line"* ]]
  [[ "$output" != *$'\n17\n'* ]]
}

@test "no atlas.json: exit 2 and mentions /atlas:init" {
  start_design csv implement
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 2 ]
  [[ "$output" == *"/atlas:init"* ]]
}

@test "atlas.json without test: exit 2 and mentions /atlas:init" {
  design_with '{"check": "touch checked"}'
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 2 ]
  [[ "$output" == *"/atlas:init"* ]]
  [[ "$output" == *"test"* ]]
  [ ! -e checked ]
}

@test "test: null with check: only check runs, exit 0" {
  design_with '{"test": null, "check": "touch checked"}'
  change_src
  hook 'git commit -m x'
  [ "$status" -eq 0 ]
  [ -e checked ]
}

@test "git -C sub commit with cwd outside sub: checks sub's repo" {
  outer="$BATS_TEST_TMPDIR/outer"
  mkdir -p "$outer"
  mv "$REPO" "$outer/sub"
  cd "$outer/sub"
  design_with '{"test": "touch ran"}'
  change_src
  hook 'git -C sub commit -m x' "$outer"
  [ "$status" -eq 0 ]
  [ -e "$outer/sub/ran" ]
}

@test "git -C with an absolute folder: checks that repo" {
  design_with '{"test": "touch ran"}'
  change_src
  hook "git -C '$REPO' commit -m x" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
  [ -e "$REPO/ran" ]
}

@test "cd into the repo before the commit, with cwd outside it: checks that repo" {
  design_with '{"test": "touch ran"}'
  change_src
  hook "cd '$REPO' && git commit -m x" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
  [ -e "$REPO/ran" ]
}

@test "a folder with a $ or a ~ written as text is that folder" {
  mv "$REPO" "$BATS_TEST_TMPDIR/a\$b"
  REPO="$BATS_TEST_TMPDIR/a\$b"
  cd "$REPO"
  design_with '{"test": "touch ran"}'
  change_src
  hook "cd 'a\$b' && git commit -m x" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 0 ]
  [ -e "$REPO/ran" ]
  rm ran
  HOME="$BATS_TEST_TMPDIR" hook 'cd ~/a\$b && git commit -m x' /
  [ "$status" -eq 0 ]
  [ -e "$REPO/ran" ]
}

@test "commit from a subfolder: checks the repo root" {
  design_with '{"test": "touch ran"}'
  change_src
  hook 'git commit -m x' "$REPO/src"
  [ "$status" -eq 0 ]
  [ -e "$REPO/ran" ]
}

@test "commit in a task worktree: checks the worktree" {
  write_atlas_json '{"test": "touch ran"}'
  git add .claude/atlas.json
  git commit -q -m "atlas.json"
  git switch -q -c atlas/csv
  start_design csv implement
  git switch -q main
  wt="$BATS_TEST_TMPDIR/wt"
  git worktree add -q "$wt" atlas/csv
  mkdir -p "$wt/src"
  echo "x" > "$wt/src/a.sh"
  hook 'git commit -m x' "$wt"
  [ "$status" -eq 0 ]
  [ -e "$wt/ran" ]
  [ ! -e "$REPO/ran" ]
}

@test "commit forms: each one runs the tests" {
  design_with '{"test": "touch ran"}'
  git config alias.ci commit
  change_src
  mkdir -p a
  forms=(
    'git commit -m x'
    'git -c a=b commit'
    'ls && git commit -m x'
    'npm run build & git commit -m x'
    'env time nohup git commit -m x'
    'bash -c "git commit -m x"'
    'eval git commit -m x'
    'git ci -m x'
    '(git commit -m x)'
    'sleep 1 & git commit -m x'
    'if [ -f a ]; then git commit -m x; fi'
    'timeout 60 git commit -m x'
    'cd "$x" && git commit -m x'
    'git -C "$x" commit -m x'
    'bash -c "git commit -m x'
  )
  for f in "${forms[@]}"; do
    rm -f ran
    hook "$f"
    [ "$status" -eq 0 ] || { echo "form: $f -> $status $output"; return 1; }
    [ -e ran ] || { echo "form did not run tests: $f"; return 1; }
  done
}

@test "not commits: nothing runs" {
  design_with '{"test": "touch ran"}'
  change_src
  mkdir -p scripts
  printf '#!/bin/sh\ngit commit -m x\n' > scripts/release.sh
  chmod +x scripts/release.sh
  forms=(
    'echo $(date)'
    'echo `date`'
    'git log --grep commit'
    '(cd a && git log --grep commit)'
    'cd "$x" && git log --grep commit'
    'grep -rn "git commit" src/'
    './scripts/release.sh'
    'git status'
  )
  for f in "${forms[@]}"; do
    hook "$f"
    [ "$status" -eq 0 ] || { echo "form: $f -> $status $output"; return 1; }
    [ ! -e ran ] || { echo "form ran tests: $f"; return 1; }
  done
}

@test "not a commit outside any repo: exit 0" {
  mkdir -p "$BATS_TEST_TMPDIR/plain"
  hook 'ls' "$BATS_TEST_TMPDIR/plain"
  [ "$status" -eq 0 ]
}

@test "commit outside any repo: exit 0" {
  mkdir -p "$BATS_TEST_TMPDIR/plain"
  hook 'git commit -m x' "$BATS_TEST_TMPDIR/plain"
  [ "$status" -eq 0 ]
}

@test "without jq, design, input with commit: exit 2 and says how to install jq" {
  design_with '{"test": "touch ran"}'
  change_src
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git commit -m x\"}}"
  [ "$status" -eq 2 ]
  [[ "$output" == *"jq"* ]]
  [[ "$output" == *"apt install jq"* ]]
  [[ "$output" == *"brew install jq"* ]]
  [ ! -e ran ]
}

@test "without jq, design, input without commit: exit 0" {
  design_with '{"test": "touch ran"}'
  change_src
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"ls\"}}"
  [ "$status" -eq 0 ]
}

@test "without jq and no design: exit 0 even with commit" {
  write_atlas_json '{"test": "touch ran"}'
  change_src
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git commit -m x\"}}"
  [ "$status" -eq 0 ]
  [ ! -e ran ]
}
