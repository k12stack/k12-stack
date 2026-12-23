-- 0534: Communications used alone.
--   - an emergency alert to an audience with nobody in it was marked Sent, to 0 people. It is refused, as a message is;
--   - the Audiences sheet says a campus is its key, such as RBE, and only the org chart's own id found its staff;
--   - an audience naming a campus that doesn't exist loaded, and the mistake showed when a message was sent.
-- Families: there is no separate contact list. Students and guardians are one shared record (principle 1), and a second list would
-- go stale and miss a court order or a parent's rights. The Students and Parents and guardians sheets load here too, by the campus
-- offices and their principals (0530), and stay in place the day Student Records is turned on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'stacks alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- What is wrong with who a message is for, in plain words. Null when it can be found
create function _comm_ref_problem(p_kind text, p_ref text) returns text language plpgsql stable security definer set search_path = public as $$
declare k text := trim(coalesce(p_ref, ''));
begin
  return case
    when p_kind = 'staff_department' and not exists (select 1 from org_units where id = k and kind = 'department') then format('There is no department %s on the org chart. Use its id, such as maintenance.', k)
    when p_kind in ('staff_campus', 'guardians_campus') and _comm_campus(k) is null then format('There is no campus %s. Use its key, such as RBE.', k)
    when p_kind = 'guardians_class' and not _stack_on('learning') and not exists (select 1 from classes) then 'Class lists come from Teaching and Learning, which is off. Pick a campus or one student instead.'
    when p_kind = 'guardians_class' and not exists (select 1 from classes where id::text = lower(k)) then format('There is no class %s. Use the class''s id.', k)
    when p_kind = 'guardians_student' and not exists (select 1 from students where id::text = lower(k) or local_id = k) then 'There is no student with that number.'
  end;
end $$;
-- A campus by its key on Shared records, or by its id on the org chart; the answer is its key
create function _comm_campus(p_ref text) returns text language sql stable security definer set search_path = public as $$
  select key from records where kind = 'location' and (key = p_ref or id = (select location from org_units where kind = 'campus' and id = p_ref)) order by (key = p_ref) desc limit 1
$$;

do $do$
begin
  perform pg_temp.swap('core_staff_audience(jsonb)', $x$u.kind = 'campus' and u.id = p_args ->> 'id' and assignment_active(a))$x$,
    $x$u.kind = 'campus' and assignment_active(a)
                                         and (u.id = p_args ->> 'id' or u.location = (select id from records where kind = 'location' and key = p_args ->> 'id')))$x$);
  perform pg_temp.swap('_comm_recipients(text,text)', $x$declare studs jsonb; raw jsonb;$x$, $x$declare studs jsonb; raw jsonb; wrong text := _comm_ref_problem(p_kind, p_ref);$x$);
  perform pg_temp.swap('_comm_recipients(text,text)', $x$  case p_kind
    when 'staff_all'$x$, $x$  if wrong is not null then raise exception '%', wrong; end if;
  case p_kind
    when 'staff_all'$x$);
  perform pg_temp.swap('_comm_recipients(text,text)', $x$jsonb_build_object('campus', p_ref)$x$, $x$jsonb_build_object('campus', _comm_campus(trim(p_ref)))$x$);
  perform pg_temp.swap('_comm_recipients(text,text)', $x$jsonb_build_object('students', jsonb_build_array(p_ref))$x$,
    $x$jsonb_build_object('students', (select jsonb_agg(id) from students where id::text = lower(trim(p_ref)) or local_id = trim(p_ref)))$x$);
  perform pg_temp.swap('save_comm_audience(text,text,text)', $x$  select id into id_ from comm_audiences where$x$, $x$  if _comm_ref_problem(p_kind, p_ref) is not null then return refuse('communications.audience.save', _comm_ref_problem(p_kind, p_ref), p_name); end if;
  select id into id_ from comm_audiences where$x$);
  perform pg_temp.swap('send_alert(text,text,text,boolean)', $x$  insert into comm_messages (kind,$x$, $x$  if not coalesce(p_practice, false) then
    begin n := jsonb_array_length(_comm_recipients(p_audience, p_ref));
    exception when others then return refuse('communications.alert.send', sqlerrm, p_template); end;
    if n = 0 then
      return refuse('communications.alert.send', case when p_audience like 'guardians%' then 'Not sent. No family in this audience has an email on file, so nobody would get it. Send it another way now, then load Students and Parents and guardians.'
        else 'Not sent. Nobody is in this audience. Pick another one now.' end, p_template);
    end if;
  end if;
  insert into comm_messages (kind,$x$);
  perform pg_temp.swap('submit_message(text,timestamp with time zone)', $x$'Nobody is in this audience. Check it before sending.'$x$,
    $x$case when m.audience like 'guardians%' and not exists (select 1 from student_guardians where active) then 'Nobody is in this audience. No family is on file yet: load Students, then Parents and guardians.'
         else 'Nobody is in this audience. Check it before sending.' end$x$);
  perform pg_temp.swap('comm_overview()', $x$'texts',$x$, $x$'families', exists (select 1 from student_guardians where active), 'classes', _stack_on('learning') or exists (select 1 from classes),
    'texts',$x$);
end $do$;

revoke all on function _comm_ref_problem(text, text), _comm_campus(text) from public, anon, authenticated;

insert into app_stack_imports (stack, kind) values ('communications', 'students'), ('communications', 'student_families') on conflict do nothing;

-- The campus offices that keep students and families load them here, so Import opens for them as well as for Communications
insert into app_shared_screens (stack, screen, area, needs, sort) values
  ('communications', 'Import', 'Communications', array['part:staff', 'campus.family.manage']::text[], 910)
on conflict (stack, screen) do update set needs = excluded.needs;
do $do$ begin perform pg_temp.swap('_my_capabilities_now(text)', $x$where app_id = p_app and$x$, $x$where (app_id = p_app or (p_app = 'communications' and key = 'campus.family.manage')) and$x$); end $do$;

select _hand_functions_to_app();
