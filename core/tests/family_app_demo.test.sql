-- Students and families on the app (0550 to 0553), trying to break in. Each person is a real sign-in of their own; the demo's two
-- logins are tried at the end. What is asked every time: does the server refuse, whatever the screen shows?
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_groups_and_behind.sql
\i supabase/seed/demo_checkout.sql
\i supabase/seed/demo_family.sql
\i supabase/seed/demo_family.sql

select set_config('k12.sis_key', coalesce(nullif(current_setting('k12.sis_key', true), ''), repeat('k', 40)), false);
\set T 'a0000000-0000-0000-0000-000000000001'
\set MIA 'd5000000-0000-0000-0000-000000000001'
\set ELI 'd5000000-0000-0000-0000-000000000002'
\set NORA 'd5000000-0000-0000-0000-000000000003'
\set ANA 'd5000000-0000-0000-0000-000000000005'
\set BEN 'd5000000-0000-0000-0000-000000000006'
\set TEACHER 'd0000000-0000-0000-0000-000000000012'
\set HANNAH 'd1000000-0000-0000-0000-000000000012'
select set_config('k12.org', :'T', false);
create function fa_uid(k text) returns uuid language sql immutable as $$ select md5('fa-' || k)::uuid $$;
insert into auth.users (id) select fa_uid(k) from unnest(array['maria', 'daniel', 'rosa', 'carmen', 'raj', 'ben', 'nora', 'ana', 'nobody', 'teacher', 'hannah', 'rbe', 'fhs', 'office', 'office2']) k;
insert into org_members (auth_user_id, org_id) select fa_uid(k), :'T' from unnest(array['maria', 'daniel', 'rosa', 'carmen', 'raj', 'ben', 'nora', 'ana', 'nobody', 'teacher', 'hannah']) k;
insert into user_org (auth_user_id, org_id) select fa_uid(k), :'T' from unnest(array['maria', 'daniel', 'rosa', 'carmen', 'raj', 'ben', 'nora', 'ana', 'nobody', 'teacher', 'hannah']) k on conflict do nothing;
update guardians set auth_user_id = fa_uid(split_part(lower(full_name), ' ', 1)) where id in ('d6000000-0000-0000-0000-000000000001', 'd6000000-0000-0000-0000-000000000002', 'd6000000-0000-0000-0000-000000000003', 'd6000000-0000-0000-0000-000000000007', 'd6000000-0000-0000-0000-000000000008');
update students set auth_user_id = fa_uid(lower(first_name)) where id in (:'BEN', :'NORA', :'ANA');
insert into account_hats (auth_user_id, person_id, label, active, org_id) values (fa_uid('teacher'), :'TEACHER', 'test', true, :'T'), (fa_uid('hannah'), :'HANNAH', 'test', true, :'T');
insert into demo_sessions (auth_user_id, persona, org_id) values (fa_uid('rbe'), 'student_records_principal', :'T'), (fa_uid('fhs'), 'hr_hiring_manager', :'T'), (fa_uid('office'), 'student_records_office', :'T'), (fa_uid('office2'), 'student_records_director', :'T');
create function fa(k text) returns void language sql as $$ select set_config('request.jwt.claims', json_build_object('sub', fa_uid(k), 'role', 'authenticated', 'email', k || '@test.example')::text, false), set_config('request.jwt.claim.sub', fa_uid(k)::text, false), set_config('k12.org', '', false) $$;
create function fa_do(q text) returns text language plpgsql security definer as $$ declare n text; o text := current_setting('k12.org', true); begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute q into n; perform set_config('k12.org', coalesce(o, ''), true); return n; end $$;
create function fa_run(q text) returns void language plpgsql security definer as $$ declare o text := current_setting('k12.org', true); begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute q; perform set_config('k12.org', coalesce(o, ''), true); end $$;
-- The names of the screens this person has for a student, and how many of ALL the screens the server will answer when asked by hand
create function fa_has(p uuid) returns text[] language sql as $$ select coalesce((select array_agg(x ->> 'screen') from jsonb_array_elements(family_app() -> 'students') k, jsonb_array_elements(k -> 'screens') x where (k ->> 'id')::uuid = p), '{}') $$;
create function fa_open(p uuid) returns text[] language sql as $$ select coalesce(array_agg(s order by s), '{}') from unnest(array['Home', 'Grades', 'Class', 'Work', 'Messages', 'Calendar', 'Fees and lunch', 'Books and devices', 'Attendance', 'Report cards', 'Notices', 'Forms', 'Bus', 'Discipline', 'Teaching materials', 'Registration', 'Family']) s where (family_screen(p, s) ->> 'allowed')::boolean $$;
create function fa_all(p uuid) returns text language sql as $$ select string_agg(family_screen(p, s)::text, ' ') from unnest(fa_has(p)) s $$;
grant execute on function fa_uid(text), fa(text), fa_do(text), fa_run(text), fa_has(uuid), fa_open(uuid), fa_all(uuid) to authenticated;
select id as th_mia from family_threads where student = :'MIA' and guardian = 'd6000000-0000-0000-0000-000000000001' \gset
select id as fine from student_charges where student = :'MIA' and kind = 'Fine' and status = 'Open' \gset
select id as mia_class from classes where name like 'Math, Grade 3%' and org_id = :'T' \gset
select id as mia_work from assignments where class = :'mia_class' and title = 'Unit quiz' \gset
set role authenticated;

