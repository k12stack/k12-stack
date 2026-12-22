# Decision 0002: production deploys only after the tests pass

Status: **workflow in this repository; the Vercel switch and branch protection are deferred by the owner (2026-11-29).** Audit task T-05 (findings F-06, F-09), 2026-11-29.

## What changed
- `.github/workflows/test.yml` runs every test on every push and pull request, now on Postgres 17 (production's version).
- A `release` job runs after the tests pass on `main` and fast-forwards the `release` branch to that commit. If `release` has a commit `main` lacks, the job fails instead of overwriting it.

## Deferred steps
The owner decided on 2026-11-29 to keep the infrastructure as it is for now. Production keeps tracking `main`. Until step 1 is done, the `release` branch shows which commits passed, but it doesn't control production.

When the owner is ready:
1. **Vercel › k12-stack › Settings › Environments › Production › Branch tracking: `release`** (it is `main` today). After this, pushes to `main` get preview deployments only; production follows `release`.
2. Check: merge a pull request containing a deliberately failing test. Confirm the tests fail on `main`, `release` doesn't move, and production stays on the previous commit. Then revert it.

## Branch protection (deferred by the owner)
Owner decision, 2026-11-29: skip branch protection until K12 Stack is production-ready. The notes below are for that time.

GitHub returns 403 for branch protection on this private repository on the current plan. Two ways to get it:
- **Upgrade the organization to a paid GitHub plan** that includes protected branches for private repositories (see github.com/pricing for the current per-user price). Then require the `tests` check on `main`, block direct pushes, and require one approving review from someone other than the author.
- **Make the repository public** (decision 0001). Public repositories get branch protection on the free plan.

Until both are in place, nothing stops a red `main` from shipping. The tests still run on every pull request and every push to `main`, so a failure is visible before anyone merges. It does not stop an unreviewed merge; a second human reviewer (audit section 5, item 6) is the owner's call.

## Update, 2026-12-12: the SQL tests run only when the database changed (owner's request)
The SQL tests build a database from every migration for each test file and take 35 to 60 minutes. They ran on every push to every branch and again on every pull request, so one pushed branch with a pull request ran them twice.
- The workflow now starts on a pull request, on a push to `main`, and by hand. A branch with a pull request is tested once.
- The SQL tests step runs only when something it reads has changed: a `.sql` file, `core/tests/run.sh`, `scripts/load-demo.sh` or `supabase/functions`. `scripts/ci-database-changed.sh` decides, and runs them whenever it cannot tell. Every other test still runs every time.
- On `main` the comparison is with `release`, the last commit where every test passed. A database change therefore cannot move `release` without the SQL tests passing on `main`, and a failing one runs again on each push until it is fixed.
- Apply migrations is unchanged: it runs the SQL tests on the commit before anything reaches the live database.
- Editing the workflow file alone does not start the SQL tests. Run the workflow by hand to try a change to it.

## Update, 2026-12-22: the SQL tests build the database once (owner's request)
By then the SQL tests took two hours on `main` and up to four on the pull requests being held. More than half of that went to building the same database again for each file, one file after another.
- `core/tests/run.sh` builds the database from the migrations once and gives each file its own copy. The demo seed files that several demo tests start with are loaded once too. How it works is at the top of `core/tests/run.mjs`.
- Files run side by side, and on GitHub they are split over four machines (the `sql` job). `core/tests/run.test.mjs` checks that every file is in exactly one part. `release` waits for all four, so one failing file still stops it.
- Every file runs even after one fails, and the failures are listed together. A migration that prints an error now fails the run; before, it was reported and passed as long as the test file itself was clean.
- Apply migrations and Rebuild project run every file on one machine, as before, several at a time.
- `core/tests/sql-times.json` holds how long each file takes, only to start the slowest first and split the work evenly. Refresh it now and then with `core/tests/run.sh --save-times`; a file it doesn't list still runs.
