setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/close/SKILL.md"
}

@test "close skill: frontmatter and plugin paths" {
  assert_skill close
}

@test "close skill: name is close" {
  grep -qx 'name: close' <(awk 'NR>1 && $0=="---"{exit} NR>1{print}' "$FILE")
}

@test "close skill: names its scripts with \${CLAUDE_PLUGIN_ROOT}" {
  for s in '${CLAUDE_PLUGIN_ROOT}/bin/atlas-test' '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "close skill: carries its fixed markers and commands" {
  for s in 'git merge --no-ff --no-commit' 'git rm -r -f .atlas/' 'Closes #' 'atlas:merger' \
    'phase: close' 'review: hecha' '.atlas/tmp/' 'worktree-agent-' 'Tarea N · ' 'git fetch' \
    'origin/<base>' 'Monitor' 'squash' '"close"' 'gh pr'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "close skill: says what to do with each state of the merger" {
  for s in 'hecha con dudas' 'bloqueada' 'git merge --abort'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}
