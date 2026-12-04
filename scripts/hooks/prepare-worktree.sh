#!/usr/bin/env bash
# SubagentStart hook: when an atlas:implementer starts in its own worktree,
# give the worktree a slot (1..3) if .claude/atlas.json has parallel.env, put
# the slot values in the worktree's env files (those named by .worktreeinclude)
# and start install and parallel.setup in the background. The state goes to
# $(git rev-parse --git-dir)/atlas/prepare: running, ok, failed <why>, no-slot.
# Never blocks: always exits 0. Does nothing outside a design, for other
# agents, or outside a linked worktree.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

SLOTS=3

atlas_read_input
[ "$ATLAS_HAS_JQ" = 1 ] || exit 0
[ "$(atlas_field '.agent_type')" = "atlas:implementer" ] || exit 0

cwd="$(atlas_field '.cwd')"
[ -n "$cwd" ] && [ -d "$cwd" ] || exit 0
root="$(atlas_repo_root "$cwd")" || exit 0
[ -n "$root" ] || exit 0
atlas_in_worktree "$root" || exit 0
[ -n "$(atlas_design_dir "$root")" ] || exit 0
root="$(cd "$root" && pwd -P)" || exit 0

gitdir="$(git -C "$root" rev-parse --absolute-git-dir 2>/dev/null)" || exit 0
common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || exit 0
state="$gitdir/atlas/prepare"

# Already prepared (the subagent is being resumed): nothing to repeat.
[ -e "$state" ] && exit 0
mkdir -p "$gitdir/atlas" 2>/dev/null || exit 0

set_state() {
  printf '%s\n' "$1" > "$state.tmp.$$" && mv -f "$state.tmp.$$" "$state"
}

config="$root/.claude/atlas.json"
parallel_env=""
if [ -f "$config" ]; then
  parallel_env="$(jq -c '.parallel | if type == "object" and (.env | type) == "object" and (.env | length) > 0 then .env else empty end' "$config" 2>/dev/null)"
fi

# Slot: a dir slots/<n> made with mkdir (atomic); inside, the worktree path.
# Prints the slot number; empty if none is free.
take_slot() {
  local dir="$common/atlas/slots" n held
  mkdir -p "$dir" 2>/dev/null || return 0
  # Serialize the reclaim of stale slots; mkdir alone keeps fresh ones apart.
  exec 9>"$dir/.lock"
  if command -v flock >/dev/null 2>&1; then flock -w 10 9 2>/dev/null; fi
  for n in $(seq 1 "$SLOTS"); do
    if [ "$(cat "$dir/$n/worktree" 2>/dev/null)" = "$root" ]; then
      printf '%s\n' "$n"
      return 0
    fi
  done
  for n in $(seq 1 "$SLOTS"); do
    if mkdir "$dir/$n" 2>/dev/null; then
      printf '%s\n' "$root" > "$dir/$n/worktree"
      printf '%s\n' "$n"
      return 0
    fi
    held="$(cat "$dir/$n/worktree" 2>/dev/null)"
    # Free if the worktree written in it is gone. Without the file, another
    # hook has just made it: busy.
    if [ -n "$held" ] && [ ! -e "$held/.git" ]; then
      local stale="$dir/.stale.$n.$$"
      if mv -T "$dir/$n" "$stale" 2>/dev/null; then
        rm -rf "$stale"
        if mkdir "$dir/$n" 2>/dev/null; then
          printf '%s\n' "$root" > "$dir/$n/worktree"
          printf '%s\n' "$n"
          return 0
        fi
      fi
    fi
  done
  return 0
}

# Sets each variable of parallel.env to its slot value in one env file.
rewrite_env_file() {
  local file="$1" tmp
  tmp="$file.atlas.$$"
  # shellcheck disable=SC2016
  awk '
    BEGIN { n = ENVIRON["ATLAS_N"] + 0 }
    {
      line = $0
      for (i = 1; i <= n; i++) {
        re = "^[ \t]*(export[ \t]+)?" ENVIRON["ATLAS_K" i] "[ \t]*="
        if (match(line, re)) {
          prefix = substr(line, 1, RLENGTH)
          rest = substr(line, RLENGTH + 1)
          q = substr(rest, 1, 1)
          v = ENVIRON["ATLAS_V" i]
          if (q == "\"" || q == "\047") v = q v q
          line = prefix v
          break
        }
      }
      print line
    }' "$file" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 0; }
  if cmp -s "$file" "$tmp"; then
    rm -f "$tmp"
  else
    chmod --reference="$file" "$tmp" 2>/dev/null
    mv -f "$tmp" "$file" 2>/dev/null || rm -f "$tmp"
  fi
}

# Env files: untracked files of the worktree matching .worktreeinclude.
rewrite_env_files() {
  local slot="$1" i=0 k v f
  [ -f "$root/.worktreeinclude" ] || return 0
  while IFS=$'\t' read -r k v; do
    [[ "$k" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    i=$((i + 1))
    export "ATLAS_K$i=$k" "ATLAS_V$i=$v"
  done < <(printf '%s' "$parallel_env" | jq -r --arg s "$slot" \
    'to_entries[] | [.key, (.value | tostring | gsub("\\{slot\\}"; $s))] | @tsv' 2>/dev/null)
  [ "$i" -gt 0 ] || return 0
  export ATLAS_N="$i"
  while IFS= read -r -d '' f; do
    f="$root/$f"
    # Only regular files inside this worktree (a symlink is replaced, never followed).
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    rewrite_env_file "$f"
  done < <(git -C "$root" ls-files -z --others --ignored \
    --exclude-from="$root/.worktreeinclude" 2>/dev/null)
}

if [ -n "$parallel_env" ]; then
  slot="$(take_slot)"
  if [ -z "$slot" ]; then
    set_state no-slot
    exit 0
  fi
  rewrite_env_files "$slot"
fi

install=""
setup=""
if [ -f "$config" ]; then
  install="$(jq -r '.install // empty | strings' "$config" 2>/dev/null)"
  setup="$(jq -r '.parallel | if type == "object" then (.setup // empty | strings) else empty end' "$config" 2>/dev/null)"
fi

if [ -z "$install" ] && [ -z "$setup" ]; then
  set_state ok
  exit 0
fi

set_state running

# shellcheck disable=SC2016
job='
root="$1"; state="$2"; shift 2
put() { printf "%s\n" "$1" > "$state.tmp.$$" && mv -f "$state.tmp.$$" "$state"; }
cd "$root" || { put "failed cd $root"; exit 1; }
for cmd in "$@"; do
  [ -n "$cmd" ] || continue
  echo "+ $cmd"
  bash -c "$cmd"
  rc=$?
  if [ "$rc" -ne 0 ]; then put "failed $cmd exited $rc"; exit "$rc"; fi
done
put ok
'
setsid nohup bash -c "$job" _ "$root" "$state" "$install" "$setup" \
  > "$gitdir/atlas/prepare.log" 2>&1 < /dev/null 3>&- 4>&- 5>&- 6>&- 7>&- 8>&- 9>&- &
exit 0
