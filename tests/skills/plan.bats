setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/plan/SKILL.md"
}

@test "plan skill: frontmatter and plugin paths" {
  assert_skill plan
}

@test "plan skill: name is plan" {
  grep -qx 'name: plan' <(awk 'NR>1 && $0=="---"{exit} NR>1{print}' "$FILE")
}

@test "plan skill: names its scripts and the execution protocol with \${CLAUDE_PLUGIN_ROOT}" {
  for s in '${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria' '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh' \
    '${CLAUDE_PLUGIN_ROOT}/protocols/execute.md'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "plan skill: carries its fixed markers and tools" {
  for s in 'EnterPlanMode' 'ExitPlanMode' 'atlas:plan-checker' 'atlas:explorer' 'atlas:implementer' \
    'Ya cubiertos' 'Para la revisión' 'Ya hechas' 'design_review' 'phase: plan' 'phase: execute' \
    'Cubre' 'Quién' 'Modelo' 'Depende de' 'Produce' 'En paralelo con' 'Ficheros' 'Qué hace' \
    'Tests' 'Hecha cuando' '"parallel": false' '"test": null' '.atlas/tmp/' 'Tarea N · '; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}
