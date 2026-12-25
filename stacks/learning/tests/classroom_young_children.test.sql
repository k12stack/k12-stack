-- fixture: none
-- Young children (0692): a badge or a picture, what it opens, and every door it must not open.
\i stacks/learning/tests/classroom_setup.sql
reset role;
select set_config('k12.sis_key', repeat('k', 40), false);
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.n(p_sql text) returns bigint language plpgsql security definer as $$ declare n bigint; begin execute p_sql into n; return n; end $$;
create function pg_temp.did(p_sql text) returns void language plpgsql security definer as $$ begin execute p_sql; end $$;
create function pg_temp.word(p_sql text) returns text language plpgsql security definer as $$ declare n text; begin execute p_sql into n; return n; end $$;
\set CY  'f0000000-0000-0000-0000-000000000003'
\set DEE 'f0000000-0000-0000-0000-000000000004'
-- Ava and Bo are five, Cy has no birth date on file, and Dee is fourteen. Nobody has an account but the grown-ups and Dee.
update students set grade = 'K', auth_user_id = null, birth_date = current_date - interval '5 years 2 months' where id in (:'AVA', :'BO');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'CY', 'S-1003', 'Cy', 'Sample', null, 'K', 'c0000000-0000-0000-0000-000000000001'), (:'DEE', 'S-1004', 'Dee', 'Sample', current_date - interval '14 years', '00K', 'c0000000-0000-0000-0000-000000000001');
create temp table kept (k text primary key, v text); grant all on kept to anon, authenticated;
create function pg_temp.keep(p_k text, p_v text) returns void language sql as $$ insert into kept values (p_k, p_v) on conflict (k) do update set v = excluded.v $$;
set role authenticated;
select who(:'PRIN');
select enroll_student(:'cls', 'S-1003'), enroll_student(:'cls', 'S-1004');

-- ===== Off until the district says so =====
select who(:'TCH');
select t_ok(save_picture_class(:'cls') ->> 'reason' ~ 'not turned on in this district', 'It is off when a district starts');
select t_ok(shared_screen('learning', 'Picture sign-in')::text ~ 'counsel decides first', 'and the teacher''s page says who decides');
select pg_temp.set_to('lms_picture_sign_in', 'true');
select t_ok(save_picture_class(:'cls') ->> 'reason' ~ 'not turned on', 'The switch alone is not enough: nobody at counsel is written down');
select pg_temp.set_to('lms_picture_counsel', '"J. Rivera, district counsel, August 3"'), pg_temp.set_to('lms_picture_from', '"00:00"'), pg_temp.set_to('lms_picture_until', '"24:00"'), pg_temp.set_to('lms_picture_school_days', 'false');
select who(:'TCH2');
select t_ok(not t_allowed(save_picture_class(:'cls')) and not t_allowed(open_picture_device(:'cls')) and not t_allowed(picture_badge_sheet(:'cls')) and not t_allowed(new_picture_badge(:'cls', :'AVA')) and not t_allowed(stop_picture_badge(:'cls', :'AVA'))
   and not t_allowed(set_child_picture(:'cls', :'AVA', 'dog')) and not t_allowed(let_picture_try(:'cls', :'AVA')) and not t_allowed(give_picture_badge(:'cls', :'DEE')) and not t_allowed(set_child_voice(:'cls', :'AVA', true)) and not t_allowed(close_picture_devices(:'cls')), 'Another teacher sets up nothing here');
select who(:'PRIN');
select t_ok(not t_allowed(open_picture_device(:'cls')) and not t_allowed(picture_badge_sheet(:'cls')) and not t_allowed(new_picture_badge(:'cls', :'AVA')), 'nor does the principal');
select who(:'TCH');
select t_ok(not t_allowed(open_picture_device(:'cls')) and not t_allowed(picture_badge_sheet(:'cls')), 'nothing opens before the class is turned on');
select t_ok((save_picture_class(:'cls') ->> 'added')::int = 3, 'The teacher turns it on: the three young children get a picture, and Dee, who has a sign-in of their own, does not');

-- ===== Badges =====
select picture_badge_sheet(:'cls') as sheet \gset
select t_ok(jsonb_array_length(:'sheet'::jsonb -> 'blocks' -> 1 -> 'x') = 3 and :'sheet' !~* 'Ava|Sample|S-100|"name"' and :'sheet' !~ :'AVA', 'Three badges, with no name, number or id on them');
select t_ok((select bool_and(b ->> 'code' ~ '^K12P[0-9A-F]{32}[A-Z2-9]{32}$') and count(distinct b ->> 'code') = 3 from jsonb_array_elements(:'sheet'::jsonb -> 'blocks' -> 1 -> 'x') b), 'and each holds a different long random word');
select pg_temp.keep(s.first_name, picture_badge_sheet(:'cls', s.id) -> 'blocks' -> 1 -> 'x' -> 0 ->> 'code') from (values (:'AVA'::uuid, 'Ava'), (:'BO', 'Bo'), (:'CY', 'Cy')) s(id, first_name);
select t_ok(not t_allowed(picture_badge_sheet(:'cls', :'DEE')) and pg_temp.n('select count(*) from picture_badges where secret_hash like ''K12P%''') = 0, 'Dee has none, and the word itself is nowhere in plain sight');
select pg_temp.set_to('lms_picture_names', 'true');
select t_ok(picture_badge_sheet(:'cls') ::text ~ '"name": "Ava"' and picture_badge_sheet(:'cls')::text !~ 'Sample', 'A district may show a first name, never more');
select pg_temp.set_to('lms_picture_names', 'false');

