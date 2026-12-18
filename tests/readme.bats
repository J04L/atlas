setup() { load helpers/common; }

@test "readme: /atlas:understand ends in BRIEF.md" {
  line="$(grep -F '`/atlas:understand`' "$PLUGIN_ROOT/README.md")"
  [ -n "$line" ] || { echo "no line for /atlas:understand"; false; }
  grep -qF 'BRIEF.md' <<<"$line" || { echo "$line"; false; }
}

@test "readme: requires git 2.31 and says to open a new session after install or update" {
  grep -qF 'git 2.31' "$PLUGIN_ROOT/README.md"
  grep -qF 'claude --resume' "$PLUGIN_ROOT/README.md"
  ! grep -qF '/reload-plugins' "$PLUGIN_ROOT/README.md"
}

@test "version: 0.3.0 in plugin.json, package.json and package-lock.json" {
  [ "$(jq -r .version "$PLUGIN_ROOT/.claude-plugin/plugin.json")" = "0.3.0" ]
  [ "$(jq -r .version "$PLUGIN_ROOT/package.json")" = "0.3.0" ]
  [ "$(jq -r .version "$PLUGIN_ROOT/package-lock.json")" = "0.3.0" ]
  [ "$(jq -r '.packages[""].version' "$PLUGIN_ROOT/package-lock.json")" = "0.3.0" ]
}

@test "readme: documents /atlas-backlog and /atlas-report, and when they work" {
  grep -qF '/atlas-backlog' "$PLUGIN_ROOT/README.md"
  grep -qF '/atlas-report' "$PLUGIN_ROOT/README.md"
  grep -qF 'only in the desktop app' "$PLUGIN_ROOT/README.md"
  grep -qF 'repeat the idea' "$PLUGIN_ROOT/README.md"
  grep -qF 'run at the end of its turn' "$PLUGIN_ROOT/README.md"
}

@test "readme: the /atlas-backlog row says you accept the issue before it is created" {
  line="$(grep -F '`/atlas-backlog` |' "$PLUGIN_ROOT/README.md")"
  [ -n "$line" ] || { echo "no line for /atlas-backlog"; false; }
  grep -qF 'accept it before it is created' <<<"$line" || { echo "$line"; false; }
}
