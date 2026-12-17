---
name: init
description: Prepares a project for atlas. Checks that git (2.31 or later), a logged-in gh with access to the GitHub remote, and jq are there; detects the main branch and the project's commands; decides whether tasks can run in parallel; proposes everything at once and, after the person's yes, writes .claude/atlas.json and the rest of the setup, runs check and test, commits and pushes. The person runs it once per project, before the first feature, and again when something changes (another test framework, another way to close).
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*)
---

# /atlas:init

You prepare this project for atlas. The other phases take the configuration for granted: `/atlas:understand` and `/atlas:debug` stop and send the person here when `.claude/atlas.json` is missing, and the hooks read it to know how this project is checked. Setting it up once, here, means configuration problems show up now and not in the middle of a feature.

## In short

1. **Check what atlas needs** before anything else: a git repo with git 2.31 or later (`git --version`), `gh` really logged in (`gh auth status`), a GitHub remote you can access, and `jq`. If something is missing, say what and how to fix it, and stop.
2. **Find the main branch**: ask GitHub first, then git; if you are not sure, ask the person. Never assume it is called `main`.
3. **Detect** the project's commands, what a worktree needs, whether tasks can run in parallel, and how to close. Invent nothing: what you cannot find is `null` or a question.
4. **Propose everything at once**, saying where each line comes from. Write nothing before the person says yes.
5. **With the yes, write it in view** (Edit, or Write for a new file): `.claude/atlas.json` with all its keys, `worktree.baseRef: "head"` in `.claude/settings.json` keeping what is there, `.worktreeinclude` if needed, `.atlas/tmp/` and `.claude/worktrees/` in `.gitignore`, the exclusions of `.atlas/` and `.claude/worktrees/` in every tool that walks the repo, and the `atlas` label on GitHub only if it does not exist.
6. **Run `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test`** and wait for the result. If it is red, explain what that means for the next steps; the configuration is saved anyway.
7. **Commit everything** on the current branch and push it.

If `.claude/atlas.json` already exists, this is a relaunch: show what is there next to what you detect now and propose only the differences ("Relaunching" below).

Talk to the person in their language; this file is in English only because it is the plugin's language. You may run temporary experiments to find out how the project behaves (does vitest walk into dot folders? does the test command read `.env`?). Before the yes, `.atlas/tmp/` is not ignored yet, so put those files outside the project unless they need something from it; after the yes, use `.atlas/tmp/`. Delete them when you are done. You do not write or fix the project's code: that is an implementer's job in a feature. Your only commit here is atlas's configuration of the project.

## 1. Check what atlas needs

Atlas needs GitHub: the backlog is GitHub issues with the `atlas` label, and the `pr` way of closing uses pull requests. The git hooks that keep a design out of the main branch are turned on with a setting that git older than 2.31 ignores without any warning, so with an old git nothing would stop a design from reaching the main branch. And the hook scripts read what Claude Code passes them with `jq`; without it, in a project with atlas, they block every commit, whether or not a design is in progress, and they block whatever would take a design to another branch. That is on purpose: without `jq` they cannot tell what is safe. So check, in this order:

- **A git repo**: `git rev-parse --show-toplevel`. Work from that root.
- **`gh` logged in, for real**: run `gh auth status` and read its exit code and output. Do not take a `gh` in the PATH, or an old token in its config, as proof; an expired token fails here and nowhere else until it is too late. Fix: `gh auth login`.
- **A GitHub remote with access**: `git remote -v` shows a `github.com` remote, and `gh repo view --json nameWithOwner,viewerPermission` answers for it. If there are several remotes and `gh` does not know which one is the project, the fix is `gh repo set-default`. If there is no remote, the fix is creating the repo on GitHub (`gh repo create`) and pushing; that is the person's call, not yours. You need write access, because atlas pushes branches, opens issues and creates the label.
- **git 2.31 or later**: `git --version`. Fix: update git (`brew upgrade git` on macOS; on Debian or Ubuntu, a newer package or the git-core PPA).
- **`jq`**: `command -v jq`. Fix: `brew install jq` on macOS, `sudo apt install jq` on Debian or Ubuntu.

