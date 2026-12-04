#!/usr/bin/env bash
# PostToolUse hook for ExitPlanMode: when the person approves the plan, copy
# it to <design dir>/plan.md so it travels with the branch. Does not commit.
# Always exits 0; outside a design (or without jq) it writes nothing.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

atlas_read_input
[ "$ATLAS_HAS_JQ" = 1 ] || exit 0

cwd="$(atlas_field '.cwd')"
[ -n "$cwd" ] || cwd="$PWD"
root="$(atlas_repo_root "$cwd")" || exit 0
[ -n "$root" ] || exit 0
design="$(atlas_design_dir "$root")"
[ -n "$design" ] || exit 0
[ -d "$root/$design" ] || exit 0

target="$root/$design/plan.md"
tmp="$target.tmp.$$"

# Plan text first (jq -j: exact, no trailing newline added); else the file.
has_plan="$(atlas_field '(.tool_input.plan // .tool_response.plan) | select(type == "string" and length > 0) | "y"')"
if [ -n "$has_plan" ]; then
  printf '%s' "$ATLAS_RAW" | jq -j '(.tool_input.plan // .tool_response.plan)' > "$tmp" 2>/dev/null || { rm -f "$tmp"; exit 0; }
else
  path="$(atlas_field '.tool_input.planFilePath // .tool_response.planFilePath // .tool_response.filePath // .tool_input.filePath')"
  [ -n "$path" ] && [ -f "$path" ] || exit 0
  cp -- "$path" "$tmp" 2>/dev/null || { rm -f "$tmp"; exit 0; }
fi
mv -f -- "$tmp" "$target" 2>/dev/null || rm -f "$tmp"
exit 0
