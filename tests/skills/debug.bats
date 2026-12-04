setup() {
  load ../helpers/common
  load ../helpers/text
  FILE="$PLUGIN_ROOT/skills/debug/SKILL.md"
}

@test "debug skill: frontmatter and plugin paths" {
  run assert_skill debug
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  fm="$(_frontmatter "$FILE")"
  grep -qx 'name: debug' <<<"$fm" || { echo "no name: debug"; false; }
  for p in 'Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)' \
    'Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*)'; do
    grep -qF -- "$p" <<<"$fm" || { echo "not in allowed-tools: $p"; false; }
  done
}

@test "debug skill: names its scripts, agent, phases and fixed markers" {
  body="$(_body "$FILE")"
  for s in '${CLAUDE_PLUGIN_ROOT}/bin/atlas-test' \
    '${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new' \
    '--allow-red' 'phase: understand' '/atlas:init' '/atlas:design' \
    '.atlas/tmp/' 'atlas:explorer' 'Monitor' \
    'git push -u origin atlas/' '.claude/atlas.json' \
    'BRIEF.md' '_work.yaml' 'Cómo se reproduce' 'Causa' \
    '${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}

@test "debug skill: backlog issues carry the atlas label" {
  grep -qE -- '--label atlas|label `atlas`|`atlas` label' "$FILE"
}

@test "debug skill: covers the kinds of failure, flaky tests and the environment" {
  body="$(_body "$FILE")"
  for s in 'environment' 'flaky' 'shared resource' 'without a branch'; do
    grep -qiF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}
