setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/design/SKILL.md"
  FORMATS="$PLUGIN_ROOT/skills/design/formats.md"
}

@test "design skill: frontmatter and plugin paths" {
  assert_skill design
  awk 'NR>1 && $0=="---"{exit} NR>1{print}' "$FILE" | grep -qx 'name: design'
}

@test "design skill: names its agents and fixed markers" {
  for s in 'atlas:explorer' 'atlas:design-checker' 'atlas:design-reviewer' \
    'design_review' 'reopened' 'phase: design' '/atlas:plan' '.atlas/tmp/' \
    'pending' 'in_progress' 'draft' 'closed' 'atlas/<topic>'; do
    grep -qF -- "$s" "$FILE" || { echo "missing: $s"; false; }
  done
}

@test "design skill: backlog issues carry the atlas label" {
  grep -qE -- '--label atlas|label `atlas`|`atlas` label' "$FILE"
}

@test "design skill: points to its formats file with the plugin root" {
  grep -qF '${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md' "$FILE"
  [ -f "$FORMATS" ]
}

@test "design formats: fixed item markers and brief sections" {
  for s in '- c1.' '- i1.' '(quitado' 'Cómo se reproduce' 'Causa' \
    'design_review: hecha' 'status:' 'reason:' 'phase: design'; do
    grep -qF -- "$s" "$FORMATS" || { echo "missing: $s"; false; }
  done
}

@test "design formats: no \${CLAUDE_PLUGIN_ROOT}, which Read does not substitute" {
  run grep -nF 'CLAUDE_PLUGIN_ROOT' "$FORMATS"
  [ "$status" -eq 1 ] || { echo "$output"; false; }
}

@test "approval hook text: mentions ATLAS_TO_MAIN, not the old wording" {
  f="$PLUGIN_ROOT/skills/design/SKILL.md"
  grep -qF 'ATLAS_TO_MAIN' "$f"
  ! grep -qF 'only asks about what goes to the main branch' "$f"
  ! grep -qF "the only thing atlas's approval hook asks about" "$f"
}

@test "design formats: the backlog issue defines its five fields" {
  for s in 'What' 'From' 'Not now, because' 'Makes sense when' 'Questions'; do
    grep -qF -- "$s" "$FORMATS" || { echo "missing: $s"; false; }
  done
}

@test "design skill: points to formats.md for the issue body, without listing its fields" {
  grep -qF 'formats.md' "$FILE"
  for s in 'where it comes from' 'what it is' 'why not now' 'when it would make sense' \
    'Not now, because' 'Makes sense when' 'What:' 'From:' 'Questions:' '"What"' '"From"' '"Questions"'; do
    ! grep -qF -- "$s" "$FILE" || { echo "still has: $s"; false; }
  done
}
