-- 0295: the phone's Areas list, Waiting on you and the ask load in a fraction of the time (2026-12-21).
--
-- my_app_areas() asks each registered screen's rule whether the signed-in person may open it. Every rule works out
-- the same few facts again: who the person is (current_person_id, about 9 ms), the parts they play in the stack
-- (stack_parts, about 55 ms), their capabilities in it (my_capabilities, about 45 ms) and their Elevate roles
-- (elevate_roles, about 200 ms). With 53 screens that was 3 to 6 seconds on the demo district; with every stack's
-- screens registered (0281-0294) it was 19 to 35 seconds.
--
-- my_answers() (what the ask and Siri can answer) and my_work() (Waiting on you) ask every answer and to-do provider
-- the same way, and took about 5 s and 2 s on the demo district, more on the hosted database, where my_answers()
-- reached the 8 second limit (Dec 21: "canceling statement due to statement timeout" when the ask opened).
--
-- Now my_app_areas(), my_answers() and my_work() each open a short-lived memo for their own call: while it runs, each of those four facts is worked out
-- once (once per stack for the parts and capabilities) and reused. The memo lives in settings local to the call's
-- transaction, is keyed to a fresh token for that one call and to the signed-in user, and is closed again before the
-- list is returned, so nothing else ever reads a remembered answer. Outside my_app_areas() each function works exactly
-- as before. The answer itself is unchanged: the same screens for the same person.

-- ------------------------------------------------------------------ the memo, open only inside those three calls
create or replace function _call_memo_get(p_key text) returns text
language plpgsql stable security definer set search_path = public as $$
declare tok text := coalesce(current_setting('k12.call_memo', true), ''); v text;
begin
  if tok = '' then return null; end if;
  v := current_setting('k12.call_memo_' || p_key, true);
  if v is null or left(v, length(tok) + 1) <> tok || '|' then return null; end if;
  return substr(v, length(tok) + 2);
end $$;

create or replace function _call_memo_put(p_key text, p_value text) returns void
language plpgsql stable security definer set search_path = public as $$
declare tok text := coalesce(current_setting('k12.call_memo', true), '');
begin
  if tok <> '' then perform set_config('k12.call_memo_' || p_key, tok || '|' || coalesce(p_value, '~'), true); end if;
end $$;

revoke all on function _call_memo_get(text), _call_memo_put(text, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ the four facts, each remembered for one call
-- Each body below is the function's own, moved unchanged to _<name>_now. The public function keeps its name,
-- signature and grants, and asks the memo first only while one of those three calls has one open.
-- current_person_id's body is 0288's, so the second sign-in step is still checked in every call.

create or replace function _current_person_id_now() returns uuid
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select h.person_id from account_hats h join people p on p.id = h.person_id
      where h.auth_user_id = auth.uid() and h.active and p.active and _sign_in_refusal() is null
        and _mfa_need(h.person_id) is null),
    (select id from people where auth_user_id = auth.uid() and active and _sign_in_refusal() is null
        and _mfa_need(id) is null
      order by level desc limit 1),
    (select p.id from demo_sessions s join demo_personas d on d.key = s.persona
       join people p on (p.id = d.person or p.template_id = d.person)
      where s.auth_user_id = auth.uid() and p.active and p.demo and demo_mode()
      order by (p.template_id is not null) desc limit 1))
$$;

create or replace function current_person_id() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare k text; v text;
begin
  if coalesce(current_setting('k12.call_memo', true), '') = '' then return _current_person_id_now(); end if;
  k := 'person_' || md5(coalesce(auth.uid()::text, '-'));
  v := _call_memo_get(k);
  if v is not null then return nullif(v, '~')::uuid; end if;
  v := _current_person_id_now()::text;
  perform _call_memo_put(k, v);
  return v::uuid;
end $$;

create or replace function _stack_parts_now(p_stack text) returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select p.id, p.level from people p where p.id = current_person_id() and p.active and p.level between 1 and 5),
  r as (select d.id as dept, person_rank(me.id, d.id) as rnk, chief_over(me.id, d.id) as chief
          from me cross join lateral unnest(app_departments(p_stack)) d(id))
  select coalesce(jsonb_agg(part order by part), '[]'::jsonb) from (
    select 'reader' as part from me where level = 5
    union select 'cabinet' from me where level = 4
    union select 'counsel' from me where exists (select 1 from legal_role_holders h where h.person_id = me.id and h.ended_at is null)
    union select 'staff' from r where rnk >= 1 or chief
    union select 'manager' from r where rnk >= 3 or chief
    union select 'head' from r where rnk >= 5 or chief
    union select 'chief' from r where chief
    union select 'work:' || d.id from me join org_units d on d.kind = 'department'
     where person_rank(me.id, d.id) >= 1 or chief_over(me.id, d.id)) x
$$;

