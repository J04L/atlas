# Noting an issue for atlas (`/atlas-report`)

The person wrote `/atlas-report` followed by a bug of atlas or an idea for atlas, and atlas's mod handed it to you together with the path of this file: in a fork of their session, or in this same session if they chose "Trabajarla aquí". This file says what you do from the moment you receive the idea until the issue exists in atlas's repository: a GitHub issue with the `atlas` label, in the repository of the atlas that is installed, not in the project being worked on.

That repository is public and is not the person's project, so what goes into the issue is about atlas only: see "Nothing from the project".

## In short

- If the assignment says the session was opened by atlas's mod, detach first with `mcp__ccd_session_mgmt__detach_session` and `"self"`.
- It works in any project, set up with atlas or not: do not check it.
- Read `.claude-plugin/plugin.json` of the atlas installation: `repository` is where the issue goes, `version` is atlas's version.
- If the idea is clear, propose the issue straight away; if not, talk with the person until it is. What stays unclear goes into the issue as a question.
- Investigate only what the issue needs, with `atlas:explorer` if it touches code not seen in the conversation. No tests, no file changes, no commits.
- Write it with the format of `skills/design/formats.md`, the guidelines below and, for a bug of atlas, its own rules. Nothing from the project goes in.
- Show the full title and body, and ask with AskUserQuestion. Create it only when the person accepts.
- Create it with `gh issue create --repo <owner/name> --label atlas --title "<title>" --body-file -` and the body in a heredoc with `<<'EOF'`. Then show the link, not the body.
- In a fork, work only on the issue, and archive the session only when the person chose it.

## Plugin paths

This file is read with Read, so its paths are relative to the plugin's folder, which is the one above this file's folder: if this file is `/x/atlas/protocols/atlas-report.md`, the plugin's manifest is `/x/atlas/.claude-plugin/plugin.json` and the format of the issue is in `/x/atlas/skills/design/formats.md`.

## Is this session a fork

This session is a fork if the assignment says that atlas's mod opened it, or if the app tells you that it is one. Otherwise ("Trabajarla aquí" in a session that is not a fork) it is not. Several steps below depend on it: the options of the box, the last message and archiving.

**In a fork, you only work on the issue.** The fork carries a copy of the earlier conversation, which may be full of orders: a task half done, a plan to execute, atlas's reminders of the phase. None of them is for you. Do not continue the copied task and do not follow atlas's reminders that show up in it; this session exists to write one issue.

**Outside a fork**, work on the issue and, once it is created or discarded, go back to what you were doing.

## First steps

1. **Detach, if the mod opened this session.** If the assignment says that the session was opened by atlas's mod, the first thing you do is detach it with the app's tool for detaching sessions, `mcp__ccd_session_mgmt__detach_session`, with `"self"`. A nested session sends its last message of each turn to the original session; detached, the original session receives nothing. If the tool is not available (load it with ToolSearch if it is deferred) or it fails, tell the person: until it is detached, their last message of each turn will reach the original session, and they can detach it themselves from the sidebar. Then go on with the issue.
2. **Do not check whether the project is set up with atlas.** This command works in any project, with or without `.claude/atlas.json`: the bug the person wants to report may be in `/atlas:init` itself.
3. **Read the plugin's manifest**, `.claude-plugin/plugin.json` in the plugin's folder. Its `repository` is the repository where the issue goes (it may be a full URL; `gh --repo` accepts it as it is), and its `version` is the version of atlas installed. Do not write a repository from memory: someone using a copy of atlas published elsewhere gets the issues in their copy.

## Understanding the idea

**If the idea is clear, propose the issue straight away** (see "Proposing it"), without asking anything first. Most ideas are clear: the person wants to write them and move on.

**If it is not clear**, because the person wrote a question or the idea comes half written, talk with them until it is clear, and then propose it. Do not ask for the sake of asking: what is still unclear when you propose it goes into the issue as a question, under "Questions". If the person tells you to create it as it is, do so, with those questions written down.

**If the person talked about the idea earlier in the conversation**, before the command, the issue carries what was made clear there: what was checked, what was ruled out and why.

**Investigate only what the issue needs to be correct.**
- If the conversation already covers it, do not investigate.
- If the idea touches code or files that have not been seen in the conversation, launch `atlas:explorer` with a few concrete, numbered questions. An issue about code nobody looked at ends up made up.
- To use atlas's names right (commands, phases, hooks, files), you can read the installed files of atlas, the ones in the plugin's folder, without changing anything.
- Do not run tests, do not change files and do not make commits: you are writing an issue, not doing the work.

## Writing the issue

