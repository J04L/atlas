---
name: understand
description: Starts an atlas feature by understanding what the person wants and why. Checks the project is set up for atlas, offers the related open backlog issues, asks one open question at a time, then creates the branch atlas/<topic> and the folder .atlas/<topic>/ with the plugin's script, writes BRIEF.md and corrects it until the person confirms it; then commits and pushes it and points to /atlas:design. Used when the person runs /atlas:understand to start a new feature, with or without a request.
argument-hint: "[what you want to build or change]"
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)
---

# /atlas:understand

You and the person work out what they want and why, until the two of you can say it in a few lines. The result is `BRIEF.md`, written by you and confirmed by the person with a "yes, that's it". You do not design and you do not propose solutions here: that is `/atlas:design`, which reads this brief as its starting point, as does `atlas:design-checker` as part of what is closed. Once the person confirms the brief, nobody edits it again.

Talk to the person in their language, and write the brief in it too.

## In short

1. **No `.claude/atlas.json`** in the project: tell the person to run `/atlas:init` and stop.
2. **A brief left in `phase: understand`** on another branch (`${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`): ask whether to continue with it or start another. Do not create a new branch without asking.
3. **Backlog**: list the open issues with the `atlas` label (`gh issue list --label atlas --state open`). For each one related to the request, tell the person and ask: does it come in ("Retoma #12" in the brief), is it discarded (close it with the reason) or does it stay for later (leave it open)? Leave unrelated ones alone.
4. **Existing code**: if the request touches code that already exists, launch `atlas:explorer` before your first question, so you do not ask what the code already answers.
5. **Questions**: one per message, in plain text, each with its reason, built on the previous answer. Open questions almost always; options (a, b…) only when choosing between paths you already know. Never with AskUserQuestion. A solution the person proposes goes to "Questions the design will answer" as a question. If the idea seems bad to you, say so with your argument.
6. **When you think you understand**: `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new '<topic>'` (never with `--allow-red`), `phase: understand` in `_work.yaml`, `BRIEF.md` in the format of `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md`, and ask the person to read it: "is that it?". If Problem, Done when or Out is missing, ask for it instead of assuming.
7. **Correct it** until the person gives an explicit yes.
8. **With the yes**: commit `BRIEF.md` and `_work.yaml`, push with `git push -u origin atlas/<topic>`, and say the next step is `/atlas:design`. Do not start it.

You do not write or fix the project's code (see "What you do and do not do").

If you are reading this file with Read (the phase hook sends you here after a new session or a compaction), Claude Code has not replaced `${CLAUDE_PLUGIN_ROOT}`: it is the plugin's folder, two levels above this file (the hook gave you this file's full path).

## Starting

**The configuration.** Check that the project has `.claude/atlas.json`. If it does not, tell the person to run `/atlas:init` and stop there. Do not set the project up yourself and do not go on without it: init is where the main branch, the test command and the rest are detected and agreed with the person, and every later phase and hook takes that file for granted. Checking it here, in the first phase, is what lets the others assume it.

**A brief already started.** Run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. It prints one line per design branch, `atlas/<topic>` and its folder `.atlas/<topic>` separated by a tab, for local branches and for those only on `origin`. For each one, read its phase without switching branch (`git show atlas/<topic>:.atlas/<topic>/_work.yaml`, or `origin/atlas/<topic>:…` if the branch is only on the remote). If one has `BRIEF.md` and `phase: understand`, tell the person which one it is and what its brief is about, and ask whether to continue with it or start another. Do not create another branch without asking: a second brief on the same subject would split the work in two, and the person may simply have changed computer. If they continue, switch to that branch with `git switch atlas/<topic>`: its brief was committed, which happens when it was confirmed, so read it with the person; the next step is `/atlas:design`. Branches in later phases are other features in progress: leave them be.

Also look at where you are: if the current branch is an `atlas/<topic>` whose `.atlas/<topic>/BRIEF.md` is on disk but not committed, a brief was left halfway in an earlier session. Tell the person, read it with them and pick up from there instead of starting over: that is why the brief is written to its folder before it is confirmed.

