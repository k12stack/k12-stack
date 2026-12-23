-- fixture: none
-- Discipline limits (0367): the longest removal, limited grades, what must exist first, the office that decides, reminders.
\i stacks/student/tests/sis_fixture.sql
\set CSL  '00000000-0000-0000-0000-000000000051'
\set STU2 '00000000-0000-0000-0000-000000000052'
insert into auth.users (id) values (:'CSL'), (:'STU2');
insert into people (id, auth_user_id, full_name, title, level) values (:'CSL', :'CSL', 'Lee Counsel', 'Counsel', 2), (:'STU2', :'STU2', 'Sue Services', 'Director', 3);
insert into legal_role_holders (role, person_id, reference, assigned_by) values ('legal_counsel', :'CSL', 'Contract', :'SUPT');
insert into role_assignments (person_id, department_id, role, supervisor) values (:'STU2', 'student_services', 'Director', :'SUPT');
insert into discipline_codes (kind, code, label, removal) values ('behavior', 'B1', 'Classroom disruption', false), ('behavior', 'B9', 'Brought a weapon', false),
  ('action', 'CONF', 'Parent conference', false), ('action', 'ISS', 'In-school suspension', true), ('action', 'OSS', 'Out-of-school suspension', true);
select t_ok(not exists (select 1 from student_limits), 'No limit is built in');
create function t_lim(p jsonb) returns uuid language sql as $$
  select (save_student_limit(jsonb_build_object('area', 'discipline', 'source', 'District policy', 'basis', 'Test code of conduct', 'read_on', current_date) || p) ->> 'id')::uuid $$;

set role authenticated;
\set WHO :TCH
:as_person
select report_incident(:'RBE', now() - interval '1 hour', 'B1', 'Ava threw a chair across the room.', jsonb_build_array(jsonb_build_object('student', :'AVA'), jsonb_build_object('student', :'CAL')), 'Room 12') ->> 'id' as inc \gset
select report_incident(:'RBE', now() - interval '2 hours', 'B9', 'Ava had a pocket knife in her bag.', jsonb_build_array(jsonb_build_object('student', :'AVA'))) ->> 'id' as inc9 \gset
select t_ok(not t_allowed(discipline_limits()), 'A teacher doesn''t see limits, requests or reminders');

