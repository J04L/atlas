setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/git-control.sh"
  BIN="$PLUGIN_ROOT/control/bin"
  ENVF="$BATS_TEST_TMPDIR/env1"
  export CLAUDE_ENV_FILE="$ENVF"
  : > "$ENVF"
}

# fire [hook] [file]: runs the hook on a file
fire() {
  CLAUDE_ENV_FILE="${2:-$ENVF}" run "${1:-$HOOK}" < /dev/null
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# loaded <shell> <initial PATH> <files...>: prints PATH after loading the files
loaded() {
  local sh="$1" p="$2"; shift 2
  local flag=-c; [ "$sh" = zsh ] && flag="-f -c"
  PATH="$p" "$sh" $flag 'for f in "$@"; do . "$f"; done; printf "%s" "$PATH"' "$sh" "$@"
}

shells() { echo bash; command -v zsh >/dev/null && echo zsh; true; }

@test "a project with atlas.json, without it, with no repo, without jq" {
  make_repo
  write_atlas_json '{"base":"main"}'
  fire; [ "$(loaded bash /usr/bin:/bin "$ENVF")" = "$BIN:/usr/bin:/bin" ]
  rm -rf .claude; : > "$ENVF"
  fire; [ "$(loaded bash /usr/bin:/bin "$ENVF")" = "$BIN:/usr/bin:/bin" ]
  cd "$BATS_TEST_TMPDIR"; mkdir norepo; cd norepo; : > "$ENVF"
  fire; [ "$(loaded bash /usr/bin:/bin "$ENVF")" = "$BIN:/usr/bin:/bin" ]
  : > "$ENVF"
  PATH="$(path_without jq)" fire
  [ "$(loaded bash /usr/bin:/bin "$ENVF")" = "$BIN:/usr/bin:/bin" ]
}

@test "twice on one file, and two files: once and first, in every shell" {
  second="$BATS_TEST_TMPDIR/env2"; : > "$second"
  fire; fire
  fire "$HOOK" "$second"
  for sh in $(shells); do
    [ "$(loaded $sh /usr/bin:/bin "$ENVF")" = "$BIN:/usr/bin:/bin" ]
    [ "$(loaded $sh /usr/bin:/bin "$ENVF" "$second")" = "$BIN:/usr/bin:/bin" ]
    [ "$(loaded $sh /usr/bin:/bin "$second" "$ENVF")" = "$BIN:/usr/bin:/bin" ]
    [ "$(loaded $sh "$BIN:/usr/bin:$BIN:/bin:$BIN" "$ENVF")" = "$BIN:/usr/bin:/bin" ]
    [ "$(loaded $sh "$BIN:$BIN:/usr/bin" "$ENVF")" = "$BIN:/usr/bin" ]
  done
}

@test "empty PATH entries stay, and an empty PATH gets no empty entry" {
  fire
  [ "$(loaded bash "/usr/bin::/bin" "$ENVF")" = "$BIN:/usr/bin::/bin" ]
  [ "$(loaded "$(command -v bash)" "" "$ENVF")" = "$BIN" ]
}

@test "another version's wrapper: this one goes first, and git is a wrapper" {
  old="$BATS_TEST_TMPDIR/old"
  mkdir "$old"; cp -r "$PLUGIN_ROOT/control" "$old/control"
  fire
  for sh in $(shells); do
    [ "$(loaded $sh "$old/control/bin:/usr/bin:/bin" "$ENVF")" = "$BIN:$old/control/bin:/usr/bin:/bin" ]
  done
  # an old file (its line puts its own folder first) loaded after this one
  oldf="$BATS_TEST_TMPDIR/oldenv"
  printf '%s\n' "PATH='$old/control/bin'\${PATH:+:\$PATH}" > "$oldf"
  p="$(loaded bash /usr/bin:/bin "$ENVF" "$oldf")"
  [ "$p" = "$old/control/bin:$BIN:/usr/bin:/bin" ]
  PATH="$p" run bash -c 'command -v git'
  [ "$output" = "$old/control/bin/git" ]
  [ -f "$old/control/hook.sh" ]
  PATH="$p" run git --version
  [ "$status" -eq 0 ]
  [[ "$output" == "git version"* ]]
}

@test "a plugin path with a space and with a single quote" {
  for name in "a b" "it's" "x'\$y \"z\" [a]*"; do
    root="$BATS_TEST_TMPDIR/$name"
    mkdir -p "$root/scripts/hooks" "$root/control/bin"
    cp "$PLUGIN_ROOT/scripts/hooks/git-control.sh" "$PLUGIN_ROOT/scripts/hooks/lib.sh" "$root/scripts/hooks/"
    : > "$ENVF"
    fire "$root/scripts/hooks/git-control.sh"
    fire "$root/scripts/hooks/git-control.sh"
    for sh in $(shells); do
      [ "$(loaded $sh "/usr/bin:$root/control/bin:/bin" "$ENVF")" = "$root/control/bin:/usr/bin:/bin" ]
    done
  done
}

@test "another hook's lines stay" {
  printf '%s\n' "export OTHER=1" > "$ENVF"
  fire
  [ "$(head -1 "$ENVF")" = "export OTHER=1" ]
  [ "$(wc -l < "$ENVF")" -eq 2 ]
}

@test "loading it under set -eu: no error, no output, no new variable" {
  fire
  before="$(bash -c 'set -eu; PATH=/usr/bin:/bin; compgen -v; compgen -A function' | sort)"
  run bash -c 'set -eu; PATH=/usr/bin:/bin; . "$1"; compgen -v; compgen -A function' x "$ENVF"
  [ "$status" -eq 0 ]
  after="$(printf '%s\n' "$output" | sort)"
  [ "$before" = "$after" ]
  run bash -c 'set -eu; PATH=/usr/bin:/bin; . "$1" 2>&1' x "$ENVF"
  [ "$status" -eq 0 ]; [ -z "$output" ]
  if command -v zsh >/dev/null; then
    run zsh -f -c 'set -eu; PATH=/usr/bin:/bin; . "$1" 2>&1; print -r -- $PATH' x "$ENVF"
    [ "$status" -eq 0 ]; [ "$output" = "$BIN:/usr/bin:/bin" ]
  fi
}

@test "if the plugin folder is gone, commands still work" {
  root="$BATS_TEST_TMPDIR/gone"
  mkdir -p "$root/scripts/hooks" "$root/control/bin"
  cp "$PLUGIN_ROOT/scripts/hooks/git-control.sh" "$PLUGIN_ROOT/scripts/hooks/lib.sh" "$root/scripts/hooks/"
  fire "$root/scripts/hooks/git-control.sh"
  rm -rf "$root"
  run bash -c 'PATH=/usr/bin:/bin; . "$1"; git --version' x "$ENVF"
  [ "$status" -eq 0 ]
}

@test "without CLAUDE_ENV_FILE: nothing, exit 0, no output" {
  unset CLAUDE_ENV_FILE
  run "$HOOK" < /dev/null
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -s "$ENVF" ]
}

@test "an unwritable file: exit 0, no output" {
  CLAUDE_ENV_FILE="$BATS_TEST_TMPDIR/nodir/x" run "$HOOK" < /dev/null
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}