-- ===================================================================== a parent, and only their own children
select fa('maria');
select t_ok(whoami() -> 'lenses' = '[{"kind": "family", "name": "Maria Rivera"}]' and whoami() -> 'person' = 'null', 'A parent''s sign-in has the family view and no staff view');
select t_ok((select array_agg(k ->> 'first' order by k ->> 'first') from jsonb_array_elements(family_app() -> 'students') k) = '{Eli,Mia}', 'She has her two children and no one else');
select t_ok(family_screen(:'MIA', 'Home')::text ~ '16.50' and family_screen(:'MIA', 'Messages')::text ~ '1 new' and family_screen(:'MIA', 'Books and devices')::text ~ 'Past due' and family_screen(:'ELI', 'Fees and lunch')::text ~ 'Kindergarten art kit', 'The demo has something in each: money owed, a new message, a late library book, and a fee for each child');
select t_ok(cardinality(fa_has(:'MIA')) = 15 and fa_all(:'MIA') is not null, 'Every screen she has for Mia opens');
select t_ok(fa_open(:'BEN') = '{}' and fa_open(gen_random_uuid()) = '{}' and fa_open(null) = '{}', 'Asking by hand for another family''s child opens nothing, on any screen');
select t_ok(not t_allowed(start_family_payment(:'BEN', '{}', 20, 'x')) and not t_allowed(write_to_teacher(:'BEN', :'HANNAH', 'Hello', 'x')) and not t_allowed(report_absence(:'BEN', current_date, null, 'x')) and not t_allowed(family_screen(:'MIA', 'Nonsense')), 'She can''t pay, write or report for another family''s child');
select t_ok(not t_allowed(student_app()) and not t_allowed(student_screen('To do')) and not t_allowed(shared_screen('student_records', 'Fees and lunch')) and not t_allowed(shared_screen('learning', 'Family messages')) and not t_allowed(add_student_charge(:'MIA', 'Fee', 'x', 1)) and not t_allowed(close_student_charge(:'fine', 'Taken back', 'x')),
  'A parent has no student view and no office screen, and can''t take a fine off');
select t_ok(not has_table_privilege('authenticated', t, 'select') and not has_table_privilege('authenticated', t, 'insert') and not has_table_privilege('authenticated', t, 'update'), 'Nobody reads or writes ' || t || ' except through the server''s own steps')
  from unnest(array['family_threads', 'family_messages', 'student_charges', 'lunch_accounts', 'lunch_entries', 'family_payments', 'family_payment_lines', 'school_events']) t;

