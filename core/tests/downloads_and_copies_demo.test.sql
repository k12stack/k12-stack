-- Taking data out, safely (0368): a list is downloaded only by someone who may open its screen, never with students in it,
-- and is logged; a full copy takes three people; the reporting copy is off, holds no names and hides small groups.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_leaving.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql security definer as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql security definer as $$ select person from demo_personas where key = p $$;
create function pg_temp.last(p text) returns text language sql security definer as $$ select outcome || ': ' || detail from audit_log where action = p order by id desc limit 1 $$;
create function pg_temp.last_actor(p text) returns uuid language sql security definer as $$ select actor from audit_log where action = p order by id desc limit 1 $$;
create function pg_temp.fast(p text) returns void language plpgsql security definer as $$ begin execute p; end $$;
set role authenticated;

-- ===== 1. A list =====
select pg_temp.as_('bo_ap_manager');
select t_ok(t_allowed(log_list_download('business_office', 'Vendors', array['Vendor', 'Status', 'Paid this year'], 10)), 'An AP Manager downloads the vendor list');
select t_ok(pg_temp.last('core.list.download') = 'Allowed: business_office/Vendors: 10 rows, from the website. Columns: Vendor, Status, Paid this year', 'and the log says which list and how many rows');
select t_ok(pg_temp.last_actor('core.list.download') = pg_temp.who('bo_ap_manager'), 'and who');
select t_ok(not t_allowed(log_list_download('business_office', 'Capital assets', array['Asset', 'Student'], 9)), 'A list with a Student column is refused wherever it is');
select t_ok(not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor', 'Tax ID'], 9)), 'and so is a restricted field');
select t_ok(pg_temp.last('core.list.download') like 'Denied: %restricted field%', 'A refusal is logged too');
select t_ok(not t_allowed(log_list_download('business_office', 'Payroll', array['Run', 'Net'], 9)), 'Payroll''s lists are not downloaded');
select t_ok(not t_allowed(log_list_download('nowhere', 'Vendors', array['Vendor'], 9)), 'A made-up screen is refused');
select t_ok(not t_allowed(log_list_download('business_office', 'Vendors', array[]::text[], 9)) and not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor'], 0)), 'as is an empty list');
select pg_temp.as_('wo_tech');
select t_ok(pg_temp.said(log_list_download('business_office', 'Vendors', array['Vendor'], 9)) like 'That screen isn''t part of your work%', 'A technician can''t download a finance list');
select t_ok(pg_temp.said(log_list_download('core', 'People', array['Name'], 9)) like 'That screen isn''t part of your work%', 'or Core''s');
select t_ok(t_allowed(log_list_download('work_orders', 'Work orders', array['Work order', 'Campus'], 9, 'phone')), 'but can download the work orders, on the phone too');
select t_ok(pg_temp.last('core.list.download') like '%from the phone%', 'which the log says');
select pg_temp.as_('student_records_director');
select t_ok(pg_temp.said(log_list_download('student_records', 'Students', array['Name'], 9)) like '%Student Records exports student lists%', 'A student list has its own way out, even for the Director of Student Services');
select pg_temp.as_('fr_renter');
select t_ok(not t_allowed(log_list_download('facility_rentals', 'Venues', array['Venue'], 9)), 'A renter downloads nothing');
select pg_temp.as_('core');
select t_ok(t_allowed(log_list_download('core', 'People', array['Name', 'Title'], 40)), 'The System Architect downloads Core''s staff list');
select t_ok(not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor'], 9)), 'and not a stack''s records');
select t_ok(t_allowed(set_setting('list_downloads_on', 'false')), 'The district can turn it off');
select pg_temp.as_('bo_ap_manager');
select t_ok(pg_temp.said(log_list_download('business_office', 'Vendors', array['Vendor'], 9)) = 'Your district has turned off downloading lists.', 'and then nobody can');

-- ===== 2. A full copy: three people =====
select t_ok(not t_allowed(district_copies_overview()) and not t_allowed(request_district_copy('Moving to another system', pg_temp.who('it_chief'), 'The IT safe')), 'An AP Manager neither sees nor asks for a full copy');
select pg_temp.as_('it_chief');
select t_ok(not t_allowed(request_district_copy('Moving to another system', pg_temp.who('it_director'), 'The IT safe')), 'The CTO can''t ask for one alone');
select pg_temp.as_('core');
select t_ok(not t_allowed(request_district_copy('short', pg_temp.who('it_chief'), 'The IT safe')), 'A request needs a reason');
select t_ok(not t_allowed(request_district_copy('Moving to another system', pg_temp.who('bo_ap_manager'), 'The IT safe')), 'and a receiver who may hold a backup');
select t_ok(not t_allowed(request_district_copy('Moving to another system', pg_temp.who('core'), 'The IT safe')), 'never the System Architect, who reads no records');
select request_district_copy('Moving to another system', pg_temp.who('it_chief'), 'The IT safe') as r \gset
select t_ok(t_allowed(:'r') and (:'r'::jsonb ->> 'tables')::int > 100, 'The System Architect asks');
select (:'r'::jsonb ->> 'id') as copy \gset
select t_ok(not t_allowed(request_district_copy('Moving to another system', pg_temp.who('it_chief'), 'The IT safe')), 'one at a time');
select t_ok((select x ->> 'students' = 'true' and (x ->> 'rows')::int > 0 from jsonb_array_elements(district_copies_overview() -> 'copies' -> 0 -> 'contents') x where x ->> 'table' = 'students'), 'The list of what would be in it marks the student tables');
select t_ok(not exists (select 1 from jsonb_array_elements(district_copies_overview() -> 'copies' -> 0 -> 'contents') x where x ->> 'table' in ('backup_keys', 'mfa_people', 'district_copies', 'ai_district_keys')), 'and holds no table of secrets');
select t_ok(not t_allowed(decide_district_copy(:'copy', true)), 'Whoever asked can''t approve');
select pg_temp.as_('it_chief');
select t_ok(pg_temp.said(decide_district_copy(:'copy', true)) = 'Whoever receives the copy doesn''t approve it.', 'nor whoever receives it');
select pg_temp.as_('it_director');
select t_ok(pg_temp.said(decide_district_copy(:'copy', true)) like 'The Superintendent decides%', 'and the Superintendent is always one of the three');
select pg_temp.as_('supt_technology');
select t_ok((district_copies_overview() -> 'copies' -> 0 ->> 'can_decide')::boolean, 'The Superintendent sees it waiting');
select t_ok(pg_temp.said(decide_district_copy(:'copy', true)) like 'There is no approved backup key%', 'Nothing is made without an approved backup key');
select t_ok(not t_allowed(decide_district_copy(:'copy', false)), 'A refusal says why');
select pg_temp.fast(format($$insert into backup_keys (label, public_key, fingerprint, added_by, approved_by, approved_at) values ('Test key', 'k12bk1:' || replace(encode(decode(repeat('ab', 1216), 'hex'), 'base64'), E'\n', ''), 'AAAA-BBBB-CCCC-DDDD', %L, %L, now())$$, pg_temp.who('it_director'), pg_temp.who('it_chief')));
select t_ok(t_allowed(decide_district_copy(:'copy', true)), 'With a key, the Superintendent approves');
select t_ok(not t_allowed(decide_district_copy(:'copy', true)), 'once');
reset role;
select t_ok((select kind = 'copy' and status = 'queued' from district_backups where id = (select backup from district_copies where id = :'copy')), 'It waits for the next run');
select _backup_claim(current_org()) as cl \gset
select t_ok(:'cl'::jsonb ->> 'kind' = 'copy', 'which knows it is a copy');
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
do $$ begin perform _backup_finish(current_org(), (select backup from district_copies limit 1), true, current_org() || '/' || (select backup from district_copies limit 1) || '.k12b'); raise exception 'no';
exception when others then perform t_ok(sqlerrm like 'A backup is stored only at%', 'A copy can''t be stored as a backup'); end $$;
select t_ok(_backup_finish(current_org(), (:'cl'::jsonb ->> 'id')::uuid, true, current_org() || '/' || (:'cl'::jsonb ->> 'id') || '.tar', repeat('a', 64), 100, 5, 50), 'It is stored in one .tar');
select t_ok(_backups_to_prune(current_org()) = '[]'::jsonb, 'and stays while its days last');
set role authenticated;
select pg_temp.as_('supt_technology');
select t_ok(not t_allowed(district_copy_download(:'copy')), 'Whoever approved it can''t download it');
select t_ok(not exists (select 1 from jsonb_array_elements(backup_overview() -> 'backups') b where b ->> 'kind' = 'copy'), 'It isn''t listed as a backup');
select t_ok(not t_allowed(backup_download((:'cl'::jsonb ->> 'id')::uuid)), 'or downloaded as one');
select pg_temp.as_('core');
select t_ok(not t_allowed(district_copy_download(:'copy')), 'nor can the System Architect');
select pg_temp.as_('it_chief');
select t_ok(district_copy_download(:'copy') ->> 'path' like '%.tar', 'Only the receiver does');
select t_ok(pg_temp.last('core.copy.download') like 'Allowed: Full copy%', 'which is logged');
reset role;
update district_copies set expires_at = now() - interval '1 minute';
select t_ok(jsonb_array_length(_backups_to_prune(current_org())) = 1, 'When its days are up it is deleted');
set role authenticated;
select t_ok(not t_allowed(district_copy_download(:'copy')), 'and can''t be downloaded');

-- ===== 3. The reporting copy =====
select pg_temp.as_('it_chief');
select t_ok(reporting_copy_overview() ->> 'on' = 'false' and jsonb_array_length(reporting_copy_overview() -> 'views') = 10, 'Ten views, off');
select t_ok(reporting_copy_overview('spending_by_month') -> 'rows' = '[]'::jsonb, 'Off means empty');
select t_ok(not t_allowed(set_setting('reporting_copy_on', 'true')), 'The CTO can''t turn it on');
do $$ begin perform 1 from reporting.students_by_campus; raise exception 'no'; exception when insufficient_privilege then perform t_ok(true, 'No signed-in person reads the views directly'); end $$;
select pg_temp.as_('core');
select t_ok(t_allowed(set_setting('reporting_copy_on', 'true')), 'The System Architect turns it on');
select t_ok(not t_allowed(reporting_copy_overview('students_by_campus')), 'and doesn''t read it');
select pg_temp.as_('it_chief');
select t_ok(jsonb_array_length(reporting_copy_overview('spending_by_month') -> 'rows') > 0, 'Now it has figures');
select reporting_copy_overview('students_by_campus') -> 'rows' as s \gset
select t_ok((select bool_and((x ->> 'students')::int >= 10 or (x -> 'students' = 'null'::jsonb and (x ->> 'hidden')::boolean)) and count(*) > 0 from jsonb_array_elements(:'s'::jsonb) x), 'Small groups are blank');
select pg_temp.as_('bo_ap_manager');
select t_ok(not t_allowed(reporting_copy_overview()), 'Nobody else sees it');
reset role;
-- No view may carry a person: no column of the people, student or guardian tables other than the ones counted by
select t_ok(not exists (select 1 from information_schema.view_column_usage v where v.view_schema = 'reporting' and v.table_name in ('people', 'guardians')), 'No view reads the staff or guardian tables');
select t_ok((select string_agg(distinct v.column_name, ',' order by v.column_name) from information_schema.view_column_usage v where v.view_schema = 'reporting' and v.table_name = 'students') = 'campus,grade,id,status', 'Of a student, only campus, grade and status are read');
select t_ok(not exists (select 1 from pg_attribute a join pg_class c on c.oid = a.attrelid where c.relnamespace = 'reporting'::regnamespace and a.attnum > 0 and a.atttypid = 'uuid'::regtype), 'and no view gives out an id');
-- Another district
insert into organizations (id, name, slug) values ('b0000000-0000-0000-0000-00000000000b', 'Second ISD (synthetic)', 'second');
set role k12_app;
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000b', false);
select t_ok((select count(*) from reporting.spending_by_month) = 0 and (select count(*) from reporting.work_orders_by_month) = 0, 'Another district''s copy is its own: empty');
