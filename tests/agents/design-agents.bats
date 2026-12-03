setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "explorer: sonnet, read-only tools" {
  run assert_agent explorer 'name: explorer
model: sonnet
tools: Read, Grep, Glob'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "design-checker: opus, high effort, read-only tools" {
  run assert_agent design-checker 'name: design-checker
model: opus
effort: high
tools: Read, Grep, Glob'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "design-reviewer: opus, high effort, read-only tools and Bash" {
  run assert_agent design-reviewer 'name: design-reviewer
model: opus
effort: high
tools: Read, Grep, Glob, Bash'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "design-reviewer: its tools cannot edit the design" {
  local fm tools t
  fm="$(_frontmatter "$PLUGIN_ROOT/agents/design-reviewer.md")"
  tools="$(grep -E '^tools[[:space:]]*:' <<<"$fm" || true)"
  [ -n "$tools" ] || { echo "design-reviewer: no tools line"; false; }
  for t in Edit Write NotebookEdit; do
    if grep -qw -- "$t" <<<"$tools"; then
      echo "design-reviewer: tools has $t: $tools"; false
    fi
  done
}

@test "design agents: each description mentions atlas" {
  local a fm
  for a in explorer design-checker design-reviewer; do
    fm="$(_frontmatter "$PLUGIN_ROOT/agents/$a.md")"
    grep -E '^description:' <<<"$fm" | grep -q 'atlas' \
      || { echo "$a: description does not mention atlas"; false; }
  done
}
