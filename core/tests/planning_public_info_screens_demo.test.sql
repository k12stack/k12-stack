-- The Planning and Funding Stack's and the Public Information Stack's screens on the phone (migration 0300), on the
-- demo district. Who gets each screen follows the website's menu (0281), and four screens also go to the people whose
-- own work is on them; each screen reads the website's own function for it and lays it out for the phone; every step
-- a screen offers is the website's own function with the website's own arguments, and works for whoever may and is
-- refused for a teacher and for a director outside these stacks; Public Information's dates are the dates the
-- website's functions counted.
-- Run from the repo root, on a database with 0300 applied and core/tests/helpers.sql loaded:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/planning_public_info_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_planning.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pp7' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pp7' || key)::uuid, key from demo_personas where person is not null;
create function pp7_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pp7' || p_persona)::uuid::text, false) $$;

-- The person's screens of one stack, by their website menu name, sorted byte by byte, without the shared ones (0278).
-- Each screen's may rule is asked as my_app_areas() asks it.
create function pp7_screens(p_stack text) returns text[] language plpgsql security definer as $$
declare s app_screens; ok boolean; out_ text[] := '{}';
begin
  for s in select * from app_screens where stack = p_stack and screen not in ('Settings', 'Import', 'Signatures') loop
    execute format('select coalesce(%I(%L, %L), false)', (select proname from pg_proc where oid = s.may), s.stack, s.screen) into ok;
    if ok then out_ := out_ || s.screen; end if;
  end loop;
  return (select coalesce(array_agg(x order by x collate "C"), '{}') from unnest(out_) x);
end $$;

-- One screen, as the phone reads it.
create function pp7_read(p_stack text, p_screen text, p_args jsonb default '{}') returns jsonb language sql as $$
  select case p_stack when 'planning_funding' then planning_app_screen(p_screen, p_args) else pir_app_screen(p_screen, p_args) end $$;

-- A step on a screen (or on one of its records), found by its id.
create function pp7_action(s jsonb, p_id text) returns jsonb language sql immutable as $$
  select jsonb_path_query_first(s, 'strict $.**{0 to 8} ? (@.id == $id && exists(@.label) && exists(@.call))', jsonb_build_object('id', p_id)) $$;

