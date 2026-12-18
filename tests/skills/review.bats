setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/review/SKILL.md"
}

@test "review skill: frontmatter and plugin paths" {
  assert_skill review
}

@test "review skill: name is review" {
  grep -qx 'name: review' <(awk 'NR>1 && $0=="---"{exit} NR>1{print}' "$FILE")
}

@test "review skill: names its scripts and the execution protocol with \${CLAUDE_PLUGIN_ROOT}" {
  for s in '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh' '${CLAUDE_PLUGIN_ROOT}/bin/atlas-test' \
    '${CLAUDE_PLUGIN_ROOT}/protocols/execute.md'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "review skill: carries its fixed markers and agents" {
  for s in 'atlas:reviewer' 'atlas:implementer' 'Arreglo N · ' 'Tarea N · ' 'phase: review' \
    'review: hecha' '/atlas:close' 'label `atlas`' '--label atlas' 'Para la revisión' '.atlas/tmp/'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "review skill: backlog format lives in formats.md, not repeated" {
  for s in 'formats.md' '--label atlas' 'label `atlas`'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
  for s in 'Ahora no, porque' 'Not now, because'; do
    ! grep -qF -- "$s" "$FILE" || { echo "still has: $s"; false; }
  done
}
