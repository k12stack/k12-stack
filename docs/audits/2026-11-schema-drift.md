# Production schema drift report

Audit task T-06 (finding F-07). 2026-11-29. Read-only: nothing was applied to production.

**Status: RESOLVED 2026-12-01.** Production was rebuilt from empty with every repo migration (`0001`–`0102`, Rebuild project from empty, #71/#72), and later migrations are applied in order by Apply migrations, which records each in the history. The history below is kept as the record.

**Earlier status: plan approved by the owner, 2026-11-29 (section 5). Nothing has been applied to production yet. Each step comes as its own pull request and is applied only with the owner's go-ahead.**

## 1. Method

1. Production (`agdgpcvfdscmdfodtlsn`), read-only queries:
   - every public table and view with its columns (name, type, not-null);
   - every policy (a fingerprint of command, using, with check, roles, permissive);
   - every function: a fingerprint of its body with whitespace normalized, plus its owner, definer flag, settings, and execute rights for `anon` and `authenticated`;
   - the `cron` jobs (schedule and a fingerprint of the command);
   - the migration history.
2. A fresh local Postgres 16 with the test stub (`core/tests/supabase_stub.sql`) and repo migrations `0001`–`0066` only, with the same queries.
3. Diff. Bodies that differed were compared line by line.

## 2. Summary

| Object | Same | Production only | Repo only | Different |
|---|---|---|---|---|
| Tables and views (181) | 181 | 0 | 0 | 0 |
| Policies (416) | 416 | 0 | 0 | 0 |
| Cron jobs (5) | 5 | 0 | 0 | 0 |
| Functions (466) | 425 | 1 | 0 | 40 |

**Production's structure is exactly repo `0001`–`0066`.** Every table, column and policy matches. None of `0067`–`0082` is applied. The drift is in functions only, plus the migration history.

## 3. Differences, classified

### 3.1 Different: who may run a function (31 functions) — **security, highest priority**

In production, `authenticated` can execute 31 functions that the repo build doesn't let it run. `anon` matches the repo in every case (it can't run them).

**Cause.** Supabase gives `anon` and `authenticated` execute rights on every new function in `public` through default privileges. The repo's migrations revoke rights from `public` (and from `anon` for helpers), which doesn't remove a role's own grant. The test stub doesn't copy Supabase's default function privileges, so the SQL tests can't see this.

**Impact.**
- 14 of the 31 are `SECURITY DEFINER` functions owned by `k12_app`. Any signed-in session, including an anonymous demo visitor, can call them directly:
  - `approval_limit`, `board_threshold`, `chief_over`, `dept_for`, `event_fanout`, `finance_on_goods_received`, `finance_on_po_released`, `match_invoice`;
  - `person_rank`, `procurement_on_part_issued`, `record_id`, `reports_to`, `requisition_checks`, `setting_num`.
- The organization wall still holds, so a caller reaches only their own district's rows.
- Inside a district, the event handlers (`finance_on_po_released`, `finance_on_goods_received`, `procurement_on_part_issued`) and `match_invoice` are meant to run only from the event engine. Calling them directly skips the approval path.
- Whether a repeated call double-posts to the ledger needs a test. **Treat it as P1** until a test shows it can't.
- The other 17 are invoker functions owned by `postgres` (calculators and internal setup helpers such as `_org_table`, `_hand_functions_to_app`, `audit_row_hash`). They run with the caller's own rights. Lower risk, but they shouldn't be callable from a browser.

Full list: the 14 definer functions above and `_cy_add_bizdays`, `_cy_hours`, `_cy_sy_start`, `_cy_ty_end`, `_ensure_chiefs`, `_er_step_name`, `_hand_functions_to_app`, `_hr_fy`, `_hr_round_time`, `_net_code`, `_org_table`, `_ups_proj`, `assignment_active`, `audit_chain`, `audit_no_change`, `audit_row_hash`, `invoice_digits`, `role_rank`.

**Applies to migrations 0067–0082 too.** They use the same revoke pattern, so they'll have the same gap when applied.

### 3.2 Production ahead (3 functions): safer settings not in the repo

`_er_add_business_days`, `_er_business_days_between` and `_er_step_name` have `search_path=public, pg_temp` in production and none in the repo. This came from a production-only migration (`security_hardening_functions`). Production is safer here; the repo should catch up.

### 3.3 Different behavior (1 function)

`cyber_people_options()` lists active people at **level 2 and up** in production, and **level 3 and up** in the repo (`0042_it_cyber_people_options.sql`). It decides who can be picked as the cybersecurity coordinator. **Owner decision (2026-11-29): level 3 and up.** The repo is correct. Production comes into line when the migrations are applied.

### 3.4 Cosmetic only (5 functions)

`_sub_post`, `campus_overview`, `my_sub_home`, `sub_drop`, `sub_offer_respond` differ only by comments or an unused variable (`jid`, `r`). Behavior is the same. These came from production fixes (`staff_subs_engine`, `sub_offer_channels_fix`) applied with different text from the repo files.

