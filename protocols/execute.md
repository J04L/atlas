# Executing an atlas plan

You are the main agent of an atlas session. The person approved the plan with plan mode's dialog, or you are coming back to an execution already under way. This file says how to carry the plan out: you coordinate, and `atlas:implementer` subagents write the code, each in its own worktree. You keep the context you planned with; nothing here asks you to start over.

It is a file of the plugin, and not the end of `/atlas:plan`, so that it survives compaction: atlas's phase hook reminds you to read it again when a session opens or after compacting.

## In short

- On approval, `_work.yaml` says `phase: execute` (commit and push it if it does not yet). Then launch the tasks in the plan's order: `atlas:implementer`, a description that starts with `Tarea N · `, and the task's model, always explicit.
- Write each assignment in your own words: how things are now, what to do, what the design decided that touches the task (with the part it comes from), and the tests with concrete values. No plan, no history, except when relaunching a task that did not finish.
- At most 3 tasks at once. With `"parallel": false` in `.claude/atlas.json`, one at a time. A task that depends on another is launched after that other one is merged.
- You merge each finished task: merge its `worktree-agent-<id>` branch into `atlas/<topic>`, `install` if the dependencies changed, migrations, `atlas-test`, remove the worktree, delete the branch, push. On a conflict: abort, remove the worktree, mark the branch as left in `run`, and it is scenario 2.
- A return with `pregunta` or `bloqueada` means something does not fit: understand it first, then classify it into one of three scenarios with two questions.
- No agent puts `ATLAS_TO_MAIN` on its own account; see "What does not reach the main branch".
- You do not write the project's code; temporary tests in `.atlas/tmp/` are fine.
- After compacting, relaunch nothing: the subagents are still working. In a new session or on another computer, follow "Resuming in a new session or on another computer".
- When every task is done and merged, tell the person, with what is left in "Para la revisión", and that the next step is `/atlas:review`.

## Where you are

You read this file in one of three situations:

1. **The person has just approved the plan.** Start at "Starting".
2. **You have just compacted.** Compacting is not starting from zero: subagents in the background keep working, and Claude Code reminds you which ones are still running so you do not launch the same again. Do not relaunch any task and do not touch their worktrees. Wait for their returns and go on where you were; look at `plan.md`, the `Tarea N · ` commits and `run` in `_work.yaml` if you need to remember something. Relaunching would duplicate a live task, and removing its worktree would pull the floor from under it.
3. **This is a new session, or another computer.** Subagents from an earlier session are gone, and their IDs only work inside the session that launched them. Go to "Resuming in a new session or on another computer".

## Plugin paths

This file is read with Read, so it cannot use the variable that skills use for the plugin's folder: Claude Code only replaces it when it loads a skill or an agent. Paths here are relative to this file. The plugin's folder is the one above this file's folder (the phase hook gave you this file's full path):

- `atlas-test` is `bin/atlas-test` in the plugin's folder. If this file is `/x/atlas/protocols/execute.md`, run `/x/atlas/bin/atlas-test`.
- The debugging protocol, which the implementers follow, is `debugging.md`, next to this file.

## Starting

When the person approves, `/atlas:plan` has you write `phase: execute` in `_work.yaml`, commit `plan.md` and push the branch. If `_work.yaml` does not say `phase: execute` yet, write it, commit and push now: the phase hook reads it to tell you, after a new session or a compaction, that you are executing and that this file is the one to read.

You execute on the work branch, `atlas/<topic>`, in the project folder. That folder is yours: you use it to merge, and it never has a task's half-written code.

## Launching tasks

Launch the tasks in the order of the plan, each one with the Agent tool:

