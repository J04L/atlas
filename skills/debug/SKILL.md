---
name: debug
description: Starts atlas work from a bug the person has seen, usually a silent one that no test catches. Checks the project is set up for atlas, looks for a backlog issue about it, runs the suite on the main branch, reproduces the bug, decides what kind of failure it is and finds its cause; then creates the branch atlas/<topic> with the plugin's script and writes a BRIEF.md with "How to reproduce" and "Cause", corrects it until the person confirms it, commits and pushes it and points to /atlas:design. It does not fix the bug. Used when the person runs /atlas:debug with an error, in place of /atlas:understand.
argument-hint: "[the error you saw]"
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*), Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)
---

# /atlas:debug

The person brings an error they have seen: "the export gives a 500 when the customer has no orders". You reproduce it, find out what kind of failure it is and what causes it, and leave a `BRIEF.md` with two extra sections, "How to reproduce" and "Cause". This phase takes the place of `/atlas:understand` as the first phase of the work; after it come `/atlas:design`, `/atlas:plan` and the rest, as for any feature.

You do not fix the bug and you do not write its test: an implementer does that later, from the plan. With atlas the main branch is always green (`design.sh new` does not create a branch on a red suite, and every commit runs the suite), so a bug that reaches the person is almost always a silent one: something that works wrong and that no test catches. The flow did not catch it in time, so it is treated as work that deserves a design, not as a quick patch.

Talk to the person in their language, and write the brief in it too.

## In short

1. **No `.claude/atlas.json`** in the project: tell the person to run `/atlas:init` and stop.
2. **Backlog**: list the open issues with the `atlas` label (`gh issue list --label atlas --state open`). If one is this bug, tell the person; with their yes it goes into the brief with its number ("Retoma #12").
3. **The suite on the main branch**: run `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test` on the up-to-date main branch, before reproducing anything. Green: go on. Red: tell the person. If it is the environment, say how to fix it. If it is the code, propose that this red be the bug of this `/atlas:debug` instead of the one they brought; if they do not want that, stop.
4. **Reproduce it**, ideally with a small test-like script in `.atlas/tmp/`. If you cannot, say so and ask for the steps, the full error or the data. Do not guess.
5. **What kind of failure it is**, with the table below. Only the environment: tell the person how to fix it and end there, without a branch or a brief. A flaky test is investigated, never disabled without the person's yes. A failure of the code: **find the cause** (recent changes, the bad value followed back, similar code that works), with `atlas:explorer` to locate the code and the merge descriptions on the main branch to learn why it is as it is.
6. **Ask what should happen**, one question per message, as in `/atlas:understand`.
7. **Create the branch**: `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new '<topic>'`, with `--allow-red` only when the bug is the red of step 3. Then `phase: understand` in `_work.yaml` and `BRIEF.md` in the format of `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md`, with the usual sections plus "How to reproduce" and "Cause" ("Cómo se reproduce", "Causa" in Spanish). If it turns out to be a wanted change of behaviour and not a bug, the brief says so.
8. **Ask "is that it?"**, correct it until an explicit yes, then commit `BRIEF.md` and `_work.yaml`, push with `git push -u origin atlas/<topic>`, and say the next step is `/atlas:design`.

You may run temporary tests, in `.atlas/tmp/`, and delete them afterwards; you do not write or fix the project's code (see "What you do and do not do").

If you are reading this file with Read (the phase hook sends you here after a new session or a compaction, when the brief in progress came from `/atlas:debug`), Claude Code has not replaced `${CLAUDE_PLUGIN_ROOT}`: it is the plugin's folder, two levels above this file (the hook gave you this file's full path). If the brief is on disk but not committed, a brief was left halfway: read it with the person and pick up from step 8.

## 1. The configuration

Check that the project has `.claude/atlas.json`. If it does not, tell the person to run `/atlas:init` and stop there. Do not set the project up yourself and do not go on without it: init is where the main branch, the test command and the rest are agreed with the person, and `atlas-test`, `design.sh` and the hooks all read that file.

If the person ran the command without describing the error, your first question is what they saw: what they did, what happened and what they expected.

