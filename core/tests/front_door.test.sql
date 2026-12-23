-- The public front door (0330, 0352): every page and sign-in a visitor starts from, in a real district, by someone who
-- belongs to none. Nothing here sets the district first: that is how the older tests missed a door that was shut.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('10000000-0000-0000-0000-0000000000a1', 'gina@smalltown-isd.example', now(), false),
  ('10000000-0000-0000-0000-0000000000c1', 'maria@family.example', now(), false), ('10000000-0000-0000-0000-0000000000c2', 'leo@smalltown-isd.example', now(), false),
  ('10000000-0000-0000-0000-0000000000c3', 'trina@board.example', now(), false), ('10000000-0000-0000-0000-0000000000c4', 'coach@club.example', now(), false),
  ('10000000-0000-0000-0000-0000000000c5', 'jo@applicant.example', now(), false), ('10000000-0000-0000-0000-0000000000c6', 'stranger@nowhere.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"10000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.pid(p_mail text) returns uuid language sql as $$ select id from people where email = p_mail $$;
create function pg_temp.nobody() returns void language sql as $$ select set_config('request.jwt.claims', '{"role":"anon"}', false), set_config('k12.org', '', false) $$;
create function pg_temp.door(p_dir jsonb, p_key text) returns boolean language sql as $$ select (x ->> 'open')::boolean from jsonb_array_elements(p_dir -> 'portals') x where x ->> 'key' = p_key $$;
select set_config('k12.org', '', false);
set role authenticated;

-- ===== The district, set up by its owner =====
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(t_allowed(create_organization('Smalltown ISD', '{campus,hr,learning,student_records,governance,facility_rentals,projects,business_office}', true)), 'A real district signs up');
select t_ok(t_allowed(name_cfo('Fay Chief', 'cfo@smalltown-isd.example')), 'and names its CFO');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') = 'Committed', 'with a school');
select t_ok(pg_temp.hat('System Architect'), 'Its System Architect');
select t_ok(t_allowed(save_org_unit('nes', 'Northside Elementary', 'campus', 'cao', null, 'NES')), 'adds the campus');
select t_ok(pg_temp.loaded('people', '[{"email":"pat@smalltown-isd.example","full_name":"Pat Moss","level":"3","department":"NES","job_title":"Principal"},{"email":"ria@smalltown-isd.example","full_name":"Ria Page","level":"1","employee_id":"S9","department":"NES","job_title":"Attendance Clerk"}]') = 'Committed', 'and its staff');
reset role;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values ('10000000-0000-0000-0000-0000000000b1', 'pat@smalltown-isd.example', now(), false);
set role authenticated;
select pg_temp.in_('b1', 'pat@smalltown-isd.example');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-1","first_name":"Leo","last_name":"Rivera","birth_date":"2017-03-04","grade":"3","campus_key":"NES","email":"leo@smalltown-isd.example"}]') = 'Committed', 'The campus loads a student');
select t_ok(pg_temp.loaded('student_families', '[{"student_id":"S-1","full_name":"Maria Rivera","email":"maria@family.example","relationship":"parent","primary_caregiver":"yes"}]') = 'Committed', 'and verifies the parent');

-- ===== Signed out: the directory and the pages anyone may read =====
reset role; set role anon;
select pg_temp.nobody();
select public_portals('smalltown-isd') as dir \gset
select t_ok((:'dir'::jsonb ->> 'found')::boolean and :'dir'::jsonb ->> 'district' = 'Smalltown ISD', 'With no sign-in, the district''s own page is found');
select t_ok(pg_temp.door(:'dir', 'family') and pg_temp.door(:'dir', 'student') and pg_temp.door(:'dir', 'rentals'), 'and lists the doors it has open');
select t_ok(not pg_temp.door(:'dir', 'bond') and not pg_temp.door(:'dir', 'finance') and not pg_temp.door(:'dir', 'board'), 'A new district has published nothing: no bond, spending or Board page');
select t_ok(not (public_portals('no-such-district') ->> 'found')::boolean, 'A name that isn''t a district finds nothing');
select t_ok(not (public_board('smalltown-isd') ->> 'open')::boolean, 'and its Board page says so');
select t_ok((public_finance('smalltown-isd') ->> 'found')::boolean and not (public_finance('smalltown-isd') ->> 'open')::boolean, 'The spending page is the district''s, and closed until it is turned on');
select t_ok(public_signature_verify('smalltown-isd', repeat('a', 64)) ->> 'district' = 'Smalltown ISD', 'A signed paper is checked against this district');
select t_ok(public_bond_dashboard('smalltown-isd') = '{"enabled": false}', 'A district that hasn''t published its bond page shows none, and never another district''s');
select t_ok(public_bond_dashboard('no-such-district') = '{"enabled": false}', 'nor does a name that isn''t one');
select t_ok(exists (select 1 from jsonb_array_elements(public_districts()) x where x ->> 'slug' = 'smalltown-isd'), 'The job board''s list of districts has it');
reset role; set role authenticated;

-- ===== The district turns on its bond and spending pages: one switch each =====
select pg_temp.in_('a1', 'gina@smalltown-isd.example');
select t_ok(public_bond_dashboard() = '{"enabled": false}', 'Its own staff aren''t shown another district''s bond page either');
select t_ok(t_allowed(set_setting('public_bond_dashboard', 'true')), 'The bond page is turned on in Settings');
reset role;
update settings set value = case key when 'public_finance_page' then 'true'::jsonb else '"portal"' end where key in ('public_finance_page', 'governance_public_mode') and org_id = (select id from organizations where slug = 'smalltown-isd');
set role anon; select pg_temp.nobody();
select t_ok((public_bond_dashboard('smalltown-isd') ->> 'enabled')::boolean and public_bond_dashboard('smalltown-isd') ->> 'district' = 'Smalltown ISD', 'and a visitor sees this district''s numbers');
select t_ok((public_board('smalltown-isd') ->> 'open')::boolean, 'The Board page opens once the district chooses it');
select t_ok(pg_temp.door(public_portals('smalltown-isd'), 'bond') and (public_finance('smalltown-isd') ->> 'open')::boolean, 'Both are on its page now');
reset role; set role authenticated;

-- ===== A parent, a student, a trustee =====
select set_config('k12.org', '', false); select pg_temp.in_('c6', 'stranger@nowhere.example');
select t_ok((link_family_account('smalltown-isd') ->> 'linked')::boolean = false, 'A stranger is linked to no family, and isn''t told why');
select pg_temp.in_('c1', 'maria@family.example');
select t_ok((link_family_account('smalltown-isd') ->> 'linked')::boolean, 'The parent signs in with the email the campus has');
select set_config('k12.org', '', false);
select t_ok((family_home() ->> 'registered')::boolean and family_home() #>> '{students,0,name}' = 'Leo Rivera', 'and finds her child');
select pg_temp.in_('c2', 'leo@smalltown-isd.example');
select t_ok((link_student_account('smalltown-isd') ->> 'linked')::boolean, 'The student signs in with the school account'); select set_config('k12.org', '', false);
select t_ok(coalesce((student_home() ->> 'allowed')::boolean, true) and student_home()::text ~ 'Leo', 'and finds his work');
reset role;
insert into board_members (org_id, name, office, email, active) select id, 'Trina Vance', 'Trustee', 'trina@board.example', true from organizations where slug = 'smalltown-isd';
set role authenticated;
select pg_temp.in_('c3', 'trina@board.example');
select t_ok((link_trustee_account('smalltown-isd') ->> 'linked')::boolean, 'A trustee signs in'); select set_config('k12.org', '', false);
select t_ok(trustee_home('smalltown-isd') #>> '{member,name}' = 'Trina Vance', 'and finds the trustee portal');

-- ===== A community group and an applicant =====
select pg_temp.in_('c4', 'coach@club.example');
select t_ok(t_allowed(register_renter('Northside Soccer', 'Cody Lane', 'coach@club.example', null, 'smalltown-isd')), 'A group registers to rent a gym'); select set_config('k12.org', '', false);
select t_ok(whoami() ->> 'renter_org' is not null, 'and is signed in as that group');
reset role;
select set_config('k12.org', (select id::text from organizations where slug = 'smalltown-isd'), false);
insert into job_postings (job_no, title, category, status, visibility, listing, opens_on, attachments, hiring_manager)
  select 'JOB-1', 'Teacher, Grade 3', 'Teaching', 'Open', 'Both', 'Global', current_date, '{Resume}', p.id from people p where p.org_id = current_org() order by created_at limit 1;
select set_config('k12.org', '', false);
set role anon; select pg_temp.nobody();
select t_ok(public_jobs(p_district => 'smalltown-isd') #>> '{jobs,0,job_no}' = 'JOB-1' and (public_job('smalltown-isd', 'JOB-1') ->> 'found')::boolean, 'A visitor finds the open job');
reset role; set role authenticated;
select pg_temp.in_('c5', 'jo@applicant.example');
select t_ok((careers_job('smalltown-isd', 'job-1') ->> 'can_apply')::boolean, 'and may apply once signed in'); select set_config('k12.org', '', false);
select t_ok(submit_application('smalltown-isd', 'JOB-1', '{}', '{}', null, '[]', '{}') ->> 'reason' !~* 'district', 'Applying reaches the application''s own questions, not "No such district"');
