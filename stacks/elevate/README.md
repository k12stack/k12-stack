# Elevate

The Elevate Stack (`elevate`, module `elevate`, department Educator Effectiveness). Work order
`docs/work-orders/2026-12-09-elevate.md`; design `docs/design/elevate.md`; decisions `docs/decisions/0008-elevate.md`;
sources `docs/knowledge-base/educator-appraisal/`. Phase 2 (0186) is the framework engine, cycles and assignments.
Phase 3 (0187) is visits, evidence, feedback, goals, ratings and the employee's side. Phase 5 (0188, 0189) is growth
plans, the resource library, instructional coaches, learning records, and standards and adopted materials from Teaching
and Learning. Phase 4 (0190, 0191) counts the Texas rules from the legal baseline; phase 6 (0192) is student growth;
phase 7 (0193) principals; phase 8 (0194) notices, the report and release; phase 9 (0195) calibration and trends;
phase 10 (0196) the Teacher Incentive Allotment workspace; phase 11 (0197) drafting help; phase 12 (0198) records;
0199 bulk loading; 0200 the office's tracking view (by default the office sees stage and dates, not content); 0201 files and voice notes on a visit, and drafting with a person's own AI key; 0202 a home screen and menu for each part a person plays (teacher, appraiser, coach, campus leader, chief over instruction, office); 0203 nothing identifying goes to an AI model; 0207 students are never named in an evaluation.

It is the district's record of teaching practice and professional growth, placed under the Chief Academic Officer by
default. It is not an HR application: Human Resource is told that an appraisal closed, never what it said.

## Rules
- **No rubric is in code.** A framework is rows with a version. The State's are adopted from a global library that only
  migrations write; a local one is entered and may not be named T-TESS or T-PESS.
- **A draft decides nothing.** A framework is approved by the Director, never by the person who drafted it, and only
  with its governance record (`_elv_framework_gaps` lists what is missing; the screen and the approval use the same list).
- **Approved means sealed.** Approval fingerprints the structure (SHA-256). Triggers refuse any edit to an approved
  framework, its parts or its levels, whoever asks. A change is a new version.
- **An appraisal keeps its framework version.** A trigger refuses to move it. A framework is never assigned for a
  cycle it was not in effect for.
- **Proposed is not effective.** `elv_sources` records each source's standing and what was read. The T-TESS 2 pilot
  rubric is approved only with the district's record of being named a pilot system.
- **Read or not counted.** No observation count, minute count or conference date from the rules is in the system; they
  were not read. Screens say "pause and confirm". The feedback target is a district setting.
- **No one appraises themselves**, and an appraiser is assigned only with a current authorization on file where the
  district's setting asks for one.
- **Coaching is not appraisal.** A visit's purpose is fixed when it is made. A coaching visit becomes appraisal
  evidence only by the assigned appraiser marking that one visit, with a reason, where the district's setting allows.
- **Evidence is written once.** A correction supersedes; nothing is edited or removed. Tags file one entry under many
  dimensions. What an appraiser saw in a classroom is recorded on a visit.
- **The employee sees what a rating rests on.** A rating is refused unless appraisal evidence the employee can see is
  filed under that dimension. Ratings are shown to the employee when the summative is shared.
- **A district's own walkthrough form is a look-for (0833).** The office writes the questions on Walkthrough forms, each a
  scale, a list, yes or no, or words, and says which dimensions it looks at. An answer is never a rating, never a number
  and never averaged. The words under a question are kept as evidence of what was seen. A count of answers shows only once
  `elevate_min_group` teachers were visited, and names no teacher or campus.
- **A walkthrough can be written with no signal.** The phone keeps who may be visited, the dimensions and the forms
  (`elevate_walk_kit`), and sends the visit, notes and answers as one thing with its own mark, so it is saved once
  (`elevate_walk_save`). It arrives as a draft only the observer sees. Sharing it needs a signal.
- **No score.** One dimension, one level, one written reason. No total, average or overall rating is stored or shown.
- **Priorities are context.** A district priority sits beside a dimension and cannot be rated.
- **Trends are for groups**: never a person, never a group under `elevate_min_group`, never a ranking.
- **The history only grows**, and a closed appraisal does not change.
- **No model is used.** The feedback check is a fixed list of tests and blocks nothing.
- **Learning is not evidence.** A learning record says the learning took place. It never becomes evidence, never files
  under a dimension, and never changes a plan line, a goal or a rating.
- **A growth plan is the educator's.** Their appraiser, coach and campus leader may add to it; only the educator writes
  their reflection; where a need came from is never reworded. Nothing is deleted: a line is set aside, a plan closed.
- **Coaching stays between coach and teacher** by default (`elevate_coach_visits_to_appraiser`). A coach never makes an
  appraisal visit, and a coach's visit is never appraisal evidence unless the appraiser marks it where the district allows.

