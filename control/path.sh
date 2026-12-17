#!/usr/bin/env bash
# Takes atlas's control back out of an environment: the folder of the git
# wrapper out of a PATH, and the setting of atlas's hooks out of
# GIT_CONFIG_COUNT. Source it; it has no side effects and does not change shell
# options. It starts no other program, because it runs several times in every
# commit.

# Success if a folder of PATH holds an atlas wrapper, of this version of the
# plugin or another: a `git` that can run, with atlas's hook.sh next to the
# folder.
atlas_is_control_dir() {
  [ -x "$1/git" ] && [ -f "$1/../hook.sh" ]
}

# Prints the PATH given without atlas's wrapper folders. The rest stays the same
# and in the same order, empty entries (the current folder) included.
atlas_path_without_control() {
  local rest="$1:" dir out=""
  while [ -n "$rest" ]; do
    dir="${rest%%:*}"
    rest="${rest#*:}"
    atlas_is_control_dir "${dir:-.}" || out+="$dir:"
  done
  printf '%s\n' "${out%:}"
}

# Removes from the environment the core.hooksPath that the wrapper added, and
# what went with it. The other settings of GIT_CONFIG_COUNT stay, renumbered if
# they came after it.
atlas_remove_setting() {
  local count="${GIT_CONFIG_COUNT:-}" i=0 kept=0 key value
  unset ATLAS_PROJECT_HOOKS ATLAS_PROJECT_ROOT
  case "$count" in '' | *[!0-9]*) return 0 ;; esac
  count=$((10#$count))
  while [ "$i" -lt "$count" ]; do
    key="GIT_CONFIG_KEY_$i"
    value="GIT_CONFIG_VALUE_$i"
    # Atlas's is told by where it points, so a core.hooksPath that somebody
    # else put there stays.
    if [ "${!key-}" != core.hooksPath ] || ! atlas_is_control_dir "${!value-}/../bin"; then
      if [ "$i" -ne "$kept" ]; then
        export "GIT_CONFIG_KEY_$kept=${!key-}" "GIT_CONFIG_VALUE_$kept=${!value-}"
      fi
      kept=$((kept + 1))
    fi
    i=$((i + 1))
  done
  [ "$kept" -lt "$count" ] || return 0
  i="$kept"
  while [ "$i" -lt "$count" ]; do
    unset "GIT_CONFIG_KEY_$i" "GIT_CONFIG_VALUE_$i"
    i=$((i + 1))
  done
  if [ "$kept" -eq 0 ]; then unset GIT_CONFIG_COUNT; else export GIT_CONFIG_COUNT="$kept"; fi
}
