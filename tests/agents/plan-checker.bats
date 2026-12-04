setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "plan-checker: haiku with read-only tools and Bash" {
  run assert_agent plan-checker 'name: plan-checker
model: haiku
tools: Read, Grep, Glob, Bash'
  [ "$status" -eq 0 ] || { echo "$output"; false; }
}

@test "plan-checker: description says it belongs to atlas" {
  desc="$(_frontmatter "$PLUGIN_ROOT/agents/plan-checker.md" | grep '^description:')"
  grep -qF 'atlas' <<<"$desc" || { echo "description does not mention atlas: $desc"; false; }
}

@test "plan-checker: body names atlas-criteria and the plan sections it reads" {
  body="$(_body "$PLUGIN_ROOT/agents/plan-checker.md")"
  for s in 'atlas-criteria' 'Cubre' 'Ya cubiertos' 'Para la revisión'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}
