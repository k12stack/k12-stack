# Payroll and new hires: the rules used, for counsel

Every legal rule the software applies when it figures a check, takes an order from pay, or takes in a new hire's papers. Read this with a payroll
CPA or the district's counsel before any of it is used for real people.

**Nothing here is confirmed by counsel.** A developer read each source on the date shown. In a real district all of it is off: W-4s are not taken,
orders are kept but not taken from pay, and W-2 copies are not given, until K12 Stack opens the lock in a release (`_real_numbers_open()`, 0606) and
the district then turns on its own setting (`payroll_w4_rules`, `payroll_order_rules`). The same lock holds real pay itself (0876). A demo or practice district uses it now, on made-up people.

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

## New hires

Part of the paper for counsel. It joins `payroll-and-new-hires.md`. Everything below was read in December 2026 by the people who built it. **None of it is
confirmed by counsel.** Until a lawyer has read it, the I-9, the W-4 filled in here and the State's list of new hires stay off in every real district
(`_real_newhire_open()` in migration 0870 says no, and only a new migration can change it). Demo and practice districts have them on, with made-up people.

### What it does

- **My papers** (website and phone): each new hire sees their own list, from before the first day. The W-4, their part of the I-9, the numbers Payroll needs, where
  their pay goes, and the district's own documents to sign. The person signs each one. Nothing signs for anyone.
- **New hires** (Human Resources): what each person has done, what is late, and whose turn it is.
- **I-9 forms**: opened only by the people the head of Human Resources names. Every opening is written down.
- **Personnel files**: documents by person, with who may see each kind, and every opening written down. No I-9 and no medical paper goes in.
- **To report to the State**: who, by when, and when the district did it. K12 Stack makes no file and sends nothing.

### The rules used