-- ===================================================================== the other parent: a confidential address, and a private conversation
select fa('daniel');
select t_ok('Family' = any (fa_has(:'MIA')) and family_screen(:'MIA', 'Family')::text like '%Maria Rivera%', 'The co-parent sees who is on file');
select t_ok(fa_all(:'MIA') || fa_all(:'ELI') !~* '410 Demo Lane|281-555-0101|maria\.rivera@', 'No screen gives him the address, phone or email that the campus keeps private');
select t_ok(not t_allowed(family_screen(:'MIA', 'Messages', :'th_mia')) and family_screen(:'MIA', 'Messages')::text !~ 'fractions|Demo Teacher","detail', 'He can''t open her conversation with the teacher, even with its number');
select fa('teacher');
select t_ok(not t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000002', 'Maria moved to 410 demo lane last week.', 'leak1')) and not t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000002', 'Call her at (281) 555-0101', 'leak2'))
  and not t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000002', 'Maria.Rivera@demo.example', 'leak3')), 'A teacher''s message that would give it away is stopped');
select t_ok(t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000002', 'Mia had a good week.', 'ok1')) and t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000002', 'Mia had a good week.', 'ok1')) and fa_do('select count(*) from family_messages where mark like ''%:ok1''') = '1', 'An ordinary one goes, and pressing Send twice sends it once');

-- ===================================================================== a parent whose identity the campus never checked
select fa_run($$update student_guardians set identity_verified = false where student = 'd5000000-0000-0000-0000-000000000001' and guardian = 'd6000000-0000-0000-0000-000000000002'$$);
select fa('daniel');
select t_ok(fa_has(:'MIA') = '{}' and fa_open(:'MIA') = '{}' and cardinality(fa_has(:'ELI')) > 10, 'Not checked for Mia: Mia is gone, and Eli stays');
select t_ok(not t_allowed(start_family_payment(:'MIA', '{}', 20, 'y')) and not t_allowed(write_to_teacher(:'MIA', :'TEACHER', 'Hello', 'y')), 'He can''t pay or write for her either');
select fa_run($$update student_guardians set identity_verified = true where student = 'd5000000-0000-0000-0000-000000000001' and guardian = 'd6000000-0000-0000-0000-000000000002'$$);

-- ===================================================================== a reviewed court order
select fa_run($$insert into court_orders (id, student, order_no, document_sha256, uploaded_by, review_status, effective_date) values ('dd000000-0000-0000-0000-00000000fa01', 'd5000000-0000-0000-0000-000000000002', 901, repeat('9', 64), 'd2000000-0000-0000-0000-000000000003', 'reviewed', current_date - 1)$$);
select fa_run($$insert into court_order_effects (court_order, guardian, permission, effect) select 'dd000000-0000-0000-0000-00000000fa01', 'd6000000-0000-0000-0000-000000000002', p, 'deny' from unnest(array['view_education_records', 'communicate_with_staff']) p$$);
select fa('daniel');
select t_ok(not fa_has(:'ELI') && array['Grades', 'Messages', 'Attendance', 'Report cards'] and not fa_open(:'ELI') && array['Grades', 'Class', 'Work', 'Messages', 'Attendance', 'Report cards'], 'An order that closes records and contact closes those screens on the phone too');
select t_ok(family_screen(:'ELI', 'Calendar')::text !~ 'Project check-in' and family_screen(:'ELI', 'Home')::text !~ 'Project check-in|Missing work', 'His calendar and home stop showing schoolwork');
select t_ok(not t_allowed(write_to_teacher(:'ELI', 'd1000000-0000-0000-0000-000000000005', 'Hello', 'z')), 'He can''t write to the teacher');
select fa_run($$insert into court_order_effects (court_order, guardian, permission, effect) values ('dd000000-0000-0000-0000-00000000fa01', 'd6000000-0000-0000-0000-000000000002', 'receive_information', 'deny')$$);
select t_ok(not fa_open(:'ELI') && array['Fees and lunch', 'Notices', 'Bus', 'Books and devices', 'Teaching materials'] and not t_allowed(start_family_payment(:'ELI', '{}', 20, 'z')), 'With the right to be told things closed too, money, notices and the bus close');
select fa('maria');
select t_ok(cardinality(fa_has(:'ELI')) = 15, 'The order changes nothing for the other parent');

