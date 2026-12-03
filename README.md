# atlas

atlas is a Claude Code plugin for a team of one: a person and their agent take a feature from understanding to merge.

| Command | What it does |
| --- | --- |
| `/atlas:init` | Sets up and checks a project |
| `/atlas:understand` | Understands the code before changing it |
| `/atlas:design` | Designs the feature |
| `/atlas:plan` | Turns the design into a plan and runs it |
| `/atlas:review` | Reviews the result |
| `/atlas:close` | Merges and closes the work |
| `/atlas:debug` | Finds the cause of a bug |

## Requirements

- Claude Code 2.1.330 or later.
- git and jq.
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

Then run `/atlas:init` in each project where you want to use atlas.

## Update

Auto-update is off for third-party marketplaces, and nothing arrives until `version` in `plugin.json` changes. Update by hand:

```
claude plugin marketplace update atlas
claude plugin update atlas@atlas
```

Then run `/reload-plugins` in your session.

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