-- Nothing confirmed: a long removal waits for a second person, by the district's own watch number
\set WHO :AP
:as_person
select assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 60, 'Asked by the assistant principal.') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'waiting')::boolean and :'r'::jsonb ->> 'office' = 'Student Services' and :'r'::jsonb ->> 'note' like '%UNVERIFIED%', 'With no limit confirmed, 60 days is not accepted: it waits for Student Services');
select t_ok(jsonb_array_length(incident_detail(:'inc') -> 'actions') = 0 and incident_detail(:'inc') #>> '{waiting,0,status}' = 'Waiting', 'and is not in force');
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 60)), 'It is asked once');
select t_ok(not t_allowed(decide_discipline_request((:'r'::jsonb ->> 'id')::uuid, 'Approved', 'Because I said so.')), 'Whoever asked can''t answer');
select t_ok(close_incident(:'inc') ->> 'reason' like 'A removal is waiting%', 'The incident can''t close while it waits');
\set WHO :PRN2
:as_person
select t_ok(not t_allowed(decide_discipline_request((:'r'::jsonb ->> 'id')::uuid, 'Approved', 'From another campus.')), 'nor can another campus');
\set WHO :STUD
:as_person
select t_ok(exists (select 1 from jsonb_array_elements(discipline_limits() -> 'waiting') w where (w ->> 'can_decide')::boolean), 'Student Services sees it waiting');
select t_ok(not t_allowed(decide_discipline_request((:'r'::jsonb ->> 'id')::uuid, 'Refused')), 'An answer says why');
select t_ok(t_allowed(decide_discipline_request((:'r'::jsonb ->> 'id')::uuid, 'Refused', 'Far longer than anything we do.')), 'Student Services refuses');
\set WHO :AP
:as_person
select t_ok(incident_detail(:'inc') #>> '{waiting,0,answer}' = 'Far longer than anything we do.', 'The campus reads the answer on the incident');
select t_ok(assign_discipline_action(:'inc', :'AVA', 'OSS', current_date - 40, 1) ->> 'reason' like 'The first day can%', 'A removal can''t be dated before the incident');
reset role;
select t_ok((select position('longer' in encode(answer_enc, 'escape')) from discipline_requests) = 0, 'and the answer is ciphertext in the table');
select t_ok((select count(*) from discipline_actions) = 0 and (select title from notifications where topic = 'student.discipline_decided' and person = :'AP') = 'A removal you asked for was refused', 'No removal was made, and the campus is told without a name');
set role authenticated;

-- The district enters its limits, and someone else confirms them. The numbers here are made up for the test.
\set WHO :AP
:as_person
select t_ok(not t_allowed(save_student_limit('{"area":"discipline","kind":"longest","label":"Longest","days":3,"per":"incident","effect":"refuse","source":"District policy","basis":"x1","read_on":"2026-01-05"}')), 'A campus can''t enter a limit');
\set WHO :STUD
:as_person
select t_ok(not t_allowed(save_student_limit(jsonb_build_object('area', 'discipline', 'kind', 'longest', 'label', 'Longest', 'days', 4, 'per', 'incident', 'effect', 'refuse', 'actions', '["ZZ"]'::jsonb, 'source', 'District policy', 'basis', 'Code of conduct', 'read_on', current_date))), 'An action must be on the district''s list');
select t_lim('{"kind":"longest","label":"Longest suspension","actions":["OSS"],"days":4,"per":"incident","effect":"refuse"}') as l1 \gset
select t_lim('{"kind":"grades","label":"Youngest grades","actions":["OSS"],"grades":["K","4"],"behaviors":["B9"],"effect":"office","office":"Principal"}') as l2 \gset
select t_lim('{"kind":"paper","label":"Conference with the student","actions":["OSS"]}') as l3 \gset
select t_lim('{"kind":"due","label":"Conference with the parent","step":"Conference","actions":["OSS"],"due_days":2,"day_kind":"school","due_from":"first day"}') as l4 \gset
select t_lim('{"kind":"due","label":"Letter to the parent","step":"Notice to the parent","actions":["ISS","OSS"],"due_days":1,"day_kind":"calendar","due_from":"decided"}') as l5 \gset
select t_lim('{"kind":"due","label":"Review the removal","step":"Review","actions":["ISS"],"due_days":2,"day_kind":"school","due_from":"first day","repeats":true}') as l6 \gset
\set WHO :AP
:as_person
select t_ok(t_allowed(assign_discipline_action(:'inc', :'CAL', 'ISS', current_date, 1)), 'A limit nobody confirmed stops nothing');
\set WHO :STU2
:as_person
select t_ok((select bool_and(t_allowed(decide_student_limit(x, 'Confirmed'))) from unnest(array[:'l1', :'l2', :'l3', :'l4', :'l5', :'l6']::uuid[]) x), 'A second person confirms each');

\set WHO :AP
:as_person
select assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 5) as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and :'r'::jsonb ->> 'reason' like '%no more than 4 days for one incident. Test code of conduct, read %This would make 5 days.%', 'Past the longest removal it is refused, with the limit and where it is written');
select assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 3) as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and :'r'::jsonb ->> 'reason' like 'This has to exist first: Conference with the student%' and :'r'::jsonb #>> '{papers,0,id}' = :'l3', 'Without the paperwork it is refused, naming what is missing');
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 3, null, jsonb_build_array(jsonb_build_object('limit', :'l3', 'dated', current_date + 3, 'kept_at', 'Office file')))), 'nor can the paper be dated in the future');
select assign_discipline_action(:'inc', :'AVA', 'OSS', current_date, 3, 'Private words.', jsonb_build_array(jsonb_build_object('limit', :'l3', 'dated', current_date, 'kept_at', 'Office file'))) as r \gset
select t_ok((:'r'::jsonb ->> 'waiting')::boolean and :'r'::jsonb ->> 'office' = 'Principal', 'A limited grade waits for the office the limit names');
select set_config('test.req', :'r'::jsonb ->> 'id', false);
\set WHO :TCH
:as_person
select t_ok(not t_allowed(decide_discipline_request(current_setting('test.req')::uuid, 'Approved', 'I saw it happen.')), 'The teacher who filed it can''t answer');
\set WHO :PRIN
:as_person
select t_ok(t_allowed(decide_discipline_request(current_setting('test.req')::uuid, 'Approved', 'Met with the student and the parent.')), 'The principal approves it');
select t_ok(incident_detail(:'inc') #> '{actions}' @> '[{"approved_by": "Pat Principal", "decided_by": "Ana Assistant", "notes": "Private words.", "papers": [{"label": "Conference with the student", "kept_at": "Office file"}]}]', 'The record keeps who asked, who approved and the paper');
\set WHO :AP
:as_person
select t_ok(not t_allowed(assign_discipline_action(:'inc', :'AVA', 'OSS', current_date + 7, 2, null, jsonb_build_array(jsonb_build_object('limit', :'l3', 'dated', current_date, 'kept_at', 'Office file')))), 'Two short removals for one incident count together');
select t_ok(not coalesce((assign_discipline_action(:'inc9', :'AVA', 'OSS', current_date, 2, null, jsonb_build_array(jsonb_build_object('limit', :'l3', 'dated', current_date, 'kept_at', 'Office file'))) ->> 'waiting')::boolean, false), 'A behavior the grade limit leaves out goes straight through');

-- Reminders
select t_ok((select count(*) from jsonb_array_elements(incident_detail(:'inc') -> 'due')) = 2 and exists (select 1 from jsonb_array_elements(incident_detail(:'inc') -> 'due') x where x ->> 'step' = 'Conference' and x ->> 'basis' = 'Test code of conduct'), 'The removal has its two reminders, with where they come from');
select t_ok((select (x ->> 'due_on')::date from jsonb_array_elements(incident_detail(:'inc') -> 'due') x where x ->> 'step' = 'Conference') = (select day from (select day, row_number() over (order by day) n from (select generate_series(current_date + 1, current_date + 10, interval '1 day')::date as day) g where is_school_day(day)) q where n = 2), 'Two school days after the first day');
select t_ok(t_allowed(record_discipline_notice((select (a ->> 'id')::uuid from jsonb_array_elements(incident_detail(:'inc') -> 'actions') a where a ->> 'approved_by' is not null), 'Letter handed over')) and (select x ->> 'done_on' is not null from jsonb_array_elements(incident_detail(:'inc') -> 'due') x where x ->> 'step' = 'Notice to the parent'), 'Telling the parent finishes that reminder');
select t_ok(t_allowed(assign_discipline_action(:'inc', :'CAL', 'ISS', current_date, 4)), 'A four day in-school removal');
select t_ok((select count(*) from jsonb_array_elements(discipline_limits() -> 'due') x where x ->> 'step' = 'Review') = 1, 'has one review ahead');
\set WHO :PRN2
:as_person
select t_ok(jsonb_array_length(discipline_limits() -> 'due') = 0 and jsonb_array_length(discipline_limits() -> 'waiting') = 0, 'Another campus sees none of it');
\set WHO :AP
:as_person
select t_ok(t_allowed(complete_discipline_reminder((select (x ->> 'id')::uuid from jsonb_array_elements(discipline_limits() -> 'due') x where x ->> 'step' = 'Review'), current_date, 'Back to class for math.')), 'The review is recorded');
select t_ok((select count(*) from jsonb_array_elements(discipline_limits() -> 'due') x where x ->> 'step' = 'Review') = 1, 'and the next one is set while the removal lasts');
reset role;
select t_ok((select position('math' in encode(note_enc, 'escape')) from discipline_due where note_enc is not null) = 0, 'What came of it is ciphertext');
update discipline_due set due_on = current_date where done_on is null;
select set_config('request.jwt.claims', jsonb_build_object('sub', :'AP')::text, false);
select t_ok((select title from student_discipline_todo('{}') where key = 'discipline-due') like 'Discipline reminders: % due' and not exists (select 1 from student_discipline_todo('{}') where title || detail ~ 'Ava|Cal '), 'What is due is on the to-do list of whoever decided it, and names no student');
select t_ok(exists (select 1 from core_providers where key = 'student.discipline') and exists (select 1 from core_providers where key = 'student.attendance'), 'on the website and the phone');
update students set grade = null where id = :'AVA';
set role authenticated;
select t_ok(assign_discipline_action(:'inc9', :'AVA', 'OSS', current_date, 1) ->> 'reason' like 'This student''s grade isn''t on file%', 'A grade limit isn''t skipped because the grade is missing');
-- Taking one out takes two people, and it holds until then
\set WHO :STUD
:as_person
select t_ok(decide_student_limit(:'l1', 'Retired') ->> 'status' = 'Confirmed', 'One person asks for a limit to come out');
\set WHO :STU2
:as_person
select t_ok(decide_student_limit(:'l1', 'Retired') ->> 'status' = 'Retired', 'and a second one agrees');
reset role; update settings set value = 'false' where key = 'sis_discipline_long_removal_check'; set role authenticated;
\set WHO :AP
:as_person
select t_ok(not coalesce((assign_discipline_action(:'inc', :'CAL', 'ISS', current_date, 20) ->> 'waiting')::boolean, false), 'The district can turn the watch number check off');
reset role;
select t_ok(not exists (select 1 from events where payload::text ~ 'Ava|Private words'), 'No event names a student or carries a note');
-- A reminder past the end of the school calendar has no day yet, and gets one when the calendar is entered
update discipline_due set due_on = null, counted_from = (select max(day) from school_days where kind = 'instruction' and campus is null) where done_on is null and limit_id = :'l4';
select t_ok((select bool_and(_due_day(d) is null) from discipline_due d where done_on is null and limit_id = :'l4'), 'Past the calendar no day is guessed');
insert into school_days (year, day, kind) select (select id from school_years where status = 'Current'), (select max(day) from school_days) + n, 'instruction' from generate_series(1, 2) n;
select t_ok((select bool_and(_due_day(d) = (select max(day) from school_days)) from discipline_due d where done_on is null and limit_id = :'l4'), 'and once the days are entered the reminder has its day');
