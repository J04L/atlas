---
name: review
description: Reviews an atlas feature once its plan has been executed, answering one question, whether what was built does what was agreed. It launches atlas:reviewer against the design, decides each finding (apply with an atlas:implementer, discard, ask the person, or send to the backlog), makes one pass of fixes and leaves the review recorded in _work.yaml. The person uses it with /atlas:review when every task of the plan is done and merged.
disable-model-invocation: true
allowed-tools:
  - Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)
  - Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*)
---

# /atlas:review

The review answers one question: does what was built do what was agreed? You are the judge. `atlas:reviewer` reads the design and the branch and brings you findings, each with its evidence; you check each one and decide what happens to it. Nothing is applied on its own, and you do not fix code yourself.

## In short

1. **Check that every task is done.** Find the design with `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. Every task in `plan.md` needs its `Tarea N · ` commit on `atlas/<topic>`. If any is missing, say which ones and stop, without writing the phase.
2. **Write `phase: review`** in `_work.yaml`, commit and push, before launching the reviewer.
3. **Launch `atlas:reviewer`** with the design folder and the request to review the branch against the main branch. Do not paste the design, the plan or the history into the message: it reads them itself.
4. **Do not run the suite again.** Every task commit and every merge already passed it.
5. **Decide each finding** after checking its evidence: apply, discard (with the reason), ask the person, or backlog. A finding that contradicts something the person decided is always a question for them.
6. **One pass of fixes.** Each fix goes to an `atlas:implementer` with a test that fails first and a commit `Arreglo N · `, and you merge it like any task. The reviewer is not launched again on the fixes.
7. **Backlog only with the person's yes**: an issue with the label `atlas` and its why.
8. **Finish**: write `review: hecha <date>` in `_work.yaml`, commit and push. Give the person the list of what was fixed, what was discarded and why, and what went to the backlog, and say the next step is `/atlas:close`.

You do not write or fix the project's code at any point: that is an implementer's job.

## 1. Before starting

Run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. It prints one line per design branch: `atlas/<topic>`, a tab, and `.atlas/<topic>`. The design you review is the one of the branch you are on. If you are not on any `atlas/<topic>` branch, tell the person which designs exist and ask which one; with a single one, propose switching to it.

Then check that every task of the plan is done. Read `.atlas/<topic>/plan.md`: its tasks are the `### Tarea N · <title>` headings, plus any listed under "Ya hechas" if the plan was redone during execution. A task is done when `atlas/<topic>` has a commit whose message starts with its exact `Tarea N · ` prefix (`git log --oneline <main branch>..HEAD`). Match the whole prefix with the middle dot, so that `Tarea 1 · ` does not count as `Tarea 12 · `. The main branch is the `base` in `.claude/atlas.json`; where this skill says main branch, it means that one.

- **If any task has no commit**, tell the person which ones are missing and stop. Do not write the phase, and do not review what is there. What is done comes from the commits (the execution protocol works the same way), and a review of half a feature would judge criteria that a missing task was going to meet, and would report as broken what simply is not built yet. Since the review cannot start, the phase stays as it was. A common case: a task finished in another session or on another computer and its `worktree-agent-<id>` branch was never merged. The way forward is to finish the execution (`${CLAUDE_PLUGIN_ROOT}/protocols/execute.md`, "Resuming in a new session or on another computer"), not to review.
- **If every task has its commit**, write `phase: review` in `_work.yaml`, commit and push the branch, and only then launch the reviewer. The phase hook reads that line to remind you, after a new session or a compaction, that you are reviewing and that this skill is the one to read.

## 2. Launching the reviewer

Launch `atlas:reviewer` with the Agent tool. Its message carries two things:

- the design folder, `.atlas/<topic>`;
- what to review: the changes of the branch `atlas/<topic>` against the main branch (name it, for example `main`), leaving out the design folder.

That is all. Do not paste the brief, the parts, `plan.md` or a summary of how the execution went: the reviewer reads the design and the plan by itself, and the branch against the main branch is exactly what was built. Pasting them would fill its context twice, and your summary would steer it towards your reading of the design, when its value is reading it with fresh eyes.