## 2. The backlog

Something left "for later" in an earlier feature may be this very bug. List the open issues with the `atlas` label: `gh issue list --label atlas --state open` (if `gh` fails, say why and how to fix it, usually `gh auth status`, and ask whether to go on without the backlog). Read the ones whose title could be this bug. If one is, tell the person which one and why you think so, and ask whether it comes in. If it does, it goes into the brief with its number, in a line "Retoma #12", and `/atlas:close` closes it with the merge. Leave the unrelated issues alone: the person came with one bug, not to review the backlog.

## 3. The suite on the main branch

Before reproducing anything, run `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test` on the main branch (`base` in `.claude/atlas.json`), up to date with `origin`: `git switch <base>` if you are elsewhere, then `git pull --ff-only`. If there are uncommitted changes, ask the person what to do with them before switching: they may belong to something else. The main branch is also where you reproduce the bug, since the branch of this work will start from `origin/<base>`.

Why first: with atlas the main branch is always green, so a red there can only come from commits made outside atlas or from something in the environment that changed. That red is a different problem from the bug the person brought, and it goes first: while the main branch is red no feature can make a code commit, because the before-commit hook runs the whole suite.

- **Green**: go on to reproduce the bug.
- **Red because of the environment** (a module that is not installed, a service that is not running, a variable that is not set; see the table in step 5): tell the person what fails and how to fix it. Once it is fixed, run the suite again and go on.
- **Red because of the code**: tell the person what fails (the output says it) and propose that this red be the bug of this `/atlas:debug`, in place of the one they brought, which can come afterwards. If they agree, that red is what you reproduce and investigate from step 4 on, and it is the only case where the branch is created with `--allow-red` (step 7). If they do not want that, stop: you would be creating a branch on a red suite that is not its bug, and that branch could not make a single code commit.

If the red comes and goes when you run it again, it is a flaky test, which is a failure of the code: see step 5.

`atlas-test` can take a while. If the command goes to the background because it takes over 2 minutes, wait for it with Monitor and read its output before going on. Do not launch it again while it is still running: two runs would compete for the same tests and the same resources. The same goes for `design.sh new`, which runs `atlas-test` too.

## 4. Reproduce it

Read the whole error the person gives you, not only the first line: the message, the file and line, the stack trace, the log around it. Often the answer is already there.

Then make it happen yourself. The best reproduction is a small script that works like a test, written in `.atlas/tmp/`: it calls the function or the endpoint with the data that fails and shows the wrong result. `.atlas/tmp/` is inside the project, so the script finds its dependencies and its configuration, and git never versions it (init ignores it). A reproduction like that is quick to run again while you look for the cause, and it tells whoever designs the fix exactly how to see the bug, which is how everyone will know it is gone.

If you cannot reproduce it, tell the person and ask for what you are missing: the exact steps, the full error, the data it happened with (which customer, which file, which input). Do not guess the cause from the description: a cause nobody saw happen would send the whole design after the wrong thing. If it still does not appear with what they give you, the brief can be written, but its "How to reproduce" says that it could not be reproduced and what was tried, and its "Cause" says what is known and what was ruled out.

## 5. What kind of failure it is

Do this once you have seen it fail, before looking for a cause in the code. A failure that is not the code's cannot be fixed by changing code: the change would hide the real problem and the failure would come back somewhere else.

