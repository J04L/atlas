bats_require_minimum_version 1.5.0

setup() {
  load helpers/common
  load helpers/control
  # The session that runs these tests may already have a wrapper in PATH.
  if [ -f "$PLUGIN_ROOT/control/path.sh" ]; then
    . "$PLUGIN_ROOT/control/path.sh"
    PATH="$(atlas_path_without_control "$PATH")"
  fi
  unset GIT_CONFIG_COUNT ATLAS_PROJECT_HOOKS ATLAS_PROJECT_ROOT ATLAS_TO_MAIN GIT_REFLOG_ACTION
  CONTROL="$PLUGIN_ROOT/control"
  MARK="ATLAS_TO_MAIN=1 git"
}

# Prints the commit of a local branch; nothing if it does not exist.
head_of() {
  git rev-parse --verify -q "refs/heads/$1" || true
}

# passes <order>...: the order works and atlas says nothing.
passes() {
  run "$@"
  [ "$status" -eq 0 ] || { echo "status $status: $output"; return 1; }
  [[ "$output" != *atlas:* ]] || { echo "not silent: $output"; return 1; }
}

# moves <branch> <order>...: like passes, and the branch ends in another commit.
moves() {
  local branch="$1" before
  shift
  before="$(head_of "$branch")"
  passes "$@" || return 1
  [ "$(head_of "$branch")" != "$before" ] || { echo "$branch did not move"; return 1; }
}

# stopped <branch> <text of the message> <order>...: the order fails with a
# message of atlas that has that text, and the branch does not move.
stopped() {
  local branch="$1" text="$2" before
  shift 2
  before="$(head_of "$branch")"
  run "$@"
  [ "$status" -ne 0 ] || { echo "not stopped: $output"; return 1; }
  [[ "$output" == *"atlas: stopped "* ]] || { echo "no message: $output"; return 1; }
  [[ "$output" == *"$text"* ]] || { echo "no '$text' in: $output"; return 1; }
  [ "$(head_of "$branch")" = "$before" ] || { echo "$branch moved"; return 1; }
}

says() {
  local text
  for text in "$@"; do
    [[ "$output" == *"$text"* ]] || { echo "no '$text' in: $output"; return 1; }
  done
}

does_not_say() {
  [[ "$output" != *"$1"* ]] || { echo "says '$1': $output"; return 1; }
}

# What every message that offers the mark has to say.
says_when_to_repeat() {
  says "atlas: stopped the order that moves main to commit $1" \
    "only if the person wants this feature in the main branch" \
    "right before git" "atlas will then ask them"
}

# save <file> [message]: one commit that touches that file.
save() {
  mkdir -p "$(dirname "$1")"
  echo more >> "$1"
  git add "$1"
  git commit -q -m "${2:-change of $1}"
}

# A repo on main, with notas.txt saved and atlas/x, with its design, here and in
# the remote.
repo_with_x() {
  make_atlas_repo
  save notas.txt
  git push -q origin main
  design_branch x
  git push -q origin atlas/x
  git checkout -q main
}

# Merges atlas/x into main without its design, the way /atlas:close does.
close_x() {
  git checkout -q main
  git merge -q --no-ff --no-commit atlas/x
  git rm -q -r -f .atlas/x
  ATLAS_TO_MAIN=1 git commit -q -m "Close x"
}

# No operation halfway, and the only change is the one of notas.txt, unstaged.
only_notas_changed() {
  [ ! -e .git/MERGE_HEAD ] && [ ! -e .git/rebase-merge ] && [ ! -e .git/rebase-apply ] &&
    [ "$(git status --porcelain)" = " M notas.txt" ] && [ "$(tail -n 1 notas.txt)" = mine ] ||
    { git status; return 1; }
}

# --- the design does not get to main --------------------------------------------------