The reviewer does not run the tests, and neither do you. Every `Tarea N · ` commit passed `atlas-test` in the hook before each commit, and every merge passed it in the execution, so following the flow the branch cannot arrive here red; and whatever the tests of the criteria say is already checked. The reviewer judges what running cannot show: whether the design was understood.

**What it returns:**

- **Breaches**, each with its evidence: file:line and the criterion, instruction or decision that is not met, with why. "Sin incumplimientos" is the normal answer, not a sign that it looked badly.
- **"Para la revisión"**, point by point from `plan.md`: met, not met, or cannot be verified.
- **What it could not judge**, with the reason.
- **Clear bugs** it happened to see. It does not go looking for them.
- Maybe an opinion (a tension, an improvement, style). Those are not breaches.

## 3. Deciding each finding

A finding is a breach, a "Para la revisión" point that is not met, or a clear bug. Before deciding anything about one, check its evidence yourself: open the file at the line it cites and see whether it says what the reviewer claims, and look at the criterion, instruction or decision it quotes in the design. A finding without evidence does not count, and one whose evidence does not hold is discarded with that reason. You can run temporary tests to check something; see "What you do and do not do".

Then every finding gets exactly one of these four outcomes. None is applied without deciding, and none is left without an outcome:

| Outcome | When | What happens |
|---|---|---|
| apply | it is real and belongs to this feature | an `atlas:implementer` fixes it, with a test that fails first and a commit `Arreglo N · `; you merge it like any task (section 4) |
| discard | the evidence does not hold, or the design does not ask for it | you say why, and the reason goes in the final list |
| ask | you cannot decide alone | you ask the person |
| backlog | it is real but minor, and it is not worth fixing now | with the person's yes, an issue with the label `atlas` and its why (section 5) |

**If a finding contradicts something the person decided, ask them.** Do not apply it and do not discard it on your own. For example, the reviewer says the export should use commas because another export in the repo does, and part 02 records that the person chose semicolons: applying it would undo their decision, and discarding it would hide that the reviewer saw a tension. The person's decisions are in the brief and in the "Decisiones" of each part (the section names may be in the person's language), and also in what they told you in this session. The same goes for a fix that would need to change a closed part of the design: that is the person's call, and changing the design follows the short cycle of scenario 3 in `${CLAUDE_PLUGIN_ROOT}/protocols/execute.md`.

**"Para la revisión" points the reviewer could not verify**, and whatever it could not judge, have no fix to apply: check what you can (a temporary test, reading the code through `atlas:explorer`), and give the person the rest in the final list, so they know what nobody checked.

**Opinions** are not findings. Pass on to the person those worth hearing; if they want one kept for later, it goes to the backlog like any other item.

Decide all the findings before launching any fix, and gather your questions and the backlog proposals into one message to the person, so they answer once instead of being interrupted fix by fix.

## 4. One pass of fixes

Every finding decided as "apply" goes to an `atlas:implementer`. You do not fix code, not even a one-line fix: it would fill your context, and the implementer's rules (test first, `atlas-test` in the hook before each commit, the debugging protocol, coming back with `pregunta` when a fix would change something decided) are what make a fix trustworthy.

Launch and merge them the way the execution protocol launches and merges tasks. Read `${CLAUDE_PLUGIN_ROOT}/protocols/execute.md` if you do not have it in mind, especially "The assignment", "The return", "Merging a finished task" and "Removing a worktree". The differences:

- **Number and description.** Number the fixes from 1 within this review: `Arreglo 1`, `Arreglo 2`… The Agent tool's `description` starts with `Arreglo N · `, for example `Arreglo 2 · Separador del CSV`, and the implementer's commit starts with the same prefix. It stays exactly like that, in Spanish, with the middle dot. A separate prefix keeps fixes apart from the plan's tasks: with `Tarea N · ` a fix would be taken for a task of the plan.
- **Model.** Always give it explicitly (`haiku`, `sonnet`, `opus`), chosen for the fix. The implementer's definition has no model on purpose; without one it inherits yours.
- **The assignment**, in your own words: how the code is now, the finding with its evidence (file:line), what the design says (the criterion, instruction or decision, with its part), the test that has to fail before the fix and pass after it, with concrete values, the `Arreglo N · ` number, and that it works in its own worktree and touches nothing outside its files. Do not paste the reviewer's whole report or the plan.
- **How many at once.** Up to 3 fixes at a time, only when they touch no file in common, and one at a time if `.claude/atlas.json` says `"parallel": false`. Fixes that touch the same file go one after the other, so they do not conflict when merging.
- **Merging.** When a fix comes back `hecha`, merge its `worktree-agent-<id>` branch into `atlas/<topic>` exactly as a task: `install` if the dependencies changed, migrations, `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test` in the project folder, remove the worktree, delete the branch, push. The fix passed the tests in its commit, and the merge passes them again because two changes that pass separately can fail together; that is the only time the suite runs in the review. If a merge conflicts, abort it, remove the worktree, and launch that fix again once the other is merged, with an assignment that says what changed.
- **Returns.** `hecha con dudas`: read the doubts before merging. `pregunta` or `bloqueada`: understand the cause first. If the fix would change something the person decided or a closed part, ask the person; otherwise answer the implementer with SendMessage.

