# atlas

atlas is a Claude Code plugin for a team of one: a person and their agent take a feature from understanding to merge.

| Command | What it does |
| --- | --- |
| `/atlas:init` | Checks and sets up a project for atlas, once per project |
| `/atlas:understand` | A conversation to understand what you want and why; it ends in a `BRIEF.md` you confirm |
| `/atlas:design` | Turns the `BRIEF.md` into a design, one part at a time, in `.atlas/<topic>/` |
| `/atlas:plan` | Turns the design into a plan you approve in plan mode, then runs it |
| `/atlas:review` | Checks that the result does what was agreed |
| `/atlas:close` | Merges the work into main, leaving the design out, and closes it |
| `/atlas:debug` | Instead of `/atlas:understand`, for a bug you bring: finds its cause and writes a `BRIEF.md`; it does not fix it |
| `/atlas-backlog` | Files an idea as an issue in the project's backlog, with the `atlas` label; you see it and accept it before it is created |
| `/atlas-report` | Files a bug or an idea for atlas as an issue in atlas's repository; you see it and accept it before it is created |

`/atlas-backlog` and `/atlas-report` function only in the desktop app. Outside it they warn you and repeat the idea, so it is not lost. If you write one while the agent is working, it will run at the end of its turn. Either command asks where the issue should be worked: instead of this session, beside it, or in this same session.

## Requirements

- Claude Code 2.1.330 or later.
- git 2.31 or later, and jq. With an older git, the setting that turns on atlas's git hooks is ignored without any warning, so nothing would stop a design from reaching the main branch.
- GitHub, with `gh` installed and logged in.

`/atlas:init` checks all of this.

## Install

```
claude plugin marketplace add J04L/atlas
claude plugin install atlas@atlas
```

Or in one step, inside Claude Code:

```
/plugin install atlas --marketplace J04L/atlas
```

After installing, open a new session (or resume the one you had with `claude --resume`): the control of what reaches the main branch is turned on when a session starts. Then run `/atlas:init` in each project where you want to use atlas; that one does not need a new session.

## Update

Auto-update is off for third-party marketplaces, and nothing arrives until `version` in `plugin.json` changes. Update by hand:

```
claude plugin marketplace update atlas
claude plugin update atlas@atlas
```

Then open a new session or resume the one you had (`claude --resume`), because the control of what reaches the main branch is turned on when a session starts.

## Develop

Load the plugin from a checkout in a separate session:

```
claude --plugin-dir ~/atlas
```

Run the tests:

```
npm ci
bin/atlas-test
```