@test "the merges that bring the design are stopped however they are written" {
  repo_with_x
  with_control
  stopped main "$MARK merge atlas/x" git merge atlas/x
  says_when_to_repeat "$(git rev-parse --short=12 atlas/x)"
  git reset -q --merge
  stopped main "$MARK commit" git merge --no-ff -m x atlas/x
  git merge --abort
  stopped main "$MARK commit" bash -c 'b=atlas/x; git merge --no-ff "$b"'
  git merge --abort
  stopped main "$MARK pull --no-rebase origin atlas/x" git pull --no-rebase origin atlas/x
  says_when_to_repeat "$(git rev-parse --short=12 atlas/x)"
  git reset -q --merge
  cat > "$BATS_TEST_TMPDIR/order" <<'SH'
cat > /dev/null <<EOF
it's a note
EOF
git merge atlas/x
SH
  stopped main "$MARK merge atlas/x" bash "$BATS_TEST_TMPDIR/order"
  git reset -q --merge
  mkdir sub
  stopped main "$MARK merge atlas/x" git -C sub merge atlas/x
}

@test "a squash, a rebase, a reset and moving the branch are stopped" {
  repo_with_x
  with_control
  stopped main "$MARK" bash -c 'git merge --squash atlas/x && git commit -m x'
  says "only if the person wants this feature in the main branch" "atlas will then ask them"
  git reset -q --merge
  stopped main "$MARK" git reset --hard atlas/x
  says_when_to_repeat "$(git rev-parse --short=12 atlas/x)"
  git reset -q --merge
  save src2.txt
  stopped main "$MARK" git rebase atlas/x
  says "only if the person wants this feature in the main branch" "atlas will then ask them"
  git rebase --abort
  git checkout -q -b side
  stopped main "$MARK" git branch -f main atlas/x
  says_when_to_repeat "$(git rev-parse --short=12 atlas/x)"
  stopped main "$MARK" git symbolic-ref refs/heads/main refs/heads/atlas/x
  stopped main "$MARK" git fetch origin +atlas/x:main
}

@test "main created from a branch with a design is stopped too" {
  repo_with_x
  git checkout -q atlas/x
  git branch -q -D main
  with_control
  stopped main "$MARK" git branch main
  [ -z "$(head_of main)" ]
}

# Their last part is the name of the main branch, but they are not it.
@test "a branch of the remote that ends like main does not count as its main" {
  repo_with_x
  git push -q origin atlas/x:atlas/main
  git fetch -q origin
  with_control
  stopped main "$MARK" git merge atlas/x
  git reset -q --merge
  git update-ref -d refs/remotes/origin/atlas/main
  git checkout -q -b side
  stopped main "$MARK" git fetch origin atlas/main:main atlas/main:refs/remotes/origin/atlas/main
}

# --- how to leave things as they were ---------------------------------------------------

@test "after a stopped fast-forward, git reset --merge leaves all as it was" {
  repo_with_x
  with_control
  echo mine >> notas.txt
  stopped main "$MARK merge atlas/x" git merge atlas/x
  says "a rebase of main in progress: \`git rebase --abort\`" \
    "a merge in progress: \`git merge --abort\`" \
    "neither, but the order left changes staged: \`git reset --merge\`" \
    "also discards whatever was staged before" "not for a stopped \`git commit\`"
  git reset --merge
  only_notas_changed
}

@test "after a stopped --no-ff, git merge --abort leaves all as it was" {
  repo_with_x
  with_control
  echo mine >> notas.txt
  stopped main "git merge --abort" git merge --no-ff -m x atlas/x
  git merge --abort
  only_notas_changed
}

@test "after a stopped --no-ff, the commit that the message offers ends the merge" {
  repo_with_x
  with_control
  stopped main "$MARK commit" git merge --no-ff -m x atlas/x
  moves main env ATLAS_TO_MAIN=1 git commit --no-edit
  [ "$(git rev-parse HEAD^2)" = "$(head_of atlas/x)" ]
}

@test "after a stopped rebase, git rebase --abort leaves all as it was" {
  repo_with_x
  git config rebase.autoStash true
  with_control
  save src2.txt
  echo mine >> notas.txt
  stopped main "git rebase --abort" git rebase atlas/x
  git rebase --abort
  only_notas_changed
}

# A commit would not repeat that order: it would end a merge that is not main's.
@test "with another merge halfway, moving main does not offer to commit" {
  repo_with_x
  with_control
  save src2.txt
  git checkout -q atlas/x
  git merge -q --no-ff --no-commit main
  stopped main "$MARK" git branch -f main atlas/x
  does_not_say "$MARK commit"
  [ -e .git/MERGE_HEAD ]
}

