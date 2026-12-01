-- 0096. The Campus and Student Services Stack becomes the Employee Stack (owner decision, Nov 2026).
--
-- The name now matches what the stack is. Every screen in it is employee self-service: My day with pay, TRS
-- service, paydays, paychecks and deductions, leave, absences with a sub, the time clock, required training and
-- certificates, plus the principal's view of who is out and the office's sub fill board. Nothing in it is a
-- student record -- students, guardians and court orders came in with 0073, and the classroom with 0076-0081.
--
-- Only names change. The app id stays `campus` and the database module stays `student`, because an id is what
-- org_stacks rows, department_stacks rows and _district_portals() are written against: renaming an id would
-- rewrite district data to no purpose. A stack is software and does not move (CLAUDE.md).
--
-- The stack also moves to the Chief Human Resources Officer (owner decision, Nov 2026). Pay, TRS service, leave,
-- absences, the time clock, required training and certificates are the CHRO's work, not the Chief Academic
-- Officer's, and the stack has read like the CHRO's since well before it was renamed.
--
-- Only the department moves with it. `campus_services` is the one catalog department behind this stack, so that is
-- the org unit whose reporting line changes. The campuses themselves are org units of kind 'campus', not
-- departments, and they are not in catalog_departments at all: they stay with the Chief Academic Officer, which is
-- where campuses belong. A district that has already set the stack up gets the same change applied below, so an
-- existing org and a new signup end up identical.
--
-- One thing this leaves crooked, named rather than quietly worked around: the `student` database module still
-- holds both sides of what used to be one stack -- employee self-service *and* student records (students,
-- guardians, court orders, the parent-rights engine from 0073). With the stack under the CHRO, those student
-- records nominally sit under the CHRO, which is wrong. Splitting that module is a real migration and an owner
-- decision of its own, so it is flagged here and not guessed at. 0097 moves the parent-facing portal onto
-- `learning` so the three family-facing portals are the LMS's, which is the part that affects anyone today.

update stack_catalog set name = 'Employee Stack', chief = 'chro' where app_id = 'campus';
update stacks set name = 'Employee' where id = 'student';

-- Districts that already set the stack up: move the department's reporting line, and nothing else. Scoped to
-- kind = 'department' so no campus is touched, and to units that still report to the CAO so a district that has
-- already moved it by hand is left alone.
update org_units set reports_to = 'chro'
 where id = 'campus_services' and kind = 'department' and reports_to = 'cao';

select _hand_functions_to_app();