If anything fails, list everything that failed (not just the first one), with how to fix each, and stop. Do not go on to detect commands: a configuration written without these would not work anyway.

## 2. Find the main branch

It goes in `base`. Creating a feature branch, reviewing and closing all depend on it, and not every project calls it `main`; in atlas's texts, "main" means this branch.

1. Ask GitHub: `gh repo view --json defaultBranchRef --jq .defaultBranchRef.name`. GitHub is the reliable source.
2. If that gives nothing (for example, a repo with nothing pushed yet), ask git: `git symbolic-ref --short refs/remotes/origin/HEAD`, or `git ls-remote --symref origin HEAD`. `origin/HEAD` may not exist locally. Do not parse `git remote show`: its output is translated into the user's locale.
3. If the two disagree, or neither gives a clear answer, ask the person.

## 3. Detect

Look for each thing in this order, and also take into account any other source you find (a `justfile`, a `Taskfile`, a `CONTRIBUTING.md` that says how to run the tests, a `tox.ini`):

1. **The CI** (`.github/workflows/`): what it runs is what this project considers "passing". Use it as evidence for the person, not as steps to copy: CI also deploys, runs matrices, sets up services and caches. Understand what each step checks.
2. **The `scripts` in `package.json`.** The placeholder test that `npm init` writes ("no test specified") does not count as tests.
3. **The `Makefile`.**
4. **`pyproject.toml`** (pytest, ruff, mypy, their configuration sections).
5. **Each language's conventions**: `cargo test`, `cargo clippy`, `go test ./...`, `go vet ./...`.

When several sources agree, say so; when they disagree, the CI wins for what "passing" means, and you mention the difference.

### The keys of `.claude/atlas.json`

All of them are always written, with `null` where it applies. A missing key is not the same as `null`: if `test` is missing, the hook before each commit blocks every code commit, because it cannot tell "no tests" from "not configured".

| Key | What it is | How you fill it |
|---|---|---|
| `base` | the main branch | step 2 |
| `install` | installs the dependencies exactly as pinned | from the lockfile, in its frozen form: `package-lock.json` gives `npm ci`, `pnpm-lock.yaml` gives `pnpm install --frozen-lockfile`, `yarn.lock` gives `yarn install --immutable` (or `--frozen-lockfile` on Yarn 1), `bun.lock` gives `bun install --frozen-lockfile`, `uv.lock` gives `uv sync --locked`; for other ecosystems, the command that installs from the lockfile and fails if it is out of date. The lockfile also tells you the package manager for every other command. `"install": null` if the project has no dependencies to install |
| `test` | runs the tests: the ones that run the code to see whether it does what it should | the test command the CI runs, or the project's own. `"test": null` if there are no tests |
| `check` | reads the whole project without running it | see below. `null` if there is nothing of the kind |
| `format` | formats one file; `{file}` is its path | the writing form of the formatter, e.g. `pnpm prettier --write {file}`, `ruff format {file}`. `null` if there is no formatter |
| `skip` | globs whose changes need no checking | paths with no code, e.g. `["docs/**", "**/*.md"]`; `[]` if none. `.atlas/**` is always skipped without writing it |
| `parallel` | whether tasks can run in parallel, and how their test resources are kept apart | `true`, `false`, or `{"env": {...}, "setup": "..."}` (section "Can tasks run in parallel?") |
| `close` | how a feature is closed here: `"merge"` or `"pr"` | below |

**`check` is the read-only form.** Formatters and linters have a form that only looks (`prettier --check .`, `ruff check .`, `ruff format --check .`, `cargo fmt --check`, `eslint .`) and one that rewrites files (`prettier --write`, `ruff check --fix`, `eslint --fix`). The one that looks goes in `check`; the one that rewrites goes in `format`. A `check` that rewrote files would change the code behind the back of whoever is committing, and a failed check would turn into silently formatted files.

**`check` covers everything the CI checks without running the code**: types, lint and format, joined with `&&`. Each atlas commit runs `check`, so if `check` leaves out something the CI checks, a commit can pass atlas and then fail in CI (an unformatted file, with a CI that runs `prettier --check` and a `check` that only runs `tsc`). Anything that runs the code goes in `test`, not in `check`.

