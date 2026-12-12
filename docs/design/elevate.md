# Elevate Stack: assessment and design

2026-12-09. Phase 1 of the owner's directive (`docs/design/elevate-directive.md`). The work order is
`docs/work-orders/2026-12-09-elevate.md`; the decisions are in `docs/decisions/0008-elevate.md`; what was read is in
`docs/knowledge-base/educator-appraisal/`. Phases 2 and 3 are built (0186, 0187); the "As built" notes say how.

## What it is
The district's record of teaching practice and professional growth. An appraisal is not a form that ends in a rating:
it is the year's evidence about one educator's practice, the feedback they were given, what they said back, and what
support came next. Elevate keeps that record so three other things can be built on it.

## Why it is the backbone, and not an HR application
An HR application answers "was the appraisal done, and what was the rating?" Evaluation forms and completion reports
answer that, and any vendor can match them. Elevate is placed under the Chief Academic Officer by default and is built
around a different question: **"what does our evidence say about instruction, and what are we doing about it?"**

Four connections make that answerable. Each is a join that a forms product does not have.

| Connection | What it joins | State |
|---|---|---|
| Evidence to rubric | Every piece of evidence is kept once and filed under one or more dimensions of the framework the appraisal uses. A dimension opens to everything seen under it all year | Built (0187) |
| Rubric to district priorities | The district's instructional model, adopted-material expectations and campus improvement priorities sit beside the dimensions they speak to, as context and never as criteria | Built (0187) |
| Practice to learning | A need named in feedback or a goal points at professional learning; attending is never counted as improving | Built (0188) |
| Practice to student growth | District-chosen growth measures with their method and source, kept apart from achievement and never fed into a rating by a machine | Phase 6 |

Other stacks reach Elevate only through events (`docs/stack-map.md`): Human Resource hears that an appraisal closed
and under which framework version, and never receives a rating. Teaching and Learning will hear which dimensions the
district is short of evidence on, to plan professional learning. That is what "backbone" means here: instruction's
evidence lives in one place and the rest of the platform is told what it needs to know and no more.

## What the platform already had (reused, not rebuilt)
| Need | Already there |
|---|---|
| People, campuses, who leads a campus, who is over it | Core: `people`, `org_units` of kind `campus`, `role_assignments`, `chief_over` |
| Who may do what, and the refusal log | `authorize()`, `authority_rules`, the audit chain |
| Files with a fingerprint | The document store |
| District choices with an owner and a basis | The settings registry |
| Legal holds | `_legal_hold_guard_on` |
| Events between stacks | `_publish`, subscriptions |
| The district wall | `_org_table`, `org_wall` |

What did not exist: anything about appraisal. No framework, cycle, observation, evidence or rating table.

## Where it sits
A new stack, `elevate`, with one department, Educator Effectiveness (Clerk to Director), suggested under the CAO; the
district places it. Appraisers are not members of that department: they are the principals and assistant principals in
the org chart, and what they may do comes from being **assigned** to an appraisal, checked on the server each time.

Nine screens: Overview, My appraisal, Command center, Visits, Instruction, Frameworks, Assignments, Rules, Settings.

