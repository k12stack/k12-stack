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
- **D13. The Teacher Incentive Allotment's two figures are computed only where they are needed** (2026-12-09, phase
  10). 19 TAC 150.1043 sets the designation standards as a mean of a teacher's T-TESS Domain II and III ratings and a
  share of students meeting expected growth. D2 forbids a composite score in an appraisal. Both hold: Elevate computes
  the two figures only in the designation workspace, for the people who keep designation records, from the latest full
  T-TESS appraisal and the growth counts on the record. They are stored nowhere, shown on no appraisal or report, and
  no one is labelled eligible. The committee recommends and TEA validates.
- **D14. Working days come from the district's instructional calendar** (owner, 2026-12-10). 19 TAC chapter 150
  counts working days and does not define them. The instructional calendar is one shared resource for every module:
  Student Records keeps the school years and days (0153), and any module counts with Core's `calendar_*` functions. A
  working day is an instruction or staff day on it; holidays, closures, weekends and days outside every school year are
  not. Elevate keeps no calendar of its own and counts nothing where no school year covers a date.
- **D15. A late step is marked, never refused** (2026-12-09, phase 4). Only conditions the rule makes conditions are
  enforced: no observation within two weeks of a required orientation, and a 45-minute observation before a T-TESS
  summative. A teacher never loses a summary, an answer or a request for a second appraisal because someone else was
  late; a request after the window is kept and marked late, and the district's written procedures decide.

## Open (the owner's)
- **P0. Order of work.** Public Information has phases 7 to 10 unbuilt, Governance 6 and 7, Energy 5 to 7. One work
  order at a time: opening this one pauses them. Taken as read from "add it to K12stack.org".
- **P1. The name.** "Elevate Stack" in the catalog, tagged "Instructional effectiveness". The directive's product name
  is K12 Stack Elevate and its tagline is on the overview. Default: keep.
- **P2. Live from the first built phase**, as Governance and Public Information were. Default: yes.
- **P3. Appraisal law into the legal baseline.** Done in phase 4: baseline TX-2026.12.1 (0190), 57 rules, by the
  knowledge base's procedure. The cited sections left the known-gaps list.
- **P4. Who reads the statutes.** Read section by section on 2026-12-09 (19 TAC ch. 150 subch. AA, BB, DD; Educ. Code
  21.351-21.356). Settled by the owner, 2026-12-10: the screens and docs say that no attorney has reviewed the readings
  and that they are not legal advice.
- **P5. The T-TESS 2 dimension count.** Eleven were found in the pilot rubric as read; other descriptions say twelve.
  Someone with the rubric open should confirm before a pilot district approves its copy.
- **P6. Who else may make coaching visits.** Built in phase 5 (0188) on the default: the office assigns a coach to the
  people they coach. Second default taken there: a coach's visit stays between coach and teacher and is not attached to
  the appraisal; the setting `elevate_coach_visits_to_appraiser` lets a district choose otherwise. The owner may want the
  opposite default.
- **P7. What the office may read.** Decided by the owner, 2026-12-10: `track_only` is the default, given Educ. Code
  21.355. The office sees each appraisal's stage and dates, not its content (0200). A district may set `open`.
- **P8. Retention and confidentiality of appraisal records.** Phase 12 classifies records under the verified
  SD3575-05 subseries and computes no destruction date; release follows Educ. Code 21.355(c), (d). A record no series
  describes, such as a coaching visit that was never part of an appraisal, follows the default rules for an unscheduled
  record (owner, 2026-12-10): kept; destroyed only after 10 days' notice to TSLAC and a person's approval (Loc. Gov't
  Code §202.001(a)(3); Gov't Code §441.169(3)).
- **P9. Changing a rating after the summative is shared.** Built in phase 4 from 150.1003(k) and 150.1004: by the
  appraiser before the contract term ends, or by a second appraiser the office assigns; the old rating is kept. Open:
  each district's written second-appraisal procedures (150.1004) decide which rating stands; Elevate keeps both.
- **P10. The default for visit notes and AI.** `elevate_ai_visits` is `never`. Visit notes are personnel records; a
  district that wants model help turns it to `policy`, and Core's AI policy still decides. A person's own key changes this for their own drafting (P11).
- **P11. A person's own AI key, and files on a visit** (owner, 2026-12-10). "If an individual has an API key they can use
  it to enable the AI tools. It's not really a policy issue." Core keeps one key per person, encrypted with the
  district's key and never shown again (0201); with it, drafting help uses that person's model whatever
  `elevate_ai_visits` says, and each suggestion names the model. A district can still turn personal keys off
  (`ai_personal_keys`). Visits carry attachments (PDF, photos) and voice notes, stored privately and readable by whoever
  may read the visit; a voice note's transcript is typed, or drafted with the observer's own OpenAI key. Not legal advice:
  whether visit notes may go to a person's own provider under Educ. Code 21.355 is a reading no attorney has reviewed.
  Owner's reading, 2026-12-10: the process stays confidential when the teacher's name and any other identifying
  information are intentionally withheld. So nothing identifying goes to a model (0203): the visit's people become their
  part ("the teacher"), other staff names, campuses, emails, phone numbers and IDs are removed, and recordings are never
  sent. A student's name typed into a note is caught only with a title or a staff member's name, so the screen asks for
  "a student". Not legal advice; no attorney has reviewed this reading.
- **P12. Students are never named in an evaluation** (owner, 2026-12-10). Elevate stores no student, every box someone
  writes in says "Never name a student", and the feedback check flags text that looks like it names one (0204). The
  check is a plain test: it can miss a name or flag a word that is not one, and it blocks nothing.