| Rule in plain words | Where in the code | Source, read Dec 29, 2026 | Counsel |
|---|---|---|---|
| A new employee is asked for a signed Form W-4 | `_hire_papers`, `_paper_mine` (0870), `file_w4` (0860) | IRS Publication 15, https://www.irs.gov/publications/p15 | Not confirmed |
| I-9 section 1 is filled in and signed by the first day of work, and never before the offer is accepted | `_hire_papers`, `i9_section1` | 8 CFR 274a.2(b)(1)(i), https://www.law.cornell.edu/cfr/text/8/274a.2; USCIS handbook M-274, https://www.uscis.gov/book/export/html/59502 | Not confirmed |
| Section 2 is signed within three business days of the first day: a Monday start is due by Thursday | `_weekdays_after`, `i9_section2` | 8 CFR 274a.2(b)(1)(ii), as above; M-274 4.0, https://www.uscis.gov/i-9-central/form-i-9-resources/handbook-for-employers-m-274/40-completing-section-2-employer-review-and-verification | Not confirmed |
| A job of less than three business days: section 2 by the first day, and no receipts | `i9_section2` | 8 CFR 274a.2(b)(1)(iii); M-274 4.0 and 4.4 | Not confirmed |
| One paper from List A, or one from List B and one from List C | `_i9_docs`, `i9_section2` | M-274 13.0, https://www.uscis.gov/i-9-central/form-i-9-resources/handbook-for-employers-m-274/130-acceptable-documents-for-verifying-employment-authorization-and-identity | Not confirmed |
| The employer never says which papers to show, and never asks for more than the form needs | `_paper_mine`, the words on both screens | M-274 4.0; 8 U.S.C. 1324b(a)(6), https://www.justice.gov/crt/form-i-9-and-e-verify | Not confirmed |
| A receipt stands for a lost, stolen or damaged paper for 90 days | `i9_section2`, reminders in 0872 | 8 CFR 274a.2(b)(1)(vi) | Not confirmed |
| Permission to work that ends is looked at again by that day. Never for a citizen or noncitizen national, and never because a U.S. passport, a Permanent Resident Card or a List B paper ran out | `_i9_again`, `i9_supplement_b` | 8 CFR 274a.2(b)(1)(vii); M-274 6.0 | Not confirmed |
| Someone hired again within three years of the form may use Supplement B | `i9_supplement_b` | M-274 6.0; https://www.uscis.gov/i-9-central/form-i-9-resources/questions-and-answers | Not confirmed |
| The form is kept three years from the hire or one year after the last day, whichever is later | `_i9_keep_until` | 8 CFR 274a.2(b)(2)(i); M-274 10.0, https://www.uscis.gov/i-9-central/form-i-9-resources/handbook-for-employers-m-274/100-retaining-form-i-9 | Not confirmed |
| The form is used only for the immigration law it is for | `i9_people`, `_i9_may` | 8 U.S.C. 1324a(b)(5), https://www.law.cornell.edu/uscode/text/8/1324a | Not confirmed |
| An electronic form: only authorized people, a record of each change, a signature with a step that says the words were read | `hr_file_opens`, `i9_parts`, `i9_section1` | 8 CFR 274a.2(e) to (h) | Not confirmed |
| The Social Security number box is optional unless the district uses E-Verify | It is not collected on the I-9 here | M-274 part 3 | Not confirmed |
| Medical papers are kept on their own forms, in their own files | `_kept_apart`, `personnel_file_add` (0873) | 29 CFR 1630.14, https://www.law.cornell.edu/cfr/text/29/1630.14 | Not confirmed |
| Each new hire and rehire is reported to the State within 20 calendar days of the first day of paid work | `_hire_report_start` (0874) | 1 Tex. Admin. Code 55.303, https://regulations.justia.com/states/texas/title-1/part-3/chapter-55/subchapter-i/section-55-303; https://texasattorneygeneral.gov/child-support/employers/new-hire-reporting | Not confirmed |
| Newly hired means never worked here, or away at least 60 days in a row | `_hire_report_start` | Tex. Fam. Code 234.101, https://texas.public.law/statutes/tex._fam._code_section_234.101 | Not confirmed |
| The report holds the person's name, address, Social Security number and first day, and the district's name, address and federal number | `_hire_report_has`, which says only yes or no | 1 Tex. Admin. Code 55.303, and the State's Form 1856e | Not confirmed |
| A penalty of up to $25 for each new hire knowingly not reported, and up to $500 where the two agree not to | Not on a screen | Tex. Fam. Code ch. 234, https://tcss.legis.texas.gov/resources/FA/htm/FA.234.htm | Not confirmed |

### Rules that could not be opened, so nothing is built on them

- **The Form I-9 itself, its instructions, and the pages on Supplement B and receipts.** uscis.gov refused them here. The boxes, lists and dates come from the
  handbook, and the sentence a person signs is ours. An electronic form may not change the form's names, content or order, so somebody has to
  lay the two side by side before any real use.
- **The State's layout for a new hire file** (`layout_reporting_specs.pdf` on portal.cs.oag.state.tx.us, named at
  https://employer.oag.texas.gov/s/new-hire-internet-upload-instructions). It did not answer on Dec 29 or 30. No layout was guessed and no file is made.
- **Texas rules on what a personnel file holds, who may ask for it and how long it is kept.** Not read. Each kind of document has no keep time until the district sets one.

### Questions for counsel

1. Is our sentence for each I-9 signature good enough, or must the government's own words be on the screen?
2. Business days are counted as Monday to Friday with no holidays taken out, so a date here is never late but may be early. Is that right for a district that works other days?
3. Is typing one's full name, after answering that the words were read, a signature under 8 CFR 274a.2(h)?
4. A document's number is sealed and shown by its last four. An inspector may ask for the whole form. Should the people named be able to print one?
5. Someone who helped the new hire fill in section 1 signs Supplement A on paper today. Is that acceptable beside an electronic form?
6. The first day a substitute or a coach on a stipend earns pay: does the 20-day report count from the first job, or from the day they join the pool? The list uses the day they join.
7. How long is each kind of personnel document kept, and which may an employee, a supervisor or the public ask to see?
