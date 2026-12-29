-- The staff directory and the links to other systems (0359): who may look, what they see, who is left out, and who keeps them.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_help_desk.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.names(p jsonb) returns text language sql as $$ select string_agg(x ->> 'name', ', ') from jsonb_array_elements(p -> 'people') x $$;
create function pg_temp.links() returns text language sql as $$ select string_agg(x ->> 'name', ', ') from jsonb_array_elements(my_links()) x $$;

-- ===== Looking someone up =====
select pg_temp.as_('campus_teacher');
select staff_directory('hr director') as d \gset
select t_ok(pg_temp.names(:'d') = 'Demo HR Director' and :'d'::jsonb -> 'people' -> 0 ->> 'email' = 'hr@demo.k12stack.org' and :'d'::jsonb -> 'people' -> 0 ->> 'phone' like '(555) 555-0%' and :'d'::jsonb -> 'people' -> 0 ->> 'room' <> '',
  'A teacher finds a coworker, with work email, work phone and room');
select t_ok((select string_agg(k, ',' order by k) from jsonb_object_keys(:'d'::jsonb -> 'people' -> 0) k) = 'email,extension,id,name,phone,room,title,where', 'and nothing else about them');
select t_ok((staff_directory('principal riverbend') ->> 'count')::int = 2 and (staff_directory('teacher', 'campus_fhs') ->> 'count')::int >= 3 and (staff_directory('payroll', null) ->> 'count')::int >= 0 and (staff_directory('nobody by that name') ->> 'count')::int = 0, 'by job, campus or department');
select t_ok(not exists (select 1 from jsonb_array_elements(staff_directory(null, null, 0) -> 'people' || (staff_directory(null, null, 50) -> 'people')) x where x ->> 'title' in ('Substitute', 'System Architect')), 'Substitutes and the System Architect aren''t in it');
insert into people (full_name, title, level) select 'Page Person ' || n, 'Teacher', 1 from generate_series(1, 40) n;
select t_ok(jsonb_array_length(staff_directory() -> 'people') = 50 and jsonb_array_length(staff_directory(null, null, 50) -> 'people') = (staff_directory() ->> 'count')::int - 50, 'Fifty at a time');
select t_ok((staff_directory('nina calder') ->> 'count')::int = 0 and (staff_directory('luis romero') ->> 'count')::int = 1, 'Someone who left isn''t in it; someone working out their notice still is, with no sign of it');
select t_ok((staff_directory('priya') ->> 'count')::int = 0 and staff_directory('priya') -> 'left_out' = 'null'::jsonb and not (staff_directory() ->> 'may_leave_out')::boolean, 'Someone left out doesn''t show, and nobody is told that anyone was');
select t_ok(not t_allowed(save_staff_contact(pg_temp.who('hr_director'), '(555) 555-0199', null, null)) and not t_allowed(leave_out_of_directory(pg_temp.who('hr_director'), true)), 'A teacher changes nothing in it');

-- ===== "It's cold in my room" (0770) =====
select t_ok(process_step('facilities.request', 'choices', '{"fact":"room"}') -> 'answer' = '[{"label": "Room 204", "value": "Room 204", "location_key": "RBE"}]', 'Demo Teacher''s own room is found for a work order');
select t_ok(process_step('facilities.request', 'preview', '{"mine":true,"facts":{"title":"Room is too cold","location_key":"RBE","room":"Room 204","category":"HVAC"}}') -> 'answer' ->> 'ask' = 'Would you like me to put in a work order for your room 204?', 'and the question is one short sentence');

-- ===== Who may not look =====
select pg_temp.as_('campus_sub');
select t_ok(not t_allowed(staff_directory()), 'A substitute doesn''t see it');
select set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fe", "role": "authenticated", "is_anonymous": true}', false);
select t_ok(not t_allowed(staff_directory()) and my_links() = '[]' and not t_allowed(links_kept()), 'nor does an account that isn''t staff: a student, a family, a renter or a trustee');
do $$ begin set local role authenticated; perform 1 from staff_contacts; raise exception 'no'; exception when insufficient_privilege then perform t_ok(true, 'and nobody reads the tables themselves'); end $$;

-- ===== Human Resources and Technology keep it =====
select pg_temp.as_('hr_specialist');
select t_ok(staff_directory() -> 'left_out' -> 0 ->> 'name' like 'Priya Nair%', 'Human Resources sees who is left out');
select t_ok(t_allowed(leave_out_of_directory(pg_temp.who('campus_teacher'), true)), 'and leaves someone out');
select t_ok(not exists (select 1 from audit_log where action = 'employee.directory.leave_out' and detail like '%Demo Teacher%'), 'with no name in the log');
select t_ok(pg_temp.said(save_staff_contact(pg_temp.who('campus_teacher'), '(555) 555-0199', null, null)) = 'That person isn''t in the directory.', 'whose phone and room can''t be put back by another way');
select pg_temp.as_('campus_teacher');
select t_ok((staff_directory() ->> 'im_left_out')::boolean and (staff_directory('demo teacher') ->> 'count')::int = 0, 'The person sees that they don''t show');
select pg_temp.as_('hr_specialist');
select t_ok(t_allowed(leave_out_of_directory(pg_temp.who('campus_teacher'), false)), 'and can be put back');
select t_ok((staff_directory('demo teacher') ->> 'count')::int = 1, 'and shows again');
select t_ok(pg_temp.said(save_staff_contact(pg_temp.who('campus_teacher'), 'call me', null, null)) like 'Enter the work phone%' and pg_temp.said(save_staff_contact(pg_temp.who('campus_teacher'), null, '12a', null)) like 'An extension%'
  and t_allowed(save_staff_contact(pg_temp.who('campus_teacher'), '(555) 555-0142', '4142', 'Room 118')), 'A work phone, extension and room are checked');