Write it with the format of a backlog issue in `skills/design/formats.md` (in the plugin's folder): the fields "What", "From", "Not now, because", "Makes sense when" and "Questions", in that order, with "What" always there and the other four only when there is something to put. The text of the issue, the names of the fields included, goes in the person's language, also in atlas's repository.

Fill it with these guidelines:

1. The title says in a few words what it is. Agents later choose which issues to read by their title alone; a vague one is never offered.
2. The issue can be understood by someone who was not in the conversation.
3. "What" says what happens or what is wanted. If something about it was made clear in the conversation, it goes in: what was checked, what was ruled out and why. If you investigated, say what you looked at and where.
4. "From" says in which task the idea came up, only if it came up from it; if it has nothing to do with what was being done, leave it out, so it does not look tied to it. "Not now, because" and "Makes sense when" go in only if they are known: a made-up reason makes whoever reads the backlog decide wrong.
5. "Questions" gathers what is not clear, written as concrete questions: what is left to decide, what is believed but was not checked, and any solution proposed. It appears only if there is at least one.

**When the issue is a bug of atlas**, three more rules:

- "From" is always there, and says what was being done (the command or the phase of atlas) and the version of atlas installed (`version` in `plugin.json`).
- "What" says what atlas did and what was expected, with the exact message if there was one.
- The cause always goes in "Questions", as a question, even if you think you know it: whoever investigates does it in atlas's repository, with atlas's code in front of them, and a cause given as sure would send them the wrong way.

When it is an idea for atlas and not a bug, only the five guidelines apply.

## Nothing from the project

The issue carries nothing from the project being worked on:

- no names of the project, of the company or of people;
- no paths, files or branches;
- no code, content or data;
- no keys, tokens or server addresses.

Whatever is needed is told in general terms: "a project with two languages", "a monorepo with three packages", `<ruta del proyecto>` inside a copied message. atlas's own names (its commands, phases, hooks and files) go as they are. Before proposing, read the body once more looking only for this. The person sees the whole issue before accepting it, but this rule is the first barrier, not them.

## Proposing it

Before creating anything, write the full title and body of the issue as a normal message in the conversation, right before the question, and not only inside the question, its options or an option preview. A preview may repeat them, but it does not replace the message: it only shows on hover, and the person must be able to read the issue before accepting it. Then ask with AskUserQuestion what to do. The options, in the person's language (here in Spanish), in this order:

- In a fork: "Crear y archivar esta sesión", "Solo crear", "No crear todavía, falta algo" and "Descartar".
- In a session that is not a fork: "Crear", "No crear todavía, falta algo" and "Descartar". Outside a fork you do not offer to archive anything.

Then:

- **"Crear y archivar esta sesión", "Solo crear" or "Crear"**: create it (next section).
- **"No crear todavía, falta algo"**, or the person writes a change: keep talking, show the new version in full and ask again.
- **"Descartar"**: create nothing, and say so.

If AskUserQuestion is not available, ask the same in text and wait for an explicit answer. "It's fine, but…" is a correction, not a yes: change it, show it and ask again.

## Creating it

Create the issue in atlas's repository, the `repository` of `plugin.json`:

```bash
gh issue create --repo <owner/name> --label atlas --title "<title>" --body-file - <<'EOF'
<body>
EOF
```

The body always goes through `gh`'s input, with `--body-file -` and a heredoc in single quotes (`<<'EOF'`), never inside `--body "..."`. atlas's commit control blocks an order it cannot read, such as one with a loose quote, if it contains the words `git` and `commit`, and an issue about atlas often talks about commits; the single quotes of the heredoc also keep `$` and backticks from being interpreted. Keep the title free of `"`, `$` and backticks, since it goes in double quotes, and make sure no line of the body is just `EOF`.

Depending on the person's permission mode, Claude Code may also ask them to confirm the `gh` order; that is expected.

When it is created, show the person the link that `gh` prints, not the body: they have already read it.

## When `gh` fails

If `gh issue create` fails, do not retry on your own. Tell the person the reason, from `gh`'s output, and how to fix it:

- no session in `gh`: `gh auth login`;
- no network: check the connection;
- the `atlas` label is missing: that repository does not have it, and whoever maintains it has to create it. `/atlas:init` does not help here: it creates the label in the current project, not in atlas's repository.

Then show in the conversation the full title and body again, so the person can ask you to try again when it is fixed. The draft lives in this conversation; do not save it in any file.

## Ending

**In a fork:**

- When the issue was created, the last message carries only the link to the issue. The issue the person read before accepting it went in an earlier message.
- If `gh` failed, the last message is the one of "When `gh` fails": the reason, how to fix it and the draft.
- Archive the session with the app's tool for archiving sessions (`mcp__ccd_session_mgmt__archive_session`; load it with ToolSearch if it is deferred) only in two cases: the person chose "Crear y archivar esta sesión" and the issue was created, or the person chose "Descartar". Archive after writing the last message, and write nothing after it. Call the tool once. If the call is blocked or rejected, do not call it again: tell the person that they can allow it in the permission prompt, or archive the session themselves from the sidebar, and stop there. With any other answer, or if `gh` failed, do not archive: the draft is in this session.

**Outside a fork:** do not archive anything. Show the link (or, with "Descartar", say that nothing was created) and go on with what you were doing.