**If the CI leaves out something the project has** (it does not type-check and there is a `tsconfig.json`; it does not check formatting and there is a `.prettierrc`), tell the person as a possible improvement, with its reason, and offer to open it as a backlog issue with the `atlas` label: where it comes from (this init), what it is, why not now, and when it would make sense. Open it only with their yes. Do not change the CI yourself: it is the project's, and changing what "passing" means is the person's decision. Whether `check` itself includes that extra step is part of the proposal; say what it would cost if the code does not pass it today.

**What a worktree needs.** Each atlas task works in its own worktree, and a worktree only has the tracked files. Dependencies are installed there by atlas's worktree hook, with `install`. Ignored files the project needs in order to run (`.env`, `.env.test`, a local config) are copied by Claude Code if they are listed in `.worktreeinclude` (same syntax as `.gitignore`). Look at what the tests or the app read that git ignores, and propose those files for `.worktreeinclude`: only files that exist and that git ignores, since tracked files are already in every worktree.

**How to close.** Propose `"close": "pr"` only if the project has CI (workflows that run on pull requests): in a team of one, a pull request and a local merge end in the same merge, and the only thing the pull request adds is seeing the CI pass before it. Without CI, `"close": "merge"`. If the workflows only run on push to the main branch, say so: a pull request would show no checks.

## Can tasks run in parallel?

Only if the tests of two tasks running at the same time cannot step on each other. A shared database that two test runs fill and empty at once makes tests fail some times and not others, and nobody can tell why. So:

1. **Find what the tests share**: the test configuration and setup files, `.env.example`, `docker-compose.yml`, the `services` of the CI jobs, the code that opens connections or ports.
2. **For each resource, see whether one environment variable keeps it apart.** That is the usual way of working with several worktrees: each has its own env file, with its own database and port. It only works here if the variable is in an ignored env file that the project already reads (`.env`, `.env.test`…) and the variable already appears in it. That file goes in `.worktreeinclude`: when a task's worktree is created, Claude Code copies the file, and atlas's worktree hook rewrites the variable in the copy with the slot's value. Everything run in that worktree (tests, migrations, the server) then uses its own slot without doing anything special, and the file in the project folder is not touched. If the project only reads the variable from the shell's environment, it cannot be kept apart this way.

| Resource | How it is kept apart |
|---|---|
| Database (Postgres, MySQL) | `DATABASE_URL=…/shop_test_{slot}`, if the tests read the variable |
| Port | `PORT=300{slot}`, if it is read from a variable |
| Redis | `REDIS_URL=…/{slot}` (numbered databases) |
| SQLite with its path inside the repo | nothing to do: each worktree already has its own copy |
| Temporary files | `TMPDIR` per slot |
| Docker container with a fixed name, or a value hard-coded in the code | cannot be kept apart |

`{slot}` is the slot number (1, 2 or 3); at most three tasks run at once.

3. **Decide:**
   - **Nothing shared that needs keeping apart** → `"parallel": true`.
   - **Everything shared can be kept apart** → `"parallel": {"env": {...}, "setup": "..."}`, with the slot's variables and a `setup` that prepares the slot's resources (for example, create the database if it does not exist and apply the migrations). Slots are created the first time and reused, so `setup` must be safe to run again. If a resource needs no preparation (a port), leave `setup` out. If you do not know how to prepare a slot (there is no command to create the database), ask the person before proposing a `setup`: an invented one would leave the slots unprepared and the first parallel task would fail for reasons that have nothing to do with its code. If there is no way to prepare them, propose `"parallel": false`.
   - **Something cannot be kept apart** → `"parallel": false`, and explain which resource and why. Never propose parallel with a resource two tasks would step on; with `false`, atlas runs this project's tasks one at a time.
   - **No tests** (`"test": null`) → `"parallel": false`: nobody knows yet what the tests will share. When a task installs the tests, the main agent will propose relaunching `/atlas:init` to decide.

