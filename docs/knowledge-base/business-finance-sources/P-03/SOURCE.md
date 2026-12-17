# P-03: TRS of Texas contribution rates (the year's rate table)

- **Document:** Teacher Retirement System of Texas, *Reporting Contribution Rates FY2018-Present*,
  `https://trs.texas.gov/employers/contribution-resources/rates`, read 2026-12-17; confirmed on TRS, *Member
  Contributions*, `https://trs.texas.gov/pension-benefits/know-benefits/understand-benefits/member-contributions`.
- **Where from:** read on TRS's own site at the owner's request on 2026-12-17 (see P-01/SOURCE.md for his words).
  TRS sets these rates; the Texas Education Agency does not. TEA publishes the minimum salary schedule, which payroll
  does not figure yet.
- **Nothing is saved here.** The page was read as text through a web fetch; no file or hash is recorded.

## What has been read, and where it is

| Fact | FY 2025-26 | FY 2026-27 | Used by |
|---|---|---|---|
| Member contribution (pension), deducted pre-tax | 8.25% | 8.25% | `TRS` line |
| Public education employer (PEE) contribution, paid by the district | 2.0% | 2.0% | `TRS_ER` line |
| TRS-Care, active member | 0.65% | 0.65% | `TRS_CARE` line (after tax) |
| TRS-Care, district | 0.75% | 0.75% | `TRS_CARE_ER` line |
| State contribution (paid by the state, stored for reference) | 8.25% | 8.25% | not a payroll line |
| Federal and private grant pay, TRS-Care | 1.25% | 1.25% | stored, not figured yet |
| Retiree surcharges: pension 16.5%; TRS-Care $535 a month | same | same | stored, not figured yet |

Rates take effect with compensation paid on or after September 1 of the fiscal year. The page lists FY 2026-27 as its
newest year; **FY 2027-28 is not published** as of 2026-12-17, and a run paid on or after September 1, 2027 is
blocked with that message until a migration loads the published rates.

## Not read yet

The TRS employer reporting record layouts (the regular payroll and employment reports, PY-10); the statutory minimum
contribution (on the part of a salary paid under the state minimum salary schedule); the new-member rule for the first
90 days; how federal and private grant pay is reported. A run lists these as "not figured" on every draft.