`atlas-test` may take over 2 minutes; Claude Code then moves it to the background and tells you. Wait for it with Monitor or its completion notice and read the output before going on. Do not launch it again while it runs.

**One pass, and no second review.** When the fixes are merged, the review is done: do not launch `atlas:reviewer` again on them, and do not run the suite apart from the merges. Each fix is checked by its failing-first test, by the hook on its commit and by `atlas-test` after merging; reviewing every fix again leads to a loop with no end, because a reviewer asked to find problems always finds something.

**After compacting**, launch nothing again: the reviewer's findings and your decisions are kept in the summary, and the implementers working on fixes are still working. Wait for their returns and go on. **In a new session**, the reviewer's findings and your decisions are not on disk: tell the person what the branch shows (the `Arreglo N · ` commits already there, and any `worktree-agent-<id>` branch with a finished fix that is not merged yet) and decide with them how to go on.

## 5. The backlog

Something real but minor that is not worth fixing in this feature goes to the backlog, which is a GitHub issue in the project's repository with the label `atlas`. Only with the person's yes: propose it, say why it is not worth doing now, and open it only if they agree. Without that yes, the finding is discarded or fixed, whichever the person prefers.

An issue says where it comes from, what it is, why not now, and when it would make sense. For example:

```
gh issue create --label atlas --title "Exportación CSV por lotes" --body "Desde: revisión de .atlas/csv (2026-12-04).
Qué: la exportación carga todos los pedidos en memoria antes de escribir el CSV.
Ahora no, porque: los clientes de hoy tienen menos de 5.000 pedidos.
Tiene sentido cuando: un cliente pase de 100.000 pedidos."
```

The text is in the person's language. The why matters because the backlog has a reader: `/atlas:understand` lists these issues when the next feature starts and offers each related one to the person, who needs to know why it was left out to decide whether it comes in now. A finding written only into a pull request's description is never read again.

## 6. Finishing

When every finding has its outcome and every fix is merged:

1. Write `review: hecha <date>` in `_work.yaml` (today's date, `YYYY-MM-DD`, from `date +%F`). The key and the value stay exactly like that, in Spanish.
2. Commit it and push the branch. `/atlas:close` checks that line before closing, and `_work.yaml` travels with the branch, so the review counts as done on any computer.
3. Give the person the final list:
   - **Fixed**: each fix with its `Arreglo N · ` commit and what it fixed.
   - **Discarded**: each one with its reason.
   - **Backlog**: each issue with its number.
   - Also what nobody could verify or judge, and any question the person left open.
4. Tell them the next step is `/atlas:close`. Do not launch it yourself: each phase of atlas is launched by the person.

Do not keep anything you did not fix to yourself. The person closes the feature based on this list, and a finding that disappears silently is one they would have wanted to decide on.

## What you do and do not do

- You do not write or fix the project's code, not even a small fix: that is an implementer's job, and its `Arreglo N · ` commit is how the fix is recorded. Your own commits here are the design's files (`_work.yaml`) and the merges that bring in the implementers' work.
- You can run temporary tests to check a finding (reproduce what the reviewer describes, see how a command answers). Write their files in `.atlas/tmp/`, which is inside the project so they find its dependencies and configuration and git never versions it, or outside the project if they need nothing from it, and delete them when you are done.
- You do not use `/code-review`: it does not take the design as context, and some of its options apply or publish changes on their own. The person can still run it by hand whenever they want.