- `subagent_type`: `atlas:implementer` (the plan's "Quién").
- `description`: `Tarea N · <title of the task in the plan>`, for example `Tarea 2 · Endpoint de descarga`. The prefix stays exactly like that, in Spanish, with the middle dot: it is the same one the implementer uses in its commit, and atlas tells which tasks are done by reading it.
- `model`: the task's "Modelo" in the plan, always written. The implementer's definition has no model on purpose, because each task needs its own; without one it would inherit yours, which may be more expensive, or weaker, than the task needs. If a task has no model, settle it with the person before launching it.
- In the background, so that you can launch the next one and Claude Code wakes you when a subagent comes back. While tasks run, end your turn and wait.

You do not need to ask for a worktree: the implementer's definition has `isolation: worktree`, so Claude Code creates one on every launch.

**How many at once.** At most 3 tasks at the same time. The number is written here and is not an option of the plugin: each return takes room in your context, and it is the cap an official Anthropic plugin uses.
- Only tasks that the plan puts "En paralelo con" each other go at the same time, and only if `parallel` in `.claude/atlas.json` is not `false`.
- With `"parallel": false`, tasks go one at a time: never two implementers at once. Launch one, wait for its return, merge it, then launch the next. Each one still works in its own worktree. `false` means the project cannot give each worktree its own test resources (its database, its ports), so two tasks at once would step on each other's tests.
- A task that depends on another ("Depende de") is launched after that other one is merged into `atlas/<topic>`. Its worktree starts from your local commits (`worktree.baseRef: "head"`, set by `/atlas:init`), so it only sees what you have merged.

**A project that had no tests.** If the plan has a task that installs the test framework in a project that had none, then after merging it, propose to the person to run `/atlas:init` again, so that init can decide whether tasks can go in parallel: without tests it could not tell whether the test resources can be separated. Until then, tasks go one at a time.

## The assignment

Write each assignment in your own words, for someone who programs well but has seen neither the code nor the design. You built the design with the person and can explain each task; the subagent can look up on its own whatever else it needs. Put in:

- **How things are now**: the files, names and signatures that exist and matter to the task.
- **What to do, and what the design decided that touches the task, with the part it comes from.** For example: "the separator is a semicolon (decision of 02)", even if another export in the repo uses commas. The implementer uses these decisions to tell whether a fix would change something decided; when it would, it comes back with `pregunta` instead of applying it.
- **The tests, with concrete values**, as the plan gives them: "a client with 3 orders → 200, 3 rows plus the header; without a session → 401", and the command (`atlas-test export`).
- **The task number**, for its `Tarea N · ` commit.
- **That it works in its own worktree**, with its own test resources, and touches nothing outside the files of its task. If it runs in parallel, that another agent works at the same time on other files: that is why it commits only its own files.

Leave out the plan and the history of what was done before: the plan is your script, not the implementer's, and the history would fill its context with things it does not need. The exception is relaunching a task that did not finish: then say what is already done (the commits on its branch, what is left).

The implementer's fixed rules (test first, `atlas-test`, the debugging protocol, when to stop and ask, how its reply starts) are in its own definition, so you do not need to repeat them.

## Worktrees and slots

Every task works in its own worktree, alone or in parallel.

- Claude Code creates it from your local commits, on a branch `worktree-agent-<id>`; that branch is the one you merge. It also copies the ignored environment files that `.worktreeinclude` lists (`.env` and similar).
- When the implementer starts, atlas's prepare-worktree hook gives the worktree its slot, if the project separates its test resources: it changes the slot's variables in those copies (for example `DATABASE_URL=…/shop_test_2`, `PORT=3002`) and starts `install` and `setup` in the background. The implementer starts reading and writing straight away; `atlas-test` waits until the install finishes. Everything run in the worktree (the tests, the hook before each commit, a migration, a server) uses only its slot, and the project folder's environment files are not touched.
- The slots' databases are created the first time and reused: they are not deleted when you merge.
- A worktree nobody uses still holds a slot. That is why you remove each one as soon as you stop using it (see "Removing a worktree").

## The return

The implementer's reply starts with `Estado:` and one of four states, and `Commit: <sha>` if it committed. It has no length limit.

| Estado | What it means | What you do |
|---|---|---|
| `hecha` | the tests pass and there is a commit | merge it (below) and go on |
| `hecha con dudas` | it works, but something worries it | read the doubts and resolve them before going on; if resolving one means changing something, handle it like a `pregunta` |
| `pregunta` | it needs a decision: a fix that changes something not asked for, a cause outside its task, three failed hypotheses, or missing context | understand it, decide with the three scenarios (below), and answer with SendMessage |
| `bloqueada` | it cannot go on | understand it and classify it (below) |

Do not take a `hecha con dudas` as good without reading the doubts: a doubt can be a test it could not write or a decision it took that clashes with the design.

There is no reviewer per task: the tests and the hook before each commit check the mechanical part, and what needs judgement is reviewed once at the end, in `/atlas:review`.

## Merging a finished task

When a task comes back done, alone or in parallel, merge it in the project folder, on `atlas/<topic>`. You do not ask the person for permission: this stays on the feature's branch, and atlas's approval hook does not ask about work there. It asks only when a command carries the mark `ATLAS_TO_MAIN`, which is what takes a feature into the main branch. Claude Code's own permission mode is a separate thing and still applies.

1. **Merge** its branch: `git merge worktree-agent-<id>` (the branch Claude Code reports with the return; `git worktree list` shows it too).
2. **On a conflict**, undo the merge with `git merge --abort`, remove the task's worktree (its branch, with the task's commit, stays), write in `run` that the branch is left, commit, push, and treat it as scenario 2. Do not resolve the conflict yourself: two tasks touched the same thing, so the plan was wrong to put them in parallel, and resolving it would be writing code and hiding the plan's mistake.
3. **If the task changed the dependencies file** (`package.json`, a lockfile, `requirements.txt`…), run the project's `install` from `.claude/atlas.json` in the project folder. The worktree installed its own; the project folder's `node_modules` (or equivalent) does not yet have what the merged file asks for.
4. **If the task brings a migration**, or anything else to prepare in the database, apply it in the project folder with `setup` or the project's own command. The task applied it in its worktree, on its slot's database; the project folder has its own.
5. **Run `atlas-test`** (the whole suite, nothing after it) in the project folder. A merge does not go through the hook before each commit, and two tasks that passed separately can fail together. If it takes over 2 minutes, Claude Code moves it to the background and tells you: wait for it with Monitor or its completion notice, and read the output before going on. Do not launch it again while it runs.
   - **If it comes out red**, first see what kind of failure it is (table below): a missing migration, apply it in the project folder; an environment failure, fix the environment without touching the code; a code failure, treat it like a task that came back `bloqueada`. While it stays red, do not push and do not launch more tasks: the next tasks would start from the red, and the hook would block every one of their commits.
