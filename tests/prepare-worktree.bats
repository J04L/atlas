setup() {
  load helpers/common
  HOOK="$PLUGIN_ROOT/scripts/hooks/prepare-worktree.sh"
  make_repo
  WT="$BATS_TEST_TMPDIR/wt"
  mkdir -p "$WT"
}

# Commits atlas.json, .gitignore and .worktreeinclude, starts a design.
project() {
  write_atlas_json "$1"
  printf '.env*\n' > .gitignore
  printf '.env\n.env.*\n' > .worktreeinclude
  git add .claude/atlas.json .gitignore .worktreeinclude
  git commit -q -m "project"
  start_design shop execute
}

# Adds a linked worktree at $WT/<name>; prints nothing.
add_wt() {
  git -C "$REPO" worktree add -q -b "wt-$1" "$WT/$1" >/dev/null 2>&1
}

input() {
  jq -nc --arg c "$1" --arg a "${2:-atlas:implementer}" \
    '{agent_type:$a, cwd:$c, hook_event_name:"SubagentStart"}'
}

state() { cat "$(git -C "$1" rev-parse --absolute-git-dir)/atlas/prepare" 2>/dev/null; }

slots_dir() { printf '%s/.git/atlas/slots\n' "$REPO"; }

# Slot number held by a worktree (empty if none).
slot_of() {
  local d
  for d in "$(slots_dir)"/*/; do
    [ -f "$d/worktree" ] || continue
    if [ "$(cat "$d/worktree")" = "$(cd "$1" && pwd -P)" ]; then basename "$d"; fi
  done
}

# Waits up to 10 s for the state of a worktree to stop being "running".
wait_done() {
  local i
  for i in $(seq 1 50); do
    [ "$(state "$1")" = running ] || return 0
    sleep 0.2
  done
  return 1
}

ENV_JSON='{"base":"main","install":null,"test":"true","check":null,"parallel":{"env":{"DATABASE_URL":"postgres://localhost/tienda_test_{slot}"}}}'

@test "two runs at the same time for two worktrees get different slots" {
  project "$ENV_JSON"
  add_wt a
  add_wt b
  printf '%s' "$(input "$WT/a")" | bash "$HOOK" &
  printf '%s' "$(input "$WT/b")" | bash "$HOOK" &
  wait
  a="$(slot_of "$WT/a")"
  b="$(slot_of "$WT/b")"
  [ -n "$a" ]
  [ -n "$b" ]
  [ "$a" != "$b" ]
}

@test "slot 2: .env and .env.test get the slot value; the project's .env does not change" {
  project "$ENV_JSON"
  echo 'DATABASE_URL=postgres://localhost/shop_test' > .env
  add_wt one
  add_wt two
  for w in one two; do
    printf 'DATABASE_URL=postgres://localhost/shop_test\nOTHER=1\n' > "$WT/$w/.env"
    printf 'export DATABASE_URL="postgres://localhost/shop_test"\n' > "$WT/$w/.env.test"
  done
  run_hook "$HOOK" "$(input "$WT/one")"
  [ "$status" -eq 0 ]
  [ "$(slot_of "$WT/one")" = 1 ]
  run_hook "$HOOK" "$(input "$WT/two")"
  [ "$status" -eq 0 ]
  [ "$(slot_of "$WT/two")" = 2 ]
  [ "$(cat "$WT/two/.env")" = $'DATABASE_URL=postgres://localhost/tienda_test_2\nOTHER=1' ]
  [ "$(cat "$WT/two/.env.test")" = 'export DATABASE_URL="postgres://localhost/tienda_test_2"' ]
  run bash -c 'cd "$1" && set -a && . ./.env && echo "$DATABASE_URL"' _ "$WT/two"
  [ "$output" = "postgres://localhost/tienda_test_2" ]
  run bash -c 'cd "$1" && . ./.env.test && echo "$DATABASE_URL"' _ "$WT/two"
  [ "$output" = "postgres://localhost/tienda_test_2" ]
  [ "$(cat "$REPO/.env")" = 'DATABASE_URL=postgres://localhost/shop_test' ]
  grep -q 'tienda_test_1' "$WT/one/.env"
}

@test "three slots held by live worktrees: no-slot, nothing changed, atlas-test fails" {
  project "$ENV_JSON"
  for w in a b c d; do add_wt "$w"; done
  echo 'DATABASE_URL=postgres://localhost/shop_test' > "$WT/d/.env"
  for w in a b c; do run_hook "$HOOK" "$(input "$WT/$w")"; done
  run_hook "$HOOK" "$(input "$WT/d")"
  [ "$status" -eq 0 ]
  [ "$(state "$WT/d")" = no-slot ]
  [ -z "$(slot_of "$WT/d")" ]
  [ "$(cat "$WT/d/.env")" = 'DATABASE_URL=postgres://localhost/shop_test' ]
  cd "$WT/d"
  run "$PLUGIN_ROOT/bin/atlas-test"
  [ "$status" -ne 0 ]
  [[ "$output" == *"no free slot"* ]]
}

@test "second run in the same worktree: same slot, install once, git status clean" {
  project "$(jq -nc --arg i "echo x >> '$BATS_TEST_TMPDIR/count'" \
    '{base:"main",install:$i,test:"true",check:null,parallel:{env:{PORT:"300{slot}"}}}')"
  add_wt a
  echo 'PORT=3000' > "$WT/a/.env"
  run_hook "$HOOK" "$(input "$WT/a")"
  [ "$status" -eq 0 ]
  first="$(slot_of "$WT/a")"
  [ -n "$first" ]
  wait_done "$WT/a"
  run_hook "$HOOK" "$(input "$WT/a")"
  [ "$status" -eq 0 ]
  wait_done "$WT/a"
  [ "$(slot_of "$WT/a")" = "$first" ]
  [ "$(wc -l < "$BATS_TEST_TMPDIR/count")" -eq 1 ]
  [ "$(state "$WT/a")" = ok ]
  [ -z "$(git -C "$WT/a" status --porcelain)" ]
}

@test "not an implementer, or an implementer outside a worktree: does nothing" {
  project "$ENV_JSON"
  add_wt a
  run_hook "$HOOK" "$(input "$WT/a" Explore)"
  [ "$status" -eq 0 ]
  [ ! -e "$(slots_dir)" ]
  [ ! -e "$(git -C "$WT/a" rev-parse --absolute-git-dir)/atlas" ]
  run_hook "$HOOK" "$(input "$REPO")"
  [ "$status" -eq 0 ]
  [ ! -e "$REPO/.git/atlas" ]
}

@test "no design in progress: does nothing" {
  write_atlas_json "$ENV_JSON"
  git add .claude/atlas.json && git commit -q -m cfg
  add_wt a
  run_hook "$HOOK" "$(input "$WT/a")"
  [ "$status" -eq 0 ]
  [ ! -e "$REPO/.git/atlas" ]
  [ -z "$(state "$WT/a")" ]
}

@test "a slot whose worktree no longer exists is given again" {
  project "$ENV_JSON"
  for w in a b c; do add_wt "$w"; done
  run_hook "$HOOK" "$(input "$WT/a")"
  run_hook "$HOOK" "$(input "$WT/b")"
  mkdir -p "$(slots_dir)/3"
  echo "$BATS_TEST_TMPDIR/gone" > "$(slots_dir)/3/worktree"
  run_hook "$HOOK" "$(input "$WT/c")"
  [ "$status" -eq 0 ]
  [ "$(slot_of "$WT/c")" = 3 ]
  [ "$(state "$WT/c")" = ok ]
}

@test "without parallel env: no slot, no env change" {
  project '{"base":"main","install":null,"test":"true","check":null,"parallel":true}'
  add_wt a
  echo 'DATABASE_URL=x' > "$WT/a/.env"
  run_hook "$HOOK" "$(input "$WT/a")"
  [ "$status" -eq 0 ]
  [ ! -e "$(slots_dir)" ]
  [ "$(cat "$WT/a/.env")" = 'DATABASE_URL=x' ]
  [ "$(state "$WT/a")" = ok ]
}

@test "install and setup run in the background with any parallel value" {
  for p in false true '{"env":{"PORT":"300{slot}"},"setup":"touch set-up"}'; do
    cd "$BATS_TEST_TMPDIR"
    rm -rf "$REPO" "$BATS_TEST_TMPDIR/origin.git" "$WT"
    make_repo
    mkdir -p "$WT"
    project "{\"base\":\"main\",\"install\":\"sleep 3 && touch installed\",\"test\":\"true\",\"check\":null,\"parallel\":$p}"
    add_wt a
    start=$(date +%s%N)
    run_hook "$HOOK" "$(input "$WT/a")"
    elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
    [ "$status" -eq 0 ]
    [ "$elapsed" -lt 1000 ]
    [ "$(state "$WT/a")" = running ]
    [ ! -e "$WT/a/installed" ]
    wait_done "$WT/a"
    [ -e "$WT/a/installed" ]
    [ "$(state "$WT/a")" = ok ]
    case "$p" in
      '{'*) [ -e "$WT/a/set-up" ] ;;
      *) [ ! -e "$WT/a/set-up" ] ;;
    esac
  done
}

@test "a failing install is recorded and atlas-test reports it" {
  project '{"base":"main","install":"exit 3","test":"true","check":null,"parallel":false}'
  add_wt a
  run_hook "$HOOK" "$(input "$WT/a")"
  [ "$status" -eq 0 ]
  wait_done "$WT/a"
  [ "$(state "$WT/a")" = "failed exit 3 exited 3" ]
  cd "$WT/a"
  run "$PLUGIN_ROOT/bin/atlas-test"
  [ "$status" -ne 0 ]
  [[ "$output" == *"worktree preparation failed: exit 3 exited 3"* ]]
}