## 4. The proposal

Put everything in one message, so the person sees the whole setup and decides once. Each line says where it comes from, so they can tell a fact about their project from a guess. If something is a guess, say it is. An example, for a TypeScript project with Postgres:

```
This project is not ready for atlas yet. I propose:

.claude/atlas.json
  base:     main                            ← the main branch on GitHub
  install:  pnpm install --frozen-lockfile  ← there is pnpm-lock.yaml
  test:     pnpm test                       ← what your CI runs (ci.yml)
  check:    pnpm tsc --noEmit && pnpm prettier --check .   ← your CI runs both
  format:   pnpm prettier --write {file}    ← there is .prettierrc
  skip:     docs/**, **/*.md                ← no code there
  parallel: DATABASE_URL=…/shop_test_{slot}, PORT=300{slot}
            setup: pnpm db:create --if-not-exists && pnpm db:migrate
                                            ← your tests use Postgres and port 3000, and read both from .env
  close:    pr                              ← you have CI; with a PR you see it pass before the merge

.claude/settings.json   + worktree.baseRef: "head"
.gitignore              + .atlas/tmp/, .claude/worktrees/
.worktreeinclude        + .env      ← the tests read DATABASE_URL and PORT from it, and it is ignored
.prettierignore         + .atlas/, .claude/worktrees/   ← your CI runs prettier --check on the whole repo
vitest.config.ts        + exclude .atlas/**, .claude/worktrees/**   ← vitest does not read .gitignore
GitHub                  + "atlas" label (it does not exist)

Afterwards I will run check and test once. Shall I save it like this?
```

The same for a documents repo with one bash script and no tests would propose `"install": null`, `"test": null`, `"check"` with shellcheck over its script, `"format": null`, `"parallel": false` and `"close": "merge"`.

Wait for a clear yes. If the person changes something, show the new version of what changed and wait again. Write nothing before the yes: init touches the project's configuration, and the person has to see and decide each change.

## 5. Write

Write each file in view, with Edit for a file that exists and Write for a new one, never with a shell redirect or a script. `.claude/` is a protected folder in Claude Code: in the mode that asks, the person confirms each file there, and in auto mode Claude Code's classifier decides. Writing in view is what lets them see exactly what lands.

- **`.claude/atlas.json`**: every key, `null` where it applies. For example, the documents repo above:

  ```json
  { "base": "main", "install": null, "test": null, "check": "shellcheck deploy.sh", "format": null, "skip": [], "parallel": false, "close": "merge" }
  ```

  and the TypeScript project:

  ```json
  {
    "base": "main",
    "install": "pnpm install --frozen-lockfile",
    "test": "pnpm test",
    "check": "pnpm tsc --noEmit && pnpm prettier --check .",
    "format": "pnpm prettier --write {file}",
    "skip": ["docs/**", "**/*.md"],
    "parallel": {
      "env": { "DATABASE_URL": "postgres://localhost/shop_test_{slot}", "PORT": "300{slot}" },
      "setup": "pnpm db:create --if-not-exists && pnpm db:migrate"
    },
    "close": "pr"
  }
  ```