-- Work: one due today, one next week, one draft, and a quiz of taps
-- Due at the end of the district's own day, so none of it is late whatever the hour the tests run (work is due at 4:00 PM otherwise)
select pg_temp.set_to('lms_default_due_time', '"23:59"');
\set today '(now() at time zone ''America/Chicago'')::date'
select put_file('cat.png', 'cat', 100, null, :'cls') as pic \gset
select put_file('later.png', 'later', 100, null, :'cls') as pic2 \gset
select save_file_words(:'pic', 'A cat on a mat');
select save_assignment(:'cls', 'Draw a cat', '**Draw** a cat.', null, null, null, :today, '{}', true) ->> 'id' as w1 \gset
select save_assignment(:'cls', 'Next week', 'Secret for later', null, null, null, :today + 7, '{}', true) ->> 'id' as w2 \gset
select set_assignment_files(:'w1', ids(:'pic'), '[]'), set_assignment_files(:'w2', ids(:'pic2'), '[]');
select save_assignment(:'cls', 'Not posted', 'Draft words', null, null, null, :today, '{}', false) ->> 'id' as w3 \gset
select save_quiz(:'cls', 'Which is a cat', '[{"kind":"choice","prompt":"Tap the cat","points":1,"choices":[{"id":"a","text":"Cat"},{"id":"b","text":"Dog"}],"answer":"a"},{"kind":"true_false","prompt":"A cat says meow","points":1,"answer":true}]', '{}', 'Tap one', null, null, current_date, true) ->> 'id' as q1 \gset
select save_quiz(:'cls', 'Write about it', '[{"kind":"essay","prompt":"Tell me more","points":1}]', '{}', null, null, null, current_date, true) ->> 'id' as q2 \gset
reset role;
update assignments set publish_at = now() - interval '3 days', created_at = now() - interval '3 days' where id = :'w2';

-- ===== A child's own badge =====
set role anon;
select who(null);
select public_picture_badge((select v from kept where k = 'Ava')) as inn \gset
select t_ok(t_allowed(:'inn'::jsonb) and :'inn'::jsonb ->> 'session' ~ '^[0-9a-f]{96}$' and :'inn' !~* 'ava|sample', 'Ava''s badge lets her in, with no account, and says nothing about her');
select :'inn'::jsonb ->> 'session' as ava \gset
select t_ok((:'inn'::jsonb ->> 'ends_at')::timestamptz <= now() + interval '61 minutes', 'for an hour, the district''s own number');
select public_picture_today(:'ava') as today \gset
select t_ok(jsonb_array_length(:'today'::jsonb -> 'items') = 2 and :'today' ~ 'Draw a cat' and :'today' ~ 'Which is a cat' and :'today' !~ 'Next week|Secret|Not posted|Write about|Ava|Sample|S-100|\*\*', 'She sees today''s two pieces, and nothing else: no name, no later work, no draft, nothing to type');
select t_ok(:'today'::jsonb -> 'items' -> 0 -> 'pictures' -> 0 ->> 'words' = 'A cat on a mat' or :'today'::jsonb -> 'items' -> 1 -> 'pictures' -> 0 ->> 'words' = 'A cat on a mat', 'with the words her teacher wrote for the picture');
select t_ok(t_allowed(public_picture_file(:'ava', :'pic')) and not t_allowed(public_picture_file(:'ava', :'pic2')) and not t_allowed(public_picture_file(:'ava', gen_random_uuid())), 'A picture on today''s work opens. One on later work does not');
-- Every student function, one by one: someone with no sign-in can't even call it, whatever word they hold
reset role;
select t_ok(count(*) >= 20 and bool_and(not has_function_privilege('anon', p.oid, 'execute')), format('All %s functions that ask who the student is are closed to a badge', count(*)))
  from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prosrc ~ 'current_student_id\(\)' and p.proname <> 'current_student_id';
select t_ok(count(*) = 0, 'Someone with no sign-in can run the ten doors of this file, the public pages, and nothing of the classroom''s: ' || coalesce(string_agg(p.proname, ', '), 'none'))
  from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('anon', p.oid, 'execute') and p.proname !~ '^(public_|current_org$|t_|who$|put_file$|ids$)' ;
select t_ok(count(*) = 10, 'There are ten') from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname ~ '^public_picture_';
select t_ok(count(*) = 0, 'No table of this file, and none of the classroom''s, answers someone with no sign-in: ' || coalesce(string_agg(c.relname, ', '), 'none'))
  from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and has_table_privilege('anon', c.oid, 'select') and c.relname ~ '^(picture_|learning_|class|assignments|submissions|submission_|grades|quiz|students|people|guardians|student_|work_|settings)' and exists (select 1 from pg_policies y where y.tablename = c.relname and ('anon' = any (y.roles) or 'public' = any (y.roles)) and y.permissive = 'PERMISSIVE');
