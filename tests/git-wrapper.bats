bats_require_minimum_version 1.5.0

setup() {
  load helpers/common
  load helpers/control
  # The session that runs these tests may already have a wrapper in PATH.
  if [ -f "$PLUGIN_ROOT/control/path.sh" ]; then
    . "$PLUGIN_ROOT/control/path.sh"
    PATH="$(atlas_path_without_control "$PATH")"
  fi
  unset GIT_CONFIG_COUNT ATLAS_PROJECT_HOOKS ATLAS_PROJECT_ROOT
  CONTROL="$PLUGIN_ROOT/control"
  LOG="$BATS_TEST_TMPDIR/log"
  export LOG
  : > "$LOG"
}

# A copy of control/ that the test can damage or give checks to.
copy_control() {
  COPY="$BATS_TEST_TMPDIR/${1:-plugin}/control"
  mkdir -p "${COPY%/*}"
  cp -R "$CONTROL" "$COPY"
  rm -rf "$COPY/checks"
  mkdir "$COPY/checks"
}

# own_hook <folder> <name> <body>
own_hook() {
  mkdir -p "$1"
  printf '#!/bin/sh\n%s\n' "$3" > "$1/$2"
  chmod +x "$1/$2"
}

# Names, contents and permissions of a hooks folder.
snapshot() {
  (cd "$1" && for f in * .[!.]*; do
    [ -e "$f" ] || continue
    if [ -x "$f" ]; then printf 'x '; else printf -- '- '; fi
    cksum "$f"
  done)
}

# --- a hook of the project runs the same with and without the wrapper --------

# Everything a hook can notice: which file runs, where, with what arguments,
# input and git variables.
RECORD='{
  echo "hook $(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
  echo "cwd $(pwd)"
  for a in "$@"; do echo "arg <$a>"; done
  sed "s/^/in /"
  env | grep -E "^(GIT|ATLAS)_" | sort
} >> "$LOG"'

orders() {
  cd "$REPO"
  echo 1 > a.txt; git add a.txt
  git commit -q -m one; git push -q origin main
  git checkout -q -b other; git checkout -q main
  mkdir -p sub/deep; cd sub/deep
  echo 2 > b.txt; git add b.txt
  git commit -q -m two; git push -q origin main; git checkout -q other; git checkout -q main
  cd "$BATS_TEST_TMPDIR"
  git -C "$REPO" commit -q --allow-empty -m three
  git -C "$REPO" push -q origin main main:copy
  git -C repo worktree add -q ../wt -b side
  cd wt
  echo 3 > c.txt; git add c.txt
  git commit -q -m four; git push -q origin side
  git checkout -q -b side2
}

# same_as_plain <hooks folder>: runs the orders twice on the same start, at the
# same paths, and compares what the hooks saw.
same_as_plain() {
  local name base="$BATS_TEST_TMPDIR"
  for name in pre-commit commit-msg pre-push post-checkout reference-transaction; do
    own_hook "$1" "$name" "$RECORD"
  done
  if [ "$1" = .husky/_ ]; then
    # Without the hooks, so that this commit stays out of the log.
    git add .husky; git -c core.hooksPath=/dev/null commit -q -m husky
  fi
  export GIT_AUTHOR_DATE="2026-01-01T00:00:00Z" GIT_COMMITTER_DATE="2026-01-01T00:00:00Z"
  mkdir "$base/start"
  cp -a "$REPO" "$base/origin.git" "$base/start"

  : > "$LOG"
  (set -e; orders) < /dev/null
  mv "$LOG" "$base/plain.log"
  for name in pre-commit commit-msg pre-push post-checkout reference-transaction; do
    [ "$(grep -c "^hook .*/$name\$" "$base/plain.log")" -ge 4 ]
  done
  grep -q '^in refs/heads/main .* refs/heads/copy ' "$base/plain.log"

  cd "$base"
  rm -rf "$REPO" origin.git wt
  cp -a start/repo start/origin.git .
  with_control
  : > "$LOG"
  (set -e; orders) < /dev/null
  diff "$base/plain.log" "$LOG"
}

@test "own hooks in .git/hooks get the same as without the wrapper" {
  make_atlas_repo
  same_as_plain "$REPO/.git/hooks"
}

@test "own hooks in a relative core.hooksPath get the same as without the wrapper" {
  make_atlas_repo
  git config core.hooksPath .husky/_
  same_as_plain .husky/_
}

@test "own hooks in an absolute core.hooksPath get the same as without the wrapper" {
  make_atlas_repo
  git config core.hooksPath "$BATS_TEST_TMPDIR/shared hooks"
  same_as_plain "$BATS_TEST_TMPDIR/shared hooks"
}

