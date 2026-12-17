setup() {
  load helpers/common
  CMD="$PLUGIN_ROOT/scripts/hooks/cmd.sh"
}

# calls '<command>' [folder]: runs atlas_git_calls under set -euo pipefail,
# the way a hook script would.
calls() {
  run bash -c 'set -euo pipefail; source "$1"; atlas_git_calls "$2" "${3-}"' _ "$CMD" "$@"
}

# expect '<output>' '<command>' [folder]: the exact output, with | for a tab
# and no newline at the end. It says which command failed.
expect() {
  local want="${1//|/$'\t'}"
  shift
  calls "$@"
  [ "$status" -eq 0 ] && [ "$output" = "$want" ] && return 0
  printf 'command: %s\nwant:\n%s\ngot (%s):\n%s\n' "$1" "$want" "$status" "$output"
  return 1
}

# lines <line>...: joins them with newlines.
lines() { printf '%s\n' "$@"; }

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

@test "a cd before git gives its folder, combined with later cd and -C" {
  calls 'cd sub && git commit -m x'
  [ "$output" = $'commit\tsub\t-m x' ]
  calls 'cd /abs && cd rel && git -C x push origin main'
  [ "$output" = $'push\t/abs/rel/x\torigin main' ]
  calls 'cd a; cd /b; git -C /c commit'
  [ "$output" = $'commit\t/c\t' ]
  calls 'pushd sub && git commit'
  [ "$output" = $'commit\tsub\t' ]
  calls 'command cd -P "my dir" && git commit'
  [ "$output" = $'commit\tmy dir\t' ]
  calls 'git status; cd sub; git commit'
  [ "${lines[0]}" = $'status\t\t' ]
  [ "${lines[1]}" = $'commit\tsub\t' ]
}

@test "a cd in eval stays; in bash -c or in the background it does not" {
  calls 'eval cd sub && git commit'
  [ "$output" = $'commit\tsub\t' ]
  calls 'bash -c "cd sub && git commit" && git push'
  [ "${lines[0]}" = $'commit\tsub\t' ]
  [ "${lines[1]}" = $'push\t\t' ]
  calls 'cd a && git commit & git push'
  [ "${lines[0]}" = $'commit\ta\t' ]
  [ "${lines[1]}" = $'push\t\t' ]
}

