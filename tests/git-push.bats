bats_require_minimum_version 1.5.0

setup() {
  load helpers/common
  load helpers/control
  # The session that runs these tests may already have a wrapper in PATH.
  if [ -f "$PLUGIN_ROOT/control/path.sh" ]; then
    . "$PLUGIN_ROOT/control/path.sh"
    PATH="$(atlas_path_without_control "$PATH")"
  fi
  unset GIT_CONFIG_COUNT ATLAS_PROJECT_HOOKS ATLAS_PROJECT_ROOT ATLAS_TO_MAIN
  CONTROL="$PLUGIN_ROOT/control"
}

# passes <order>...: the order works and atlas says nothing.
passes() {
  run "$@"
  [ "$status" -eq 0 ] || { echo "status $status: $output"; return 1; }
  [[ "$output" != *atlas:* ]] || { echo "not silent: $output"; return 1; }
}

# stopped <text of the message> <order>...: the order fails with a message of
# atlas that has that text, and the remote's main does not move.
stopped() {
  local text="$1" before
  shift
  before="$(remote_head main || true)"
  run "$@"
  [ "$status" -ne 0 ] || { echo "not stopped: $output"; return 1; }
  [[ "$output" == "atlas: "* ]] || { echo "no message: $output"; return 1; }
  [[ "$output" == *"$text"* ]] || { echo "no '$text' in: $output"; return 1; }
  [ "$(remote_head main || true)" = "$before" ] || { echo "main moved"; return 1; }
}

no_mark_offered() {
  [[ "$output" != *ATLAS_TO_MAIN* ]] || { echo "offers the mark: $output"; return 1; }
}

# save <file> [message]: one commit that touches that file.
save() {
  mkdir -p "$(dirname "$1")"
  echo more >> "$1"
  git add "$1"
  git commit -q -m "${2:-change of $1}"
}

# Merges atlas/x into main without its design, the way /atlas:close does.
close_x() {
  git checkout -q main
  ATLAS_TO_MAIN=1 git merge -q --no-ff --no-commit atlas/x
  ATLAS_TO_MAIN=1 git rm -q -r -f .atlas/x
  ATLAS_TO_MAIN=1 git commit -q -m "Close x"
}

# Leaves the remote with no branch at all.
empty_remote() {
  rm -rf "$BATS_TEST_TMPDIR/origin.git"
  git init -q --bare "$BATS_TEST_TMPDIR/origin.git"
}

# Gives the remote's main a commit that this repo does not have.
commit_elsewhere() {
  git clone -q "$BATS_TEST_TMPDIR/origin.git" "$BATS_TEST_TMPDIR/other"
  (cd "$BATS_TEST_TMPDIR/other" && save other.txt && git push -q origin main)
}

# --- pushes that are nobody's business ------------------------------------------

@test "pushing the feature's branch goes through without a word" {
  make_atlas_repo
  with_control
  design_branch x
  passes git push -u origin atlas/x
  [ "$(remote_head atlas/x)" = "$(git rev-parse HEAD)" ]
  cat > "$BATS_TEST_TMPDIR/order" <<'SH'
echo more >> src.txt
git add src.txt
git commit -m "$(cat <<'EOF'
Fix the emergencia of main

It's for "git push origin main".
EOF
)" && git push origin atlas/x
SH
  passes bash "$BATS_TEST_TMPDIR/order"
  [ "$(remote_head atlas/x)" = "$(git rev-parse HEAD)" ]
  [[ "$(git log -1 --format=%s)" == *emergencia* ]]
}

