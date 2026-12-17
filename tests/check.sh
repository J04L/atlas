#!/usr/bin/env bash
# Syntax check: bash -n on bin/, control/ and scripts/**/*.sh, jq empty on every JSON file.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() { echo "check: $1" >&2; exit 1; }

# In bin/ and control/ everything is bash, with or without extension.
for dir in bin control; do
  [ -d "$dir" ] || continue
  while IFS= read -r -d '' f; do
    bash -n "$f" || fail "syntax error in $f"
  done < <(find "$dir" -type f -print0)
done
if [ -d scripts ]; then
  while IFS= read -r -d '' f; do
    bash -n "$f" || fail "syntax error in $f"
  done < <(find scripts -type f -name '*.sh' -print0)
fi

command -v jq >/dev/null 2>&1 || fail "jq not found"
while IFS= read -r -d '' f; do
  jq empty "$f" >/dev/null || fail "invalid JSON in $f"
done < <(find . \( -path ./node_modules -o -path ./.claude/worktrees -o -path ./.git \) -prune -o -type f -name '*.json' -print0)
echo "check: ok"
