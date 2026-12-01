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
-- Two things this rename makes visibly odd, left alone deliberately because neither is this migration's to
-- decide (both are owner decisions under the authority model):
--   1. The stack still reports to the Chief Academic Officer. An employee stack reads like the CHRO's.
--      Moving a stack between chiefs is an owner decision, so it is flagged, not done.
--   2. The family portal is still gated on this stack being on (0075). A portal for families opening because the
--      *Employee* Stack is on no longer reads right; 0097 moves the student-facing portals onto `learning`,
--      where the classroom lives, and leaves the family portal where it is pending that decision.

update stack_catalog set name = 'Employee Stack' where app_id = 'campus';
update stacks set name = 'Employee' where id = 'student';

select _hand_functions_to_app();