# An address can carry a password.
@test "the message does not print the address of a pull" {
  repo_with_x
  with_control
  stopped main "$MARK" git pull --no-rebase "file://$BATS_TEST_TMPDIR/origin.git" atlas/x
  [[ "${output#*atlas: stopped}" != *origin.git* ]]
}

# --- the mark --------------------------------------------------------------------------------

@test "with the mark the orders go through" {
  repo_with_x
  with_control
  start="$(head_of main)"
  moves main env ATLAS_TO_MAIN=1 git merge atlas/x
  ATLAS_TO_MAIN=1 git reset -q --hard "$start"
  moves main env ATLAS_TO_MAIN=1 git merge --no-ff -m x atlas/x
  ATLAS_TO_MAIN=1 git reset -q --hard "$start"
  moves main env ATLAS_TO_MAIN=1 git pull --no-rebase origin atlas/x
  ATLAS_TO_MAIN=1 git reset -q --hard "$start"
  git checkout -q -b side
  moves main env ATLAS_TO_MAIN=1 git branch -f main atlas/x
}

@test "the close: the commit is stopped with the merge halfway, and passes with the mark" {
  repo_with_x
  with_control
  passes git merge --no-ff --no-commit atlas/x
  passes git rm -r -f .atlas/x
  stopped main "$MARK commit" git commit -m c
  says "atlas: stopped the order that moves main to commit " \
    "only if the person wants this feature in the main branch" \
    "atlas will then ask them" "nothing is lost" "git merge --abort"
  does_not_say "reset --merge"
  [ -e .git/MERGE_HEAD ]
  for v in 2 0 "" yes; do
    stopped main "$MARK commit" env ATLAS_TO_MAIN="$v" git commit -m c
    [ -e .git/MERGE_HEAD ]
  done
  moves main env ATLAS_TO_MAIN=1 git commit -m c
  [ "$(git rev-parse HEAD^2)" = "$(head_of atlas/x)" ]
  [ -z "$(git ls-tree -r --name-only HEAD -- .atlas)" ]
}

# --- what is not stopped ----------------------------------------------------------------------

@test "ordinary work on main goes through without a word" {
  repo_with_x
  with_control
  echo more >> src.txt
  git add src.txt
  moves main git commit -m normal
  moves main git commit --amend -m better
  git checkout -q -b side HEAD~1
  save other.txt
  git checkout -q main
  moves main git merge --no-ff -m side side
  moves main git reset --hard HEAD~1
  passes git pack-refs --all
  passes git gc -q
  passes git branch -m main old
  passes git branch -D side
}

@test "after a close, main goes on: commits, push, pack-refs and gc" {
  repo_with_x
  with_control
  close_x
  passes git pack-refs --all
  save src.txt
  ATLAS_TO_MAIN=1 git push -q origin main
  echo more >> src.txt
  moves main git commit -a -m after
  passes git push origin main
  passes git pack-refs --all
  passes git gc -q
}

@test "a clone that is behind brings a pushed close in any way" {
  repo_with_x
  for c in ff rebase fetch merge; do
    git clone -q "$BATS_TEST_TMPDIR/origin.git" "$BATS_TEST_TMPDIR/$c"
  done
  close_x
  git push -q origin main
  closed="$(head_of main)"
  with_control

  cd "$BATS_TEST_TMPDIR/ff"
  passes git pull --ff-only
  [ "$(head_of main)" = "$closed" ]

  cd "$BATS_TEST_TMPDIR/rebase"
  save local.txt
  moves main git pull --rebase
  [ "$(git rev-parse HEAD^)" = "$closed" ]

  cd "$BATS_TEST_TMPDIR/fetch"
  git checkout -q -b side
  passes git fetch origin main:main
  [ "$(head_of main)" = "$closed" ]

  cd "$BATS_TEST_TMPDIR/merge"
  save local.txt
  moves main git pull --no-rebase --no-edit
  [ "$(git rev-parse HEAD^2)" = "$closed" ]
}