### 3.5 Production only (1 function)

`_demo_pay_stubs(uuid)` builds demo pay stubs. It came from demo seed data applied as a migration (`hr_hiring_demo_seed` and similar), which `CLAUDE.md` forbids. The repo puts this in `supabase/seed/`.

### 3.6 Migration history

- Production has 58 migration records, versions `20261128162343` to `20261129043211`. The first is `revoke_internal_definer_functions_from_clients`. Nothing before 28 November is recorded, although the schema includes it.
- The names don't match repo files (`staff_subs_engine`, `sub_offer_channels_fix`, `0027_campus_clone_keys`, `0066_position_sub_kind_default`).
- Six records are demo seeds: `it_stack_demo_seed`, `it_network_demo_seed`, `it_cyber_demo_seed`, `hr_relations_demo_seed`, `hr_hiring_demo_seed`, and arguably `demo_weekly_cleanup`.
- So nobody can rebuild production from the repo by replaying the history, even though the resulting structure is the same.

## 4. What this means

- Production can be brought to the repo's state safely. The structure is a known point (`0066`), and the differences are small and listed.
- The 31 grants are the real finding. They are also a gap in the tests, so the fix must include the test stub.

## 5. Resolution plan (approved by the owner, 2026-11-29)

1. **Fix the grant gap in the repo first** (new migration plus test stub):
   - The stub copies Supabase's default function privileges (`alter default privileges ... grant execute on functions to anon, authenticated, service_role`), so the tests see what production sees.
   - A migration revokes `execute` from `authenticated` and `anon` on every internal function: event handlers, helpers and calculators that browsers don't call.
   - `orgs.test.sql` fails if `authenticated` can run any definer function that isn't on an allowed list.
   - `_hand_functions_to_app()` revokes from `authenticated` too, so later migrations stay closed.
2. **Port production-ahead items:** `search_path` on the three `_er_*` functions. Keep `cyber_people_options` at level 3 and up (owner decision, 2026-11-29). Production's level-2 version is overwritten when the migrations are applied.
3. **Cosmetic bodies:** no action. The next migration that redefines them makes them equal.
4. **`_demo_pay_stubs`:** keep it in `supabase/seed/`. Drop the production-only copy when production's demo is reseeded from the repo seed.
5. **History:** baseline production as repo `0066`. Record versions `0001`–`0066` as applied (`supabase migration repair --status applied <version>`). Keep the 58 old records for the audit trail, or mark them reverted; the owner decides. Only after the drift is resolved.
6. **Then T-07:**
   - Apply `0067`–`0082` and the fix from step 1, through CI, to a staging project first.
   - Then to production one migration at a time, checking Supabase's security advisors after each.
   - Add the test that fails when the app calls a function the database lacks (audit Appendix A).

## 6. How to reproduce

The queries are in this report's PR description. Run them read-only against production and against a local database built from `0001`–`0066`, then compare.

## 6a. Progress
- Step 1 (grant gap): done in the repo, migration `0083_function_grants.sql` (PR #50). It also closes `sub_sweep_all`, `sub_sweep` and `hiring_sweep`, which were open in production and not in the original list.
- Step 2 (production-ahead `search_path`): done in the repo, migration `0084_function_search_path.sql`. It pins the three `_er_*` functions and the 16 functions from `0067`-`0082` that lacked a search path. `cyber_people_options` stays at level 3 and up.
- Nothing is applied to dev or production yet. That is step 6 (T-07): staging first, then production one migration at a time.

- 2026-11-30, owner's go-ahead ("launch 53 and the catchup runs"): `0083`-`0087` applied to production ahead of `0067`-`0082`, so the Finance fixes and the grant fix were live for a demo. Rehearsed first on a local copy built as production (`0001`-`0066`, demo district, Supabase default privileges). Function bodies, owners and grants in production were then compared with the repo build and matched.
- Still to apply: `0067`-`0082`, then `0083` and `0084` again (they sweep every function), then `0088`. Run **Actions > Apply migrations** with `through` blank and `rerun` = `0083,0084`; leave `apply` off first to see the list. It needs the repository secret `PRODUCTION_DB_URL`, which the owner sets. The script is `scripts/apply-migrations.sh`; it records each file in the migration history in the same transaction as its SQL.
- Found in rehearsal and fixed in `0088_policy_helpers_open.sql`: built in order, signed-in reads of `legal_review_items` failed with "permission denied for function _legal_overseer". `orgs.test.sql` now fails if a policy calls a function signed-in users can't run.
- No staging project exists (owner decision: no new projects for now). The local rehearsal above stood in for it.

## 7. Owner decisions (2026-11-29)
- The resolution plan in section 5 is approved.
- `cyber_people_options`: level 3 and up only.
- Infrastructure stays as it is for now: no new pilot projects, no change to the Vercel production branch (decision 0002).
- Still open: step 5, keep or mark reverted the 58 old migration-history records. Asked when that step is reached.
