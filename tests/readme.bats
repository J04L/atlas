setup() { load helpers/common; }

@test "readme: /atlas:understand ends in BRIEF.md" {
  line="$(grep -F '`/atlas:understand`' "$PLUGIN_ROOT/README.md")"
  [ -n "$line" ] || { echo "no line for /atlas:understand"; false; }
  grep -qF 'BRIEF.md' <<<"$line" || { echo "$line"; false; }
}
