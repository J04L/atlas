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

@test "without jq, atlas.json, no design: input with commit: exit 2 and names jq" {
  write_atlas_json '{"test": "touch ran"}'
  change_src
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git commit -m x\"}}"
  [ "$status" -eq 2 ]
  [[ "$output" == "atlas:"* ]]
  [[ "$output" == *"jq"* ]]
  [[ "$output" == *"apt install jq"* ]]
  [ ! -e ran ]
}

@test "without jq, atlas.json, no design: input without commit: exit 0" {
  write_atlas_json '{"test": "touch ran"}'
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"ls\"}}"
  [ "$status" -eq 0 ]
}

@test "without jq and without atlas.json: exit 0 even with commit" {
  change_src
  PATH="$(path_without jq)"
  run_hook "$HOOK" "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git commit -m x\"}}"
  [ "$status" -eq 0 ]
  [ ! -e ran ]
}

# Checks that the hook blocks, did not run the suite, and asks for the folder.
assert_asks_for_folder() {
  [ "$status" -eq 2 ] || { echo "not blocked: $1 -> $status $output"; return 1; }
  [ ! -e ran ] || { echo "suite ran: $1"; return 1; }
  [[ "$output" == "atlas:"* ]] || { echo "no atlas: prefix: $1"; return 1; }
  [[ "$output" == *"folder"* && "$output" == *"git -C /path/to/repo commit"* ]] ||
    { echo "message does not ask for the folder: $output"; return 1; }
}

@test "unknown folder in an atlas project, with and without design: blocked before any test" {
  write_atlas_json '{"test": "touch ran"}'
  git add .claude/atlas.json
  git commit -q -m "atlas.json"
  change_src
  mkdir -p a
  forms=(
    'cd "$x" && git commit -m a'
    'git -C "$x" commit -m a'
    'cd "$(pwd)/a" && git commit -m a'
    'cd - && git commit -m a'
    'git commit -m a; cd "$x" && git commit -m b'
  )
  for with_design in 0 1; do
    if [ "$with_design" = 1 ]; then start_design csv implement; fi
    for f in "${forms[@]}"; do
      rm -f ran
      hook "$f"
      assert_asks_for_folder "$f (design=$with_design)"
    done
  done
}

@test "unknown folder in a session without atlas.json: exit 0" {
  change_src
  hook 'cd "$x" && git commit -m a'
  [ "$status" -eq 0 ]
  hook 'git -C "$x" commit -m a'
  [ "$status" -eq 0 ]
}

@test "folder known by cd or -C: the suite runs in that repo, red blocks, no design passes" {
  design_with '{"test": "touch ran"}'
  change_src
  other="$BATS_TEST_TMPDIR/other"
  git init -q -b main "$other"
  mkdir -p "$other/.claude" "$other/src"
  echo x > "$other/src/a.sh"
  HOME="$BATS_TEST_TMPDIR" hook "git -C '$other' commit -m a"
  [ "$status" -eq 0 ]
  [ ! -e "$other/ran" ] && [ ! -e ran ]
  # With a design in <other> the suite runs there.
  (
    cd "$other"
    write_atlas_json '{"test": "touch ran"}'
    git add .claude/atlas.json
    git commit -q -m atlas
    start_design csv implement
  )
  echo x > "$other/src/a.sh"
  ln -s "$other" "$BATS_TEST_TMPDIR/proyecto"
  forms=(
    "git -C '$other' commit -m a"
    "cd ~/proyecto && git commit -m a"
    "cd '$other' || exit 1; git commit -m a"
  )
  for f in "${forms[@]}"; do
    rm -f ran "$other/ran"
    HOME="$BATS_TEST_TMPDIR" hook "$f"
    [ "$status" -eq 0 ] || { echo "$f -> $status $output"; return 1; }
    [ -e "$other/ran" ] || { echo "did not run in other: $f"; return 1; }
    [ ! -e ran ] || { echo "ran in session: $f"; return 1; }
  done
  printf '%s\n' '{"test": "false"}' > "$other/.claude/atlas.json"
  hook "git -C '$other' commit -m a"
  [ "$status" -eq 2 ]
}

