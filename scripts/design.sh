#!/usr/bin/env bash
# Creates and lists atlas design branches (atlas/<topic>) and folders (.atlas/<topic>/).
# Usage: design.sh new [--allow-red] '<topic>'
#        design.sh list
set -uo pipefail

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ATLAS_TEST="$SELF_DIR/../bin/atlas-test"

die() { echo "design: $1" >&2; exit "${2:-1}"; }

cmd_new() {
  local allow_red=0 topic=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --allow-red) allow_red=1 ;;
      *) topic="$1" ;;
    esac
    shift
  done
  [ -n "$topic" ] || die "usage: design.sh new [--allow-red] '<topic>'"

  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
  cd "$root" || exit 1

  if [ -n "$(git status --porcelain)" ]; then
    die "there are uncommitted changes; commit or stash them first. The branch was not switched." 1
  fi

  local clean
  clean="$(printf '%s' "$topic" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')"
  [ -n "$clean" ] || die "the topic '$topic' has no usable characters"
  local branch="atlas/$clean"

  if git show-ref --verify --quiet "refs/heads/$branch"; then
    die "branch $branch already exists"
  fi

  local base
  base="$(jq -r '.base // empty' .claude/atlas.json 2>/dev/null)"
  [ -n "$base" ] || die "cannot read 'base' from .claude/atlas.json"

  git fetch -q origin || die "git fetch origin failed"
  if git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
    die "branch $branch already exists on origin (probably started on another computer); 'design.sh list' shows it. The branch was not switched." 1
  fi
  git rev-parse --verify -q "origin/$base" >/dev/null || die "origin/$base does not exist"

  local prev
  prev="$(git symbolic-ref -q --short HEAD || git rev-parse HEAD)"
  git switch -q --no-track -c "$branch" "origin/$base" || die "could not create $branch"

  local out rc
  out="$("$ATLAS_TEST" 2>&1)"
  rc=$?
  if [ "$rc" -ne 0 ]; then
    if [ "$allow_red" -eq 1 ]; then
      {
        echo "design: the tests fail on origin/$base (kept $branch because of --allow-red):"
        printf '%s\n' "$out"
      } >&2
    else
      git switch -q "$prev" 2>/dev/null || git switch -q --detach "$prev"
      git branch -D -q "$branch" >/dev/null 2>&1
      {
        echo "design: the tests fail on origin/$base; $branch was not created:"
        printf '%s\n' "$out"
        echo "design: run /atlas:debug to find the cause first."
      } >&2
      exit 2
    fi
  fi

  mkdir -p ".atlas/$clean" || die "could not create .atlas/$clean"
  printf '%s\n' "$root/.atlas/$clean"
}

cmd_list() {
  local root
  root="$(git rev-parse --show-toplevel 2>/dev/null)" || die "not inside a git repository"
  cd "$root" || exit 1
  local ref topic seen=" "
  while IFS= read -r ref; do
    topic="${ref#refs/heads/atlas/}"
    topic="${topic#refs/remotes/origin/atlas/}"
    case "$seen" in *" $topic "*) continue ;; esac
    if [ -n "$(git ls-tree --name-only "$ref" ".atlas/$topic/" 2>/dev/null)" ]; then
      seen="$seen$topic "
      printf 'atlas/%s\t.atlas/%s\n' "$topic" "$topic"
    fi
  done < <(git for-each-ref --format='%(refname)' 'refs/heads/atlas/' 'refs/remotes/origin/atlas/')
}

case "${1:-}" in
  new) shift; cmd_new "$@" ;;
  list) shift; cmd_list "$@" ;;
  *) die "usage: design.sh new [--allow-red] '<topic>' | list" ;;
esac
