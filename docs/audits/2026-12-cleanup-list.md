# Cleanup list

Work order 2026-12-01, task 15. Generated 2026-12-01 from the GitHub API. **The owner acts on this; nothing here was deleted.**

Keep in every repository: `main`, and in `k12-stack` also `release` (decision 0002). Branches of open pull requests are kept too.

## k12-stack

**Merged: safe to delete (87)**

`audit-cleanup`, `bf-01-chart-of-accounts`, `bf-02-double-entry-journal`, `bf-03-closed-period`, `bf-05-bank-accounts-cash`, `bf-06-bank-reconciliation`, `campus-staff-subs`, `candidate-email`, `candidate-profile`, `chiefs-and-stacks`, `ci-load-demo`, `ci-rebuild-project`, `ci/t05-release-gate`, `db/legal-ai-devices`, `db/legal-baseline`, `db/legal-compliance`, `db/legal-config`, `db/legal-disposition`, `db/legal-holds`, `db/legal-parents`, `design-system`, `docs/legal-governance-engine`, `docs/t01-ownership-license`, `docs/t06-schema-drift`, `docs/t08-tables-outside-wall`, `docs/texas-records-kb`, `feat/district-portals`, `feat/lms-classroom`, `feat/lms-connections`, `feat/lms-foundation`, `feat/lms-library`, `feat/lms-notices`, `feat/network-map-3d`, `feat/teks-loader`, `finance-receipts-deposits`, `fix-0015-line-endings`, `fix-cfo-gate-core`, `fix-clone-fasrg-guard`, `fix-clone-token-collisions`, `fix-demo-seed-org-scope`, `fix-purge-curriculum-reviews`, `fix-rebuild-locks`, `fix/0082-line-endings`, `fix/cyber-level-3`, `fix/er-search-path`, `fix/finance-decision-basis`, `fix/finance-returns-transfers-close`, `fix/grant-gap`, `fix/t03-app-footer`, `fix/t04-clone-order`, `hr-demo-dates`, `hr-demo-guard`, `hr-demo-scope`, `hr-hiring`, `hr-leave-0019`, `hr-policy-initplans`, `hr-read-speed`, `hr-relations-0022`, `hr-settings-0021`, `hr-stack-0016`, `hr-time-0020`, `it-cyber`, `it-stack`, `lms-portals`, `netscan-image`, `network-map-tv`, `ops/apply-migrations-workflow`, `organizations`, `orgs-wall-review`, `rename-employee-stack`, `rename/business-and-finance`, `repo-live-migrations`, `sandboxes`, `signup`, `student-records-access`, `wo/00-backlog`, `wo/01-manifest`, `wo/02-catalog`, `wo/03-docs`, `wo/05-contract`, `wo/06-isolation`, `wo/07-lazy`, `wo/08-settings`, `wo/09-citations`, `wo/10-settings-registry`, `wo/11-ops-rls`, `wo/12-api-surface`

**Pull request closed without merging (0): check, then delete**

none

**No pull request (0): check what's on it first**

none

**Open pull request: keep (2)**

`wo/13-edge`, `wo/14-browser-policy`

## WEB

**Merged: safe to delete (26)**

`app-domain`, `chiefs-and-stacks`, `ci/t05-web-ci`, `design-system`, `docs/t02-name-operator`, `feat/ops-balance`, `feat/ops-dashboard`, `feat/ops-fable`, `feat/ops-light-mode`, `feat/ops-readings`, `fix/t03-truthful-site`, `fix/t08-pilot-cta`, `hr-stack-live`, `it-cyber-listing`, `it-stack-live`, `job-board`, `legal-pages`, `rename/business-and-finance`, `site-mission-rework`, `site-refresh`, `site-roadmap`, `stackverse-cleanup`, `stackverse-live-demo`, `visual-storytelling`, `wo/04-site-manifest`, `wo/16c-motion`

**Pull request closed without merging (0): check, then delete**

none

**No pull request (0): check what's on it first**

none

**Open pull request: keep (0)**

none

## Settings to turn on

- Both repositories: Settings › General › **Automatically delete head branches**, so merged branches go away on their own.

## Projects outside GitHub

| Where | Project | State | Suggested |
|---|---|---|---|
| Vercel | `pms` | Last change May 2026; its repository `PMS` is archived | Delete, after checking no domain points at it |
| Vercel | `wos` | Last change May 2026; repository `WOS` archived | Delete, same check |
| Vercel | `credential-compliance` | Last change May 2026; repository archived | Delete, same check |
| Vercel | `rro-web` | Last change May 2026; repository `RRO` not archived | Owner decides |
| Supabase | RRO Stack (`edsqqurhrtmulwhtqowk`) | Inactive (paused) | Owner decides; a paused project costs nothing on the free plan |

The live projects are Vercel `web` (k12stack.org), Vercel `k12-stack` (demo.k12stack.org, app.k12stack.org) and Supabase `k12-stack`.
