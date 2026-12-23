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
-- Trying to get a list out another way
select pg_temp.as_('bo_ap_manager');
select t_ok(not t_allowed(log_list_download('business_office', 'vendors', array['Vendor'], 9)) and not t_allowed(log_list_download('business_office', 'Vendors ', array['Vendor'], 9))
        and not t_allowed(log_list_download('business_office', null, array['Vendor'], 9)) and not t_allowed(log_list_download(null, null, array['Vendor'], 9)), 'A screen spelled another way, or not named, is refused, not let through');
select t_ok(not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor', 'STUDENTS served'], 9)) and not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor', 'E-mail'], 9))
        and not t_allowed(log_list_download('business_office', 'Vendors', array['Vendor', 'Date of birth'], 9)), 'A personal column is caught in capitals, in the plural and inside other words');
select t_ok(t_allowed(log_list_download('business_office', 'Old checks', array['Check', 'Pay to'], 3)), 'Accounts Payable downloads its old vendor checks');
select pg_temp.as_('pay_specialist');
select t_ok(pg_temp.said(log_list_download('business_office', 'Old checks', array['Check', 'Pay to'], 3)) like '%include paychecks%', 'Payroll doesn''t: a paycheck nobody cashed is private');
select pg_temp.as_('supt_technology');
select t_ok(not t_allowed(log_list_download('transportation', 'My bus', array['Name'], 9)) and not t_allowed(log_list_download('transportation', 'Drivers', array['Driver'], 9))
        and not t_allowed(log_list_download('communications', 'Messages', array['To'], 9)) and not t_allowed(log_list_download('public_information', 'Requests', array['Request'], 9))
        and not t_allowed(log_list_download('campus', 'Staff', array['Name'], 9)) and not t_allowed(log_list_download('technology', 'Tickets', array['Problem'], 9))
        and not t_allowed(log_list_download('elevate', 'Overview', array['Teacher'], 9)) and not t_allowed(log_list_download('hr', 'People', array['Employee'], 9))
        and not t_allowed(log_list_download('hr', 'Positions', array['Position', 'Held by'], 9)) and not t_allowed(log_list_download('safety', 'Drills', array['Drill'], 9)), 'The Superintendent opens every screen, and still downloads none that can hold private facts');
reset role;
select t_ok(not exists (select 1 from app_menu_screens m where _list_download_offered(m.stack, m.screen) and m.stack in ('student_records', 'learning', 'elevate', 'campus', 'communications', 'public_information')), 'No screen of the stacks about students, families or appraisal is cleared');
insert into app_menu_screens (stack, screen) values ('business_office', 'A screen added later');
select t_ok(not _list_download_offered('business_office', 'A screen added later'), 'A screen added later is not cleared until someone clears it');
delete from app_menu_screens where screen = 'A screen added later';
set role authenticated;
select pg_temp.as_('core');
select t_ok(t_allowed(log_list_download('core', 'Job titles', array['Title', 'Level'], 40)), 'The System Architect downloads the job titles');
select t_ok(not t_allowed(log_list_download('core', 'People', array['Name', 'Title'], 40)) and not t_allowed(log_list_download('core', 'Audit', array['When'], 40)), 'not the staff list with its addresses, and not the audit log');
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
-- Trying to work a small group out: at every size the hidden groups of a campus together reach the least, or the whole campus is hidden
do $$ declare least_ int; bad text; begin
  foreach least_ in array array[5, 6, 8, 10, 15, 25, 40, 100] loop
    update settings set value = to_jsonb(least_) where key = 'reporting_small_group' and org_id = current_org();
    set local role k12_app;
    select string_agg(coalesce(v.campus, 'no campus'), ', ') into bad from (
      select v.campus, sum(t.n) filter (where v.hidden) as hid, bool_or(v.hidden) as any_hidden, bool_and(v.hidden) as all_hidden, bool_or(not v.hidden and v.students < least_) as shown_small, bool_or(v.hidden and v.students is not null) as leaked
        from reporting.students_by_campus v join (select l.name as campus, s.grade, count(*) as n from students s left join records l on l.id = s.campus where s.status = 'enrolled' group by 1, 2) t
          on t.campus is not distinct from v.campus and t.grade is not distinct from v.grade group by v.campus) v
     where v.leaked or v.shown_small or v.any_hidden and not v.all_hidden and v.hid < least_;
    reset role;
    perform t_ok(bad is null, format('No small group can be worked out from the rest when the least is %s%s', least_, coalesce(': ' || bad, '')));
  end loop;
  update settings set value = '10' where key = 'reporting_small_group' and org_id = current_org();