# husky leaves .husky/_ out of git, so a new worktree does not have it.
@test "git worktree add runs the post-checkout of an untracked .husky/_" {
  make_atlas_repo
  git config core.hooksPath .husky/_
  own_hook .husky/_ post-checkout "$RECORD"
  echo '*' > .husky/_/.gitignore
  mkdir sub
  # From the root and from a subfolder, always at the same path.
  added() {
    : > "$LOG"
    git worktree add -q "$BATS_TEST_TMPDIR/wt" -b side
    git worktree remove "$BATS_TEST_TMPDIR/wt"
    git branch -q -D side
    cd sub
    git worktree add -q ../../wt -b side
    cd ..
    git worktree remove "$BATS_TEST_TMPDIR/wt"
    git branch -q -D side
  }
  added
  mv "$LOG" "$BATS_TEST_TMPDIR/plain.log"
  [ "$(grep -c "^hook $REPO/.husky/_/post-checkout\$" "$BATS_TEST_TMPDIR/plain.log")" -eq 2 ]
  with_control
  added
  diff "$BATS_TEST_TMPDIR/plain.log" "$LOG"
}

@test "repo without atlas.json: its hook runs once and gets no setting" {
  make_repo
  own_hook .git/hooks pre-commit 'echo "count=${GIT_CONFIG_COUNT-none} hooks=${ATLAS_PROJECT_HOOKS-none}" >> "$LOG"'
  with_control
  git commit -q --allow-empty -m x
  [ "$(cat "$LOG")" = "count=none hooks=none" ]
}

@test "an own hook that fails stops the order" {
  make_atlas_repo
  own_hook .git/hooks commit-msg 'exit 1'
  with_control
  before="$(git rev-parse HEAD)"
  run git commit -q --allow-empty -m x
  [ "$status" -ne 0 ]
  [ "$(git rev-parse HEAD)" = "$before" ]
}

@test "an own hook without execute permission does not run" {
  make_atlas_repo
  own_hook .git/hooks pre-commit 'echo ran >> "$LOG"; exit 1'
  chmod -x .git/hooks/pre-commit
  with_control
  git commit -q --allow-empty -m x
  [ ! -s "$LOG" ]
}

@test "there is one hook per client-side hook of git, all equal to the stub" {
  expected="applypatch-msg commit-msg p4-changelist p4-post-changelist p4-pre-submit p4-prepare-changelist post-applypatch post-checkout post-commit post-index-change post-merge post-rewrite pre-applypatch pre-auto-gc pre-commit pre-merge-commit pre-push pre-rebase prepare-commit-msg reference-transaction sendemail-validate"
  [ "$(cd "$CONTROL/hooks" && ls -A | LC_ALL=C sort | tr '\n' ' ')" = "$expected " ]
  for f in "$CONTROL"/hooks/*; do
    [ -x "$f" ]
    cmp "$f" "$CONTROL/stub"
  done
}

@test "every file of control/hooks runs the own hook of its name" {
  own="$BATS_TEST_TMPDIR/own hooks"
  n=0
  for f in "$CONTROL"/hooks/*; do
    name="${f##*/}"
    own_hook "$own" "$name" 'echo "$(basename "$0") $# $2 $(cat)" > "$LOG"; exit 7'
    run env ATLAS_PROJECT_HOOKS="$own" "$f" a "b c" <<< "input"
    [ "$status" -eq 7 ]
    [ "$(cat "$LOG")" = "$name 2 b c input" ]
    n=$((n + 1))
  done
  [ "$n" -gt 15 ]
}

# --- who asks where hooks go gets the project's answer ------------------------

@test "asking where hooks go gives the project's answer, outside and inside a hook" {
  make_atlas_repo
  ask='echo "path=$(git rev-parse --git-path hooks) config=$(git config core.hooksPath) count=${GIT_CONFIG_COUNT-none}"'
  own_hook .git/hooks pre-commit "$ask >> \"\$LOG\""
  with_control
  [ "$(eval "$ask")" = "path=.git/hooks config= count=none" ]
  git commit -q --allow-empty -m x
  [ "$(cat "$LOG")" = "path=.git/hooks config= count=none" ]
}

