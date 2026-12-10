# Decision 0008: the Elevate Stack

2026-12-09. Defaults taken so the build could start; the open items are the owner's.

## Taken
- **D1. It is the instructional effectiveness backbone, not an HR application** (the owner's instruction). Suggested
  under the Chief Academic Officer. Human Resource is told that an appraisal closed, never what it said.
- **D2. A person judges; software keeps the record.** No rule and no model observes, rates, or decides anything about
  employment. No composite, total or overall score is computed or stored. A test checks the tables.
- **D3. Proposed is not effective.** A proposed rule is shown as proposed and enforces nothing. T-TESS 2 is a gated
  pilot until an adopted rule opens it; the rules proposed on December 4, 2026 changed nothing in the build.
- **D4. Read or not counted.** A count, date or gate comes only from a source that was read, with the date. Nothing
  from 19 TAC chapter 150 or the Education Code is counted yet, because their text was not read in this build.
- **D5. Frameworks are data; the State's are global.** `elv_sources` and `elv_library` are universal data outside the
  wall, written only by migrations. A district's copy, its governance record and its appraisals are behind the wall.
- **D6. The State's descriptor text is not copied into the library.** Names of domains, dimensions and indicators
  are. A district loads descriptors from the published rubric into its draft before approving it.
- **D7. Approved means sealed.** A second person approves; the structure is fingerprinted; a trigger refuses edits;
  an appraisal keeps its framework version.
- **D8. Coaching is not appraisal** unless the district's setting allows it and the appraiser marks one visit, with a
  reason the employee sees. Default: never.
- **D9. A rating rests on evidence the employee can see.** The server refuses a rating with no appraisal evidence
  filed under that dimension.
- **D10. Trends are for groups.** Never a person, never a group under the district's setting, never a ranking.
- **D11. It works with no AI.** The feedback check is plain rules. A model comes later, behind Core's `ai_check`.
- **D12. Sample data is labelled; no real educator's record is used anywhere in the build.**

## Open (the owner's)
- **P0. Order of work.** Public Information has phases 7 to 10 unbuilt, Governance 6 and 7, Energy 5 to 7. One work
  order at a time: opening this one pauses them. Taken as read from "add it to K12stack.org".
- **P1. The name.** "Elevate Stack" in the catalog, tagged "Instructional effectiveness". The directive's product name
  is K12 Stack Elevate and its tagline is on the overview. Default: keep.
- **P2. Live from the first built phase**, as Governance and Public Information were. Default: yes.
- **P3. Appraisal law into the legal baseline.** The sources are in `elv_sources` now and the citations are listed as
  known gaps in `core/tests/rule_coverage.baseline.json`. Moving them into the baseline is a new baseline version by
  the knowledge base's procedure, after the sections are read. Default: phase 4.
- **P4. Who reads the statutes.** Phase 4 needs Education Code §§ 21.351, 21.352, 21.354, 21.3541 and 19 TAC chapter
  150 read section by section, and a Texas school attorney to confirm the readings before a district relies on them.
- **P5. The T-TESS 2 dimension count.** Eleven were found in the pilot rubric as read; other descriptions say twelve.
  Someone with the rubric open should confirm before a pilot district approves its copy.
- **P6. Who else may make coaching visits.** Built in phase 5 (0188) on the default: the office assigns a coach to the
  people they coach. Second default taken there: a coach's visit stays between coach and teacher and is not attached to
  the appraisal; the setting `elevate_coach_visits_to_appraiser` lets a district choose otherwise. The owner may want the
  opposite default.
- **P7. What the office may read.** Today the Educator Effectiveness office can open an appraisal. Some districts
  will want the office to assign and track only. Default: add a setting in phase 4.
- **P8. Retention and confidentiality of appraisal records.** UNVERIFIED — LEGAL REVIEW REQUIRED. Nothing is
  deletable and nothing is exported until this is settled.
- **P9. Changing a rating after the summative is shared** (appeals, second appraisals, amendments). Not built; the
  rule text was not read. Default: phase 7, from the adopted rule.