@test "the branches of atlas carry designs freely" {
  repo_with_x
  with_control
  save src2.txt
  git checkout -q atlas/x
  passes git checkout -b atlas/y
  save .atlas/y/BRIEF.md
  passes git worktree add -b worktree-agent-1 "$BATS_TEST_TMPDIR/wt"
  cd "$BATS_TEST_TMPDIR/wt"
  echo more >> .atlas/y/BRIEF.md
  moves worktree-agent-1 git commit -a -m "task 1"
  cd "$REPO"
  echo more >> src3.txt
  git add src3.txt
  moves atlas/y git commit -m "task 2"
  moves atlas/y git merge --no-edit worktree-agent-1
  moves atlas/y git merge --no-edit main
  cd "$BATS_TEST_TMPDIR/wt"
  moves worktree-agent-1 git merge --no-edit main
}

@test "the main branch is the one of atlas.json" {
  repo_with_x
  with_control
  write_atlas_json '{"base":"develop"}'
  git checkout -q -b develop
  stopped develop "$MARK merge atlas/x" git merge atlas/x
  says "moves develop to"
  git reset -q --merge
  git checkout -q main
  moves main git merge atlas/x
}

@test "a repo that does not use atlas is left alone" {
  make_repo
  design_branch x
  git checkout -q main
  with_control
  moves main git merge atlas/x
}

# --- when it cannot know ------------------------------------------------------------------------

@test "without jq every branch but the ones of atlas counts as the main one" {
  repo_with_x
  PATH="$(path_without jq)"
  with_control
  run -127 jq --version
  passes git checkout -b develop
  echo more >> notas.txt
  moves develop git commit -a -m normal
  stopped develop "jq" git merge --no-ff -m x atlas/x
  says "Install jq" "git merge --abort"
  does_not_say ATLAS_TO_MAIN
  git merge --abort
  git checkout -q atlas/x
  echo more >> .atlas/x/BRIEF.md
  moves atlas/x git commit -a -m design
  passes git checkout -b worktree-agent-1
  echo more >> .atlas/x/BRIEF.md
  moves worktree-agent-1 git commit -a -m design
  git checkout -q develop
  moves develop env ATLAS_TO_MAIN=1 git merge --no-ff -m x atlas/x
}

@test "an atlas.json that cannot be read: says so and does not offer the mark" {
  repo_with_x
  with_control
  write_atlas_json '{"base":'
  stopped main ".claude/atlas.json" git merge atlas/x
  says "git reset --merge"
  does_not_say ATLAS_TO_MAIN
  git reset -q --merge
  moves main env ATLAS_TO_MAIN=1 git merge atlas/x
}

@test "a history that cannot be read: says so and does not offer the mark" {
  repo_with_x
  git checkout -q atlas/x
  save src.txt
  lost="$(git rev-parse HEAD)"
  save src.txt
  git checkout -q main
  rm -f ".git/objects/${lost:0:2}/${lost:2}"
  with_control
  stopped main "history" git reset --hard atlas/x
  says "cannot be read" "git fsck"
  does_not_say ATLAS_TO_MAIN
  git reset -q --merge
  moves main env ATLAS_TO_MAIN=1 git reset --hard atlas/x
}

# --- it runs several times per commit --------------------------------------------------------------

# hook <state> <line of input>...: runs the hook as git does.
hook() {
  local state="$1"
  shift
  printf '%s\n' "$@" | "$CONTROL/hooks/reference-transaction" "$state"
}

@test "with nothing to look at it ends without calling git or jq" {
  make_atlas_repo
  zeros=0000000000000000000000000000000000000000
  new="$(git rev-parse HEAD)"
  trace="$BATS_TEST_TMPDIR/trace"
  fake_bin git "echo git >> '$trace'"
  fake_bin jq "echo jq >> '$trace'"
  hook prepared "$zeros $new refs/heads/atlas/x" "$zeros $new refs/tags/v1"
  hook prepared "$zeros $new refs/heads/worktree-agent-1" "$zeros ref:refs/heads/main HEAD"
  hook prepared "$new $zeros refs/heads/main"
  hook prepared "$zeros $new refs/remotes/origin/main"
  for state in preparing committed aborted; do
    hook "$state" "$zeros $new refs/heads/main"
  done
  [ ! -e "$trace" ]
  # The trace works: with the main branch it does call them.
  hook prepared "$zeros $new refs/heads/main" || true
  [ -e "$trace" ]
}
