# Text assertions for skills and agents. Use: load helpers/text

_frontmatter() {
  awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} NR>1{print}' "$1"
}

_body() {
  awk 'NR==1 && $0=="---"{f=1;next} f&&$0=="---"{f=0;next} !f{print}' "$1"
}

assert_skill() {
  local name="$1" file="$PLUGIN_ROOT/skills/$1/SKILL.md" fm body p names bare
  [ -f "$file" ] || { echo "missing $file"; return 1; }
  fm="$(_frontmatter "$file")"
  body="$(_body "$file")"
  grep -q '^description:' <<<"$fm" || { echo "$name: no description"; return 1; }
  grep -qE '^disable-model-invocation:[[:space:]]*true[[:space:]]*$' <<<"$fm" \
    || { echo "$name: no disable-model-invocation: true"; return 1; }
  if grep -qE '\$CLAUDE_PLUGIN_ROOT' "$file"; then
    echo "$name: \$CLAUDE_PLUGIN_ROOT without braces"; return 1
  fi
  # Every plugin script named must carry the ${CLAUDE_PLUGIN_ROOT}/ prefix,
  # and the same pattern must appear in the body and in allowed-tools.
  bare="$(grep -oE '(^|[^/A-Za-z0-9_}.-])(scripts|bin)/[A-Za-z0-9_./-]+' "$file" || true)"
  if [ -n "$bare" ]; then
    echo "$name: script named without \${CLAUDE_PLUGIN_ROOT}/: $bare"; return 1
  fi
  names="$(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/(scripts|bin)/[A-Za-z0-9_./-]+' <<<"$body" | sort -u || true)"
  for p in $names; do
    grep -qF -- "$p" <<<"$fm" || { echo "$name: $p not in allowed-tools"; return 1; }
  done
  names="$(grep -oE '\$\{CLAUDE_PLUGIN_ROOT\}/(scripts|bin)/[A-Za-z0-9_./-]+' <<<"$fm" | sort -u || true)"
  for p in $names; do
    grep -qF -- "$p" <<<"$body" || { echo "$name: $p in allowed-tools but not in body"; return 1; }
  done
}

assert_agent() {
  local name="$1" expected="$2" file="$PLUGIN_ROOT/agents/$1.md" fm line k
  [ -f "$file" ] || { echo "missing $file"; return 1; }
  fm="$(_frontmatter "$file")"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    grep -qxF -- "$line" <<<"$fm" || { echo "$name: missing frontmatter line: $line"; return 1; }
  done <<<"$expected"
  for k in hooks permissionMode mcpServers skills; do
    assert_no_key "$name" "$k" || return 1
  done
}

assert_no_key() {
  local file="$PLUGIN_ROOT/agents/$1.md" fm
  [ -f "$file" ] || { echo "missing $file"; return 1; }
  fm="$(_frontmatter "$file")"
  if grep -qE "^$2[[:space:]]*:" <<<"$fm"; then
    echo "$1: has forbidden key $2"; return 1
  fi
}