-- ===================================================================== access that ended
select fa_run($$update student_guardians set active = false where student = 'd5000000-0000-0000-0000-000000000002' and guardian = 'd6000000-0000-0000-0000-000000000002'$$);
select fa('daniel');
select t_ok(fa_has(:'ELI') = '{}' and fa_open(:'ELI') = '{}', 'A parent taken off the student sees nothing from that moment');
select fa_run($$update students set status = 'withdrawn', withdrawn_on = current_date where id = 'd5000000-0000-0000-0000-000000000002'$$);
select fa('maria');
select t_ok(fa_open(:'ELI') = '{}' and not t_allowed(write_to_teacher(:'ELI', 'd1000000-0000-0000-0000-000000000005', 'Hello', 'zz')), 'A student who left isn''t on the family''s phone');
select fa_run($$update students set status = 'enrolled', withdrawn_on = null where id = 'd5000000-0000-0000-0000-000000000002'$$);

-- ===================================================================== family a parent invited: only what was ticked
select fa('rosa');
select t_ok(fa_has(:'MIA') = '{Home,Grades,Calendar,Attendance,"Report cards"}' and fa_open(:'MIA') = '{Attendance,Calendar,Grades,Home,"Report cards"}' and fa_open(:'ELI') = '{}', 'A grandparent invited for grades and attendance has those, for that child');
select t_ok(family_screen(:'MIA', 'Attendance') -> 'actions' = '[]' and not t_allowed(report_absence(:'MIA', current_date, null, 'x')) and family_screen(:'MIA', 'Home')::text !~ 'Owed|Lunch|messages', 'She can''t report an absence, and her home screen has no money or messages on it');
select fa_run($$update family_access_grants set scopes = array['grades', 'fees_view'] where student = 'd5000000-0000-0000-0000-000000000001' and active$$);
select t_ok('Fees and lunch' = any (fa_has(:'MIA')) and family_screen(:'MIA', 'Fees and lunch') -> 'actions' = '[]' and family_screen(:'MIA', 'Fees and lunch')::text !~ 'start_family_payment' and not t_allowed(start_family_payment(:'MIA', '{}', 20, 'r1')), 'Seeing fees isn''t paying them');
select fa_run($$update family_access_grants set active = false, revoked_at = now() where student = 'd5000000-0000-0000-0000-000000000001'$$);
select t_ok(fa_has(:'MIA') = '{}' and fa_open(:'MIA') = '{}', 'Taken away, it is gone at once');