set role anon;
select t_ok(t_error(x) ~ 'permission denied', 'Refused: ' || x) from unnest(array['select my_todo()', 'select student_home()', 'select student_app()', format('select my_work_detail(%L)', :'w1'), format('select my_quiz(%L)', :'q1'), format('select start_quiz(%L)', :'q1'),
  'select save_quiz_answers(gen_random_uuid(), ''{}'')', 'select hand_in_quiz(gen_random_uuid(), ''{}'')', format('select submit_work(%L, ''x'')', :'w1'), format('select save_draft(%L, ''x'')', :'w1'), format('select unsubmit_work(%L)', :'w1'),
  format('select save_group_work(%L, 0, ''x'')', :'w1'), format('select submit_work_later(%L, ''m'', now())', :'w1'), 'select my_work_to_take()', 'select student_screen(''Grades'')', format('select class_page(%L)', :'cls'), format('select class_tools(%L)', :'cls'),
  'select mark_item_done(gen_random_uuid(), true)', format('select learning_file_path(''a.png'', repeat(''a'', 64), 5, %L)', :'w1'), format('select add_learning_file(%L, ''a.png'', 5)', concat_ws('/', :'ORG', :'cls', 'work', :'w1', :'AVA', repeat('a', 64) || '.png')),
  'select link_student_account(''x'')', 'select lti_begin_launch(gen_random_uuid())', format('select family_work_detail(%L, %L)', :'AVA', :'w1'), format('select family_grades(%L)', :'AVA'), format('select class_gradebook(%L)', :'cls'), format('select grading_desk(%L)', :'w1'),
  'select shared_screen(''learning'', ''Picture sign-in'')', format('select picture_badge_sheet(%L)', :'cls'), format('select open_picture_device(%L)', :'cls'), format('select new_picture_badge(%L, %L)', :'cls', :'AVA'), format('select _picture_child(%L)', :'ava'), 'select _picture_recordings_due(null)']) x;
reset role;
select t_ok(current_student_id() is null, 'and nothing here ever says who the student is to the rest of K12 Stack');
create function pg_temp.after_today(p text) returns uuid language plpgsql as $$ begin perform public_picture_today(p); return current_student_id(); end $$;
select t_ok(pg_temp.after_today(:'ava') is null, 'not even in the same breath as her own page');
-- A grown-up's or an older student's sign-in is no help either
set role authenticated;
select who(:'GB');
select t_ok(not t_allowed(family_work_detail(:'AVA', :'w1')), 'Bo''s parent, holding Ava''s word, still opens only what is theirs');

-- ===== Turning work in =====
reset role; set role anon; select who(null);
select t_ok(public_picture_add(:'ava', :'w1', 'photo', 'jpg', repeat('a', 64), 100) ->> 'reason' ~ 'isn''t turned on' and public_picture_add(:'ava', :'w1', 'voice', 'wav', repeat('a', 64), 100, 5) ->> 'reason' ~ 'isn''t turned on', 'No photo and no voice until the district turns each one on');
select t_ok(not t_allowed(public_picture_add(:'ava', :'w1', 'drawing', 'html', repeat('a', 64), 100)) and not t_allowed(public_picture_add(:'ava', :'w1', 'drawing', 'png', '../../x', 100)) and not t_allowed(public_picture_add(:'ava', :'w1', 'drawing', 'png', repeat('a', 64), 99999999))
   and not t_allowed(public_picture_add(:'ava', :'w2', 'drawing', 'png', repeat('a', 64), 100)) and not t_allowed(public_picture_add(:'ava', :'q1', 'drawing', 'png', repeat('a', 64), 100)), 'Only a picture, of a fair size, on today''s work');
