# K12 Stack: Business and Finance Stack — Work Order

> **For agentic workers:** work this file top to bottom, one task at a time. Each task is one pull request. Steps use checkbox (`- [ ]`) syntax; tick them in this file as part of the task's pull request. Read `CLAUDE.md` in `k12stack/k12-stack` and `README.md` in `k12stack/design-system` first; they outrank this file wherever they are stricter. Stop and ask the owner at every line marked **OWNER GATE**. Do not start a task that is not in this file; anything else worth doing is one line in `docs/backlog.md`.

**Goal:** Take the Business and Finance Stack from "purchasing, payables, a ledger and a bank reconciliation" to a system a Texas school district could run its books on beside its current ERP, with payroll deliberately left for a later order.

**Architecture:** Everything is built inside the existing stack (`business_office`; database modules `procurement` and `finance`). Each task adds one numbered migration, server functions that pass the one authority check, a screen in the stack's page files, and SQL plus smoke tests. Law and state rules come only from files in the source pack; anything without a file is built as a district setting or labelled unverified.

**Tech stack:** Postgres with row-level security (Supabase), plain ES modules with no build step (`app/`), GitHub Actions, Vercel.

**Spec:** `CLAUDE.md`, `docs/design/finance-ledger.md` (what is built and why), `stacks/finance/README.md`, `stacks/procurement/README.md`, `docs/security.md`, `docs/organizations.md`, `docs/knowledge-base/texas-records-management/`, `k12stack/design-system/README.md`. Reviewed state: 2026-12-01, `k12-stack@5d76cf2`, 109 migrations applied to production, finance and procurement SQL tests 8 files / 513 assertions passing, demo ledger balanced in both funds.