-- The parts that don't depend on the stack (reader, cabinet, counsel, and work:<department> for every office the
-- person works in, which asks about each of the district's departments) are the slow half. Inside the memo they are
-- worked out once for the whole list; each stack then adds only its own staff, manager, head and chief.
create or replace function _stack_parts_person_now() returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select p.id, p.level from people p where p.id = current_person_id() and p.active and p.level between 1 and 5)
  select coalesce(jsonb_agg(part order by part), '[]'::jsonb) from (
    select 'reader' as part from me where level = 5
    union select 'cabinet' from me where level = 4
    union select 'counsel' from me where exists (select 1 from legal_role_holders h where h.person_id = me.id and h.ended_at is null)
    union select 'work:' || d.id from me join org_units d on d.kind = 'department'
     where person_rank(me.id, d.id) >= 1 or chief_over(me.id, d.id)) x
$$;

create or replace function _stack_parts_stack_now(p_stack text) returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select p.id, p.level from people p where p.id = current_person_id() and p.active and p.level between 1 and 5),
  r as (select d.id as dept, person_rank(me.id, d.id) as rnk, chief_over(me.id, d.id) as chief
          from me cross join lateral unnest(app_departments(p_stack)) d(id))
  select coalesce(jsonb_agg(part order by part), '[]'::jsonb) from (
    select 'staff' as part from r where rnk >= 1 or chief
    union select 'manager' from r where rnk >= 3 or chief
    union select 'head' from r where rnk >= 5 or chief
    union select 'chief' from r where chief) x
$$;

create or replace function stack_parts(p_stack text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text; v text; base jsonb; r jsonb;
begin
  if coalesce(current_setting('k12.call_memo', true), '') = '' then return _stack_parts_now(p_stack); end if;
  k := 'parts_' || md5(coalesce(auth.uid()::text, '-') || '/' || coalesce(p_stack, ''));
  v := _call_memo_get(k);
  if v is not null then return nullif(v, '~')::jsonb; end if;
  v := _call_memo_get('partsbase_' || md5(coalesce(auth.uid()::text, '-')));
  if v is null then
    base := _stack_parts_person_now();
    perform _call_memo_put('partsbase_' || md5(coalesce(auth.uid()::text, '-')), base::text);
  else
    base := v::jsonb;
  end if;
  select coalesce(jsonb_agg(part order by part), '[]'::jsonb) into r
    from (select jsonb_array_elements_text(base) as part
          union select jsonb_array_elements_text(_stack_parts_stack_now(p_stack))) x;
  perform _call_memo_put(k, r::text);
  return r;
end $$;

create or replace function _my_capabilities_now(p_app text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(key order by sort), '[]') from capabilities
   where app_id = p_app and has_capability(current_person_id(), key)
$$;

create or replace function my_capabilities(p_app text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text; v text; r jsonb;
begin
  if coalesce(current_setting('k12.call_memo', true), '') = '' then return _my_capabilities_now(p_app); end if;
  k := 'caps_' || md5(coalesce(auth.uid()::text, '-') || '/' || coalesce(p_app, ''));
  v := _call_memo_get(k);
  if v is not null then return nullif(v, '~')::jsonb; end if;
  r := _my_capabilities_now(p_app);
  perform _call_memo_put(k, r::text);
  return r;
end $$;

create or replace function _elv_roles_now() returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id, _elv_today() today)
  select coalesce(to_jsonb(array_remove(array[
    case when exists (select 1 from elv_evaluations e where e.employee = me.id) or exists (select 1 from elv_observations o where o.employee = me.id and o.status = 'Shared')
              or exists (select 1 from elv_plans p where p.employee = me.id) then 'employee' end,
    case when exists (select 1 from elv_evaluations e where e.appraiser = me.id and e.status <> 'Closed') then 'appraiser' end,
    case when exists (select 1 from elv_coaches c where c.coach = me.id and c.starts <= me.today and (c.ends is null or c.ends >= me.today)) then 'coach' end,
    case when exists (select 1 from org_units u where u.kind = 'campus' and u.head_person = me.id) then 'lead' end,
    case when chief_head_over('educator_effectiveness') = me.id then 'instruction' end,
    case when exists (select 1 from role_assignments ra where ra.person_id = me.id and ra.department_id = 'educator_effectiveness' and assignment_active(ra)) then 'office' end
  ], null)), '[]'::jsonb)
  from me where me.id is not null
$$;

create or replace function elevate_roles() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text; v text; r jsonb;
begin
  if coalesce(current_setting('k12.call_memo', true), '') = '' then return _elv_roles_now(); end if;
  k := 'elevate_' || md5(coalesce(auth.uid()::text, '-'));
  v := _call_memo_get(k);
  if v is not null then return nullif(v, '~')::jsonb; end if;
  r := _elv_roles_now();
  perform _call_memo_put(k, coalesce(r::text, '~'));
  return r;
end $$;

revoke all on function _current_person_id_now(), _stack_parts_now(text), _stack_parts_person_now(), _stack_parts_stack_now(text),
                        _my_capabilities_now(text), _elv_roles_now()
  from public, anon, authenticated;

-- ------------------------------------------------------------------ the list, with its memo open for its own call
create or replace function my_app_areas() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s app_screens; ok boolean; out jsonb := '[]'; args int; fn text; was text := coalesce(current_setting('k12.call_memo', true), '');
        result jsonb; asked jsonb := '{}';   -- a rule that takes no arguments, such as Safety's, answers once for every screen it guards
begin
  if was = '' then perform set_config('k12.call_memo', gen_random_uuid()::text, true); end if;
  if current_person_id() is null then
    perform set_config('k12.call_memo', was, true);
    return '[]';
  end if;
  for s in select * from app_screens order by area, sort, title loop
    ok := true;
    if s.may is not null then
      select p.pronargs, p.proname into args, fn from pg_proc p where p.oid = s.may;
      begin
        if args = 2 then execute format('select coalesce(%I(%L, %L), false)', fn, s.stack, s.screen) into ok;
        elsif asked ? s.may::text then ok := (asked ->> s.may::text)::boolean;
        else
          execute format('select coalesce(%s, false)', s.may::text) into ok;
          asked := asked || jsonb_build_object(s.may::text, ok);
        end if;
      exception when others then ok := false; end;
    end if;
    if ok then out := out || jsonb_build_array(jsonb_build_object('stack', s.stack, 'screen', s.screen, 'area', s.area,
                                                                  'title', s.title, 'symbol', s.symbol)); end if;
  end loop;
  perform set_config('k12.call_memo', was, true);
  result := (select coalesce(jsonb_agg(jsonb_build_object('area', a, 'screens', x) order by a), '[]')
               from (select e ->> 'area' a, jsonb_agg(e - 'area') x from jsonb_array_elements(out) e group by e ->> 'area') g);
  return result;
end $$;
grant execute on function my_app_areas() to authenticated;
revoke execute on function my_app_areas() from public, anon;

-- ------------------------------------------------------------------ Waiting on you and the ask, each with a memo
-- Their bodies are the functions' own (0089 and later), moved unchanged to _<name>_now. A memo already open (one call
-- inside another) is reused and left open for its owner to close.
create or replace function _my_answers_now() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); out jsonb := '[]'; p record; d jsonb;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account first.');
  end if;
  for p in select c.key, c.module from core_providers c
            where c.kind = 'answer'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      d := call_provider('answer', p.key, '{"op":"describe"}');
      if coalesce((d ->> 'can')::boolean, false) then out := out || ((d - 'can') || jsonb_build_object('key', p.key)); end if;
    exception when others then null;
    end;
  end loop;
  return jsonb_build_object('allowed', true, 'items', out);