@test "an installer of hooks writes in the project and not in the plugin" {
  make_atlas_repo
  before="$(snapshot "$CONTROL/hooks")"
  cat > "$BATS_TEST_TMPDIR/installer" <<'SH'
#!/usr/bin/env bash
set -e
d="$(git rev-parse --git-path hooks)"
[ ! -e "$d/pre-push" ] || mv "$d/pre-push" "$d/pre-push.old"
printf '#!/bin/sh\necho %s >> "$LOG"\n' "$1" > "$d/pre-push"
chmod +x "$d/pre-push"
SH
  chmod +x "$BATS_TEST_TMPDIR/installer"
  own_hook .git/hooks pre-push 'echo first >> "$LOG"'
  own_hook .git/hooks post-checkout '"$BATS_TEST_TMPDIR/installer" from-hook'
  export BATS_TEST_TMPDIR
  with_control
  "$BATS_TEST_TMPDIR/installer" from-terminal
  grep -q first .git/hooks/pre-push.old
  git push -q origin main:a
  [ "$(cat "$LOG")" = from-terminal ]
  git checkout -q -b b
  grep -q from-terminal .git/hooks/pre-push.old
  git push -q origin b
  [ "$(tail -n 1 "$LOG")" = from-hook ]
  [ "$(snapshot "$CONTROL/hooks")" = "$before" ]
}

# --- the hooks folder repairs itself -------------------------------------------

damage() {
  printf '#!/bin/sh\nexit 0\n' > "$1/pre-push"
  rm "$1/commit-msg"
  echo old > "$1/pre-push.old"
  echo hidden > "$1/.left"
  chmod -x "$1/pre-commit"
  rm "$1/post-merge"; mkdir "$1/post-merge"
  rm "$1/post-commit"; ln -s "$CONTROL/stub" "$1/post-commit"
}

@test "a damaged hooks folder is put back before it is used" {
  make_atlas_repo
  copy_control
  with_control "$COPY"
  before="$(snapshot "$COPY/hooks")"
  all="$(cd "$COPY" && find . | sort)"
  damage "$COPY/hooks"
  [ "$(snapshot "$COPY/hooks" 2>/dev/null)" != "$before" ]
  git commit -q --allow-empty -m x
  [ "$(snapshot "$COPY/hooks")" = "$before" ]
  [ ! -L "$COPY/hooks/post-commit" ]
  # Nothing is left behind next to it either.
  [ "$(cd "$COPY" && find . | sort)" = "$all" ]
  rm -r "$COPY/hooks"
  git commit -q --allow-empty -m x
  [ "$(snapshot "$COPY/hooks")" = "$before" ]
}

@test "several orders at once can repair the folder" {
  make_atlas_repo
  copy_control
  with_control "$COPY"
  before="$(snapshot "$COPY/hooks")"
  all="$(cd "$COPY" && find . | sort)"
  damage "$COPY/hooks"
  pids=()
  for i in 1 2 3 4 5 6 7 8; do
    git branch "b$i" & pids+=("$!")
  done
  for p in "${pids[@]}"; do wait "$p"; done
  [ "$(snapshot "$COPY/hooks")" = "$before" ]
  [ "$(cd "$COPY" && find . | sort)" = "$all" ]
}

@test "if the folder cannot be put back, the order does not run unprotected" {
  make_atlas_repo
  copy_control
  with_control "$COPY"
  rm "$COPY/stub" "$COPY/hooks/pre-push"
  run git push -q origin main:other
  [ "$status" -ne 0 ]
  [[ "$output" == *"$COPY/hooks"* ]]
  [ -z "$(remote_head other)" ]
  # Orders that are not looked at keep working.
  git status
}

# --- atlas's checks ---------------------------------------------------------------

@test "an order run after creating atlas.json already runs atlas's hooks" {
  make_repo
  copy_control
  echo 'atlas_check() { echo "check $#" >> "$LOG"; }' > "$COPY/checks/pre-commit.sh"
  with_control "$COPY"
  git commit -q --allow-empty -m x
  [ ! -s "$LOG" ]
  write_atlas_json '{"base":"main"}'
  git commit -q --allow-empty -m y
  [ "$(cat "$LOG")" = "check 0" ]
}

@test "a check that fails stops the order and the own hook does not run" {
  make_atlas_repo
  copy_control
  echo 'atlas_check() { echo stopped >&2; return 3; }' > "$COPY/checks/pre-push.sh"
  own_hook .git/hooks pre-push 'echo own >> "$LOG"'
  with_control "$COPY"
  run git push -q origin main:other
  [ "$status" -ne 0 ]
  [[ "$output" == *stopped* ]]
  [ -z "$(remote_head other)" ]
  [ ! -s "$LOG" ]
  run env ATLAS_PROJECT_HOOKS="$REPO/.git/hooks" "$COPY/hooks/pre-push" < /dev/null
  [ "$status" -eq 1 ]
}

