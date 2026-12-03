setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/approval.sh"
  make_repo
  write_atlas_json '{"base":"main"}'
  git add .claude/atlas.json
  git commit -q -m "atlas config"
  git push -q origin main
  git switch -q -c atlas/x
  mkdir -p .atlas/x
  echo "# Brief x" > .atlas/x/BRIEF.md
  git add .atlas/x/BRIEF.md
  git commit -q -m "design x"
  git switch -q main
}

# bash_hook '<command>': runs the hook with a PreToolUse input for Bash.
bash_hook() {
  local json
  json="$(jq -nc --arg c "$1" --arg d "$REPO" \
    '{hook_event_name: "PreToolUse", tool_name: "Bash", cwd: $d, tool_input: {command: $c}}')"
  run_hook "$HOOK" "$json"
}

asks() {
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')" = "PreToolUse" ]
  [ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecision')" = "ask" ]
  [ -n "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty')" ]
}

silent() {
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# Merges atlas/x into main leaving the design out, as /atlas:close does.
merge_without_design() {
  git merge -q --no-ff --no-commit atlas/x
  git rm -r -q -f .atlas/x
  git commit -q -m m
}

@test "on main, merging a branch with .atlas/ asks" {
  bash_hook 'git merge --no-ff atlas/x'
  asks
}

@test "pushing to main commits that touch .atlas/ asks, also behind a merge that left it out" {
  merge_without_design
  bash_hook 'git push origin main'
  asks
  bash_hook 'git push'
  asks
  bash_hook 'ls && git push origin main'
  asks
  bash_hook 'git push origin HEAD:main'
  asks
  bash_hook 'git push origin +main:refs/heads/main'
  asks
}

@test "a push or merge through git -C into the atlas repo asks" {
  merge_without_design
  cd "$BATS_TEST_TMPDIR"
  json="$(jq -nc --arg d "$BATS_TEST_TMPDIR" '{tool_name: "Bash", cwd: $d, tool_input: {command: "git -C repo push origin main"}}')"
  run_hook "$HOOK" "$json"
  asks
}

@test "a push after cd into the atlas repo asks, from a folder without atlas" {
  merge_without_design
  mkdir "$BATS_TEST_TMPDIR/plain"
  json="$(jq -nc --arg d "$BATS_TEST_TMPDIR/plain" --arg c "cd '$REPO' && git push origin main" \
    '{tool_name: "Bash", cwd: $d, tool_input: {command: $c}}')"
  run_hook "$HOOK" "$json"
  asks
}

@test "pushing atlas/<topic> does not ask" {
  git switch -q atlas/x
  bash_hook 'git push -u origin atlas/x'
  silent
  bash_hook 'git push origin HEAD'
  silent
}

@test "merging a task branch or main into atlas/<topic> does not ask" {
  git switch -q atlas/x
  git branch worktree-agent-1
  bash_hook 'git merge worktree-agent-1'
  silent
  bash_hook 'git merge main'
  silent
}

@test "a command that changes branch before the merge asks" {
  git switch -q atlas/x
  bash_hook 'git switch main && git merge atlas/x'
  asks
  bash_hook 'git checkout main; git push origin main'
  asks
}

@test "a command it cannot read safely asks only if it mentions push or merge" {
  git switch -q atlas/x
  bash_hook '(git push origin atlas/x)'
  asks
  bash_hook '(git status)'
  silent
}

@test "on main, pushing a commit that only touches src/ does not ask" {
  mkdir src
  echo x > src/a.txt
  git add src/a.txt
  git commit -q -m "src"
  bash_hook 'git push origin main'
  silent
  bash_hook 'git push'
  silent
}

@test "on main, merging a branch without .atlas/ does not ask" {
  git switch -q -c feature
  echo y > b.txt
  git add b.txt
  git commit -q -m b
  git switch -q main
  bash_hook 'git merge feature'
  silent
}

@test "a repo without .claude/atlas.json never asks, with or without jq" {
  git rm -q .claude/atlas.json
  git commit -q -m "no atlas"
  git merge -q --no-ff atlas/x -m m
  bash_hook 'git push origin main'
  silent
  bash_hook 'git merge --no-ff atlas/x'
  silent
  run bash -c 'printf "%s" "$2" | PATH="$3" bash "$1"' _ "$HOOK" \
    "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git push origin main\"}}" "$(path_without jq)"
  silent
}

@test "without jq, in an atlas project, push or merge in the input asks and names jq" {
  nojq="$(path_without jq)"
  run bash -c 'printf "%s" "$2" | PATH="$3" bash "$1"' _ "$HOOK" \
    "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git push origin atlas/x\"}}" "$nojq"
  asks
  [[ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecisionReason')" == *jq* ]]
  run bash -c 'printf "%s" "$2" | PATH="$3" bash "$1"' _ "$HOOK" \
    "{\"cwd\":\"$REPO\",\"tool_input\":{\"command\":\"git status\"}}" "$nojq"
  silent
}