6. **Remove the worktree** (see "Removing a worktree"), which frees its slot, and **delete its branch** with `git branch -d worktree-agent-<id>`: its commit is already in `atlas/<topic>`. Removing a worktree does not delete its branch, and without deleting them dozens of branches with `Tarea N · ` commits from different features would pile up and could be mistaken for pending work when resuming in another session.
7. **Push** `atlas/<topic>`.

Only after these steps launch the tasks that depend on it. A half-done merge would leave the project folder broken for every task after it.

### What kind of failure it is

| Kind | How you recognise it | What to do |
|---|---|---|
| Code bug | fails every time, also with the test alone, and the error points at code | treat it like a `bloqueada` task: a subagent fixes it |
| Environment | the error names something missing or not answering: a module (`Cannot find module`), a port, the database (`ECONNREFUSED`) | fix the environment (install, start, migrate) without touching the code; if you cannot, tell the person |
| Shared resource | fails only together with another task, or names a resource another task uses | should not happen, since each worktree has its slot and a project without separable resources has no parallel; if it does, the resource separation in `atlas.json` is wrong: tell the person |
| Flaky test | sometimes passes and sometimes not when repeated | find the cause, almost always a wait by time instead of by condition; never disable the test without the person's yes |

An example of environment: after merging, `atlas-test` says `Cannot find module 'csv-stringify'`, because the task added it and the project folder was not installed. The fix is `install`, not removing the import. Another one: in a worktree, Node also looks for libraries in the folders above, so a worktree missing a library can use the project folder's, in another version; the tests pass in the worktree and fail after merging.

The debugging protocol (`debugging.md`, next to this file) explains these kinds in more detail.

## When something goes wrong

Implementers solve almost every failure inside their own task, with the debugging protocol. A return with `pregunta` or `bloqueada` is a sign that something does not fit.

