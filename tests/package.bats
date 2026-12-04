setup() {
  load helpers/common
  load helpers/text
}

chk() {
  run assert_agent "$1" "$2"
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "claude plugin validate passes with no errors" {
  command -v claude >/dev/null || skip "claude is not installed"
  cd "$PLUGIN_ROOT"
  run claude plugin validate .
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  ! grep -qi 'error' <<<"$output" || { echo "$output"; false; }
}

@test "exactly the seven skills, all manual" {
  run bash -c "ls -1 '$PLUGIN_ROOT/skills' | sort | paste -sd' '"
  [ "$output" = "close debug design init plan review understand" ]
  for s in init understand design plan review close debug; do
    run assert_skill "$s"
    [ "$status" -eq 0 ] || { echo "$output"; false; }
  done
}

@test "exactly the seven agents" {
  run bash -c "ls -1 '$PLUGIN_ROOT/agents' | sort | paste -sd' '"
  [ "$output" = "design-checker.md design-reviewer.md explorer.md implementer.md merger.md plan-checker.md reviewer.md" ]
}

@test "explorer frontmatter" {
  chk explorer $'model: sonnet\ntools: Read, Grep, Glob'
}

@test "design-checker frontmatter" {
  chk design-checker $'model: opus\neffort: high\ntools: Read, Grep, Glob'
}

@test "design-reviewer frontmatter" {
  chk design-reviewer $'model: opus\neffort: high\ntools: Read, Grep, Glob, Bash'
}

@test "plan-checker frontmatter" {
  chk plan-checker $'model: haiku\ntools: Read, Grep, Glob, Bash'
}

@test "implementer frontmatter" {
  chk implementer $'isolation: worktree\ndisallowedTools: Agent'
  assert_no_key implementer model
  assert_no_key implementer tools
}

@test "reviewer frontmatter" {
  chk reviewer $'model: opus\ntools: Read, Grep, Glob, Bash'
}

@test "merger frontmatter" {
  chk merger $'model: opus\ndisallowedTools: Agent'
  assert_no_key merger tools
}
