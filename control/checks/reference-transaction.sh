#!/usr/bin/env bash
# The check of reference-transaction: stops any order that brings into the local
# main branch commits that touch .atlas/ and that are neither in it nor in the
# main branch of a remote. ../hook.sh sources it and calls atlas_check.
#
# Receives: the state of the transaction in $1, and in ATLAS_STDIN one line per
# ref that is about to move: <old value> <new value> <ref name>.
# Returns: 1 if the order has to stop, with the reason in stderr.
#
# git runs this hook several times per commit: what does not touch a branch that
# matters ends before calling git or jq, and before loading lib.sh.

# Success if the commit given is the merge that is halfway in this worktree, so
# `git commit` would do it again. MERGE_HEAD alone does not say it: the order can
# move the main branch while another branch has a merge halfway.
atlas_is_pending_merge() {
  local head
  head="$(git rev-parse --verify -q MERGE_HEAD)" || return 1
  case " $(git rev-parse "$1^@" 2>/dev/null | tr '\n' ' ') " in
    *" $head "*) ;;
    *) return 1 ;;
  esac
}

# Prints an order to show where the mark goes. git only says which one it is
# running for a merge and a pull. If that has anything unusual it is not printed:
# it would need quotes, or it is an address, which can carry a password.
atlas_example() {
  local order="${GIT_REFLOG_ACTION-}"
  case "$order" in
    *[!A-Za-z0-9._/\ -]*) order="" ;;
    'merge '* | 'pull '*) ;;
    *) order="" ;;
  esac
  printf 'ATLAS_TO_MAIN=1 git %s\n' "${order:-<the rest of the order, as it was>}"
}

# atlas_undo <branch>
# How to leave things as they were when no merge can be ended with a commit. The
# hook does not know what the order will leave behind, but `git status` does.
atlas_undo() {
  cat >&2 <<EOF
The order may have stopped halfway. Before you repeat it or go on with something else, leave things as they were, according to what \`git status\` shows:
- a rebase of $1 in progress: \`git rebase --abort\`.
- $1 with a merge in progress: \`git merge --abort\`.
- neither, but the order left changes staged: \`git reset --merge\`. It also discards whatever was staged before the order, and it is not for a stopped \`git commit\`, which only has to be repeated.
EOF
}

atlas_check() {
  local old new ref i branch base no_base=0 found what fix pending
  local commits=() branches=() remote_commits=() remote_refs=() known

  [ "$1" = prepared ] || return 0
  case "$ATLAS_STDIN" in *' refs/heads/'*) ;; *) return 0 ;; esac
  while IFS=' ' read -r old new ref; do
    # All zeros: the ref is being deleted, and that brings nothing.
    case "$new" in *[!0]*) ;; *) continue ;; esac
    case "$ref" in
      refs/heads/atlas/* | refs/heads/worktree-agent-*) ;;
      refs/heads/*) commits+=("$new"); branches+=("${ref#refs/heads/}") ;;
      refs/remotes/*)
        case "$new" in ref:*) continue ;; esac
        remote_commits+=("$new"); remote_refs+=("${ref#refs/remotes/}")
        ;;
    esac
  done < <(printf '%s' "$ATLAS_STDIN")
  [ "${#branches[@]}" -gt 0 ] || return 0

  . "$ATLAS_CONTROL/lib.sh"
  ! atlas_control_allowed || return 0
  base="$(atlas_control_base)" || no_base=$?

  for ((i = 0; i < ${#branches[@]}; i++)); do
    branch="${branches[i]}"
    # Not knowing which one is the main branch, any of them can be.
    [ "$no_base" -ne 0 ] || [ "$branch" = "$base" ] || continue
    new="${commits[i]}"
    case "$new" in
      # The branch becomes another name for that one. If that one does not exist
      # it brings nothing.
      ref:*) new="$(git rev-parse --verify -q "${new#ref:}")" || continue ;;
    esac

    # What the branch has now is asked to git, because the old value of the input
    # is often all zeros. The remotes' new values count too: `git fetch origin
    # main:main` moves both at once. And nothing else is excluded, not even what
    # is already pushed: with both parents of a close excluded, git would compare
    # it with each of them and count it as a change of .atlas/.
    known="$(git for-each-ref --format='%(objectname)' "refs/heads/$branch" "refs/remotes/*/$branch" 2>/dev/null)"
    for ((ref = 0; ref < ${#remote_refs[@]}; ref++)); do
      # Without the name of the remote: origin/atlas/main is not its main branch.
      [ "${remote_refs[ref]#*/}" != "$branch" ] || known+=" ${remote_commits[ref]}"
    done

    found=0
    atlas_brings_design "$new" $known || found=$?
    [ "$found" -ne 1 ] || continue
    what="the order that moves $branch to commit ${new:0:12}"
    pending=0
    ! atlas_is_pending_merge "$new" || pending=1

    case "$found:$no_base" in
      0:0)
        if [ "$pending" -eq 1 ]; then
          atlas_stop_feature "$what" "ATLAS_TO_MAIN=1 git commit"
          echo "The merge is halfway and nothing is lost: that commit ends it. If the person does not want it, \`git merge --abort\` leaves things as they were before the merge." >&2
        else
          atlas_stop_feature "$what" "$(atlas_example)"
          atlas_undo "$branch"
        fi
        return 1
        ;;
      *:2) fix="jq is missing, and without it atlas cannot read in .claude/atlas.json which one is the main branch. Install jq and repeat the order." ;;
      *:0) fix="The history of commit ${new:0:12} cannot be read: something is missing or damaged in this repo. Run \`git fsck\` to see what, repair it and repeat the order." ;;
      *) fix=".claude/atlas.json, which says which one is the main branch, cannot be read. Run \`jq . .claude/atlas.json\` to see what is wrong, fix it and repeat the order." ;;
    esac
    atlas_stop_fix "$what" "$fix"
    if [ "$pending" -eq 1 ]; then
      echo "The merge is halfway and nothing is lost: once that is fixed, \`git commit\` ends it. To give it up, \`git merge --abort\` leaves things as they were before the merge." >&2
    else
      atlas_undo "$branch"
    fi
    return 1
  done
}