- **The rules come from the baseline.** Every number is read from `elv_rules` (baseline TX-2026.12.1). Subchapter AA is
  counted only for T-TESS as the State publishes it. A late step is marked, never refused (D15).
- **Nothing scores anyone.** Student performance is rated by the appraiser beside counts; calibration sets an attempt
  beside an expert's; the TIA figures are computed only in their workspace and stored nowhere (D13).
- **An evaluation is confidential** (Educ. Code 21.355). It is released only under 21.355(c) or (d), logged.

## Data
Global (universal, migration-written): `elv_sources`, `elv_library`, `elv_sp_terms`, `elv_retention_map`; views
`elv_rules` and `elv_tia_standards` over the legal baseline.
Per district: `elv_frameworks`, `elv_framework_levels`, `elv_framework_items`, `elv_cycles`, `elv_appraisers`,
`elv_evaluations`, `elv_events`, `elv_observations`, `elv_feedback`, `elv_evidence`, `elv_evidence_tags`,
`elv_responses`, `elv_goals`, `elv_conferences`, `elv_ratings`, `elv_priorities`, `elv_priority_links`, `elv_resources`,
`elv_resource_links`, `elv_resource_priorities`, `elv_coaches`, `elv_plans`, `elv_plan_items`, `elv_learning`,
`elv_standard_refs`, `elv_material_refs`, `elv_resource_standards`, `elv_resource_materials`, `elv_orientations`,
`elv_consents`, `elv_second_appraisals`, `elv_rating_history`, `elv_growth_measures`, `elv_growth_results`,
`elv_goal_ratings`, `elv_self_assessments`, `elv_digests`, `elv_releases`, `elv_calibration_sets`,
`elv_calibration_attempts`, `elv_tia_records`, `elv_suggestions`.
People, campuses and who leads them come from Core (`people`, `org_units`, `role_assignments`). No student record is
read or stored; evidence is asked not to name students. Screens read server functions, never tables.

## Events
Published: `elevate.framework.approved`, `elevate.evaluation.assigned`, `elevate.observation.shared`,
`elevate.summative.shared`, `elevate.evaluation.completed`, `elevate.coach.assigned`, `elevate.growth.need_named`,
`elevate.second_appraisal.requested`. None carries a rating or the words of feedback.
Listens for: `learning.standard.saved`, `learning.material.adopted`, `learning.material.retired` (Teaching and Learning,
0189), and its own shared and requested events, to send notices (0194).

## Settings (category Elevate, owned by Educator Effectiveness)
`elevate_min_group`, `elevate_formative_in_appraisal`, `elevate_feedback_target_days`, `elevate_require_authorization`,
`elevate_coach_visits_to_appraiser`, `elevate_office_reads` (default `track_only`), `elevate_less_frequent_offered`, `elevate_growth_small_n`,
`elevate_sp_terms`, `elevate_tia_participates`, `elevate_ai_visits`.
Each is a district choice and says so; none is a statutory number.

## Authority
`elevate.office.view`, `elevate.office.manage`, `elevate.framework.draft`, `elevate.framework.approve`,
`elevate.resources.manage`, `elevate.coach.assign`, `elevate.growth.manage`, `elevate.growth.approve`,
`elevate.calibration.manage`, `elevate.calibration.open`, `elevate.tia.manage`, `elevate.records.release` belong to the
department's ladder (and chiefs for the view). `elevate.appraise` and `elevate.self` are open to staff, and every
function then checks the relationship: the assigned appraiser, the employee, or the leader of the campus.

## Tests
`tests/framework.test.sql`: the library, drafting, the governance record, approval by a second person, the seal, the
pilot gate, local frameworks and versions.
`tests/growth.test.sql`: the library, growth plans and suggestions, learning kept apart from evidence, coaches and what
they may see, the district picture of needs, and the four import kinds.
`tests/walkthrough_forms.test.sql`: writing a form, answering it, sending a walkthrough twice, and never a rating.
`tests/appraisal.test.sql`: assignment, visits, evidence, the feedback check, coaching kept apart, priorities as
context, ratings, the summative, acknowledgment, the close, the command center and trends.
`tests/curriculum.test.sql`, `tests/texas_rules.test.sql`, `tests/student_growth.test.sql`, `tests/principals.test.sql`,
`tests/records.test.sql`, `tests/calibration.test.sql`, `tests/incentive_allotment.test.sql`, `tests/assist.test.sql`,
`tests/security.test.sql`: one per later phase, named for what it covers.
Run: `core/tests/run.sh stacks/elevate/tests/*.test.sql`. Screen answers for the app test are recorded by
`node scripts/elevate-fixtures.mjs <database>`.

## Not built
See the work order and the design. Among them: Alternate Domain I, the counselor form,
the T-TESS 2 rules proposed on December 4, 2026, growth results announced by Teaching and Learning, and the format of
the 150.1008(b) submission.
