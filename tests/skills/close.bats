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

@test "close skill: the merge commit and the push of main carry the mark" {
  for s in 'ATLAS_TO_MAIN=1 git commit' 'ATLAS_TO_MAIN=1 git push origin <base>'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "close skill: says how to undo when the person says no" {
  for s in 'git merge --abort' 'git reset --keep origin/<base>'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "close skill: names the orders that skip the controls" {
  for s in '--no-verify' 'core.hooksPath' 'gh pr merge' '/usr/bin/git'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "close skill: no longer says what the old hooks did" {
  for s in 'the approval hook looks at the branch before anything runs' 'runs `atlas-test` on this commit'; do
    if grep -qF -- "$s" "$FILE"; then echo "still there: $s"; false; fi
  done
}