select public_picture_add(:'ava', :'w1', 'drawing', 'png', repeat('a', 64), 100) as place \gset
select t_ok(:'place'::jsonb ->> 'path' = concat_ws('/', :'ORG', :'cls', 'work', :'w1', :'AVA', repeat('a', 64) || '.png') and not (:'place'::jsonb ->> 'stored')::boolean, 'A drawing has one place to go, in her own folder');
select t_ok(not t_allowed(public_picture_turn_in(:'ava', :'w1', '{}')) and not t_allowed(public_picture_turn_in(:'ava', :'w1', array[:'pic']::uuid[])), 'Nothing is turned in with nothing in it, or with somebody else''s file');
reset role;
select t_ok(not (public_picture_add(:'ava', :'w1', 'drawing', 'png', repeat('a', 64), 100) ->> 'stored')::boolean and not has_function_privilege('anon', '_picture_file_in(text,uuid,text,text,text,bigint,int)', 'execute') and not has_function_privilege('authenticated', '_picture_file_in(text,uuid,text,text,text,bigint,int)', 'execute'), 'Asking twice does not put it there: only our own service stores a file and says so');
select _picture_file_in(:'ava', :'w1', 'drawing', 'png', repeat('a', 64), 100) ->> 'id' as f1 \gset
set role anon;
select t_ok(t_allowed(public_picture_turn_in(:'ava', :'w1', array[:'f1']::uuid[])) and (public_picture_turn_in(:'ava', :'w1', array[:'f1']::uuid[]) ->> 'already')::boolean, 'It is stored, and turned in once however often she presses');
select t_ok((select (i ->> 'done')::boolean from jsonb_array_elements(public_picture_today(:'ava') -> 'items') i where i ->> 'id' = :'w1') and not t_allowed(public_picture_add(:'ava', :'w1', 'drawing', 'png', repeat('b', 64), 100)), 'and it shows as done, with nothing more to add');
-- Bo can't use Ava's drawing
select public_picture_badge((select v from kept where k = 'Bo')) ->> 'session' as bo \gset
select t_ok(not t_allowed(public_picture_turn_in(:'bo', :'w1', array[:'f1']::uuid[])), 'Bo can''t turn in Ava''s drawing');
reset role; set role authenticated; select who(:'TCH');
select t_ok((select s ->> 'state' = 'submitted' and (s ->> 'files')::int = 1 from jsonb_array_elements(grading_desk(:'w1') -> 'students') s where s ->> 'id' = :'AVA') and shared_screen('learning', 'Picture sign-in')::text ~ '1 of 3 in', 'The teacher finds it on the grading desk, and on the Picture sign-in page');
select t_ok(shared_screen('learning', 'Picture sign-in')::text ~ ('"ref": "' || :'w1' || '/' || :'AVA' || '"'), 'which opens it on the child who turned it in');
select t_ok(t_allowed(return_work(:'w1', :'AVA', 'Add its tail')), 'and sends it back');
reset role; set role anon; select who(null);
select t_ok((select i ->> 'note' from jsonb_array_elements(public_picture_today(:'ava') -> 'items') i where i ->> 'id' = :'w1') = 'Add its tail', 'She sees it again, with what to do');
select t_ok(t_allowed(public_picture_turn_in(:'ava', :'w1', array[:'f1']::uuid[])), 'and turns it in again');

-- ===== A quiz of taps =====
select t_ok(not t_allowed(public_picture_quiz(:'ava', :'q2')) and not t_allowed(public_picture_quiz(:'ava', :'w1')), 'A quiz to write in is not here');
select public_picture_quiz(:'ava', :'q1') as quiz \gset
select t_ok(jsonb_array_length(:'quiz'::jsonb -> 'questions') = 2 and :'quiz' !~ 'answer|points|salt|feedback', 'The questions come with no answers and no points');
select q ->> 'id' as qa, (select c ->> 'id' from jsonb_array_elements(q -> 'choices') c where c ->> 'words' = 'Cat') as cat from jsonb_array_elements(:'quiz'::jsonb -> 'questions') q where q ->> 'kind' = 'choice' \gset
select q ->> 'id' as qb from jsonb_array_elements(:'quiz'::jsonb -> 'questions') q where q ->> 'kind' = 'true_false' \gset
select t_ok(public_picture_quiz_in(:'ava', :'q1', jsonb_build_object(:'qa', :'cat')) ->> 'reason' ~ 'Answer each one', 'One is still to answer');
select t_ok(public_picture_quiz_in(:'ava', :'q1', jsonb_build_object(:'qa', :'cat', :'qb', true)) = '{"allowed": true}', 'Both answered: turned in, and no score comes back');
select t_ok(not t_allowed(public_picture_quiz(:'ava', :'q1')), 'and it is done');
select t_ok(pg_temp.n(format('select score from grades where assignment = %L and student = %L', :'q1', :'AVA')) = 2 , 'The teacher has the score');

-- ===== Leaving, a lost badge, an old one =====
select t_ok(t_allowed(public_picture_bye(:'bo')) and (public_picture_today(:'bo') ->> 'over')::boolean, 'Bye signs Bo out');
select t_ok((public_picture_today(repeat('a', 96)) ->> 'over')::boolean and (public_picture_today(null) ->> 'over')::boolean and (public_picture_today('x''; drop') ->> 'over')::boolean and (public_picture_faces(:'ava') ->> 'over')::boolean and (public_picture_today(replace(:'ava', left(:'ava', 32), repeat('b', 32))) ->> 'over')::boolean, 'A word that was made up, or is for something else, opens nothing');
reset role; set role authenticated; select who(:'TCH');
select t_ok(t_allowed(new_picture_badge(:'cls', :'AVA')), 'Ava lost her badge: one press makes a new one');
select pg_temp.keep('AvaNew', picture_badge_sheet(:'cls', :'AVA') -> 'blocks' -> 1 -> 'x' -> 0 ->> 'code');
reset role; set role anon; select who(null);
select t_ok((public_picture_today(:'ava') ->> 'over')::boolean, 'Whoever was in with the old one is out at once');
select t_ok(public_picture_badge((select v from kept where k = 'Ava')) ->> 'reason' ~ 'was replaced', 'and the old one opens nothing');
select t_ok(pg_temp.n(format('select count(*) from notifications where person = %L and topic = ''learning.picture_tries''', :'TCH')) = 1, 'The teacher is told someone tried it');
select t_ok(not t_allowed(public_picture_badge((select v from kept where k = 'Ava'))) and pg_temp.n(format('select count(*) from notifications where person = %L and topic = ''learning.picture_tries''', :'TCH')) = 1, 'once an hour, not every time');
select t_ok(t_allowed(public_picture_badge(lower((select v from kept where k = 'AvaNew')) || E'\n')), 'The new one works, from a scanner that types small letters and Enter');
reset role; set role authenticated; select who(:'TCH');
select t_ok(t_allowed(stop_picture_badge(:'cls', :'CY')) and not t_allowed(stop_picture_badge(:'cls', :'CY')), 'A badge can be stopped without a new one');

