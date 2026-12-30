# Payroll and new hires: the rules used, for counsel

Every legal rule the software applies when it figures a check, takes an order from pay, or takes in a new hire's papers. Read this with a payroll
CPA or the district's counsel before any of it is used for real people.

**Nothing here is confirmed by counsel.** A developer read each source on the date shown. In a real district all of it is off: W-4s are not taken,
orders are kept but not taken from pay, and W-2 copies are not given, until K12 Stack opens the lock in a release (`_real_numbers_open()`, 0606) and
the district then turns on its own setting (`payroll_w4_rules`, `payroll_order_rules`). A demo or practice district uses it now, on made-up people.

Figures that change with the year are rows with their source: `tax_tables`, `trs_rates`, `payroll_order_limits`, `payroll_rate_sources`.

## Federal income tax from a W-4 (0860)

| Rule in plain words | Where in the code | Source | Read |
|---|---|---|---|
| With no W-4 on file, withhold as Single with no other entries | `_w4_for`, `calc_federal_withholding` | [IRS Publication 15-T (2027), Introduction](https://www.irs.gov/pub/irs-pdf/p15t.pdf) | Dec 29, 2026 |
| The tax for each check: Worksheet 1A and the yearly tables | `calc_federal_withholding`, `tax_tables` | [IRS Publication 15-T (2027)](https://www.irs.gov/pub/irs-pdf/p15t.pdf) | Dec 29, 2026 |
| The questions on the form, the exempt box, the words above the signature | `file_w4`, `my_w4` | [IRS Form W-4 (2027)](https://www.irs.gov/pub/irs-pdf/fw4.pdf) | Dec 29, 2026 |
| A new form is in use by the first pay period ending on or after the 30th day after it came in | `file_w4` | [IRS Topic no. 753](https://www.irs.gov/taxtopics/tc753) | Dec 29, 2026 |
| A claim to be exempt lasts one year and ends February 15 of the next, or the next business day | `_w4_exempt_until`, `_w4_for` | [IRS Topic no. 753](https://www.irs.gov/taxtopics/tc753) | Dec 29, 2026 |
| After an IRS letter that sets the withholding, a form from the employee that lowers the tax is not used | `file_w4` | [IRS Topic no. 753](https://www.irs.gov/taxtopics/tc753) | Dec 29, 2026 |
| Keep W-4s at least four years. Nothing here deletes one | `tax_elections` | [IRS Publication 15 (2027), Recordkeeping](https://www.irs.gov/pub/irs-pdf/p15.pdf) | Dec 29, 2026 |

## Orders taken from pay (0861, 0862)

| Rule in plain words | Where in the code | Source | Read |
|---|---|---|---|
| Child and medical support together: at most half of disposable earnings | `payroll_order_limits` (`support`), `_payroll_orders` | [Tex. Fam. Code 158.009, 158.207](https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm); [the Attorney General's order form](https://www.texasattorneygeneral.gov/sites/default/files/files/child-support/forms/TAC55-118b.pdf) | Dec 30, 2026 |
| Disposable earnings for support: pay less taxes, TRS, union dues, and health and disability cover | `_payroll_orders`, `deduction_codes.order_counts` | [Tex. Fam. Code 101.010](https://tcss.legis.texas.gov/resources/FA/htm/FA.101.htm) | Dec 30, 2026 |
| Several support orders over the limit: equal amounts to each one's current support, then equal amounts to past-due support | `_even_split`, `_payroll_orders` | [Tex. Fam. Code 158.207(b), 158.302](https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm) | Dec 30, 2026 |
| Support comes before every other order | `_payroll_orders` | [Tex. Fam. Code 158.008](https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm) | Dec 30, 2026 |
| Except a federal tax levy dated before the support judgment | `_payroll_orders` | [26 U.S.C. 6334(a)(8)](https://www.law.cornell.edu/uscode/text/26/6334) | Dec 30, 2026 |
| Support is sent by the second business day after the pay date, naming each employee, case and date | `_order_due`, `payroll_owed` | [Tex. Fam. Code 158.203](https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm) | Dec 30, 2026 |
| Before a lump sum of $500 or more, tell the Attorney General. When someone leaves, tell them within 7 days | Notes on the run (`order_lump_sum`, `order_left`) | [Tex. Fam. Code 158.215, 158.211](https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm) | Dec 30, 2026 |
| Other debts: at most the lesser of 25% of disposable earnings, or what is over 30 times the federal minimum wage. Support already taken counts against it | `payroll_order_limits` (`other`), `_payroll_orders` | [15 U.S.C. 1673](https://www.law.cornell.edu/uscode/text/15/1673); [DOL Fact Sheet 30](https://www.dol.gov/agencies/whd/fact-sheets/30-cppa); [DOL Field Operations Handbook, ch. 16](https://www.dol.gov/whd/FOH/FOH_Ch16.pdf) | Dec 30, 2026 |
| Texas lets courts take current wages only for support and spousal maintenance | The words beside "Another court order or debt" | [Tex. Const. art. XVI, sec. 28, a copy](https://law.counselstack.com/constitution/tx/XVI/28) | Dec 30, 2026 |
| Chapter 13: pay may be sent to the trustee, with no 25% limit. Collecting older debts waits while the case is open; support does not | `_payroll_orders` (`order_stayed`) | [11 U.S.C. 1325(c)](https://www.law.cornell.edu/uscode/text/11/1325); [11 U.S.C. 362](https://www.law.cornell.edu/uscode/text/11/362) | Dec 30, 2026 |
| Tax levy: everything over the IRS's exempt amount. With no statement from the employee, married filing separately with no dependents | `_levy_exempt`, `payroll_order_limits` (`levy`) | [26 U.S.C. 6334(d)](https://www.law.cornell.edu/uscode/text/26/6334); [IRS Publication 1494 (2027)](https://www.irs.gov/pub/irs-pdf/p1494.pdf); [IRS on wage levies](https://www.irs.gov/businesses/small-businesses-self-employed/information-about-wage-levies); [IRM 5.11.5](https://www.irs.gov/irm/part5/irm_05-011-005) | Dec 30, 2026 |
| Defaulted federal student loan: at most 15% of disposable pay after health premiums, never below 30 times the minimum wage, and behind earlier orders | `payroll_order_limits` (`student_loan`), `_payroll_orders` | [34 CFR 34.3, 34.19, 34.20](https://www.ecfr.gov/current/title-34/subtitle-A/part-34); [20 U.S.C. 1095a](https://uscode.house.gov/us/usc/t20/s1095a/) | Dec 30, 2026 |

## What a pay or deduction code does (0863)

| Rule in plain words | Where in the code | Source | Read |
|---|---|---|---|
| Before-tax 403(b), 457(b) and 401(k) pay lowers income tax wages, not Social Security or Medicare wages. Roth pay lowers neither | `deduction_codes.reduces_medicare`, `set_code_flags`, `_code_starters` | [IRS, retirement plan contribution questions](https://www.irs.gov/retirement-plans/retirement-plan-faqs-regarding-contributions-are-retirement-plan-contributions-subject-to-withholding-for-fica-medicare-or-federal-income-tax) | Dec 30, 2026 |
| W-2 boxes 1, 3, 5, 10 and 12 | `_w2_rows`, `set_code_flags` | [IRS General Instructions for Forms W-2 and W-3 (2026)](https://www.irs.gov/instructions/iw2w3) | Dec 30, 2026 |
| Health cover, flexible spending, dependent care and a health savings account through a cafeteria plan lower all three | `_code_starters` | [IRS, cafeteria plan questions for governments](https://www.irs.gov/government-entities/federal-state-local-governments/faqs-for-government-entities-regarding-cafeteria-plans) | Dec 30, 2026 |
| Those do not lower TRS pay. Overtime paid as worked counts for TRS; comp time paid out does not | `_code_starters` | [TRS of Texas, creditable compensation](https://trs.texas.gov/employers/compensation/creditable-compensation) | Dec 30, 2026 |

The starter list is a draft a person accepts. **It has not been checked by counsel or a CPA**, and the screen says so. A real district names who confirmed it.

## Employees' own W-2 figures (0865)

| Rule in plain words | Where in the code | Source | Read |
|---|---|---|---|
| Employee copies are due by January 31, or the next business day. The number on them may be shortened to four digits | `give_w2_copies`, `w2_paper` | [IRS General Instructions for Forms W-2 and W-3 (2026)](https://www.irs.gov/instructions/iw2w3) | Dec 30, 2026 |
| A copy may be given only on screen when the employee agreed to that first | The words at the foot of the page. K12 Stack does not take that agreement, so the paper form is still owed | [IRS Publication 1141](https://www.irs.gov/pub/irs-pdf/p1141.pdf) | Dec 30, 2026 |

## Read, and not built

- The $10 a month an employer may keep for each support order (Tex. Fam. Code 158.204).
- The limits on spousal maintenance (Tex. Fam. Code ch. 8). One entered as "Another court order or debt" uses the federal 25% limit, which may be wrong for it.
- The full steps for a lump sum (Tex. Fam. Code 158.215). The run only says to call first.
- The Texas order's own rule that health insurance is taken before other support (Attorney General, 1 TAC 55.120). Medical support in dollars is part of current support here.
- Taking an employee's agreement to get the W-2 only on screen.

## Could not be opened, so nothing rests on it

- The Constitution and Statutes site of the State of Texas (statutes.capitol.texas.gov) returned only its front page. The Family Code was read on the State's copy at tcss.legis.texas.gov, and article XVI on a private copy. Check article XVI, section 28 on the State's own site.
- The Attorney General's employer questions page, and its child support portal.
- 34 TAC 25.22 (what TRS counts as pay). TRS's own page was used.
- The part of IRS Publication 15-A on electronic W-2s.

## Questions for counsel or a CPA

1. While a bankruptcy order is in effect, a levy, a student loan and other debts are not taken. Is that right for each kind of case, and for debts that came after it was filed?
2. A levy goes ahead of support when the district received it on or before the date of the earliest support order. If either date is missing, the run stops until it is entered. Is that the comparison the law wants?
3. Should "Another court order or debt" exist at all in Texas, beyond spousal maintenance and orders from other states?
4. Which deductions does the district require, and so count as "Dues or required" before a limit is figured?
5. Which earnings count for TRS: substitute pay, extra duty and one-time adjustments are left unanswered on purpose.
6. Real pay stays off until the chief over Payroll signs a run that matches the old system with no difference at all. May a difference that is explained be accepted?
7. May the page of W-2 figures ever take the place of the paper form?
