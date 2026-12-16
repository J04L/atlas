#!/usr/bin/env bash
# SessionStart hook: puts the folder of atlas's git wrapper (<plugin>/control/bin)
# first in PATH for the Bash commands of Claude's session, and not in the
# person's own terminal. It does it by adding one line to CLAUDE_ENV_FILE, which
# Claude Code loads in the shell before every command. Without that variable it
# does nothing. It never blocks: always exits 0, and prints nothing.
#
# It works in every session (with or without .claude/atlas.json, with no repo,
# without jq): the wrapper is the one that looks, on each order, at whether the
# project uses atlas. Other hooks' lines in the file stay: it only adds.
#
# The line it adds takes the folder out of PATH wherever it is and puts it
# first, so after loading any number of times, or the files of several runs of
# the hook (resume and compact run it again, on the same file or on another),
# the folder is in PATH once and first. If another version's folder was there,
# this one goes before it. What cannot be guaranteed: if a file written by an
# older version is loaded after this one's, that older line puts its own folder
# first. Even so, `git` is always an atlas wrapper, and the wrappers skip
# atlas's folders when they look for the real git, so there is no loop.
#
# The line is light and leaves nothing behind: it uses no variables and no
# functions, prints nothing, works in bash and zsh, and gives no error under
# set -eu. If the folder no longer exists, PATH just has an entry that leads
# nowhere and the commands keep working.

. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

main() {
  local root dir q="'" quoted line
  [ -n "${CLAUDE_ENV_FILE:-}" ] || return 0
  root="$(atlas_plugin_root)" || return 0
  [ -n "$root" ] || return 0
  dir="$root/control/bin"
  # Single-quoted for the shell that will load it.
  quoted="'${dir//$q/$q\\$q$q}'"
  line="while case :\$PATH: in *:${quoted}:*) :;; *) false;; esac; do PATH=:\$PATH:; PATH=\${PATH%%:${quoted}:*}:\${PATH#*:${quoted}:}; PATH=\${PATH#:}; PATH=\${PATH%:}; done; PATH=${quoted}\${PATH:+:\$PATH}"
  printf '%s\n' "$line" >>"$CLAUDE_ENV_FILE" 2>/dev/null
  return 0
}

main >/dev/null 2>&1
exit 0
