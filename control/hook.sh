#!/usr/bin/env bash
# What every hook of control/hooks/ runs (they source it, see control/stub).
# First atlas's check for that hook, if there is one, and then the project's own
# hook, the one git would have run without atlas.
#
# Receives: the hook's name in $0; its arguments and its input, as git gives
# them; and from the git wrapper (control/bin/git), ATLAS_PROJECT_HOOKS, the
# folder of the project's hooks, and ATLAS_PROJECT_ROOT, the root of the worktree
# where the order was given.
# Returns: 1 if the check says no, and then the project's hook does not run;
# otherwise, what the project's hook returns (0 if there is none).
#
# A check is a file control/checks/<hook name>.sh that defines atlas_check. It
# gets the hook's arguments, and the hook's input in ATLAS_STDIN exactly as git
# wrote it, with its final newline. It runs in a subshell, so what it changes
# (folder, variables) does not reach the project's hook.
#
# git runs some hooks several times per commit: do not call git here, nor
# anything else that is not needed.

ATLAS_HOOK="${0##*/}"
ATLAS_CONTROL="${BASH_SOURCE[0]%/*}"
. "$ATLAS_CONTROL/path.sh"

# A relative folder stays relative: git runs the hook in the root of the worktree
# concerned, which is where it has to be looked for. It can also be empty on
# purpose (`core.hooksPath=`), and then this gives /<hook name>, as git does.
ATLAS_OWN_HOOK=""
if [ -n "${ATLAS_PROJECT_HOOKS+set}" ]; then
  ATLAS_OWN_HOOK="$ATLAS_PROJECT_HOOKS/$ATLAS_HOOK"
  # Except for post-checkout: `git worktree add` runs it inside the new worktree,
  # but takes it from the one where the order was given. The new one may not even
  # have it, because husky leaves its folder out of git. The other hooks of that
  # same order do come from the new worktree, so this is for post-checkout alone;
  # in any other order both folders are the same.
  if [ "$ATLAS_HOOK" = post-checkout ] && [ -n "${ATLAS_PROJECT_ROOT-}" ]; then
    case "$ATLAS_OWN_HOOK" in
      /*) ;;
      *) ATLAS_OWN_HOOK="$ATLAS_PROJECT_ROOT/$ATLAS_OWN_HOOK" ;;
    esac
  fi
fi

# From here on git answers as it would without atlas, to the check and to the
# project's hook.
atlas_remove_setting

unset ATLAS_STDIN
if [ -f "$ATLAS_CONTROL/checks/$ATLAS_HOOK.sh" ]; then
  case "$ATLAS_HOOK" in
    # Only the hooks that get input: reading it in another could wait forever.
    pre-push | reference-transaction | post-rewrite) IFS= read -r -d '' ATLAS_STDIN ;;
  esac
  (
    . "$ATLAS_CONTROL/checks/$ATLAS_HOOK.sh"
    atlas_check "$@"
  ) || exit 1
fi

# Like git, a hook without execute permission does not run.
[ -f "$ATLAS_OWN_HOOK" ] && [ -x "$ATLAS_OWN_HOOK" ] || exit 0
if [ -n "${ATLAS_STDIN+set}" ]; then
  # The input is already read: give it again.
  exec "$ATLAS_OWN_HOOK" "$@" < <(printf '%s' "$ATLAS_STDIN" 2>/dev/null)
fi
exec "$ATLAS_OWN_HOOK" "$@"
