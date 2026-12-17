#!/usr/bin/env bash
# The check of pre-push: stops the push that takes to the remote's main branch
# commits that touch .atlas/ and that it does not have yet. ../hook.sh sources it
# and calls atlas_check.
#
# Receives: the name of the remote in $1 and its address in $2 (the same address
# in both if the push did not name a remote), and in ATLAS_STDIN one line per ref:
# <local ref> <local sha> <remote ref> <remote sha>.
# Returns: 1 if the push has to stop, with the reason in stderr.

. "$ATLAS_CONTROL/lib.sh"

atlas_check() {
  local remote="$1" base no_base=0 line rest local_ref local_sha remote_ref remote_sha branch name order what
  ! atlas_control_allowed || return 0
  base="$(atlas_control_base)" || no_base=$?
  # An address can carry a password: it is not printed.
  [ "$1" != "$2" ] || remote="<remote>"

  while IFS= read -r line; do
    # From the end, because the local ref is written as it was typed and can have
    # spaces (`git push origin ':/some text:main'`).
    remote_sha="${line##* }"; rest="${line% *}"
    remote_ref="${rest##* }"; rest="${rest% *}"
    local_sha="${rest##* }"; local_ref="${rest% *}"

    # All zeros: the branch is being deleted, and that brings nothing.
    case "$local_sha" in *[!0]*) ;; *) continue ;; esac
    case "$remote_ref" in refs/heads/*) ;; *) continue ;; esac
    branch="${remote_ref#refs/heads/}"
    if [ "$no_base" -eq 0 ]; then
      [ "$branch" = "$base" ] || continue
    else
      # Not knowing which one is the main branch, any of them can be, except the
      # ones of atlas's features.
      case "$branch" in atlas/*) continue ;; esac
    fi

    name="${local_ref#refs/heads/}"
    what="the push of $name (commit ${local_sha:0:12}) to $branch"
    # Another way to name a commit may need quotes in the example; its sha does not.
    case "$name" in *[!A-Za-z0-9._/-]*) name="${local_sha:0:12}" ;; esac
    order="$name:$branch"
    [ "$name" != "$branch" ] || order="$name"

    # All zeros: the remote does not have the branch, so the whole history counts.
    case "$remote_sha" in *[!0]*) ;; *) remote_sha="" ;; esac
    # With what that branch has in the remote, and not with everything already
    # pushed: the design is usually already there, in the branch of the feature.
    atlas_brings_design "$local_sha" $remote_sha
    case "$?:$no_base" in
      1:*) continue ;;
      0:0) atlas_stop_feature "$what" "ATLAS_TO_MAIN=1 git push $remote $order" ;;
      *:2) atlas_stop_fix "$what" "jq is missing, and without it atlas cannot read in .claude/atlas.json which one is the main branch. Install jq and repeat the order." ;;
      *:0)
        if [ -n "$remote_sha" ] && ! git cat-file -e "$remote_sha^{commit}" 2>/dev/null; then
          atlas_stop_fix "$what" "The last commit of $branch in the remote (${remote_sha:0:12}) is not in this repo. Run \`git fetch $remote $branch\` and repeat the order."
        else
          atlas_stop_fix "$what" "The history of commit ${local_sha:0:12} cannot be read: something is missing or damaged in this repo. Run \`git fsck\` to see what, repair it and repeat the order."
        fi
        ;;
      *) atlas_stop_fix "$what" ".claude/atlas.json, which says which one is the main branch, cannot be read. Run \`jq . .claude/atlas.json\` to see what is wrong, fix it and repeat the order." ;;
    esac
    return 1
  done < <(printf '%s' "$ATLAS_STDIN")
}
