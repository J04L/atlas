#!/usr/bin/env bash
# PreCompact hook: its stdout becomes instructions for the conversation summary.
# With a design in progress it prints the facts read from disk (topic, phase,
# branch, folder, per-phase data) and what the summary must keep. Without a
# design it prints nothing. It never blocks compaction: it always exits 0.
#
# Subagents: if PreCompact fires inside a subagent, the same output applies; a
# final line asks to keep that subagent's whole assignment and progress. The
# line is always printed (no dependence on an `agent_type` field).

. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

atlas_read_input

MAX=2900
CUSTOM_MAX=1000

# Prints the value of a top-level key of _work.yaml (first match).
work_key() {
  sed -n "s/^$1:[[:space:]]*//p" "$WORK" 2>/dev/null | head -n 1 | tr -d "\"' \r"
}

# Prints the names of parts whose status is in_progress, draft or reopened.
parts_in_progress() {
  awk '
    /^parts:[[:space:]]*$/ { inparts = 1; next }
    /^[^[:space:]#]/ { inparts = 0 }
    inparts && /^  [^[:space:]#][^:]*:[[:space:]]*$/ { name = $1; sub(/:$/, "", name); next }
    inparts && /^    status:/ {
      s = $2; gsub(/["\047\r]/, "", s)
      if (name != "" && (s == "in_progress" || s == "draft" || s == "reopened")) print name
    }
  ' "$WORK" 2>/dev/null
}

# Prints the lines under the top-level `run:` key, trimmed.
run_entries() {
  awk '
    /^run:[[:space:]]*$/ { inrun = 1; next }
    /^[^[:space:]#]/ { inrun = 0 }
    inrun && NF { sub(/^[[:space:]]+/, ""); sub(/\r$/, ""); print }
  ' "$WORK" 2>/dev/null
}

# Prints "<path> (branch <name>)" for every linked worktree (not the main one).
live_worktrees() {
  git -C "$ROOT" worktree list --porcelain 2>/dev/null | awk '
    /^worktree / { n++; path = substr($0, 10); branch = "detached"; next }
    /^branch / { branch = substr($0, 8); sub(/^refs\/heads\//, "", branch); next }
    /^$/ { if (n > 1 && path != "") print path " (branch " branch ")"; path = "" }
    END { if (n > 1 && path != "") print path " (branch " branch ")" }
  '
}

main() {
  local cwd root design topic phase branch custom body list cmode pr
  cwd="$(atlas_field '.cwd')"
  [ -n "$cwd" ] || cwd="$PWD"
  root="$(atlas_repo_root "$cwd")" || return 0
  [ -n "$root" ] || return 0
  ROOT="$root"
  design="$(atlas_design_dir "$root")"
  [ -n "$design" ] || return 0

  topic="${design#.atlas/}"
  WORK="$root/$design/_work.yaml"
  phase="$(work_key phase)"
  [ -n "$phase" ] || phase="unknown"
  branch="atlas/$topic"

  custom="$(atlas_field '.custom_instructions')"
  if [ -n "$custom" ]; then
    printf '%s\n\n' "${custom:0:$CUSTOM_MAX}"
  fi

  printf 'atlas workflow: a design is in progress. Facts read from disk; the summary must carry them verbatim.\n'
  printf -- '- topic: %s\n- phase: %s\n- branch: %s\n- folder: %s/\n' "$topic" "$phase" "$branch" "$design"

  case "$phase" in
    design)
      list="$(parts_in_progress | paste -sd, - | sed 's/,/, /g')"
      printf -- '- part in progress: %s\n' "${list:-none found in _work.yaml}"
      if grep -q '^design_review:' "$WORK" 2>/dev/null; then
        printf -- '- design_review: %s\n' "$(work_key design_review)"
      else
        printf -- '- design_review: missing\n'
      fi ;;
    execute)
      list="$(git -C "$root" log --format=%s 2>/dev/null | sed -n 's/^Tarea \([0-9][0-9]*\) · .*/\1/p' | sort -n -u | sed 's/^/Tarea /' | paste -sd, - | sed 's/,/, /g')"
      printf -- '- tasks done (commits): %s\n' "${list:-none yet}"
      list="$(live_worktrees)"
      if [ -n "$list" ]; then
        printf -- '- live worktrees:\n'
        printf '%s\n' "$list" | sed 's/^/  - /'
      else
        printf -- '- live worktrees: none\n'
      fi
      list="$(run_entries)"
      if [ -n "$list" ]; then
        printf -- '- run entries in _work.yaml:\n'
        printf '%s\n' "$list" | sed 's/^/  - /'
      else
        printf -- '- run entries in _work.yaml: none\n'
      fi ;;
    close)
      cmode="$(atlas_config "$root" close 2>/dev/null)"
      [ -n "$cmode" ] && [ "$cmode" != null ] || cmode="not set"
      printf -- '- close mode: %s\n' "$cmode"
      pr=""
      if command -v gh >/dev/null 2>&1; then
        pr="$(cd "$root" && timeout 15 gh pr view "$branch" --json state -q .state 2>/dev/null)" || pr=""
      fi
      case "$pr" in
        OPEN) pr="open" ;;
        MERGED|CLOSED) pr="$(printf '%s' "$pr" | tr 'A-Z' 'a-z') (not open)" ;;
        *) pr="unknown (no PR found or gh not working)" ;;
      esac
      printf -- '- PR for the branch: %s\n' "$pr" ;;
  esac

  printf '\nThe summary must keep, in the person'"'"'s own words where possible:\n'
  printf -- '- what the person said or decided in this session that is not yet written in the design files;\n'
  printf -- '- questions and proposals still unanswered;\n'
  printf -- '- which step of the phase they were on and what the agent was about to do next.\n'
  printf 'File contents are not needed: keep only their paths.\n'

  case "$phase" in
    understand)
      body='For this phase also keep: what was understood that is not yet in the brief; questions and answers; what was decided about each related backlog issue; what the explorer said. For a brief from /atlas:debug: how it reproduces, the failure type, hypotheses ruled out, the cause with its evidence, and what is in .atlas/tmp/.' ;;
    design)
      body='For this phase also keep: what was discussed about the part in progress and is not written yet; the paths presented and the one chosen; what the explorer returned; if the checker or the final review ran: their findings, which were already told to the person, what the person decided on each, and which remain.' ;;
    plan)
      body='For this phase also keep: outside plan mode, the tasks decided, what each covers and what is still uncovered; inside plan mode (the plan is re-read from disk), what the plan-checker returned and the person'"'"'s comments if they rejected it.' ;;
    execute)
      body='For this phase also keep: which tasks are running with their subagent and worktree; which finished and are not merged yet; the implementers'"'"' questions and the answers; the scenario in progress and its step. Subagents keep working in the background: do not relaunch them.' ;;
    review)
      body='For this phase also keep: what the reviewer returned; the decision for each finding and why; the fixes requested and whether they were merged; what was already told to the person.' ;;
    close)
      body='For this phase also keep: which checks passed; how bringing the branch up to date went; whether the person said they saw the result working; the PR and its CI; whether approval of the push or merge is pending.' ;;
    *) body="" ;;
  esac
  [ -z "$body" ] || printf '%s\n' "$body"

  printf 'If this is a subagent'"'"'s context: keep its whole assignment and progress (implementer: task number, decisions, tests with values, TDD step, files touched, what is left; merger: conflicts, what is resolved, its questions; explorer, checkers, reviewers: the assignment and findings with evidence).\n'
}

out="$(main 2>/dev/null)" || out=""
# Keep the whole output short; the fixed part is far below the cap, so only a
# very long list can be cut.
if [ "${#out}" -gt "$MAX" ]; then out="${out:0:$MAX}"; fi
[ -z "$out" ] || printf '%s\n' "$out"
exit 0
