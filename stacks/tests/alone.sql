-- A real district with ONE stack, started by its owner the way the website does it. Loaded by the *_alone.test.sql files:
--   \i stacks/tests/alone.sql
--   select pg_temp.district('work_orders');
create function pg_temp.in_(p_mail text, p_name text default 'Gina Ortiz') returns void language plpgsql security definer as $$
declare u uuid := md5(p_mail)::uuid; begin
  insert into auth.users (id, email, email_confirmed_at, is_anonymous) values (u, p_mail, now(), false) on conflict do nothing;
  perform set_config('k12.org', '', false), set_config('request.jwt.claim.sub', '', false), set_config('request.jwt.claims', json_build_object('sub', u, 'is_anonymous', false, 'app_metadata', json_build_object('provider', 'google'),
    'email', p_mail, 'user_metadata', json_build_object('full_name', p_name))::text, false);
end $$;
-- Every message of the rows that failed, or the status when none did
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.said(p_kind text, p_rows jsonb) returns text language sql as $$
  select string_agg(x ->> 'message', '; ') from jsonb_array_elements(import_rows(p_kind, p_rows, true, p_kind || '.csv') -> 'results') x $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.no(r jsonb) returns text language sql as $$ select case when not (r ->> 'allowed')::boolean then r ->> 'reason' end $$;
-- Signs up with that stack alone, a school (NES) that is also a campus, and three staff of its department besides the
-- Director: mia (Manager), sam (Specialist), cal (Clerk). Leaves the Director signed in.
create function pg_temp.district(p_stack text) returns void language plpgsql as $$
declare dep text; begin
  perform pg_temp.in_('gina@smalltown-isd.example');
  if not (create_organization('Smalltown ISD', array[p_stack], true) ->> 'allowed')::boolean then raise exception 'no district'; end if;
  if p_stack = 'business_office' and not (name_cfo('Fay Chief', 'cfo@smalltown-isd.example') ->> 'turned_on')::boolean then raise exception 'no CFO'; end if;
  perform pg_temp.hat('Director');
  if pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') <> 'Committed' then raise exception 'no school'; end if;
  perform pg_temp.hat('System Architect');
  select department_id into dep from catalog_departments where app_id = p_stack order by sort limit 1;
  if not (save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'supt', null, 'NES') ->> 'allowed')::boolean then raise exception 'no campus'; end if;
  if pg_temp.loaded('people', jsonb_build_array(
      jsonb_build_object('email', 'mia@smalltown-isd.example', 'full_name', 'Mia Ray', 'level', '2', 'employee_id', 'E1', 'department', dep, 'job_title', 'Manager'),
      jsonb_build_object('email', 'sam@smalltown-isd.example', 'full_name', 'Sam Poe', 'level', '1', 'employee_id', 'E2', 'department', dep, 'job_title', 'Specialist'),
      jsonb_build_object('email', 'cal@smalltown-isd.example', 'full_name', 'Cal Dow', 'level', '1', 'employee_id', 'E3', 'department', dep, 'job_title', 'Clerk'))) <> 'Committed' then raise exception 'no staff'; end if;
  perform pg_temp.hat('Director');
end $$;
create function pg_temp.person(p_mail text) returns uuid language sql as $$ select id from people where email = p_mail $$;
