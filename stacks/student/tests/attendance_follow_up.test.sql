-- fixture: none
-- Attendance follow-up (0366): the district's counts, who reached them, what was done, letters and the referral file.
\i stacks/student/tests/sis_fixture.sql
\set CSL  '00000000-0000-0000-0000-000000000051'
\set STU2 '00000000-0000-0000-0000-000000000052'
\set DAD  'f1000000-0000-0000-0000-000000000002'
\set DADU 'f1100000-0000-0000-0000-000000000002'
insert into auth.users (id) values (:'CSL'), (:'STU2'), (:'DADU');
insert into people (id, auth_user_id, full_name, title, level) values (:'CSL', :'CSL', 'Lee Counsel', 'Counsel', 2), (:'STU2', :'STU2', 'Sue Services', 'Director', 3);
insert into legal_role_holders (role, person_id, reference, assigned_by) values ('legal_counsel', :'CSL', 'Contract', :'SUPT');
insert into role_assignments (person_id, department_id, role, supervisor) values (:'STU2', 'student_services', 'Director', :'SUPT');
insert into guardians (id, auth_user_id, full_name, email, address) values (:'DAD', :'DADU', 'Dan Sample', 'dan@example.org', '99 Hidden Rd');
insert into student_guardians (student, guardian, relationship, identity_verified, address_confidential) values (:'AVA', :'DAD', 'parent', true, true);
insert into attendance_codes (code, label, kind, excused) values ('A', 'Absent, unexcused', 'absent', false), ('E', 'Excused absence', 'absent', true);
update settings set value = '"2"' where key = 'sis_attendance_official_period';
-- Ava: five unexcused school days, one of them taken by the teacher in the official period, and one excused by the office
create temp table d as select day, row_number() over (order by day desc) n from school_days where day < current_date - 3;
insert into attendance (student, day, code, source) select :'AVA', day, 'A', 'office' from d where n in (2, 3, 4, 12);
insert into attendance (student, day, class, code) select :'AVA', day, :'CLS', 'A' from d where n in (1, 5);
insert into attendance (student, day, code, source) select :'AVA', day, 'E', 'office' from d where n = 5;
insert into attendance (student, day, code, source) select :'CAL', day, 'A', 'office' from d where n in (1, 2);
insert into attendance (student, day, code, source) select :'BEN', day, 'A', 'office' from d where n in (1, 2, 3, 4);
select _sis_setup('a0000000-0000-0000-0000-000000000001');
grant select on d to authenticated;
select t_ok(not exists (select 1 from student_limits), 'No count, date or wording is built in');

set role authenticated;
\set WHO :SEC
:as_person
select t_ok(t_allowed(attendance_follow_up()) and (attendance_follow_up() ->> 'in_force')::int = 0 and attendance_follow_up() -> 'list' = '[]', 'With no count entered the list is empty and says none is in force');
select t_ok(not t_allowed(save_student_limit('{"area":"attendance","kind":"mark","absences":3,"step":"Notice","source":"District policy","basis":"FEA(LOCAL)","read_on":"2026-01-05"}')), 'The campus office can''t enter a count');
\set WHO :TCH
:as_person
select t_ok(not t_allowed(attendance_follow_up()), 'A teacher has no follow-up list');

