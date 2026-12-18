# Formats of an atlas design

Reference for `/atlas:design`: what each file of the design folder `.atlas/<topic>/` looks like. Read it when you write the skeleton, a part, a note or a backlog issue, or when you check a brief.

Section names (of the brief and of the parts) can be written in the person's language; the examples below give them in English, with the Spanish names atlas's own design uses in brackets. What does not change with the language is marked "fixed": scripts and other agents read it exactly as written.

## The brief, `BRIEF.md`

Written by `/atlas:understand`, or by `/atlas:debug` when the work starts from a bug. Once the person confirmed it, nobody edits it again, `/atlas:design` included: it describes the problem, which hardly changes while designing, and what the person said stays as they said it. Its open questions travel as notes into the parts instead (see the skill).

| Section | What it holds |
|---|---|
| Problem (Problema) | What is wrong or missing, and why it matters. |
| For whom (Para quién) | Who has the problem. |
| Done when (Hecho cuando) | How we will know it is solved, with something that can be measured or checked: "the export of 10 000 orders takes under 5 s", not "fast". |
| Must / nice to have (Imprescindible / deseable) | What cannot be left out and what can. |
| Out (Fuera) | What this work will not do. |
| Known constraints (Restricciones conocidas) | Limits already known: a library, a deadline, a service. |
| Unchecked assumptions (Supuestos sin comprobar) | What we believe but nobody has checked. |
| Questions the design will answer (Dudas que resolverá el diseño) | Open questions, including any solution the person proposed, written as a question. |
| Resumes (Retoma) | Only if backlog issues come into this work: "Retoma #12, #15". |

A brief written by `/atlas:debug` has two more sections:

| Section | What it holds |
|---|---|
| How to reproduce (Cómo se reproduce) | The numbered steps that make the bug appear, and what is seen (the error, the log line, file:line). |
| Cause (Causa) | What causes it, with its evidence (file:line, the temporary test that confirmed it). If the cause was not found, what is known and what was ruled out. |

Whoever designs a fix needs both: how to see the bug, to know when it is gone, and what causes it, so the design fixes the cause and not the symptom.

## The skeleton, `_work.yaml`

```yaml
phase: design
parts:
  01-export-endpoint:
    status: closed
    what: "The endpoint that streams the CSV"
  02-permissions:
    status: reopened
    what: "Who can export what"
    reason: "2026-12-01: 03 needs managers to export other teams' orders"
  03-ui:
    status: pending
    what: "The export button and its progress"
```

Fixed: the keys `phase`, `parts`, `status`, `what`, `reason`, `design_review` and `run`, the values of `status` (`pending`, `in_progress`, `draft`, `closed`, `reopened`) and of `phase` (`understand`, `design`, `plan`, `execute`, `review`, `close`), and the indentation: two spaces before a part's name and four before its keys. `atlas-criteria` reads this file line by line, and the phase hook reads `phase:` to remind you where you are after a new session or a compaction.

- A part's name is its file name without `.md`: `NN-name`, numbered in the order of the skeleton.
- `reason` is there only while the part is `reopened`: the date and why. When the part is closed again, remove it; git keeps it.
- After the final review: a top-level line `design_review: hecha <date>`, for example `design_review: hecha 2026-12-03`. `/atlas:plan` does not start without it.
- `run` is written during execution and `review` after `/atlas:review`; `/atlas:design` does not write them.
- The skeleton is provisional: if while designing a part turns out not to fit, change it with the person (add, split or merge parts, change a `what`).

## A part, `NN-name.md`

```markdown
---
depends_on: [01-export-endpoint]
---
# 02 · Permissions

What it does, in two or three sentences.

## Criteria
- c1. Given <situation>, when <action>, then <result>.
  Must not: <what cannot happen>.
- c2. (quitado 2026-12-02: pasa a i1.)

## Instructions
- i1. `<file>`: <what that text says, including what the agent must not do>.

## Decisions
- 2026-12-01: <decision>, because <reason>.

## Notes (not decided)
- 2026-12-01, from 01: <what was seen and should be taken into account>.
```

In Spanish the sections are "Criterios", "Instrucciones", "Decisiones" and "Apuntes (sin decidir)".

**`depends_on`** lists the parts this one builds on. An empty part file, as created with the skeleton, can start with `depends_on: []`.

