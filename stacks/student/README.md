# Student Records Stack

The records a student keeps across every class and year: the student, the adults recorded against them, identity verification, who may collect them, court orders read by counsel before anything changes, confidential addresses, family invitations and what each family member may see, and a disclosure log of every read. App id `student_records`, database module `student`. Built in `0073`–`0075`, split out in `0099`, access split in `0103`. Screens in `app/pages/student-records.js`. This is where the SIS grows; attendance, discipline, fees, scheduling, immunisations, special programs, PEIMS and transcripts are not built.

## Rules
- Only Student Records capabilities read or change a student (`campus.students.view`, `campus.family.manage`, registered under `student_records` since `0103`), scoped by `student_campus_scope`.
- A court order changes nothing until counsel has reviewed it; affected permissions show LEGAL REVIEW REQUIRED meanwhile.
- Rules cited in the migrations: 34 CFR §99.3 and §99.4 (FERPA definitions and parent rights); Tex. Fam. Code §153.012, §153.073 and §153.132 (parents' rights and conservatorship); Tex. Educ. Code §26.002.

## Data
`students`, `guardians`, `student_guardians`, `student_restricted_contacts`, `court_orders`, `court_order_effects`, `family_invitations`, `family_access_grants`, `family_welcomes`, `disclosure_log`, `student_rights_reviews`, `legal_review_items`, `district_jurisdictions`.

## Events
Publishes `student.guardian.verified`, `student.court_order.uploaded` and `.reviewed`, `student.family.welcomed`, `.registered` and `.restricted_invite`, and `student.rights.transferred`. Descriptions are in `docs/stack-map.md`.

## Settings
None registered for this stack yet. Work order task 10 checks every setting a function reads.

## Tests
`tests/student_records.test.sql` (moved from `core/tests/`).