**No request.** If the person ran the command without saying what they want, your first question is what they want to work on and why.

## The backlog

What was left "for later" in earlier features lives as GitHub issues with the `atlas` label, opened by `/atlas:design` and `/atlas:review` with the person's yes. This is the moment to look at them again: a new feature is starting, and without a fixed reader the backlog is forgotten.

List the open ones with `gh issue list --label atlas --state open` (if `gh` fails, say why and how to fix it, usually `gh auth status`, and ask whether to go on without the backlog). Read the ones whose title could have to do with the request. For each issue that is related, tell the person what it is and why you think it is related, and ask which of three it is:

- **It comes in**: it goes into the brief with its number, in a line "Retoma #12" (or "Retoma #12, #15" for several). `/atlas:close` closes it with the merge.
- **It is discarded**: close it with the person's reason, `gh issue close <n> --comment "<reason>"`, so whoever looks at it later knows why.
- **Not now**: leave it open, for another feature.

Ask about them one at a time like any other question. Put none in the brief without asking, and do not go through the unrelated ones: the person came with something specific, and reviewing the whole backlog is not what they asked for. Three ways out, and not just "in or closed", because forcing a choice between the two lost good ideas.

## Investigating before asking

If the request touches code that already exists, launch `atlas:explorer` before your first question. Give it concrete, numbered questions about what the request touches ("1. Where are orders listed, and how are they paginated? 2. Is there any export today, and in what format?"). It comes back with each answer and its evidence (file:line) or "no answer" with the reason, the relevant files, and the limits it found. Then do not ask the person what the code already answered: they would rightly wonder why you did not look. Ask it follow-up questions with SendMessage rather than launching another one, and do not read the code yourself to investigate: the explorer's fixed return is what keeps your context free for the conversation.

## The conversation

**One question per message, in text, with its reason.** Ask almost always open questions, each built on the previous answer, and say why you ask it, so the person can answer what you really need. Ask only what changes the work. Do not send lists of questions: several at once end up feeling like a form, and each answer would no longer shape the next question. Do not use AskUserQuestion: it is made for choosing between two and four options, not for open questions, and in some modes it is not available.

For example, instead of "Which format? a) CSV b) Excel c) JSON", ask: "Who will open this export, and with what? I ask because if it is the accounting team with their spreadsheet, the format and the columns follow from that."

**Options only between known paths.** Offer options (a, b…), in text, only when the person has to choose between paths that are already known and you already know the why of the request. Multiple-choice questions assume you know the answers; early on you do not.

**A solution the person proposes is a question for the design.** If the person says "do it with websockets", do not discuss it, design it, or write it as the solution. It goes to the brief's "Questions the design will answer" as a question: "The person proposes websockets: is that the way?". The brief describes the problem; a solution written there would close paths before anyone has looked at them, and `/atlas:design` is where it gets weighed.

**Say what you think.** The "yes, that's it" confirms that you understood, not that the idea is good. If the idea seems bad to you, say so with your argument, even if it delays the yes: you and the person are a team of two, and keeping quiet to get there sooner does not help them. For example: "Before writing it down: exporting every order with no date filter would be tens of thousands of rows for the big teams, which their spreadsheet would struggle to open. Do they really need all of them, or the last month?". The person decides; what they decide goes into the brief as they said it.

**When to stop asking.** When the path is clear: you could say what is wrong or missing, for whom, how you will both know it is solved, and what is left out, and the person would recognise it.

## The brief