## How it is built
**The framework engine.** No rubric is in code. A framework is rows: domains, dimensions, indicators, levels, with a
version. What the State publishes is universal data, so it is a global library written only by migrations
(`elv_library`, `elv_sources`); a district adopts a copy, and the copy is the district's. A local framework, an
assistant principal framework or one for counselors, librarians or nurses is entered the same way and may not be
named T-TESS or T-PESS. A draft decides nothing. Approval needs the governance record (policy, board action,
effective date; for a local system also the committees, the criteria statement and the board's document), is made by
the Director and never by the drafter, and seals the structure with a SHA-256 fingerprint. After that a trigger
refuses every edit; a change is a new version. An appraisal keeps the framework it started with, enforced by a
trigger, so a new version is never applied backwards.

**T-TESS and T-TESS 2.** Two library entries, two district frameworks, side by side. T-TESS 2 is a pilot behind a
gate: only a district that records how TEA named it a pilot system may approve it, because the rule that would open
it to every district is proposed and not adopted (decision D3). The Frameworks screen shows the two rubrics domain by
domain; it does not map dimension to dimension, because TEA has not published a mapping here and none is invented.

**Coaching and appraisal.** Every visit says which it is when it is made, and a trigger keeps it. A coaching visit is
appraisal evidence only if the district's setting allows it and the assigned appraiser marks that one visit with a
reason the employee sees. The default setting is no.

**Evidence.** Written once; a correction is a new entry pointing at the old. Each entry has a source (direct
observation, teacher-provided, student work, assessment data, conference, other), an author and a time. Tags file it
under dimensions without copying it. What an appraiser saw in a classroom must be on a visit, so the employee can see
when and where.

**Feedback.** Seven guided parts: what was observed, what it shows, why it matters, what is working, what could
improve, the action or support, and how progress will be looked at. A check made of plain tests (no model) names what
a draft is missing: no evidence, unfiled evidence, general praise, an improvement with no support, no review plan.
It advises and blocks nothing.

**Ratings.** One dimension, one level, one written reason, by the assigned appraiser, and only where appraisal
evidence the employee can see is filed under that dimension. No total, average or overall score exists in any table
or on any screen; a test checks the columns. The employee sees ratings when the summative is shared, answers in their
own words, and acknowledges receipt, which is not agreement.

**Trends.** Groups only. Process counts by campus (listed by name, never ranked), evidence by dimension, and ratings
only for a group at or above the district's smallest-group setting (default 5, floor 3).

## Feature-gap analysis (first pass)
From public product pages and review sites on 2026-12-09. No product was used hands-on, and nothing public was found
for eVAL, so it is not assessed. This is a starting list for phase 4's user review, not a finding.

| What users value elsewhere | What users complain of | What Elevate does |
|---|---|---|
| Goals, walkthroughs, professional learning and assessment data in one place (Eduphoria Strive) | A list of walkthroughs does not show which are signed without opening each one (a Strive review) | One list with the state of every visit; the command center orders people by what needs the appraiser first |
| Custom evaluation workflows; learning recommended from results (Frontline Professional Growth) | Cluttered navigation; repeated steps to upload a document (review-site summaries); composite scores computed by the product | Nine screens by role; evidence typed where it is seen; no composite score at all |
| Mobile walkthroughs, state forms, submission to the service center, TIA support (DMAC) | Not researched | A visit is recorded from a phone as a draft saved on the server. Forms, ESC submission and TIA are later phases |
| All of the above | Evaluation as a record of ratings, apart from the district's instructional plan | The four connections above |

## Requirements traceability
Sections of the directive, and where each stands.

| § | Subject | State |
|---|---|---|
| 3 | Competitive research, feature-gap analysis | First pass above; hands-on review is phase 4 |
| 4 | Regulatory matrix; proposed, adopted, guidance kept apart; effective-dated; no certification claim | Built: `elv_sources`, the Rules screen, the knowledge base. Statutes and rule text not read: phase 4 |
| 5A | T-TESS | Structure and levels built. Descriptors loaded by the district. Counts and dates not read |
| 5B | T-TESS 2 as its own version, transition years, crosswalk, never retroactive | Built as a gated pilot; side-by-side view; the timeline. A dimension-to-dimension crosswalk waits for TEA's |
| 5C | T-PESS | Standards and indicators in the library; not adoptable until levels are read. Principal workflow is phase 7 |
| 5D | Assistant principals, 150.1028 | A separate kind of framework; a principal framework is not applied on its own. Workflow in phase 7 |
| 5E | Local systems with governance | Built |
| 5F | Other employee groups, not mislabeled | Built (kind and the naming rule) |
| 6 | Instructional alignment; priorities never criteria | Built: priorities beside dimensions; rating a priority is refused; resources filed beside priorities (0188). TEKS and materials links wait for Teaching and Learning's events |
| 7 | Student growth | Phase 6. Student growth goals are kept apart from professional growth goals now |
| 8 | Formative and formal kept apart | Built |
| 9 | Observation workspace and evidence navigator | Built, without voice notes and attachments on a visit |
| 10 | Feedback quality | Built (rules, no model) |
| 11 | Professional growth and resources | Built (0188): growth plans, the resource library with dimensions, priorities, owner, source, roles, dates, accessibility and licence, suggestions by dimension, learning records kept apart from evidence |
| 12 | Principal workspace | The command center serves a principal as appraiser; their own T-PESS side is phase 7 |
| 13 | CAO and CSO dashboard | Instruction screen built for process and evidence trends; longitudinal views are phase 9 |
| 14 | Evaluator command center | Built, list view. Calendar view is phase 8 |
| 15 | Employee experience | Built |
| 16 | Teacher Incentive Allotment | Phase 10. Not built |
| 17 | Notifications | Phase 8. Events are published now |
| 18 | Calibration | Phase 9 |
| 19 | Resource and knowledge center | The professional learning library is built (0188). Rubric guides, conference guides, FAQs and contextual help are not |
| 20 | Reports and exports | Phase 8. Nothing is exported yet |
| 21 | AI, optional and provider-independent | Phase 11, on Core's existing AI controls. No model is used |
| 22 | Interface | Built on the design system's tokens, by role |
| 23 | Data architecture | Built for the entities in phases 2 and 3 |
| 24 | Security, records, privacy | The wall, server-side authority, append-only history, hold guard. Retention class is UNVERIFIED |
| 27 | Acceptance criteria | 1, 2 (three of four), 3, 4, 5, 6, 8 (goals), 9, 11 (part), 14, 15, 17, 18, 19 met for what is built |

## As built in phase 5 (0188)
A growth plan belongs to the educator; their appraiser, coach and campus leader may add to it, and only the educator
writes their reflection. Each line says where its need came from (a shared visit, a goal, or a person) and may be filed
under a dimension of the educator's framework; the plan then suggests active resources filed under that dimension, or
beside a district priority that sits next to it. Resources are filed by framework short name and code, so a link
survives a new framework version. A learning record is written once and never becomes evidence, a tag, a status change,
a goal outcome or a rating; a test checks that. Coaches are assigned by the office. A coach records coaching visits only
for the people they coach. By default the visit is not attached to the appraisal, so the appraiser and campus leader do
not see it (setting `elevate_coach_visits_to_appraiser`, decision P6). The office sees needs and the library by dimension
for the district, with counts hidden below the smallest group.

## As built in phases 4 and 6 to 12 (0189 to 0198)
**Curriculum links (0189).** Teaching and Learning announces each standard it saves and each instructional material the
district adopts or stops using. Elevate keeps a small reference to each from the event alone; resources and growth plan
lines name them, and a plan line's standard suggests resources that name it. Neither stack reads the other's tables.

**Phase 4, the Texas rules (0190, 0191).** The rules are baseline rules R-TX-APR-101 to 157 (TX-2026.12.1), read on
2026-12-09 from TEA's copies of 19 TAC chapter 150 and the Legislature's Education Code (`appraisal_procedures.py`).
Elevate reads them through the view `elv_rules`; every number it counts comes from a rule's `procedure.params`.
Subchapter AA's dates apply only to a framework adopted from the library entry `ttess` (150.1001(e)); a pilot or local
framework is counted by none. The rules count working days without defining them: Elevate counts the instruction and
staff days of the district's instructional calendar, the one calendar every module shares (Core's `calendar_*`
functions over Student Records' school years and days), and says so beside every date. Two conditions are enforced:
no formal observation within two weeks of a required orientation, and no T-TESS summative without a 45-minute
observation (or segments totalling 45 minutes with both parties' written consent). Every other date is shown and a
late step marked, never refused, so no teacher loses a summary, a response or a request because someone else was late.
A rating changed after the summative (150.1003(k), or a second appraisal by a different appraiser, Educ. Code 21.352(c))
is kept beside the one it replaced, and the summative is shared again. The less-frequent option (150.1003(l)) is
checked against the last full appraisal and recorded only with the teacher's written agreement and the district's
setting. The office's calendar lists administrators with no closed appraisal in 15 months (21.354(d)). By default the
office only tracks: it sees each appraisal's stage and dates, not its content (`elevate_office_reads`, P7, 0200).

**Phase 6, student growth (0192).** A catalog of measures, each with its kind, method, what "met expected growth"
means and its source, approved by a second person and sealed. A result is two counts on an appraisal; no student is in
Elevate. The appraiser rates student performance (teachers) or campus growth (principals) beside the results with a
reason, in the paired terms of 150.1002(g). Nothing calculates it, and no result becomes a score or a weight.

**Phase 7, principals (0193).** T-PESS is adoptable with the five levels 150.1022(e) names. The principal's year has a
pre-evaluation, mid-year and end-of-year conference, at least one practice goal, each goal rated and campus growth
rated (150.1022, 150.1023). A framework for principals is assigned only to a person who leads a campus; for an assistant
principal the district adapts it as its own framework, with the job description it fits (150.1028(b)).

**Phase 8, notices and reports (0194).** Notices say that something waits and where, never what an appraisal says. The
printable report carries the framework's fingerprint and its own. An evaluation is released only under Educ. Code
21.355(c) or (d), by the Director, logged and shown to the employee. The 150.1008(b) service center summary is a draft
of counts by campus and level; the manner the commissioner prescribes was not read.

**Phase 9, calibration and trends (0195).** A set rated by an authorized expert with a reason per dimension, opened by
someone else. An attempt is set beside the expert's for the appraiser alone; the office sees group counts only at the
smallest group. Trends count ratings by level per dimension, cycle by cycle, for groups of that size.

**Phase 10, the Teacher Incentive Allotment (0196, D13).** Designation records sit apart and name no appraisal. The two
figures of 150.1043 are computed only in the workspace, from the latest full T-TESS appraisal and the record's growth
counts, and stored nowhere. The committee attests the conditions of 150.1041(b)(1) and recommends; TEA decides.

**Phase 11, drafting help (0197).** On the observer's own draft: dimensions for evidence, notes split into pieces, a
first draft of the feedback. Keyword rules by default; a model only when `elevate_ai_visits` is `policy` and Core's
`ai_check` approves (personnel records; student information only to a district-hosted model). A model's answer is
checked field by field and any rating dropped. The observer accepts or declines each suggestion.

**Files, voice notes and personal keys (0201, decision P11).** A visit carries attachments (PDF, photos) and voice
notes in the private `elevate-visit-files` bucket, at `<district>/<visit>/<hash>`; whoever may read the visit may read
them, and the observer removes one only while the visit is a draft. A voice note's transcript is typed, or drafted
through `elevate-assist /transcribe` with the observer's own OpenAI key, and says which model drafted it. A person's own
AI key (Core, `ai_personal_keys`) turns on model drafting for their own visits; the district can turn personal keys off.
Nothing identifying goes to a model (0203): names, IDs, campuses, emails and phone numbers are removed first, and a
recording is never sent, so voice-note transcripts are typed. Students are never named in an evaluation: every box says
so, and the feedback check flags text that looks like it names one (0207, P12).

**A home for each part (0202).** `elevate_roles()` names the parts a person plays from the records (being appraised,
appraiser, coach, campus leader, chief over instruction, office), and the menu shows each screen only to the parts that
use it (manifest `menuRoles`, `menuNeeds` "role:<part>"); the server still checks every read. The Overview is
`elevate_home()`: a section per part, each led by what needs the person next. A teacher sees their own steps and
feedback to answer; an appraiser one queue, most pressing first; a coach the teachers they coach, longest since a visit
first, with no appraisal data; a campus leader the campus in counts by appraiser; the chief over instruction campuses
as groups; the office the cycle in counts and dates.

**Phase 12, records (0198).** Each kind of record maps to an SD3575-05 subseries and is classified when its appraisal
or plan closes. No destruction date is computed. A coaching visit outside an appraisal has no series, so the default
rules for an unscheduled record apply: kept until 10 days' notice to TSLAC and a person's approval (LGC §202.001(a)(3)). The security suite checks the walls across the stack.

## Not built, and said so on the screens
Attachments and voice notes on a visit; Alternate Domain I (lesson internalization) in the T-TESS library; the
commissioner's counselor form (Educ. Code 21.356, not read); the T-TESS 2 rules proposed on December 4, 2026 (proposed
only); growth results announced by Teaching and Learning (`learning.growth.measured`, documented, not built); the
format of the 150.1008(b) submission; the TIA application itself, which is the district's with TEA; a reading of any
of this by a Texas school attorney.
