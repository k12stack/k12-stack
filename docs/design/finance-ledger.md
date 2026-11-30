# Finance ledger: what is built and what is not

Status: design note, not approved for build. Written 2026-11-29.

## What is built
- **Budget ledger** (`ledger`, `budget_lines`, `budget_status`). One-sided entries by budget account: encumbrance when a PO is issued, liquidation and expense when an invoice is paid. Posted only by events from Purchasing and Accounts payable.
- **Budget transfers** (0086, `budget_transfers`). Asked for by anyone in finance or the account's department, decided by a finance director who is not the requester. Moves budget between two accounts in the same fiscal year.
- **Month-end close** (0086, `fiscal_periods`, `period_checklist`, `close_period`, `reopen_period`). Records who closed the month, when, and what was carried forward. Blocked while a payment run is in draft or a transfer is waiting. Reopening needs a reason.
- **State account code** on the budget screen, from segments saved with each account (`records.data.fasrg`). Source: TEA FASRG Module 1, FAR Appendices, A.1. Verified 2026-11-29.

## What is not built
- **A double-entry general ledger.** There are no cash, revenue, payable or fund-balance accounts, so there is no trial balance.
- **Bank reconciliation.** It needs a cash account and a record of each payment clearing the bank. Neither exists. Building a screen that "reconciles" against the budget ledger would show a number that means nothing, so it was left out on purpose.
- **Posting into a closed month is not blocked yet.** The close is a record and a checklist. Entries are dated by when the event happened; a later step should refuse an entry dated inside a closed month unless it is reopened.
- **Budget transfer rules by district policy.** The screen marks a transfer that crosses functions as "Pause and confirm".

## Open questions (LEGAL REVIEW REQUIRED)
- Which budget amendments need board approval before the money moves. UNVERIFIED: the screen cites Tex. Educ. Code § 44.006 and the FASRG budget amendment rules as not yet checked. Confirm against the statute, FASRG Module 1 and the district's CE(LOCAL) before turning the pause into a rule.
- Whether month-end close steps are set by district procedure only. No state rule has been verified.

## Proposed build order
1. Chart of accounts with balance-sheet and revenue object classes (1xxx to 5xxx) alongside the 6xxx expenditure accounts.
2. Double-entry journal: each payment posts a debit to expenditure and a credit to cash; each receipt the reverse. Trial balance by fund.
3. Bank accounts as shared records; import of bank statement lines (CSV first); match to payments and deposits; outstanding items list; reconciliation signed by someone who did not release the payments.
4. Refuse posting into a closed period.

Anything touching money needs a second human reviewer before a pilot (owner decision, work order section 7).