-- The arguments the phone builds for a step from its form (PlanningPublicScreens.Action.arguments): the step's own
-- arguments, then each field at its place; an empty field sends what the website's form sends for that place.
create function pp7_args(a jsonb, v jsonb default '{}') returns jsonb language plpgsql immutable as $$
declare out_ jsonb := coalesce(a -> 'args', '{}'); f jsonb; k text; val jsonb; sent jsonb; empty_ jsonb; parent text;
begin
  for f in select x from jsonb_array_elements(coalesce(a -> 'fields', '[]')) x loop
    k := f ->> 'key';
    val := coalesce(v -> (case when k = '' then 'merge:' || (f ->> 'label') else k end), f -> 'value', 'null');
    if coalesce((f ->> 'merge')::boolean, false) then out_ := out_ || coalesce(val, '{}'); continue; end if;
    empty_ := case coalesce(f ->> 'blank', 'standard') when 'null' then 'null' when 'empty' then '""' when 'omit' then null
                   else case when position('.' in k) > 0 then '""'::jsonb else 'null'::jsonb end end;
    sent := case f ->> 'kind'
      when 'toggle' then to_jsonb(coalesce((val #>> '{}')::boolean, false))
      when 'multi' then case when jsonb_typeof(val) = 'array' then val else '[]' end
      when 'list' then case when jsonb_typeof(val) = 'array' then val
                            else coalesce((select jsonb_agg(trim(x)) from regexp_split_to_table(coalesce(val #>> '{}', ''), '[\n,;]') x where trim(x) <> ''), '[]') end
      when 'select' then val
      when 'number' then case when jsonb_typeof(val) = 'number' then val when coalesce(val #>> '{}', '') ~ '^-?[0-9.]+$' then to_jsonb((val #>> '{}')::numeric) else empty_ end
      when 'file' then case when jsonb_typeof(val) = 'object' then val else empty_ end
      else case when val is null or jsonb_typeof(val) = 'null' or trim(coalesce(val #>> '{}', '')) = '' then empty_ else val end end;
    if sent is null then continue; end if;
    if position('.' in k) > 0 then
      parent := split_part(k, '.', 1);
      out_ := jsonb_set(out_ || jsonb_build_object(parent, coalesce(out_ -> parent, '{}')), array[parent, split_part(k, '.', 2)], sent);
    else
      out_ := out_ || jsonb_build_object(k, sent);
    end if;
  end loop;
  return out_;
end $$;

-- A website function called by name with JSON arguments, as the phone's call reaches it through the API: each
-- argument cast to the function's own type. A refusal or an error comes back as allowed false with its words.
create function pp7_rpc(p_fn text, p_args jsonb) returns jsonb language plpgsql as $$
declare f oid; parts text := ''; n text; t text; i int; out_ jsonb;
begin
  select p.oid into f from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = p_fn;
  for i in 1 .. coalesce(array_length((select proargnames from pg_proc where oid = f), 1), 0) loop
    n := (select proargnames[i] from pg_proc where oid = f);
    t := format_type((select proargtypes[i - 1] from pg_proc where oid = f), null);
    if not p_args ? n then continue; end if;
    parts := parts || case when parts = '' then '' else ', ' end || quote_ident(n) || ' => '
      || case when t = 'jsonb' then format('%L::jsonb', p_args -> n)
              when t like '%[]' then format('(select array_agg(x) from jsonb_array_elements_text(%L::jsonb) x)::%s', coalesce(p_args -> n, '[]'), t)
              else format('(%L::jsonb #>> ''{}'')::%s', p_args -> n, t) end;
  end loop;
  begin
    execute format('select to_jsonb(%I(%s))', p_fn, parts) into out_;
  exception when others then
    return jsonb_build_object('allowed', false, 'reason', sqlerrm, 'raised', true);
  end;
  return coalesce(out_, 'null'::jsonb);
end $$;

-- Takes a step the way the phone does: the step found on the screen, its form filled in, its function called.
create function pp7_take(s jsonb, p_id text, v jsonb default '{}') returns jsonb language plpgsql as $$
declare a jsonb := pp7_action(s, p_id);
begin
  if a is null then return jsonb_build_object('allowed', false, 'reason', 'No step ' || p_id || ' on this screen', 'missing', true); end if;
  return pp7_rpc(a ->> 'call', pp7_args(a, v));
end $$;

-- What the district holds, read as the test's owner.
create function pp7_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;
create function pp7_refused(r jsonb) returns boolean language sql immutable as $$
  select r is not null and jsonb_typeof(r) = 'object' and (r ->> 'allowed')::boolean is false and coalesce(r ->> 'reason', '') <> '' $$;
create function pp7_rows(s jsonb) returns int language sql immutable as $$
  select coalesce(sum(jsonb_array_length(x -> 'rows')), 0)::int from jsonb_array_elements(coalesce(s -> 'sections', '[]')) x $$;
grant execute on function pp7_as(text), pp7_screens(text), pp7_read(text, text, jsonb), pp7_action(jsonb, text), pp7_args(jsonb, jsonb),
  pp7_rpc(text, jsonb), pp7_take(jsonb, text, jsonb), pp7_one(text), pp7_refused(jsonb), pp7_rows(jsonb) to authenticated;

create temp table pp7_pf (screen text, sort int, may text);
insert into pp7_pf values ('Overview', 10, '_app_menu_may'), ('Plans', 20, '_pp_may'), ('Funding', 30, '_app_menu_may'), ('Progress', 40, '_app_menu_may'),
  ('Reviews', 50, '_app_menu_may'), ('Committees', 60, '_pp_may'), ('What the law asks', 70, '_app_menu_may'), ('Compliance', 80, '_app_menu_may'),
  ('Grants', 90, '_app_menu_may'), ('Evidence', 100, '_pp_may'), ('Requirement library', 110, '_app_menu_may'), ('Priorities', 120, '_app_menu_may');
create temp table pp7_pi (screen text, sort int, may text);
insert into pp7_pi values ('Overview', 10, '_app_menu_may'), ('Requests', 20, '_app_menu_may'), ('Discovery', 30, '_app_menu_may'), ('Review', 40, '_app_menu_may'),
  ('Release', 45, '_app_menu_may'), ('Department work', 50, '_pp_may'), ('Legal', 60, '_app_menu_may'), ('Connectors', 70, '_app_menu_may');
grant select on pp7_pf, pp7_pi to authenticated;
create temp table pp7_v (k text primary key, v text);
grant select, insert, update on pp7_v to authenticated;

-- ===================================================================== Registration
select t_ok((select count(*) from app_screens a join pp7_pf x on x.screen = a.screen and x.sort = a.sort and a.may = (x.may || '(text,text)')::regprocedure
              where a.stack = 'planning_funding' and a.area = 'Planning and Funding') = 12,
            'Twelve Planning and Funding screens are registered in the website''s menu order, each with its may rule');
select t_ok((select count(*) from app_screens a join pp7_pi x on x.screen = a.screen and x.sort = a.sort and a.may = (x.may || '(text,text)')::regprocedure
              where a.stack = 'public_information' and a.area = 'Public Information') = 8,
            'Eight Public Information screens are registered in the website''s menu order, each with its may rule');
select t_ok((select bool_and(exists (select 1 from app_menu_screens m where m.stack = 'planning_funding' and m.screen = x.screen)) from pp7_pf x)
              and (select bool_and(exists (select 1 from app_menu_screens m where m.stack = 'public_information' and m.screen = x.screen)) from pp7_pi x),
            'and every one is on the website''s menu (0281)');
select t_ok(not exists (select 1 from app_screens where stack in ('planning_funding', 'public_information') and screen = 'Signatures'),
            'No Signatures screen: signatures wait in the work list (0299)');
select t_ok(not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname like 'public\_%'
                          and (proname like '%planning%' or proname like '%pir%' or proname like '%info%')),
            'No new function is a public_ one');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace
                          and (p.proname like '\_pp\_%' or p.proname in ('planning_app_screen', 'pir_app_screen', 'planning_app_record_meeting', 'pir_attach_upload'))
                          and not coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)),
            'Every new function sets its search path');
select t_ok((select bool_and(p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app'
                             and has_function_privilege('authenticated', p.oid, 'execute') and not has_function_privilege('anon', p.oid, 'execute'))
               from pg_proc p where p.pronamespace = 'public'::regnamespace
                and p.proname in ('planning_app_screen', 'pir_app_screen', 'planning_app_record_meeting', 'pir_attach_upload'))
              and (select count(*) from pg_proc where pronamespace = 'public'::regnamespace
                     and proname in ('planning_app_screen', 'pir_app_screen', 'planning_app_record_meeting', 'pir_attach_upload')) = 4,
            'The two readers and the two steps run as the app, which reads only its own district, and only signed-in people may call them');
select t_ok(not exists (select 1 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like '\_pp\_%'
                          and (has_function_privilege('authenticated', p.oid, 'execute') or has_function_privilege('anon', p.oid, 'execute'))),
            'The screens'' own pieces are not called directly');
select t_ok(not exists (select 1 from core_providers where fn::text like '%app\_screen%' or fn::text like '\_pp\_%'),
            'Nothing new is offered to Siri, Spotlight or Waiting on you');

-- ===================================================================== Who sees which screen
select pp7_as('planning_director');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = (select array_agg(screen order by screen collate "C") from pp7_pf)
              and pp7_screens('public_information') = '{}',
            'The Director of Planning and Accountability sees the twelve Planning and Funding screens, and no Public Information screen');
reset role;
select pp7_as('planning_specialist');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = (select array_agg(screen order by screen collate "C") from pp7_pf)
              and pp7_screens('public_information') = '{}', 'So does the Planning Specialist');
reset role;
select pp7_as('planning_federal');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = (select array_agg(screen order by screen collate "C") from pp7_pf)
              and pp7_screens('public_information') = '{}', 'So does the Director of Federal Programs');
reset role;
select pp7_as('supt_planning_funding');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = (select array_agg(screen order by screen collate "C") from pp7_pf)
              and pp7_screens('public_information') = (select array_agg(screen order by screen collate "C") from pp7_pi),
            'The superintendent, who reads everything, sees all twenty');
reset role;
select pp7_as('planning_principal');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = array['Committees', 'Evidence', 'Plans'] and pp7_screens('public_information') = '{}',
            'The principal sees Plans, Committees and Evidence: the campus plan, the campus committee and the requirements to document');
select t_ok((select array_agg(s ->> 'screen' order by s ->> 'screen' collate "C") from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
              where s ->> 'stack' = 'planning_funding' and s ->> 'screen' not in ('Settings', 'Import')) = array['Committees', 'Evidence', 'Plans'],
            'and the person''s Areas (my_app_areas) say the same');
reset role;
select pp7_as('pio');
set role authenticated;
select t_ok(pp7_screens('public_information') = (select array_agg(screen order by screen collate "C") from pp7_pi),
            'The Public Information Officer sees the seven Public Information screens');
select t_ok(pp7_screens('planning_funding') = array['Plans'],
            'and Plans, because the officer heads a department and may start its improvement plan, as on the website');
reset role;
select pp7_as('records_specialist');
set role authenticated;
select t_ok(pp7_screens('public_information') = (select array_agg(screen order by screen collate "C") from pp7_pi) and pp7_screens('planning_funding') = '{}',
            'So does the Records Specialist');
reset role;
select pp7_as('pir_counsel');
set role authenticated;
select t_ok(pp7_screens('public_information') = array['Legal', 'Release', 'Requests', 'Review'] and pp7_screens('planning_funding') = '{}',
            'District Counsel sees Requests, Review, Release and Legal, as the website''s menu shows counsel');
reset role;
select pp7_as('pir_department');
set role authenticated;
select t_ok(pp7_screens('public_information') = array['Department work'],
            'The department head sees Department work, where the search asked of them waits');
select t_ok(pp7_screens('planning_funding') = array['Plans'],
            'and Plans, because they may start their department''s improvement plan');
reset role;
select pp7_as('hr_employee');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = '{}' and pp7_screens('public_information') = '{}', 'A teacher sees none of them');
reset role;
select pp7_as('wo_director');
set role authenticated;
select t_ok(pp7_screens('planning_funding') = '{}' and pp7_screens('public_information') = '{}',
            'Nor does the Director of Maintenance, whose work is in neither stack');