@test "check and own hook get the same arguments and input, without atlas's setting" {
  make_atlas_repo
  copy_control
  cat > "$COPY/checks/pre-push.sh" <<'SH'
atlas_check() {
  printf '%s' "$ATLAS_STDIN" > "$LOG.check"
  printf '<%s>' "$@" > "$LOG.args"
  echo "path=$(git rev-parse --git-path hooks) count=${GIT_CONFIG_COUNT-none}" >> "$LOG"
  cd /
}
SH
  own_hook .git/hooks pre-push 'cat > "$LOG.own"; printf "<%s>" "$@" | cmp - "$LOG.args" && pwd >> "$LOG"'
  with_control "$COPY"
  git push -q origin main:a main:b
  [ "$(wc -l < "$LOG.own")" -eq 2 ]
  cmp "$LOG.check" "$LOG.own"
  [ "$(cat "$LOG")" = "path=.git/hooks count=none
$REPO" ]
}

# --- which orders are looked at ---------------------------------------------------

# A git that says whether it got the setting, except to the questions the
# wrapper itself asks.
git_that_tells() {
  local real
  real="$(command -v git)"
  fake_bin git 'case " $* " in *" rev-parse "* | *" config "*) exec "'"$real"'" "$@" ;; esac
echo "count=${GIT_CONFIG_COUNT-none} <$*>"'
}

@test "orders that cannot move branches go straight to git, the others do not" {
  make_atlas_repo
  git_that_tells
  with_control
  for o in lfs init clone status log diff show ls-files ls-tree ls-remote cat-file rev-list for-each-ref \
    merge-base describe blame grep shortlog archive check-ignore remote tag add stash help version --version --help; do
    [ "$(git "$o" push)" = "count=none <$o push>" ]
  done
  [ "$(git)" = "count=none <>" ]
  for o in commit push pull fetch merge rebase checkout switch reset branch update-ref worktree my-alias; do
    [ "$(git "$o" status)" = "count=1 <$o status>" ]
  done
}

@test "global options are skipped to find the order, and count to find the repo" {
  make_atlas_repo
  git_that_tells
  with_control
  for o in "--no-pager" "-p" "-c log.x=log" "--git-dir .git" "--git-dir=.git" "--work-tree ." "--work-tree=." \
    "--namespace log" "--namespace=log" "--exec-path=/x" "--config-env a.b=HOME" "--config-env=a.b=HOME" "-C . -P -c a.b=c"; do
    [ "$(git $o push)" = "count=1 <$o push>" ]
    [ "$(git $o log push)" = "count=none <$o log push>" ]
  done
  cd "$BATS_TEST_TMPDIR"
  [ "$(git push)" = "count=none <push>" ]
  [ "$(git -C repo push)" = "count=1 <-C repo push>" ]
  [ "$(git -C repo -C .claude push)" = "count=1 <-C repo -C .claude push>" ]
  [ "$(git --git-dir=repo/.git push)" = "count=1 <--git-dir=repo/.git push>" ]
  cd repo/.git
  [ "$(git push)" = "count=1 <push>" ]
}

@test "a worktree without atlas.json is looked at if the main folder has it" {
  make_repo
  git worktree add -q ../wt -b side
  write_atlas_json '{"base":"main"}'
  git_that_tells
  with_control
  cd ../wt
  [ ! -e .claude/atlas.json ]
  [ "$(git push)" = "count=1 <push>" ]
  rm "$REPO/.claude/atlas.json"
  [ "$(git push)" = "count=none <push>" ]
}

# --- the environment the wrapper finds -----------------------------------------------

@test "settings already in GIT_CONFIG_COUNT stay valid" {
  make_atlas_repo
  copy_control
  echo 'atlas_check() { echo "check $(git config user.name)" >> "$LOG"; }' > "$COPY/checks/pre-commit.sh"
  own_hook .git/hooks pre-commit 'echo "own $GIT_CONFIG_COUNT $(git config user.name)" >> "$LOG"'
  with_control "$COPY"
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=Otra git commit -q --allow-empty -m x
  [ "$(git log -1 --format=%an)" = Otra ]
  [ "$(cat "$LOG")" = "check Otra
own 1 Otra" ]
}

@test "a wrapper folder that no longer exists does not get in the way" {
  make_atlas_repo
  copy_control
  own_hook .git/hooks pre-commit 'echo own >> "$LOG"'
  with_control "$COPY"
  rm -rf "${COPY%/*}"
  run bash -c 'git commit -q --allow-empty -m x'
  [ "$status" -eq 0 ]
  [ "$(cat "$LOG")" = own ]
}

@test "two wrappers in PATH do not loop" {
  make_atlas_repo
  copy_control
  own_hook .git/hooks pre-commit 'echo own >> "$LOG"'
  # A folder with a link to the wrapper, which does not look like atlas's.
  mkdir "$BATS_TEST_TMPDIR/links"
  ln -s "$CONTROL/bin/git" "$BATS_TEST_TMPDIR/links/git"
  PATH="$BATS_TEST_TMPDIR/links:$PATH"
  with_control "$COPY"
  with_control
  run timeout 5 git --version
  [ "$status" -eq 0 ]
  [[ "$output" == "git version"* ]]
  timeout 5 git commit -q --allow-empty -m x
  [ "$(cat "$LOG")" = own ]
  # Called through the link, it still finds its own folder.
  timeout 5 "$BATS_TEST_TMPDIR/links/git" commit -q --allow-empty -m y
  [ "$(cat "$LOG")" = "own
own" ]
}

@test "the wrapper called again from inside an order does not loop" {
  make_atlas_repo
  own_hook .git/hooks pre-commit 'echo own >> "$LOG"'
  with_control
  export OUTER="$PATH"
  timeout 5 git -c alias.x='!PATH="$OUTER" git commit -q --allow-empty -m x' x
  [ "$(cat "$LOG")" = own ]
  [ "$(git -c alias.x='!PATH="$OUTER" git rev-parse --git-path hooks' x)" = .git/hooks ]
}

@test "with no real git in PATH it says so" {
  mkdir "$BATS_TEST_TMPDIR/empty"
  bash="$(command -v bash)"
  run -127 env PATH="$CONTROL/bin:$BATS_TEST_TMPDIR/empty" "$bash" "$CONTROL/bin/git" status
  [ "$output" = "atlas: git not found in PATH" ]
}

@test "atlas_path_without_control removes only atlas's wrapper folders" {
  . "$CONTROL/path.sh"
  copy_control "other version"
  [ "$(atlas_path_without_control "/a:$CONTROL/bin:/b")" = "/a:/b" ]
  [ "$(atlas_path_without_control "$CONTROL/bin:/a b:$COPY/bin/:/a b:$CONTROL/bin")" = "/a b:/a b" ]
  [ "$(atlas_path_without_control "/a::/b:")" = "/a::/b:" ]
  [ "$(atlas_path_without_control "$CONTROL/bin")" = "" ]
  [ "$(atlas_path_without_control "/usr/bin:$CONTROL/hooks:/no/such")" = "/usr/bin:$CONTROL/hooks:/no/such" ]
}

@test "paths with a space work" {
  mkdir "$BATS_TEST_TMPDIR/with space"
  BATS_TEST_TMPDIR="$BATS_TEST_TMPDIR/with space" make_atlas_repo
  [[ "$PWD" == *"with space/repo" ]]
  copy_control "my plugin"
  echo 'atlas_check() { echo check >> "$LOG"; }' > "$COPY/checks/pre-push.sh"
  rm "$COPY/hooks/pre-push"
  own_hook .git/hooks pre-push 'echo own >> "$LOG"'
  with_control "$COPY"
  git push -q origin main:other
  [ "$(cat "$LOG")" = "check
own" ]
}

@test "the syntax check covers control/, with and without extension" {
  mkdir -p "$BATS_TEST_TMPDIR/p/tests" "$BATS_TEST_TMPDIR/p/control/hooks"
  cp "$PLUGIN_ROOT/tests/check.sh" "$BATS_TEST_TMPDIR/p/tests"
  echo 'true' > "$BATS_TEST_TMPDIR/p/control/hook.sh"
  bash "$BATS_TEST_TMPDIR/p/tests/check.sh"
  echo 'if then' > "$BATS_TEST_TMPDIR/p/control/hooks/pre-push"
  run bash "$BATS_TEST_TMPDIR/p/tests/check.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"control/hooks/pre-push"* ]]
}

@test "the helpers for the control leave the repo as they say" {
  make_atlas_repo
  [ "$(git show origin/main:.claude/atlas.json)" = '{"base":"main"}' ]
  [ "$(remote_head main)" = "$(git rev-parse main)" ]
  design_branch topic
  [ "$(git branch --show-current)" = atlas/topic ]
  [ "$(git diff --name-only main | tr '\n' ' ')" = ".atlas/topic/BRIEF.md src.txt " ]
  [ "$(git rev-list --count main..)" = 1 ]
  [ -z "$(remote_head atlas/topic)" ]
}