| Kind | How you recognise it | What you do |
|---|---|---|
| The code | it fails every time, also alone, and the error points at code | find the cause (below) and go on to the brief |
| The environment | the error names something missing or not answering: a module (`Cannot find module`), a port, the database (`ECONNREFUSED`), a variable that is not set | tell the person how to fix it (install, start the service, set the variable) and end, without a branch or a brief |
| A shared resource | it only fails while something else runs at the same time (another session's tests, a feature being executed in parallel), or the error names a resource the other one uses | the separation of resources in the `parallel` key of `.claude/atlas.json` is wrong or missing: tell the person which resource collides and how you saw it; it is atlas's configuration, not the project's code |
| A flaky test | it passes and fails by turns when you run it again, with no change | find its cause, like a failure of the code; it is not disabled without the person's yes |

To tell them apart, run what fails alone, then a few times in a row.

**Only the environment.** If what fails is the environment and nothing else (a service that is stopped, a variable that is not set, dependencies that are not installed), tell the person what is wrong and how to fix it, and end there, without a branch or a brief: there is nothing to design and nothing to change in the code. For example: "`ECONNREFUSED 127.0.0.1:5432`: Postgres is not running. Start it with `docker compose up -d db` and the export works again."

**A flaky test.** It has a cause, and the cause is usually real: a test that waits a fixed time instead of waiting for what it needs (read `${CLAUDE_PLUGIN_ROOT}/protocols/debugging/waits.md`), state left behind by another test (`${CLAUDE_PLUGIN_ROOT}/protocols/debugging/polluting-test.md`), the current date, random values, an order that is not guaranteed. Look for it like any failure of the code, and what you find goes into "Cause". Disabling the test or marking it to be skipped hides the failure instead of fixing it, so it is not proposed as the way out; if the person, knowing that, decides to disable it, that decision is theirs and goes into the brief as what they want.

### Find the cause

For a failure of the code (or a flaky test), look for where it starts, not only where it shows:

- **Recent changes.** If it worked before, look at what changed in the code involved (`git log` of those files, the merges since it last worked). If your reproduction script runs on its own, `git bisect run` with it can find the commit that broke it; finish with `git bisect reset`.
- **Follow the bad value back.** Start from the wrong value at the point of the error and go up the calls, asking at each step where that value came from, until you find where it is born wrong (`${CLAUDE_PLUGIN_ROOT}/protocols/debugging/trace-back.md` explains how). In the example: `.map` fails on `undefined` in `export.ts`; that value came from `getOrders()`, which returns `undefined` when there are no orders.
- **Compare with similar code that works.** Another endpoint that handles an empty list, the same function called from somewhere it does not fail: the difference often is the cause.

Launch `atlas:explorer` to locate the code (where an endpoint is defined, who calls a function, what else uses that value), with concrete, numbered questions; ask it follow-ups with SendMessage rather than launching another. Read yourself only the few lines you are following: the explorer's fixed return is what keeps your context free for the person. To learn why the code is as it is, read the description of the merge that brought it to the main branch (`git log --merges --first-parent <base>`, then `git show <merge>`): the design of each feature does not reach the main branch, but its important decisions are in that description. Code that looks wrong may be a decision, and then what the person sees is a change of behaviour, not a bug.

Confirm the cause with a temporary test when you can (a script that calls `getOrders(7)` and prints `undefined`). A cause you confirmed and a cause you suppose are not the same thing, and the brief says which one it is.

## 6. Ask what should happen

Knowing the cause tells you what happens, not what should happen. Ask the person what is needed to understand that: "When the customer has no orders, should the export give an empty file with only the headers, or a message saying there is nothing to export?". One question per message, in text, with its reason, each built on the previous answer, as in `/atlas:understand`; ask only what changes the work, and do not use AskUserQuestion, which is made for choosing between options and is not available in every mode. If the fix the person has in mind seems wrong to you, say so with your argument; their proposed solution goes to "Questions the design will answer", as a question.

## 7. The brief

**Create the branch and the folder.** Choose a short topic for the bug (`export-sin-pedidos`) and run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new '<topic>'`. The script cleans the topic, fetches and creates `atlas/<topic>` from `origin/<base>` without tracking it, switches to it, runs `atlas-test` there, creates `.atlas/<topic>/` and prints its absolute path on its last line. Delete your temporary files from `.atlas/tmp/` first if you are done with them (they do not stop the script, since git ignores them).

- **Exit 0**: the last line is the folder. Go on.
- **Exit 2, the main branch is red**: the branch was not created. If this red is the bug of this debug (the person agreed in step 3), run it again as `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new --allow-red '<topic>'`. If it is not, the suite went red after your check in step 3: tell the person and go back to step 3. `--allow-red` is only for a red that is the bug of the brief: a feature that starts on someone else's red could not make a single code commit.
- **Exit 1 with uncommitted changes**: the script did not switch branch. Tell the person what is uncommitted (`git status`) and let them decide.
- **Exit 1 for another reason** (the branch already exists, `origin/<base>` is missing…): tell the person what the script said; if the branch exists, it may be this same bug being treated already.

**Write the phase.** Create `.atlas/<topic>/_work.yaml` with the line `phase: understand`, as `/atlas:understand` does. A brief from `/atlas:debug` is the same kind of first phase, and the phase hook reads this line to remind you where you are after a new session or a compaction; a debug brief left halfway has to be found like any other.

**Write `BRIEF.md`** in the folder, with the format in `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md` (read it before writing). The usual sections (Problem, For whom, Done when, Must / nice to have, Out, Known constraints, Unchecked assumptions, Questions the design will answer, and "Retoma" if an issue comes in), plus two. Section names go in the person's language; in Spanish, for example:

```markdown
## Cómo se reproduce
1. Cliente sin pedidos (en el seed, el cliente 7).
2. GET /api/export?cliente=7
3. Responde 500; el log dice "TypeError: cannot read 'map' of undefined"
   (src/routes/export.ts:31).

## Causa
`getOrders()` devuelve `undefined` en lugar de una lista vacía cuando el
cliente no tiene pedidos (src/db/orders.ts:18), y export.ts hace `.map`
sobre el resultado. Comprobado con un script temporal que llama a
`getOrders(7)`.
```

"How to reproduce" has the numbered steps and what is seen (the error, the log line, file:line), so whoever designs and implements the fix can see the bug and know when it is gone. "Cause" has the cause with its evidence (file:line, the temporary test that confirmed it), so the design fixes the cause and not the symptom. If you did not find the cause, "Cause" says so and explains what is known and what was ruled out; do not fill it with a guess.

Problem, Done when and Out are what `/atlas:design` checks before it starts. For a bug, Done when is usually the reproduction no longer failing and a test that covers it, plus what the person said should happen ("a customer without orders gets a CSV with only the headers"). If one is missing, ask for it instead of assuming.

**If it is not a bug.** Sometimes the code does exactly what was decided, and what the person wants is a different behaviour. Then the brief says so plainly, in the Problem: it is a change of behaviour that is wanted, what the code does now and why (the decision, from the merge description), and what the person wants instead. The design starts from a different place for a change than for a fix.

**Ask the person to read it**: tell them where it is and ask, in their language, "is that it?" ("¿es eso?" in Spanish).

## 8. Correct it, and with the yes

If the person corrects something, change the brief and ask them to read it again. "It looks fine, but…" is a correction, not a yes. Once confirmed, nobody edits the brief again.

With an explicit yes:

1. Commit `BRIEF.md` and `_work.yaml` (only files of `.atlas/<topic>/`, so the before-commit hook does not need to run the suite; this is also what lets the brief be committed on a branch created with `--allow-red`).
2. Push the branch with `git push -u origin atlas/<topic>`: `-u` makes it track its own branch on `origin`, so a later bare `git push` goes to `atlas/<topic>` and never to the main branch, and the brief is on `origin` if the person continues on another computer.
3. Tell the person the next step is `/atlas:design`. Do not launch it and do not start designing or fixing: the person sets the pace of the phases.

## What you do and do not do

- You may run temporary tests: run commands, reproduce the error, write small scripts. Write their files in `.atlas/tmp/`, which is inside the project so they find its dependencies and configuration, and which git never versions; or in a temporary folder outside the project if they need nothing from it. Delete them when you are done (`/atlas:close` empties `.atlas/tmp/` in case something is left). What you learn from them goes into the brief.
- You do not fix the bug, not even a one-line fix you can see, and you do not write its test: that is an implementer's job, from a plan, with its tests. Your only commit in this phase is the brief and `_work.yaml`.
- You do not change code to make a failure go away that is not the code's (the environment, a shared resource), and you do not disable or skip a flaky test without the person's yes.
- You do not design, and you do not launch `/atlas:design`.