reset role;

-- ===================================================================== Every screen reads for whoever may see it
select pp7_as('planning_specialist');
set role authenticated;
select t_ok((select bool_and(coalesce((pp7_read('planning_funding', screen) ->> 'allowed')::boolean, false)) from pp7_pf),
            'Every Planning screen reads for the Planning Specialist, who also works in Federal Programs');
select t_ok(pp7_rows(pp7_read('planning_funding', 'Overview')) > 0 and pp7_rows(pp7_read('planning_funding', 'Plans')) = 2
              and pp7_rows(pp7_read('planning_funding', 'Progress')) > 0 and pp7_rows(pp7_read('planning_funding', 'Funding')) > 0
              and pp7_rows(pp7_read('planning_funding', 'Reviews')) > 0 and pp7_rows(pp7_read('planning_funding', 'Committees')) = 2
              and pp7_rows(pp7_read('planning_funding', 'What the law asks')) > 0 and pp7_rows(pp7_read('planning_funding', 'Requirement library')) > 0
              and pp7_rows(pp7_read('planning_funding', 'Priorities')) = 3,
            'and each has the demo district''s plans, objectives, funding, reviews, committees, readings, library and priorities on it');
select t_ok((select bool_and(coalesce((pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', p.id)) ->> 'allowed')::boolean, false))
               from (select (x ->> 'id') id from jsonb_array_elements(pf_plan_list() -> 'plans') x) p),
            'Each plan opens, with its needs, goals, objectives and strategies');
reset role;

select pp7_as('planning_federal');
set role authenticated;
select t_ok((select bool_and(coalesce((pp7_read('planning_funding', screen) ->> 'allowed')::boolean, false)) from pp7_pf),
            'Every Planning screen reads for the Director of Federal Programs');
insert into pp7_v values ('grant', (select g ->> 'id' from jsonb_array_elements(fp_grant_list() -> 'grants') g limit 1));
insert into pp7_v values ('req', (select r ->> 'id' from jsonb_array_elements(fp_my_evidence() -> 'to_review') r order by r ->> 'name' limit 1));
select t_ok(pp7_rows(pp7_read('planning_funding', 'Grants', jsonb_build_object('grant', (select v from pp7_v where k = 'grant')))) > 20
              and pp7_read('planning_funding', 'Grants', jsonb_build_object('grant', (select v from pp7_v where k = 'grant'), 'by', 'campus')) #>> '{choices,value}' = 'campus'
              and (pp7_read('planning_funding', 'Grants', jsonb_build_object('grant', (select v from pp7_v where k = 'grant'), 'package', true)) ->> 'title') = 'Audit package',
            'The grant opens by requirement area and by campus, and its audit package opens');
select t_ok((select array_agg(a ->> 'id' order by a ->> 'id' collate "C") from jsonb_array_elements(pp7_read('planning_funding', 'Evidence', jsonb_build_object('requirement', (select v from pp7_v where k = 'req'))) -> 'actions') a)
              = array['accept', 'assign', 'link', 'na', 'return'],
            'A requirement waiting for review offers its reviewer Accept and Return, and the office Assign, Not applicable and Link to the plan');
reset role;

select pp7_as('planning_principal');
set role authenticated;
select t_ok((select bool_and(coalesce((pp7_read('planning_funding', screen) ->> 'allowed')::boolean, false)) from unnest(array['Plans', 'Committees', 'Evidence']) screen)
              and pp7_rows(pp7_read('planning_funding', 'Evidence')) >= 10,
            'The principal''s three screens read, with the campus''s requirements on Evidence');
select t_ok(pp7_refused(pp7_read('planning_funding', 'Overview')) and pp7_refused(pp7_read('planning_funding', 'Priorities')),
            'and the rest are refused, with a reason');
reset role;

select pp7_as('pio');
set role authenticated;
select t_ok((select bool_and(coalesce((pp7_read('public_information', screen) ->> 'allowed')::boolean, false)) from pp7_pi),
            'Every Public Information screen reads for the Public Information Officer');
select t_ok(pp7_rows(pp7_read('public_information', 'Requests', '{"s": "all"}')) = jsonb_array_length(pir_request_list('all', null) -> 'requests')
              and pp7_rows(pp7_read('public_information', 'Requests', '{"s": "all", "q": "PIR-2026-0004"}')) = 1,
            'Requests lists every request the website lists, by tab, and finds one by its number');
insert into pp7_v values ('r', (select r ->> 'id' from jsonb_array_elements(pir_request_list('all', null) -> 'requests') r where r ->> 'tracking_no' = 'PIR-2026-0004'));
select t_ok(coalesce((pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))) ->> 'allowed')::boolean, false)
              and coalesce((pp7_read('public_information', 'Discovery', jsonb_build_object('r', (select v from pp7_v where k = 'r'))) ->> 'allowed')::boolean, false)
              and pp7_rows(pp7_read('public_information', 'Review', jsonb_build_object('r', (select v from pp7_v where k = 'r'), 'f', 'all'))) > 5,
            'A request opens, with its discovery and its review');
