setup() { load ../helpers/common; }

proto() { printf '%s\n' "$PLUGIN_ROOT/protocols/debugging.md"; }

@test "debugging: the protocol exists" {
  [ -f "$(proto)" ]
}

@test "debugging: every reference file it names exists" {
  [ -f "$(proto)" ]
  names="$(grep -oE 'debugging/[a-z0-9-]+\.md' "$(proto)" | sort -u)"
  [ -n "$names" ] || { echo "names no reference file"; false; }
  while read -r n; do
    [ -f "$PLUGIN_ROOT/protocols/$n" ] || { echo "missing: protocols/$n"; false; }
  done <<<"$names"
}

@test "debugging: names the three reference files" {
  [ -f "$(proto)" ]
  for n in trace-back waits polluting-test; do
    grep -qF "debugging/$n.md" "$(proto)" || { echo "not named: debugging/$n.md"; false; }
  done
}

@test "debugging: no file uses \${CLAUDE_PLUGIN_ROOT}" {
  [ -f "$(proto)" ]
  run grep -rlF '${CLAUDE_PLUGIN_ROOT}' "$(proto)" "$PLUGIN_ROOT/protocols/debugging"
  [ "$status" -eq 1 ] || { echo "$output"; false; }
}

@test "debugging: says when to come back with pregunta" {
  [ -f "$(proto)" ]
  grep -qF 'pregunta' "$(proto)"
}

@test "debugging: every see \"…\" below names a heading in the file" {
  [ -f "$(proto)" ]
  names="$(grep -oE 'see "[^"]+" below' "$(proto)" | sed -E 's/^see "(.*)" below$/\1/' | sort -u)"
  [ -n "$names" ] || return 0
  headings="$(sed -nE 's/^#+ +//p' "$(proto)")"
  while read -r n; do
    grep -qxF -- "$n" <<<"$headings" || { echo "no heading: $n"; false; }
  done <<<"$names"
}
