# Replacing waits by time with waits for a condition

Use this when a test is flaky because of timing: it passes and fails by turns, more often fails when the machine is busy (the whole suite, several tasks in parallel), and somewhere it waits for a fixed time.

## Why a wait by time is flaky

A test that does `sleep(200)` and then checks something is betting that 200 ms is enough. On your machine it usually is; with the whole suite running, or two worktrees running their suites at once, sometimes it is not, and the test fails for no reason in the code. Making the wait longer only makes the bet safer and the suite slower, and it still fails one day.

What the test really needs is not a time but a condition: the file was written, the server answers, the job finished, the message arrived. A wait for a condition checks that condition again and again and goes on as soon as it is true. It is as fast as the code allows, and it does not depend on how busy the machine is.

## How to replace it

1. **Find the wait by time.** Look for `sleep`, `setTimeout`, `wait(…)` with a number, `time.sleep`, a fixed delay in a helper, or a timeout that is the only thing between an action and the check after it.
2. **Name the condition it stands for.** Ask what the test is waiting to be true after that time. If you cannot name it, that is a sign the test is checking too early, or that the code does not expose the moment it is done.
3. **Wait for that condition**, with a limit:
   - check the condition every short interval (10 to 50 ms is usually fine);
   - go on as soon as it is true;
   - fail with a clear message if it is still false after a generous limit (several seconds), saying what was being waited for. The limit is only there so that a real failure does not hang the suite; it is not a bet like the sleep was.
4. **Use what the project or the test library already has**, if it has something: many test libraries have a helper to wait until a condition holds, and many APIs return a promise, an event or a callback for the moment they finish. Waiting on that event is better still than checking in a loop.
5. **Run the test many times in a row**, and also with the whole suite, to check that it no longer fails. Once is not enough: it passed sometimes before too.

A sketch, in JavaScript:

```js
async function waitFor(condition, what, limitMs = 5000, everyMs = 20) {
  const end = Date.now() + limitMs;
  while (!(await condition())) {
    if (Date.now() > end) throw new Error(`timed out waiting for ${what}`);
    await new Promise((r) => setTimeout(r, everyMs));
  }
}

// instead of: await sleep(200); expect(fs.existsSync(out)).toBe(true);
await waitFor(() => fs.existsSync(out), `${out} to be written`);
```

## When a wait by time is right

Sometimes time is what is being tested: a debounce, a retry after a delay, a timeout. Then do not wait for real time at all: use the fake clock of the test library, so the test controls time and moves it forward by exactly the amount it needs. That is faster and does not depend on the machine.

## When the wait is in the code, not in the test

If the fixed wait is in the code of the project (a `sleep` that waits for another process to be ready), the same idea applies, but changing it is changing the code. If that code is in your task's files, fix it with a test like any other failure. If it is outside them, come back with `Estado: pregunta`.