end $$;

create or replace function my_answers() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare was text := coalesce(current_setting('k12.call_memo', true), ''); r jsonb;
begin
  if was = '' then perform set_config('k12.call_memo', gen_random_uuid()::text, true); end if;
  r := _my_answers_now();
  perform set_config('k12.call_memo', was, true);
  return r;
end $$;

create or replace function _my_work_now() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); items jsonb; p record; got jsonb; off jsonb := '[]';
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your work.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('source', 'core.tasks', 'stack', 'core', 'key', a.id::text, 'title', k.title,
           'detail', k.details, 'due', k.due, 'link', null)), '[]')
    into items
    from task_assignments a join tasks k on k.id = a.task_id
   where a.assignee = me and a.status = 'Assigned' and k.status = 'Open';
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'todo'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      got := call_provider('todo', p.key, '{}');
      items := items || coalesce((select jsonb_agg(x || jsonb_build_object('source', p.key, 'stack', p.module))
                                    from jsonb_array_elements(got) x), '[]');
    exception when others then
      off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  return jsonb_build_object('allowed', true, 'count', jsonb_array_length(items), 'unavailable', off,
    'items', (select coalesce(jsonb_agg(x order by x ->> 'due' nulls last, x ->> 'title'), '[]') from jsonb_array_elements(items) x));
end $$;

create or replace function my_work() returns jsonb
language plpgsql security definer set search_path = public as $$
declare was text := coalesce(current_setting('k12.call_memo', true), ''); r jsonb;
begin
  if was = '' then perform set_config('k12.call_memo', gen_random_uuid()::text, true); end if;
  r := _my_work_now();
  perform set_config('k12.call_memo', was, true);
  return r;
end $$;

revoke all on function _my_answers_now(), _my_work_now() from public, anon, authenticated;
grant execute on function my_answers(), my_work() to authenticated;
revoke execute on function my_answers(), my_work() from public, anon;

select _hand_functions_to_app();
