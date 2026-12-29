-- 0810: whoever has an action step hears before and after its date, and whoever leads a plan hears about a review date. Everyone here is made
-- up; no message leaves the database.
-- Run: core/tests/run.sh stacks/planning/tests/plan_notices.test.sql
\set A 'a0000000-0000-0000-0000-000000000001'
\set DIR '00000000-0000-0000-0000-0000000000f1'
\set PRN '00000000-0000-0000-0000-0000000000f3'
\set TCH '00000000-0000-0000-0000-0000000000f4'
select set_config('k12.org', :'A', false);
insert into auth.users (id) values (:'DIR'), (:'PRN'), (:'TCH');
insert into people (id, auth_user_id, full_name, title, level, email) values (:'DIR', :'DIR', 'Dora Quill', 'Director', 3, 'dora@example.org'), (:'PRN', :'PRN', 'Pat Rivers', 'Principal', 2, 'pat@example.org'), (:'TCH', :'TCH', 'Tam Cho', 'Teacher', 1, 'tam@example.org');
insert into org_units (id, name, kind, reports_to, head_person) values ('improvement_planning', 'Planning and Accountability', 'department', 'cfo', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
select _pf_today() as today \gset
insert into pf_plans (id, kind, unit, school_year, title, status, owner) values
  ('00000000-0000-0000-0000-00000000aa01', 'Campus', 'campus_t', '2026-27', 'Test Elementary plan', 'Draft', null), ('00000000-0000-0000-0000-00000000aa02', 'District', null, '2026-27', 'District plan', 'Draft', :'DIR');
insert into pf_goals (id, plan, title) values ('00000000-0000-0000-0000-00000000bb01', '00000000-0000-0000-0000-00000000aa01', 'Reading'), ('00000000-0000-0000-0000-00000000bb02', '00000000-0000-0000-0000-00000000aa02', 'Attendance');
insert into pf_objectives (id, goal, statement) values ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000bb01', 'Raise reading'), ('00000000-0000-0000-0000-00000000cc02', '00000000-0000-0000-0000-00000000bb01', 'Raise writing'),
  ('00000000-0000-0000-0000-00000000cc03', '00000000-0000-0000-0000-00000000bb02', 'Raise attendance');
insert into pf_strategies (id, objective, description) values ('00000000-0000-0000-0000-00000000dd01', '00000000-0000-0000-0000-00000000cc01', 'Small groups'), ('00000000-0000-0000-0000-00000000dd02', '00000000-0000-0000-0000-00000000cc03', 'Calls home');
insert into pf_actions (id, strategy, title, owner, due_on) values
  ('00000000-0000-0000-0000-00000000ee01', '00000000-0000-0000-0000-00000000dd01', 'Schedule the blocks', :'TCH', :'today'::date + 5), ('00000000-0000-0000-0000-00000000ee02', '00000000-0000-0000-0000-00000000dd01', 'Order the books', :'TCH', :'today'::date + 7),
  ('00000000-0000-0000-0000-00000000ee03', '00000000-0000-0000-0000-00000000dd01', 'Long past', :'TCH', :'today'::date - 30), ('00000000-0000-0000-0000-00000000ee04', '00000000-0000-0000-0000-00000000dd01', 'Far away', :'TCH', :'today'::date + 40),
  ('00000000-0000-0000-0000-00000000ee05', '00000000-0000-0000-0000-00000000dd02', 'In a draft plan', :'TCH', :'today'::date + 5), ('00000000-0000-0000-0000-00000000ee06', '00000000-0000-0000-0000-00000000dd01', 'Nobody has it', null, :'today'::date + 5);
insert into pf_review_windows (id, school_year, name, kind, opens_on, due_on) values ('00000000-0000-0000-0000-00000000ff01', '2026-27', 'Winter review', 'Formative', :'today'::date - 10, :'today'::date + 6), ('00000000-0000-0000-0000-00000000ff02', '2026-27', 'Fall review', 'Formative', :'today'::date - 90, :'today'::date - 60);
update pf_plans set status = 'Approved' where unit = 'campus_t';
create function pg_temp.d(p date) returns text language sql as $$ select to_char(p, 'FMMonth FMDD') $$;

-- ===== Before the date =====
select _daily_planning_notices();
select t_ok((select count(*) = 1 and min(title) = '2 action steps are due soon' and min(body) = format('Schedule the blocks (Test Elementary plan), due %s. Order the books (Test Elementary plan), due %s. Mark a step done on the plan when it is.', pg_temp.d(:'today'::date + 5), pg_temp.d(:'today'::date + 7))
    and min(link) = '#/planning_funding/plans?plan=00000000-0000-0000-0000-00000000aa01' from notifications where person = :'TCH'), 'The person with the steps hears once of both, not of one long past, one far off, or one in a plan still being written');
select t_ok((select count(*) = 1 and min(title) = 'Winter review is due ' || pg_temp.d(:'today'::date + 6) and min(body) like 'Test Elementary plan: 2 of 2 objectives still to review.%' and min(link) = '#/planning_funding/reviews' from notifications where person = :'PRN'), 'The campus''s head hears about the review date, and how much is left; not about one that passed long ago');
select t_ok(not exists (select 1 from notifications where person = :'DIR'), 'Nobody hears about a plan that isn''t approved');
select t_ok((select count(*) = 2 from email_outbox where to_email in ('tam@example.org', 'pat@example.org')), 'Each has it by email too');
select t_ok(_daily_planning_notices() = 0, 'The next morning says nothing more');

-- ===== After it =====
update pf_actions set status = 'Done' where title = 'Order the books';
insert into pf_reviews (objective, review_window, status, implementation) values ('00000000-0000-0000-0000-00000000cc01', '00000000-0000-0000-0000-00000000ff01', 'Filed', 'Under way');
delete from notifications;
update pf_actions set due_on = :'today'::date - 1 where title = 'Schedule the blocks'; update pf_review_windows set due_on = :'today'::date - 1 where name = 'Winter review';
update pf_reminders set due_on = :'today'::date - 1;   -- time has passed since the first word
select _daily_planning_notices();
select t_ok((select count(*) = 1 and min(title) = '1 action step is past due' and min(body) ~ '^Schedule the blocks' and min(body) !~ 'Order the books' from notifications where person = :'TCH'), 'Past due is said once, for the step that isn''t done');
select t_ok((select count(*) = 1 and min(title) ~ '^Winter review was due' and min(body) like '%1 of 2 objectives still to review.%' from notifications where person = :'PRN'), 'and the lead hears what is still left');
select t_ok(_daily_planning_notices() = 0, 'once');

-- ===== A new date, the plan's own lead, the switch =====
delete from notifications;
update pf_actions set due_on = :'today'::date + 3 where title = 'Schedule the blocks';
select _daily_planning_notices();
select t_ok((select count(*) = 1 from notifications where person = :'TCH' and title = '1 action step is due soon'), 'A new date is a new reminder');
delete from notifications; delete from pf_reminders;
update pf_review_windows set due_on = :'today'::date + 6 where name = 'Winter review';
update pf_plans set status = 'Approved' where kind = 'District';
select _daily_planning_notices();
select t_ok((select count(*) = 1 and min(body) like 'District plan: 1 of 1 objective still to review.%' from notifications where person = :'DIR' and topic = 'planning.review_due'), 'The plan''s own owner is its lead when it has one');
select t_ok((select count(*) = 1 and min(title) = '2 action steps are due soon' and min(link) = '#/planning_funding/plans' from notifications where person = :'TCH'), 'Steps in two plans open the list of plans');
delete from notifications; delete from pf_reminders;
update settings set value = 'false' where org_id = :'A' and key = 'planning_notices_on';
select t_ok(_daily_planning_notices() = 0 and not exists (select 1 from notifications), 'With the switch off nobody is told');
select t_ok(not has_function_privilege('authenticated', '_daily_planning_notices()', 'execute'), 'Nobody signed in can run it');
