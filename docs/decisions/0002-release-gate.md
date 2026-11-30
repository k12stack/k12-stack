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

Until both are in place, nothing stops a red `main` from shipping. The tests still run on every push and pull request, so a failure is visible before anyone merges. It does not stop an unreviewed merge; a second human reviewer (audit section 5, item 6) is the owner's call.
