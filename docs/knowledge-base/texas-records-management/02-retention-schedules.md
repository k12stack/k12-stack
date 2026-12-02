# 02. Texas retention schedules

Version 1.0.0 · Last verified 2026-11-29

TSLAC publishes 12 local government retention schedules. A school district uses Schedule **SD** together with **GR** and, where it collects property taxes, **TX** (Schedule SD, Retention Note a). Other schedules may apply to particular functions. The district picks the set it follows when it declares compliance.

## Current editions
Source: [TSLAC Local Government Retention Schedules](https://www.tsl.texas.gov/slrm/localretention), read 2026-11-29 (Tier 2). Rule numbers from the [Texas Register, Dec. 19, 2025](https://www.sos.texas.gov/texreg/archive/December192025/Adopted%20Rules/13.CULTURAL%20RESOURCES.html) (Tier 1), effective December 25, 2025.

| Code | Schedule | Edition and effective date (per TSLAC) | Rule | Use in a school district | Status |
|---|---|---|---|---|---|
| **SD** | Records of Public School Districts | Third Edition, May 23, 2018 | 13 TAC §7.131 | Always | VERIFIED |
| **GR** | Records Common to All Local Governments | Revised Fifth Edition, April 17, 2016 | 13 TAC §7.126 | Always | VERIFIED |
| **TX** | Records of Property Taxation | Third Edition, April 3, 2011 | 13 TAC §7.134 | Districts that assess or collect taxes | VERIFIED (edition); series not captured |
| PW | Public Works and Other Government Services | Third Edition, June 30, 2026 | 13 TAC §7.127 | Possibly, for some facilities functions | REQUIRES REVIEW (applicability) |
| PS | Public Safety Agencies | Revised Fourth Edition, March 25, 2019 | 13 TAC §7.130 | Districts with their own police department | REQUIRES REVIEW (applicability) |
| EL | Elections and Voter Registration | Fourth Edition, September 1, 2020 | 13 TAC §7.135 | Board elections the district runs | REQUIRES REVIEW (applicability) |
| HR | Public Health Agencies | Second Edition, April 3, 2011 | 13 TAC §7.136 | Unlikely | REQUIRES REVIEW |
| UT | Utility Services | Second Edition, April 3, 2011 | 13 TAC §7.137 | Unlikely | REQUIRES REVIEW |
| CC, DC, LC, JC | County Clerks; District Clerks; Justice and Municipal Courts; Junior Colleges | various | §§7.128, 7.129, 7.133, 7.132 | No (CC Part 6 covers records of abolished county superintendent offices) | VERIFIED (SD introduction) |

**Edition-date discrepancy (REQUIRES REVIEW).** TSLAC's SD page says "Effective May 23, 2018." A copy of the SD figure published with the 2025 rulemaking reads "Effective May 20, 2018." Cite the edition as "Third Edition" and the rule as 13 TAC §7.131 until TSLAC confirms the date.

**Pending updates (REQUIRES REVIEW).** In late 2025 TSLAC's schedules page announced an informal comment period on draft updates to some schedules, open until December 1, 2025 (seen in a search snapshot). The page read on 2026-11-29 shows no such notice, and Schedule PW now shows a June 30, 2026 edition. Check the page for new SD, GR or TX editions at every update cycle ([GOVERNANCE.md](GOVERNANCE.md#schedule-update-procedure)).

## Adoption and compliance
| Requirement | Authority | Status |
|---|---|---|
| A district's records control schedule may not set a period shorter than the TSLAC schedule. | LGC §203.042(b); SD introduction | VERIFIED |
| "Unless these retention schedules have been adopted by your local government," the listed periods "may not be used for the destruction of your records." | TSLAC schedules page | VERIFIED (Tier 2) |
| The district certifies to TSLAC that it has a records control schedule (Gov't Code §441.169(4)). TSLAC describes this as a declaration of compliance on Form SLR 508 (or SLR 512 for elected officials). | Gov't Code §441.169; [TSLAC blog, Sept. 2025](https://www.tsl.texas.gov/slrm/blog/2025/09/lets-go-shopping-with-the-12-local-retention-schedules/) | VERIFIED (statute); REQUIRES REVIEW (form numbers seen in a search snapshot only) |
| Since September 1, 2019, local governments no longer file custom schedules with TSLAC for approval. They declare compliance with TSLAC's minimums and may keep records longer internally. | [TSLAC blog, May 2020](https://www.tsl.texas.gov/slrm/blog/2020/05/customizing-your-local-government-retention-schedule/) | REQUIRES REVIEW (Tier 2 article seen in a search snapshot) |

## Rules that apply to every series
From the Schedule SD introduction (13 TAC §7.131), read on TSLAC's SD page 2026-11-29. Status: VERIFIED (Tier 2 rendering of a Tier 1 rule).

1. **Minimums only.** No office may dispose of a listed record before its retention period expires.
2. **Any medium.** Periods apply to paper, microfilm and electronic records, including email, websites and electronic publications. Electronic records must stay readable, with any hardware or software needed, until the period ends.
3. **Social media.** Content created or received on social media may be a record and is retained by content and function.
4. **Calendar years from creation** unless the series says otherwise.
5. **Official record vs. copies.** The period applies to the official record, not convenience copies. The district decides which copy is official and which department keeps it.
6. **Holds.** A record may not be destroyed if any litigation, claim, negotiation, audit, public information request, administrative review or other action involving it has started, even if its period has expired or expires during the action. See [05](05-legal-holds.md).
7. **Bound volumes** count from the date of last entry.
8. **Records kept together** that cannot be separated take the longest period of their parts.
9. **Damaged records.** A badly damaged non-permanent record may be disposed of early. A damaged permanent record needs TSLAC's approval (Form SLR 501).
10. **AV** ("as long as administratively valuable") gives the district discretion to set its own period.
11. **SD prevails** over GR and TX when periods conflict (Retention Note a).
12. **Grant records (Retention Note b).** Many 5-year periods exist because federally funded subgrant records must be available for audit for 3 years after TEA's final expenditure report, which comes after districts report. If an audit questions an expenditure or a student's eligibility, keep all affecting records until the audit is settled.
13. **Edition markers.** An asterisk (*) marks a series that is new to the edition, has a changed period, or has a substantive change to its description or remarks.

## Retention terminology
Preserve these exactly. Do not translate them into dates.

| Code | Meaning (Schedule SD abbreviations) |
|---|---|
| PERMANENT | Never destroyed |
| AV | As long as administratively valuable |
| US | Until superseded |
| FE | Fiscal year end |
| CE | Calendar year end |
| LA | Life of asset |
| CFR / TAC | Code of Federal Regulations / Texas Administrative Code |

## How to read a series
Each series has a **record number** (for example SD3200-01a), a **title**, a **description**, a **retention period** and **remarks**. Lettered sub-series (a, b, c…) carry their own periods; the parent row may only be a heading. Remarks may cite the law that sets the period ("By law –", "By regulation –") or add a retention note with exceptions.

The structured data in [data/](data/README.md) keeps all five parts, flags group headings and withdrawn series, and marks rows where one retention cell covers several sub-items.

## Selected series school districts use most
All VERIFIED against TSLAC's web editions on 2026-11-29, and compared row by row with TSLAC's Word editions on 2026-12-02 (no retention period differs). The full list is in [data/retention-series.csv](data/retention-series.csv).

| Series | Title | Retention period | Notes |
|---|---|---|---|
| SD3200-01a | Academic records, grades 9–12 | PERMANENT. | 19 TAC §74.5 |
| SD3200-01b | Cumulative record, Pre-K–8 | Date of withdrawal + 5 years. | PERMANENT if the student earned 9–12 credit |
| SD3200-03 | Custody documents | Until the student is 18 or date of withdrawal + 2 years, whichever sooner. | Superseded court orders: AV |
| SD3225-02a | Records of requests and disclosures (parent, eligible student, school officials…) | Date records produced + 1 year. | FERPA, 34 CFR 99.32 (as cited) |
| SD3225-02b | Records of disclosures to any other party | Retain with the education records as long as they are maintained. | 34 CFR 99.32(a)(2); Family Code 58.0051(c) (as cited) |
| SD3250-02 | Special education student records | Cessation of services + 5 years, but see retention note (a). | Some data PERMANENT; notify before destruction |
| SD3250-03 | Special education classroom video and audio | 3 months. | TEC §29.022(e)–(e-1) (as cited) |
| SD3300-04 | Cumulative health record | Date of withdrawal + 7 years, or until the student's 21st birthday, whichever later. | 22 TAC 165.1(b) (as cited) |
| SD3325-02 | Grade books | 1 year after entry of grades in the academic achievement or cumulative record. | |
| SD3325-04 | Lesson plans | Until end of school year. | |
| SD3350-01a | DAEP removal, suspension, expulsion | 5 years. | |
| SD3350-01b | Other discipline | AV. | |
| SD3500-09b | School bus video with an incident | 30 days after incident resolved or verdict is rendered. | No-incident video (09a): AV |
| SD3575-05a | Teacher appraisal record | PERMANENT. | |
| SD3575-11 | Criminal history checks (school employees) | Must be destroyed 1 year after received or date information used for the authorized purpose, whichever sooner. | A maximum, not a minimum |
| GR1000-03a | Board minutes | PERMANENT. | |
| GR1000-26a / b / c | Correspondence: administrative / general / routine | 4 years / 2 years / AV | Retained by content, including email |
| GR1000-31 | Litigation case files | AV after the case ends (see text). | |
| GR1000-34a / b | Public Information Act requests: released / exempted | Fulfilled or withdrawn + 1 year / Exemption notice + 2 years | |
| GR1000-40b | Records disposition documentation | PERMANENT. | Destruction logs |
| GR1025-26a | Accounts payable (school districts) | FE of date of final payment + 5 years for school districts… | |
| GR1050-12 | Employee service records | Date of separation + 75 years. | |
| GR1075-16a | Construction project records | LA + 10 years. | |
| GR1075-42 | E-Rate records | FE + 10 years. | 47 CFR 54.516 (as cited) |

**Series that set a maximum.** SD3575-11 (criminal history) and SD3350-03 (law enforcement arrest notifications, "Destroy at the end of the school year") require destruction. Software must treat these as deadlines to destroy, still subject to holds and still requiring human approval.
