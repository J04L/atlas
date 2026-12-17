#!/usr/bin/env bash
# What atlas's checks (control/checks/) share: which branch is the main one,
# whether some commits bring the design of a feature, whether the person already
# said yes, and the two messages an order is stopped with. Source it; it has no
# side effects and does not change shell options.
#
# The messages are read by an agent that has never seen this code, at the moment
# its order fails: they say all it needs to go on.

# Prints the name of the main branch: `base` in .claude/atlas.json, or main if it
# does not say. Like the git wrapper, it looks in the worktree and, if the file is
# not there, in the main folder of the repo.
# Returns 2 if jq is missing and 3 if the file cannot be read, without printing
# anything: taking main for granted would leave another main branch unprotected.
atlas_control_base() {
  local common="" root="" file base
  command -v jq >/dev/null 2>&1 || return 2
  # In this order, because inside .git the second one fails after the first has
  # been printed.
  {
    IFS= read -r common
    IFS= read -r root
  } < <(git rev-parse --path-format=absolute --git-common-dir --show-toplevel 2>/dev/null)
  file="$root/.claude/atlas.json"
  [ -f "$file" ] || file="${common%/.git}/.claude/atlas.json"
  if [ -f "$file" ]; then
    base="$(jq -r '.base // empty' "$file" 2>/dev/null)" || return 3
  fi
  printf '%s\n' "${base:-main}"
}

# Success if the order carries the mark, which lets it through whatever the check
# would say. Only with 1: another hook (scripts/hooks/approval.sh) asks the person
# when it sees the mark in Claude's order.
atlas_control_allowed() {
  [ "${ATLAS_TO_MAIN-}" = 1 ]
}

# atlas_brings_design <commit> <excluded commit>...
# Success if some commit of the history of the first one, and not in the history
# of the excluded ones, touches .atlas/. With none excluded, the whole history
# counts. Returns 1 if none does and 2 if the history cannot be read.
# Call it from the root of the worktree, where git runs the hooks.
atlas_brings_design() {
  local commit="$1" found
  shift
  # --full-history because atlas closes a feature with a merge that leaves the
  # folder out: without it git follows only the side that never had the folder and
  # does not see the commits of the design.
  found="$(git rev-list --full-history --max-count=1 "$commit" ${@/#/^} -- .atlas 2>/dev/null)" || return 2
  [ -n "$found" ]
}

# atlas_stop_feature <what was stopped> <example order, with the mark>
# The message for an order that takes a feature to the main branch: offers the mark.
atlas_stop_feature() {
  cat >&2 <<EOF
atlas: stopped $1, because it takes a feature into the main branch: it brings commits that touch .atlas/, where atlas keeps the design of each feature.
Repeat the order only if the person wants this feature in the main branch, with ATLAS_TO_MAIN=1 right before git. For example:
  $2
atlas will then ask them, so you do not need to ask them before. If they did not ask for it, leave the main branch as it is and go on in the branch of the feature.
EOF
}

# atlas_stop_fix <what was stopped> <fix>
# The message for an order that could not be checked. It does not offer the mark,
# because there is something to fix and nothing to ask the person.
atlas_stop_fix() {
  cat >&2 <<EOF
atlas: stopped $1, because atlas could not check whether it takes a feature into the main branch.
$2
EOF
}
