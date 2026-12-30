# Updating the payroll rates

Payroll figures federal withholding, Social Security, Medicare and TRS only from rates a migration loads. Nobody types a
rate into a screen. Every rate row points to a row in `payroll_rate_sources` that names its publisher, document,
address, effective dates, the second official page it was confirmed on, the day it was checked, the next check and who
checks. The Payroll screen shows that table under "Where the rates come from".

**Who checks:** the Director of Payroll, on the next-check dates below. The task is reading two official pages and
opening a pull request; a developer writes the migration from the template at the end.

## When each rate changes, and where to read it

| Rate | Next check | Read it on | Confirm it on |
|---|---|---|---|
| TRS contribution rates for the next school year (effective with pay on or after September 1) | July 1 each year; again in August if not posted | TRS of Texas, Reporting Contribution Rates, `https://trs.texas.gov/employers/contribution-resources/rates` | TRS, Member Contributions page; the TRS employer newsletter |
| Social Security wage base for next year | October 31 (SSA announces it in October) | SSA, Contribution and Benefit Base, `https://www.ssa.gov/OACT/cola/cbbdet.html` | the next Publication 15, What's New |
| Federal withholding tables for next year (Pub 15-T) | December 15 (usually posted early December) | IRS, Publication 15-T, `https://www.irs.gov/pub/irs-pdf/p15t.pdf` | the IRS news release on the year's inflation adjustments and its Revenue Procedure |
| Medicare and Additional Medicare | December 15 | Publication 15, What's New | IRS Tax Topic 560 |
| What a tax levy leaves, and the limits on orders (`payroll_order_limits`) | December 15 | IRS, Publication 1494, `https://www.irs.gov/pub/irs-pdf/p1494.pdf`; DOL Fact Sheet 30 if the minimum wage changes | 26 U.S.C. 6334(d) worked by hand |
| Texas state income tax (none) | only if the law changes | Texas.gov, Texas Taxes | Texas Legislative Council |

TEA does not set any of these. Its minimum salary schedule matters only for the TRS statutory minimum, which payroll
does not figure yet.

## What happens if nobody updates them

A pay run dated in a year or school year with no rate is **blocked**, never guessed. The message says the publisher has
not published it yet (with the date it was checked and the next check), or that it is not loaded and needs a migration.
The payroll database tests also fail once the loaded years run out (TRS: pay dates from September 1, 2027; IRS: from
January 1, 2028), so CI turns red before a district does.

## The steps

1. Read the new figures on the publisher's page and confirm each on the second page in the table above.
2. Copy the new tables exactly. For Pub 15-T, copy the twelve Annual Percentage Method tables (three filing statuses,
   standard and Step 2 checkbox) and the Worksheet 1A amounts (line 1g, the $4,300 allowance, pay periods).
3. Open a pull request with a new migration from the template below. Mark the old source row's `next_check` null and
   set the new row's `next_check` to the next date in the table above.
4. Run `core/tests/run.sh stacks/payroll/tests/payroll.test.sql`. The bracket check fails if a row was mistyped.
5. A migration applies only on the owner's typed yes, like every other.

## Template

```sql
-- NNNN_payroll_rates_YYYY.sql: <what changed>, read <date> on <address>, confirmed on <second address>.
insert into payroll_rate_sources (id, kind, covers, status, publisher, document, edition, url, where_in,
                                  effective_from, effective_to, confirmed_by, checked, next_check, note) values
  ('TRS-2027-28', 'trs', '2027-28', 'published', 'Teacher Retirement System of Texas', 'Reporting Contribution Rates FY2018-Present',
   'Fiscal year 2027-28', 'https://trs.texas.gov/employers/contribution-resources/rates', '<where on the page>',
   '2027-09-01', '2028-08-31', '<second page and what it says>', '<date read>', null, null)
on conflict (id) do update set status = excluded.status, edition = excluded.edition, where_in = excluded.where_in,
  effective_from = excluded.effective_from, effective_to = excluded.effective_to, confirmed_by = excluded.confirmed_by,
  checked = excluded.checked, next_check = excluded.next_check, note = excluded.note;
insert into trs_rates (school_year, member_rate, employer_rate, member_care_rate, employer_care_rate, state_rate, federal_care_rate,
                       pension_surcharge_rate, care_surcharge_monthly, effective_from, effective_to, source_id, source_ref, verified)
values ('2027-28', <rates as published>, '2027-09-01', '2028-08-31', 'TRS-2027-28', '<document, year>', '<date read>');
-- and a TRS-2028-29 row marked 'not_published' with its next check.
```