Progress (2026-12-01): Phase 0 done (Tasks 0.1, 0.2, 0.3). BF-07 done. FASRG Version 20 supplied and filed (`business-finance-sources/FASRG-20/SOURCE.md`). BF-08 done (0111 blockers, 0112 recurring entries). BF-20 done (0113 close a year, 0114 adjusting period, accrual, open purchase orders). **Phase 1 is complete.** Phase 2: BF-09 done (0116), BF-11 done (0117). BF-10a done (0118); BF-10b waits for V-19 (backlog). BF-12 worksheet done (0119); the rest waits for V-14. Phase 2 applied to production (0116–0119). Phase 3: UX-10 done (0120), UX-06 done (0121), UX-05 done (0122), UX-01 done (0123), UX-02 done (0124), UX-03 done (no migration), UX-07 done (0125), UX-08 done (0126). **Phase 3 applied to production (0120–0126) and the demo reloaded, 2026-12-02.** Phase 4: BF-16 done (0127), BF-17 done (0128), BF-18 done (0129, with Education Code ch. 44 supplied as `TEC-44`), BF-19 done (0130; CE(LOCAL) still not supplied). **Phase 4 is complete and applied to production (0127–0130), 2026-12-02.** Phase 5: BF-13 done (0131), BF-14 done (0132), BF-15 done (0133; DEE(LOCAL) not supplied). Phase 5 is complete (0131–0133; not yet applied to production). Phase 6: BF-22 done (0134), BF-23 done (0135; the FASRG activity fund section not supplied), BF-24 done (0136; the owner's PFIA specification, not the statute). Phase 6 is complete. Phase 7: BF-25 done (0137), BF-26 done (0138; register only), BF-27 and BF-28 done (0139; leases schedule only). **Phase 7 is complete.** Phase 8: BF-29, BF-30, UX-04 and BF-32 not built (V-01 and V-13 not supplied; backlog), BF-31 working papers only and BF-33 done (0140). **Phase 8 is complete.** Phase 9: UX-09, MG-01, MG-02 and MG-03 done (0141). **Phase 9 is complete. 0131–0141 applied to production and the demo reloaded, 2026-12-03. This order is done.** Update this line in every pull request.

---

## Where the ERP stands (why this work order exists)

The first Business and Finance work order (Revision 1 and 2, 2026-11-30) was never saved in the repository. It lived in a chat, six of its tasks were built, and then the realign work took over. This file replaces it. Task ids are kept so the code, tests and migrations that already cite them still make sense.

| Original phase | Tasks | Built | Left in this order |
|---|---|---|---|
| Books | BF-01 to BF-08 | BF-01 chart of accounts (0090), BF-02 journal and automatic posting (0091), BF-03 closed month (0092), BF-05 bank accounts and cash (0093), BF-06 bank reconciliation (0094) | BF-07, BF-08 |
| Paying and buying | BF-09 to BF-15 | none | all seven |
| Budget | BF-16 to BF-20 | transfers and a basic month close existed before the order (0086) | all five |
| Money in | BF-21 to BF-24 | BF-21 receipts and deposits (0104, 0105) | BF-22, BF-23, BF-24 |
| Grants and assets | BF-25 to BF-28 | none | all four |
| State and board reporting | BF-29 to BF-33 | none | all five |
| Ease of use | UX-01 to UX-10 | none | all ten |
| Switching over | MG-01 to MG-03 | none | all three |
| Payroll | PY-01 to PY-10 | none | **not in this order** (section "Not in this order") |

Numbering note: Revision 2 merged the old BF-02 and BF-03 into BF-02, and the closed-month task became BF-03. **There is no BF-04.** Do not create one.

So: 6 of 55 tasks are built, 39 are in this order, 10 (payroll) wait.

What a district can do today: requisition, order, receive, match and approve an invoice, release a payment run, receipt and bank money, reconcile the bank, close a month. What it cannot do: print a statement of its books, close a year, send a payment to the bank, adopt a budget, run a bid, report to the state, or bring its history in.

### What must not be reworked

The chart of accounts and its trigger, the journal and its per-fund balance rule, posting rules as data, the closed-month checks, bank accounts with last-four only, reconciliation by exception and its three separation rules, receipts and deposits. Their tests pass. This order adds to them.

### Three blockers found in this review

| # | Finding | Evidence | Fixed by |
|---|---|---|---|
| B1 | **The stack's one page file is full.** | `app/pages/money.js` is 95,807 bytes; `app/tests/budget.test.mjs` fails any page file over 100 KB. The next screen breaks the build. | Task 0.1 |
| B2 | **The source pack does not exist.** | `docs/knowledge-base/business-finance-sources/` is not in the repo. Revision 2 made it a prerequisite and it was skipped. Twenty-one tasks below need a file from it. | Task 0.2, then the owner |
| B3 | **The demo does not yet tell the story.** | The demo district has no closed month and no opening cash, and its bank statement does not include the seeded deposit. | Task 0.3 |

---

## Global constraints

- **Synthetic data only.** Never load real staff, vendor, bank or student data into the cloud project.
- **Database.** Every change is a new numbered file in `supabase/migrations/`, next free number (check `origin/main` and open pull requests first), ending with `select _hand_functions_to_app();`. Never edit an applied migration. Each new district table calls `select _org_table('t');`. A table that holds district records and can be deleted calls `select _legal_hold_guard_on('t');` and is classified through `classify_record`. Demo data goes in `supabase/seed/`, never in a migration.
- **Global or per-district.** A state code list or anything the same for every district is one global read-only table, added to the list in `core/tests/orgs.test.sql` in the same pull request. Anything two districts could hold differently is per-district behind the wall.
- **Writes.** Every write is a `SECURITY DEFINER` function with `set search_path = public`. Every official action calls `authorize(...)`, refuses through `refuse(...)`, and calls `write_audit(...)`. Add an `authority_rules` row for every organization for each new action, using the insert pattern at the end of `0094_finance_bank_reconciliation.sql`.
- **Separation of duties.** No one approves their own work. Whoever creates a vendor or employee record cannot pay it. No limit exceeds the board threshold. Every new action gets a self-approval test and a wrong-role test, and both must refuse.
- **Never apply anything to Supabase project `agdgpcvfdscmdfodtlsn`.** The owner runs **Actions › Apply migrations** and **Actions › Load demo**. You may merge your own pull request when CI is green (owner's standing permission, 2026-12-01).
- **Authority and names.** Do not change the authority model, the cross-district allowlist, or the ids `business_office`, `procurement`, `finance`. Never assert in code or a test which office owns a stack, and never resolve a chief by a hardcoded id: use `chief_head_over(department)`. The CFO is the one required office and finance settings bind to it; that is the only office this stack may name.
- **Law.** A legal or state fact is verified only if it is in `app/sources.js` with a `verified` date. This document is not a source. When a task says **SOURCE**, read the named file in `docs/knowledge-base/business-finance-sources/`, record the citation and the date you read it in `app/sources.js` and in the migration comment, then build. **Do not look for the source on the open web.** If the file is not there, do exactly what the task's "Without the file" line says, and write the literal text `UNVERIFIED — LEGAL REVIEW REQUIRED` in the code comment, on the screen and in the pull request. Never invent a statute, threshold, code, date, layout or retention period.
- **Retention.** Every new record type is classified from `docs/knowledge-base/texas-records-management/` only. If the series cannot be read there, the classification is `UNVERIFIED — LEGAL REVIEW REQUIRED` and no date is computed.
- **Settings.** A district choice is a row in `settings` with category `Finance`, a `basis` that says where it comes from (law, with the citation, or "A district choice. No law sets it."), a value type, an owner and limits. It must exist for every organization, existing and new: follow `0108_settings_registry_gaps.sql`. Never a constant in code.
- **Events.** Stacks talk only through events named `stack.thing.happened`, raised with `publish(...)`. Add each new event to `docs/stack-map.md`. Never call another stack's function or read another stack's table.
- **Bulk load.** Anything a district sets up gets a kind in `scripts/import_spec.py` and `_import_row`, then `npm run templates`.
- **Screens.** No build step. Plain language, sentence case, short sentences. Semantic tokens only, Public Sans only, one primary button per view, Lucide 18px, no decorative motion. Every number clicks through to the records behind it. Every approve, deny, release, close, post, void or sign goes through `decide()` in `app/ui.js` with facts, a recommendation, what it rests on, and the choices. A source with `verified: null` renders "Pause and confirm".
- **The manifest.** A new screen is added to `menus.default` for `business_office` in `stacks/manifest.js`; a new page file to its `pages`; a new import kind to `importKinds`. Then run `node scripts/manifest-docs.mjs` and `node scripts/manifest-catalog.mjs`.
- **Generated files.** When functions change, rebuild `core/tests/api_surface.json` with `node scripts/api-surface.mjs <local db>`. When a screen reads new tables or columns, rebuild `app/tests/snapshot.json` with `PGTZ=America/Chicago scripts/app-snapshot.sh` against a local database built from the migrations and `scripts/load-demo.sh`, and add server-function answers to `app/tests/rpc-fixtures.js`. When a new law is cited, run `node scripts/rule-inventory.mjs`.
- **Tests before every pull request.** `bash core/tests/run.sh stacks/finance/tests/*.sql stacks/procurement/tests/*.sql` while working; `npm test` and `npm run test:app` before opening the pull request. The stack must still work with only `business_office` turned on (`core/tests/stack_isolation.test.sql`, `app/tests/isolation.test.mjs`).
- **One task, one branch, one pull request.** Branch `bf/<task-id>-<slug>`. The pull request title starts with the task id. Tasks marked **MONEY** say so in the first line of the pull request body: the owner's rule is that a second human reviewer is named before anything that moves real money reaches a pilot.
- **Every pull request also updates:** the progress line and checkboxes in this file, `docs/design/finance-ledger.md` (what now exists, and any decision a reader would not guess), and the stack README for the module touched.
- **Stop and ask the owner** if a task needs a change to the authority model, a new cross-district function, a new outside service or dependency, a number or rule you cannot find in a supplied file, or if a test that passed before your change now fails and you cannot say why.

## Review focus

Failures no existing test would catch. Each has a test in the task named.

1. A statement stops tying to the trial balance after a reversal, or after an entry that was redated into a later month (BF-07).
2. A month closes with cash that moved and was never reconciled; or a bank account with no activity blocks every close forever (BF-08).
3. Year-end close is run twice, or run with a draft entry in the adjusting period, and fund balance is wrong from then on (BF-20).
4. A payment is voided after its bank line was matched in a signed reconciliation, so a signed reconciliation no longer agrees with the books (BF-09).
5. A vendor's bank details are changed after a payment run is built and before it is released, and the money goes to the new account unverified (BF-10).

---

## Phase 0 — Clear the way (no new features)

### Task 0.1: Split the stack's page file (S)

**Files:** modify `app/pages/money.js`; create `app/pages/money-purchasing.js`, `app/pages/money-payables.js`, `app/pages/money-ledger.js`; modify `stacks/manifest.js`, `app/tests/budget.test.mjs`, `docs/backlog.md`.

- [x] Move screens, unchanged, with the helpers each needs. `money.js` keeps Overview, Budget, Chart of accounts. `money-purchasing.js` gets Requisitions, Purchase orders, Contracts, Vendors, Inventory. `money-payables.js` gets Accounts payable, Payment runs. `money-ledger.js` gets Journal, General ledger, Receipts, Bank accounts, Bank reconciliation. Each file `export default` an object of screens, as `money.js` does today; `pagesFor` in `app/app.js` merges them. Helpers used by more than one file go in `stacks/shared.js` only if they are already generic; otherwise export them from `money.js`.
- [x] Set `pages` for `business_office` in `stacks/manifest.js` to the four files, in that order.
- [x] In `app/tests/budget.test.mjs` lower the per-file limit from 100 KB to 90 KB and update the test name.
- [x] Run `npm run test:js && npm run test:app`. Expected: all pass, the same number of smoke checks as before (366).
- [x] Remove the "Split app/pages/money.js" line from `docs/backlog.md`. Commit, pull request, merge when green.

**Accept:** no screen changes; no file in `app/pages/` over 90 KB; smoke count unchanged.

### Task 0.2: The source pack folder and its index (S)

**Files:** create `docs/knowledge-base/business-finance-sources/README.md`, `docs/knowledge-base/business-finance-sources/SOURCES.md`; create `stacks/tests/source-pack.test.mjs`.

- [x] `README.md` states the rule from Global constraints › Law and the folder layout: one folder per id below, each with the document and a `SOURCE.md` naming the document, its edition or year, where it came from and the date it was downloaded.
- [x] `SOURCES.md` is a table with one row per id, the document to supply, the tasks it unblocks, and a status column that starts as `not supplied`:

| Id | Document to supply | Unblocks |
|---|---|---|
| FASRG-20 | TEA FASRG Version 20, Module 1 and Module 1 FAR Appendices (PDF), plus Appendix A code lists and Appendix B matrices as CSV | BF-07 exhibit names, BF-20 fund balance codes, BF-23, BF-26, chart combination checks |
| V-01 | TEDS for the current year: finance record layouts and code tables | BF-29, BF-30, UX-04 |
| V-02 | TEA AUDIT application instructions and the AFR data feed specification | BF-31 |
| V-03 | Tex. Educ. Code ch. 44 subch. A text and the FASRG budget section | BF-18 |
| V-04 | Tex. Educ. Code § 44.006 text; the district's CE(LOCAL) | BF-19 |
| V-05 | Tex. Gov't Code ch. 2256 text | BF-24 |
| V-07, V-08 | Tex. Local Gov't Code ch. 176 text; Gov't Code § 2252.908 and the Ethics Commission rules | BF-11 |
| V-09 | Tex. Educ. Code ch. 44 subch. B text; Gov't Code ch. 2269; the district's CH(LOCAL) | BF-13, BF-14 |
| V-10 | GASB 34, 87 and 96 summaries an accountant has confirmed | BF-26, BF-27 |
| V-12 | 2 C.F.R. part 200 sections; the TEA grants handbook | BF-25 |
| V-13 | The current School FIRST worksheet | BF-32 |
| V-14 | IRS instructions for the 1099 series, current tax year | BF-11, BF-12 |
| V-19 | The district's bank specification for ACH and positive pay, with a known-good sample file | BF-10 |
| V-21 | Tex. Educ. Code § 39.084 text; Comptroller Transparency Stars criteria | BF-33 |
| DEE | The district's DEE(LOCAL) | BF-15 |
| MG | A real export file from each system a district is leaving | MG-01 |

- [x] `stacks/tests/source-pack.test.mjs`: every entry in `app/sources.js` whose `verified` is a date after 2026-12-01 names a `file` that exists under `docs/knowledge-base/` (entries verified on or before that date were read live and stay as they are); every id in `SOURCES.md` marked supplied has its folder and a `SOURCE.md`; every `SOURCE` id this work order names is a row in `SOURCES.md`.
- [x] `npm run test:js` passes. Commit, pull request, merge when green.

**OWNER GATE (does not block Phase 1):** the owner supplies files. Each later task says what it does without its file.

### Task 0.3: A demo month that tells the story (S)

**Files:** `supabase/seed/demo.sql` (finance blocks only), `stacks/finance/tests/finance_demo.test.sql`, `app/pages/money-ledger.js` (one sentence), `app/tests/smoke.mjs`, `app/tests/rpc-fixtures.js`, `app/tests/snapshot.json`.

- [x] A larger receipt, banked on its own through the stack's own functions and coded to an account the seed already has, so the general fund's cash is positive. No object code was added.
- [x] The seeded bank statement now has exactly three things to settle: a bank fee (unmatched), a vendor payment the bank took twice (unmatched, and it says why), and a payment that has not reached the bank (an outstanding check the ledger works out). Everything else matches itself. An unsigned demo statement from an earlier load is rebuilt, so the production demo gets the same statement as a fresh one.
- [x] No month is closed in the seed. Phase 1 adds the statements and close steps the demo then walks through live.
- [x] `finance_demo.test.sql` runs in a visitor's sandbox: general fund cash above zero, every cash account in a bank account, every fund balanced, three matched and two unmatched lines, one outstanding check, the difference equal to the unmatched lines, signing refused.
- [x] The reconciliation screen's "worth noticing" sentence now also speaks when several unmatched lines add up to the difference.

**Closed 2026-12-01:** the owner supplied FASRG Version 20. The demo now records the bond sale under object 7911 (A.4.7), so the capital projects fund's cash is positive, and rent and foundation gifts carry the state's codes (5743, 5744; A.4.5).

**OWNER GATE:** after this merges, ask the owner to run **Load demo**. Existing visitor sandboxes keep the old data until they expire.

---

## Phase 1 — Finish the books

After this phase the demo can show a month reconciled, closed and reported, and a year closed. This is the phase to finish before the stack is shown to a school business audience.

### BF-07: Trial balance and fund statements (M)

**SOURCE:** `FASRG-20/` for exhibit names (supplied after this task was built; the screen now names exhibits C-1, C-2 and G-1 from Module 1, 1.5.1.3). **Without the file:** screens are titled in plain words ("Balance sheet", "Revenues, expenditures and changes in fund balance", "Budget to actual") with no exhibit letter or number, and a "Pause and confirm" note that the layout has not been checked against the state's exhibits.

**Files:** create the next migration `NNNN_finance_statements.sql`; create `stacks/finance/tests/statements.test.sql`; modify `app/pages/money-ledger.js`, `stacks/manifest.js`, `app/tests/smoke.mjs`, `app/tests/rpc-fixtures.js`.

**Produces:**
- `trial_balance_as_of(p_as_of date, p_fund text default null) returns table (fund text, account_key text, account_name text, class text, debit numeric, credit numeric)` — posted entries only, dated on or before `p_as_of`.
- `fund_balance_sheet(p_fund text, p_as_of date) returns table (section text, account_key text, account_name text, amount numeric)` — sections `asset`, `liability`, `fund_balance`, from `fasrg_class`. Until BF-20 has closed a year, a final row `section = 'fund_balance'`, `account_key = null`, named "Revenue over (under) expenditure, not yet closed" carries the difference so the sheet balances and says why.
- `fund_operating_statement(p_fund text, p_from date, p_to date) returns table (section text, account_key text, account_name text, amount numeric)` — sections `revenue`, `expenditure`, `other_resource`, `other_use`, `net_change`.
- `budget_to_actual(p_fiscal_year int, p_through date) returns table (fund text, function_code text, budget numeric, encumbered numeric, actual numeric, remaining numeric)` — actual from the journal, budget and encumbrance from `budget_lines` and `ledger`.
- `statement_lines(p_fund text, p_account_key text, p_from date, p_to date)` — the journal lines behind any number.

All readable by `finance_staff()` only. No table is added.

- [x] Write `statements.test.sql` first, with these named checks: the balance sheet's assets equal liabilities plus fund balance for every fund; the operating statement's net change equals the balance sheet's "not yet closed" row; every statement total equals the same total taken from `trial_balance_as_of`; a draft entry changes nothing; **a reversed entry leaves both entries in and the statements still tie**; **an entry redated by BF-03 into a later month appears in the later month's statement and not the earlier one**; budget to actual's `actual` for a function equals the expenditure lines for that function; a person outside finance gets no rows.
- [x] Run it. Expected: fails, functions do not exist.
- [x] Write the migration. Run the test. Expected: passes.
- [x] Screen "Financial statements" in `money-ledger.js`: pick a fund and a date or month; three tabs (the three statements); every amount opens `statement_lines`; "Download CSV" and a print layout (a print stylesheet, no new library). Add the screen to `menus.default` after "General ledger".
- [x] Add smoke checks: the screen opens, each tab renders a total, a number opens its lines. Add fixtures.
- [x] Docs, generated files, `npm test`, `npm run test:app`, pull request, merge when green.

**Accept:** statements tie to the trial balance in a test for every fund; debits equal credits for every fund.

**Done (0110).** Built without the `FASRG-20/` file, so no exhibit name is claimed. Two things differ from the plan above: the class is `other_source` (the name 0090 already uses), and `statement_lines` also takes `fn:<function>` so budget to actual clicks through. **A fault in the existing ledger was found and fixed here:** every view that adds the journal up counted only `Posted` entries, so after a reversal the original dropped out and the mirror stayed, and an entry of +100 read as -100. `journal_in_books(status)` now decides what counts (Posted and Reversed), in `trial_balance`, `account_activity`, `cash_by_fund`, `bank_cash_movements` and `trial_balance_check`. Use it in every later task that sums journal lines; never filter on `status = 'Posted'`.


### BF-08: Month-end close, complete (M)

No source needed. No state rule about month-end steps has been verified, so every step is district procedure and says so.

**Files:** next migration `NNNN_finance_month_end.sql`; create `stacks/finance/tests/month-end.test.sql`; modify `app/pages/money.js` (the close decision on Budget/Overview, wherever `close_period` is called today), `app/pages/money-ledger.js`, `scripts/import_spec.py`.

**Produces:**
- `period_checklist(p_month)` gains keys, keeping every existing key and meaning: `bank_accounts_unreconciled` (bank accounts with a posted cash movement in the month and no signed reconciliation covering the month's last day), `payables_out_of_tie` (0 or 1: the payables control accounts' balance differs from invoices approved and unpaid), `encumbrance_out_of_tie` (0 or 1: open encumbrance in `ledger` differs from open purchase orders), `recurring_not_posted` (active templates with no posted entry for the month).
- `period_blockers(p_month) returns table (key text, count int, sentence text, link text)` — one row per item that stops the close, each sentence naming the thing ("Operating account ending 4417 is not reconciled through 30 November").
- `close_period` refuses while `period_blockers` returns rows, with the first sentence as the reason. Which keys block is the setting `month_close_blockers` (a list; default: `journal_drafts`, `funds_out_of_balance`, `bank_accounts_unreconciled`; basis "District procedure. No state rule about month-end steps has been verified.").
- Table `journal_templates` (name, description, day of month, lines as jsonb in the shape `create_journal_entry` takes, active, last_posted_period) — per-district, legal-hold guarded.
- `save_journal_template(...)` (`finance.journal.enter`), `draft_recurring_entries(p_month date) returns int` — writes **drafts**, never posts; posting still needs a second person through `post_journal_entry`.
- Import kind `journal_templates`.

- [x] Write `month-end.test.sql` first: a month with a cash movement and no signed reconciliation cannot close and the reason names the bank account; **a bank account with no movement in the month does not block**; signing the reconciliation clears it; a draft entry blocks and the reason says how many; removing a key from `month_close_blockers` stops it blocking and the choice is audited; the original checklist keys still return what they did (compare against the values asserted in `finance.test.sql`); a recurring template drafts one entry per month and never two; the drafter cannot post it; reopen still needs a reason.
- [x] Run, see it fail, write the migration, see it pass.
- [x] Screens: the close decision lists blockers as links that tick themselves; "Recurring entries" section on the Journal screen. No new menu item.
- [x] Docs, generated files, tests, pull request, merge.

**Accept:** a month with an unreconciled bank account cannot close; the reason names the account.

**Split in two.** **BF-08a is done (0111):** the three new checklist facts, `bank_accounts_unreconciled(month)`, `period_blockers(month)`, the setting `month_close_blockers` (owner CFO), and `close_period` refusing while anything on the district's list is in the way. The two tie-outs are the difference in dollars, not 0 or 1. **BF-08b is done (0112):** `journal_templates`, `save_journal_template`, `set_journal_template_active`, `add_journal_template_line` (one file row per line), `draft_recurring_entries`, `recurring_not_posted(month)` and its checklist key, the "Recurring entries" section on the Journal screen and the `journal_templates` import kind. `recurring_not_posted` is offered on the district's blocker list and is not on it by default. No new authority action: templates use `finance.journal.enter`. The template's retention class was not looked up: UNVERIFIED — LEGAL REVIEW REQUIRED.


### BF-20: Year-end close and rollover (L, MONEY)

**SOURCE:** `FASRG-20/SOURCE.md`, supplied 2026-12-01 and read: object 3600 is Unassigned Fund Balance (A.4.3), and the guide's closing example closes revenues and expenditures to 3600 (C.3.4). Both are in `app/sources.js` (`fasrgFundBalance`, `fasrgClosing`). So the closing account is the setting `fund_balance_close_object`, default `3600`, owner CFO, basis citing A.4.3 and C.3.4. A district may set another 3xxx object; anything that is not a 3xxx object is refused. What the guide says about budgetary accounts, encumbrance reserves (4310) and period 13 has **not** been read: read C.3.4 and the pages around it in the owner's file before building those parts, or label them `UNVERIFIED — LEGAL REVIEW REQUIRED`.

**Files:** next migration `NNNN_finance_year_end.sql`; create `stacks/finance/tests/year-end.test.sql`; modify `app/pages/money-ledger.js`, `stacks/manifest.js`.

**Produces:**
- An adjusting period: `fiscal_periods` gains `kind` (`month` or `adjusting`); `open_adjusting_period(p_fiscal_year int)`; entries dated the fiscal year's last day may be flagged `adjusting` and are excluded from the last month's own close. `first_open_month()` never returns an adjusting period.
- `year_end_checklist(p_fiscal_year int) returns jsonb` — months closed, adjusting period open or closed, drafts, received-not-invoiced total, open purchase orders, fund balance account set.
- `accrue_received_not_invoiced(p_fiscal_year int, p_dry_run boolean default true)` — turns on the posting rule `finance.goods.accrued` that 0091 left switched off, for goods received and not invoiced at year end; the entries reverse on the first day of the new year.
- Setting `year_end_open_po` (`reencumber` or `lapse`; no default; basis "A district choice. No law sets it."); `roll_open_purchase_orders(p_fiscal_year int, p_dry_run boolean default true)`.
- `fund_operating_statement` (BF-07) must leave out entries whose source starts `year_end_close:`, or a closed year's statement reads as nothing earned and nothing spent. Add that filter here, with a test.
- `close_fiscal_year(p_fiscal_year int, p_dry_run boolean default true) returns jsonb` — closes revenue, expenditure, other resources and other uses to the fund balance account, **per fund**, as one journal entry per fund whose source is `year_end_close:<year>:<fund>`; returns the entries it would post when `p_dry_run`. Action `finance.year.close`, Director and above in Accounts Payable, never whoever prepared any adjusting entry in that year.
- `reopen_fiscal_year(p_fiscal_year int, p_reason text)` — reverses the closing entries; refused once the next year is itself closed.

- [x] Write `year-end.test.sql` first: the dry run posts nothing and returns entries that balance per fund; closing with a month still open refuses and names the month; closing with a draft in the adjusting period refuses; closing into an object that is not 3xxx refuses; after close, every revenue and expenditure account in every fund has a zero balance and **the new year's opening balance sheet equals the prior year's ending balance sheet**; **running the close a second time refuses and posts nothing**; the preparer of an adjusting entry cannot close; an accrual entry reverses on the first day of the new year; `reencumber` moves open encumbrance to the new year and `lapse` releases it, and available budget in each year matches; reopen reverses and is refused after the next year closes; BF-07's balance sheet no longer shows the "not yet closed" row for the closed year.
- [x] Run, fail, write the migration, pass.
- [x] Screen "Year end": the checklist, each step a `decide()` showing the dry-run entries before anything posts. Add to `menus.default` after "Financial statements".
- [x] Docs (strike the two "Closing to fund balance" lines in `finance-ledger.md` and write the section), generated files, tests, pull request, merge.

**Split in two.** **BF-20a is done (0113): closing a year to fund balance.** What was built, where it differs from the plan above:
- The setting is `fund_balance_control_object` (default `3600`), following the `<kind>_control_object` pattern 0091 set, and `control_account('fund_balance', fund)` opens the account. An object that does not begin with 3 is refused.
- `year_end_checklist(fy)`, `close_fiscal_year(fy, dry_run default true, note)`, `reopen_fiscal_year(fy, reason)`, table `fiscal_years`, action `finance.year.close` (Director and above), events `finance.year.closed` and `finance.year.reopened`.
- One closing entry per fund, source `year_end_close:<fy>`, dated the year's last day. It is written into a closed month on purpose; only `close_fiscal_year` can do that.
- A year cannot close while the year before it has unclosed activity, and cannot reopen while the year after it is closed.
- `journal_is_closing(source)`: the statement of revenues and expenditures, budget to actual and the lines behind them leave closing entries out; the balance sheet keeps them.
- The guide's example also closes budgetary accounts (estimated revenues, appropriations). This stack keeps budget in the budget subledger, so there are none to close.
- Screen: Year end. Test: `stacks/finance/tests/year-end.test.sql`.

**BF-20b is done (0114).** What was built, where it differs from the plan above:
- **The adjusting period is a state of the fiscal year, not a thirteenth row in `fiscal_periods`.** `open_adjusting_period(fy)` sets `fiscal_years.status` to `Adjusting` once every month is closed; closing the year ends it. `fiscal_periods` keeps one row per month and `first_open_month` is untouched.
- `journal_entries.adjusting`: `create_adjusting_entry(fy, description, lines)` drafts an entry dated the year's last day, and `post_journal_entry` lets it into that closed month while the period is open. An ordinary entry still cannot go there.
- Whoever prepared an adjusting entry for a year cannot close it.
- `accrue_received_not_invoiced(fy, dry_run default true)`: one entry per order received by year end with no invoice in the journal by then (expenditure against object 2210), and its reversal on the first open day of the new year. Each order is accrued once. It writes the entries itself; the `finance.goods.accrued` posting rule stays switched off, so no event posts an accrual by accident.
- `roll_open_purchase_orders(fy, dry_run default true)` and the setting `year_end_open_po` (`reencumber` by default, citing C.2.2; `lapse` is a district choice). It writes to the budget ledger for both years and changes no order.
- `year_end_checklist` counts all three. Neither the accrual nor the carry-forward stops a close: a district may have none.
- Screen: Year end › Before the close. Test: `stacks/finance/tests/year-end-adjustments.test.sql`.
- **Known limit:** an accrued order's spending is in the old year's journal, but the budget subledger still records the expense in the year its invoice is approved. Budget to actual reads the journal, so it is right; the Budget screen's "spent" for the old year does not include accrued orders. One line in `docs/backlog.md`.

**OWNER GATE (end of Phase 1):** list the migrations waiting and ask the owner to run **Apply migrations** and **Load demo**. Report: what the demo now shows, what is labelled unverified and which file would clear it.

---

## Phase 2 — Money can leave the building

### BF-09: Payment methods, remittance and void (M, MONEY)

No source needed.

**Produces:** `vendor_profiles.payment_method` (`check`, `ach`, `card`; default `check`); a payment run's payments grouped by method, each with a payment number assigned at release from a per-bank-account sequence (`payment_numbers`); `remittance_for(p_payment)` and a remittance email queued through the existing email outbox when the vendor has an address and the setting `remittance_email` is on; `void_payment(p_payment bigint, p_reason text)` — action `finance.payment.void`, Manager and above, never whoever released the run — which reverses the journal entry into the first open month, reopens the invoice as "Ready to pay", restores the encumbrance if the purchase order is reopened, and publishes `finance.payment.voided`; `reissue_payment(p_payment)` puts the invoice in the next draft run.

**Tests** (`stacks/finance/tests/payments.test.sql`): void reverses the entry and reopens the invoice; the releaser cannot void; **a payment whose bank line is matched in a signed reconciliation cannot be voided, and the refusal says to record a correcting entry instead**; a payment matched in an unsigned reconciliation is unmatched by the void; a void in a closed month lands in the first open month with the reason on the entry; numbers never repeat within a bank account, and a voided number is kept, not reused.

**Screen:** Payment runs shows method and number per payment; "Void" through `decide()`.

**Done (0116).** Where it differs from the plan above:
- A payment is `payments.id` text (`PMT-n`), not a bigint, and is one invoice in a released run: that is what the journal already posts one entry for. `finance_on_payment_released` writes the row, numbered from `payment_numbers` per bank account. A payment whose cash account is in no bank account is numbered from its own sequence (`none`).
- Method and remittance address live on `vendor_profiles` (`payment_method`, `remittance_email`), set by `set_vendor_payment_method` (`finance.vendor.payment_method`, Specialist and above). Bank details for ACH are BF-10.
- `void_payment` refuses for a payment matched on a statement that has a reconciliation (a reconciliation is signed when it exists), and unmatches the line when the statement has none. The budget ledger gets a negative expense, as 0105's refunds do; a purchase order the payment closed is reopened and re-encumbered.
- `reissue_payment` adds the invoice to the current draft run if there is one; otherwise it is already ready to pay and the next run picks it up.
- Payments already released are backfilled in the migration. The demo seed gives them their bank accounts and check-stock numbers (operating from 10418, bond from 2201) and pays Coastal by ACH.
- Retention: GR1025-26a (disbursement records), this stack's reading, for the records management officer to confirm.
- Test: `stacks/finance/tests/payments.test.sql`.


### BF-11: Vendor compliance file (M)

**SOURCE:** `V-07, V-08/`, `V-14/`. **Without the files:** each item is shown as "Pause and confirm", blocks nothing, and carries no deadline or threshold.

**Produces:** `vendor_compliance` (per vendor: item kind, status, document, expires, verified_by) with kinds `w9`, `insurance`, `conflict_disclosure`, `interested_parties`; the tax id is never stored whole — last four only, by the same trigger pattern as bank accounts in 0093; `save_vendor_compliance(...)` (`procurement.vendor.compliance`, Specialist and above in Purchasing); `vendor_compliance_gaps(p_vendor)`; the gaps appear in the facts of the requisition and payment decisions. Which items are required, and whether a gap holds a payment, are settings with no default requirement. Import kind `vendor_compliance`.

**Tests** (`stacks/procurement/tests/vendor-compliance.test.sql`): a missing required item appears in both decisions' facts; an expired certificate counts as missing from its expiry date; a full tax id is refused at the table; nothing is held unless the district's setting says so.

**Done (0117), without the source files (V-07, V-08, V-14 not supplied).** Where it differs from the plan above:
- `vendor_compliance` keeps the vendor profile's W-9 and questionnaire flags in step both ways (a trigger, and `save_vendor_compliance` writing the flags), so neither keeps its own copy. What the profiles already said is in the file.
- `verify_vendor_compliance(vendor_key, kind)`: a second person in Purchasing confirms an item; whoever recorded it cannot.
- `payment_run_compliance(run)` lists each vendor in a run with a required gap. Settings `vendor_compliance_required` (empty) and `vendor_compliance_holds_payment` (off). With the hold on, `release_payment_run` refuses and names the vendor.
- The whole tax id is refused by the table's check and by a trigger on the note. Last four only.
- Legal items say "Pause and confirm" (`app/sources.js`: `lgc176`, `gc2252908`, `irsW9`, all `verified: null`). Retention: UNVERIFIED — LEGAL REVIEW REQUIRED.
- Demo: W-9 and insurance required; Brightline's certificate expired, Lone Star and others have none. Payments not held.
- Test: `stacks/procurement/tests/vendor-compliance.test.sql`.


### BF-10: Vendor bank details, checks, and bank files (L, MONEY)

Two pull requests.

**BF-10a — vendor bank details and check printing. No source needed.**

**Produces:** `vendor_bank_details` (vendor, last four only, account type, entered_by, verified_by, verified_at, status `Entered`/`Verified`/`Superseded`) — **the full account and routing numbers are stored nowhere in this pull request**, by trigger, exactly as 0093 does; `enter_vendor_bank_details(...)` (`procurement.vendor.bank.enter`), `verify_vendor_bank_details(...)` (`procurement.vendor.bank.verify`, a different person, and never whoever created the vendor); entering new details puts the vendor on payment hold (add a hold field to `vendor_profiles` if it has none) with the reason "Bank details changed and not yet verified by a second person" and publishes `procurement.vendor.bank_changed`; a check print layout for released check payments on blank stock, numbers from BF-09, no signature image stored anywhere.

**Tests** (`stacks/procurement/tests/vendor-bank.test.sql`): the person who entered cannot verify; the vendor's creator cannot verify; an unverified vendor's ACH payment cannot be released; **details changed after a run is built and before it is released stop the release, and the refusal names the vendor**; a full account number is refused at the table. The screen says, in these words or close to them: "A changed bank account is the most common way a district is defrauded. A second person confirms it with the vendor by phone, using a number already on file."

**Done (0118).** A vendor on payment hold, or paid by ACH with no verified details, stops a release, and the refusal names it (`payment_run_bank_holds`). Each ACH payment records the verified details it went to (`payments.vendor_bank_detail`). `check_for(payment)` gives the check: payee, amount in figures and words, number, date, invoice memo; no signature and no MICR line, since routing and account numbers are not stored. Bank details are bulk-loadable, and every loaded row is held until verified. Demo: Coastal verified; Prairie Roofing's emailed change is held.

**BF-10b — ACH and positive pay files.** **SOURCE:** `V-19/` with a known-good sample. **Without the file: do not build BF-10b.** Add one line to `docs/backlog.md` and go on. With the file: this is where the need for real account numbers is decided, as its own reviewed change — **OWNER GATE** before any column that holds one is created.

### BF-12: 1099 reporting (M, MONEY)

**SOURCE:** `V-14/`. **Without the file:** build only the worksheet — payments by vendor and calendar year from the journal, with the vendor's tax classification from BF-11 — with no box mapping, no threshold and no export, titled "Payments to vendors by calendar year" and labelled unverified.

**Tests:** totals tie to released, unvoided payments in the calendar year; a voided payment is excluded; a vendor paid by card is flagged, not dropped.

**Done (0119), worksheet only.** `vendor_payments_by_year(year)` totals issued payments by date paid (each payment is tied to its journal entry, so this is the journal's cash out, less voids), with the W-9 classification and last four from 0117, and flags card payments and missing W-9s. Screen: Business and Finance › Payments by year; each total opens the payments behind it. No form, box, threshold or export.

**OWNER GATE (end of Phase 2):** Apply migrations; report. Remind the owner that BF-10 is the first task that moves money out, and that the entity and the second reviewer come before any pilot.

---

## Phase 3 — Easier than the old ERP

No source needed for any task in this phase. Each is one pull request.

### UX-10: Plain-language refusals and undo (S)
List every `refuse(` call in the finance and procurement migrations. Each message must say what happened, why (with the rule or setting), and what to do next; where the action can be undone it says how (void, reverse, reopen). Fix messages by `create or replace` in one migration; no behaviour change. **Test:** `stacks/finance/tests/refusals.test.sql` asserts every refusal reason from these two modules is at least two sentences and none is a bare code.

**Done (0120).** 101 reasons rewritten in 48 functions by reading each function back and replacing the wording exactly (no behaviour change); reasons glued from a key and a status are now `format()` sentences. The test reads every reason from the database, so a new one-sentence refusal fails the day it is added.

### UX-06: Explain any number (S)
`explain_number(p_kind text, p_key text) returns jsonb` (formula in words, inputs, the records) for `budget_available`, `cash`, `payables_aging`, `encumbrance`, `undeposited`. A small "How this was calculated" control beside those numbers, reusing `rec()`'s reasons pattern. **Test:** each explanation's inputs add up to the number shown.

**Done (0121).** `explain_number` runs as the caller, so it explains only what row-level security already shows. Controls: Budget (Available, Encumbered, current year), Overview (cash by fund), Receipts (waiting to be banked), and a new unpaid-by-age strip on Accounts payable. The dialog uses `rec()` for the formula and lists the inputs, their total and the records, each linked.

### UX-05: Search and drill everywhere (M)
`finance_search(p_q text) returns table (kind, id, label, sublabel, link)` over vendors, purchase orders, invoices, payments (by number), accounts, receipts, and an exact amount — finance staff only, and a campus requester sees only their own requisitions. One search box in the stack's header. Then audit every screen in the four page files: any total that does not click through gets a link. **Tests:** SQL for scope (a requester cannot find another campus's invoice); smoke check that a search for a seeded check number opens the payment.

**Done (0122).** `finance_search` (definer, scoped by `finance_staff()`; others get only their own requisitions; wildcards literal; a short all-digit query is allowed for check numbers). The box sits in the Business and Finance top bar; a result opens with its facts and the screen it lives on (`app/finance-search.js`). Audit: every KPI total in the four page files now links to another screen or, with `toRows()`, to the list below it on the same screen.

### UX-01: Buy without typing an account code (M)
`coding_rules` (per-district: category, organization, funding source → account key, with a note saying why); `propose_account(p_category, p_org, p_funding) returns jsonb` (the account, the rule that chose it, or "no rule yet"); `save_coding_rule(...)` (`finance.coding.save`, Specialist and above in Accounts Payable); a correction by finance offers "Make this the rule". Import kind `coding_rules`. The requisition form asks what is being bought and where it is for; the code appears on the review step with its reason. **Tests:** a requester completes a requisition with no account field in the form (smoke); the proposed account passes `fasrg_check`; a proposal with no rule goes to finance to code rather than guessing.

**Done (0123).** The form asks what is bought, where and paid from what; `submit_purchase_request` proposes the account and runs `submit_requisition`'s checks, or files it as *Needs coding* (a new status; a requisition has an account in every other status). `code_requisition` lets Accounts Payable code it, or correct a proposal before approval, with *Make this the rule*. Rules are listed and added on Chart of accounts and bulk-loadable. Demo: five rules, and Riverbend's library books waiting to be coded.

### UX-02: What needs me today (M)
`needs_me() returns table (kind, id, title, why, due date, days_left int, link)` for the signed-in person across the stack: approvals waiting on them, exceptions they can resolve, invoices aging toward the prompt-payment day. The day count is the setting `prompt_pay_days` (31 or 46; the board-meets-monthly-or-less fact is the district's to state; cite Tex. Gov't Code § 2251.021 only as `app/sources.js` already records it). This list replaces the tile-first Overview for anyone who is not a chief; chiefs keep the tiles and get the list above them. **Tests:** nobody sees an item they are barred from deciding (their own work); the count on each tile equals the list behind it.

**Done (0124).** `needs_me()` filters every decision through `check_authority` with the decision's own barred people, so nobody is shown their own work; it covers requisitions to approve or code, invoices to approve (first and second), exceptions, invoices within ten days of the prompt-payment day, payment runs to release, budget transfers, journal entries to post and bank details to verify. Bank reconciliations are left out: who may sign depends on who moved money in the statement, which the list cannot show cheaply; the reconciliation screen says it. `finance_chief()` keeps the tiles for the chief over Accounts Payable or Purchasing and the superintendent. The smoke mock now returns a recorded `false` or `[]` instead of falling through.

### UX-03: Reconcile and close by exception (S)
Apply the BF-06 pattern to Accounts payable, Payment runs and Receipts: settled items collapse to one line with a count; only exceptions are expanded. No server change. **Test:** smoke checks that the exception count on each screen equals the expanded rows.

**Done.** `byException()` in ui.js: what needs a person is expanded and counted (`data-exc-count`), what is settled collapses to one line. Accounts payable (*Needs action*: open invoices, then ready-to-pay and paid collapsed), Payment runs (draft runs; voided payments waiting to be reissued), Receipts (deposits being built or that posted nothing). Money waiting to be banked stays expanded: all of it needs a person.

### UX-07: Approvals on a phone (M)
The `decide()` dialog and the "needs me" list work at 380 px wide with targets of at least 44 px. Receiving goods on a phone with a photo of the packing slip, stored through the existing documents service. **Test:** smoke run at 380×800 for the list, one approval and one receipt.

**Done (0125).** Phone styles under 480 px: full-screen dialogs, stacked choices, 44 px targets. A private `district-documents` bucket with one folder per district (`document_upload_path`), and `fileDocument()` in ui.js: hash in the browser, store, `file_document` with links. Receiving asks for a photo of the packing slip (camera on a phone) and files it with the order. The smoke mock gained a storage stub.

### UX-08: Documents at the point of work (M)
Attach a quote, invoice image or contract where the decision is made, using the existing documents service; archived and hashed on approval (principle 4); a purchase order under a board-approved contract shows the board item. **Tests:** the hash is recorded on approval and a changed file is detected; the document is reachable from the journal entry it led to.

**Done (0126).** Papers attach in the invoice and requisition decisions (`app/papers.js`, through `fileDocument`). Approval seals each paper's hash in `approval_documents` by triggers on `invoices` and `requisitions`, so no approval function changed. `check_document` compares a fresh hash of the stored file and logs a change. `documents_for_entry` reaches the papers from the journal entry (a Papers button on Journal). Purchase orders show the board item of their contract.

**OWNER GATE (end of Phase 3):** Apply migrations; Load demo; report.

---

## Phase 4 — Budget

### BF-16: Budget versions and development (L)
No source needed. `budget_versions` (fiscal year, kind `Working`/`Proposed`/`Adopted`/`Amended`, status, built_from) and `budget_version_lines`; `start_budget(p_fiscal_year, p_from text)` where `p_from` is `adopted`, `actuals` or `zero`; `save_budget_request(...)` with a justification, scoped so a campus or department sees only its own organization's lines; `budget_rollup(p_version)`. The adopted version is what `budget_lines` holds, so nothing that reads available budget changes. **Tests:** a campus user sees only their organization; roll-up totals equal the lines; building from actuals equals BF-07's operating statement for that year.

**Done (0127).** A campus's or department's organization is known through `budget_organizations` (organization code → campus location or department), so a principal sees and asks for only those lines (row-level security on `budget_version_lines`). Versions start from adopted, actuals (each fund's operating statement for the year before) or zero; one open working version a year. Screen: Business and Finance › Next year's budget. Import kind `budget_organizations` (42 kinds). Demo: organization codes and a working version with one request.

### BF-17: Position budgeting (L)
Reads positions and pay rates from Human Resource **by event or shared record, never a copy and never its tables**: add a `stack_relationships` row and subscribe. Filled, vacant and proposed positions by account. Benefit and retirement rates are settings entered by the district with their own basis; no rate is supplied by this stack. **Tests:** the stack still passes isolation with Human Resource off (the screen says positions come from that stack and shows none); projection equals rate × positions for a fixture.

**Done (0128).** Human Resource now announces `people.position.saved` from a trigger on its own `positions` table (insert, and any change of title, FTE, account, status, campus or department), so saving, hiring and terminating are all covered. This stack keeps `position_budget` from that event and `people.pay_rate.approved` (annual rate, or contract amount), adds finance's proposals (`PROP-n`) and vacancy estimates, and projects by account. Settings `position_benefit_rate` and `position_retirement_rate` start empty; until set, the projection shows salaries only and says so. Screen: a Positions card on Next year's budget.

### BF-18: Adoption workflow (M)
**SOURCE:** `V-03/`. **Without the file:** the checklist has the three steps the owner already named — notice, public meeting, adoption — with **dates the district enters and no computed deadline**, labelled unverified. Adoption archives and hashes the budget document and locks the version. **Tests:** an adopted version cannot be edited; the archived document's hash matches.

**Done (0129, 2026-12-02).** The owner supplied Education Code ch. 44 (`TEC-44/SOURCE.md`), so the checklist follows the statute: proposed budget (§ 44.002), newspaper notice 10 to 30 days before the meeting (§ 44.004(b), the only date checked, and adoption is refused without it), summary posted (§ 44.0041), the meeting and adoption (§ 44.004(a), (f), with the budget before the tax rate unless the district elected otherwise, (g), (j)), posted on the website until the third anniversary (§ 44.0051), and filed with TEA (§ 44.005). The SBOE dates and the Comptroller's notice form are not in the file: labelled UNVERIFIED — LEGAL REVIEW REQUIRED, nothing computed. Adoption writes the budget as a text document, hashes it, files and seals it, locks the version (a trigger refuses any change, even direct SQL) and writes `budget_lines`. Recording the adoption is `finance.budget.adopt`, Director and above.

### BF-19: Amendments (M)
**SOURCE:** `V-04/` (statute and the district's CE(LOCAL), uploaded and attested, principle 5). **Without the file:** keep today's "Pause and confirm" on cross-function transfers; add only the mechanics — an amendment record that can carry a board action reference, and revenue-supported increases — with the setting `amendment_needs_board` unset and nothing enforced. **Tests:** an amendment marked as needing a board action does not move budget until the action is recorded; within-function transfers behave as today.

**Done (0130, 2026-12-02).** § 44.006 is read (`TEC-44`); CE(LOCAL) and the SBOE amendment rules are not supplied, so nothing about which changes need the board is enforced. An amendment (or supplementary emergency budget) has a reason, its lines (each account up or down), and a "needs a board action" mark set by whoever prepares it; the empty setting `amendment_needs_board` only defaults that mark. Recording it is `finance.budget.amend`, Director and above, never by whoever prepared it; one marked as needing the board is refused until the board action and date are entered. Its effect shows the spending change, the revenue change and what is left to come from fund balance; revenue covering the increase marks it revenue-supported (object classes from FASRG A.4). A decrease cannot go below what the line has left. When the year was adopted through BF-18, a locked Amended version of the whole budget is kept. Budget transfers are unchanged.

**OWNER GATE (end of Phase 4):** Apply migrations; report.

---

## Phase 5 — Buying

### BF-13: Quotes, bids and proposals (L)
**SOURCE:** `V-09/` and the district's CH(LOCAL). **Without the files:** build the `solicitations` record (method, timeline, documents, responses, evaluation, award, board action) ending in a contract, with the method as free text chosen by the district and **no required steps enforced**; quote thresholds below the state threshold are settings with no default. `requisition_checks` already holds a purchase "for a procurement": link the held requisition to its solicitation and release it when the contract is recorded. Federal thresholds are settings behind two gates each (an attested board policy; for micro-purchase self-certification, a recorded state notification) — until both gates are met the lower threshold applies and the decision says which is in force and why. Take the dollar figures only from `app/sources.js` or the supplied file. **Tests:** a held requisition is released by the recorded contract; an award by the person who scored alone is refused; with gates unmet the lower threshold is in force.

**Done (0131, 2026-12-02).** § 44.031 (a), (b), (d), (g), (j) read from `TEC-44`; Gov't Code ch. 2269, CH(LOCAL) and the Uniform Guidance are not supplied. A procurement (`solicitations`) carries the district's own method name, the held requisition it answers, the timeline, responses, scores by criterion, the award and the board-approved contract. Nothing is enforced from the statute: the § 44.031(g) notice timing is a note on the timeline, and the § 44.031(b) award factors are shown beside the scores. An award by the only person who scored is refused. Recording the contract (through `save_contract`, which needs the board action) checks the held requisition again and releases it. Quote thresholds (`quotes_required_at`, `quotes_required_count`) and the federal figures are settings with no default; a district's own federal figure is in force only with an attested board policy (the CFO, as chief over purchasing) and, for micro-purchase, a recorded notice to the state, and until then the lower figure applies. "2 CFR § 200" added to the rule coverage baseline as a known gap, with the owner's agreement (2026-12-02).

### BF-14: Cooperative contracts and blanket orders (M)
**SOURCE:** `V-09/` for what a cooperative purchase must document; **without it** the documentation checklist is a district setting. Cooperative contract record (cooperative, contract number, term, board action); blanket purchase orders with releases; purchase order change orders that re-encumber. **Tests:** releases cannot exceed the blanket; a change order moves the encumbrance by exactly the difference; a closed month is respected.

**Done (0132, 2026-12-02).** § 44.031(a)(4) and § 44.0411 read from `TEC-44`. A cooperative contract is a contract (term, limit, board action through `save_contract`) plus the cooperative and its contract number; what it must document is the district setting `cooperative_documentation`, empty until set, and when set every item is confirmed. An issued order can become a blanket: encumbered once in full, released against by its department or purchasing, never past the total. A change order (`procurement.po.change`, Manager, within the approver's limit, § 44.0411(c)) moves the encumbrance by exactly the difference on the date of the change, refuses a closed month, refuses an increase without available budget (§ 44.0411(b)) or contract room, refuses going below what was released, and refuses raising an order of $1 million or more by over 25 percent (§ 44.0411(d), first sentence; the garbled second sentence is not applied).

### BF-15: Purchasing cards and travel (L, MONEY)
**SOURCE:** `DEE/` for rates. **Without it:** mileage and per-diem rates are settings the district enters with its own basis, and the screen cites no policy. Card statement import (CSV), cardholder coding with receipt, approval by someone else, posting; travel request, expense report, reimbursement through a payment run. **Tests:** a cardholder cannot approve their own statement; an employee reimbursement cannot be released by whoever created the employee record; postings balance per fund.

**Done (0133, 2026-12-02). MONEY: a second human reviewer is named before this reaches a pilot.** DEE(LOCAL) is not supplied: `travel_mileage_rate` and `travel_per_diem_day` are district settings with no default, and a mileage or per-diem line is refused until its rate is set; no screen cites a policy. Cards: issued with the last four digits only; statements imported from the bank's CSV; the holder (or Accounts Payable) codes each line with a receipt filed on it or a reason there is none; someone other than the holder approves (`finance.card.approve`, Manager), and each account becomes one invoice to the bank, ready to pay, posted like any approved invoice, so every entry balances in its fund. Travel: requests and expense reports are approved by the traveler's supervisor (up the reporting line) or Accounts Payable, never the traveler; an approved report becomes an invoice to the employee as payee and is reimbursed in a payment run. `release_payment_run` now also refuses the employee and whoever created the employee record (`hr_employees.created_by`).

**OWNER GATE (end of Phase 5):** Apply migrations; report.

---

## Phase 6 — Money in, the rest

### BF-22: Receivables and billing (M)
No source needed. Invoices to outside parties; Facility Rental's charges arrive **by subscribing to its events** (never its tables); aging; statements; write-off through `decide()` with the basis the district records. Collecting a receivable uses BF-21's receipt against a 1xxx account, which it already allows. **Tests:** a rental charge event creates one receivable and never two; a receipt clears it; write-off by the person who billed is refused; isolation passes with Facility Rental off.

**Done (0134, 2026-12-03).** Finance bills an outside party (`bill_receivable`, Specialist): receivable (1xxx) and revenue (5xxx) in one fund, posted through the new shared helper `_post_two_line`. A BF-21 receipt coded to the receivable account is applied to it and clears it. Facility Rental now publishes `rentals.charge.billed` when it approves a reservation; Finance records one receivable per reservation however often the event arrives. Rental receivables are tracked, not posted, because Finance already books rental money as revenue when the payment is reported (0006), so payments Facility Rental records clear them and a cancelled unpaid reservation cancels its receivable. Write-off (`finance.receivable.writeoff`, Manager) goes through `decide()` with the basis the district records, never by the person who billed it, and reverses the revenue. Aging by due date and a printable statement per customer.

### BF-23: Activity funds (L, MONEY)
**SOURCE:** `FASRG-20/` activity fund section. **Without it:** build campus sub-accounts inside funds the district's own chart already has, with no fund code supplied by this stack and the screen labelled unverified. Sponsor receipts, disbursement requests, cash counts, a monthly statement per sponsor; campus bookkeepers see only their campus (`campus_scope`, the employee-side answer; this is not student data). **Tests:** a bookkeeper cannot see another campus; a sub-account cannot be overspent unless the district's setting allows it; cash counts are by two people.

**Done (0135, 2026-12-03). MONEY: a second human reviewer is named before this reaches a pilot.** The FASRG activity fund section is not supplied, so this stack supplies no fund code: a campus sub-account (`activity_accounts`) sits in an account from the district's own chart, and the screen is labelled unverified. Cash is counted by two different people (`count_activity_cash`, `confirm_activity_count`; the counts must match) and the second count posts the receipt (cash and the district's account, balanced); checks are recorded by one person. Spending is requested, approved by someone other than the requester at that campus or in finance, and becomes an invoice ready to pay. A sub-account cannot go below zero, counting requests waiting, unless `activity_overspend_allowed` (default off) is on. A monthly statement per sub-account. Bookkeepers see only their campus (`activity_in_scope`, through `campus_scope`).

### BF-24: Investments (M)
**SOURCE:** `V-05/`. **Without it:** holdings and interest posting only; **no periodic report is built**, and the screen says the report's required contents have not been verified. **Tests:** interest posts to the right fund's cash; holdings tie to the ledger.

**Done (0136, 2026-12-03).** The owner supplied a PFIA build specification (`PFIA-SPEC/SOURCE.md`) and asked that the district's own policy be loaded on implementation. The specification is a research map, not the statute, and the chapter 2256 text could not be read here, so no section of the statute is encoded. Nothing is invested until the chief over finance uploads and attests the district's adopted policy (version, board action, document, next review, the instrument types it allows in its own words, an optional longest maturity). Investment officers are designated by board action with an optional delegated limit; counterparties are approved with dates and, for brokers, pools and managers, a signed acknowledgment of the policy. `check_investment` returns findings with severities: BLOCK for no policy, a type the policy does not allow, a maturity past its limit, an unapproved or expired counterparty, a missing acknowledgment, someone who is not an officer, or an amount over the delegated limit; HIGH when the annual review is overdue; and REVIEW on every trade for eligibility under state law, which the approver confirms. A second person approves; then the investment account and the fund's cash post. Earnings post to the same fund's cash and a revenue account in that fund; maturity returns the cash; `investments_tie()` checks holdings against the ledger by fund. The periodic report is a frozen snapshot, signed by every investment officer on the report date before it can be delivered, with both delivery dates; its required contents are labelled unverified (from the specification). Training, collateral, a statutory rule catalogue and the auditor's review are in the backlog until V-05 and ch. 2257 are supplied.

**OWNER GATE (end of Phase 6):** Apply migrations; report.

---

## Phase 7 — Grants and assets

### BF-25: Grants (L)
**SOURCE:** `V-12/`. **Without it:** the grant record (award, period, budget by object, funding source), budget to actual by grant, and a reimbursement worksheet; the allowability checklist is district-entered text; no period-of-availability rule is enforced, only shown as dates. Uses BF-13's two-gated federal threshold settings. **Tests:** grant budget to actual ties to the journal for the grant's fund; a requisition on a grant fund shows the threshold in force.

**Done (0137, 2026-12-03).** V-12 is not supplied (the owner's PFIA specification asks for the award record and per-award rules, and is used for that only). A grant holds its fund, funding source, agency, assistance listing, award number and date, period, award amount, indirect rate, the rule set the award states and the district's allowability checklist as text, and a budget by 6xxx object that cannot exceed the award. `grant_budget_to_actual` reads posted journal activity in the grant's fund within its period, so it ties to the journal by construction. The reimbursement worksheet shows spent, requested, received and what to request now; a request cannot exceed it. The period of availability is shown, never enforced. `purchase_thresholds_for(account)` tells a purchase on a federal grant's fund which BF-13 threshold is in force, with a note that an older award's own terms govern.

### BF-26: Capital assets (L)
**SOURCE:** `FASRG-20/` and `V-10/`. **Without them:** the register only — fed by received purchase orders at or above the district's own threshold setting (no default), tags, location, custodian, disposal with a board action, an annual count on a phone — and **no depreciation**. Information Technology and Work Order assets are the shared records those stacks already use: add the accounting view, never a copy. **Tests:** a received order over the threshold proposes one asset; isolation passes with those stacks off.

**Done (0138, 2026-12-03).** FASRG's capital asset section and V-10 are not supplied: the register only, no depreciation, labelled so. An asset is the shared asset record (`records` of kind `asset` with `asset_details`) that IT and Work Order use; `capital_assets` is its accounting view keyed by that record (tag, cost, account, custodian, source order, status, disposal). A received order at or above `capital_asset_threshold` (a district setting with no default; nothing is proposed while it is empty) proposes one asset, never two for the same order; the existing goods-received handler still runs first. Finance confirms it (tag, place, custodian) or marks it not an asset with a reason; adds an asset another stack keeps by pointing at its record; counts each asset each year, with a note when it is not found; and disposes of it only with a board action (`finance.asset.dispose`, Manager, never the person who confirmed it).

### BF-27: Leases and subscriptions (M)
**SOURCE:** `V-10/` confirmed by an accountant. **Without it: build the schedule only** (terms and payments) and no amortization entries; label `LEGAL REVIEW REQUIRED`.

### BF-28: Debt (M)
No source needed. Bond series belong to Project Management: **subscribe to its events**; add debt service schedules, payments from the district's own debt service fund (the district picks the fund from its chart), and an outstanding debt report. **Tests:** scheduled payments tie to the journal; isolation passes with Project Management off.

**BF-27 done (0139, 2026-12-03).** V-10 is not supplied: each lease or subscription keeps its terms, and `lease_schedule` lists every payment from the start at its frequency through the end. No amortization, liability or right-to-use entry is made, and the screen says LEGAL REVIEW REQUIRED.

**BF-28 done (0139, 2026-12-03).** Project Management's `capital.bonds.sold` now carries the sale date and funding source; Finance subscribes and opens a debt issue for the series (never reading its tables), and an issue can be entered by hand, so it works with Project Management off. The district picks its own debt service fund and its principal and interest accounts in that fund. The schedule's principal must add up to the par; paid lines are never replaced. `pay_debt_service` (`finance.debt.pay`, Manager, never whoever set up the issue) posts principal and interest from that fund's cash, each once, so payments tie to the journal. `outstanding_debt()` reports par, principal paid, outstanding and the next payment.

**OWNER GATE (end of Phase 7):** Apply migrations; report.

---

## Phase 8 — State and board reporting

### BF-29: State budget file (L) and BF-30: State actual file (L)
**SOURCE:** `V-01/`. **Without the file: do not build either.** One line each in `docs/backlog.md`. With it: extract in the supplied layout, load the code tables as global read-only tables, and build a validator whose failures are a plain list with the record behind each. BF-29 depends on BF-18; BF-30 on BF-20.

**Not built (2026-12-03).** V-01 is not supplied. One line each in `docs/backlog.md`.

### UX-04: Always-ready state reporting (M)
Depends on BF-29. Run the validators nightly and show "N things would fail today", each linking to its record.

**Not built (2026-12-03).** It depends on BF-29. One line in `docs/backlog.md`.

### BF-31: Annual financial report data (M)
**SOURCE:** `V-02/` and `FASRG-20/`. **Without them:** build only the "prepared by client" working papers an auditor asks for — trial balance, bank reconciliations, payables and receivables listings, capital asset roll-forward if BF-26 exists — each tied to the ledger, and no data feed file.

**Done (0140, 2026-12-03).** V-02 is not supplied, so there is no data feed (one line in `docs/backlog.md`). `audit_working_papers(as_of)` returns the prepared-by-client papers, each read from the posted ledger: the trial balance with its debit and credit totals and whether they balance; each bank account's latest reconciliation; open payables by vendor with the ledger balance beside them; open receivables, marking rental receivables as tracked rather than posted; and the capital asset roll-forward (beginning, additions, disposals, ending) from the register, at cost, with no depreciation.

### BF-32: Financial rating indicators (M)
**SOURCE:** `V-13/`. **Without the file: do not build.** One line in `docs/backlog.md`.

**Not built (2026-12-03).** V-13 is not supplied. One line in `docs/backlog.md`.

### BF-33: Board packet and transparency (M)
**SOURCE:** `V-21/`. **Without it:** the monthly board financial report (budget to actual, cash by bank account, payments over the district's own reporting amount setting) as a document the district chooses to produce; the public check register and budget page are built on `app/portal.js` but **off by default**, turned on by a district setting, with vendor names only where the district chooses, and no claim that any posting is required. **Tests:** the public page shows nothing with the setting off; no bank detail, tax id or employee payment ever appears on it.

**Done (0140, 2026-12-03).** V-21 is not supplied. `board_financial_report(month)` gives budget to actual by fund, cash by bank account, and payments at or above `board_report_payment_amount` (a district setting with no default; with it empty no payments are listed). `save_board_financial_report` files it as a sealed document the district chooses to produce. The public spending page is a new `finance` portal at `#/d/<slug>/spending`, served by `public_finance` only when `public_finance_page` is on (default off); vendor names appear only when `public_register_vendor_names` is on. It never includes payments to employees, bank detail, tax ids or check numbers, and makes no claim that any posting is required. Print buttons on the finance pages now use a listener, since the content security policy blocks inline handlers.

**OWNER GATE (end of Phase 8):** Apply migrations; report.

---

## Phase 9 — Switching over

### UX-09: Guided setup with safe defaults (M)
A setup checklist for a new district on the stack's Overview until complete: import accounts, vendors, budget; link bank accounts to cash; set thresholds with their policy basis; name approvers. Each step says what it unlocks. Uses the existing import engine and settings screen; adds no settings of its own.

**Done (0141, 2026-12-03).** `finance_setup_checklist()` shows eight steps on the Overview until every one is done, each reading what is already loaded and saying what it unlocks: the chart of accounts, vendors, this year's budget, bank accounts linked to cash, the board threshold with the board action that set it, approvers (two people in Accounts Payable and a manager), the district's own investment policy (uploaded and attested; nothing is invested until it is, per the owner's instruction that the local policy be loaded on implementation), and the opening balances. No settings were added.

### MG-01: Import from the current system (L)
Import kinds for open purchase orders, open invoices, opening balances (one balanced journal entry per fund, source `opening_balance`, posted by a second person) and history summaries, with a preview naming every row that will not load and why. **SOURCE:** `MG/` — a template for another system's export is added **only** from a real sample file. **Without a sample:** the district's data comes in through this stack's own templates only. **Tests:** an opening balance that does not balance per fund is refused; opening cash appears in BF-06's reconciliation as the starting book balance.

**Done (0141, 2026-12-03).** No sample export (MG/) has been supplied, so the data comes in through this stack's own templates only (backlog). Five import kinds: open purchase orders (issued here, open amount encumbered this year, never brought over twice), open invoices (on hold, nothing posted because the liability is in the opening balance, confirmed for payment by a Manager who did not import it), opening balances (one draft entry per fund, source `opening_balance`; the preview gives each fund's running total and names any row that will not load and why; a second person posts it; a fund that does not balance is refused), history summaries (earlier years' budget and actual, never posted) and the old system's trial balance (for MG-02). Opening cash is the starting book balance in the bank reconciliation, never a deposit in transit.

### MG-02: Parallel run (M)
Load the old system's trial balance and budget report for a month (this stack's template); show differences by account with the entries behind them. **Test:** an identical trial balance shows no differences; one changed account shows exactly one.

**Done (0141, 2026-12-03).** `parallel_run_diff(month)` lists each account whose posted balance at month end differs from the old system's, and its budget where the old file gives one, with the month's entries behind each. Tested: identical shows none; one changed account shows exactly one.

### MG-03: Cut-over checklist (S)
A dated checklist (freeze, final import, tie-out, sign-off by the CFO through `decide()`), archived and hashed when complete.

**Done (0141, 2026-12-03).** Four dated steps in order: freeze (with a note), final import (every opening balance posted), tie-out (the old trial balance for the month before cut-over is loaded and shows no differences), and sign-off by the chief over finance through `decide()`. Signing files the checklist as a sealed document with its SHA-256 and publishes `finance.cutover.signed`.

**OWNER GATE (end of the order):** Apply migrations; Load demo; update `docs/build-plan.md` (move this order to Done) and report what is built, what is labelled unverified and the file that clears each, and what remains in `docs/backlog.md`.

---

## Not in this order

- **Payroll (PY-01 to PY-10).** It does not start until this order is done, the entity owns the project and the second reviewer is named. It gets its own work order.
- Child nutrition point of sale, tax collection, and student fees except as money received.
- Choosing a bank, an auditor or a filing service.
- Any claim, on a screen, in the docs or on the website, that the stack replaces a district's ERP. Until payroll is live and a district has finished a parallel run, the description is: "handles purchasing, payables, the general ledger and budget, and runs beside a district's current system."

## Definition of done for every task

1. The pull request title starts with the task id; the body lists what was verified (source file and date read) and what is labelled unverified; **MONEY** is on the first line where it applies.
2. Migration numbered, organization wall applied, legal hold and classification handled, functions handed to the app role.
3. An authority rule for every organization; a self-approval test and a wrong-role test that both refuse.
4. Events in `docs/stack-map.md`; an import kind if a district sets it up; settings registered for every organization with a basis.
5. Every decision uses `decide()` with at least one source or the words "Pause and confirm".
6. Every number clicks through. Plain language. Works in light and dark. Works with only this stack turned on.
7. `npm test` and `npm run test:app` pass. Generated files rebuilt.
8. This file's progress line and checkboxes, `docs/design/finance-ledger.md` and the stack README say what now exists.
9. No real district data, no keys in code, nothing applied to production.
