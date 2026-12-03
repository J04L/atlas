---
name: plan
description: Turns an atlas design whose parts are all closed, and that has passed its final review, into a plan of tasks for atlas:implementer subagents, gets it approved with plan mode's native dialog, and on approval starts executing it in the same session. The person uses it with /atlas:plan once /atlas:design says the design is ready.
disable-model-invocation: true
allowed-tools:
  - Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)
  - Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria:*)
---

# /atlas:plan

You turn a closed design into a plan, the person approves it with plan mode's native dialog, and then you execute it yourself, as it is, in this same session. Planning and executing are one thing: you execute with what you understood while planning, so there is no other command and no clearing of the context in between.

## In short

1. **Check before anything.** Find the design with `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. If any part in `_work.yaml` is not `closed`, say which ones and stop. If `_work.yaml` has no `design_review`, say the design's final review is missing and stop. Otherwise write `phase: plan` in `_work.yaml`, commit and push.
2. **Plan outside plan mode, editing no file.** To learn which files each task touches, launch `atlas:explorer`; do not read the code yourself for that. Build the coverage from `${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria <design folder>`.
3. **Write the plan in the format below**: "Ya cubiertos", "Para la revisión", and the tasks with "Cubre", "Quién" (always `atlas:implementer`), "Modelo" (always written), "Depende de", "Produce", "En paralelo con", "Ficheros", "Qué hace", "Tests" and "Hecha cuando".
4. **Go over it yourself**: signatures in "Produce" match those in "Depende de", no task carries written code, and whatever no test checks is in "Para la revisión".
5. **In one single turn**: `EnterPlanMode`, write the plan to the plan file the harness names, launch `atlas:plan-checker` with that path and the design folder, fix and relaunch it until it finds nothing missing, then `ExitPlanMode`.
6. **Rejected with comments**: fix the plan without leaving plan mode, relaunch the plan-checker if what a task covers changed, ask again. Do not start executing.
7. **Approved**: a hook copies the plan to `.atlas/<topic>/plan.md`. Write `phase: execute` in `_work.yaml`, commit `plan.md` and `_work.yaml`, push, read `${CLAUDE_PLUGIN_ROOT}/protocols/execute.md` and execute the plan as it is, with this same context.

You do not write project code at any point: every task in the plan goes to an `atlas:implementer`.

## 1. Before starting

Run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. It prints one line per design branch: `atlas/<topic>`, a tab, and `.atlas/<topic>`. The design you plan is the one of the branch you are on. If you are not on any `atlas/<topic>` branch, tell the person which designs exist and ask which one; with a single one, propose switching to it.

Then read the design's `_work.yaml`:

- **Every part has to be `closed`.** If some part is `draft`, `reopened` or anything else, tell the person which ones are missing and do not start. A plan over an open design would cover criteria that may still change, and tasks would be built on decisions nobody has closed.
- **`design_review` has to be there** (`design_review: hecha <date>`). If it is missing, tell the person the final review of the design has not been done and that it is the next step in `/atlas:design`; do not start. The final review looks at the whole design, which no single part shows; without it the plan would rest on a design nobody has read end to end. This happens, for example, when the last part was closed and the session was left before the review.

With both checks passed, write `phase: plan` in `_work.yaml`, commit it and push the branch. The phase hook reads that line to remind you, after a new session or a compaction, where the work is.

## 2. Planning, outside plan mode

You plan in normal mode and enter plan mode only at the end, to ask for approval. When Claude Code enters plan mode it injects its own planning flow (explore with Explore agents, launch Plan agents…), which clashes with atlas's and cannot be removed; entering at the end means that, when it arrives, the plan is already done. So do not follow that injected flow, and do not explore again or redo the plan once inside plan mode.

The price of planning outside plan mode is that the harness no longer stops you from editing. So while you plan you edit no file: not the code, not the design, not configuration. The only file you touched is `_work.yaml`, for the phase, before planning.

### Reading what you need

- **The design**: the parts in the design folder and `BRIEF.md`. Read them yourself; you built them with the person.
- **The coverage list**: run `${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria <design folder>` (for example `${CLAUDE_PLUGIN_ROOT}/bin/atlas-criteria .atlas/csv`). It prints every current criterion and instruction of the closed parts, one per line as `NN cN: text` or `NN iN: text`, with continuation lines indented; removed ones do not appear. It is the same list the plan-checker reads, so building the coverage from it means the two of you are looking at the same thing.
- **The code**: to know which files each task creates or changes, which names and signatures already exist, how the tests are set up and what the code already does, launch `atlas:explorer` with concrete, numbered questions. Several explorers at once are fine for unrelated areas, and you can keep asking one with SendMessage instead of launching another. Do not read the code yourself for this: the explorer returns each answer with its evidence (file:line), and your context stays free for executing the plan afterwards.

### Coverage: every criterion and instruction goes somewhere

Every line that `atlas-criteria` prints ends up in exactly one of these places, cited by its exact number (`02 c3`, `04 i2`; `07 c1` is not `07 c10`):

- **In the "Cubre" of one or more tasks.** A criterion is covered by the task whose tests check it. An instruction is covered by the task that writes the file it names; if it names several files, each of those files has to be written by some task that covers it. For example, an instruction for `skills/plan/SKILL.md` and `protocols/execute.md` is covered only when both files are written by tasks that list it.
- **In "Ya cubiertos"**, when the code already does it: with the reason and the proof (file:line, from the explorer). It gets no task, but it is not forgotten in silence either. If it is worth keeping it from breaking, say which task adds a test for it.

Appearing only in "Para la revisión" does not count as covered: that section is for what a covered item asks and no test can check.

**Group criteria; do not make one task per criterion.** A task is the smallest unit that has its own test and makes sense to review on its own. Criteria that are solved together (the same endpoint, the same script) go in the same task, and one criterion can be spread over several tasks. Left to itself, planning tends to make a task per criterion, which multiplies tasks that cannot be checked alone. What only exists to support something else (configuration, scaffolding, documentation) goes inside the task that needs it, not in a task of its own. Every task ends in something that can be checked by itself.

The order inside a task (write the test, see it fail, implement, see it pass, commit with `Tarea N · `) does not go in the plan: it is in the `atlas:implementer` definition, and repeating it in every task would lengthen the plan without deciding anything.

### Who and which model

- **"Quién" is always `atlas:implementer`.** You do not take code tasks yourself: a task of yours would have no `Tarea N · ` commit, which is how the review and the close know a task is done, and code is the implementer's job.
- **"Modelo" is always written** (`haiku`, `sonnet`, `opus`), chosen for what the task needs. The implementer's definition has no model on purpose; a subagent launched without one inherits yours, which may cost more, or do less, than the task needs.

### Parallel tasks

Two tasks go "En paralelo con" each other only when all of this holds:

- they share no file, not even a test file or a fixture;
- neither depends on the other, directly or through a third one;
- `.claude/atlas.json` does not say `"parallel": false`. With `false` no task is in parallel with any other: the project cannot give each worktree its own test resources (database, ports), and two tasks at once would step on each other's tests.

How they actually run in parallel is decided at execution time (the execution protocol), not here.

### Values from the design go literally into the tests

When the design fixes a value (a limit, a message, a name, a separator), the task's "Tests" carries it exactly as the design says it: `took longer than` in stderr, `540` seconds, the `;` separator. Do not summarise it or swap it for a vague word ("often", "an error", "a reasonable limit"). The implementer only sees the assignment you write from the plan, and a vague value lets a test pass with the wrong behaviour.

### A project with no tests

If `.claude/atlas.json` says `"test": null` and the plan has tasks that bring tests, the task that installs the test framework also writes `test` in `.claude/atlas.json`, and `install` too if the framework needs one. Put that in its "Ficheros", "Qué hace" and "Tests", and make the tasks with tests depend on it. You do not write that configuration yourself: `/atlas:init` prepares the project's configuration once, in one place, and in this one case the task that makes tests possible is the one that knows the command.

### Every line decides something, or it goes

A line decides a file, a name, a signature, a value or a test. Code that the signature and the tests already determine is left out, and so are phrases that decide nothing ("handle the edge cases", "TBD"). The plan can be long; what it cannot do is write the code twice. It is read by you, who execute it with this context, and by the person, who approves it; both have the context, so it can be terse. The implementers never read it: when you launch each task you write its assignment in your own words.

## 3. The plan format

The field names and section names stay exactly as below, in Spanish, because other files read them (the plan-checker, the execution protocol, `atlas:reviewer`); the text inside them is in the person's language.

```markdown
# Plan: <tema>

Diseño: <ruta de la carpeta del diseño>

## Ya cubiertos
- 02 c2: lo da requireAuth (src/app.ts:40); se comprueba con un test en la tarea 2.

## Para la revisión
- 03 c1 pide que la barra avance cada 2 s; los tests comprueban que llegan
  avisos de avance, pero no cada cuánto con 500.000 pedidos reales.

## Tareas

### Tarea 2 · Endpoint de descarga
- Cubre: 02 c1, 04 i2
- Quién: atlas:implementer
- Modelo: sonnet
- Depende de: tarea 1 (generateCsv(orders: Order[]): string)
- Produce: GET /orders/export → text/csv, fichero pedidos.csv
- En paralelo con: tarea 3
- Ficheros: crear src/routes/export.ts, tests/export.test.ts
- Qué hace: descarga de los pedidos del cliente con sesión, en CSV.
- Tests: cliente con 3 pedidos → 200, 3 filas más cabecera;
  sin sesión → 401. Comando: atlas-test export
- Hecha cuando: pasan los tests y tsc --noEmit no da errores.
```

What each field means:

- **Ya cubiertos**: criteria or instructions the code already meets, each with the reason and the proof (file:line). Write "Ninguno" if there are none, so it is clear you looked.
- **Para la revisión**: what the design asks but no test checks (a timing with real data, behaviour that only shows in a real session, wording in a text file). `/atlas:review` uses it to know what to look at by hand.
- **Cubre**: the criteria and instructions the task solves, by part and number (`02 c3`, `04 i2`).
- **Quién**: `atlas:implementer`.
- **Modelo**: the model the task is launched with.
- **Depende de**: what the task needs from other tasks, with the exact signature ("nada" if nothing). A task is never in parallel with one it depends on.
- **Produce**: what the task creates for other tasks, with the exact signature: functions with their types, endpoints with method and response, scripts with their arguments and output.
- **En paralelo con**: the tasks that can run at the same time as this one ("ninguna" if none).
- **Ficheros**: the files it creates or changes, with "crear" or "cambiar".
- **Qué hace**: one line. The full assignment is what you write when launching the task.
- **Tests**: the cases with concrete values (input → expected result) and the command, through `atlas-test`.
- **Hecha cuando**: what has to be true for the task to count as done.

### Replanning

If during execution the plan or the design has to change (scenarios 2 and 3 of the execution protocol), you write a new, whole plan in this same format and through the same road: plan mode, the plan-checker and the person's approval. On top of the format above:

- It starts with a section **"Ya hechas"**: every task already done, as it was (its "Cubre" too), with its commit: `- Hecha: a1b2c3d`.
- New tasks follow the numbering: if the last one was task 5, the next is task 6. A new task can undo something from a done one ("Tarea 7 · quitar la tabla que creó la tarea 2").
- "Para la revisión" keeps the points of what is already done.

That way `plan.md` never loses anything: the reviewer still sees what each done task covers and what it has to look at by hand.

## 4. Before asking for approval

The plan-checker checks one thing only: that the plan forgets nothing of the design. The rest you go over yourself, and the person judges it when approving:

- **Signatures match**: every "Depende de" names exactly what some task's "Produce" gives (same name, same arguments, same types), and every task it depends on comes earlier.
- **No task carries written code.** Signatures, names and test values, yes; function bodies, no.
- **"Para la revisión" is complete**: whatever a covered criterion or instruction asks that no test checks is written there.
- Every task has all its fields, parallel tasks share no file, "Depende de" makes sense, and there is no filler.

## 5. Approval, in one turn

With the plan finished and gone over, do all of this in the same turn, without stopping in between:

1. Call `EnterPlanMode`. It enters without asking for confirmation.
2. Write the plan to the plan file the harness gives you. That file is what `ExitPlanMode` shows the person and what the hook copies; do not explore or rethink the plan here.
3. Launch `atlas:plan-checker` with the path of the plan file and the design folder. If the design has many criteria and instructions, launch several at once, each with some of the parts, and tell each one which parts are its own. It reads `atlas-criteria` and the plan by itself and returns "Sin faltas" or what is missing or badly covered, each with its number and the reason.
4. If it returns findings, check each one, fix the plan file and launch it again. Do not ask for approval with findings still open: a plan that forgets a criterion produces a feature that does not do what was agreed, and nothing later would catch it until the review.
5. Call `ExitPlanMode`. When asking, tell the person to approve keeping the context: executing relies on what you understood while planning.

Nothing forces the plan-checker to run (it is an instruction of this skill, not a hook); it is here because an agent can look at whether a task really covers each point, and not only whether its number appears. If in plan mode the plan-checker cannot run `atlas-criteria` (this has not been tried yet), tell the person and check the coverage yourself against the list you already have, item by item, before asking for approval.

## 6. If the person rejects it

The person can approve, reject with comments, or edit the plan in the native dialog. If they reject it with comments, fix the plan file without leaving plan mode. If the fix changed what a task covers (a task split, merged or removed, a "Cubre" changed), launch the plan-checker again as above. Then ask for approval again with `ExitPlanMode`.

A rejection is never a go-ahead: do not start executing, and do not write any code, until the person approves.

## 7. When the person approves

A hook on `ExitPlanMode` copies the approved plan to `plan.md` in the design folder (`.atlas/<topic>/plan.md`). The harness's plan file belongs to one computer and is temporary; `plan.md` travels with the branch, so `/atlas:review` can read it on any computer. Check that `plan.md` is there and is the approved plan; if the hook did not write it, write it yourself from the plan file.

Then, without another command and without clearing the context:

1. Write `phase: execute` in `_work.yaml`.
2. Commit `plan.md` and `_work.yaml`, and push the branch.
3. Read `${CLAUDE_PLUGIN_ROOT}/protocols/execute.md` and follow it: execute the plan as it was approved, launching each task with `atlas:implementer`.

The execution instructions live in that protocol and not at the end of this skill so that they survive compaction: the phase hook tells you to read it again when a session opens or after compacting.

## What you do and do not do

- You do not write or fix the project's code, not even a small fix: that is an implementer's job, and its `Tarea N · ` commit is how atlas knows the work is done. Your own commits here are the design's files (`_work.yaml`, `plan.md`).
- You can run temporary tests to check something (whether a command exists, how a tool answers). Write their files in `.atlas/tmp/`, or outside the project if they need nothing from it, and delete them when you are done.
- You do not write `.claude/atlas.json`: that is `/atlas:init`'s job, except for the task described under "A project with no tests".
