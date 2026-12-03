setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "reviewer: opus with read-only tools and Bash" {
  run assert_agent reviewer 'name: reviewer
model: opus
tools: Read, Grep, Glob, Bash'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "reviewer: body names the plan, its review points and git diff" {
  body="$(_body "$PLUGIN_ROOT/agents/reviewer.md")"
  for s in 'Para la revisión' 'plan.md' 'git diff'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}