-- ===== A device the teacher opens =====
select open_picture_device(:'cls') as dev \gset
select :'dev'::jsonb ->> 'device' as d1 \gset
reset role; set role anon; select who(null);
select public_picture_faces(:'d1') as faces \gset
select t_ok(jsonb_array_length(:'faces'::jsonb -> 'faces') = 3 and :'faces' !~* 'ava|"bo"|sample|name', 'It shows the three pictures and no names');
select pg_temp.word(format('select icon from picture_students where student = %L', :'BO')) as bopic, pg_temp.word(format('select icon from picture_students where student = %L', :'AVA')) as avapic \gset
select public_picture_tap(:'d1', :'bopic') ->> 'session' as bo2 \gset
select t_ok(jsonb_array_length(public_picture_today(:'bo2') -> 'items') = 2, 'Bo taps his picture and is in');
select public_picture_tap(:'d1', :'avapic') ->> 'session' as ava2 \gset
select t_ok((public_picture_today(:'bo2') ->> 'over')::boolean and t_allowed(public_picture_today(:'ava2')), 'Ava taps hers next, and Bo is out: one child at a time');
select t_ok(not t_allowed(public_picture_tap(:'d1', 'zebra')) and (public_picture_tap('no', :'bopic') ->> 'over')::boolean, 'A picture nobody has, and a device nobody opened, let nobody in');
reset role; set role authenticated; select who(:'TCH');
select t_ok(t_allowed(set_child_picture(:'cls', :'AVA', :'bopic')) and pg_temp.word(format('select icon from picture_students where student = %L', :'BO')) = :'avapic' and not t_allowed(set_child_picture(:'cls', :'AVA', 'photo')), 'The teacher gives Ava Bo''s picture, and the two trade');
select t_ok(t_allowed(save_picture_class(:'cls', true, true, true)), 'Two secret pictures as well');
reset role; set role anon; select who(null);
select t_ok((public_picture_today(:'ava2') ->> 'over')::boolean, 'Those who came in without them are out');
select t_ok((public_picture_tap(:'d1', :'avapic') ->> 'needs')::boolean and jsonb_array_length(public_picture_tap(:'d1', :'avapic') -> 'pictures') = 12, 'Bo taps his picture and is asked for the two');
select pg_temp.word(format('select _picture_open_secret(password) from picture_students where student = %L', :'BO')) as pw \gset
select t_ok(t_allowed(public_picture_tap(:'d1', :'avapic', array[split_part(:'pw', ' ', 2), split_part(:'pw', ' ', 1)])), 'The right two, in any order, let him in');
select array_agg(key) as no from (select key from pg_temp.word('select string_agg(key, '','') from _picture_words()') w, unnest(string_to_array(w, ',')) key where key <> all (string_to_array(:'pw', ' ')) limit 2) x \gset
select t_ok((public_picture_tap(:'d1', :'avapic', :'no') ->> 'wrong')::boolean and (public_picture_tap(:'d1', :'avapic', :'no') ->> 'wrong')::boolean and (public_picture_tap(:'d1', :'avapic', :'no') ->> 'wait')::int = 30, 'Three wrong tries, and he waits');
select t_ok((public_picture_tap(:'d1', :'avapic', string_to_array(:'pw', ' ')) ->> 'wait')::int = 30, 'Even the right two wait');
select pg_temp.did('update picture_students set wrong_at = now() - interval ''1 minute'''), public_picture_tap(:'d1', :'avapic', :'no') is not null, pg_temp.did('update picture_students set wrong_at = now() - interval ''1 minute''');
select public_picture_tap(:'d1', :'avapic', :'no') is not null, pg_temp.did('update picture_students set wrong_at = now() - interval ''1 minute''');
select t_ok((public_picture_tap(:'d1', :'avapic', :'no') ->> 'locked')::boolean and (public_picture_tap(:'d1', :'avapic', string_to_array(:'pw', ' ')) ->> 'locked')::boolean, 'Six, and only the teacher opens it again');
reset role; set role authenticated; select who(:'TCH');
select t_ok(shared_screen('learning', 'Picture sign-in')::text ~ 'Let them try again' and pg_temp.n(format('select count(*) from notifications where person = %L and body ~ ''six wrong tries''', :'TCH')) = 1, 'The teacher is told, and sees who');
select t_ok(t_allowed(let_picture_try(:'cls', :'BO', true)) and pg_temp.word(format('select _picture_open_secret(password) from picture_students where student = %L', :'BO')) is not null, 'and lets Bo try again with two new pictures');
select save_picture_class(:'cls', true, true, false);
-- Guessing codes on a device: slowed, then the device closes
reset role; set role anon; select who(null);
create function pg_temp.guess(p_i int) returns text language sql as $$ select 'K12P' || upper(replace('a0000000-0000-0000-0000-000000000001', '-', '')) || rpad(translate(upper(md5(p_i::text)), '01', 'YZ'), 32, 'A') $$;
select t_ok(public_picture_badge('012345678905', :'d1') ->> 'reason' ~ 'not a class badge' and pg_temp.n('select count(*) from picture_tries where code is not null') = 0, 'The code on a snack is not a try');
do $$ begin for i in 1..12 loop perform public_picture_badge(pg_temp.guess(1), (select v from kept where k = 'd')); end loop; end $$;
select pg_temp.keep('d', :'d1');
do $$ begin for i in 1..12 loop perform public_picture_badge(pg_temp.guess(1), (select v from kept where k = 'd')); end loop; end $$;
select t_ok(t_allowed(public_picture_faces(:'d1')), 'One wrong badge scanned twelve times is one wrong badge');
do $$ begin for i in 1..5 loop perform public_picture_badge(pg_temp.guess(i), (select v from kept where k = 'd')); end loop; end $$;
select t_ok((public_picture_badge((select v from kept where k = 'Bo'), :'d1') ->> 'wait')::int = 30, 'After five different ones, even a right badge waits half a minute');
do $$ begin for i in 6..10 loop perform pg_temp.did('update picture_tries set at = at - interval ''31 seconds'''); perform public_picture_badge(pg_temp.guess(i), (select v from kept where k = 'd')); end loop; end $$;
select t_ok((public_picture_faces(:'d1') ->> 'over')::boolean and pg_temp.n(format('select count(*) from notifications where person = %L and body ~ ''Ten wrong badges''', :'TCH')) = 1, 'After ten the device closes, and the teacher is told');
-- Anywhere else, by where it came from
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.9"}', false);
do $$ begin for i in 21..30 loop perform pg_temp.did('update picture_tries set at = at - interval ''31 seconds'''); perform public_picture_badge(pg_temp.guess(i)); end loop; end $$;
select pg_temp.did('update picture_tries set at = at - interval ''31 seconds''');
select t_ok(t_allowed(public_picture_badge((select v from kept where k = 'Bo'))), 'A right badge still works there: a whole school may share one address');
select t_ok((public_picture_badge(pg_temp.guess(31)) ->> 'stopped')::boolean and pg_temp.n('select count(*) from picture_tries where who ~ ''203''') = 0, 'Ten wrong ones from one place, and the next wrong one there is told to stop. No address is kept');
select set_config('request.headers', '{"cf-connecting-ip":"203.0.113.10"}', false);
select t_ok(t_allowed(public_picture_badge((select v from kept where k = 'Bo'))), 'Another place is not');
select t_ok(pg_temp.n('select count(*) from audit_log where action = ''learning.picture.sign_in'' and outcome = ''Denied''') >= 20 and pg_temp.n('select count(*) from audit_log where action = ''learning.picture.sign_in'' and outcome = ''Allowed''') >= 5, 'Every one of them is in the audit log');