- **`.claude/settings.json`**: add `"worktree": {"baseRef": "head"}`, keeping every setting already there (permissions, hooks, other `worktree` keys). Read the file and edit it; do not rewrite it. With `"head"`, a task's worktree starts from the local commits, so it sees the tasks already merged but not yet pushed; by default it would start from the remote branch. A plugin cannot set this, so it goes in the project.
- **`.worktreeinclude`**: the ignored files a worktree needs copied, if any.
- **`.gitignore`**: add `.atlas/tmp/` (where the main agent writes its temporary tests: inside the project, so they find its dependencies, but out of git) and `.claude/worktrees/` (the tasks' worktrees live inside the project; without this, `git status` sees them). If the project ignores the whole `.claude/` folder (a `.claude/` or `.claude` line), change that line to `.claude/*` and add right below it `!.claude/atlas.json` and `!.claude/settings.json`. Git cannot bring back a file from a folder that is ignored whole, but it can from `.claude/*`; this way the configuration is versioned and travels to the other computer, while the worktrees and everything else in `.claude/` stay ignored. Check it afterwards with `git status --short .claude/`: you should see those two files and nothing else from `.claude/`.
- **Exclusions in the project's tools**: `.atlas/` and `.claude/worktrees/` out of every tool that walks the repo: formatter, linters, test runner and type checker (`.prettierignore`, the `ignores` of the ESLint config, `exclude` in the vitest or jest config, `norecursedirs` or `testpaths` for pytest, `exclude` in `tsconfig.json`, ruff's `extend-exclude`, mypy's `exclude`…). `.atlas/` holds the design and the main agent's temporary tests, which are not the project's code. Many of these tools do not read `.gitignore` and do walk into dot folders: without this, `check` would flag the design as badly formatted, a stray temporary script would be type-checked, and running the tests in the project folder would also run every worktree's copy of them. Extend the tool's defaults rather than replacing them (vitest's `exclude` replaces its default list unless you spread `configDefaults.exclude`; pytest's `norecursedirs` replaces its defaults). If a tool already skips them by itself, say so in the proposal instead of adding a line.
- **The `atlas` label on GitHub**: look for it first (`gh label list --search atlas --json name`). If it does not exist, create it with a colour and a description, for example `gh label create atlas --color 5319E7 --description "Kept for later by atlas"`. If it exists, leave it alone: never `--force`, which would overwrite the colour and description the person may have chosen.

## 6. Run check and test

Run `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test` from the project root. It runs `check`, then `test`, as written in `.claude/atlas.json`, with its own 9-minute limit. This is how you learn from the start whether the project was already failing.

If it takes over 2 minutes, Claude Code moves the command to the background and tells you when it ends. Wait for that with Monitor and read the output before going on. Do not launch it again while it is still running: two runs at once would share the same test resources and fail for reasons of their own.

If it is red, tell the person what fails, with the relevant part of the output, and explain what it means:

- While it fails, atlas's hook before each commit blocks code commits in any feature, because it runs this same `atlas-test` and blocks on red.
- `/atlas:understand` cannot create a feature branch: before creating one it runs `atlas-test` on the main branch and refuses on red, since every commit of that feature would be blocked.
- The way in is `/atlas:debug`: it can take that red as the bug to deal with, and only then creates a branch from a red main branch.

If the failure is in the configuration and not in the project (a wrong command, a tool you excluded badly), say so, propose the fix and, with the yes, correct it in view and run again. If it is the project's code, do not fix it: that is a feature's job. Either way the configuration is saved.

## 7. Commit and push

Commit everything you wrote, on the branch you are on (normally the main branch), with a short message in the person's language, and push it. The configuration belongs to the project: every feature branch starts from the main branch and needs it, and the person's other computer needs the same setup. If the branch has no upstream yet, push with `git push -u origin <branch>`. Then tell the person atlas is ready and that the next step is `/atlas:understand` (or `/atlas:debug` for a bug).

If a design is in progress on this branch (a relaunch from a feature branch), atlas's hook before the commit runs `atlas-test` on this commit like any other, and blocks it if it is red.

## Relaunching

If `.claude/atlas.json` already exists, run the checks of step 1 as always, detect everything again, and then show the person what is there next to what you detect now, key by key and file by file, and propose only the differences. For example:

```
.claude/atlas.json
  test:     pnpm test                 (same)
  check:    pnpm tsc --noEmit         now: pnpm tsc --noEmit && pnpm prettier --check .   ← your CI now runs prettier --check
  parallel: false                     now: true   ← there are tests now, and they share nothing
  format:   pnpm biome format --write {file}   (I detect prettier; it looks changed by hand, I leave it unless you say otherwise)
```

A value that differs from what you detect may be a change the person made by hand on purpose. Do not overwrite it without asking: show both and let them choose, keeping theirs by default. A key missing from an older `atlas.json` is a difference too; propose adding it, since every key must be there. If nothing differs, say so and stop, with nothing to write or commit.

The rest goes as in a first run: everything proposed at once, written in view after the yes, `atlas-test`, commit and push.
