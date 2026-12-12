# Work order: Human Resource Stack, fixes from the CHRO review

Date: 2026-12-03. Asked for by the owner after a review of the stack as a CHRO would read it. One migration:
`supabase/migrations/0219_hr_chro_review.sql`. Not applied to any hosted project; the owner applies it.

## What was wrong and what changed

| # | Finding | Change |
|---|---|---|
| 1 | Misconduct reporting cited TEC 21.006: seven business days from a substantiated finding, educators only. SB 571 (2025) moved it to TEC chapter 22A. | The report clock starts when the district learns of evidence of harm to a student: 48 hours, to SBEC for a certificate holder (22A.051(d)(2)) or TEA for anyone else (22A.052(e)). An educator's separation starts the seven-business-day report (22A.051(d)(1)). The filing is recorded. A finding alone starts nothing. |
| 2 | "Chapter 21 contract" was guessed from the position requiring any credential of kind Certificate. | `employment_contracts` records the contract. The Board rule reads it. With none recorded the guess remains, narrowed to SBEC certificates, and the roster says "Not recorded". |
| 3 | A missing certificate was a flag with no ruling. | Positions carry subject and grades. `cert_status` is Allowed, Not allowed or Check (TEC 21.0032), with the reason. Permits and waivers are recorded on the assignment. |
| 4 | The offer letter promised a Do Not Hire Registry check that nothing recorded, and called the affidavit notarized. | `registry_checks`; a hire needs a check that found the person not listed (TEC 22A.151). The letter now asks for the affidavit on the agency's form (TEC 22A.055). |
| 5 | FMLA had a limit and no eligibility. | Requests are stamped with eligibility (29 U.S.C. 2611(2)); HR gets the notice task and records both notices (29 CFR 825.300). |
| 6 | Settings showed raw JSON, true/false and `human_resources`. | Choices are lists, yes/no reads Yes/No, named amounts get a row each, the owner reads "Human Resources". |

## Legal review required
The 22A deadlines, the affidavit's form and the FMLA rules were read from the enrolled bill, TEA's letters of 2025-06-26
and 2025-08-21, and the federal statute and rules. No attorney has reviewed them. The eleven new citations were added to
`core/tests/rule_coverage.baseline.json` (the known gaps the owner decides on), not to the legal baseline.

## Not done
See the Human Resource section of `docs/backlog.md`.

## Tests
`stacks/people/tests/hr.test.sql`, `relations.test.sql`, `leave.test.sql`, `time.test.sql`. The demo seed records
registry checks, contracts, subjects and one 48-hour report. `app/tests/snapshot.json` and the reviewed function list
were rebuilt.
