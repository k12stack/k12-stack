# Educator appraisal: sources and requirements

Reference for the Elevate Stack (`stacks/elevate`). It says where each rule comes from, whether it is in effect, what
was actually read, and what the system does about it. The same list is in the database as `elv_sources` (0186) and on
the stack's Rules screen. **Not legal advice. No attorney has reviewed it.**

Rules for whoever changes this file or the stack:
1. Take requirements only from the statute, the adopted rule, or the agency's own publication. A news report or a
   vendor's page can point at a source; it is never the source.
2. Keep five things apart and label which is which: a **statute**, an **adopted rule in effect**, a **proposed rule**,
   **agency guidance**, and **district policy**.
3. A proposed rule requires nothing. It is shown as proposed and no count, gate or screen depends on it.
4. Where a source was not read, write "Not read. Pause and confirm" and build nothing from it. Never fill the gap from
   memory.
5. When a rule is adopted or a rubric is finalized, change the library by migration (a new row or a new version; never
   an edit to a version districts have adopted), update this file, and date the change in the log at the bottom.

## What is in effect, what is proposed (as of 2026-12-09)

| Source | Kind | Standing | Applies to | Read? | What Elevate does |
|---|---|---|---|---|---|
| Educ. Code §§ 21.351–21.356 | Statute | In effect | Teachers, administrators, principals, counselors | **Read in full, 2026-12-09**, with history lines | Baseline rules R-TX-APR (TX-2026.12.1): no deficiency solely for referrals, the written copy, the second appraisal or rebuttal, classroom teaching only, administrators every year and the 15-month check, confidentiality and its two releases |
| 19 TAC ch. 150, subch. AA, §§ 150.1001–150.1008 | Adopted rule | In effect (150.1001 as amended Oct. 4, 2026) | T-TESS (150.1007: local alternatives) | **Read in full, 2026-12-09**, TEA's copy in effect | Counted for T-TESS (0191): calendar, orientation, the goal-setting plan, the 45-minute observation, every conference date, responses and second appraisals, the less-frequent option |
| 19 TAC § 150.1001(g) | Adopted rule | In effect (adopted, Sept. 25, 2026 Texas Register) | Pilot systems TEA identifies | Read in full | A pilot framework is approved only with the district's record; its dates are the commissioner's and are not counted |
| 19 TAC ch. 150, subch. BB, §§ 150.1021–150.1028 | Adopted rule | In effect | Principals; 150.1028 other campus administrators | **Read in full, 2026-12-09** | T-PESS adoptable with the 150.1022(e) levels; the 150.1023 year; adapted frameworks for other campus administrators (0193) |
| 19 TAC ch. 150, subch. CC, § 150.1031 | Adopted rule | In effect | Superintendents | Title only | Not built |
| 19 TAC ch. 150, subch. DD, §§ 150.1041–150.1043 | Adopted rule | In effect (Apr. 19, 2026) | Teacher Incentive Allotment | **Read in full, 2026-12-09** | The designation workspace (0196): the standards read from the baseline, records apart from appraisals |
| Texas Register, Dec. 4, 2026: 19 TAC §§ 150.1001–150.1005, 150.1007 | **Proposed rule** | **Proposed.** Comments reported open to Jan. 4, 2027 | T-TESS | Issue contents only; the proposed text was **not read** | **Nothing.** Shown as proposed on the Rules screen |
| TEA, To the Administrator Addressed, Nov. 12, 2026 | Agency letter | Guidance | Districts using T-TESS | Whole letter page | The three-year timeline on the Rules screen; T-TESS 2 held as a pilot |
| Teach for Texas: T-TESS rubric | Agency resource | In effect | T-TESS | Names of 4 domains, 16 dimensions, 5 levels | In the library as `ttess` |
| Teach for Texas: T-TESS 2 Pilot Rubric | Agency resource | Pilot | 2026–27 pilot systems | Names of domains, dimensions, indicators, levels | In the library as `ttess2-pilot` |
| T-PESS: Texas Principal Standards | Agency resource | In effect | T-PESS | Names of 5 standards and their indicators | In the library as `tpess-150` with the levels of 150.1022(e) (0193); the first entry, `tpess`, stays unadoptable |
| TSLAC Schedule SD, item SD3575-05 | Retention schedule | In effect | Performance appraisal records | Verified in the records knowledge base | Records classified under 05a to 05f when an appraisal or plan closes (0198); no destruction date computed |