**Items** (fixed, because `atlas-criteria` and `atlas:plan-checker` read them):
- Each criterion is a line starting with `- c<n>. ` and each instruction one starting with `- i<n>. `. A continuation line ("Must not: …") is indented under its item.
- The numbers belong to the part and never change. A new item takes the next free number of its list, even when lower numbers were removed.
- A removed item keeps its number and line, and its text starts with `(`: `- c3. (quitado 2026-12-02: <reason>)`, or the same with the reason in the person's language, always starting with `(`. An item whose text starts with `(` counts as removed. When a criterion turns out to be an instruction (or the other way round), remove it like that and say where it went: `- c3. (quitado 2026-12-02: pasa a i4.)`.
- The plan quotes them as `02 c3` or `04 i2`, and `atlas:plan-checker` checks that every current one is covered. If a number depended on the position, reopening a part would make an old quote point at a different item.

**Criterion or instruction.** Ask: is it guaranteed by code that a test can run, or does it depend on what a model decides when it reads a text?
- A criterion is a result a test checks without going through a model: what code, a script or a hook does. "Given a commit with red tests, the hook blocks it": a test breaks a test, tries the commit and looks at whether it is blocked. Write it as given / when / then, with a "must not".
- An instruction is something an agent has to do, which can only be achieved by writing it in its text: a skill, an agent's definition, a protocol. It names the file (or files) and says what that text says, including what the agent must not do. "`protocols/execute.md`: the main agent does not touch the code; every code change is made by an implementer." It is an instruction even if its effect is visible later, as a commit or a message.
- A rule with no exceptions goes to a hook, and then the hook has its criterion; the text can also carry the instruction that explains the why.
- The "Instructions" section exists only in projects that have texts for an agent. Most projects do not, and their parts have only criteria.

The plan covers each criterion with tests and each instruction with the task that writes the file it names; the reviewer later checks that the file says it. That is why the two are kept apart: each one is checked in a different way.

**Decisions** carry a date and their why, and are written as decisions, never as a description of the system: a description goes stale and a later agent would read it as true. Write only those someone could undo by accident for not knowing the why.

They are always up to date: a part holds only the decisions valid now. When a new one comes in, look for the ones it touches, fully or partly, in this part and in the others, and merge them into one that says what holds now, with its why and the date of the last change. If what was dropped matters, because someone could come back to that idea without knowing it already failed, say it in one sentence: "X was ruled out, because Y". The old text stays in git's history.

For example, instead of three decisions in a row ("there is a `_run.yaml` log", "correction: it stays out of git", "correction: there is no log"), there is one: "there is no separate log: what was done comes from the `Tarea N · ` commits. A `_run.yaml` was ruled out, because …". Whoever reads a part does not have to merge several decisions in their head, and a decision read alone never gives a false idea.

**Notes** ("Apuntes") are things seen while working on another part that we believe will apply here, but are not decided. Each one says its date and which part it came from. Only `pending` parts have notes: when a part is started they are reviewed with the person, and by the time it is `draft` or `closed` each has become a criterion, an instruction or a decision, or was dropped. If the checker warns that a note clashes with a part, and the note is kept, write under it what it clashes with and why:

```markdown
- 2026-12-01, from 02: exports could be scheduled every night.
  Clashes with 01, decision of 2026-12-02 (the endpoint only streams on request and stores no files): a nightly export would need stored files.
```

## A backlog issue

What comes up and will not be done in this work, but should not be lost, becomes a GitHub issue in the project's repo with the `atlas` label (fixed). This is the only definition of its format; whoever opens an issue follows it.

The title says in a few words what it is: `/atlas:understand` chooses which issues to read by the title alone. The body has these fields, in this order:

- **What** (required): what it is.
- **From**: where it comes from.
- **Not now, because**: why it is not done now.
- **Makes sense when**: when it would be worth doing.
- **Questions**: what is not clear, written as concrete questions.

Only "What" is always there; the other four are written only when there is something to put in them. The text of the issue, the names of the fields included, is in the person's language.

```
Title:  Tests per area in projects with two languages
Body:   What: one test command for web/ and another for api/.
        From: part 07 of the design of <topic> (2026-12-01).
        Not now, because: no project needs it yet.
        Makes sense when: a project has web and api with different tests.
        Questions: should the areas run in parallel? Does a change in api/ need the web/ tests too?
```

`/atlas:understand` reads the open ones at the start of each feature, and there each is taken in or closed.