-- ===================================================================== a student: their own record and nothing else
select fa('ben');
select t_ok(whoami() -> 'lenses' = '[{"kind": "student", "name": "Ben", "grade": "10"}]' and (select array_agg(x ->> 'screen') from jsonb_array_elements(student_app() -> 'screens') x) = '{"To do",Classes,Calendar,"Class notices","Books and devices"}', 'A tenth grader has five screens');
select t_ok(not t_allowed(student_screen('Class', :'mia_class')) and not t_allowed(student_screen('Work', :'mia_work')) and not t_allowed(student_screen('Fees and lunch')) and not t_allowed(student_screen('Home')), 'He can''t open another student''s class or work, or money');
select t_ok(student_screen('To do')::text !~* 'Rivera|\mMia\M|\mowed\M|lunch account' and student_screen('Books and devices')::text ~ 'Biology, student book', 'His own books, and nobody else''s name');
select t_ok(fa_open(:'BEN') = '{}' and fa_open(:'MIA') = '{}' and not t_allowed(family_app()) and not t_allowed(write_to_teacher(:'BEN', :'HANNAH', 'Hello', 's1')) and not t_allowed(start_family_payment(:'BEN', '{}', 5, 's1')), 'A student has no family view, can''t write to staff and can''t pay');
select fa('nora');
select t_ok(whoami() -> 'lenses' = '[]' and not t_allowed(student_app()) and not t_allowed(student_screen('To do')) and not t_allowed(student_home()), 'A student of 12 has no account of their own, even with a sign-in tied to their name');
select fa_run($$update settings set value = '12' where key = 'student_account_min_age' and org_id = 'a0000000-0000-0000-0000-000000000001'$$);
select t_ok(t_allowed(student_app()), 'The district can choose another age');
select fa_run($$update settings set value = '13' where key = 'student_account_min_age' and org_id = 'a0000000-0000-0000-0000-000000000001'$$);
select fa('ana');
select t_ok((select bool_or(x ->> 'screen' = 'Fees and lunch') from jsonb_array_elements(student_app() -> 'screens') x) and t_allowed(student_screen('Fees and lunch')) and student_screen('Fees and lunch')::text !~ 'start_family_payment', 'At 18 a student sees what they owe, and pays at the campus');
select fa('raj');
select t_ok(not fa_open(:'ANA') && array['Grades', 'Class', 'Work', 'Attendance', 'Report cards', 'Discipline', 'Messages', 'Fees and lunch', 'Notices'] and not t_allowed(write_to_teacher(:'ANA', 'd1000000-0000-0000-0000-000000000013', 'Hello', 'a18')), 'and her parent''s view of those closes until the campus says it continues');
select fa('nobody');
select t_ok(whoami() -> 'lenses' = '[]' and not t_allowed(family_app()) and not t_allowed(student_app()) and fa_open(:'MIA') = '{}' and not t_allowed(family_news(null)), 'A sign-in tied to no one has no view at all');

