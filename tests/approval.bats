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


# nojq_hook '<command>': same input, but with a PATH that has no jq.
nojq_hook() {
  local json
  json="$(jq -nc --arg c "$1" --arg d "$REPO" \
    '{hook_event_name: "PreToolUse", tool_name: "Bash", cwd: $d, tool_input: {command: $c}}')"
  run bash -c 'printf "%s" "$2" | PATH="$3" bash "$1"' _ "$HOOK" "$json" "$(path_without jq)"
}

takes_feature_to_main() {
  asks
  [[ "$(printf '%s' "$output" | jq -r '.hookSpecificOutput.permissionDecisionReason')" == *"feature into the main branch"* ]]
}

@test "with the mark ATLAS_TO_MAIN it asks and says it takes a feature to main" {
  bash_hook 'ATLAS_TO_MAIN=1 git push origin main'
  takes_feature_to_main
  bash_hook 'export ATLAS_TO_MAIN=1; git push'
  takes_feature_to_main
  bash_hook 'ATLAS_TO_MAIN="1" git commit -m x'
  takes_feature_to_main
  bash_hook $'cat <<\'EOF\'\nbody\nEOF\nATLAS_TO_MAIN=1 git commit'
  takes_feature_to_main
}

@test "without jq, with the mark it asks and prints valid JSON" {
  local c
  for c in 'ATLAS_TO_MAIN=1 git push origin main' 'export ATLAS_TO_MAIN=1; git push' \
    'ATLAS_TO_MAIN="1" git commit -m x' $'cat <<\'EOF\'\nbody "q" \\ x\nEOF\nATLAS_TO_MAIN=1 git commit'; do
    nojq_hook "$c"
    takes_feature_to_main
  done
}

@test "without the mark it never asks, with or without jq, on main or atlas/x" {
  local c
  local -a cmds=(
    'git push origin main'
    'git merge atlas/x'
    '(git push origin atlas/x)'
    'git switch main && git merge atlas/x'
    'git checkout -- f && git push'
    $'cat <<\'EOF\'\nsalida de emergencia\nEOF'
    $'git commit -m "$(cat <<\'EOF\'\nsalida de emergencia, merge y push\nEOF\n)" && git push'
    'echo $(date)'
  )
  for c in "${cmds[@]}"; do
    git switch -q main
    bash_hook "$c"
    silent
    nojq_hook "$c"
    silent
    git switch -q atlas/x
    bash_hook "$c"
    silent
    nojq_hook "$c"
    silent
  done
}
