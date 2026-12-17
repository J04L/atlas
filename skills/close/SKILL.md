---
name: close
description: Closes the work of an atlas/<topic> branch after its review. Checks that it can be closed (everything committed, every plan task with its commit, review done, branch up to date with the main branch, the person has seen the result working), writes the merge description, and merges into the main branch leaving the design folder out, directly or through a pull request depending on the project, then cleans up. The person uses it with /atlas:close once /atlas:review is done, and a second time in projects that close with a pull request, when CI is green and they approve it.
disable-model-invocation: true
allowed-tools:
  - Bash(${CLAUDE_PLUGIN_ROOT}/bin/atlas-test:*)
  - Bash(${CLAUDE_PLUGIN_ROOT}/scripts/design.sh:*)
---

# /atlas:close

You close the work of an `atlas/<topic>` branch. You only close: you check that it can be closed, write down what matters, and merge into the main branch leaving the design out. There is no menu: each project has one fixed way of closing, the `"close"` key of `.claude/atlas.json` (`merge` or `pr`), which the person chose in `/atlas:init`. In `pr` projects the command is launched twice: once to open the pull request, and once more, when it is approved, to merge it.

In this text "main" means the project's main branch, the `base` key of `.claude/atlas.json` (`<base>` in the commands).

## In short

1. **Find the design** with `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list` and read `close` from `.claude/atlas.json`. In `pr` mode, if the branch already has an open pull request, this is the second time: go to "The second time, in pr mode".
2. **Check that it can be closed**, in this order, and stop at the first thing missing, saying what it is:
   - nothing uncommitted;
   - every task of the plan has its `Tarea N · ` commit on the branch;
   - `review: hecha <date>` is in `_work.yaml`;
   - the branch is up to date with main: `git fetch`, check that the local main has nothing the remote does not have (if all it has is the merge of this same close, saved but never pushed, offer to push it or undo it), compare with `origin/<base>` (not the local main), and if main moved, bring the branch up to date: install if the dependency file changed and is not in conflict, `atlas:merger` on conflicts, the full suite with `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test`, and on a red, classify it before acting (environment: fix it without touching code; code: `atlas:merger`);
   - the person's yes to "have you seen the result working?".
3. **Only with all of that**, write `phase: close` in `_work.yaml`, commit it and push the branch.
4. **Write the description**: what was done, only the decisions someone would undo by not knowing why, and `Closes #N` for each issue the brief retakes.
5. **Close the project's way.** `merge`: fast-forward the local main to `origin/<base>`, merge without the design (`git merge --no-ff --no-commit atlas/<topic>`, `git rm -r -f .atlas/<topic>`, `ATLAS_TO_MAIN=1 git commit`), never a squash, and push main (`ATLAS_TO_MAIN=1 git push origin <base>`). `pr`: push the branch with the design in it, open the pull request with the description, and tell the person to launch `/atlas:close` again when CI is green and they approve it; that second time, merge and push main with the same commands.
6. **Clean up**, once main is pushed: remove the atlas worktrees left over (never by force), delete the leftover `worktree-agent-*` branches of this feature, empty `.atlas/tmp/`, and ask whether to delete `atlas/<topic>`.

Two commands take the feature to main: the `git commit` that saves the merge and the `git push` of main. They are hard to undo, so atlas's git hooks stop both unless they carry the mark `ATLAS_TO_MAIN=1` right before `git`, and when atlas's approval hook sees the mark in a command, it asks the person with Claude Code's permission dialog. The person sees one question at each of the two, so you do not need to ask them in the conversation before. If they say no, do not repeat the command: follow "If the person says no".

You do not write or fix project code at any point, not even a small conflict: conflicts and red tests caused by code go to `atlas:merger`. Your own commits here are `_work.yaml` and the final merge.

## 1. Find the design and the way of closing

Run `${CLAUDE_PLUGIN_ROOT}/scripts/design.sh list`. It prints one line per design branch: `atlas/<topic>`, a tab, and `.atlas/<topic>`. The design you close is the one of the branch you are on. If you are not on an `atlas/<topic>` branch, tell the person which designs exist and ask which one; with a single one, propose switching to it.

Read `.claude/atlas.json`: `base` (the main branch), `install` (the command that installs dependencies, or `null`) and `close` (`"merge"` or `"pr"`; if it is missing, `merge` is the default).

