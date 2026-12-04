# When something fails that you did not expect

You are reading this because something failed inside your task and you did not expect it: the test still fails after you implemented the code, a test that passed before now breaks, the hook before the commit blocked you, or an error appeared that you do not understand. The first test you write, which fails on purpose as TDD asks, is not one of these.

In short, before you change anything:

1. **Decide what kind of failure it is** (the code, the environment, a shared resource or a flaky test). Only a failure of the code is fixed by changing code.
2. **For a failure of the code, find the cause before fixing it**: read the whole error, reproduce it, follow it back to where it starts, then one written hypothesis and one change at a time.
3. **Come back to the main agent with `Estado: pregunta`** instead of applying the fix when the fix would change something the assignment did not ask for, when the cause is outside the files of your task, or after three failed hypotheses. Details in "When to stop and ask".

A flaky test is investigated until you find its cause; it is not disabled or skipped without the person's yes.

## 1. What kind of failure it is

Do this before touching any code. A failure that is not the code's cannot be fixed by changing code: the change would hide the real problem, it would add code nobody asked for, and the failure would come back somewhere else.

| Kind | How you recognise it | What you do |
|---|---|---|
| The code | it fails every time, also when you run that test alone, and the error points at code | follow the method below |
| The environment | the error names something that is missing or does not answer: a module (`Cannot find module`), a port, the database (`ECONNREFUSED`), a variable that is not set | fix the environment (install, start the service) without touching the code; if you cannot, say so in your reply |
| A shared resource | it only fails while another task runs in parallel, or the error names a resource another task uses (a database, a port, a folder) | stop: come back with `Estado: pregunta` and do not touch the code (see below) |
| A flaky test | it sometimes passes and sometimes fails when you run it again, with no change | find its cause (see below); do not disable or skip it without the person's yes |

To tell them apart, run the failing test alone, then run it a few times in a row. A test that fails alone, every time, with an error in the code, is the code's. One that passes and fails by turns is flaky. One that fails only when the whole suite runs may be left in a bad state by another test: see the reference file `debugging/polluting-test.md`.

### The environment

Two examples, both common with worktrees:

- You run the tests and get `Cannot find module 'csv-stringify'`. The install of your worktree's dependencies, which starts in the background when you are launched, failed or did not finish. The fix is to install them (the project's `install` command), not to remove the import or to write the CSV by hand.
- In a worktree, Node also looks for libraries in the folders above it. If your worktree is missing one, it may quietly use the copy in the project folder, in another version. The tests pass in your worktree and fail when your work is merged. If a module behaves oddly, check that it is installed in your worktree and which copy is loaded.

If you cannot fix the environment from your worktree (a service you cannot start, a tool that is not installed), do not work around it in the code: say what is missing in your reply, with `bloqueada` if you cannot go on.

### A shared resource

This should not happen. When the project separates its test resources, each worktree gets its own slot (its own database, port and so on, set up from the `parallel` key of `.claude/atlas.json`), and when there are resources that cannot be separated, atlas does not run tasks in parallel. So if your tests collide with another task's, the separation of resources in `atlas.json` is wrong or incomplete, which is outside your task and is something the main agent has to fix. Come back with `Estado: pregunta`, saying which resource collides and how you saw it (the error, the value that came from the other task), and do not change code. Waiting or retrying until the other task is done would only hide it, and it would happen again on the next run.

### A flaky test

A test that passes and fails by turns has a cause, and the cause is usually real: a race in the code, or a test that waits for a fixed time instead of waiting for the thing it needs. Find it.

- The most common cause is a wait by time (`sleep(100)`, a fixed timeout) where the test should wait for a condition (the file exists, the server answers, the job is done). It passes on a fast machine and fails on a slow or busy one. How to replace it: read `debugging/waits.md`.
- Another common cause is state left behind by another test (a row in the database, a file, a global variable), so the result depends on the order the tests run in. How to find which test leaves it: read `debugging/polluting-test.md`.
- Other causes: the current time or date, random values without a fixed seed, an order that is not guaranteed (the keys of a map, the rows of a query without `ORDER BY`).