select t_ok(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))) ->> 'sensitive' = 'true'
              and pp7_read('public_information', 'Overview') ->> 'sensitive' = 'true',
            'Every Public Information screen is marked as holding people''s details, so the phone hides it from screenshots');

-- The dates are the website's: the request's own dates, the lists' 10th business day, a department's due day.
select t_ok((select bool_and(x ->> 'value' is not distinct from business_app_day((d ->> 'due')::date))
               from jsonb_array_elements(pir_request((select v from pp7_v where k = 'r')::uuid) -> 'dates') d,
                    jsonb_array_elements(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))) -> 'sections') s,
                    jsonb_array_elements(s -> 'rows') x
              where s ->> 'title' = 'Dates under chapter 552' and x ->> 'id' = d ->> 'key')
              and (select count(*) from jsonb_array_elements(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))) -> 'sections') s,
                                        jsonb_array_elements(s -> 'rows') x where s ->> 'title' = 'Dates under chapter 552') = jsonb_array_length(pir_request((select v from pp7_v where k = 'r')::uuid) -> 'dates'),
            'Each of a request''s dates under chapter 552 is the date pir_request counted, on the district''s business-day calendar');
select t_ok((select bool_and(exists (select 1 from jsonb_array_elements(x -> 'facts') f where f ->> 0 = '10th business day'
                                       and f ->> 1 like business_app_day((r #>> '{tenth,due}')::date) || '%'))
               from jsonb_array_elements(pir_request_list('open', null) -> 'requests') r,
                    jsonb_array_elements(pp7_read('public_information', 'Requests') -> 'sections') s, jsonb_array_elements(s -> 'rows') x
              where x ->> 'id' = r ->> 'id' and r #>> '{tenth,due}' is not null),
            'Each open request''s 10th business day on the list is the day pir_request_list counted');
reset role;

select pp7_as('pir_department');
set role authenticated;
insert into pp7_v values ('a', (select a ->> 'id' from jsonb_array_elements(pir_department_work('mine') -> 'mine') a where a ->> 'status' = 'Assigned' limit 1));
select t_ok((select bool_and(x ->> 'value' = 'Due ' || business_app_day((a ->> 'due')::date))
               from jsonb_array_elements(pir_department_work('mine') -> 'mine') a,
                    jsonb_array_elements(pp7_read('public_information', 'Department work') -> 'sections') s, jsonb_array_elements(s -> 'rows') x
              where x ->> 'id' = a ->> 'id'),
            'The department head''s search shows the due day the website shows');
select t_ok(pp7_action(pp7_read('public_information', 'Department work', jsonb_build_object('a', (select v from pp7_v where k = 'a'))), 'certify') is not null,
            'and opens with the form to certify the search');
select t_ok(pp7_refused(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))))
              and pp7_refused(pp7_read('public_information', 'Overview')),
            'but not the request itself, or the office''s screens: a department sees what is asked of it, not who asked');
reset role;

-- A teacher and a director outside these stacks: refused everywhere, with a plain reason.
select pp7_as('hr_employee');
set role authenticated;
select t_ok((select bool_and(pp7_refused(pp7_read('planning_funding', screen))) from pp7_pf)
              and (select bool_and(pp7_refused(pp7_read('public_information', screen))) from pp7_pi),
            'A teacher is refused every one of the twenty screens, with a reason');
select t_ok(pp7_refused(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', pp7_one('select id from pf_plans where kind = ''District'' limit 1'))))
              and pp7_refused(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'r'))))
              and pp7_refused(pp7_read('public_information', 'Department work', jsonb_build_object('a', (select v from pp7_v where k = 'a')))),
            'and every record on them: a plan, a request, a search asked of a department');
