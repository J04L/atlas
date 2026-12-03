# Following a bad value back to where it starts

Use this when the error shows in one place but the wrong value came from somewhere else: an `undefined` deep inside a function, a wrong total in a report, a path that points to the wrong folder. Fixing it where it shows (a check for `undefined`, a default value) makes the error go away there, but the bad value is still born somewhere and will break the next place that uses it. The goal is to find where it is born and fix it there.

## The idea

At the point of the error, a value is wrong. That value came from somewhere: an argument, the return of a call, a field of an object, a variable read from the environment. Go one step back to where it came from and check whether it was already wrong there. If it was, go one more step back. Stop at the first place where the value goes in right and comes out wrong: that is the origin.

## Step by step

1. **Name the bad value and where it shows.** "At `src/routes/export.ts:31`, `orders` is `undefined`." Write down what it should have been (an empty list).
2. **Find where it came from.** Read the line: `orders` is the return of `getOrders(customerId)`. Open that function.
3. **Check it at that step.** Does `getOrders` return `undefined` for this input? Find out with a test, a print or a debugger, not by reading alone: code does not always do what it seems to.
4. **Repeat** until you reach the place where the inputs are right and the output is wrong. In the example, `src/db/orders.ts:18` returns the result of a query that gives nothing when there are no rows, instead of an empty list. That is the origin.
5. **Fix it there**, with a test that fails because of it.

If a value passes through several layers, it often helps to look at it at each layer in one run instead of one by one: print it (with a clear label) at each step and run once. Remove those prints before you commit.

## When the trail goes cold

- **The value comes from the outside** (a file, the database, a request, an environment variable): check what is really there. A fixture or seed with the wrong data, a variable that is not set in your worktree, or a database without the migration are causes too. A database without the migration or a missing variable are failures of the environment, not of the code (see the table in the protocol).
- **The value is changed in several places**: look for every place that writes it (`grep` for the field or variable) and check each one.
- **The value is right at every step you can see, and still wrong at the end**: something between two steps changes it that you have not looked at (a shared object changed by reference, a cache, a global). Put a check right before and right after each step until you find the one that changes it.
- **The origin is outside the files of your task**: stop there and come back with `Estado: pregunta`, giving the trail you followed, step by step with file and line. That trail is the evidence the main agent needs.