-- The district's counts: read somewhere, entered by one person and confirmed by another
\set WHO :STUD
:as_person
select t_ok(not t_allowed(save_student_limit('{"area":"attendance","kind":"mark","absences":3,"within_days":28,"step":"Notice","source":"Law","basis":"a section","read_on":"2026-01-05","url":"https://example.com/law"}')), 'A count from the law needs the official page');
select t_ok(not t_allowed(save_student_limit('{"area":"attendance","kind":"mark","absences":"many","step":"Notice","source":"District policy","basis":"FEA(LOCAL)","read_on":"2026-01-05"}')), 'and a number that can be read');
select t_ok(not t_allowed(save_student_limit(jsonb_build_object('area', 'attendance', 'kind', 'mark', 'absences', 3, 'step', 'Notice', 'source', 'District policy', 'basis', 'FEA(LOCAL)', 'read_on', current_date + 2))), 'and a day that has happened');
select save_student_limit(jsonb_build_object('area', 'attendance', 'kind', 'mark', 'absences', 3, 'within_days', 10, 'step', 'Notice', 'due_days', 2, 'day_kind', 'school', 'source', 'District policy', 'basis', 'Test policy', 'read_on', current_date)) ->> 'id' as m1 \gset
select save_student_limit(jsonb_build_object('area', 'attendance', 'kind', 'mark', 'absences', 5, 'step', 'Prevention plan', 'source', 'Law', 'basis', 'Made-up section for this test', 'url', 'https://statutes.capitol.texas.gov/test', 'read_on', current_date)) ->> 'id' as m2 \gset
select save_student_limit(jsonb_build_object('area', 'attendance', 'kind', 'paper', 'label', 'Copy of the attendance policy', 'source', 'District policy', 'basis', 'Test policy', 'read_on', current_date)) ->> 'id' as p1 \gset
select t_ok(attendance_follow_up() -> 'list' = '[]' and attendance_follow_up() #>> '{limits,0,mark}' = 'UNVERIFIED — LEGAL REVIEW REQUIRED', 'A count that nobody confirmed counts nothing and says so');
select t_ok(not t_allowed(decide_student_limit(:'m1', 'Confirmed')), 'Whoever entered it can''t confirm it');
\set WHO :STU2
:as_person
select t_ok(t_allowed(decide_student_limit(:'m1', 'Confirmed')) and t_allowed(decide_student_limit(:'p1', 'Confirmed')), 'A second person confirms the district''s own');
select t_ok(not t_allowed(decide_student_limit(:'m2', 'Confirmed')), 'One from the law needs counsel''s answer recorded');
\set WHO :CSL
:as_person
select t_ok(t_allowed(decide_student_limit(:'m2', 'Confirmed')), 'and counsel can confirm it directly');
\set WHO :PRIN
:as_person
select t_ok(not t_allowed(decide_student_limit(:'m1', 'Retired')), 'A principal can''t take one out');

-- Who reached one
\set WHO :SEC
:as_person
select t_ok((select count(*) from jsonb_array_elements(attendance_follow_up() -> 'list')) = 1 and attendance_follow_up() #>> '{list,0,name}' = 'Sample, Ava', 'Ava is on the list; Cal has too few and Ben is at another campus');
select t_ok((attendance_follow_up() #>> '{list,0,unexcused}')::int = 5, 'The office''s excused entry beats the teacher''s mark, and the teacher''s counts where the office has none');
select t_ok((attendance_follow_up() #>> '{list,0,reached,0,on}')::date = (select day from d where n = 2), 'A count inside a window is reached on the day of the third absence, not the old one');
select t_ok(attendance_follow_up() #>> '{list,0,next}' = 'Notice' and (attendance_follow_up() #>> '{list,0,next_on}') is not null and (attendance_follow_up() #>> '{list,0,late}')::boolean, 'It says what is next, by when, and that it is late');
select t_ok(attendance_follow_up() -> 'list' #> '{0,reached}' @> '[{"step":"Prevention plan"}]', 'and that five this year asks for a plan');
select t_ok(not t_allowed(record_attendance_step(:'BEN', 'Call', current_date, 'Called home.')), 'Nobody records a step at another campus');
select t_ok(not t_allowed(record_attendance_step(:'AVA', 'Call', current_date + 1, 'Called home.')), 'nor a call that hasn''t happened');
select t_ok(t_allowed(record_attendance_step(:'AVA', 'Call', current_date, 'Called the mother at work; car trouble this month.', 'Meeting with the counselor', current_date + 1)), 'The office records a call and what is next');
select t_ok(attendance_follow_up() #>> '{list,0,done,0,kind}' = 'Call' and attendance_follow_up() #>> '{list,0,done,0,by}' = 'Sam Secretary', 'The list shows what was done and by whom');
select t_ok(not (attendance_follow_up() -> 'list')::text like '%car trouble%', 'and never the note');
select t_ok(attendance_follow_up_student(:'AVA') #>> '{steps,0,note}' like 'Called the mother%', 'The note opens on the student''s own page');
reset role;
select t_ok((select position('mother' in encode(note_enc, 'escape')) from attendance_steps) = 0, 'It is ciphertext in the table');
select t_ok(exists (select 1 from sensitive_access_log where student = :'AVA' and field = 'attendance_steps.note_enc'), 'and opening it is logged');
select t_ok(not has_table_privilege('authenticated', 'attendance_letters', 'select') and not has_table_privilege('authenticated', 'student_limits', 'select'), 'No screen reads the tables');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'SEC')::text, false);
select t_ok((select title from student_attendance_todo('{}') where key = 'attendance-next') = 'Attendance follow-up: 1 to do' and not exists (select 1 from student_attendance_todo('{}') where title || detail ~ 'Ava|Sample'), 'The step is on the to-do list of whoever set it, and names no student');
set role authenticated;

-- Letters
select t_ok(not t_allowed(save_attendance_template('{"name":"First notice","title":"x","body":"Something long enough to be a letter."}')), 'The campus doesn''t write the district''s wording');
\set WHO :STUD
:as_person
select t_ok(not t_allowed(save_attendance_template('{"name":"First notice","title":"Attendance of {student}","body":"Dear {parent}, {student} was away {absences} days. {ssn}"}')), 'A blank the system doesn''t know is refused');
select save_attendance_template('{"name":"First notice","title":"Attendance of {student}","body":"Dear {parent}, {student} at {campus} was away {absences} days without an excuse: {days}."}') ->> 'id' as t1 \gset
\set WHO :SEC
:as_person
select t_ok(jsonb_array_length(attendance_follow_up_student(:'AVA') -> 'adults') = 2, 'Both parents may receive it');
select draft_attendance_letter(:'AVA', :'MOM', :'t1') ->> 'id' as l1 \gset
select t_ok(attendance_letter(:'l1') ->> 'body' like 'Dear Maria Sample, Ava Sample at Riverbend Elementary was away 5 days without an excuse: %' and (attendance_letter(:'l1') ->> 'unverified')::boolean, 'The draft fills the district''s wording and says counsel hasn''t read it');
select t_ok(attendance_letter(:'l1') ->> 'address' = '12 Elm St', 'with the address on file');
select t_ok(not t_allowed(decide_attendance_letter(:'l1', 'Approved')) and not t_allowed(record_letter_delivery(:'l1', 'Mail')) and not t_allowed(email_attendance_letter(:'l1')), 'Whoever wrote it can''t approve it, and nothing goes out before someone does');
\set WHO :PRN2
:as_person
select t_ok(not t_allowed(attendance_letter(:'l1')), 'A principal at another campus can''t open it');
\set WHO :AP
:as_person
select t_ok(t_allowed(decide_attendance_letter(:'l1', 'Sent back', 'Say which school phone to call.')), 'The assistant principal sends it back');
\set WHO :SEC
:as_person
select t_ok(attendance_letter(:'l1') ->> 'sent_back' = 'Say which school phone to call.', 'The office reads why');
select t_ok(t_allowed(save_attendance_letter(:'l1', 'Attendance of Ava Sample', 'Dear Maria Sample, please call the school office about five absences.')), 'The office changes the words');
\set WHO :AP
:as_person
select t_ok(t_allowed(decide_attendance_letter(:'l1', 'Approved')), 'and the assistant principal approves it');
select t_ok(not t_allowed(save_attendance_letter(:'l1', 'Changed', 'Words changed after somebody approved them.')), 'Approved words don''t change');
\set WHO :SEC
:as_person
select t_ok(not t_allowed(email_attendance_letter(:'l1')), 'Email is off until the district turns it on');
select t_ok(not t_allowed(record_letter_delivery(:'l1', 'Text message')) and not t_allowed(record_letter_delivery(:'l1', 'Mail', current_date - 30)), 'Delivery is one of the ways listed, after it was approved');
select t_ok(t_allowed(record_letter_delivery(:'l1', 'Certified mail')), 'The office records how and when it went');
select t_ok(attendance_follow_up() #>> '{list,0,next}' = 'Prevention plan', 'The letter answers the first count, and the plan is next');
-- counsel's answer is about the words counsel read
\set WHO :STUD
:as_person
select t_ok(t_allowed(save_attendance_template(jsonb_build_object('id', :'t1', 'name', 'First notice', 'title', 'Attendance of {student}', 'body', 'Dear {parent}, {student} at {campus} was away {absences} days without an excuse: {days}.', 'counsel', 'Lee Counsel, this week'))), 'Counsel''s answer is recorded with the wording');
\set WHO :SEC
:as_person
select draft_attendance_letter(:'AVA', :'MOM', :'t1') ->> 'id' as l3 \gset
select t_ok(not (attendance_letter(:'l3') ->> 'unverified')::boolean, 'A letter in those words isn''t marked');
select t_ok(t_allowed(save_attendance_letter(:'l3', 'Attendance of Ava Sample', 'Dear Maria Sample, other words that nobody in counsel read.')) and (attendance_letter(:'l3') ->> 'unverified')::boolean, 'Changed words are marked UNVERIFIED again');
select t_ok(t_allowed(decide_attendance_letter(:'l3', 'Withdrawn')), 'and it is withdrawn');
\set WHO :STUD
:as_person
select t_ok(save_attendance_template(jsonb_build_object('id', :'t1', 'name', 'First notice', 'title', 'Attendance of {student}', 'body', 'Dear {parent}, {student} at {campus} was away {absences} days without an excuse: {days}. New words.', 'counsel', 'Lee Counsel, this week')) ->> 'note' like '%that answer came off%', 'Rewording a letter takes counsel''s answer off');
\set WHO :SEC
:as_person
-- the other parent's address is confidential by court order
select draft_attendance_letter(:'AVA', :'DAD', :'t1') ->> 'id' as l2 \gset
select t_ok(attendance_letter(:'l2') ->> 'address' is null and not attendance_letter(:'l2')::text like '%Hidden%' and attendance_letter(:'l2') ->> 'address_note' like 'This address is confidential%', 'A confidential address is never shown or printed');
reset role;
insert into court_orders (id, order_no, student, document_sha256, uploaded_by, review_status, effective_date) values ('f9000000-0000-0000-0000-000000000001', 91, :'AVA', repeat('a', 64), :'STUD', 'reviewed', current_date - 5);
insert into court_order_effects (court_order, guardian, permission, effect) values ('f9000000-0000-0000-0000-000000000001', :'DAD', 'receive_information', 'deny');
update settings set value = 'true' where key = 'attendance_letter_email_on';
set role authenticated;
\set WHO :AP
:as_person
select t_ok(not t_allowed(decide_attendance_letter(:'l2', 'Approved')) and not t_allowed(draft_attendance_letter(:'AVA', :'DAD', :'t1')), 'After an order says no, no letter to that parent is approved or drafted');
select t_ok(t_allowed(decide_attendance_letter(:'l2', 'Withdrawn')), 'and the draft is withdrawn');
select t_ok(t_allowed(email_attendance_letter(:'l1')) and not t_allowed(email_attendance_letter(:'l1')), 'Turned on, the email goes once');
reset role;
select t_ok((select count(*) from email_outbox where kind = 'family:attendance_letter') = 1 and not exists (select 1 from email_outbox where kind = 'family:attendance_letter' and subject || body ~ 'Ava|absences'), 'and names no student and no number');
set role authenticated;
\set WHO :MOMU
:as_person
select t_ok(family_attendance(:'AVA') #>> '{letters,0,body}' like 'Dear Maria Sample, please call%' and jsonb_array_length(family_attendance(:'AVA') -> 'letters') = 1, 'The parent reads their own letter in the portal');
\set WHO :DADU
:as_person
select t_ok(not coalesce(family_attendance(:'AVA')::text like '%Dear Maria%', false), 'and the other parent doesn''t');

-- Plan, then the referral file
\set WHO :SEC
:as_person
select t_ok(not t_allowed(close_attendance_follow_up(:'AVA', 'Attendance improved')), 'It can''t be closed while a count has no step');
select t_ok(not t_allowed(record_attendance_step(:'AVA', 'Prevention plan', current_date, 'ok')), 'A plan says what was agreed');
select t_ok(t_allowed(record_attendance_step(:'AVA', 'Prevention plan', current_date, 'Bus stop moved closer; the counselor checks in each Monday for four weeks.', 'Look at attendance again', current_date + 20)), 'A plan is recorded with its review day');
select prepare_attendance_packet(:'AVA') ->> 'id' as k1 \gset
select t_ok(prepare_attendance_packet(:'AVA') ->> 'id' = :'k1', 'One file at a time');
select t_ok(jsonb_array_length(attendance_packet(:'k1') #> '{content,absences}') = 5 and jsonb_array_length(attendance_packet(:'k1') #> '{content,letters}') = 1 and jsonb_array_length(attendance_packet(:'k1') #> '{content,steps}') = 3 and attendance_packet(:'k1') ->> 'warning' like '%does not file%', 'It holds the days, the letter and the steps, and says K12 Stack doesn''t file it');
select t_ok(not attendance_packet(:'k1')::text ~ 'Elm St|Hidden Rd|example.org', 'and no address or email');
select t_ok(not t_allowed(review_attendance_packet(:'k1')), 'Whoever put it together can''t review it');
\set WHO :PRIN
:as_person
select t_ok(review_attendance_packet(:'k1') ->> 'reason' like 'Still missing from the file: Copy of the attendance policy%', 'A paper the district asks for is still missing');
select t_ok(t_allowed(add_packet_paper(:'k1', :'p1', current_date, 'Front office file')) and t_allowed(review_attendance_packet(:'k1')), 'With it there, the principal reviews the file');
select t_ok(not t_allowed(add_packet_paper(:'k1', :'p1', current_date, 'Somewhere else')), 'A reviewed file doesn''t change');
select t_ok(close_attendance_follow_up(:'AVA', 'Attendance improved') ->> 'reason' like 'A reviewed referral file has no answer yet%', 'The follow-up can''t close while a reviewed file has no answer');
select t_ok(t_allowed(record_packet_result(:'k1', false, current_date, 'The plan is working; not referred.')) and attendance_packet(:'k1') ->> 'status' = 'Not filed', 'A person records what the district decided');
select prepare_attendance_packet(:'AVA') ->> 'id' as k2 \gset
select t_ok(t_allowed(close_attendance_follow_up(:'AVA', 'Attendance improved')) and attendance_packet(:'k2') ->> 'status' = 'Not filed', 'and the follow-up closes, with any file nobody reviewed');
reset role;
select t_ok((select sha256 = encode(sha256(convert_to(extensions.pgp_sym_decrypt(content_enc, _sis_key()), 'UTF8')), 'hex') from attendance_packets where id = :'k1'), 'The reviewed file is sealed');
select t_ok(not exists (select 1 from events where payload::text ~ 'Ava|Sample') and not exists (select 1 from notifications where title || body ~ 'Ava'), 'No event and no notice names the student');
select set_config('k12.sis_key', '', false);
set role authenticated;
select t_ok(record_attendance_step(:'CAL', 'Call', current_date, 'Something that must stay private.') ->> 'reason' like 'Encryption key not set%', 'With no key, a note is refused rather than kept in the clear');