-- ===== Older students, other classes, staff =====
reset role; set role authenticated; select who(:'TCH');
select t_ok(shared_screen('learning', 'Picture sign-in')::text ~ 'Give a badge too' and t_allowed(give_picture_badge(:'cls', :'DEE')), 'The teacher gives Dee one too');
select pg_temp.keep('Dee', picture_badge_sheet(:'cls', :'DEE') -> 'blocks' -> 1 -> 'x' -> 0 ->> 'code');
reset role; set role anon; select who(null);
select public_picture_badge((select v from kept where k = 'Dee')) ->> 'session' as dee \gset
select t_ok(t_allowed(public_picture_today(:'dee')), 'and it works');
reset role; set role authenticated; select who(:'TCH');
select t_ok(t_allowed(give_picture_badge(:'cls', :'DEE', false)), 'It can be taken back');
reset role; set role anon; select who(null);
select t_ok((public_picture_today(:'dee') ->> 'over')::boolean and not t_allowed(public_picture_badge((select v from kept where k = 'Dee'))), 'and then it opens nothing');
reset role;
-- A second class with badges of its own
set role authenticated; select who(:'PRIN');
select save_class('MATH3', 'RBE', '2026-27', '02', '2', 'tina@d.example') ->> 'id' as cls2 \gset
select enroll_student(:'cls2', 'S-1001');
select who(:'TCH2');
select t_ok(t_allowed(save_picture_class(:'cls2')), 'Ava''s other teacher uses it too');
select pg_temp.keep('Ava2', picture_badge_sheet(:'cls2', :'AVA') -> 'blocks' -> 1 -> 'x' -> 0 ->> 'code');
select who(:'TCH');
select open_picture_device(:'cls') ->> 'device' as d2 \gset
reset role; set role anon; select who(null);
select t_ok(public_picture_badge((select v from kept where k = 'Ava2'), :'d2') ->> 'reason' ~ 'another class', 'A badge for one class doesn''t work on another class''s device');
select public_picture_badge((select v from kept where k = 'Ava2')) ->> 'session' as other \gset
select t_ok(public_picture_today(:'other') -> 'items' = '[]' and not t_allowed(public_picture_turn_in(:'other', :'w1', array[:'f1']::uuid[])) and not t_allowed(public_picture_file(:'other', :'pic')), 'and shows that class''s work only');
-- She leaves the class; her grade changes; the class stops
select public_picture_tap(:'d2', :'bopic') ->> 'session' as ava3 \gset
select t_ok(t_allowed(public_picture_today(:'ava3')), 'Ava is in on the new device');
select pg_temp.did(format('update students set grade = ''5'' where id = %L', :'AVA'));
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean, 'In a grade the district did not choose, she is out at once');
select pg_temp.did(format('update students set grade = ''K'', birth_date = current_date - interval ''13 years 1 day'' where id = %L', :'AVA'));
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean, 'and once she is old enough for her own sign-in');
select pg_temp.did(format('update students set birth_date = null where id = %L', :'AVA'));
select t_ok(t_allowed(public_picture_today(:'ava3')), 'With no birth date on file she may');

