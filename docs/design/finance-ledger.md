# Finance ledger: what is built and what is not

Status: design note, not approved for build. Written 2026-11-29.

## What is built
- **Budget ledger** (`ledger`, `budget_lines`, `budget_status`). One-sided entries by budget account: encumbrance when a PO is issued, liquidation and expense when an invoice is paid. Posted only by events from Purchasing and Accounts payable.
- **Budget transfers** (0086, `budget_transfers`). Asked for by anyone in finance or the account's department, decided by a finance director who is not the requester. Moves budget between two accounts in the same fiscal year.
- **Month-end close** (0086, `fiscal_periods`, `period_checklist`, `close_period`, `reopen_period`). Records who closed the month, when, and what was carried forward. Blocked while a payment run is in draft or a transfer is waiting. Reopening needs a reason.
- **Chart of accounts** (BF-01, 0090). `data.fasrg` is now **required** on every `account_code` record and checked by a trigger, so no path — a function, a seed, a migration or the importer — can write an account without its state account code. The state's own code lists are loaded as global, read-only reference tables (`fasrg_funds`, `fasrg_functions`, `fasrg_object_classes`, `fasrg_program_intents`), keyed to a named edition in `fasrg_editions`. `fasrg_check()` validates a code segment by segment and names the rule behind each refusal; `fasrg_class()` gives the class the object code's first digit puts the account in, which is what BF-02's journal will post against. `save_account_code()` is the official action (`finance.account.save`, Specialist and above in Accounts Payable), and `account_codes` is an import kind. Screen: Business and Finance › Chart of accounts, searchable by any segment.
- **State account code** on the budget screen, from segments saved with each account (`records.data.fasrg`).
- **The edition is named.** Every FASRG citation in the stack says **Version 20** (Update 20, 2026), adopted by 19 Tex. Admin. Code § 109.41 and § 109.5001. Read 2026-11-30. Version 20 raised the capital asset threshold to $10,000, raised the purchasing threshold to $100,000, added fund codes, updated the annual financial report templates for GASB Statement No. 103, and deleted Module 6. An earlier edition is the main way a wrong code list could get in, so a reader of the primary source stops if the file says Update 17 or Update 19.

- **A double-entry general ledger** (BF-02, 0091). `journal_entries` and `journal_lines`, with a trial balance by fund. A line carries its own fund, and an entry is refused unless **every fund in it balances on its own** — an entry that nets to zero overall while leaving two funds out of balance is how a fund statement stops tying. Posting is `finance.journal.post` at Manager and above and never the entry's own preparer. A posted entry is never edited or deleted, by anyone, including the table owner: a correction is a reversing entry that points at the original, and both stay visible.
- **Posting from events, as data** (BF-02, 0091). `posting_rules` holds one row per line a rule posts, so turning a posting off is a data change. Live rules: an approved invoice debits the coded account and credits that fund's accounts payable; a released payment debits payables and credits that fund's cash. A year-end accrual rule is present and switched off until BF-20 turns it on. Each posted entry carries the event's `trace`, so it clicks through to its invoice or payment and back.
- **Control accounts open themselves.** `control_account(kind, fund)` returns a fund's cash, payables or accrual account and opens it if it does not exist, because the fund plus the control object determine it completely — this is bookkeeping mechanics, not a decision to hand anyone. It is audited, and it goes through BF-01's validator like any other account. Control objects are settings: cash 1110, payables 2110, accrued expenditures 2210 (TEA FASRG Version 20, Module 1 FAR Appendices, A.4.1 and A.4.2; read 2026-11-30).
- **`account_activity`** shows the budget subledger and the general ledger side by side for one account, so the Budget screen keeps reading what it always read.

## What is not built
- **Bank reconciliation.** It needs a record of each payment clearing the bank, which does not exist yet. Building a screen that "reconciles" against the ledger without it would show a number that means nothing, so it is still left out on purpose. Cash accounts now exist, so BF-06 has something to reconcile to.
- **Closing to fund balance.** Revenue and expenditure are not closed out, so the trial balance shows the year's activity rather than a closed year. That is BF-20. The fund balance object codes (FASRG A.4.3) were **not read** and are UNVERIFIED — LEGAL REVIEW REQUIRED.
- **Posting into a closed month is not blocked yet.** The close is a record and a checklist. This is BF-03, the next task, and revision 2 moved it ahead of bank reconciliation so that automatic posting cannot write into a closed month while the rest of phase A is built.
- **Budget transfer rules by district policy.** The screen marks a transfer that crosses functions as "Pause and confirm".

## Open questions (LEGAL REVIEW REQUIRED)
- Which budget amendments need board approval before the money moves. UNVERIFIED: the screen cites Tex. Educ. Code § 44.006 and the FASRG budget amendment rules as not yet checked. Confirm against the statute, FASRG Module 1 and the district's CE(LOCAL) before turning the pause into a rule.
- Whether month-end close steps are set by district procedure only. No state rule has been verified.

## What the chart of accounts does not check

Two things, named on the screen as "Pause and confirm" rather than passing silently. Neither is approximated from examples.

- **The state-defined organization code list** is UNVERIFIED — LEGAL REVIEW REQUIRED. The organization code is checked for three digits and nothing else. Campus numbers are district data in any case.
- **The Appendix B account code matrices**, which say which fund, function, object and program intent codes may be used **together**, are UNVERIFIED — LEGAL REVIEW REQUIRED. `fasrg_check()` returns `combination_checked: false` on every answer. Nothing in the stack refuses or allows a combination.

One inference is named as one: FASRG defines the function code for a **cost** (Exhibit A.1), so an account that is not a cost — asset, liability, fund balance, clearing, revenue, other resource — carries function 00. Function 00 is not in the A.3 list, so this is the stack's reading, not a verified rule.

## Proposed build order
1. ~~Chart of accounts with balance-sheet and revenue object classes (1xxx to 5xxx) alongside the 6xxx expenditure accounts.~~ Built: BF-01, 0090. Every class 1xxx to 8xxx is recognised and classified.
2. ~~Double-entry journal: each payment posts a debit to expenditure and a credit to cash; each receipt the reverse. Trial balance by fund.~~ Built: BF-02, 0091, with the posting rules in the same migration. A journal line carries its own fund, which is what the per-fund balance rule needs.
3. Refuse posting into a closed period (**BF-03**, moved ahead of bank reconciliation so that automatic posting cannot write into a closed month while the rest of phase A is built).
4. Bank accounts as shared records; import of bank statement lines (CSV first); match to payments and deposits; outstanding items list; reconciliation signed by someone who did not release the payments — with the small-office settings escape that receipts already use, because in a one-person office the separation rule would make reconciliation impossible rather than merely risky.

Anything touching money needs a second human reviewer before a pilot (owner decision, work order section 7).