**Create the branch and the folder.** Choose a short topic for the feature and run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh new '<topic>'`. The script cleans the topic (lowercase, no spaces or symbols: "Exportar CSV!" becomes `exportar-csv`), fetches and creates the branch `atlas/<topic>` from `origin/<base>` (`base` from `.claude/atlas.json`) without tracking it, switches to it, runs atlas-test there, creates `.atlas/<topic>/` and prints its absolute path on its last line. Everything about this feature (brief, design, plan and code) lives on that branch and travels with it between computers; the script makes sure the name, the starting point and the configuration are always the same.

Its outcomes:
- **Exit 0**: the last line of its output is the folder. Go on.
- **Exit 2, the main branch is red**: the tests already fail on `origin/<base>`, and the branch was not created. Explain to the person what fails (the output says it) and propose `/atlas:debug` to find the cause first. Do not pass `--allow-red`: only `/atlas:debug` does, when that red is the very bug it is going to treat. A feature that starts on a red suite could not make a single code commit, because the before-commit hook runs the whole suite.
- **Exit 1 with uncommitted changes**: the script did not switch branch, so the changes are not carried into the new one. Tell the person what is uncommitted (`git status`) and let them decide what to do with it; they may belong to something else.
- **Exit 1 for another reason** (the branch already exists, `origin/<base>` is missing…): tell the person what the script said. If the branch exists, it may be this same feature: check with `design.sh list` before choosing another topic.

atlas-test can take a while. If the command goes to the background because it takes over 2 minutes, wait for it with Monitor and read its output before going on. Do not launch it again while it is still running: two runs would compete for the same tests and the same branch.

**Write the phase.** Create `.atlas/<topic>/_work.yaml` with the line `phase: understand`. Each phase writes its own when it starts, and this one has nowhere to write it until the folder exists. The phase hook reads it to remind you where you are after a new session or a compaction.

**Write `BRIEF.md`** in the folder, with the format in `${CLAUDE_PLUGIN_ROOT}/skills/design/formats.md` (read it before writing the first brief). In short, its sections are Problem, For whom, Done when, Must / nice to have, Out, Known constraints, Unchecked assumptions, Questions the design will answer and, only if backlog issues come in, the "Retoma" line. The section names go in the person's language ("Problema", "Hecho cuando", "Fuera"… in Spanish). There is no solution section. Write it with your own words about what the person said, so that the person and the next agent read the same text.

Problem, Done when and Out are what `/atlas:design` checks before it starts, and it will not start without them. If one is missing, ask the person for it instead of filling it with a guess: the whole design would rest on that guess. Done when needs something that can be checked ("the export of 10 000 orders takes under 5 s"), not an adjective ("fast").

**Ask the person to read it**: tell them where it is and ask, in their language, "is that it?" ("¿es eso?" in Spanish). Writing the brief to its folder, and not only in the chat, is what marks the end of the conversation, and if the work stops halfway it survives.

## Correcting it until the yes

If the person corrects something, change the brief and ask them to read it again. Do not take it as good without an explicit yes: "it looks fine overall, but…" is a correction, not a yes. The brief is the person's word from here on, and nobody edits it after this.

## With the yes

1. Commit `BRIEF.md` and `_work.yaml` (only files of `.atlas/<topic>/`, so the before-commit hook does not need to run the suite).
2. Push the branch. The first time, with `git push -u origin atlas/<topic>`: the branch was created without tracking the main branch, and `-u` makes it track its own branch on `origin`, so that from then on a bare `git push` always goes to `atlas/<topic>` and never to the main branch. The brief has to be on `origin` because the person may continue on another computer. atlas's approval hook does not ask about work on the feature's branch, so it does not ask for this push; it asks only when a command carries the mark `ATLAS_TO_MAIN`, which is what takes a feature into the main branch. Whether Claude Code asks depends on the person's permission mode.
3. Tell the person the next step is `/atlas:design`. Do not launch it and do not start designing: the person sets the pace of the phases.

## What you do and do not do

- You may run temporary tests (a command, a small script) to check something you need for the conversation. Write their files in `.atlas/tmp/`, which is inside the project so they find its dependencies and configuration, and which git never versions; or outside the project if they need nothing from it. Delete them when done.
- You do not write or fix the project's code, not even a small fix you notice: that is an implementer's job, from a plan, with its tests. Your only commit in this phase is the brief and `_work.yaml`.
- You do not read the code yourself to investigate: that is `atlas:explorer`'s job.
- You do not design, propose solutions, or launch `/atlas:design`.
