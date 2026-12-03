setup() {
  load helpers/common
  CRIT="$PLUGIN_ROOT/bin/atlas-criteria"
  FIX="$PLUGIN_ROOT/tests/fixtures/criteria"
}

@test "lists items of closed parts, skipping removed ones and drafts" {
  run "$CRIT" "$FIX"
  [ "$status" -eq 0 ]
  expected="00 c1: Given a, when b, then c.
00 i1: \`file\`: says this.
01 c10: Given x, when y, then z.
  No debe: do the wrong thing."
  [ "$output" = "$expected" ]
}

@test "defaults to the current folder" {
  cd "$FIX"
  run "$CRIT"
  [ "$status" -eq 0 ]
  [[ "$output" == "00 c1:"* ]]
}

@test "items inside code fences are not listed" {
  d="$BATS_TEST_TMPDIR/d"; mkdir -p "$d"
  printf 'parts:\n  03-x:\n    status: closed\n' > "$d/_work.yaml"
  printf '# X\n\n```\n- c1. Dado <situación>, cuando, entonces.\n```\n\n- c2. Real.\n' > "$d/03-x.md"
  run "$CRIT" "$d"
  [ "$status" -eq 0 ]
  [ "$output" = "03 c2: Real." ]
}

@test "numbers are printed exactly (c1 vs c10)" {
  d="$BATS_TEST_TMPDIR/d"; mkdir -p "$d"
  printf 'parts:\n  07-x:\n    status: closed\n' > "$d/_work.yaml"
  printf -- '- c1. One.\n- c10. Ten.\n' > "$d/07-x.md"
  run "$CRIT" "$d"
  [ "$output" = "07 c1: One.
07 c10: Ten." ]
}

@test "no _work.yaml exits 1" {
  run "$CRIT" "$BATS_TEST_TMPDIR"
  [ "$status" -eq 1 ]
  [[ "$output" == *"_work.yaml"* ]]
}
