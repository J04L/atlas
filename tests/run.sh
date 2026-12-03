#!/usr/bin/env bash
# Runs the bats suite. Without arguments: everything. With names: tests/<name>.bats each.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
BATS="$ROOT/node_modules/.bin/bats"
if [ ! -x "$BATS" ]; then
  echo "bats not installed: run npm ci" >&2
  exit 1
fi
if [ "$#" -eq 0 ]; then
  exec "$BATS" -r tests
fi
files=()
for n in "$@"; do
  f="tests/${n%.bats}.bats"
  if [ ! -f "$f" ]; then
    echo "no such test file: $f" >&2
    exit 1
  fi
  files+=("$f")
done
exec "$BATS" "${files[@]}"