end $$;
update settings set value = '1' where key = 'reporting_small_group' and org_id = current_org();
select t_ok(_reporting_least() = 5, 'The least is never under 5, whatever is saved');
update settings set value = '10' where key = 'reporting_small_group' and org_id = current_org();
-- One person's pay
do $$ declare e text; a uuid; c uuid; f jsonb; begin
  select data into f from records where kind = 'account_code' and data -> 'fasrg' ->> 'object' = '6399' limit 1;
  insert into records (kind, key, name, owner_stack, data) values ('account_code', 'T-ONE-PAY', 'One person''s pay (test)', 'finance', jsonb_set(f, '{fasrg,object}', '"6119"')) returning id into a;
  insert into records (kind, key, name, owner_stack, data) values ('account_code', 'T-ONE-SUP', 'Supplies (test)', 'finance', f) returning id into c;
  insert into journal_entries (entry_date, period, description, status) values (current_date, date_trunc('month', current_date)::date, 'One person''s pay (test)', 'Draft') returning id into e;
  insert into journal_lines (entry, account, fund, debit, credit) values (e, a, '199', 9731.17, 0), (e, c, '199', 0, 9731.17);
  update journal_entries set status = 'Posted' where id = e;
exception when others then raise exception 'could not add the test lines: %', sqlerrm; end $$;
set role k12_app;
select t_ok(not exists (select 1 from reporting.spending_by_month where object like '61%' or object = 'Pay and benefits' and (fund <> 'All funds' or function <> 'All functions')), 'Pay is never split by fund or function');
select t_ok((select sum(spent) from reporting.spending_by_month where object = 'Pay and benefits') >= 9731.17 and exists (select 1 from reporting.spending_by_month where fund <> 'All funds' and object = '6399') and not exists (select 1 from reporting.spending_by_month where fund <> 'All funds' and spent = 9731.17), 'but it is counted, and other spending keeps its codes');
reset role;
-- Words a person typed
insert into it_tickets (title, category) values ('A ticket (test)', 'Password for Zedekiah Q. Student (test)');
update capital_projects set name = 'Zedekiah Q. Student wing (test)' where id = (select min(id) from capital_projects);
update work_orders set title = 'Zedekiah Q. Student (test)' where id = (select min(id) from work_orders);
set role k12_app;
do $$ declare v text; bad boolean; all_ text := ''; begin
  for v in select viewname from pg_views where schemaname = 'reporting' loop
    execute format('select exists (select 1 from reporting.%I x where to_jsonb(x)::text ~* ''Zedekiah|@|\m\d{3}-\d{2}-\d{4}\M'')', v) into bad;
    if bad then all_ := all_ || ' ' || v; end if;
    -- nor the name of any student, guardian or member of staff
    execute format($q$select exists (select 1 from reporting.%I x, lateral jsonb_each_text(to_jsonb(x)) c join (select first_name || ' ' || last_name as n from students union select full_name from guardians union select full_name from people) p on position(p.n in c.value) > 0)$q$, v) into bad;
    if bad then all_ := all_ || ' ' || v || ' (a name)'; end if;
  end loop;
  perform t_ok(all_ = '', 'No typed words and no one''s name come out of any view' || all_);
end $$;
reset role;
select t_ok((select bool_and(coalesce(c.reloptions::text, '') like '%security_barrier=true%') from pg_class c where c.relnamespace = 'reporting'::regnamespace and c.relkind = 'v'), 'Each view keeps a reader''s own functions away from the rows behind it');
select t_ok(not has_schema_privilege('anon', 'reporting', 'usage') and not has_schema_privilege('authenticated', 'reporting', 'usage') and not exists (select 1 from pg_class c, unnest(array['anon', 'authenticated', 'service_role']) r where c.relnamespace = 'reporting'::regnamespace and has_table_privilege(r, c.oid, 'select')), 'No browser role, and no server key, may read a view');
select t_ok(not has_function_privilege('authenticated', '_copy_contents()', 'execute') and not has_function_privilege('authenticated', '_reporting_on()', 'execute') and not has_function_privilege('anon', 'log_list_download(text,text,text[],int,text)', 'execute')
        and not has_function_privilege('anon', 'reporting_copy_overview(text)', 'execute') and not has_function_privilege('anon', 'district_copies_overview()', 'execute'), 'The helpers are closed, and a signed-out visitor can ask none of it');
set role authenticated;
select pg_temp.as_('it_chief');
select t_ok(not t_allowed(reporting_copy_overview('students')) and not t_allowed(reporting_copy_overview('students_by_campus; select 1')) and not t_allowed(reporting_copy_overview('../public.students')), 'Only a reporting view can be named');
do $$ begin perform t_ok((select count(*) from district_copies) = 0, 'Nobody reads the requests'' table directly'); exception when insufficient_privilege then perform t_ok(true, 'Nobody reads the requests'' table directly'); end $$;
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
reset role;
-- and a district that signs up starts with it off, whatever the demo has
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000b', false);
insert into settings (org_id, key, value, basis, category, label) values ('b0000000-0000-0000-0000-00000000000b', 'reporting_copy_on', 'true', 'x', 'Security', 'x') on conflict (org_id, key) do update set value = 'true';
select _settings_start_unanswered();
select t_ok((select value = 'false' from settings where key = 'reporting_copy_on' and org_id = 'b0000000-0000-0000-0000-00000000000b'), 'A new district''s reporting copy starts off');