-- ===== Hours =====
select pg_temp.set_to('lms_picture_until', to_jsonb(to_char((now() at time zone 'America/Chicago') - interval '1 minute', 'HH24:MI'))), pg_temp.set_to('lms_picture_from', '"00:00"');
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean and (public_picture_faces(:'d2') ->> 'over')::boolean and public_picture_badge((select v from kept where k = 'Bo')) ->> 'reason' ~ 'closed right now' or to_char(now() at time zone 'America/Chicago', 'HH24:MI') = '00:00', 'After closing time every door is shut');
select pg_temp.set_to('lms_picture_until', '"half past three"');
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean, 'An hour nobody can read keeps it shut');
select pg_temp.set_to('lms_picture_until', '"24:00"'), pg_temp.set_to('lms_picture_school_days', 'true');
select pg_temp.did('insert into school_years (id, name, starts_on, ends_on) values (''aa000000-0000-0000-0000-000000000001'', ''Test year'', current_date - 100, current_date + 100) on conflict do nothing');
select pg_temp.did('insert into school_days (year, day, kind) values (''aa000000-0000-0000-0000-000000000001'', (now() at time zone ''America/Chicago'')::date, ''holiday'') on conflict do nothing');
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean and public_picture_badge((select v from kept where k = 'Bo')) ->> 'reason' ~ 'no school today', 'A holiday is not a school day');
select pg_temp.set_to('lms_picture_school_days', 'false');
select pg_temp.did('update picture_sessions set ends_at = now() - interval ''1 second'' where ended_at is null');
select t_ok((public_picture_today(:'ava3') ->> 'over')::boolean, 'and when its time is up a session is over');

