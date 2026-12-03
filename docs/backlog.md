# Backlog

Work that is worth doing and is not in the current work order. One line each. Nothing here is approved to build: an item moves into a work order first.

## Core
- Require a shared secret from pg_net when calling `email-send` and `sms-send`, so only the database can start a send run (docs/security.md › Edge Functions).
- Owner decision: deploy `wo-intake`, `lti`, `mcp` and `canva` with their secrets, or leave them off; if off, their screens should say "Not connected in this demo" instead of failing.

## Business and Finance
- Records: a default retention series per kind of finance record (bank statements and reconciliations GR1025-28, receipts GR1025-27a, journals GR1025-30c and 30d, payables GR1025-26a), attested by the district's records management officer, so `classify_record` does not have to be run one record at a time. The series texts are in the baseline since 0115.
- Year-end accrual: show accrued orders as the old year's spending on the Budget screen too. Today the budget subledger records the expense when the invoice is approved; budget to actual, which reads the journal, is already right.
- Chart of accounts: check each object code against the state's list, and load the organization codes and Appendix B matrices, now that FASRG Version 20 is in the source pack (`business-finance-sources/FASRG-20/SOURCE.md`). Today only the first digit of an object is checked, which is how the demo carried rent under 5744.
- Bank reconciliation: when an unmatched line repeats one already matched on the same statement, say so on its own instead of "nothing in the ledger looks like this" (the demo seeds the reason as a note).
- ACH and positive pay files (BF-10b): wait for the district's bank file specification and a known-good sample (V-19 in the source pack). Whether any column ever holds a whole account or routing number is decided there, as its own reviewed change, with the owner.
- Payroll (PY-01 to PY-10): its own work order, after `docs/work-orders/2026-12-01-business-and-finance.md` is done, the entity owns the project and the second reviewer is named.

## Work Order

## Facility Rental

## Project Management

## Human Resource
- From the CHRO review (docs/work-orders/2026-12-03-hr-chro-review.md), not built:
- Counsel confirms the TEC 22A.051 and 22A.052 deadlines and which misconduct keeps seven business days; until then the rule is marked LEGAL REVIEW REQUIRED.
- Counsel confirms what form satisfies the TEC 22A.055 affidavit; then track the form on file.
- FMLA workweeks for part-time schedules (workdays are divided by five today), and the 50-employees-within-75-miles test.
- TEC 21.0032 phase-in years for foundation subjects other than K-5 reading and mathematics, from a verified source.
- Contract season: renewal and nonrenewal notices, resignation deadlines, the board list. Bulk import of contracts.
- `complete_onboarding_item` should refuse the registry item the way it refuses clearance and credential.
- Appraisal (T-TESS, T-PESS). Compensation plan: salary schedules, steps, creditable service, stipends; the teacher service record.
- Benefits, TRS and retire-rehire. District-added leave types (bereavement, sick leave bank, state sick leave, comp time).
- PEIMS/TSDS staff reporting. The personnel file, the medical file, and the employee's choice to withhold a home address.
- Turnover, time to fill and vacancy days on the overview. Voluntary EEO and veteran information on applications (counsel first).
- Owner decision: "Human Resource Stack" or "Human Resources Stack"; the home page says 22 employees and the demo 27; demo personas named "Demo HR Director" beside real-sounding names.

## Employee
- The substitute events are named `student.sub.*`, from before the split. Rename to the Employee Stack's module, with a migration that moves subscriptions.

## Teaching and Learning

## Student Records

## Information Technology

## Energy Management

## Transportation

## Board and Governance
- Records: track whether the district has adopted its TSLAC retention schedules (and filed what TSLAC asks for). Owner decision 2026-12-02: districts are expected to have them adopted, it is not a Business and Finance concern, and if it is built it is built here.

## Communications

## District AI Assistant

## Website
- BF-24 follow-on (PFIA): training register and the renewal-training exception, needs Gov't Code ch. 2256 text (V-05) and TEA's current affidavit guidance.
- BF-24 follow-on (PFIA): deposit collateral monitoring, needs Gov't Code ch. 2257 text and the district's depository contract.
- BF-24 follow-on (PFIA): a statutory rule catalogue by section, the independent auditor's annual review rule, and holdings import templates, needs V-05.
- BF-29 State budget file: not built; needs V-01 (the current year's TEDS finance record layouts and code tables).
- BF-30 State actual file: not built; needs V-01.
- UX-04 Always-ready state reporting: not built; depends on BF-29.
- BF-32 Financial rating indicators (School FIRST): not built; needs V-13 (the current worksheet).
- BF-31 follow-on: the AFR data feed file, needs V-02.
- MG-01 follow-on: an import template for another system's export (Skyward, Munis, Ascender and others), only from a real sample file supplied in `MG/`.
- MG-02 follow-on: compare the old system's budget report by line once a sample is supplied; today the old trial balance template carries an optional budget per account.
