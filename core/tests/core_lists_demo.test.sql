-- Core's four lists on the phone (0375): the org chart, job titles, approval paths and stacks, to read and to share.
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fa', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fa", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fa', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.mine() returns bigint language sql as $$
  select count(*) from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'stack' = 'core' $$;
create function pg_temp.rows_(p text) returns bigint language sql as $$
  select count(*) from jsonb_array_elements(core_app_screen(p) -> 'sections') s, jsonb_array_elements(s -> 'rows') r $$;
create function pg_temp.labels(p text) returns text[] language sql as $$
  select array_agg(distinct f ->> 0) from jsonb_array_elements(core_app_screen(p) -> 'sections') s, jsonb_array_elements(s -> 'rows') r, jsonb_array_elements(r -> 'facts') f $$;
create temp table core_lists (screen text);
insert into core_lists values ('Org chart'), ('Job titles'), ('Approval paths'), ('Stacks');

select pg_temp.as_('campus_teacher');
select t_ok(pg_temp.mine() = 0 and not exists (select 1 from core_lists where (core_app_screen(screen) ->> 'allowed')::boolean), 'A teacher has none of Core''s lists');
select pg_temp.as_('wo_chief');
select t_ok(pg_temp.mine() = 0 and not (core_app_screen('Approval paths') ->> 'allowed')::boolean, 'nor does a chief: Core belongs to the System Architects');
select pg_temp.as_('supt_work_orders');
select t_ok(pg_temp.mine() = 6 and (select bool_and((core_app_screen(screen) ->> 'allowed')::boolean) from core_lists), 'The superintendent opens all four, Connections and Outside tools');
select t_ok((core_app_screen('Connections') ->> 'allowed')::boolean and not jsonb_path_exists(core_app_screen('Connections'), '$.**.actions[*]'), 'which is there for them to read');
select pg_temp.as_('core');
select t_ok(pg_temp.mine() = 6, 'and so does the System Architect');
select t_ok(pg_temp.rows_('Org chart') = (select count(*) from org_units), 'The org chart holds every unit once');
select t_ok(pg_temp.rows_('Job titles') = (select count(*) from roles), 'Every job title is there');
select t_ok(pg_temp.rows_('Approval paths') = (select count(*) from authority_rules), 'and every approval rule');
select t_ok((select count(*) from jsonb_array_elements(core_app_screen('Stacks') #> '{sections,0,rows}')) = (select count(*) from stack_catalog), 'and every stack');
select t_ok((select bool_and(screen is not null and _list_download_offered('core', screen) and _list_download_why_not('core', screen, pg_temp.labels(screen) || array['Name', 'Details', 'Status']) is null) from core_lists), 'Each is a list the server lets an administrator share, by the columns the phone sends');
select t_ok((log_list_download('core', 'Org chart', pg_temp.labels('Org chart'), 5, 'phone') ->> 'allowed')::boolean, 'The share is allowed, and logged');
select t_ok(not (core_app_screen('People') ->> 'allowed')::boolean, 'No other Core screen answers here');
select t_ok((select count(*) from core_lists c, jsonb_path_query(core_app_screen(c.screen), '$.**.actions[*]')) = 0, 'and nothing here changes anything');