select t_ok(staff_directory('demo teacher') -> 'people' -> 0 ->> 'extension' = '4142', 'and kept');
select t_ok(import_rows('staff_contacts', '[{"email": "teacher@demo.k12stack.org", "work_phone": "", "extension": "4999", "room": "Room 120"}]', true, 'phones.csv') ->> 'status' = 'Committed', 'A sheet of phones loads');
select t_ok(staff_directory('demo teacher') -> 'people' -> 0 ->> 'room' = 'Room 120', 'and the directory shows it');
select pg_temp.as_('it_tech');
select t_ok((staff_directory() ->> 'may_edit')::boolean and not (staff_directory() ->> 'may_leave_out')::boolean and not t_allowed(leave_out_of_directory(pg_temp.who('campus_teacher'), true)), 'Technology keeps phones, and doesn''t decide who is left out');

-- ===== Links to other systems =====
select pg_temp.as_('campus_teacher');
select t_ok(pg_temp.links() = 'Staff email, Library catalog, Reading assessments, Lunch menus', 'A Riverbend teacher sees the links for everyone and the one for Riverbend''s teachers, in the district''s order');
select t_ok(not t_allowed(links_kept()) and not t_allowed(save_link(null, 'Mine', 'https://mine.example/')), 'and doesn''t keep the list');
select pg_temp.as_('campus_principal');
select t_ok(pg_temp.links() = 'Staff email, Library catalog, Lunch menus', 'Riverbend''s principal isn''t a teacher, so not that one');
select pg_temp.as_('it_tech');
select t_ok(pg_temp.links() like '%Network monitor%' and not t_allowed(save_link(null, 'Mine', 'https://mine.example/')), 'Technology''s own link shows to Technology; a technician doesn''t keep the list either');
select pg_temp.as_('it_director');
select t_ok((select x ->> 'who' from jsonb_array_elements(links_kept() -> 'links') x where x ->> 'name' = 'Reading assessments') = 'Riverbend Elementary; Teacher', 'The director sees who each link is for');
select t_ok(pg_temp.said(save_link(null, 'Bad', 'http://plain.example/')) like '%https://%' and pg_temp.said(save_link(null, 'Bad', 'javascript:alert(1)')) like '%https://%' and pg_temp.said(save_link(null, 'Bad', 'https://mail.example@evil.example/')) like 'That isn''t%'
  and pg_temp.said(save_link(null, 'Bad', 'https://x.example/"onclick')) like 'That isn''t%' and pg_temp.said(save_link(null, 'Bad', 'https://localhost/')) like 'That isn''t%', 'Only a plain https address is taken');
select t_ok(pg_temp.said(save_link(null, 'staff EMAIL', 'https://other.example/')) like 'There is already a link%' and pg_temp.said(save_link(null, 'New', 'https://new.example/', null, '{nowhere}')) like 'There is no department%', 'once each, for departments that exist');
select save_link(null, 'Field trip forms', 'https://forms.demo-district.example/trips?id=4', 'For now', '{}', '{}', '{}', 1) ->> 'id' as lk \gset
select t_ok(pg_temp.links() like 'Field trip forms,%', 'A new link shows at once');
select t_ok(t_allowed(save_link(:'lk', 'Field trip forms', 'https://forms.demo-district.example/trips', null, '{}', '{}', '{}', 1, false)), 'It is switched off');
select t_ok(pg_temp.links() not like '%Field trip%', 'and it is gone');
select t_ok(import_rows('district_links', '[{"name": "Bus lookup", "address": "https://bus.demo-district.example/", "campuses": "RBE; Lakeview Middle", "jobs": "", "order": "7"}, {"name": "Lunch menus", "address": "https://menus.demo-district.example/new", "in_use": "Yes"}]', true, 'links.csv') ->> 'status' = 'Committed', 'A sheet of links loads');
select t_ok((select campuses from district_links where name = 'Bus lookup') = '{campus_rbe,campus_lms}' and (select count(*) from district_links where name = 'Lunch menus') = 1, 'It adds links and changes the ones with the same name');

-- ===== Someone whose access has ended =====
insert into staff_departures (person, last_day, ends_at, reason) values (pg_temp.who('campus_teacher'), current_date - 1, now() - interval '1 hour', 'Resignation');
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(staff_directory()) and my_links() = '[]', 'gets no directory and no links');
select pg_temp.as_('hr_director');
select t_ok((staff_directory('demo teacher') ->> 'count')::int = 0, 'and is out of it the same moment');