-- ===================================================================== who may write to whom, from the school's side
select fa('hannah');
select t_ok(not t_allowed(write_to_family(:'MIA', 'd6000000-0000-0000-0000-000000000001', 'Hello', 'h1')) and shared_screen('learning', 'Family messages', :'th_mia')::text !~ 'fractions|Newest first', 'A teacher writes only to families of students they teach, and reads only their own conversations');
select t_ok(t_allowed(write_to_family(:'BEN', 'd6000000-0000-0000-0000-000000000008', 'Ben can come to tutoring on Tuesday.', 'h2')), 'Hannah writes to Ben''s parent');
select t_ok(not t_allowed(write_to_family(:'BEN', 'd6000000-0000-0000-0000-000000000001', 'Hello', 'h3')), 'but not to an adult who isn''t Ben''s family');
select fa('teacher');
select t_ok(shared_screen('learning', 'Family messages')::text ~ 'Not answered|new' and t_allowed(shared_screen('learning', 'Family messages', :'th_mia')), 'Mia''s teacher sees who is waiting and opens her own conversation');
select t_ok((select bool_and(t ->> 'title' !~* 'Rivera|Mia|Ibarra|Lena') from jsonb_array_elements(my_todo() -> 'items') t where t ->> 'link' like '%family-messages%') is not false, 'The to-do names no one');
select t_ok(fa_do('select count(*) from notifications where topic = ''learning.family_message'' and (title || body) ~* ''Rivera|Mia|fraction''') = '0' and fa_do('select count(*) from email_outbox where kind = ''family_message'' and (subject || body) ~* ''Mia|Eli|Ben|tutoring|grade''') = '0' and fa_do('select count(*) from email_outbox where kind = ''family_message''')::int > 0, 'No notice or email has a name or a word of the message in it');
select fa('rbe');
select t_ok(shared_screen('learning', 'Family messages', :'th_mia')::text ~ 'fractions are hard' and fa_do('select count(*) from audit_log where action = ''learning.family_message.review''')::int = 1, 'The principal can open a conversation at her campus, and the opening is logged');
select fa('fhs');
select t_ok(shared_screen('learning', 'Family messages', :'th_mia')::text !~ 'fractions|Newest first' and not t_allowed(pause_family_thread(:'th_mia', 'x')), 'A principal at another campus can''t');
select fa('rbe');
select t_ok(not t_allowed(pause_family_thread(:'th_mia')) and t_allowed(pause_family_thread(:'th_mia', 'Needs a meeting first')), 'She pauses it, with a reason');
select fa('maria');
select t_ok(not t_allowed(write_to_teacher(:'MIA', :'TEACHER', 'Hello?', 'p1')) and family_screen(:'MIA', 'Messages', :'th_mia')::text !~ 'Needs a meeting', 'Paused, the parent can read and not write, and isn''t shown the reason');
select fa('rbe'); select t_ok(t_allowed(pause_family_thread(:'th_mia', null, false)), 'and opens it again');
select fa('maria');
select t_ok(t_allowed(write_to_teacher(:'MIA', :'TEACHER', 'Thank you!', 'p2')) and not t_allowed(write_to_teacher(:'MIA', :'HANNAH', 'Hello', 'p3')), 'The parent writes again, and only to people who teach her child');
select fa_run($$update class_staff set ends_on = current_date - 2 where person = 'd0000000-0000-0000-0000-000000000012'$$);
select t_ok(not t_allowed(write_to_teacher(:'MIA', :'TEACHER', 'Hello', 'p4')) and t_allowed(family_screen(:'MIA', 'Messages', :'th_mia')), 'When the teacher stops teaching her child she can read what was said and not add to it');
select fa('teacher');
select t_ok(shared_screen('learning', 'Family messages', :'th_mia')::text !~ 'fractions|Newest first', 'and the teacher no longer has it');
select fa_run($$update class_staff set ends_on = null where person = 'd0000000-0000-0000-0000-000000000012'$$);
reset role;
do $$ begin update family_messages set body_enc = sis_encrypt('changed') where mark = 'seed-1'; raise exception 'a message was changed'; exception when others then if sqlerrm = 'a message was changed' then raise; end if; end $$;
select t_ok(true, 'A sent message can''t be changed, even in the database');
select t_ok((select bool_and(position('fractions'::bytea in body_enc) = 0) from family_messages), 'and is not stored as readable words');
set role authenticated;

