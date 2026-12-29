-- The screens every stack shares, on the phone (migration 0278), on the demo district: who is given Settings and Bulk
-- import, as the website's menu rules give them, and what each one reads. Signatures left the phone's Areas in 0299:
-- a signature waits in the signer's own work list instead (core/tests/signature_todo_demo.test.sql).
-- Run from the repo root, on a database with 0278 applied:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/shared_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sh' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sh' || key)::uuid, key from demo_personas where person is not null;
create function sh_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sh' || p_persona)::uuid::text, false) $$;
-- The person's shared screens, as stack/screen.
create function sh_screens() returns text[] language sql as $$
  select coalesce(array_agg((s ->> 'stack') || '/' || (s ->> 'screen') order by 1), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'screen' in ('Settings', 'Import', 'Signatures', 'Setup') $$;
grant execute on function sh_as(text), sh_screens() to authenticated;

select t_ok((select count(*) from app_screens where may = '_app_shared_may(text,text)'::regprocedure) = 35,
            'Thirty-five shared screens are registered: 17 Settings, 16 Bulk import and the Safety setup');
select t_ok(not exists (select 1 from app_screens where screen = 'Signatures'), 'Signatures is not a screen in any stack''s Areas (0299)');
set role authenticated;

-- ===================================================================== Maintenance
select sh_as('wo_director');
select t_ok(sh_screens() @> array['work_orders/Settings', 'work_orders/Import'] and not ('work_orders/Signatures' = any (sh_screens())),
            'The Director of Maintenance gets Maintenance settings and bulk import, and no Signatures screen');
select t_ok(not ('business_office/Settings' = any (sh_screens())), 'but not another stack''s settings');
select t_ok((my_stack_settings('work_orders') ->> 'allowed')::boolean
              and jsonb_array_length(my_stack_settings('work_orders') -> 'settings') > 0
              and not exists (select 1 from jsonb_array_elements(my_stack_settings('work_orders') -> 'settings') x where x ->> 'category' <> 'Facilities'),
            'Maintenance settings are the Facilities category, as on the website');
select t_ok((select array_agg(x ->> 'kind' order by x ->> 'kind') from jsonb_array_elements(my_import_kinds('work_orders') -> 'kinds') x)
              = array['assets', 'hand_over_answers', 'inspection_checklists', 'inspection_points', 'inventory', 'places', 'procedures', 'records', 'upkeep_schedules', 'work_orders'], 'and its imports are its own sheets, places, and answers from another program');

select sh_as('wo_tech');
select t_ok(sh_screens() @> array['work_orders/Import'] and not ('work_orders/Settings' = any (sh_screens())),
            'A technician gets bulk import, and not settings, which are for managers');
select t_ok(not exists (select 1 from jsonb_array_elements(my_stack_settings('work_orders') -> 'settings') x where x ->> 'why_not' is null),
            'and could change none of them anyway: each says why not');
select t_ok((set_setting((select x ->> 'key' from jsonb_array_elements(my_stack_settings('work_orders') -> 'settings') x limit 1), '1'::jsonb) ->> 'allowed')::boolean is not true,
            'Changing one is refused by set_setting itself');

-- ===================================================================== A teacher
select sh_as('campus_teacher');
select t_ok(not ('campus/Signatures' = any (sh_screens())), 'A teacher''s signatures are in their work list, not a screen under the Employee Stack');
select t_ok(sh_screens() @> array['learning/Settings', 'learning/Import'],
            'They get Teaching and Learning settings and import, which the website''s menu also shows everyone in that stack');
select t_ok(not exists (select 1 from unnest(sh_screens()) x where x like 'work_orders/%' or x like 'business_office/%' or x like 'safety/%'),
            'but nothing of Maintenance, Business and Finance or Safety');

-- ===================================================================== Safety
select sh_as('safety_director');
select t_ok(sh_screens() @> array['safety/Setup', 'safety/Import', 'safety/Settings'], 'The Director of Safety gets the safety setup, import and settings');
select t_ok(ss_grant_people() is not null and jsonb_array_length(ss_grant_people()) > 0, 'and can pick a person to name for restricted records');
select sh_as('campus_teacher');
select t_ok(ss_grant_people() is null, 'A teacher gets no staff list');

-- ===================================================================== The superintendent reads every screen
select sh_as('supt_work_orders');
select t_ok(sh_screens() @> array['work_orders/Settings', 'safety/Setup', 'hr/Settings'], 'The superintendent reads every stack''s shared screens');
reset role;
