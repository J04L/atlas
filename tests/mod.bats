load helpers/common

# The mod's tests (hooks/*.test.ts) run under `claude plugin test`. Without claude
# they fail instead of being skipped: they test the most delicate part of atlas.
mod_tests() {
  command -v claude >/dev/null || { echo "claude is not installed: the mod's tests need it"; return 1; }
  claude plugin test "$PLUGIN_ROOT"
}

@test "the mod's tests pass under claude plugin test" {
  run mod_tests
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  grep -qE '^ *[1-9][0-9]* pass' <<<"$output" || { echo "$output"; false; }
  grep -qE '^ *0 fail' <<<"$output" || { echo "$output"; false; }
}

@test "without claude in PATH it fails and says why" {
  PATH="$(path_without claude)"
  run mod_tests
  [ "$status" -eq 1 ]
  [ "$output" = "claude is not installed: the mod's tests need it" ]
}