-- ===================================================================== money: practice only, once, and by the right people
select fa('maria');
select start_family_payment(:'MIA', array[:'fine'::uuid], 20, 'pay1') as p1 \gset
select t_ok(t_allowed(:'p1'::jsonb) and (:'p1'::jsonb ->> 'total')::numeric = 24.50 and start_family_payment(:'MIA', array[:'fine'::uuid], 20, 'pay1') ->> 'payment' = :'p1'::jsonb ->> 'payment', 'A fine and lunch money, once however often it is pressed');
select t_ok(family_screen(:'MIA', 'Fees and lunch')::text ~ 'no real money moves' and family_screen(:'MIA', 'Fees and lunch')::text !~* 'card number|cvv|expir', 'The payment step asks for no card');
select fa('daniel');
select t_ok(not t_allowed(finish_practice_payment((:'p1'::jsonb ->> 'payment')::uuid, 'Paid')), 'The other parent can''t finish it');
select fa('maria');
select t_ok(t_allowed(finish_practice_payment((:'p1'::jsonb ->> 'payment')::uuid, 'Declined')) and not t_allowed(finish_practice_payment((:'p1'::jsonb ->> 'payment')::uuid, 'Paid')) and fa_do('select status from student_charges where kind = ''Fine'' and student = ''d5000000-0000-0000-0000-000000000001''') = 'Open', 'Declined: the fine is still owed, and it can''t be turned into a payment');
select start_family_payment(:'MIA', array[:'fine'::uuid], 20, 'pay2') as p2 \gset
select t_ok(t_allowed(finish_practice_payment((:'p2'::jsonb ->> 'payment')::uuid, 'Paid')) and t_allowed(finish_practice_payment((:'p2'::jsonb ->> 'payment')::uuid, 'Paid')) and fa_do('select balance from lunch_accounts where student = ''d5000000-0000-0000-0000-000000000001''') = '38.50' and fa_do('select count(*) from lunch_entries where payment is not null') = '1', 'Paid: the fine closes and the lunch account goes up by 20, one time');
select t_ok(not t_allowed(start_family_payment(:'MIA', array[:'fine'::uuid], null, 'pay3')) and not t_allowed(start_family_payment(:'MIA', '{}', 201, 'pay4')) and not t_allowed(start_family_payment(:'MIA', '{}', -5, 'pay5')) and not t_allowed(start_family_payment(:'MIA', '{}', null, 'pay6')), 'Not twice, not too much, not less than nothing, and not nothing');
select id as eli_fee from (select fa_do('select id from student_charges where student = ''d5000000-0000-0000-0000-000000000002'' and status = ''Open''') id) x \gset
select t_ok(not t_allowed(start_family_payment(:'MIA', array[:'eli_fee'::uuid], null, 'pay7')), 'A charge goes with its own student');
select start_family_payment(:'ELI', array[:'eli_fee'::uuid], null, 'pay8') as p8 \gset
select fa_run(format('update student_charges set amount = 9 where id = %L', :'eli_fee'));
select t_ok(not t_allowed(finish_practice_payment((:'p8'::jsonb ->> 'payment')::uuid, 'Paid')) and fa_do(format('select status from student_charges where id = %L', :'eli_fee')) = 'Open', 'If the amount changed meanwhile, nothing is paid');
select fa('office');
select t_ok(t_allowed(shared_screen('student_records', 'Fees and lunch')) and t_allowed(shared_screen('student_records', 'Fees and lunch', :'MIA')) and shared_screen('student_records', 'Fees and lunch', :'BEN')::text !~ 'Lopez' and not t_allowed(add_student_charge(:'BEN', 'Fee', 'Yearbook', 5)), 'The campus office keeps money for its own campus');
select t_ok(not t_allowed(close_student_charge(:'eli_fee', 'Waived', 'x')) and not t_allowed(close_student_charge(:'eli_fee', 'Taken back')) and t_allowed(close_student_charge(:'eli_fee', 'Paid', null, 'Cash')) and not t_allowed(close_student_charge(:'eli_fee', 'Taken back', 'x')), 'It can''t waive one, has to say why it takes one back, and records cash once');
select fa('rbe');
select add_student_charge(:'ELI', 'Fee', 'Field day shirt', 10) ->> 'id' as shirt \gset
select t_ok(not t_allowed(close_student_charge(:'shirt', 'Waived', 'Let it go')), 'No one waives a charge they added');
select fa('office2'); select t_ok(t_allowed(close_student_charge(:'shirt', 'Waived', 'Let it go')), 'Someone else can');
select t_ok(shared_screen('student_records', 'Fees and lunch')::text !~* 'free or reduced\b[^-]' , 'The office list says nothing about meal benefits');

-- No column, setting, file or screen here holds who gets free or reduced-price meals
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name in ('students', 'lunch_accounts', 'lunch_entries', 'student_charges', 'family_payments', 'family_payment_lines') and column_name ~* 'free|reduc|benefit|eligib|econ|meal|direct_cert|snap|tanf'), 'There is no place to keep a meal benefit status');
-- No real payment can exist
do $$ begin insert into family_payments (no, guardian, student, total, practice, mark, org_id) values (1, 'd6000000-0000-0000-0000-000000000001', 'd5000000-0000-0000-0000-000000000001', 5, false, 'real', 'a0000000-0000-0000-0000-000000000001'); raise exception 'a real payment was stored'; exception when check_violation then null; end $$;
select t_ok(true, 'The database refuses to store a payment that isn''t practice');
update organizations set kind = 'district' where id = :'T';
set role authenticated;
select fa('maria');
select t_ok(not t_allowed(start_family_payment(:'MIA', '{}', 20, 'real1')) and family_screen(:'MIA', 'Fees and lunch')::text ~ 'pay at the campus office' and family_screen(:'MIA', 'Fees and lunch')::text !~ 'start_family_payment' and family_app() ->> 'pay' = 'off', 'In a real district nobody can pay here: the family is told to pay at the campus');