reset role;
select pp7_as('wo_director');
set role authenticated;
select t_ok((select bool_and(pp7_refused(pp7_read('planning_funding', screen))) from pp7_pf)
              and (select bool_and(pp7_refused(pp7_read('public_information', screen))) from pp7_pi)
              and pp7_refused(pp7_read('planning_funding', 'Evidence', jsonb_build_object('requirement', (select v from pp7_v where k = 'req')))),
            'So is the Director of Maintenance');
reset role;

-- ===================================================================== Steps, as the phone takes them
-- Priorities: the website's Add a priority.
select pp7_as('planning_director');
set role authenticated;
select t_ok(pp7_refused(pp7_read('planning_funding', 'Compliance')) and pp7_read('planning_funding', 'Grants') ->> 'reason' like 'Nothing here is assigned to you%',
            'For the director, Compliance and Grants say what the website says to planning staff with no grant work: nothing is theirs there');
select t_ok(pp7_take(pp7_read('planning_funding', 'Priorities'), 'addpri', '{"p_name": "Safe and welcoming schools (synthetic)", "p_description": "Every student feels safe."}') ->> 'id' is not null,
            'The director adds a priority from the phone');
select t_ok(pp7_one('select count(*) from pf_priorities where name = ''Safe and welcoming schools (synthetic)'' and active and sort = 4') = '1',
            'and it is kept as the website keeps it: active, after the others');
-- Reviews: a review window.
select t_ok(coalesce((pp7_take(pp7_read('planning_funding', 'Reviews'), 'addwin',
                 jsonb_build_object('p_name', 'Winter formative review (synthetic)', 'p_opens_on', (now()::date + 30)::text, 'p_due_on', (now()::date + 45)::text)) ->> 'allowed')::boolean, true)
              and pp7_one('select count(*) from pf_review_windows where name = ''Winter formative review (synthetic)'' and kind = ''Formative''') = '1',
            'and a review window, Formative unless she says otherwise');
-- Progress: a measurement.
insert into pp7_v select 'obj', x ->> 'id' from jsonb_array_elements(pp7_read('planning_funding', 'Progress') -> 'sections') s, jsonb_array_elements(s -> 'rows') x
  where exists (select 1 from jsonb_array_elements(x -> 'actions') a where a ->> 'call' = 'pf_record_measurement') limit 1;
