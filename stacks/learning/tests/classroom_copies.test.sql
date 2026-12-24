-- fixture: none
-- A copy of a Google or Microsoft file for each student (0688): off until three keys are turned, who may do what, the work list, the access that
-- follows the work, groups, students who come late, failures, ending a sign-in, and what never leaves. The server function is played by service_role.
\i stacks/learning/tests/classroom_setup.sql
reset role;
\set ARCH '00000000-0000-0000-0000-000000000001'
\set COO  '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set SC '50000000-0000-0000-0000-00000000000c'
\set CY 'f0000000-0000-0000-0000-000000000003'
insert into auth.users (id) values (:'SC');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, auth_user_id) values (:'CY', 'S-1003', 'Cy', 'Zuna', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', :'SC');
update students set email = lower(first_name) || '@students.d.example' where id in (:'AVA', :'BO');
create function pg_temp.st(p_assignment uuid) returns jsonb language sql as $$ select class_copies_state(p_assignment) $$;
create function pg_temp.srv(p text, variadic a text[] default '{}') returns jsonb language plpgsql security definer as $$ declare o uuid := 'a0000000-0000-0000-0000-000000000001'; begin
  return case p when 'claim' then class_copies_claim(o, a[1]::uuid, coalesce(a[2]::int, 10)) when 'due' then class_copies_due(o) when 'client' then class_copies_client(o, a[1]) end; end $$;
create function pg_temp.done(p_do text, p_id text, p_result jsonb, p_why text default null, p_again boolean default true) returns boolean language sql security definer as $$ select (class_copies_done('a0000000-0000-0000-0000-000000000001', p_do, p_id::uuid, p_result, p_why, p_again) ->> 'allowed')::boolean $$;
create function pg_temp.copy_of(p_assignment uuid) returns text language sql security definer as $$ select id::text from class_copies where assignment = p_assignment order by made_at desc limit 1 $$;
create function pg_temp.has(p_assignment uuid, p_student uuid) returns text language sql security definer as $$
  select coalesce((select access from class_copy_shares where item = _copy_item(p_assignment, p_student) and student = p_student), 'no row') $$;
create function pg_temp.want(p_assignment uuid, p_student uuid) returns text language sql security definer as $$ select _copy_want(_copy_item(p_assignment, p_student), p_student) $$;
create function pg_temp.sql(p text) returns void language plpgsql security definer as $$ begin execute p; end $$;
create function pg_temp.look(p text) returns text language plpgsql security definer as $$ declare r text; begin execute p into r; return r; end $$;
-- What the server function does with a list, the service saying yes to all of it: one step at a time, in separate statements
create function pg_temp.work(p_assignment uuid) returns int language plpgsql security definer as $$
declare c text := pg_temp.copy_of(p_assignment); r jsonb; j jsonb; n int := 0; round int;
begin
  for round in 1 .. 20 loop
    r := pg_temp.srv('claim', c, '10');
    exit when not (r ->> 'allowed')::boolean or jsonb_array_length(r -> 'jobs') = 0;
    for j in select e from jsonb_array_elements(r -> 'jobs') e loop
      n := n + 1;
      perform pg_temp.done(j ->> 'do', j ->> 'id', case j ->> 'do' when 'folder' then '{"folder":"fold1","url":"https://drive.google.com/drive/folders/fold1"}'
        when 'copy' then jsonb_build_object('file', 'file' || (j ->> 'number'), 'url', 'https://docs.google.com/document/d/file' || (j ->> 'number') || '/edit')
        else jsonb_build_object('access', j ->> 'want', 'permission', 'perm') end);
    end loop;
  end loop;
  return n;
end $$;
set role authenticated;
select who(:'PRIN'); select enroll_student(:'cls', 'S-1003');
select who(:'TCH');
select save_assignment(:'cls', 'Write a story', 'In your own words', 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w1 \gset
select save_assignment(:'cls', 'On paper', null, 'Daily work', 20, null, current_date + 5, '{}', true, p_submission_type => 'none') ->> 'id' as w2 \gset
select jsonb_build_object('id', 'src1', 'name', 'Story planner', 'kind', 'doc') as pick \gset

-- ===== Off until three keys are turned =====
select t_ok((select bool_and(not (s ->> 'open')::boolean and s ->> 'why' ~ 'has not connected') from jsonb_array_elements(pg_temp.st(:'w1') -> 'services') s), 'A district starts with both off, and the screen says who turns them on');
select t_ok(class_copies_start(:'w1', 'google_files', :'pick') ->> 'reason' ~ 'has not connected' and class_copies_may(:'w1', 'google_files') ->> 'reason' ~ 'has not connected', 'so nothing starts');
select who(:'ARCH'); select set_lms_connection('google_files', true, '{"client_id":"1.apps.example","app_id":"1"}') as r \gset
select t_ok(t_allowed(:'r') and (select c -> 'secret_names' = '["GOOGLE_FILES_CLIENT_SECRET", "TOKEN_ENCRYPTION_KEY"]' from jsonb_array_elements(lms_connections_state() -> 'connections') c where c ->> 'kind' = 'google_files'), 'The System Architect turns it on, and sees the names of the secrets to set');
select who(:'TCH'); select t_ok(class_copies_may(:'w1', 'google_files') ->> 'reason' ~ 'policy does not list Google', 'District policy has to list it');
select who(:'SUPT'); select assign_legal_role('records_management_officer', :'DANA', 'Minutes 1');
select who(:'COO'); select propose_legal_change('ai.connectors', '{"google_files":{"data":["curriculum"]}}', 'Files', 'Memo') ->> 'id' as p1 \gset
select who(:'DANA'); select approve_legal_change(:'p1', 'records_management_officer');
select who(:'TCH'); select t_ok(class_copies_may(:'w1', 'google_files') ->> 'reason' ~ 'school email address' and t_allowed(connection_check('google_files', '{curriculum}')), 'and to allow the student''s school email address, though a link to one shared file works without it');
select who(:'COO'); select propose_legal_change('ai.connectors', '{"google_files":{"data":["curriculum","student_email"]},"microsoft_files":{"data":["curriculum","student_email"]}}', 'Copies', 'Memo') ->> 'id' as p2 \gset
select who(:'DANA'); select approve_legal_change(:'p2', 'records_management_officer');
select who(:'TCH'); select t_ok(t_allowed(class_copies_may(:'w1', 'google_files')) and class_copies_may(:'w1', 'microsoft_files') ->> 'reason' ~ 'has not connected Microsoft', 'Three keys turned: Google opens, Microsoft stays closed');
select t_ok((select s ->> 'sends' ~ 'never the student''s name' and s ->> 'sends' ~ 'school email address' from jsonb_array_elements(pg_temp.st(:'w1') -> 'services') s where s ->> 'provider' = 'google_files'), 'The screen says exactly what is sent');
select who(:'ARCH'); select set_lms_connection('microsoft_files', true, '{"client_id":"m1"}');
select who(:'TCH'); select t_ok(class_copies_may(:'w1', 'microsoft_files') ->> 'reason' ~ 'settings are not finished', 'Microsoft needs the district''s own tenant too');

-- ===== Who may =====
select who(:'TCH2'); select t_ok(not t_allowed(pg_temp.st(:'w1')) and not t_allowed(class_copies_may(:'w1', 'google_files')) and not t_allowed(class_copies_start(:'w1', 'google_files', :'pick')) and not t_allowed(class_copies_set(:'w1', 'go')), 'Another teacher can''t see, start or change them');
select who(:'PRIN'); select t_ok(not t_allowed(pg_temp.st(:'w1')) and not t_allowed(class_copies_start(:'w1', 'google_files', :'pick')), 'nor the principal');
select who(:'SA'); select t_ok(not t_allowed(pg_temp.st(:'w1')) and not t_allowed(class_copies_start(:'w1', 'google_files', :'pick')) and not t_allowed(class_copies_set(:'w1', 'remove')), 'nor a student');
select who(:'GA'); select t_ok(not t_allowed(pg_temp.st(:'w1')) and not t_allowed(class_copies_start(:'w1', 'google_files', :'pick')), 'nor a parent');
select t_ok(t_error('select class_copies_claim(''a0000000-0000-0000-0000-000000000001'', gen_random_uuid())') ~ 'permission denied' and t_error('select class_copies_done(''a0000000-0000-0000-0000-000000000001'', ''copy'', gen_random_uuid())') ~ 'permission denied'
  and t_error('select copy_pick_take(''a0000000-0000-0000-0000-000000000001'', gen_random_uuid(), ''x'')') ~ 'permission denied' and t_error('select class_copies_client(''a0000000-0000-0000-0000-000000000001'', ''google_files'')') ~ 'permission denied'
  and t_error('select class_copies_due(''a0000000-0000-0000-0000-000000000001'')') ~ 'permission denied' and t_error('select 1 from class_copies') ~ 'permission denied' and t_error('select 1 from copy_picks') ~ 'permission denied', 'The server''s own steps and the tables are closed to every browser');
select who(:'TCH');
select t_ok(class_copies_start(:'w2', 'google_files', :'pick') ->> 'reason' ~ 'isn''t turned in online' and class_copies_start(:'w1', 'canva', :'pick') ->> 'reason' ~ 'Google or Microsoft', 'Only work turned in online, only these two services');
select t_ok(not t_allowed(class_copies_start(:'w1', 'google_files', '{"id":"../x","kind":"doc"}')) and not t_allowed(class_copies_start(:'w1', 'google_files', '{"id":"src1","kind":"pdf"}')) and not t_allowed(class_copies_start(:'w1', 'google_files', null)), 'and only a file of the six kinds, with a plain id');

-- ===== A sign-in on its way back =====
select t_ok(t_allowed(oauth_state_put('google_files', :'ORG' || '.' || md5('g'), 'enc', 'x')), 'The teacher starts a sign-in');
reset role; set role service_role;
select t_ok(t_allowed(copy_pick_put(:'ORG', :'TCH', 'google_files', :'w1', 'handle-1', 'src1', 'a1', 'r1', now() + interval '1 hour')), 'It comes back and waits');
select copy_pick_take(:'ORG', :'TCH2', 'handle-1') as r \gset
select t_ok(not t_allowed(:'r') and :'r' !~ 'a1|r1', 'Someone else who opens the link gets nothing');
select t_ok(not t_allowed(copy_pick_take(:'ORG', :'TCH', 'handle-1')), 'and it is used up');
select t_ok((class_copies_due(:'ORG') -> 'revoke' -> 0 ->> 'token_enc') = 'r1', 'and is ended at Google too');
select copy_pick_put(:'ORG', :'TCH', 'google_files', :'w1', 'handle-2', 'src1', 'a2', 'r2', now() + interval '1 hour');
select copy_pick_take(:'ORG', :'TCH', 'handle-2') as r \gset
select t_ok(t_allowed(:'r') and :'r'::jsonb ->> 'domain' = 'd.example' and :'r'::jsonb ->> 'picked' = 'src1' and not t_allowed(copy_pick_take(:'ORG', :'TCH', 'handle-2')), 'The same person takes it once, with the school domain the account must be on');
select copy_pick_put(:'ORG', :'TCH', 'google_files', :'w1', 'handle-3', 'src1', 'a3', 'r3', now() + interval '1 hour');
reset role; update copy_picks set created_at = now() - interval '11 minutes'; set role service_role;
select t_ok(not t_allowed(copy_pick_take(:'ORG', :'TCH', 'handle-3')), 'and not after ten minutes');
select oauth_tokens_put(:'ORG', :'TCH', 'google_files', 'a2', 'r2', now() + interval '1 hour');
reset role; delete from connection_revocations; set role authenticated;

-- ===== One set, one copy each =====
select who(:'TCH');
select t_ok(class_copies_start(:'w1', 'google_files', :'pick') = '{"allowed": true, "already": false}', 'The teacher chooses a file');
select t_ok((class_copies_start(:'w1', 'google_files', :'pick') ->> 'already')::boolean and pg_temp.look('select count(*) from class_copies') = '1', 'Pressed twice: still one set');
select t_ok(class_copies_start(:'w1', 'google_files', '{"id":"src2","kind":"doc","name":"Other"}') ->> 'reason' ~ 'already has copies, of Story planner', 'Another file waits until these are stopped');
select t_ok(pg_temp.look('select count(*) from class_copy_items') = '3' and (pg_temp.st(:'w1') -> 'copies' ->> 'left')::int = 3, 'Three students, three to make');
select pg_temp.copy_of(:'w1') as c1 \gset
select pg_temp.srv('claim', :'c1', '10') as r \gset
select t_ok(:'r'::jsonb -> 'jobs' -> 0 ->> 'do' = 'folder' and jsonb_array_length(:'r'::jsonb -> 'jobs') = 1 and jsonb_array_length(pg_temp.srv('claim', :'c1', '10') -> 'jobs') = 0, 'First the folder, and a second run at the same time gets nothing to do');
select pg_temp.done('folder', :'c1', '{"folder":"fold1","url":"https://drive.google.com/drive/folders/fold1"}');
select pg_temp.srv('claim', :'c1', '2') as r \gset
select t_ok(jsonb_array_length(:'r'::jsonb -> 'jobs') = 2 and :'r' !~ 'Ava|Sample|Zuna|students.d.example' and (:'r'::jsonb -> 'jobs' -> 0 -> 'again') = 'false', 'Two at a time, and no name or address goes with a copy to make');
select :'r'::jsonb -> 'jobs' -> 0 ->> 'id' as i1, :'r'::jsonb -> 'jobs' -> 1 ->> 'id' as i2 \gset
select t_ok((select count(*) = 1 from jsonb_array_elements(pg_temp.srv('claim', :'c1', '10') -> 'jobs')), 'A run beside it takes only the third');
select pg_temp.sql('update class_copy_items set claimed_until = null');
-- One fails, one never answered, one is made
select t_ok(pg_temp.done('copy', :'i1', '{"file":"file1","url":"https://docs.google.com/document/d/file1/edit"}') and pg_temp.done('copy', :'i2', '{}', 'full', false), 'One is made and one is refused');
select t_ok(not pg_temp.done('copy', :'i2', '{"file":"x","url":"https://evil.example/doc"}'), 'An address that isn''t Google''s is never kept');
select t_ok((select x ->> 'why' ~ 'drive is full' and (x ->> 'stuck')::boolean from jsonb_array_elements(pg_temp.st(:'w1') -> 'copies' -> 'items') x where x ->> 'state' <> 'made' and x ->> 'why' is not null), 'The teacher reads why, and the rest go on');
select pg_temp.srv('claim', :'c1', '10') as r \gset
select t_ok((select bool_or(j ->> 'do' = 'copy' and (j ->> 'again')::boolean) and not bool_or(j ->> 'id' = :'i2') and bool_or(j ->> 'do' = 'share' and j ->> 'want' = 'edit') from jsonb_array_elements(:'r'::jsonb -> 'jobs') j), 'The one that never answered is looked for before it is asked for again, and the one that is made is shared');
select t_ok((select string_agg(j ->> 'email', ',') from jsonb_array_elements(:'r'::jsonb -> 'jobs') j where j ->> 'do' = 'share') ~ '^(ava|bo)@students.d.example$', 'An address goes only with the share it is for');
select pg_temp.sql('update class_copy_items set claimed_until = null; update class_copy_shares set claimed_until = null');
select t_ok(t_allowed(class_copies_set(:'w1', 'go')), 'Try again');
select pg_temp.work(:'w1') as n \gset
select t_ok((pg_temp.st(:'w1') -> 'copies' ->> 'made')::int = 3 and pg_temp.has(:'w1', :'AVA') = 'edit' and pg_temp.has(:'w1', :'BO') = 'edit' and pg_temp.has(:'w1', :'CY') = 'none', 'All three are made, and shared with the two who have a school address');
select t_ok((select s ->> 'why' ~ 'no school email address' from jsonb_array_elements(pg_temp.st(:'w1') -> 'copies' -> 'items') i, jsonb_array_elements(i -> 'students') s where s ->> 'name' = 'Zuna, Cy'), 'Cy has none, and the teacher is told');
select t_ok(pg_temp.work(:'w1') = 0, 'Looking again finds nothing to do');
select pg_temp.sql(format('update students set email = %L where id = %L', 'cy@students.d.example', :'CY'));
select class_copies_set(:'w1', 'go'); select pg_temp.work(:'w1');
select t_ok(pg_temp.has(:'w1', :'CY') = 'edit', 'With one, he gets his');

-- ===== What each person sees =====
select who(:'SA'); select my_work_detail(:'w1') as m \gset
select t_ok(:'m'::jsonb -> 'copy' ->> 'url' ~ '^https://docs.google.com/document/d/file' and :'m'::jsonb -> 'copy' ->> 'said' ~ 'It goes in with your work', 'Ava opens her copy from her work');
select who(:'SB'); select t_ok(my_work_detail(:'w1') -> 'copy' ->> 'url' <> :'m'::jsonb -> 'copy' ->> 'url' and my_work_detail(:'w1')::text !~ 'Ava', 'Bo has another, and hears nothing of hers');
select who(:'GA'); select family_work_detail(:'AVA', :'w1') -> 'copy' as f \gset
select t_ok(:'f'::jsonb ->> 'said' ~ 'Ask Ava to show it to you' and :'f' !~ 'docs.google', 'Her parent hears where it is, with no address to open');
select family_work_detail(:'AVA', :'w1') as fw \gset
reset role; select t_ok(_fs_work_page(:'fw')::text ~ 'The file they work in' and _fs_work_page(:'fw')::text !~ 'docs.google', 'and the family page both apps draw says the same'); set role authenticated;
select who(:'PRIN'); select student_work(:'w1', :'AVA') -> 'copy' as f \gset
select t_ok(:'f'::jsonb ->> 'said' ~ 'Terry Teacher''s own drive' and :'f' !~ 'docs.google', 'The principal is told whose drive it is in');
select who(:'TCH'); select student_work(:'w1', :'AVA') as f \gset
select t_ok(:'f'::jsonb -> 'copy' ->> 'url' ~ 'docs.google' and :'f'::jsonb -> 'copy' ->> 'said' = 'Ava can work in this file now.', 'The teacher opens it from the grading desk');

-- ===== Turning in, taking back, sending back =====
select who(:'SA'); select t_ok(t_allowed(submit_work(:'w1')), 'Ava turns in her copy and nothing else, and it counts as work');
select my_work_detail(:'w1') as m \gset
select t_ok(jsonb_array_length(:'m'::jsonb -> 'work' -> 'links') = 1 and :'m'::jsonb -> 'work' -> 'links' -> 0 ->> 'label' = 'Story planner' and :'m'::jsonb -> 'copy' ->> 'said' ~ 'It went in with your work', 'The copy went with it');
select who(:'TCH'); select student_work(:'w1', :'AVA') -> 'copy' as f \gset
select t_ok((:'f'::jsonb ->> 'behind')::boolean and :'f'::jsonb ->> 'said' ~ 'can still change this file', 'Before Google has answered the teacher reads that it is still open');
select t_ok(pg_temp.srv('due')::text ~ :'c1', 'and the next run looks at it');
select pg_temp.srv('claim', :'c1', '10') -> 'jobs' as j \gset
select t_ok(jsonb_array_length(:'j') = 1 and :'j'::jsonb -> 0 ->> 'want' = 'view' and :'j'::jsonb -> 0 ->> 'permission' = 'perm' and :'j'::jsonb -> 0 -> 'email' = 'null', 'It is asked to close hers and nobody else''s');
select t_ok(pg_temp.done('share', :'j'::jsonb -> 0 ->> 'id', '{}', 'no_answer') and student_work(:'w1', :'AVA') -> 'copy' ->> 'said' ~ 'Google didn''t answer. It is tried again by itself', 'Google can''t be reached: the work is still turned in, and the teacher is told the truth');
select t_ok(jsonb_array_length(pg_temp.srv('claim', :'c1', '10') -> 'jobs') = 0, 'It waits a little before the next try');
select pg_temp.sql('update class_copy_shares set next_try = now() - interval ''1 second'''); select pg_temp.work(:'w1');
select t_ok(pg_temp.has(:'w1', :'AVA') = 'view' and pg_temp.has(:'w1', :'BO') = 'edit' and not (student_work(:'w1', :'AVA') -> 'copy' ->> 'behind')::boolean, 'Then it closes');
select t_ok(class_copies_set(:'w1', 'remove') ->> 'reason' ~ 'has turned in their copy', 'Copies that were turned in stay');
select who(:'SA'); select unsubmit_work(:'w1'); select t_ok(jsonb_array_length(my_work_detail(:'w1') -> 'work' -> 'links') = 0, 'She takes it back, and her draft doesn''t show the copy as a link');
select who(:'TCH'); select pg_temp.work(:'w1'); select t_ok(pg_temp.has(:'w1', :'AVA') = 'edit', 'and can write in it again');
select who(:'SA'); select submit_work(:'w1', 'Done', null, '[{"url":"https://example.org/a","label":"Mine","copy":"fake"}]'); select t_ok( jsonb_array_length(my_work_detail(:'w1') -> 'work' -> 'links') = 1, 'A link dressed up as a copy is dropped, and hers goes in once');
select who(:'TCH'); select pg_temp.work(:'w1'); select t_ok(t_allowed(return_work(:'w1', :'AVA', 'Say more')), 'The teacher sends it back'); select pg_temp.work(:'w1');
select t_ok(pg_temp.has(:'w1', :'AVA') = 'edit', 'and it opens again');
select who(:'SA'); select submit_work(:'w1'); select who(:'TCH'); select grade_work(:'w1', :'AVA', 18); select pg_temp.work(:'w1');
select t_ok(pg_temp.has(:'w1', :'AVA') = 'view', 'Graded: she reads it');
select t_ok(jsonb_array_length((student_work(:'w1', :'AVA') -> 'history' -> 0) -> 'links') = 1, 'Each time it was turned in is kept');
select pg_temp.sql(format('update assignments set status = ''closed'' where id = %L', :'w1'));
select t_ok(pg_temp.want(:'w1', :'BO') = 'view' and pg_temp.srv('due')::text ~ :'c1', 'Closed work closes every copy, at the next run');
select pg_temp.sql(format('update assignments set status = ''published'' where id = %L', :'w1'));
select t_ok(pg_temp.want(:'w1', :'BO') = 'edit', 'and opened work opens them');

-- ===== Someone who comes late, someone the work isn't for =====
reset role;
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, email) values ('f0000000-0000-0000-0000-000000000004', 'S-1004', 'Dee', 'Marsh', current_date - interval '14 years', '3', 'c0000000-0000-0000-0000-000000000001', 'dee@students.d.example');
set role authenticated; select who(:'PRIN'); select enroll_student(:'cls', 'S-1004'); select who(:'TCH'); select pg_temp.work(:'w1');
select t_ok(pg_temp.has(:'w1', 'f0000000-0000-0000-0000-000000000004') = 'edit' and (pg_temp.st(:'w1') -> 'copies' ->> 'made')::int = 4, 'A student added later gets a copy by itself');
select save_assignment(:'cls', 'For two', null, 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w3 \gset
select set_assignment_students(:'w3', array[:'AVA', :'BO']::uuid[]);
select class_copies_start(:'w3', 'google_files', :'pick'); select pg_temp.work(:'w3');
select t_ok((pg_temp.st(:'w3') -> 'copies' ->> 'made')::int = 2, 'Work for two students makes two');
select set_assignment_students(:'w3', array[:'AVA']::uuid[]); select t_ok(pg_temp.want(:'w3', :'BO') = 'none', 'Taken off it, Bo''s copy closes to him'); select pg_temp.work(:'w3');
select t_ok(pg_temp.look(format('select x.access from class_copy_shares x join class_copy_items i on i.id = x.item join class_copies c on c.id = i.copy where c.assignment = %L and x.student = %L', :'w3', :'BO')) = 'none', 'and Google is told');

-- ===== A group shares one =====
select save_assignment(:'cls', 'Build a bridge', null, 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w4 \gset
select set_assignment_groups(:'w4', jsonb_build_array(jsonb_build_object('name', 'Crew', 'students', jsonb_build_array(:'AVA', :'BO'))));
select class_copies_start(:'w4', 'google_files', :'pick'); select pg_temp.work(:'w4');
select t_ok((pg_temp.st(:'w4') -> 'copies' ->> 'made')::int = 3 and pg_temp.has(:'w4', :'AVA') = 'edit' and pg_temp.has(:'w4', :'BO') = 'edit', 'One copy for the crew of two, and one each for the two on their own');
select who(:'SA'); select my_work_detail(:'w4') -> 'copy' as a \gset
select who(:'SB'); select t_ok(my_work_detail(:'w4') -> 'copy' ->> 'url' = :'a'::jsonb ->> 'url' and :'a'::jsonb ->> 'said' ~ 'Your group works in this file together', 'Both open the same file');
select submit_work(:'w4'); select who(:'TCH');
select t_ok(pg_temp.want(:'w4', :'AVA') = 'view' and pg_temp.want(:'w4', :'BO') = 'view' and jsonb_array_length(student_work(:'w4', :'AVA') -> 'work' -> 'links') = 1, 'One turns it in, and it closes for both and is on both their work');
select save_assignment(:'cls', 'Groups later', null, 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w5 \gset
select class_copies_start(:'w5', 'google_files', :'pick'); select pg_temp.work(:'w5');
select set_assignment_groups(:'w5', jsonb_build_array(jsonb_build_object('name', 'Crew', 'students', jsonb_build_array(:'AVA', :'BO')))); select pg_temp.work(:'w5');
select t_ok((pg_temp.st(:'w5') -> 'copies' ->> 'made')::int = 5 and (pg_temp.st(:'w5') -> 'copies' ->> 'left')::int = 0, 'Groups made afterwards get one of their own');
select t_ok(pg_temp.look(format('select count(*) from class_copy_shares x join class_copy_items i on i.id = x.item join class_copies c on c.id = i.copy where c.assignment = %L and i.student = x.student and x.access = ''view''', :'w5')) = '2', 'and what each had started alone stays theirs to read');

-- Someone who left the group stays out of its file when the groups are gone; who was in it still reads it
select save_assignment(:'cls', 'Loose groups', 'x', 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w8 \gset
select set_assignment_groups(:'w8', jsonb_build_array(jsonb_build_object('name', 'Crew', 'students', jsonb_build_array(:'AVA', :'BO'))));
select class_copies_start(:'w8', 'google_files', :'pick') is not null as x \gset
select pg_temp.work(:'w8') > 0 as x \gset
select pg_temp.look(format('select i.id from class_copy_items i join class_copies c on c.id = i.copy where c.assignment = %L and i.grp is not null', :'w8')) as shared \gset
select assignment_groups_of(:'w8') -> 'groups' -> 0 ->> 'id' as crew \gset
select set_assignment_groups(:'w8', jsonb_build_array(jsonb_build_object('id', :'crew', 'name', 'Crew', 'students', jsonb_build_array(:'AVA')))); select pg_temp.work(:'w8');
select t_ok(pg_temp.look(format('select access from class_copy_shares where item = %L and student = %L', :'shared', :'BO')) = 'none', 'Bo is out of the group''s file');
select t_ok(t_allowed(set_assignment_groups(:'w8', null)), 'Then there are no groups'); select pg_temp.work(:'w8');
select t_ok(pg_temp.look(format('select access from class_copy_shares where item = %L and student = %L', :'shared', :'BO')) = 'none' and pg_temp.look(format('select access from class_copy_shares where item = %L and student = %L', :'shared', :'AVA')) = 'view', 'Bo is still out of it, and Ava reads what she wrote there');

-- The folder was deleted in the teacher's drive: it is made again once, and a file that is gone is said after that
select save_assignment(:'cls', 'Lost folder', 'x', 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w9 \gset
select class_copies_start(:'w9', 'google_files', :'pick') is not null as x \gset
select pg_temp.srv('claim', pg_temp.copy_of(:'w9')) -> 'jobs' -> 0 ->> 'id' as fj \gset
select pg_temp.done('folder', :'fj', '{"folder":"old","url":"https://drive.google.com/drive/folders/old"}');
select pg_temp.srv('claim', pg_temp.copy_of(:'w9'), '1') -> 'jobs' -> 0 ->> 'id' as cj \gset
select pg_temp.done('copy', :'cj', '{}', 'gone', false);
select pg_temp.srv('claim', pg_temp.copy_of(:'w9'), '1') -> 'jobs' -> 0 as again \gset
select t_ok(:'again'::jsonb ->> 'do' = 'folder', 'A deleted folder is looked for, or made, again');
select pg_temp.done('folder', :'fj', '{"folder":"new","url":"https://drive.google.com/drive/folders/new"}');
select pg_temp.done('copy', :'cj', '{}', 'gone', false);
select t_ok(pg_temp.look(format('select tries::text from class_copy_items where id = %L', :'cj')) = '8' and pg_temp.look(format('select folder from class_copies where assignment = %L', :'w9')) = 'new', 'and when it is the file that is gone, it stops and says so');

-- ===== Work that isn't open yet =====
select save_assignment(:'cls', 'Still a draft', null, 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w6 \gset
select pg_temp.sql(format('update assignments set status = ''draft'' where id = %L', :'w6'));
select class_copies_start(:'w6', 'google_files', :'pick'); select pg_temp.work(:'w6');
select t_ok((pg_temp.st(:'w6') -> 'copies' ->> 'made')::int = 4 and pg_temp.has(:'w6', :'AVA') = 'none', 'Copies of a draft are made, and shared with nobody until it is posted');
select pg_temp.sql(format('update assignments set status = ''published'' where id = %L', :'w6')); select pg_temp.work(:'w6');
select t_ok(pg_temp.has(:'w6', :'AVA') = 'edit', 'Posted: they open');
-- Stopping
select class_copies_set(:'w6', 'pause'); select t_ok((pg_temp.st(:'w6') -> 'copies' ->> 'paused')::boolean, 'The making can be paused');
select class_copies_set(:'w6', 'remove'); select t_ok(pg_temp.st(:'w6') -> 'copies' = 'null', 'and the copies can be let go before anyone turns one in'); select pg_temp.work(:'w6');
select t_ok(pg_temp.look(format('select count(*) from class_copy_shares x join class_copy_items i on i.id = x.item join class_copies c on c.id = i.copy where c.assignment = %L and x.access <> ''none''', :'w6')) = '0', 'Every student''s access is taken away, and the files stay in the teacher''s drive');
select who(:'SA'); select t_ok(my_work_detail(:'w6') -> 'copy' = 'null', 'and the student no longer sees one');

-- ===== Names, only when policy says so =====
select who(:'COO'); select propose_legal_change('ai.connectors', '{"google_files":{"data":["curriculum","student_email","student_names"]}}', 'Names', 'Memo') ->> 'id' as p3 \gset
select who(:'DANA'); select approve_legal_change(:'p3', 'records_management_officer'); select who(:'TCH');
select save_assignment(:'cls', 'Named', null, 'Daily work', 20, null, current_date + 5, '{}', true) ->> 'id' as w7 \gset
select class_copies_start(:'w7', 'google_files', :'pick'); select pg_temp.done('folder', pg_temp.copy_of(:'w7'), '{"folder":"f7"}');
select t_ok(pg_temp.srv('claim', pg_temp.copy_of(:'w7'), '10')::text ~ 'Ava Sample' and pg_temp.st(:'w7') -> 'services' -> 0 ->> 'sends' ~ 'holds the student''s name', 'With student_names listed a file may carry the name, and the screen says so');
select pg_temp.sql('update class_copy_items set claimed_until = null');

-- ===== Switched off, signed out, left =====
select who(:'ARCH'); select set_lms_connection('google_files', false, '{"client_id":"1.apps.example"}');
select who(:'TCH');
select t_ok(pg_temp.srv('claim', pg_temp.copy_of(:'w7'), '10') ->> 'why' = 'off' and not t_allowed(pg_temp.srv('client', 'google_files')) and pg_temp.st(:'w7') -> 'copies' ->> 'why' ~ 'has not connected Google', 'Turned off, nothing more is asked of Google, and the teacher is told');
select who(:'ARCH'); select set_lms_connection('google_files', true, '{"client_id":"1.apps.example"}');
select t_ok((select p ->> 'name' = 'Terry Teacher' and p ->> 'provider' = 'google_files' from jsonb_array_elements(file_sign_ins() -> 'people') p), 'The System Architect sees who is signed in, never the sign-in');
select who(:'TCH2'); select t_ok(not t_allowed(file_sign_ins()) and not t_allowed(end_file_sign_in(:'TCH', 'google_files')), 'Nobody else does, or ends it');
select who(:'TCH'); select disconnect_provider('google_files');
select t_ok(pg_temp.st(:'w1') -> 'copies' ->> 'why' = 'Sign in to Google again to go on.' and (pg_temp.st(:'w1') -> 'copies' ->> 'sign_in')::boolean, 'The teacher disconnects, and is told what stops');
select t_ok(pg_temp.srv('due') -> 'revoke' -> 0 ->> 'token_enc' = 'r2' and pg_temp.look('select count(*) from connection_tokens') = '0', 'The sign-in is forgotten here and ended at Google');
reset role; select oauth_tokens_put(:'ORG', :'TCH', 'google_files', 'a4', 'r4', now() + interval '1 hour'); set role authenticated;
select who(:'ARCH'); select t_ok(t_allowed(end_file_sign_in(:'TCH', 'google_files')) and not t_allowed(end_file_sign_in(:'TCH', 'google_files')) and not t_allowed(end_file_sign_in(:'TCH', 'canva')), 'The System Architect ends it once');
reset role; select oauth_tokens_put(:'ORG', :'TCH', 'google_files', 'a5', 'r5', now() + interval '1 hour');
select copy_pick_put(:'ORG', :'TCH', 'google_files', :'w1', 'handle-9', 'src1', 'a9', 'r9', now() + interval '1 hour');
insert into staff_departures (person, last_day, ends_at, reason, recorded_by) values (:'TCH', current_date - 1, now() - interval '1 hour', 'Resignation', :'PRIN') returning id as dep \gset
select _finish_departure(:'dep');
select t_ok(not exists (select 1 from connection_tokens where person = :'TCH') and not exists (select 1 from copy_picks) and exists (select 1 from connection_revocations where token_enc = 'r5'), 'When the teacher leaves, the sign-in goes too');
select t_ok(array['copy_picks', 'connection_revocations', 'connection_tokens'] <@ _backup_excluded(), 'and no sign-in is ever in a district''s backup');
-- The server function lists the districts itself, with only what it is granted
set role service_role; select t_ok((select count(*) from organizations where kind = 'district' and status = 'Active') >= 1, 'The server function can list the districts'); reset role; select set_config('k12.org', :'ORG', false);
-- The demo is never connected
update organizations set kind = 'demo' where id = :'ORG';
select t_ok(_copies_closed('google_files') = 'Not connected in this demo.' and _copies_closed('microsoft_files') = 'Not connected in this demo.', 'The demo says "Not connected in this demo", whatever its settings');
