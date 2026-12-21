-- The phone's Areas list (migration 0295), on the demo district: my_app_areas() remembers who the person is and the
-- parts, capabilities and Elevate roles they hold for its own call only, and gives every login exactly the screens it
-- gave before. Run from the repo root, on a database with 0295 applied and core/tests/helpers.sql loaded:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/app_areas_speed_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_safety.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ar' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ar' || key)::uuid, key from demo_personas where person is not null;
create function ar_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('ar' || p_persona)::uuid::text, false) $$;

-- The list as it was worked out before 0295: every rule asked afresh, with no memo open.
create function ar_old_areas() returns jsonb language plpgsql as $$
declare s app_screens; ok boolean; out jsonb := '[]'; args int; fn text;
begin
  if current_person_id() is null then return '[]'; end if;
  for s in select * from app_screens order by area, sort, title loop
    ok := true;
    if s.may is not null then
      select p.pronargs, p.proname into args, fn from pg_proc p where p.oid = s.may;
      begin
        if args = 2 then execute format('select coalesce(%I(%L, %L), false)', fn, s.stack, s.screen) into ok;
        else execute format('select coalesce(%s, false)', s.may::text) into ok; end if;
      exception when others then ok := false; end;
    end if;
    if ok then out := out || jsonb_build_array(jsonb_build_object('stack', s.stack, 'screen', s.screen, 'area', s.area,
                                                                  'title', s.title, 'symbol', s.symbol)); end if;
  end loop;
  return (select coalesce(jsonb_agg(jsonb_build_object('area', a, 'screens', x) order by a), '[]')
            from (select e ->> 'area' a, jsonb_agg(e - 'area') x from jsonb_array_elements(out) e group by e ->> 'area') g);
end $$;

create temp table ar_diff (persona text);
create temp table ar_seen (persona text, n int);
do $$
declare p text; mine jsonb;
begin
  for p in select key from demo_personas where person is not null order by key loop
    perform ar_as(p);
    mine := my_app_areas();
    if mine is distinct from ar_old_areas() then insert into ar_diff values (p); end if;
    insert into ar_seen select p, count(*) from jsonb_array_elements(mine) a, jsonb_array_elements(a -> 'screens');
  end loop;
end $$;
select t_ok((select count(*) from ar_seen) >= 20 and (select count(*) from ar_seen where n > 0) >= 10,
            'Every demo login was asked, and most have screens');
select t_ok(not exists (select 1 from ar_diff), 'Each demo login gets exactly the screens it got before: '
            || coalesce((select string_agg(persona, ', ') from ar_diff), 'none differ'));

-- The memo is open only for the list's own call.
select ar_as('campus_teacher');
select my_app_areas() \g /dev/null
select t_ok(coalesce(current_setting('k12.areas_memo', true), '') = '', 'The memo is closed when the list returns');
select t_ok(current_person_id() = _current_person_id_now() and stack_parts('hr') = _stack_parts_now('hr')
            and my_capabilities('hr') = _my_capabilities_now('hr') and elevate_roles() is not distinct from _elevate_roles_now(),
            'Outside the list, each function answers as its own body does');

-- A remembered answer belongs to one call and one person: another person in the same session is worked out afresh.
select ar_as('hr_director');
select t_ok(my_app_areas() = ar_old_areas(), 'A second person in the same session gets their own list');
select ar_as('nobody-signed-in');
select t_ok(my_app_areas() = '[]'::jsonb, 'Nobody signed in gets no screens');

-- With a memo open by hand, the parts split into the person's own and the stack's add up to the whole.
select ar_as('safety_director');
do $$
declare st text; whole jsonb;
begin
  for st in select distinct stack from app_screens loop
    whole := _stack_parts_now(st);
    perform set_config('k12.areas_memo', gen_random_uuid()::text, true);
    if stack_parts(st) <> whole or stack_parts(st) <> whole then raise exception 'FAIL - parts differ for %', st; end if;
    perform set_config('k12.areas_memo', '', true);
  end loop;
end $$;
select t_ok(true, 'For every stack, the remembered parts match the parts worked out whole');

select t_ok((select bool_and(p.prosecdef and exists (select 1 from unnest(p.proconfig) c where c like 'search_path=%'))
               from pg_proc p where p.pronamespace = 'public'::regnamespace
                and p.proname in ('_areas_memo_get', '_areas_memo_put', '_current_person_id_now', '_stack_parts_now',
                                  '_stack_parts_person_now', '_stack_parts_stack_now', '_my_capabilities_now', '_elevate_roles_now',
                                  'current_person_id', 'stack_parts', 'my_capabilities', 'elevate_roles', 'my_app_areas')),
            'Every function 0295 adds or changes sets its search path');
select t_ok(not has_function_privilege('authenticated', '_areas_memo_put(text,text)', 'execute')
            and not has_function_privilege('authenticated', '_stack_parts_now(text)', 'execute'),
            'Nobody signed in can write to the memo or call the moved bodies directly');
