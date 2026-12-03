#!/usr/bin/env bash
# PostToolUse hook on Edit and Write: with a design in progress, formats the
# edited file with the project's "format" command so `check` does not fail
# later. Never blocks the edit: it always exits 0.

HOOK_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$HOOK_DIR/lib.sh"

WAIT_LIMIT=540

atlas_read_input
[ "$ATLAS_HAS_JQ" = 1 ] || exit 0

file="$(atlas_field '.tool_input.file_path')"
[ -n "$file" ] || exit 0
cwd="$(atlas_field '.cwd')"
[ -n "$cwd" ] || cwd="$PWD"
case "$file" in /*) ;; *) file="$cwd/$file" ;; esac

dir="$(dirname "$file")"
[ -d "$dir" ] || dir="$cwd"
root="$(atlas_repo_root "$dir")"
[ -n "$root" ] || exit 0
[ -n "$(atlas_design_dir "$root")" ] || exit 0

abs="$(realpath -m "$file" 2>/dev/null)" || exit 0
root="$(realpath "$root" 2>/dev/null)" || exit 0
case "$abs" in "$root"/*) ;; *) exit 0 ;; esac
rel="${abs#"$root"/}"

case "$rel" in .atlas/*) exit 0 ;; esac

format="$(atlas_config "$root" format)" || exit 0
case "$format" in "" | null) exit 0 ;; esac

while IFS= read -r g; do
  [ -n "$g" ] || continue
  re="$(atlas_glob_regex "$g")"
  if [[ $rel =~ $re ]]; then exit 0; fi
done < <(jq -r '(.skip // []) | if type == "array" then .[] else . end | strings' "$root/.claude/atlas.json" 2>/dev/null)

# A task worktree may still be installing the formatter.
if atlas_in_worktree "$root"; then
  prepare="$(git -C "$root" rev-parse --absolute-git-dir 2>/dev/null)/atlas/prepare"
  waited=0
  while [ -f "$prepare" ]; do
    state="$(cat "$prepare" 2>/dev/null)"
    case "$state" in
      running)
        [ "$waited" -lt "$WAIT_LIMIT" ] || exit 0
        sleep 1
        waited=$((waited + 1))
        ;;
      ok) break ;;
      *) exit 0 ;;
    esac
  done
fi

quoted="$(printf '%q' "$abs")"
cmd="${format//\{file\}/$quoted}"
(cd "$root" && bash -c "$cmd" </dev/null >/dev/null 2>&1)
exit 0