## TEA's November 12, 2026 letter (the required input)
Read at https://tea.texas.gov/taa-letters/t-tess-2-update-and-implementation-survey on 2026-12-09.
- T-TESS 2 updates T-TESS to match the 2025 revision of the educator standards.
- **2026–27**: pilot implementation, planning and statewide preparation. Fifteen school systems are piloting.
- **2027–28**: the recommended implementation year for systems adopting T-TESS 2.
- **2028–29**: full statewide transition.
- Certification: the letter describes a *proposed* model (an asynchronous prerequisite course, two days of appraiser
  training, an exam) and says it may be adjusted. During statewide rollout it is at no cost for administrators and
  appraisers currently certified in T-TESS.
- Districts were asked to complete an implementation survey by December 10, 2026, talk with stakeholders about the
  2027–28 timeline, plan with their ESC, and identify the appraisers who will need certification.
- The letter says nothing about observation or conference rules, rule adoption, or T-PESS. The pilot rubric is "still
  being refined".

What follows for the build:
- T-TESS and T-TESS 2 are **two frameworks, each with its own versions**, standing side by side. A district may hold
  both. Nothing converts one into the other.
- Until a rule that opens T-TESS 2 to every district is **adopted**, only a pilot system approves it. A district that
  is preparing can draft it, read it beside T-TESS, and record which appraisers hold which authorization.
- The appraiser authorization record is free text with dates, not a fixed list of certificates, because the
  certification model is still proposed.
- When the final rubric is published it enters the library as a **new version**. The pilot version stays as it is for
  any pilot district that appraised under it.

## The December 4, 2026 proposal
The Texas Register's contents for that issue list proposed amendments to 19 TAC §§ 150.1001–150.1005 and 150.1007.
The text was not read. News reports describe changes to observation length, the pre-conference, appraiser training and
a district appraisal lead; **none of that is in Elevate**, and none goes in until the adopted text is read. Open item
for the next reading: the adoption notice, expected after the comment period.

## Open questions (pause and confirm)
- **How many dimensions T-TESS 2 has.** Eleven were found in the pilot rubric as read (D1.A–C, D2.A–C, D3.A–B,
  D4.A–C). Other descriptions say twelve. The library holds what was read and says so.
- **Working days.** The rules count them and do not define them. Elevate counts the instruction and staff days of the
  district's instructional calendar, shared by every module (decision D14).
- **The manner the commissioner prescribes** for the 150.1008(b) summary was not read. The summary is a draft.
- **The commissioner's counselor form** (Educ. Code 21.356) was not read.
- **A coaching visit that was never part of an appraisal**: no SD3575-05 subseries describes it. The default rules for
  an unscheduled record apply (LGC §202.001(a)(3); Gov't Code §441.169(3)): kept until 10 days' notice to TSLAC and a
  person's approval.
- **The December 4, 2026 proposal.** Read the adopted text when it is adopted, and publish a new baseline version.
- **Attorney review.** No Texas school attorney has reviewed any reading here. The readings are not legal advice (P4).

## Change log
- 2026-12-09: first reading. Sources above entered as `elv_sources`; three frameworks entered as `elv_library` (0186).
- 2026-12-09: second reading. 19 TAC ch. 150 subch. AA, BB and DD and Educ. Code 21.351-21.356 read in full; 57 rules
  added to the legal baseline as TX-2026.12.1 (0190) from `docs/knowledge-base/legal-governance/data/appraisal_procedures.py`;
  T-PESS levels read (0193); SD3575-05 attached to Elevate's records (0198).