-- ===== A child's voice =====
select pg_temp.set_to('lms_picture_voice', 'true');
select public_picture_badge((select v from kept where k = 'Bo')) ->> 'session' as bo3 \gset
select t_ok(not t_allowed(public_picture_add(:'bo3', :'w1', 'voice', 'wav', repeat('c', 64), 100, 61)) and not t_allowed(public_picture_add(:'bo3', :'w1', 'voice', 'mp3', repeat('c', 64), 100, 5)), 'A recording is a minute at most');
select public_picture_add(:'bo3', :'w1', 'voice', 'wav', repeat('c', 64), 100, 5) ->> 'path' as vp \gset
reset role;
select _picture_file_in(:'bo3', :'w1', 'voice', 'wav', repeat('c', 64), 100, 5) ->> 'id' as v1 \gset
set role anon;
select t_ok(t_allowed(public_picture_turn_in(:'bo3', :'w1', array[:'v1']::uuid[])), 'Bo turns in his voice');
reset role; set role authenticated;
select who(:'TCH'); select t_ok(learning_file_access(:'vp', false), 'His teacher can hear it');
select who(:'GB');  select t_ok(learning_file_access(:'vp', false), 'and his own parent');
select who(:'GA');  select t_ok(not learning_file_access(:'vp', false), 'not Ava''s parent');
select who(:'PRIN'); select t_ok(not learning_file_access(:'vp', false), 'not the principal');
select who(:'TCH2'); select t_ok(not learning_file_access(:'vp', false), 'not another teacher');
select who(:'CNI'); select t_ok(not learning_file_access(:'vp', false), 'not the curriculum office');
select who(:'TCH');
select t_ok(t_allowed(set_child_voice(:'cls', :'BO', false)), 'A family says no recordings');
reset role; set role anon; select who(null);
select t_ok(not (public_picture_today(:'bo3') ->> 'voice')::boolean and not t_allowed(public_picture_add(:'bo3', :'w1', 'voice', 'wav', repeat('d', 64), 100, 5)), 'and his page stops offering it');
reset role;
select t_ok(delete_after::date = (now() + interval '14 days')::date and child_voice, 'It has a last day') from learning_files where id = :'v1';
select t_ok(_picture_recordings_due(:'ORG') = '[]' and not _picture_recording_gone(:'ORG', :'v1'), 'Nothing is deleted before it');
select set_config('k12.org', :'ORG', false);
update learning_files set delete_after = now() - interval '1 minute' where id = :'v1';
set role authenticated; select who(:'TCH');
select t_ok(not learning_file_access(:'vp', false), 'Past it, nobody can hear it, deleted yet or not');
reset role;
select t_ok(jsonb_array_length(_picture_recordings_due(:'ORG')) = 1 and _picture_sweep() = 1, 'It is on the list to delete');
insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason) select 9901, 'Test matter', matter_type, '00000000-0000-0000-0000-000000000002', jsonb_build_object('records', jsonb_build_array('learning_files:' || :'v1')), 'A test' from (select 'Litigation' matter_type) x;
select t_ok(_picture_recordings_due(:'ORG') = '[]' and not _picture_recording_gone(:'ORG', :'v1'), 'A legal hold keeps it stored, still closed');
select set_config('k12.org', :'ORG', false);
update legal_holds set scope = '{"tables":["submissions"]}' where hold_no = 9901;
select t_ok(_picture_recordings_due(:'ORG') = '[]' and not _picture_recording_gone(:'ORG', :'v1') and (select files <> '[]' from submissions where assignment = :'w1' and student = :'BO'), 'and so does a hold on the work it was turned in with, which is left as it is');
-- Two hundred held recordings don't stand in front of one that isn't
insert into learning_files (assignment, class, student, path, name, ext, bytes, sha256, child_voice, voice, delete_after)
  select f.assignment, f.class, :'AVA', f.path || n, f.name, f.ext, f.bytes, md5(n::text) || md5(n::text), true, f.voice, now() - interval '2 days' from learning_files f, generate_series(1, 205) n where f.id = :'v1';
update legal_holds set scope = jsonb_build_object('records', (select jsonb_agg('learning_files:' || id) from learning_files where child_voice and student = :'AVA' and delete_after < now() - interval '1 day')) where hold_no = 9901;
select t_ok(jsonb_array_length(_picture_recordings_due(:'ORG')) = 1, 'Two hundred held ones don''t keep the next child''s from going');
-- One held row doesn't stop the clean-up of the others
update picture_sessions set ends_at = now() - interval '40 days', ended_at = now() - interval '40 days' where id in (select id from picture_sessions order by id limit 2);
select id as ps from picture_sessions where ends_at < now() - interval '30 days' order by id limit 1 \gset
update legal_holds set scope = jsonb_build_object('records', jsonb_build_array('picture_sessions:' || :'ps')) where hold_no = 9901;
select _picture_sweep() is not null as x \gset
select t_ok((select count(*) from picture_sessions where ends_at < now() - interval '30 days') = 1 and exists (select 1 from picture_sessions where id = :'ps'), 'The held one stays and the other old one goes');
update legal_holds set status = 'released' where hold_no = 9901; delete from learning_files where child_voice and student = :'AVA' and delete_after < now() - interval '1 day'; update legal_holds set status = 'active' where hold_no = 9901;
update legal_holds set status = 'released' where hold_no = 9901;
select t_ok(_picture_recording_gone(:'ORG', :'v1'), 'When the hold ends it goes');
select set_config('k12.org', :'ORG', false);
select t_ok(not exists (select 1 from learning_files where id = :'v1') and (select files = '[]' and note ~ 'was deleted on' from submissions where assignment = :'w1' and student = :'BO') and not exists (select 1 from submission_versions where files::text ~ :'v1'), 'The work says a recording was deleted, and nothing points to it');

-- ===== Stopping =====
set role authenticated; select who(:'TCH');
select t_ok(t_allowed(save_picture_class(:'cls', false)), 'The class stops using it');
reset role; set role anon; select who(null);
select t_ok((public_picture_today(:'bo3') ->> 'over')::boolean and (public_picture_faces(:'d2') ->> 'over')::boolean and not t_allowed(public_picture_badge((select v from kept where k = 'Bo'))), 'and every badge, device and session with it');
select t_ok(t_allowed(public_picture_badge((select v from kept where k = 'Ava2'))), 'The other class goes on');
select pg_temp.set_to('lms_picture_sign_in', 'false');
select t_ok(not t_allowed(public_picture_badge((select v from kept where k = 'Ava2'))), 'until the district turns it off');
reset role; set role authenticated; select who(:'PRIN');
select t_ok(shared_screen('learning', 'Picture sign-in')::text !~ 'Ava', 'A principal sees no child here');
