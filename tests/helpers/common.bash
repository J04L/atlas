# Shared helpers for bats tests. Use: load helpers/common

PLUGIN_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export PLUGIN_ROOT

# The suite gives the same inside a Claude session as outside it: without atlas's
# git wrapper in PATH and without its setting. with_control puts the wrapper back
# for the tests that need it.
if [ -f "$PLUGIN_ROOT/control/path.sh" ]; then
  . "$PLUGIN_ROOT/control/path.sh"
  PATH="$(atlas_path_without_control "$PATH")"
  export PATH
  atlas_remove_setting
  hash -r
fi

make_repo() {
  local base="${BATS_TEST_TMPDIR:?}"
  export GIT_CONFIG_GLOBAL="$base/gitconfig"
  export GIT_CONFIG_NOSYSTEM=1
  git config --file "$GIT_CONFIG_GLOBAL" user.name "Test"
  git config --file "$GIT_CONFIG_GLOBAL" user.email "test@example.com"
  git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main
  git init -q --bare "$base/origin.git"
  REPO="$base/repo"
  export REPO
  git init -q -b main "$REPO"
  cd "$REPO" || return 1
  git remote add origin "$base/origin.git"
  echo "# test" > README.md
  git add README.md
  git commit -q -m "initial"
  git push -q -u origin main
}

write_atlas_json() {
  mkdir -p .claude
  printf '%s\n' "$1" > .claude/atlas.json
}

start_design() {
  local topic="$1" phase="${2:-design}"
  mkdir -p ".atlas/$topic"
  printf '# Brief %s\n' "$topic" > ".atlas/$topic/BRIEF.md"
  printf 'phase: %s\n' "$phase" > ".atlas/$topic/_work.yaml"
  git add ".atlas/$topic/BRIEF.md" ".atlas/$topic/_work.yaml"
  git commit -q -m "Start design $topic"
}

# Prints a PATH where "$1" is not found: a temp dir with symlinks to every
# other executable found in the current PATH.
path_without() {
  local skip="$1" dir="${BATS_TEST_TMPDIR:?}/path_without_$1" d f name
  rm -rf "$dir"
  mkdir -p "$dir"
  local IFS=:
  for d in $PATH; do
    [ -d "$d" ] || continue
    for f in "$d"/*; do
      [ -f "$f" ] && [ -x "$f" ] || continue
      name="${f##*/}"
      [ "$name" = "$skip" ] && continue
      [ -e "$dir/$name" ] || ln -s "$f" "$dir/$name"
    done
  done
  printf '%s\n' "$dir"
}

fake_bin() {
  local name="$1" body="$2" dir="${BATS_TEST_TMPDIR:?}/fake_bin"
  mkdir -p "$dir"
  printf '#!/usr/bin/env bash\n%s\n' "$body" > "$dir/$name"
  chmod +x "$dir/$name"
  case ":$PATH:" in
    ":$dir:"*) ;;
    *) PATH="$dir:$PATH"; export PATH ;;
  esac
}

run_hook() {
  local script="$1" json="$2"
  run bash -c 'printf "%s" "$2" | bash "$1"' _ "$script" "$json"
}
