# P-01: IRS Publication 15-T and Publication 15 (federal withholding, Social Security and Medicare)

- **Documents:** IRS Publication 15-T, *Federal Income Tax Withholding Methods*, for use in 2026 (Cat. No. 32112B,
  dated Dec 3, 2025) and for use in 2027 (dated Dec 2, 2026); IRS Publication 15 (Circular E), *Employer's Tax
  Guide*, for 2026 (Cat. No. 10000W, dated Dec 15, 2025) and for 2027.
- **Where from:** read on the IRS's own site on 2026-12-17, at the owner's request ("The TRS rates and the tax rates
  should be public info ... find out the exact source of truth for this data and use it as our source of truth").
  This is the one exception to the README's rule against reading a source from the web: the owner asked for it, and
  every figure was confirmed on a second official page (below).
  - 2026: `https://www.irs.gov/pub/irs-prior/p15t--2026.pdf`, `https://www.irs.gov/pub/irs-prior/p15--2026.pdf`
  - 2027: `https://www.irs.gov/pub/irs-pdf/p15t.pdf`, `https://www.irs.gov/pub/irs-pdf/p15.pdf` (these addresses always
    hold the newest edition; an older one moves to `irs-prior`)
- **The PDFs are not in this repository.** They are the IRS's publications. They were read as text through a web
  fetch, so no file was saved and no SHA-256 is recorded here. To check what was read, download the edition named
  above and compare it with the rows in `supabase/migrations/0257_payroll_official_rates.sql`.
- **Form W-4** itself was not read; the W-4 fields the withholding function takes are the ones Worksheet 1A names.

## What has been read, and where it is

| Fact | Where | Second official source | Used by |
|---|---|---|---|
| Worksheet 1A: annualize the wage; add Step 4(a); subtract Step 4(b) and, unless Step 2 is checked, $12,900 (married filing jointly) or $8,600 (any other status); find the row; divide by pay periods; subtract Step 3 credits per period; add Step 4(c). Pay periods per year: 2, 4, 12, 24, 26, 52, 260. | Pub 15-T (2026 and 2027), Section 1, Worksheet 1A | IR-2025-103 / Rev. Proc. 2025-32 (2026); IR-2026-133 / Rev. Proc. 2026-35 (2027) | `calc_federal_withholding` (0257) |
| A Form W-4 from 2019 or earlier: subtract $4,300 per allowance; "married" uses the married-jointly table, "single" and "married, but withhold at higher single rate" use the single table. | Pub 15-T, Worksheet 1A, lines 1h to 1k | the same | `calc_federal_withholding` |
| An employee who gives no Form W-4 is withheld as Single with no other entries. | Pub 15-T, Section 1 | Pub 15 (2026) | the `no_w4` review line in a run |
| The Annual Percentage Method tables for 2026 and 2027: married filing jointly, single or married filing separately, head of household; standard and Step 2 checkbox. 12 tables, typed into 0257 and checked by a test that each row starts where the one before it ends. | Pub 15-T, Section 1, the two tables after Worksheet 1A | the brackets and standard deductions in the Rev. Procs above | `tax_tables` rows `IRS-15T-2026`, `IRS-15T-2027` |
| Social Security: 6.2% each for employee and employer, on wages up to $184,500 (2026) and $192,300 (2027). Medicare: 1.45% each, no limit. | Pub 15 (2026), What's New and Reminders, pages 2 and 3; Pub 15 (2027), What's New | SSA, Contribution and Benefit Base, `https://www.ssa.gov/OACT/cola/cbbdet.html` | `calc_fica`; `tax_tables` rows `IRS-15-2026`, `IRS-15-2027` |
| Additional Medicare Tax: withhold 0.9% of Medicare wages over $200,000 paid to an employee in a calendar year, whatever the filing status; no employer match. | IRS, Questions and Answers for the Additional Medicare Tax, `https://www.irs.gov/ADMTfaqs` | IRS Tax Topic 560 | `calc_fica` |
| A state or local employee hired after March 31, 1986 is covered by Medicare whether or not the employer takes part in Social Security. | SSA, Mandatory Medicare Coverage, `https://www.ssa.gov/slge/mand_med_cov.htm` | Pub 15 (2026), section 218 agreements | why the MED line is always figured |
| The TRS member contribution is deducted pre-tax: as an employer pick-up under section 414(h)(2) it is not income-tax wages, but it is still Social Security and Medicare wages. | TRS, Member Contributions ("pre-tax") | the IRS page on 414(h)(2) pick-ups was read but its address was not saved: **confirm at the next check** | the TRS member share lowers federal withholding wages, not Medicare wages |
| Texas has no state personal income tax. | Texas.gov, Texas Taxes, `https://www.texas.gov/business-taxes/taxes` | Texas Legislative Council, *Texas Taxes: Overview and Glossary* (March 2013) | no state withholding line |

Each row's publisher, address, effective dates, second source, the date checked and the next check are stored in
`payroll_rate_sources` and shown on the Payroll screen.

## Not read yet

Form W-4 itself; Publication 15-T's wage bracket tables and the percentage method for manual systems (not used);
nonresident alien adjustments (not handled); the Additional Medicare and Social Security rules for tips, sick pay and
fringe benefits; Publication 15-B; the deposit schedule and Form 941 rules (PY-05 reports). Each stays UNVERIFIED —
LEGAL REVIEW REQUIRED where a screen depends on it.