-- ===================================================================== the demo's own two logins, and nowhere else
reset role;
insert into auth.users (id, is_anonymous) values (fa_uid('visitor'), true);
insert into demo_sessions (auth_user_id, persona, org_id) values (fa_uid('visitor'), 'family_parent', :'T');
set role authenticated;
select fa('visitor');
select t_ok(whoami() -> 'lenses' = '[]' and not t_allowed(family_app()), 'A demo login opens nothing in a real district');
reset role; update organizations set kind = 'demo' where id = :'T'; delete from demo_sessions where auth_user_id = fa_uid('visitor');
update students set auth_user_id = null; update guardians set auth_user_id = null; delete from account_hats where label = 'test'; set role authenticated;
select set_config('k12.org', '', false), set_config('request.jwt.claim.sub', '', false), set_config('request.jwt.claims', json_build_object('sub', fa_uid('visitor'), 'is_anonymous', true, 'role', 'authenticated')::text, false);
select start_demo('family_parent') as d1 \gset
select t_ok(t_allowed(:'d1'::jsonb) and (:'d1'::jsonb ->> 'new_sandbox')::boolean and whoami() -> 'lenses' -> 0 ->> 'kind' = 'family' and jsonb_array_length(family_app() -> 'students') = 2 and current_org() <> :'T', 'In the demo a visitor becomes the parent, in a private copy');
select (family_app() -> 'students' -> 1 ->> 'id') as my_mia \gset
select t_ok(:'my_mia' <> :'MIA' and fa_open(:'MIA') = '{}' and cardinality(fa_open(:'my_mia')) >= 13, 'with that copy''s children, not the original''s');
select t_ok(family_screen(:'my_mia', 'Fees and lunch')::text ~ 'Science museum trip' and family_screen(:'my_mia', 'Messages')::text ~ 'Demo Teacher' and family_screen(:'my_mia', 'Books and devices')::text ~ 'Past due' and family_screen(:'my_mia', 'Calendar')::text ~ '"No school"|"Event"|"Grades"', 'a fine, a message, a late book and a calendar');
select start_demo('student_high') as d2 \gset
select t_ok(:'d2'::jsonb ->> 'sandbox' = :'d1'::jsonb ->> 'sandbox' and whoami() -> 'lenses' -> 0 ->> 'kind' = 'student' and not t_allowed(family_app()) and student_screen('To do')::text ~ 'Cells: quick check', 'Changing user makes them the student, in the same copy, and the parent''s view is gone');
select t_ok((select count(*) from jsonb_array_elements(demo_people()) p where p ->> 'lens' in ('family', 'student')) = 2, 'Both are on the list to choose from');
select start_demo('campus_teacher');
select t_ok(whoami() -> 'person' ->> 'name' = 'Demo Teacher' and not t_allowed(student_app()) and not t_allowed(family_app()) and t_allowed(shared_screen('learning', 'Family messages')), 'and the teacher after that is only the teacher');

-- ===================================================================== the phone's own notice
reset role; update guardians set auth_user_id = fa_uid('maria') where id = 'd6000000-0000-0000-0000-000000000001'; set role authenticated;
select fa('maria');
select t_ok((select array_agg(k order by k) from jsonb_object_keys(family_news(now() - interval '1 day')) k) = '{allowed,news}' and jsonb_typeof(family_news(null) -> 'news') = 'boolean', 'What the phone asks for a notice comes back as yes or no, with no name, grade or amount in it');
