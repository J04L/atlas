setup() {
  load ../helpers/common
  BACKLOG="$PLUGIN_ROOT/protocols/atlas-backlog.md"
  REPORT="$PLUGIN_ROOT/protocols/atlas-report.md"
}

@test "atlas commands: both instruction files exist" {
  [ -f "$BACKLOG" ]
  [ -f "$REPORT" ]
}

@test "atlas commands: no \${CLAUDE_PLUGIN_ROOT}, which Read does not substitute" {
  run grep -nF 'CLAUDE_PLUGIN_ROOT' "$BACKLOG" "$REPORT"
  [ "$status" -eq 1 ] || { echo "$output"; false; }
}

@test "atlas commands: both carry the shared markers" {
  for f in "$BACKLOG" "$REPORT"; do
    for s in 'gh issue create' '--body-file -' "<<'EOF'" 'atlas:explorer' 'AskUserQuestion' \
      'Crear y archivar esta sesión' 'Solo crear' 'No crear todavía, falta algo' 'Descartar' \
      'mcp__ccd_session_mgmt__detach_session' 'gh auth login' 'formats.md' 'Questions'; do
      grep -qF -- "$s" "$f" || { echo "missing in $f: $s"; false; }
    done
  done
}

@test "atlas commands: the backlog checks atlas.json and points to /atlas:init" {
  for s in '.claude/atlas.json' '/atlas:init'; do
    grep -qF -- "$s" "$BACKLOG" || { echo "missing: $s"; false; }
  done
}

@test "atlas commands: the report takes repository and version from plugin.json" {
  for s in '--repo' 'plugin.json' 'repository' 'version'; do
    grep -qF -- "$s" "$REPORT" || { echo "missing: $s"; false; }
  done
}

@test "atlas commands: the issue is written as a normal message before the question, and archiving is not retried" {
  for f in "$BACKLOG" "$REPORT"; do
    for s in 'as a normal message' 'not only inside the question' 'do not call it again' 'sidebar'; do
      grep -qF -- "$s" "$f" || { echo "missing in $f: $s"; false; }
    done
  done
}
