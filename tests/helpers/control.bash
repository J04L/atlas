# Helpers for the tests of control/ (the git wrapper and its hooks).
# Use: load helpers/common; load helpers/control

# Puts a wrapper folder first in PATH: the plugin's, or the one of the control
# folder given (a copy that the test can change). Call it after
# `path_without <tool>`, which builds its folder from the PATH of that moment
# and would take the wrapper for the only git there is.
with_control() {
  local bin="${1:-$PLUGIN_ROOT/control}/bin"
  # Without the wrapper the test would pass with plain git and prove nothing.
  [ -x "$bin/git" ] || { echo "with_control: no wrapper in $bin" >&2; return 1; }
  PATH="$bin:$PATH"
  export PATH
  hash -r
}

# Like make_repo, for a project that uses atlas.
make_atlas_repo() {
  make_repo || return 1
  write_atlas_json '{"base":"main"}'
  git add .claude/atlas.json
  git commit -q -m "atlas"
  git push -q origin main
}

# Creates atlas/<topic> with its design folder and a change in the code, all in
# one commit, and leaves you on it.
design_branch() {
  local topic="$1"
  git checkout -q -b "atlas/$topic"
  mkdir -p ".atlas/$topic"
  printf '# Brief %s\n' "$topic" > ".atlas/$topic/BRIEF.md"
  printf 'change of %s\n' "$topic" >> src.txt
  git add ".atlas/$topic/BRIEF.md" src.txt
  git commit -q -m "Design $topic"
}

# Prints the commit a branch has in the remote; non-zero if it is not there.
remote_head() {
  git --git-dir="${BATS_TEST_TMPDIR:?}/origin.git" rev-parse --verify -q "refs/heads/$1"
}
