setup() { load helpers/common; }

@test "no shouting words in skills, agents or protocols" {
  dirs=()
  for d in skills agents protocols; do
    if [ -d "$PLUGIN_ROOT/$d" ]; then dirs+=("$PLUGIN_ROOT/$d"); fi
  done
  if [ "${#dirs[@]}" -eq 0 ]; then skip "nothing to check yet"; fi
  run grep -rnwE --include='*.md' 'MUST|IMPORTANT|NEVER|CRITICAL' "${dirs[@]}"
  [ "$status" -eq 1 ]
}