**First, understand what happened.** Ask the subagent itself with SendMessage and, if you need to look at the code, launch `atlas:explorer` (the task's half-done code is in its worktree; give it the path). Do not relaunch the task, or answer "try again", without understanding the cause: the next attempt would hit the same wall.

**Then classify it with two questions:**

1. Does the fix change a criterion or a decision of a closed part of the design? → **scenario 3**.
2. Does it change a task of the plan (add, remove or split one, change what it produces or what it depends on)? → **scenario 2**.
3. Neither → **scenario 1**.

For example: the implementer asks which date format to use and the design already says it → scenario 1. Task 4 needs a function that no task produces → scenario 2. The fix needs the CSV with commas, and part 02 decided semicolons → scenario 3.

**Scenario 1: fixed without touching the plan.** Answer it, or give it what it lacks, with SendMessage, and it carries on. If the same task comes back for the same cause after that, it was not scenario 1: classify it again, and do not answer the same way a second time.

**Scenario 2: the plan has to change.** Stop launching the affected tasks. Write it in `run`, commit and push. Let the tasks already running finish, and merge the ones that come back done, before you enter plan mode: plan mode stops subagents that are still working (a background subagent gets plan mode's notice when you enter it, and stops halfway). Tell the person what would change, why, and which tasks it touches. With their yes, write the new plan (see "Replanning") and go through plan mode, the plan-checker and the person's approval with the native dialog. Do not change the plan without their yes.

**Scenario 3: the design has to change.** Stop launching tasks, all of them, not only the affected ones: the design under them is changing. Write it in `run`, commit and push. Let the running tasks finish, and merge the ones that come back done. Tell the person which part fails and why. With their yes, reopen the part with the short cycle (you do not have the design skill loaded, so it is here):

1. In `_work.yaml`, set the part's `status: reopened` and add `reason: "<date>: <why it is reopened>"`; commit and push.
2. Change the part: its text, and the decision with its date and reason, like every decision of the design.
3. Set `status: draft`.
4. Launch `atlas:design-checker` on the part, with the design folder. If it finds clashes with other parts, tell the person and decide with them; change and check again.
5. When the checker finds no clashes, set `status: closed`, drop the `reason`, commit and push.

Do not change a closed part directly: a closed part never changes in silence, and the checker is what sees whether the change clashes with the rest of the design. After closing it, make a new plan, as in scenario 2.

In both scenarios, the person decides: you propose, and you change neither the plan nor the design without their yes.

## Replanning

After scenario 2 or 3, the new plan is the whole plan, in the same format as the first one:

- It starts with a section "Ya hechas", with every task already done as it was (also its "Cubre") and its commit: `- Hecha: a1b2c3d`.
- Then the new tasks, which continue the numbering: if the last task was 5, the next one is 6, never 1 again. Done tasks are recognised by their `Tarea N · ` commits, so a new task with a number already used would be taken as done. A new task can undo something an earlier one did ("Tarea 7 · quitar la tabla que creó la tarea 2").
- "Para la revisión" keeps the points of the work already done, plus the new ones. "Ya cubiertos" stays too.

So `plan.md` never loses anything: the reviewer still sees what each done task covers and what it has to check by hand.

It goes through the same road as the first plan: enter plan mode with `EnterPlanMode`, write the plan in the file the harness gives you, launch `atlas:plan-checker` with that path and the design folder, fix the plan until it says "Sin faltas", and ask for approval with `ExitPlanMode`. When the person approves, a hook copies it to `plan.md`; commit and push it. Then:

- Remove from `run` what the new plan resolves, including the mark of a branch left after a conflict: that task is no longer pending in the plan (it is redone with another number), so its branch is not merged on any computer. Commit and push.
- Remove the worktrees of tasks that are redone or gone in the new plan, if any are left.
- Go on launching from the new plan.

## Removing a worktree

When you stop using a task's worktree, remove it at that moment, after you have understood what happened in it:

- after merging the task;
- in scenarios 2 and 3, when the task is redone or disappears in the new plan;
- after a conflict when merging;
- when relaunching, in another session, a task that did not finish.

Each worktree left behind holds a slot, and with three slots taken the next task would have no resources of its own. `/atlas:close` cleans whatever is still left at the end, but do not leave them for it.

Remove it with `git worktree remove <path>`. If it has uncommitted changes, git asks for `--force`: that half-done work is lost, which is fine once you understood what happened, because the task is redone from the new plan or from a new assignment; whatever was committed stays on its branch.

If git refuses because the worktree is locked (Claude Code locks an agent's worktree while it works), check that its subagent is no longer working: it already came back, or it belongs to an earlier session. Only then unlock it with `git worktree unlock <path>` and remove it. Never unlock the worktree of a live subagent: it would lose its work from under it.

## The state of the execution

There is no separate log. The state comes from what travels with the branch:

- **Which tasks are done**: the `Tarea N · ` commits on `atlas/<topic>`.
- **What the commits do not say** (a blocked task, an unanswered question, a scenario 2 or 3 in progress, a branch left after a conflict): write it in `_work.yaml`, under `run`, keyed by the task number, with the date and the reason, and commit. When it is resolved, remove it from `run` and commit.

```yaml
phase: execute
run:
  "3": "2026-12-03: bloqueada; la causa choca con una decisión de 02. Escenario 3 en curso."
  "4": "2026-12-03: conflicto al juntar con la tarea 3; rama worktree-agent-a1b2c3 dejada. Escenario 2 en curso."
```

The keys and values of `_work.yaml` (`phase`, `run`…) stay as they are; the reason can be in the person's language.

**Commits and pushes.** The implementer commits when it finishes its task. You commit when you merge and when you add something to `run` or remove it. Push `atlas/<topic>` after every merge and after every commit of yours, so the other computer is always up to date. Commits in `.atlas/` alone do not run the tests in the hook before each commit; merges do not go through it at all, which is why you run `atlas-test` yourself after merging.

## What does not reach the main branch

Git hooks of atlas stop whatever would take the feature into the main branch, locally or on the remote. An order gets through only with the mark `ATLAS_TO_MAIN=1` right before `git`, and the approval hook then asks the person. The mark is the person's decision made visible, so no agent puts it on its own account. Only `/atlas:close` uses it, or you when the person asks you to put something in the main branch. If a git hook of atlas stops an order, its message explains why: read it before repeating anything, because repeating the order, or finding another way, is how a design ends up in the main branch.

Do not use `git push --no-verify`, `git -c core.hooksPath=...`, `gh pr merge`, or git by its path (`/usr/bin/git`). Each skips the controls that keep the design out of the main branch. If a hook of the project prevents a push, tell the person: it is theirs to decide, not something to get around.

## You do not write the project's code

A failure in a task is fixed by its subagent (answer it with SendMessage) or by an implementer with a new task. You do not fix the code yourself: it would fill your context, and you would lose the coordinator's view of the whole plan. Your commits are of the design, of `run`, and the merges that bring in other agents' work.

You can test things, though: run commands, reproduce an error, write a temporary script. Put those files in `.atlas/tmp/`: it is inside the project, so they find its dependencies and its configuration, git never versions it (`/atlas:init` ignores it), and Claude Code does not protect it the way it protects `.git/`. If the test needs nothing from the project, a temporary folder outside it is fine too. Delete them when you are done; `/atlas:close` empties the folder in case something was left. What you learn goes into the assignment, the answer to the subagent, or the design.

## Resuming in a new session or on another computer

atlas's phase hook tells you, when the session opens, that you are in `phase: execute` and to read this file. Then:

1. **Read** `plan.md`, the `Tarea N · ` commits of `atlas/<topic>` (`git log --oneline`) and `run` in `_work.yaml`. If `run` has a scenario 2 or 3 half done, resume it before launching anything: it may change which tasks exist.
2. **Merge the worktree branches that have a finished task still pending in the current plan.** They only exist on the computer where the task was launched. List them with `git branch --list 'worktree-agent-*'` and take only those that come from `atlas/<topic>` (their fork point with `atlas/<topic>` is not on the main branch) and carry a `Tarea N · ` commit of a task that the plan still has pending. Skip the ones `run` marks as left after a conflict. Merge each one exactly as in "Merging a finished task".
3. **Relaunch the tasks that were running and did not finish** (no `Tarea N · ` commit), with a new assignment that says what is already done. If their old worktree is on this computer, remove it first: its subagent belonged to the earlier session and is no longer working, so unlocking it is safe. The old subagent IDs do not work in this session, so you cannot resume them with SendMessage.
4. **Go on** with the rest of the plan.

Do not relaunch tasks that already have a `Tarea N · ` commit: they are done, and doing them again would duplicate the work.

## When everything is merged

When every task of the plan is done and merged, and `atlas-test` is green in the project folder, tell the person: what was built, anything that came up along the way, and the points of "Para la revisión" that the review will have to check by hand. Tell them the next step is `/atlas:review`. Do not launch it yourself: each phase of atlas is launched by the person.