Do not disable the test, mark it to be skipped, or add retries so that it passes: that hides the failure instead of fixing it, and the next person to meet it will not know it was there. If you find the cause and it is in your files, fix it like any other failure of the code. If you cannot find it, or the only way out you see is to disable it, come back with `Estado: pregunta`: only the person can decide to disable a test, and the main agent will ask them.

## 2. The method, for a failure of the code

### Read the whole error and reproduce it

Read the whole error, not only the first line: the message, the file and line, the stack trace, and the output before it. Often the answer is already there (a value that is `undefined`, a path that does not exist, a line number).

Then reproduce the failure, ideally with a test. A test that reproduces it is worth writing even when the failure came from somewhere else (the hook, a test of another part): it tells you when the fix works, and it stays to make sure the failure does not come back.

If you cannot reproduce it, do not guess. Gather more data (run it again with more output, print the values at the step where it fails, look at the logs) and, if it still does not show up, come back with `Estado: pregunta` saying what you saw and what you tried.

### Find where it starts

The place where the error shows is often not where the problem is. Look for the origin:

- **What changed recently.** If it passed before, look at what changed since (`git diff`, `git log -p` on the files involved, the dependencies). The cause is usually there.
- **Follow the bad value back.** Start from the wrong value at the point of the error and go up the calls, asking at each step where that value came from, until you find where it is born wrong. Fix it there, not where it shows. How to do it: read `debugging/trace-back.md`.
- **Compare with similar code that works.** If there is code in the project that does almost the same thing and works (another route, another test, another use of the same library), list the differences between the two, however small. One of them is the cause.

### One hypothesis and one change at a time

Write down your hypothesis in one sentence: "the list is `undefined` because `getOrders()` returns nothing when the customer has no orders". Then make the single smallest change that would prove or disprove it, and run the test.

- If it confirms the hypothesis, go on to the fix.
- If it does not, undo that change and write another hypothesis. Do not pile a second change on top of the first: with several changes at once, when the test passes you do not know which one fixed it, and the others stay in the code without a reason.

Keep the hypotheses you discarded and why: you need them if you come back with a question, and they stop you from trying the same thing twice.

### Failing test, one fix, verify

1. Make sure there is a test that fails because of this cause (the one you wrote to reproduce it, or an existing one), and watch it fail.
2. Apply one fix, at the origin you found.
3. Run that test and watch it pass, then run the whole suite with atlas-test, because a fix can break something elsewhere. Read the output before you say it works.

If the fix does not work, that is a failed hypothesis: back to the previous step, and count it.

## When to stop and ask

Failures in your own code, with the cause in your own files, you fix yourself. Come back to the main agent with `Estado: pregunta` instead of applying the fix when:

- **The fix would change something the assignment did not ask for**, and in particular something the assignment says the design decided. For example, the assignment says the CSV separator is a semicolon, and the test of another part fails because it expects commas: changing the separator would make it pass, but it would undo a decision. You do not see the design or the plan; the main agent does, and it decides whether the fix is fine as it is, changes the plan or changes the design.
- **The cause is outside the files of your task**: in another task's files, in shared code, in the configuration of the project or of atlas. Another task may be changing those files at the same time, and the main agent is the one who knows.
- **You have tried three hypotheses and still do not understand the cause.** By then trying more fixes is guessing, and every blind change makes the code harder to read. The main agent may have the context you lack.

Also for a shared resource, as said above, and for a flaky test you would have to disable.

In the question, give:

- the cause, with its evidence: the file and line (`src/db/orders.ts:18`) and what you saw there; if you do not know the cause yet, what you know so far;
- what you ruled out, and how (the hypotheses that failed);
- your proposal for the fix, if you have one.

Then wait for the answer before applying anything. Do not apply the fix "while you wait": if the main agent decides otherwise, someone has to undo it.

## Reference files

They are in the `debugging/` folder next to this file. Read one only when you need it:

- `debugging/trace-back.md`: how to follow a bad value back to where it is born, when the error shows far from its cause.
- `debugging/waits.md`: how to replace a wait by time with a wait for a condition, when a test is flaky because of timing.
- `debugging/polluting-test.md`: how to find which test leaves state that breaks another, when a test fails only together with others or depending on their order.
