setup() {
  load helpers/common
  CMD="$PLUGIN_ROOT/scripts/hooks/cmd.sh"
}

# calls '<command>' [folder]: runs atlas_git_calls under set -euo pipefail,
# the way a hook script would.
calls() {
  run bash -c 'set -euo pipefail; source "$1"; atlas_git_calls "$2" "${3-}"' _ "$CMD" "$@"
}

@test "quotes keep a piece together; the rest is the words joined by spaces" {
  calls 'git commit -m "a; b"'
  [ "$status" -eq 0 ]
  [ "$output" = $'commit\t\t-m a; b' ]
  calls "git commit -m 'a && b | c & d'"
  [ "$output" = $'commit\t\t-m a && b | c & d' ]
}

@test "git -C sub commit gives the folder; several -C are combined" {
  calls 'git -C sub commit'
  [ "$output" = $'commit\tsub\t' ]
  calls 'git -C /a -C b commit'
  [ "$output" = $'commit\t/a/b\t' ]
}

@test "git global options are skipped" {
  calls 'git -c a=b commit'
  [ "$output" = $'commit\t\t' ]
  calls 'git --no-pager log'
  [ "$output" = $'log\t\t' ]
  calls 'git --git-dir=.git --work-tree . -P commit -m x'
  [ "$output" = $'commit\t\t-m x' ]
}

@test "pieces split by && and by a lone &" {
  calls 'ls && git commit -m x'
  [ "$output" = $'commit\t\t-m x' ]
  calls 'npm run build & git commit -m x'
  [ "$output" = $'commit\t\t-m x' ]
  calls $'ls\ngit status || git commit -m x; git log | cat'
  [ "${lines[0]}" = $'status\t\t' ]
  [ "${lines[1]}" = $'commit\t\t-m x' ]
  [ "${lines[2]}" = $'log\t\t' ]
  [ "${#lines[@]}" -eq 3 ]
}

@test "redirections are not separators and are left out of the rest" {
  calls 'ls 2>&1 | git commit -m x >/dev/null'
  [ "$output" = $'commit\t\t-m x' ]
  calls 'git commit -m x &>log.txt'
  [ "$output" = $'commit\t\t-m x' ]
}

@test "assignments and wrapper prefixes are dropped" {
  calls 'FOO=1 env time nohup git commit'
  [ "$output" = $'commit\t\t' ]
  calls 'env -u X A=1 command nice -n 5 exec git commit -m x'
  [ "$output" = $'commit\t\t-m x' ]
}

@test "bash -c, sh -c and eval are read inside" {
  calls 'bash -c "git commit -m x"'
  [ "$output" = $'commit\t\t-m x' ]
  calls "sh -ec 'ls && git -C d commit'"
  [ "$output" = $'commit\td\t' ]
  calls 'eval git commit -m x'
  [ "$output" = $'commit\t\t-m x' ]
  calls 'bash scripts/x.sh'
  [ -z "$output" ]
}

@test "a git alias is replaced by its first word" {
  make_repo
  git config alias.ci commit
  calls 'git ci -m x' "$REPO"
  [ "$output" = $'commit\t\t-m x' ]
  mkdir sub
  calls 'git -C sub ci' "$REPO"
  [ "$output" = $'commit\tsub\t' ]
  calls 'git -c alias.zz=push zz origin' "$REPO"
  [ "$output" = $'push\t\torigin' ]
}

@test "an alias that runs a shell command is unreadable" {
  make_repo
  git config alias.sh '!git commit'
  calls 'git sh' "$REPO"
  [ "$output" = "?" ]
}

@test "subshells, if and for give ? first" {
  calls '(git commit -m x)'
  [ "${lines[0]}" = "?" ]
  calls 'if [ -f a ]; then sleep 1 & git commit -m x; fi'
  [ "${lines[0]}" = "?" ]
  calls 'for f in a; do git commit; done'
  [ "${lines[0]}" = "?" ]
  calls '{ git commit; }'
  [ "${lines[0]}" = "?" ]
  calls $'cat <<EOF\nx\nEOF'
  [ "${lines[0]}" = "?" ]
  calls 'git commit -m "unclosed'
  [ "${lines[0]}" = "?" ]
}

@test "git log --grep commit is a log, not a commit" {
  calls 'git log --grep commit'
  [ "$output" = $'log\t\t--grep commit' ]
}

@test "substitutions give ? and no commit line" {
  calls 'echo $(date)'
  [ "$output" = "?" ]
  calls 'echo `date`'
  [ "$output" = "?" ]
  calls 'git commit -m "$(date)"'
  [ "${lines[0]}" = "?" ]
}

@test "a script is never read inside" {
  make_repo
  mkdir scripts
  printf '#!/bin/sh\ngit commit -m x\n' > scripts/release.sh
  chmod +x scripts/release.sh
  calls './scripts/release.sh' "$REPO"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "push and merge lines; a comment is not a command" {
  calls 'git push origin main'
  [ "$output" = $'push\t\torigin main' ]
  calls 'git switch main && git merge atlas/x'
  [ "${lines[0]}" = $'switch\t\tmain' ]
  [ "${lines[1]}" = $'merge\t\tatlas/x' ]
  [ "${#lines[@]}" -eq 2 ]
  calls 'ls # && git commit'
  [ -z "$output" ]
}

@test "an unknown wrapper before git gives ? first" {
  calls 'timeout 60 git commit -m x'
  [ "${lines[0]}" = "?" ]
  calls 'sudo git commit'
  [ "${lines[0]}" = "?" ]
  calls 'xargs git commit'
  [ "${lines[0]}" = "?" ]
  calls 'zsh -c "git commit"'
  [ "${lines[0]}" = "?" ]
  calls 'ls | xargs /usr/bin/git add'
  [ "${lines[0]}" = "?" ]
  calls 'git log --grep commit'
  [ "$output" = $'log\t\t--grep commit' ]
  calls 'echo hello'
  [ -z "$output" ]
}

@test "commands without git give nothing and status 0" {
  calls 'ls -la'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  calls 'git'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  calls ''
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}
