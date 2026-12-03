# Finding which test breaks another

Use this when a test passes alone and fails together with others, or fails only in some orders. Almost always another test leaves something behind (a row in the database, a file, an environment variable, a global or module-level value, a mock it did not restore, a server it did not stop) and the failing test finds it. The failing test is the victim; the cause is in the test that leaves the state, or in the shared state itself.

## First, confirm it is the order

1. Run the failing test alone, several times. If it fails alone, it is not this; go back to the protocol.
2. Run the whole suite, or the file that contains it, and check that it fails there.
3. If the test library can run tests in a random order with a seed, run a few seeds and write down which ones fail. A seed that fails every time gives you a fixed order to work with.

## Then, narrow down which test it is

The idea is to halve the list of tests that run before the victim until one is left.

1. Make the list of tests (or test files) that run before the victim in the failing run.
2. Run the first half of that list, then the victim. If it fails, the culprit is in that half; if not, it is in the other half.
3. Repeat with the half that fails until one test is left. With a hundred tests this takes about seven runs.

Most test runners can run a chosen list of files or tests, so each step is one command. If it helps, write the loop as a small temporary script and delete it when you are done.

Sometimes no single test is the culprit: two tests together leave the state, or the state builds up over many. Halving then stops at a set that fails while each half on its own passes. In that case, look at what those tests have in common: what they all write to.

## Once you know the culprit

- **Find what it leaves behind.** Compare the state before and after running it: the tables, the files in the folder it uses, the environment, the globals it touches.
- **Fix the leak where it is born**: the culprit should clean up what it creates (in its teardown, or by working in its own temporary folder or transaction). Making the victim clean up for others, or run first, only hides it until the next test.
- **Check**: run the culprit and then the victim, then the whole suite a few times, and in random order if you can.

If the culprit, or the shared state, is outside the files of your task, do not fix it there: come back with `Estado: pregunta` naming the culprit test, what it leaves (with file and line), and how you found it. If the state is shared with another task running in parallel rather than with another test, it is not this case but a shared resource: see the protocol.
