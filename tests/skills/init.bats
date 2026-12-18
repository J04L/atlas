setup() {
  load ../helpers/common
  load ../helpers/text
}

@test "init: frontmatter and plugin paths" {
  run assert_skill init
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  fm="$(_frontmatter "$PLUGIN_ROOT/skills/init/SKILL.md")"
  grep -qx 'name: init' <<<"$fm" || { echo "no name: init"; false; }
  grep -qF 'Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*)' <<<"$fm" \
    || { echo "atlas-test not in allowed-tools"; false; }
}

@test "init: body names what it sets up and how it checks" {
  body="$(_body "$PLUGIN_ROOT/skills/init/SKILL.md")"
  for s in '${CLAUDE_PLUGIN_ROOT}/bin/atlas-test' 'worktree.baseRef' '"head"' \
    '.worktreeinclude' '.atlas/tmp/' '.claude/worktrees/' '`atlas` label' \
    '.claude/*' '!.claude/atlas.json' '!.claude/settings.json' \
    '"parallel": false' '"parallel": true' '"test": null' '"install": null' \
    '/atlas:debug' '/atlas:understand' 'Monitor' 'jq' 'gh auth status'; do
    grep -qF -- "$s" <<<"$body" || { echo "missing in body: $s"; false; }
  done
}

@test "init: checks git 2.31 and no longer says only designs in progress are blocked" {
  f="$PLUGIN_ROOT/skills/init/SKILL.md"
  grep -qF '2.31' "$f"
  grep -qF 'git --version' "$f"
  ! grep -qF 'while a design is in progress, they block commits' "$f"
}

@test "init: points to formats.md for the issue body, without listing its fields" {
  f="$PLUGIN_ROOT/skills/init/SKILL.md"
  grep -qF 'formats.md' "$f"
  for s in 'where it comes from' 'what it is' 'why not now' 'when it would make sense' \
    'Not now, because' 'Makes sense when' 'What:' 'From:' 'Questions:' '"What"' '"From"' '"Questions"'; do
    ! grep -qF -- "$s" "$f" || { echo "still has: $s"; false; }
  done
}