@test "cd to a repo without a design: exit 0, no trace" {
  design_with '{"test": "touch ran"}'
  change_src
  other="$BATS_TEST_TMPDIR/other"
  git init -q -b main "$other"
  hook "git -C '$other' commit -m a"
  [ "$status" -eq 0 ]
  [ ! -e ran ] && [ ! -e "$other/ran" ]
}

@test "commands that are not commits, or commit in text: no block, no trace" {
  design_with '{"test": "touch ran"}'
  change_src
  mkdir -p skills
  forms=(
    'cd "$x" && ls'
    'git -C "$x" log --grep commit --since "$(date +%F)"'
    'grep -rn "git commit" skills/'
  )
  for f in "${forms[@]}"; do
    hook "$f"
    [ "$status" -eq 0 ] || { echo "$f -> $status $output"; return 1; }
    [ ! -e ran ] || { echo "ran: $f"; return 1; }
  done
  hook 'echo git commit'
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "cd with a known folder after an unknown one: the known one counts" {
  design_with '{"test": "touch ran"}'
  change_src
  hook "cd \"\$x\"; cd '$REPO' && git commit -m a"
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "here-doc that writes a script is text; commit after it: the session's suite runs once" {
  design_with '{"test": "echo run >> ran"}'
  change_src
  hook $'cat > s.sh <<\'EOF\'\ncd "$dir"\ngit commit -m a\nEOF\ngit commit -m b'
  [ "$status" -eq 0 ]
  [ "$(wc -l < ran)" -eq 1 ]
  rm ran
  hook $'cat > s.sh <<\'EOF\'\ncd "$dir"\ngit commit -m a\nEOF\ncd "$x" && git commit -m b'
  assert_asks_for_folder "heredoc then cd"
}

@test "cat <<EOF | bash with a commit in the body: the suite runs" {
  design_with '{"test": "touch ran"}'
  change_src
  hook $'cat <<EOF | bash\ngit commit -m a\nEOF'
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "cd to another repo with timeout: its suite runs, not the session's; a subshell cd does not leave" {
  design_with '{"test": "touch ran"}'
  change_src
  other="$BATS_TEST_TMPDIR/other"
  git init -q -b main "$other"
  (
    cd "$other"
    write_atlas_json '{"test": "touch ran"}'
    git add .claude/atlas.json
    git commit -q -m atlas
    start_design csv implement
  )
  echo x > "$other/a.sh"
  hook "cd '$other' && timeout 60 git commit -m a"
  [ "$status" -eq 0 ]
  [ -e "$other/ran" ]
  [ ! -e ran ]
  rm "$other/ran"
  hook "(cd \"\$x\" && ls); git commit -m a"
  [ "$status" -eq 0 ]
  [ -e ran ]
  [ ! -e "$other/ran" ]
}

@test "commit message with quotes, parentheses, a backtick and cd inside: the session's suite runs" {
  design_with '{"test": "touch ran"}'
  change_src
  hook $'git commit -m "$(cat <<\'EOF\'\nscreen 15" it\'s (fine) `x`\ncd "$x"\nEOF\n)"'
  [ "$status" -eq 0 ]
  [ -e ran ]
}

@test "command that cannot be read: atlas project blocks and asks for a simpler one; elsewhere exit 0" {
  nine='git commit -m a'
  for _ in 1 2 3 4 5 6 7 8 9; do nine="bash -c '${nine//\'/\'\\\'\'}'"; done
  forms=('git commit -m "abierta' "$nine")
  change_src
  for f in "${forms[@]}"; do
    hook "$f"
    [ "$status" -eq 0 ] || { echo "no atlas.json: $f -> $status"; return 1; }
  done
  design_with '{"test": "touch ran"}'
  for f in "${forms[@]}"; do
    rm -f ran
    hook "$f"
    [ "$status" -eq 2 ] || { echo "$f -> $status $output"; return 1; }
    [ ! -e ran ]
    [[ "$output" == "atlas:"* && "$output" == *"simpler"* ]] || { echo "$output"; return 1; }
  done
}

