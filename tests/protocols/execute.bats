setup() {
  load ../helpers/common
  FILE="$PLUGIN_ROOT/protocols/execute.md"
}

@test "execute protocol: exists" {
  [ -f "$FILE" ]
}

@test "execute protocol: carries its fixed markers" {
  for s in 'phase: execute' 'Tarea N · ' 'worktree-agent-' 'git worktree unlock' \
    'run' 'Ya hechas' 'Para la revisión' 'atlas:design-checker' 'atlas:plan-checker' \
    '/atlas:review' '.atlas/tmp/' 'atlas-test' 'Monitor'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "execute protocol: states the cap of 3 tasks at once" {
  grep -qiE '(at most|no more than) (3|three) tasks? (at once|at a time|at the same time)' "$FILE"
}

@test "execute protocol: no \${CLAUDE_PLUGIN_ROOT}, which Read does not substitute" {
  run grep -nF 'CLAUDE_PLUGIN_ROOT' "$FILE"
  [ "$status" -eq 1 ] || { echo "$output"; false; }
}

@test "execute protocol: ATLAS_TO_MAIN and the bypasses that are not used" {
  for s in 'ATLAS_TO_MAIN' '--no-verify' 'core.hooksPath' 'gh pr merge' '/usr/bin/git'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
  ! grep -qF 'only asks about what goes to the main branch' "$FILE"
  ! grep -qF "the only thing atlas's approval hook asks about" "$FILE"
}