In `pr` mode, look for an open pull request of the branch: `gh pr list --head atlas/<topic> --state open --json number,url,title,body`. If there is one, this is the second time: follow "The second time, in pr mode" and do not repeat the first round (no new description, no new pull request).

## 2. Check that it can be closed

Go through the checks in order. If one fails, tell the person what is missing and how to get it, and stop there. Do not close halfway: a merge with half the checks done is worse than no merge, because main would get work nobody finished checking.

### Nothing uncommitted

`git status --porcelain` has to be empty. Uncommitted changes would not reach main, and the merge needs a clean tree. Tell the person which files are dirty; do not commit them yourself, since you do not know whether they belong to the feature (and if they are code, committing them would be an implementer's job).

### Every plan task with its commit

Read `.atlas/<topic>/plan.md`. Every task in it (including those in "Ya hechas", which carry their commit) has to have a commit on the branch whose message starts with `Tarea N · ` for its number. Look with `git log --format=%s origin/<base>..atlas/<topic>` or `git log --grep`. If some are missing, say which numbers: the plan is not finished, and the next step is to go back to its execution.

### The review done

`_work.yaml` has to have `review: hecha <date>`. If it does not, the next step is `/atlas:review`: the review is what checks the whole against the design, and closing without it would send unchecked work to main.

### The branch up to date with main

See "Bringing the branch up to date" below. Main can have moved since the branch left it (another feature closed, maybe from another computer). What was tested on the branch is then not what will end up on main, so the merged result has to be tested before the merge. Do not merge a branch that is not up to date.

### The person's yes

With everything above in order, ask the person: "Have you seen the result working?". Only they know whether the result is what they wanted; the tests only know what someone thought to write. Without a clear yes, do not close: if they want to try it first, wait; if something does not work as they expected, it goes back to the plan or the design, not to a fix in this command.

### Then, `phase: close`

Only when every check above has passed, write `phase: close` in `_work.yaml`, commit it and push the branch (`git push` of `atlas/<topic>` does not ask for approval: it does not go to main). If a previous close already wrote it, there is nothing to commit. The phase hook reads that line to remind you, after a new session or a compaction, that the work is closing. Writing it earlier would announce a close that may never happen.

## Bringing the branch up to date

1. **Ask GitHub first**: `git fetch origin`. Compare the branch with `origin/<base>`, not with the local main, which may be behind if another feature was closed from another computer. With a stale local main the branch would look up to date and the final push of main would be rejected.
2. **Does the local main have something the remote does not?** Look before touching the branch: `git log --first-parent --format='%h %p %s' origin/<base>..<base>` prints one line per commit, with the hashes of its parents after its own. If it prints nothing, go on. If it prints something, follow "When the local main is ahead of the remote" below first.
3. **Has main moved?** If `git merge-base --is-ancestor origin/<base> atlas/<topic>` succeeds, main has not moved since the branch left it (or the branch already has it): nothing to bring.
4. **If it moved, bring it to the branch**, on `atlas/<topic>`: `git merge origin/<base>`. This merge does not ask for approval: it goes into the feature branch, not into main.
   - **Dependencies.** If what came in changed the dependency file (the manifest, such as `package.json` or `pyproject.toml`, or its lock file) and that file is not in conflict, run `install` from `.claude/atlas.json`, as any project does after pulling changes. Do it whether or not other files are in conflict, and before launching the merger: otherwise a library that main added would make the tests fail while the merger resolves the conflict. To see what main changed since the branch left it, run `git diff --name-only atlas/<topic>...origin/<base>` (three dots) before the merge; to see what is in conflict, `git diff --name-only --diff-filter=U` during it.
   - **Conflicts.** If there are any, leave the merge in progress and launch `atlas:merger` with the topic, the main branch and the conflicting files. It finds out what changed on main and why (from the descriptions of the merges that came in), reads this feature's design, resolves keeping the intention of both sides, and ends with `atlas-test` green and a commit. If the conflict is in the lock file (`pnpm-lock.yaml`…), it does not edit it by hand: it regenerates it with the package manager from the already resolved manifest. If it comes back with "pregunta" (a behaviour conflict, such as "main now rounds prices and this feature does not: what should happen?"), decide if the design answers it, or ask the person, and answer it with SendMessage.
   - **What the merger answers.** Its reply starts with `Estado:` and one of four states; this applies every time you launch it, here or for a red in step 6:
     - `hecha`: go on. The full suite you run next (step 5) is the check of its work, so you do not need to review its resolution line by line.
     - `hecha con dudas`: read the doubts and resolve them before going on, as the execution protocol does with an implementer. If a doubt touches a decision (of the design, or of the merges that came from main), take it to the person. A doubt you skip can be a resolution that silently dropped what one of the two sides intended.
     - `pregunta`: as above, decide with the design or the person and answer it with SendMessage.
     - `bloqueada`: find out why before anything else; if its reply does not make it clear, ask the merger with SendMessage. Tell the person what is blocked and what it would take to unblock it, and do not do the final merge: a branch that could not be brought up to date is not ready to close. If the merge with main was left in progress and the person decides to stop there, undo it with `git merge --abort`, so the branch goes back to how it was before you brought main.
5. **Run the full suite** with `${CLAUDE_PLUGIN_ROOT}/bin/atlas-test`: what was just joined has not been checked by anyone. Only here does the close run the suite; the tests of what was already done ran before each commit.
6. **On a red, first find out what kind of failure it is**, before touching anything:
   - **Environment**: the error names something missing or not answering, such as a module (`Cannot find module`), a port or the database (`ECONNREFUSED`). Fix the environment (install, start the service) without touching the code, and run the suite again. If you cannot fix it, tell the person what is missing and how to fix it. A red caused by the environment is not the merger's job: it would change code that is right.
   - **Code**: it fails every time, also alone, and the error points to code. Launch `atlas:merger`, saying the suite is red after bringing main and what fails.
   - **Unstable test**: it passes sometimes and fails other times when repeated. Look for the cause (usually a wait for time instead of for a condition); do not disable the test without the person's yes. If the cause is in the code (the test's or the project's), the fix goes to `atlas:merger`, saying which test is unstable and what you found: the close does not touch code, not even a test.
7. **Push the branch** once the suite is green.
8. **Update the local main, only forward**, before the final merge: `git fetch origin <base>:<base>` while you are on `atlas/<topic>` (it refuses anything that is not a fast-forward), or `git merge --ff-only origin/<base>` while on main. This only brings what the remote already has, so it needs no mark and nobody is asked.

### When the local main is ahead of the remote

In the log of step 2 a close shows as a single commit, the merge, even though it brought many. What to do depends on what that log prints:

- **Only the merge of this same close**: a single line, whose second parent (`git rev-parse <base>^2`) is the last commit of `atlas/<topic>` (`git rev-parse atlas/<topic>`). A previous close saved the merge and did not push it, usually because the person said no to the push. Nobody committed to main by hand, so do not tell them that. See whether the remote main has moved since, with `git merge-base --is-ancestor origin/<base> <base>`:
  - **It has not moved** (the command succeeds): tell the person that the merge is saved and only the push is missing, and ask whether to push it or undo it. To push it, do not redo the merge or the description: go straight to the push of main in "Close the project's way", and then clean up. To undo it, follow "Undoing the saved merge" and stop there; they can launch `/atlas:close` again another day.
  - **It has moved** (the command fails): GitHub would reject the push, and that merge was made on an older main. Tell the person, follow "Undoing the saved merge", and go on with the next step, which brings the new main to the branch: the close is repeated from there.
- **Anything else**: stop and tell the person which commits they are. It can be something committed to main by hand, the close of another feature that was saved and not pushed, or a merge of this branch older than its last commit. Pushing main would take those commits along, so the person decides what to do with them.

### Waiting for `atlas-test`

If `atlas-test` takes over 2 minutes, Claude Code moves it to the background and tells you when it ends. Wait for it with Monitor and read the output before going on. Do not launch it again while it is still running: two runs at once share the same test resources and fail for reasons of their own. The same goes for the merger: if it runs `atlas-test`, wait for its answer.

## 3. The description

It is the message of the final merge (and, in `pr` mode, the body of the pull request). The design folder does not reach main, so this is where the decisions stay, in git, without loading into anybody's context by themselves: `atlas:merger` and `/atlas:debug` read them there later.

```markdown
## Qué se ha hecho
Export of orders to CSV with a progress bar.

## Decisiones
- 2026-12-01: the CSV is generated in chunks (streaming), because with
  500,000 orders in memory the server runs out of RAM.

Closes #12
```

- **What was done**: a few lines, from the brief.
- **Decisions**: only those someone would undo by not knowing why, taken from the "Decisiones" of the design parts. Not all of them: a description that copies the whole design hides the two that matter. A good test: would someone who sees the code, without the reason, be tempted to "simplify" it?
- **`Closes #N`**: one per issue the brief retakes ("Retoma #12"). GitHub closes the issues cited this way when the commit reaches main.

The section names may be written in the person's language.

## 4. Close the project's way

### The merge without the design

Both ways end with the same local merge, which takes the design folder out of what enters main before saving it:

```bash
git switch <base>
git merge --no-ff --no-commit atlas/<topic>   # joins, but does not save yet
git rm -r -f .atlas/<topic>                   # leaves the design out
ATLAS_TO_MAIN=1 git commit -m "<the description>"   # saves the merge; the person is asked
```

- `git merge --no-ff --no-commit` does not move main, so atlas neither stops it nor asks. The commit is what moves main, and that is why it carries the mark.
- The mark goes right before `git`, and not before another command: in `ATLAS_TO_MAIN=1 cd repo && git push`, the push does not get it, and the git hook stops it. If you forget the mark in the commit, the merge stays in progress: repeat only the commit, with the mark.
- For a description of several lines, writing it to a file in `.atlas/tmp/` and using `ATLAS_TO_MAIN=1 git commit -F <file>` is the same as `-m`.
- The last commit of the branch keeps the design; main does not get it, but gets all the code. Git counts the branch as merged.
- Do not take the design out of the branch with a commit before the merge (the branch would lose it), and do not rely on `.gitignore` (it does not stop a merge from bringing files that are already in commits).
- It is a normal merge, never a squash: it keeps the history of the design and the commits of each task, which passed their tests and help to find where a failure appeared.
- The suite does not run again on this commit: with `.atlas/<topic>/` removed, atlas's hook before the commit sees no design in progress. It is not needed either, because the suite already ran on the branch brought up to date, which has the same code.

### Commands that are not used

Do not use `git push --no-verify`, `git -c core.hooksPath=…`, `gh pr merge`, or git by its path (`/usr/bin/git`), in either mode: they skip the controls that keep the design out of main. If a hook of the project prevents the push, tell the person what it says and let them decide; do not look for a way around it.

### If the person says no

After a no to either question, do not repeat the command, with or without the mark. What to do next depends on which one it was:

- **No to the merge** (the `git commit`): nothing has reached main. Undo the merge in progress with `git merge --abort` (if you had put the merge and the commit in the same command, nothing ran and there is no merge to undo), and go back to the branch with `git switch atlas/<topic>`.
- **No to the push**: the merge is already saved in the local main, but not on GitHub. Do not undo it straight away: a no can mean "not now" or "this is wrong", and only the person knows which. Tell them their work is still on `atlas/<topic>`, and ask which they prefer:
  - **Leave it saved and push it later.** Warn them that until then any other push of main is stopped, because it would carry this feature too. Go back with `git switch atlas/<topic>`. When they want to push it, they launch `/atlas:close` again, which finds the saved merge and offers to push it.
  - **Undo it** and repeat the close another day: follow "Undoing the saved merge".

Either way the close ends here, without cleaning up: the branch is still needed. If the reason is that something is wrong, it goes back to the plan or the design, not to a fix in this command.

### Undoing the saved merge

1. Check that the merge is the only thing the remote does not have: `git log --first-parent --oneline origin/<base>..<base>` has to print a single line, the merge of this close. If it prints anything else, stop and tell the person: the next step would take those commits out of main too.
2. `git switch <base>`, and then `git reset --keep origin/<base>`. It takes the local main to where the remote is, and refuses if that would overwrite uncommitted changes.
3. Go back to the branch: `git switch atlas/<topic>`. All the work is still there.

### `merge` mode (the default)

Fast-forward the local main (above), do the merge without the design with the description as message, and push main: `ATLAS_TO_MAIN=1 git push origin <base>`. The person is asked twice, at the commit that saves the merge and at the push; if they say no to one, follow "If the person says no". Without the push the merge does not reach GitHub and does not close the issues. If CI exists, it runs afterwards, on main.

### `pr` mode, the first time

1. Push the branch, with the design in it: `git push -u origin atlas/<topic>`. Whoever looks at the pull request sees the design too.
2. Open the pull request against main with the description: `gh pr create --base <base> --head atlas/<topic> --title "<what was done, in one line>" --body-file <file in .atlas/tmp/>`.
3. Tell the person: when CI is green and they are happy with the pull request, launch `/atlas:close` again, and you will do the merge. Do not ask them to merge from the web: GitHub's merge button cannot leave the design folder out, so it would end up on main.

Do not clean up yet: the worktrees and branches go after the merge.

### The second time, in `pr` mode

The branch has an open pull request. Do not repeat the first round: no new description, no new pull request.

1. **"Approved" means CI green and the person's yes**, not GitHub's approval: GitHub does not let the author approve their own pull request, and in a team of one the person opened it. Check CI with `gh pr checks <number>`. If it is not green, say what fails and, if you can tell, why (CI's environment, a missing secret…), and do nothing else: there is no path to fix CI inside the close, since atlas ran `check` and the suite at every commit and every join. If it is green, ask the person whether they are happy with the pull request; without their yes, say that is what is missing and stop.
2. **The tree still has to be clean** (`git status --porcelain`), since the merge needs it.
3. **Is the local main ahead of the remote?** Run `git fetch origin` and check it as in step 2 of "Bringing the branch up to date". If a previous close left the merge saved and the person wants to push it, go straight to the push in step 5.
4. **If main moved** (compare with `origin/<base>`), bring the branch up to date exactly as the first time (dependencies, merger on conflicts, full suite, classify reds), push the branch, and tell the person to launch `/atlas:close` again when CI is green on the updated branch. Stop there: the pull request now has new commits that CI has not seen.
5. **Merge without the design**, with the pull request's description as message (`gh pr view <number> --json body -q .body`, written to a file in `.atlas/tmp/`): it carries the decisions and the `Closes #N`, and any edit the person made on GitHub. Fast-forward the local main first, save the merge with `ATLAS_TO_MAIN=1 git commit -F <file>`, and push main with `ATLAS_TO_MAIN=1 git push origin <base>`. As in `merge` mode, the person is asked at each of the two; if they say no to one, follow "If the person says no", and the pull request stays open. After the push, GitHub marks the pull request as merged, because its last commit is now on main; check it with `gh pr view <number> --json state`.
6. **Clean up**, as below.

Comments from other people on the pull request are out of scope for now: atlas is for one person and their agent.

## 5. Clean up

Once main is pushed (in `pr` mode, only after the second time):

1. **Leftover worktrees.** List them with `git worktree list --porcelain`. The atlas ones are the task worktrees (`.claude/worktrees/…`, on `worktree-agent-*` branches). For each one, look at `git -C <path> status --porcelain`:
   - clean: remove it with `git worktree remove <path>`; if git says it is locked and its subagent has finished, `git worktree unlock <path>` first;
   - with uncommitted changes: show them to the person and ask what to do. Never remove it with `--force`: those changes exist nowhere else.
2. **Leftover task branches.** Delete the `worktree-agent-*` branches that come out of `atlas/<topic>` and are still there, for example the one of a task left behind by a conflict (its work was redone from a new plan). A branch comes from this feature if it carries the feature's design history (`git log -1 <branch> -- .atlas/<topic>` prints something). Branches of other features are not yours to delete. Since some were never merged, git needs `git branch -D`; tell the person which ones you deleted.
3. **Empty `.atlas/tmp/`**: it is where you leave temporary tests during every phase, and they should not pile up.
4. **Ask whether to delete `atlas/<topic>`**, locally and on GitHub (`git branch -d atlas/<topic>`, `git push origin --delete atlas/<topic>`). The design is not lost either way: the merge commit on main has the branch's last commit as its second parent.

## Throughout

- You do not write or fix the project's code, not even a one-line fix after a conflict: that is the merger's (or an implementer's) job. Your own commits here are `_work.yaml` and the merge that joins the work of others.
- You can run temporary tests to check something (whether a service answers, how a command behaves). Write their files in `.atlas/tmp/`, or outside the project if they need nothing from it, and delete them when you are done.
- Answer the person in their language, whatever the language of this text.