@test "git log --grep commit is a log, not a commit" {
  calls 'git log --grep commit'
  [ "$output" = $'log\t\t--grep commit' ]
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

@test "an alias that runs a shell command is read inside" {
  make_repo
  git config alias.sh '!git commit'
  git config alias.git '!git'
  git config alias.loop '!git loop'
  expect 'commit||-m a b' 'git sh -m "a b"' "$REPO"
  mkdir sub
  expect 'commit|sub|-m x' 'git -C sub git commit -m x' "$REPO"
  expect '?' 'git loop' "$REPO"
}

@test "an expansion or a pattern in cd, pushd or -C: the folder is ?" {
  expect 'commit|?|-m a' 'cd "$x" && git commit -m a'
  expect 'commit|?|' 'cd $x/b && git commit'
  expect 'commit|?|' 'cd ${x} && git commit'
  expect 'commit|?|' 'cd "${x:-a b}" && git commit'
  expect 'commit|?|' 'pushd "$x" && git commit'
  expect 'commit|?|' 'git -C "$x" commit'
  expect 'commit|?|' 'git -C /a -C "$x" commit'
  expect 'commit|?|' 'cd "$(pwd)/a" && git commit'
  expect 'commit|?|' 'cd `pwd` && git commit'
  expect 'commit|?|' 'cd a* && git commit'
  expect 'commit|?|' 'cd a? && git commit'
  expect 'commit|?|' 'cd [ab] && git commit'
  expect 'commit|?|' 'cd a/{b,c} && git commit'
  expect 'commit|?|' 'cd @(a|b) && git commit'
  expect 'commit|?|' 'cd a/$((1+2)) && git commit'
}

@test "a cd that depends on the past of the shell: the folder is ?" {
  expect 'commit|?|' 'cd - && git commit'
  expect 'commit|?|' 'popd && git commit'
  expect 'commit|?|' 'pushd && git commit'
  expect 'commit|?|' 'cd ~joel && git commit'
  expect 'commit|?|' 'cd a b && git commit'
}

@test "a later cd to an absolute folder makes it known again; a relative one does not" {
  expect 'commit|/r|' 'cd "$x"; cd /r && git commit'
  expect 'commit|/r|' 'cd "$x"; git -C /r commit'
  expect 'commit|?|' 'cd "$x"; cd r && git commit'
  expect 'commit|?|' 'cd "$x"; git -C r commit'
  expect $'push||\ncommit|?|\nlog|/r|' 'git push; cd "$x"; git commit; cd /r; git log'
}

@test "folders that are known: home, quoted signs, cd || exit 1" {
  export HOME=/home/me
  expect 'commit|/home/me|' 'cd && git commit'
  expect 'commit|/home/me|' 'cd ~ && git commit'
  expect 'commit|/home/me/p|' 'cd ~/p && git commit'
  expect 'commit|/home/me/p|' 'git -C ~/p commit'
  expect 'commit|/a$b|' "cd '/a\$b' && git commit"
  expect 'commit|/a$b*|' 'cd "/a\$b*" && git commit'
  expect 'commit|/a*|' 'cd /a\* && git commit'
  expect 'commit|~/p|' "cd '~/p' && git commit"
  expect 'commit||' 'cd "" && git commit'
  expect 'commit|/r|' 'cd /r || exit 1; git commit'
  expect 'commit|/r|' 'cd /r || { echo no; exit 1; }; git commit'
  expect 'commit|/r|' $'cd /r ||\n  exit 1\ngit commit'
}

@test "a cd in a pipeline or in a subshell does not move what comes after" {
  expect 'commit||' 'cd a | cat; git commit'
  expect 'commit||' 'ls | cd a; git commit'
  expect 'commit||' $'cd a |\n cat\ngit commit'
  expect 'commit|a|' 'cd a && ls | cat; git commit'
  expect 'commit||' '(cd "$x" && ls); git commit'
  expect 'commit||' 'd=$(cd "$x" && pwd); git commit'
  expect 'commit||' 'd="$(cd "$x" && pwd)"; git commit'
  expect 'commit||' 'd=`cd "$x" && pwd`; git commit'
  expect 'commit||' '{ cd a; ls; } | cat; git commit'
  expect $'commit|a|\npush||' '(cd a; git commit); git push'
  expect $'commit|b/a|\npush|b|' 'cd b; (cd a; git commit); git push'
}

@test "braces pass their cd on" {
  expect 'commit|/r|' '{ cd /r; git commit; }'
  expect 'commit|/r|' '{ cd /r; }; git commit'
  expect 'commit|/r|' $'{\n  cd /r\n} 2>/dev/null\ngit commit'
  expect 'commit|?|' '{ cd "$x"; } && git commit'
  expect 'commit||-m }' 'git commit -m }'
}

@test "a cd that may not have run: the folder after it is ?" {
  expect 'commit|?|' 'if [ -d a ]; then cd a; fi; git commit'
  expect 'commit|?|' 'if [ -d a ]; then cd a; else cd b; fi; git commit'
  expect 'commit|/r|' 'if [ -d a ]; then cd /r; else cd /r; fi; git commit'
  expect 'commit|/r|' 'if ! cd /r; then exit 1; fi; git commit'
  expect $'commit|a|\npush|b|' 'if [ -d a ]; then cd a; git commit; else cd b; git push; fi'
  expect 'commit|?|' 'for d in a b; do cd a; done; git commit'
  expect 'commit|?|' 'cd a || cd b; git commit'
  expect 'commit||' 'cd /r || git commit'
  expect 'commit|?|' 'f() { cd a; }; f; git commit'
  expect $'commit|a|\npush|b|\nlog|?|' \
    'case $x in a) cd a; git commit ;; b) cd b; git push ;; esac; git log'
  expect 'commit|?|' 'case $x in a) cd a ;& b) git commit ;; esac'
}

@test "a commit inside ( ), \$( ), backticks, if, for, while and case comes out once" {
  expect 'commit||-m x' '(git commit -m x)'
  expect 'commit||-m x' 'x=$(git commit -m x)'
  expect 'commit||-m x' 'x="$(git commit -m x)"'
  expect 'commit||-m x' 'x=`git commit -m x`'
  expect 'commit||-m x y' 'echo "`git commit -m "x y"`"'
  expect 'commit||' 'if true; then git commit; fi'
  expect 'commit||' 'if git commit; then echo; fi'
  expect 'commit||' 'if a; then b; elif c; then d; else git commit; fi'
  expect 'commit||' 'for i in a; do git commit; done'
  expect 'commit||' $'for i in git commit\ndo\n  git commit\ndone'
  expect 'commit||' 'for ((i = 0; i < 3; i++)); do git commit; done'
  expect 'commit||' 'while read -r f; do git commit; done < list'
  expect 'commit||' 'until git commit; do sleep 1; done'
  expect 'commit||' 'ls | while read -r f; do git commit; done'
  expect 'commit||' 'case $x in a|b) git commit ;; *) ls ;; esac'
  expect 'commit||' $'case $x in\n  (a) ls ;;\n  *)\n    git commit\nesac'
  expect 'commit||' '{ git commit; }'
  expect 'commit||' 'f() { git commit; }; f'
  expect 'commit||' $'function f {\n  git commit\n}'
  expect 'commit||' 'f () (git commit)'
  expect 'commit||' 'diff <(git commit) b'
  expect 'commit||' '! git commit'
  expect 'commit||' 'time (git commit)'
  expect $'commit||\npush||' '((git commit); git push)'
  expect $'log||\ncommit||-m $()' 'git commit -m "$(git log)"'
  expect 'commit|?|' 'cd "$x" && (git commit)'
}

@test "a word that only looks like a reserved one is an argument" {
  expect 'commit||' 'echo if; git commit'
  expect 'commit||' 'echo case x in; git commit'
  expect 'commit||' 'echo { ( ls ); git commit'
  expect 'commit||-m done' 'for i in a; do git commit -m done; done'
}

@test "behind an unknown program, git without quotes is a call in the folder of that point" {
  expect 'commit|/w|' 'cd /w && timeout 60 git commit'
  expect 'commit|?|' 'cd "$x" && timeout 60 git commit'
  expect 'commit|/r|' 'timeout 60 git -C /r commit'
  expect 'commit||' 'ls | xargs git commit'
  expect 'commit||' 'sudo /usr/bin/git commit'
  expect 'commit||' 'echo git commit'
  expect 'commit||' 'time -f %e git commit'
  expect $'add||. ; -exec git commit ;\ncommit||;' 'find . -exec git add . \; -exec git commit \;'
  expect 'commit||' 'timeout 60 bash -c "git commit"'
  expect 'commit|/r|' 'env -C /r git commit'
  expect 'commit|?|' 'env -C "$x" git commit'
}

@test "inside a quoted argument it is text, but not in bash, sh and zsh -c" {
  expect '' 'grep -rn "git commit" skills/'
  expect '' "flock f -c 'git commit'"
  expect 'commit||' 'zsh -c "git commit"'
  expect 'commit||' 'bash -lc "git commit"'
  expect 'commit|?|' 'bash -c "cd $x && git commit"'
  # Here $x has its value before bash reads the single quotes.
  expect 'commit|?|' "bash -c \"cd '\$x' && git commit\""
  expect 'commit|/a$b|' "bash -c 'cd \"/a\\\$b\" && git commit'"
  expect $'add||.\ncommit||' "bash -c \$'git add .\\ngit commit'"
}

@test "other calls and other words do not become a commit" {
  expect 'log|?|--grep commit --since $()' 'git -C "$x" log --grep commit --since "$(date +%F)"'
  expect '' 'cd "$x" && ls'
  expect '' 'echo $(date) `date` ${x:-$(date)}'
  expect 'commit||-m $()' 'git commit -m "$(date)"'
  expect '' '[[ "$x" == "git commit" && ( $y =~ ^(a|b) || $z < c ) ]]'
  expect '' 'x=(git commit)'
}

@test "the body of a here-doc is text" {
  local body=$'cd "$dir"\ngit commit\nit\'s $(a `b "c\n'
  expect 'commit||-m a' "cat > f <<'EOF'"$'\n'"${body}EOF"$'\ngit commit -m a'
  expect 'commit||-m a' "cat > f <<\"EOF\""$'\n'"${body}EOF"$'\ngit commit -m a'
  expect 'commit||-m a' 'cat > f <<\EOF'$'\n'"${body}EOF"$'\ngit commit -m a'
  expect 'commit||-m a' 'cat > f <<EOF'$'\n'"${body}EOF"$'\ngit commit -m a'
  expect 'commit||-m a' 'cat <<EOF > f'$'\n'"${body}EOF"$'\ngit commit -m a'
  expect 'commit||-m a' 'cat > f <<-EOF'$'\n\tit\'s\n\tgit commit\n  EOF\n\tEOF\ngit commit -m a'
  expect 'commit||-m a' 'cat <<A <<B'$'\n'"${body}A"$'\n'"${body}B"$'\ngit commit -m a'
  expect 'commit||-m a' 'cat <<A; cat <<-B'$'\n'"${body}A"$'\n'"${body}"$'\tB\ngit commit -m a'
  expect 'commit|?|' "cat > f <<'EOF'"$'\n'"${body}EOF"$'\ncd "$x" && git commit'
  expect $'add||f\ncommit||' "cat > f <<'EOF' && git add f"$'\n'"${body}EOF"$'\ngit commit'
  expect 'commit||' $'if a; then\n  cat <<EOF\nit\'s\nEOF\nfi\ngit commit'
  expect 'commit||' $'(cat <<EOF)\nit\'s\nEOF\ngit commit'
}

@test "the end of a here-doc: alone in its line, joined by a backslash, or never" {
  expect 'commit||' $'cat <<EOF\n EOF\nEOF \nxEOF\nit\'s\nEOF\ngit commit'
  expect 'commit||' $'cat <<EOF\na\\\nEOF\nit\'s\nEOF\ngit commit'
  expect 'commit||' $'cat <<\'EOF\'\na\\\nEOF\ngit commit'
  expect 'commit||' $'git commit\ncat <<EOF\nit\'s\ngit push'
  expect 'commit||' $'git commit; cat <<EOF'
  expect 'commit||-m a' $'cat <<\'\'\nit\'s\n\ngit commit -m a'
}

@test "a here-doc that goes to a shell is read" {
  expect 'commit||-m x' $'bash <<\'EOF\'\ngit commit -m x\nEOF'
  expect 'commit||-m x' $'sh <<EOF\ngit commit -m x\nEOF'
  expect 'commit||-m x' $'cat <<EOF | bash\ngit commit -m x\nEOF'
  expect 'commit||-m x' $'cat <<EOF | sed s/a/b/ | bash -s -- a\ngit commit -m x\nEOF'
  expect 'commit||-m x' $'cat <<EOF |\ngit commit -m x\nEOF\nbash'
  expect 'commit||-m x' $'{\ncat <<EOF\ngit commit -m x\nEOF\n} | bash'
  expect 'commit||-m x' $'cat <<EOF | (bash)\ngit commit -m x\nEOF'
  expect 'commit||-m x' $'timeout 60 bash <<EOF\ngit commit -m x\nEOF'
  expect 'commit|/w|' $'cd /w && bash <<EOF\ngit commit\nEOF'
  expect 'commit|?|' $'bash <<EOF\ncd \'$x\'\ngit commit\nEOF'
  expect 'commit|$x|' $'bash <<\'EOF\'\ncd \'$x\'\ngit commit\nEOF'
  expect $'commit|a|\npush||' $'bash <<EOF\ncd a; git commit\nEOF\ngit push'
  expect '' $'cat <<EOF; ls | bash\ngit commit -m x\nEOF'
  expect '' $'bash run.sh <<EOF\ngit commit -m x\nEOF'
  expect 'commit||' 'bash <<< "git commit"'
  expect '' 'cat <<< "git commit"'
}

@test "a commit message in \"\$(cat <<'EOF' ... EOF)\" is text" {
  local msg=$'Title\n\npantalla de 15" nueva\nit\'s\n(a\nb)\na `tick\ncd "$x"\n$(no\n'
  local want=$'commit||-m $()\npush||'
  expect "$want" $'git commit -m "$(cat <<\'EOF\'\n'"${msg}"$'EOF\n)" && git push'
  expect "$want" $'git commit -m "$(cat <<\'EOF\'\n'"${msg}"$'EOF)" && git push'
  expect "$want" $'git commit -m "$(cat <<EOF\n'"${msg}"$'EOF\n)" && git push'
  expect 'commit|?|-m $()' $'cd "$x" && git commit -m "$(cat <<\'EOF\'\n'"${msg}"$'EOF\n)"'
  expect $'commit||-F - -m $()\npush||' $'git commit -F - -m "$(cat <<A\n'"${msg}"$'A\n)" <<B\n'"${msg}"$'B\ngit push'
}

@test "what is never closed gives ? first" {
  expect $'?\ncommit||-m abierta' 'git commit -m "abierta'
  calls "git commit -m 'abierta"
  [ "${lines[0]}" = "?" ]
  calls 'git commit -m "$(date"'
  [ "${lines[0]}" = "?" ]
  calls '(git commit'
  [ "${lines[0]}" = "?" ]
  calls 'git commit `date'
  [ "${lines[0]}" = "?" ]
  calls 'git commit ${x'
  [ "${lines[0]}" = "?" ]
  calls 'a=(b; git commit'
  [ "${lines[0]}" = "?" ]
  calls '[[ a; git commit'
  [ "${lines[0]}" = "?" ]
  calls "bash -c \"echo 'a\"; git commit"
  [ "${lines[0]}" = "?" ]
  calls $'git commit -m "$(cat <<EOF\na\n)"'
  [ "${lines[0]}" = "?" ]
}

@test "8 levels of nesting are read; 9 give ? first" {
  local cmd='git commit' sub='git commit' i
  for i in 1 2 3 4 5 6 7 8; do
    printf -v cmd 'bash -c %q' "$cmd"
    sub="echo \$($sub)"
  done
  expect 'commit||' "$cmd"
  expect 'commit||' "$sub"
  printf -v cmd 'bash -c %q' "$cmd"
  expect '?' "$cmd"
  calls "($sub)"
  [ "${lines[0]}" = "?" ]
}

@test "parentheses and signs that are not commands do not end or open anything" {
  expect 'commit||' 'x=$(case $y in a) echo 1 ;; (b) echo 2 ;; esac); git commit'
  expect 'commit||' 'x="$(case $y in a) echo "1)" ;; esac)"; git commit'
  expect 'commit||' 'echo $((1+2)) $(( (3 << 4) * 2 )) && git commit'
  expect 'commit||' '(( x << 2 )); git commit'
  expect 'commit||' 'if ((x > 1)); then git commit; fi'
  expect 'commit||' 'cat <<< "a" && git commit'
  expect 'commit||' $'cat <<<EOF\ngit commit'
  expect 'commit||' $'ls # it\'s (a "b\ngit commit'
  expect 'commit||' $'x=$(ls # it\'s a )\n); git commit'
  expect 'commit||' $'a=(b # it\'s )\n "c)" $(d)); git commit'
  expect 'commit||' 'a=(); git commit'
  expect 'commit||' 'echo ${x%\}} "${x%'"'}'"'}" ${x:-"}"} ${#x} $# && git commit'
  expect 'commit||' 'echo "${x:-it'"'"'s}" && git commit'
  expect 'commit||' 'ls !(a|b) && git commit'
  expect 'commit||' '[[ $x =~ ^[^)]*$ ]] && git commit'
  expect 'commit||' 'ls &> out & git commit'
  expect 'commit||' $'ls && \\\n  git commit'
}

@test "a here-doc of 75 KB is read in under 5 s" {
  local line body
  printf -v line "cd \"\$dir\" && git commit -m 'it' # %60s" x
  printf -v body '%s\n' "$(for ((i = 0; i < 800; i++)); do printf '%s\n' "$line"; done)"
  [ "${#body}" -ge 75000 ]
  SECONDS=0
  expect 'commit||-m a' "cat > f <<'EOF'"$'\n'"${body}EOF"$'\ngit commit -m a'
  expect $'commit||-m $()\npush||' $'git commit -m "$(cat <<\'EOF\'\n'"${body}"$'EOF\n)" && git push'
  [ "$SECONDS" -lt 5 ]
  SECONDS=0
  calls $'bash <<\'EOF\'\n'"${body}"$'EOF\ngit commit -m a'
  echo "read as commands in $SECONDS s"
  [ "${#lines[@]}" -eq 801 ]
}