@test "pushing to main what has no design goes through without a word" {
  make_atlas_repo
  with_control
  save src.txt
  passes git push origin main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

@test "after a close already pushed, new commits on main go through" {
  make_atlas_repo
  with_control
  design_branch x
  close_x
  ATLAS_TO_MAIN=1 git push -q origin main
  save src.txt
  passes git push origin main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

@test "deleting branches is not stopped, not even main" {
  make_atlas_repo
  git --git-dir="$BATS_TEST_TMPDIR/origin.git" config receive.denyDeleteCurrent ignore
  with_control
  design_branch x
  git push -q origin atlas/x
  passes git push origin --delete atlas/x
  [ -z "$(remote_head atlas/x)" ]
  passes git push origin :main
  [ -z "$(remote_head main)" ]
}

@test "tags and branches that only look like main are not the main branch" {
  make_atlas_repo
  with_control
  design_branch x
  git tag main-tag
  passes git push origin main-tag:refs/tags/main atlas/x:refs/heads/old/main atlas/x:main2
}

# --- the design does not get to main ----------------------------------------------

@test "the design is stopped on its way to main however the push is written" {
  make_atlas_repo
  with_control
  design_branch x
  git push -q origin atlas/x
  mark="ATLAS_TO_MAIN=1 git push"
  stopped "$mark" git push origin atlas/x:main
  stopped "$mark" bash -c 'r=main; git push origin HEAD:$r'
  stopped "$mark" bash -c 'dir="$PWD"; cd /; git -C "$dir" push origin HEAD:main'
  git config alias.sube push
  stopped "$mark" git sube origin HEAD:main
  stopped "$mark" timeout 60 git push origin HEAD:main
  stopped "$mark" bash -c 'command git push origin HEAD:main'
  stopped "$mark" git push --force origin atlas/x:refs/heads/main
  stopped "$mark" git push origin atlas/x:copy HEAD:main
  stopped "$mark" git push "$BATS_TEST_TMPDIR/origin.git" HEAD:main
  printf '#!/bin/sh\ngit push origin HEAD:main\n' > "$BATS_TEST_TMPDIR/script"
  chmod +x "$BATS_TEST_TMPDIR/script"
  stopped "$mark" "$BATS_TEST_TMPDIR/script"
  git worktree add -q "$BATS_TEST_TMPDIR/wt" -b side
  cd "$BATS_TEST_TMPDIR/wt"
  stopped "$mark" git push origin side:main
  mkdir sub
  cd sub
  stopped "$mark" git push origin side:main
}

# git writes the source as it was typed, so the line of the hook has more words.
@test "a source with spaces does not hide where the push goes" {
  make_atlas_repo
  with_control
  design_branch x
  stopped "ATLAS_TO_MAIN=1 git push origin $(git rev-parse --short=12 HEAD):main" \
    git push origin ':/Design x:main'
}

@test "a design whose files are no longer there is stopped too" {
  make_atlas_repo
  with_control
  design_branch x
  git rm -q -r .atlas
  git commit -q -m "without the folder"
  stopped "ATLAS_TO_MAIN=1 git push" git push origin atlas/x:main
}

@test "the close is stopped unless the mark is exactly 1" {
  make_atlas_repo
  with_control
  design_branch x
  git push -q origin atlas/x
  close_x
  [ ! -e .atlas/x ]
  stopped "ATLAS_TO_MAIN=1 git push origin main" git push origin main
  stopped "ATLAS_TO_MAIN=1 git push" env ATLAS_TO_MAIN=0 git push origin main
  stopped "ATLAS_TO_MAIN=1 git push" env ATLAS_TO_MAIN=yes git push origin main
  stopped "ATLAS_TO_MAIN=1 git push" env ATLAS_TO_MAIN= git push origin main
  passes env ATLAS_TO_MAIN=1 git push origin main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

@test "the message says what was stopped, when to repeat it and that atlas asks" {
  make_atlas_repo
  with_control
  design_branch x
  stopped "the push of atlas/x (commit $(git rev-parse --short=12 HEAD)) to main" git push origin atlas/x:main
  [[ "$output" == *"only if the person wants"*"in the main branch"* ]]
  [[ "$output" == *"right before git"* ]]
  [[ "$output" == *"ATLAS_TO_MAIN=1 git push origin atlas/x:main"* ]]
  [[ "$output" == *"atlas will then ask them"* ]]
}

# git hides the password of an address in what it prints; atlas does too.
@test "the message does not print the address of the remote" {
  make_atlas_repo
  with_control
  design_branch x
  stopped "ATLAS_TO_MAIN=1 git push <remote> atlas/x:main" git push "$BATS_TEST_TMPDIR/origin.git" atlas/x:main
  [[ "${output%%error:*}" != *origin.git* ]]
}

@test "the main branch is the one of atlas.json, main if it does not say" {
  make_atlas_repo
  with_control
  design_branch x
  write_atlas_json '{"base":"develop"}'
  passes git push origin atlas/x:main
  stopped "ATLAS_TO_MAIN=1 git push origin atlas/x:develop" git push origin atlas/x:refs/heads/develop
  git --git-dir="$BATS_TEST_TMPDIR/origin.git" update-ref refs/heads/main "$(git rev-parse main)"
  write_atlas_json '{}'
  stopped "ATLAS_TO_MAIN=1 git push" git push origin atlas/x:main
}

@test "a worktree without atlas.json uses the one of the main folder" {
  make_repo
  git worktree add -q "$BATS_TEST_TMPDIR/wt" -b side
  write_atlas_json '{"base":"develop"}'
  with_control
  cd "$BATS_TEST_TMPDIR/wt"
  save .atlas/y/BRIEF.md
  passes git push origin side:main
  stopped "to develop" git push origin side:refs/heads/develop
}

# --- a remote without main --------------------------------------------------------------

@test "in an empty remote the whole history counts" {
  make_atlas_repo
  with_control
  design_branch x
  close_x
  empty_remote
  stopped "ATLAS_TO_MAIN=1 git push origin main" git push origin main
  passes env ATLAS_TO_MAIN=1 git push origin main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

@test "main without any design goes up to an empty remote" {
  make_atlas_repo
  with_control
  empty_remote
  passes git push origin main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

# --- when it cannot know ------------------------------------------------------------------

@test "a commit of the remote that is not here: asks for a fetch and not for the mark" {
  make_atlas_repo
  with_control
  commit_elsewhere
  design_branch x
  stopped "git fetch origin main" git push --force origin atlas/x:main
  no_mark_offered
  passes env ATLAS_TO_MAIN=1 git push --force origin atlas/x:main
  [ "$(remote_head main)" = "$(git rev-parse HEAD)" ]
}

@test "after the fetch it says, the same push can be judged" {
  make_atlas_repo
  with_control
  commit_elsewhere
  save src.txt
  stopped "git fetch origin main" git push --force origin main
  git fetch -q origin main
  passes git push --force origin main
}

@test "without jq every branch but atlas/* counts as the main one" {
  make_atlas_repo
  design_branch x
  git checkout -q -b feature/y
  git checkout -q -b feature/z main
  save src.txt
  PATH="$(path_without jq)"
  with_control
  run -127 jq --version
  stopped "jq" git push origin feature/y
  no_mark_offered
  [[ "$output" == *"Install jq"* ]]
  [ -z "$(remote_head feature/y)" ]
  passes git push origin atlas/x
  passes git push origin feature/z
  passes env ATLAS_TO_MAIN=1 git push origin feature/y
}

@test "an atlas.json that cannot be read: says so and does not offer the mark" {
  make_atlas_repo
  with_control
  design_branch x
  write_atlas_json '{"base":'
  stopped ".claude/atlas.json" git push origin atlas/x:main
  no_mark_offered
  passes git push origin atlas/x
}

@test "a history that cannot be read: says so and does not offer the mark" {
  make_atlas_repo
  with_control
  save src.txt
  lost="$(git rev-parse HEAD)"
  save src.txt
  rm -f ".git/objects/${lost:0:2}/${lost:2}"
  # If the remote had main, git itself would fail before running the hook.
  empty_remote
  stopped "git fsck" git push origin main
  no_mark_offered
}

# --- the project's own hook, and the hooks folder ---------------------------------------------

@test "the own pre-push runs only in a push that goes through" {
  make_atlas_repo
  printf '#!/bin/sh\necho ran > "%s"\n' "$BATS_TEST_TMPDIR/own" > .git/hooks/pre-push
  chmod +x .git/hooks/pre-push
  with_control
  design_branch x
  stopped "ATLAS_TO_MAIN=1" git push origin atlas/x:main
  [ ! -e "$BATS_TEST_TMPDIR/own" ]
  passes git push origin atlas/x
  [ -e "$BATS_TEST_TMPDIR/own" ]
}

@test "a replaced hooks/pre-push does not open the way" {
  make_atlas_repo
  cp -R "$CONTROL" "$BATS_TEST_TMPDIR/copy"
  printf '#!/bin/sh\nexit 0\n' > "$BATS_TEST_TMPDIR/copy/hooks/pre-push"
  with_control "$BATS_TEST_TMPDIR/copy"
  design_branch x
  stopped "ATLAS_TO_MAIN=1 git push" git push origin atlas/x:main
}

# --- control/lib.sh -----------------------------------------------------------------------------

@test "atlas_control_allowed: only with 1" {
  . "$CONTROL/lib.sh"
  ATLAS_TO_MAIN=1 atlas_control_allowed
  for v in "" 0 yes 11 " 1" 01; do
    ATLAS_TO_MAIN="$v" run -1 atlas_control_allowed
  done
  run -1 atlas_control_allowed
}

@test "atlas_control_base: the one of atlas.json, main without it, 2 without jq" {
  make_atlas_repo
  . "$CONTROL/lib.sh"
  write_atlas_json '{"base":"develop"}'
  [ "$(atlas_control_base)" = develop ]
  mkdir sub
  [ "$(cd sub && atlas_control_base)" = develop ]
  write_atlas_json '{"base":null}'
  [ "$(atlas_control_base)" = main ]
  rm .claude/atlas.json
  [ "$(atlas_control_base)" = main ]
  write_atlas_json '{"base":'
  run -3 atlas_control_base
  [ -z "$output" ]
  PATH="$(path_without jq)"
  hash -r
  run -2 atlas_control_base
  [ -z "$output" ]
}

@test "atlas_brings_design: 0 if it does, 1 if not, 2 if it cannot be read" {
  make_atlas_repo
  . "$CONTROL/lib.sh"
  before="$(git rev-parse HEAD)"
  run -1 atlas_brings_design HEAD
  design_branch x
  design="$(git rev-parse HEAD)"
  atlas_brings_design HEAD
  atlas_brings_design HEAD "$before"
  run -1 atlas_brings_design HEAD "$design"
  close_x
  atlas_brings_design HEAD "$before"
  atlas_brings_design HEAD
  closed="$(git rev-parse HEAD)"
  save src.txt
  atlas_brings_design HEAD "$before"
  run -1 atlas_brings_design HEAD "$closed"
  run -1 atlas_brings_design HEAD "$before" "$closed"
  run -2 atlas_brings_design HEAD 1111111111111111111111111111111111111111
  [ -z "$output" ]
  run -2 atlas_brings_design 1111111111111111111111111111111111111111
}