insert into pp7_v values ('measures', pp7_one(format('select count(*) from pf_measurements where objective = %L', (select v from pp7_v where k = 'obj'))));
select t_ok(pp7_take(pp7_read('planning_funding', 'Progress'), 'measure:' || (select v from pp7_v where k = 'obj'), '{"p_value": "71.2", "p_note": "Benchmark (synthetic)"}') ->> 'standing' is not null,
            'The objective''s owner records a measurement on Progress');
select t_ok(pp7_one(format('select count(*) from pf_measurements where objective = %L', (select v from pp7_v where k = 'obj')))::int = (select v from pp7_v where k = 'measures')::int + 1
              and pp7_one(format('select value from pf_measurements where objective = %L order by created_at desc, id desc limit 1', (select v from pp7_v where k = 'obj'))) = '71.2',
            'and it is added, never changed');
-- The campus plan: returned with a reason.
insert into pp7_v values ('cplan', pp7_one('select id from pf_plans where kind = ''Campus'' and status = ''Submitted'' limit 1'));
select t_ok(pp7_take(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', (select v from pp7_v where k = 'cplan'))), 'return') is not null
              and pp7_refused(pp7_take(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', (select v from pp7_v where k = 'cplan'))), 'return'))
              and pp7_action(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', (select v from pp7_v where k = 'cplan'))), 'approve') ->> 'confirm' like 'Approve this plan?%',
            'Returning the campus plan needs its reason, and approving it asks first, as on the website');
select pp7_take(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', (select v from pp7_v where k = 'cplan'))), 'return', '{"p_reason": "Add a strategy for grade 2 (synthetic)."}');
select t_ok(pp7_one(format('select status || '':'' || return_reason from pf_plans where id = %L', (select v from pp7_v where k = 'cplan'))) = 'Returned:Add a strategy for grade 2 (synthetic).',
            'The director returns the campus plan from the phone');
reset role;
select pp7_as('planning_principal');
set role authenticated;
select t_ok(pp7_take(pp7_read('planning_funding', 'Plans', jsonb_build_object('plan', (select v from pp7_v where k = 'cplan'))), 'addneed',
                     '{"p_fields.statement": "Grade 2 fluency is below the district (synthetic).", "p_fields.data_source": "Middle-of-year benchmark (synthetic)"}') ->> 'id' is not null
              and pp7_one(format('select category || '':'' || kind || '':'' || priority from pf_needs where plan = %L and data_source = ''Middle-of-year benchmark (synthetic)''', (select v from pp7_v where k = 'cplan')))
                  = 'Student achievement:Need:false',
            'The principal adds a finding to the returned plan, with the website''s choices for what was left as it was');
-- The campus committee: plan a meeting, then record it with what the committee did about the plan.
insert into pp7_v values ('com', pp7_one('select id from pf_committees where kind = ''Campus'' limit 1'));
select t_ok(coalesce((pp7_take(pp7_read('planning_funding', 'Committees', jsonb_build_object('committee', (select v from pp7_v where k = 'com'))), 'addmeet',
                     jsonb_build_object('p_fields.held_on', pp7_one('select (now() at time zone _tz())::date'), 'p_fields.starts_at', '07:30', 'p_fields.place', 'Riverbend library (synthetic)')) ->> 'allowed')::boolean, true)
              and pp7_one(format('select count(*) from pf_meetings where committee = %L and place = ''Riverbend library (synthetic)'' and status = ''Planned'' and kind = ''Regular''', (select v from pp7_v where k = 'com'))) = '1',
            'The principal plans a committee meeting');
insert into pp7_v values ('meet', pp7_one(format('select id from pf_meetings where committee = %L and place = ''Riverbend library (synthetic)''', (select v from pp7_v where k = 'com'))));
select t_ok(pp7_action(pp7_read('planning_funding', 'Committees', jsonb_build_object('committee', (select v from pp7_v where k = 'com'))), 'rec:' || (select v from pp7_v where k = 'meet')) ->> 'call' = 'planning_app_record_meeting',
            'and records it from the phone');
select pp7_take(pp7_read('planning_funding', 'Committees', jsonb_build_object('committee', (select v from pp7_v where k = 'com'))), 'rec:' || (select v from pp7_v where k = 'meet'),
                '{"p_minutes": "Reviewed the fall results (synthetic).", "p_kind": "Reviewed the plan", "p_detail": "Vote 7 to 0 (synthetic)"}');
select t_ok(pp7_one(format('select status from pf_meetings where id = %L', (select v from pp7_v where k = 'meet'))) = 'Held'
              and pp7_one(format('select count(*) from pf_committee_actions where meeting = %L and kind = ''Reviewed the plan'' and detail = ''Vote 7 to 0 (synthetic)''', (select v from pp7_v where k = 'meet'))) = '1'
              and pp7_one(format('select count(*) from pf_meeting_attendance where meeting = %L and present', (select v from pp7_v where k = 'meet')))::int > 0,
            'The meeting is held, with who was there and what the committee did about the plan');
reset role;

-- Federal programs: accept a requirement's documentation; record a campus allocation.
select pp7_as('planning_federal');
set role authenticated;
select pp7_take(pp7_read('planning_funding', 'Evidence', jsonb_build_object('requirement', (select v from pp7_v where k = 'req'))), 'accept', '{"p_note": "Accepted (synthetic)."}');
select t_ok(pp7_one(format('select status from fp_requirements where id = %L', (select v from pp7_v where k = 'req'))) = 'Accepted',
            'The Director of Federal Programs accepts a requirement''s documentation from the phone');
select pp7_take(pp7_read('planning_funding', 'Grants', jsonb_build_object('grant', (select v from pp7_v where k = 'grant'))), 'alloc',
                jsonb_build_object('p_unit', 'campus_rbe', 'p_amount', '220000', 'p_note', 'Revised (synthetic)'));
select t_ok(pp7_one(format('select amount from fp_allocations where grant_id = %L and unit = ''campus_rbe''', (select v from pp7_v where k = 'grant')))::numeric = 220000,
            'and records a campus''s allocation, as entered: it moves no money');
reset role;

-- Public Information: a request entered as it arrived, then worked.
select pp7_as('pio');
set role authenticated;
insert into pp7_v values ('newr', pp7_take(pp7_read('public_information', 'Overview'), 'intake',
  jsonb_build_object('p_fields.request_text', 'All bus route contracts signed in 2026 (synthetic).', 'p_fields.channel', 'Mail',
                     'p_fields.received_at', (now() - interval '2 hours')::text, 'p_fields.requestor_name', 'Pat Rivera (synthetic)')) ->> 'id');
select t_ok((select v from pp7_v where k = 'newr') is not null
              and pp7_one(format('select request_text || '':'' || channel from pir_requests where id = %L', (select v from pp7_v where k = 'newr'))) = 'All bus route contracts signed in 2026 (synthetic).:Mail',
            'The officer enters a request that came by mail, in the requestor''s own words');
select t_ok(pp7_action(pp7_read('public_information', 'Requests'), 'intake') -> 'opens' = '{"screen": "Requests", "key": "r", "from": "id"}',
            'and the phone opens it once it is saved');
select pp7_take(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'note', '{"p_note": "Called to confirm the dates (synthetic)."}');
select t_ok(pp7_one(format('select count(*) from pir_events where request = %L and detail like ''%%Called to confirm the dates (synthetic).%%''', (select v from pp7_v where k = 'newr'))) = '1',
            'adds a note to its history');
select pp7_take(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'edit',
                '{"p_fields.summary": "Bus route contracts, 2026 (synthetic)", "p_fields.category": "Transportation"}');
select t_ok(pp7_one(format('select summary || '':'' || category || '':'' || coalesce(requestor_name, '''') from pir_requests where id = %L', (select v from pp7_v where k = 'newr')))
              = 'Bus route contracts, 2026 (synthetic):Transportation:Pat Rivera (synthetic)',
            'changes the working details, and the requestor''s name stays as it was');
select pp7_take(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'ask',
                '{"p_asked": "Route contracts signed in 2026 (synthetic)."}');
select t_ok(pp7_one(format('select count(*) from pir_assignments where request = %L and status = ''Assigned''', (select v from pp7_v where k = 'newr'))) = '1',
            'asks a department to search, due on the office''s usual day');
select pp7_take(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'step:Certified a later date',
                jsonb_build_object('p_fields.available_on', (now()::date + 20)::text));
select t_ok(pp7_one(format('select count(*) from pir_events where request = %L and kind = ''Certified a later date''', (select v from pp7_v where k = 'newr'))) = '1',
            'and records a step under chapter 552, with its own field');
select t_ok(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))) #>> '{sections,1,rows,0,status}' like 'Done%',
            'which the 10th business day then shows as done, as the website counts it');
-- The original's file, stored by the phone first.
-- (the phone stores the file in the district's documents first, as the person; here the test puts it there)
insert into pp7_v values ('path', document_upload_path(repeat('b', 64), 'pdf'));
reset role;
-- As on Supabase, signed-in people can read storage.objects (0125's policies decide which rows).
grant select on storage.objects to authenticated;
insert into storage.objects (bucket_id, name) select 'district-documents', v from pp7_v where k = 'path';
select pp7_as('pio');
set role authenticated;
select pp7_take(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'orig',
                jsonb_build_object('p_doc', jsonb_build_object('sha256', repeat('b', 64), 'ext', 'pdf')));
select t_ok(pp7_one(format('select d.sha256 from pir_requests r join documents d on d.id = r.original_document where r.id = %L', (select v from pp7_v where k = 'newr'))) = repeat('b', 64),
            'The file of the original is attached once, with its fingerprint');
select t_ok(pp7_action(pp7_read('public_information', 'Requests', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'orig') is null,
            'and is not offered again');
-- Legal: a nonbusiness day, added and removed.
select pp7_take(pp7_read('public_information', 'Legal'), 'addday', jsonb_build_object('p_day', '2027-03-26', 'p_kind', 'designated', 'p_label', 'Spring staff day (synthetic)', 'p_reference', 'Board meeting of Feb 11, 2027 (synthetic)'));
select t_ok(pp7_one('select count(*) from pir_nonbusiness_days where day = ''2027-03-26'' and removed_at is null') = '1',
            'The officer adds a day the board designated');
select pp7_take(pp7_read('public_information', 'Legal'), 'rm:2027-03-26', '{"p_reason": "Entered by mistake (synthetic)."}');
select t_ok(pp7_one('select count(*) from pir_nonbusiness_days where day = ''2027-03-26'' and removed_at is null') = '0',
            'and removes it with a reason');
-- Connectors: a place a person searches.
select pp7_take(pp7_read('public_information', 'Connectors'), 'addsrc', '{"p_fields.name": "Transportation paper files (synthetic)", "p_fields.holds": "Route sheets and signed contracts"}');
select t_ok(pp7_one('select count(*) from pir_sources where name = ''Transportation paper files (synthetic)'' and unit is null and retired_at is null') = '1',
            'adds a place a person searches, kept by no one department');
select t_ok(not exists (select 1 from jsonb_path_query(pp7_read('public_information', 'Connectors'), 'strict $.**.label') l where lower(l #>> '{}') like '%secret%'),
            'and no step on Connectors asks for a secret');
-- Discovery: a search of K12 Stack's records.
select t_ok(pp7_take(pp7_read('public_information', 'Discovery', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'k12', '{"p_terms": "route"}') ->> 'found' is not null,
            'searches the records in K12 Stack for the request');
select t_ok(pp7_action(pp7_read('public_information', 'Discovery', jsonb_build_object('r', (select v from pp7_v where k = 'newr'))), 'rdask') #>> '{service,name}' = 'pir-assist/suggest',
            'and asks for a suggested reading from the same drafting service as the website');
reset role;

-- The department head certifies the search asked of them.
select pp7_as('pir_department');
set role authenticated;
select t_ok(pp7_refused(pp7_take(pp7_read('public_information', 'Department work', jsonb_build_object('a', (select v from pp7_v where k = 'a'))), 'certify',
                     '{"p.places": "The HR shared drive (synthetic)", "p.method": "Searched by name and date", "p.found": "Nothing responsive"}')),
            'Certifying needs the statement ticked');
select pp7_take(pp7_read('public_information', 'Department work', jsonb_build_object('a', (select v from pp7_v where k = 'a'))), 'certify',
                '{"p.places": "The HR shared drive (synthetic)", "p.method": "Searched by name and date", "p.found": "Nothing responsive", "p.agree": true}');
select t_ok(pp7_one(format('select status from pir_assignments where id = %L', (select v from pp7_v where k = 'a'))) = 'Certified',
            'and the search is certified from the phone, under their name');
reset role;

-- Counsel confirms a reading.
select pp7_as('pir_counsel');
set role authenticated;
select pp7_take(pp7_read('public_information', 'Legal'), 'confirm:tx.pia.optional_holiday');
select t_ok(pp7_one('select decision from pir_readings where rule_key = ''tx.pia.optional_holiday'' order by at desc limit 1') = 'confirmed',
            'District Counsel confirms the district''s reading of a rule');
reset role;

-- The same steps, refused to a teacher and to the Director of Maintenance.
select pp7_as('planning_director');
set role authenticated;
insert into pp7_v values ('pri', pp7_args(pp7_action(pp7_read('planning_funding', 'Priorities'), 'addpri'), '{"p_name": "Teacher priority (synthetic)"}')::text);
reset role;
select pp7_as('pio');
set role authenticated;
insert into pp7_v values ('intake', pp7_args(pp7_action(pp7_read('public_information', 'Overview'), 'intake'), '{"p_fields.request_text": "Someone else''s request (synthetic)."}')::text);
reset role;
select pp7_as('hr_employee');
set role authenticated;
select t_ok(pp7_refused(pp7_rpc('pf_save_priority', (select v from pp7_v where k = 'pri')::jsonb))
              and pp7_refused(pp7_rpc('pir_intake', (select v from pp7_v where k = 'intake')::jsonb))
              and pp7_refused(pp7_rpc('fp_review', jsonb_build_object('p_requirement', (select v from pp7_v where k = 'req'), 'p_accept', true)))
              and pp7_refused(pp7_rpc('pir_attach_upload', jsonb_build_object('p_id', (select v from pp7_v where k = 'newr'), 'p_doc', jsonb_build_object('sha256', repeat('c', 64), 'ext', 'pdf'))))
              and pp7_refused(pp7_rpc('planning_app_record_meeting', jsonb_build_object('p_id', (select v from pp7_v where k = 'meet'), 'p_minutes', 'x', 'p_present', '[]'::jsonb, 'p_kind', null, 'p_plan', null, 'p_detail', null))),
            'A teacher who sends the same steps is refused each one');
reset role;
select pp7_as('wo_director');
set role authenticated;
select t_ok(pp7_refused(pp7_rpc('pf_save_priority', (select v from pp7_v where k = 'pri')::jsonb))
              and pp7_refused(pp7_rpc('pir_intake', (select v from pp7_v where k = 'intake')::jsonb))
              and pp7_refused(pp7_rpc('pir_set_reading', '{"p_rule": "tx.holidays", "p_decision": "confirmed", "p_note": null}')),
            'So is the Director of Maintenance');
reset role;
select t_ok(pp7_one('select count(*) from pf_priorities where name = ''Teacher priority (synthetic)''') = '0'
              and pp7_one('select count(*) from pir_requests where request_text = ''Someone else''''s request (synthetic).''') = '0',
            'and nothing they sent was kept');
