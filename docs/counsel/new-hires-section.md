# New hires

Part of the paper for counsel. It joins `payroll-and-new-hires.md`. Everything below was read in December 2026 by the people who built it. **None of it is
confirmed by counsel.** Until a lawyer has read it, the I-9, the W-4 filled in here and the State's list of new hires stay off in every real district
(`_real_newhire_open()` in migration 0870 says no, and only a new migration can change it). Demo and practice districts have them on, with made-up people.

## What it does

- **My papers** (website and phone): each new hire sees their own list, from before the first day. The W-4, their part of the I-9, the numbers Payroll needs, where
  their pay goes, and the district's own documents to sign. The person signs each one. Nothing signs for anyone.
- **New hires** (Human Resources): what each person has done, what is late, and whose turn it is.
- **I-9 forms**: opened only by the people the head of Human Resources names. Every opening is written down.
- **Personnel files**: documents by person, with who may see each kind, and every opening written down. No I-9 and no medical paper goes in.
- **To report to the State**: who, by when, and when the district did it. K12 Stack makes no file and sends nothing.

## The rules used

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

## Rules that could not be opened, so nothing is built on them

- **The Form I-9 itself, its instructions, and the pages on Supplement B and receipts.** uscis.gov refused them here. The boxes, lists and dates come from the
  handbook, and the sentence a person signs is ours. An electronic form may not change the form's names, content or order, so somebody has to
  lay the two side by side before any real use.
- **The State's layout for a new hire file** (`layout_reporting_specs.pdf` on portal.cs.oag.state.tx.us, named at
  https://employer.oag.texas.gov/s/new-hire-internet-upload-instructions). It did not answer on Dec 29 or 30. No layout was guessed and no file is made.
- **Texas rules on what a personnel file holds, who may ask for it and how long it is kept.** Not read. Each kind of document has no keep time until the district sets one.

## Questions for counsel

1. Is our sentence for each I-9 signature good enough, or must the government's own words be on the screen?
2. Business days are counted as Monday to Friday with no holidays taken out, so a date here is never late but may be early. Is that right for a district that works other days?
3. Is typing one's full name, after answering that the words were read, a signature under 8 CFR 274a.2(h)?
4. A document's number is sealed and shown by its last four. An inspector may ask for the whole form. Should the people named be able to print one?
5. Someone who helped the new hire fill in section 1 signs Supplement A on paper today. Is that acceptable beside an electronic form?
6. The first day a substitute or a coach on a stipend earns pay: does the 20-day report count from the first job, or from the day they join the pool? The list uses the day they join.
7. How long is each kind of personnel document kept, and which may an employee, a supervisor or the public ask to see?
