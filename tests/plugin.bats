setup() { load helpers/common; }

@test "plugin.json has name and engines" {
  run jq -r '.name, .engines["claude-code"]' "$PLUGIN_ROOT/.claude-plugin/plugin.json"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "atlas" ]
  [ "${lines[1]}" = ">=2.1.330" ]
}

@test "marketplace.json has one plugin atlas with source ./" {
  f="$PLUGIN_ROOT/.claude-plugin/marketplace.json"
  [ "$(jq -r .name "$f")" = "atlas" ]
  [ "$(jq '.plugins | length' "$f")" = "1" ]
  [ "$(jq -r '.plugins[0].name' "$f")" = "atlas" ]
  [ "$(jq -r '.plugins[0].source' "$f")" = "./" ]
}

@test "marketplace.json has a one-line description" {
  d="$(jq -r '.description // empty' "$PLUGIN_ROOT/.claude-plugin/marketplace.json")"
  [ -n "$d" ]
  [ "$(wc -l <<<"$d")" -eq 1 ]
}

@test "repo root has no settings.json and no commands folder" {
  [ ! -e "$PLUGIN_ROOT/settings.json" ]
  [ ! -e "$PLUGIN_ROOT/commands" ]
}
