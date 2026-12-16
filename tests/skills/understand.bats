setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/understand/SKILL.md"
}

@test "understand skill: frontmatter and plugin paths" {
  run assert_skill understand
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  fm="$(_frontmatter "$FILE")"
  grep -qx 'name: understand' <<<"$fm" || { echo "no name: understand"; false; }
  grep -qF 'Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)' <<<"$fm" \
    || { echo "design.sh not in allowed-tools"; false; }
}

@test "understand skill: names its script, agent, phases and fixed markers" {
  body="$(_body "$FILE")"
  for s in '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new' \
    '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list' \
    '/atlas:init' 'atlas:explorer' 'phase: understand' \
    'git push -u origin atlas/' '/atlas:design' '/atlas:debug' \
    'Retoma #' 'AskUserQuestion' 'Monitor' '.atlas/tmp/' \
    '.claude/atlas.json' 'BRIEF.md' '_work.yaml' \
    '${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}

@test "understand skill: backlog issues carry the atlas label" {
  grep -qE -- '--label atlas|label `atlas`|`atlas` label' "$FILE"
}

@test "understand skill: never passes --allow-red to design.sh" {
  run grep -nE 'design\.sh new --allow-red' "$FILE"
  [ "$status" -eq 1 ] || { echo "$output"; false; }
}

@test "approval hook text: mentions ATLAS_TO_MAIN, not the old wording" {
  f="$PLUGIN_ROOT/skills/understand/SKILL.md"
  grep -qF 'ATLAS_TO_MAIN' "$f"
  ! grep -qF 'only asks about what goes to the main branch' "$f"
  ! grep -qF "the only thing atlas's approval hook asks about" "$f"
}
