-- 0252 The App: Transportation on the phone (2026-12-16). Thomas Lawing approved the Transportation release ("Merge and
-- apply. Ensure the website aligns with the demo and the app updates accordingly."), and his standing rule for the app
-- is that it holds the person's hand through each step and says who is on first, so they need not open the website.
--
-- What the phone does with Transportation:
--   * A driver records the day's pre-trip and post-trip inspection from the to-do (tr_my_bus, tr_submit_inspection,
--     0244 and 0246, unchanged). A failed critical item still takes the bus out of service and Work Order still opens
--     the repair; the phone holds no rule.
--   * Whoever may decide a trip (the requester's supervisor, the campus principal, or a person the authority rule
--     allows) approves or denies it on the decision card (tr_decide_trip, 0245, unchanged).
--   * A new answer, Where my trips stand (transportation.my_trips), walks each open trip the person can see through its
--     steps (0249's contract): Transportation puts a bus and driver on it, then the supervisor or principal approves it.
--     It names who may take the step, opens Decide when the step is the person's own, and offers Nudge when it is not.
--
-- Rules set here:
--   * Who owns a step is never stored. It is worked out each time by the same checks the step's own function uses.
--   * A nudge stays inside K12 Stack (Thomas Lawing, 2026-12-16: "Inside K12 Stack only"): an in-app notice through
--     notify(), which a phone shows with only the stack's name and the kind of ask (0222). No email. One nudge per person
--     per step per trip per day. Whoever is nudged already has the step on their to-do list (transportation.trips).
--   * A nudge reaches the people nearest the step: the requester's supervisor and the campus principal for an approval,
--     Transportation's own staff for a bus. Chiefs who could also take it are named but not asked, unless no one nearer can.
--   * An answer names trips, places, times and counts. Never a rider.

-- ---------------------------------------------------------------- who may take a trip's step
-- Everyone who may decide the trip, as _tr_trip_may_decide decides it for the person asking, nearest first: the
-- requester's supervisors and the campus principal, then those the authority rule allows, lowest level first.
create or replace function _tr_trip_deciders(p_trip text)
returns table (id uuid, full_name text, title text, near boolean)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title, (reports_to(t.requested_by, p.id) or _tr_campus_head(t.campus, p.id, t.requested_by)) as near
    from tr_trips t join people p on p.org_id = current_org()
   where t.id = p_trip and p.active and p.level between 1 and 5 and p.id <> t.requested_by
     and (reports_to(t.requested_by, p.id) or _tr_campus_head(t.campus, p.id, t.requested_by)
          or check_authority(p.id, 'transportation.trip.approve', 'transportation', null, array[t.requested_by]) is null)
   order by 4 desc, p.level, p.full_name
$$;
revoke all on function _tr_trip_deciders(text) from public, anon, authenticated;

-- Whoever puts buses and drivers on a trip, Transportation's own staff first.
create or replace function _tr_trip_schedulers()
returns table (id uuid, full_name text, title text, near boolean)
language sql stable security definer set search_path = public as $$
  select w.id, w.full_name, w.title,
         exists (select 1 from role_assignments ra where ra.person_id = w.id and ra.department_id = dept_for('transportation') and assignment_active(ra)) as near
    from _who_may('transportation.trip.schedule', 'transportation') w
   order by 4 desc, (select level from people where id = w.id), w.full_name
$$;
revoke all on function _tr_trip_schedulers() from public, anon, authenticated;

-- ---------------------------------------------------------------- where one trip stands
-- The step a trip is on for the person asking. "ids" (whom a nudge reaches) is for the server only.
create or replace function _tr_trip_step(p_trip text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); t tr_trips; code text; what text; nxt text; since date; owners jsonb := '[]'; ids jsonb := '[]';
  mine boolean := false; decide jsonb; tone text := 'warn'; buses text; days int; place text;
begin
  select * into t from tr_trips where id = p_trip and org_id = current_org();
  if t.id is null or not _tr_trip_visible(t.requested_by, t.campus) then return null; end if;
  if t.status not in ('Requested', 'Approved') or t.returns_at <= now() then return null; end if;
  place := 'the trip to ' || t.destination;
  days := (t.leaves_at at time zone _tr_tz())::date - _tr_today();
  select string_agg(_tr_vehicle_label(v.kind, v.number), ', ' order by v.number) into buses
    from tr_trip_vehicles tv join tr_vehicles v on v.id = tv.vehicle where tv.trip = t.id;

  if t.status = 'Approved' then
    code := 'done'; tone := 'ok';
    what := format('Approved. It leaves %s%s.', _tr_when(t.leaves_at), case when buses is not null then ' on ' || buses else '' end);
    nxt := 'Transportation records how it went after it is back.';
  elsif t.leaves_at <= now() then
    return null;                                        -- left without a decision: the requester or Transportation cancels it
  elsif not coalesce(_tr_trip_seated(t.id), false) then
    code := 'seat';
    what := format('Transportation puts a bus and a driver on %s, for %s students and %s adults.', place, t.students, t.adults);
    nxt := 'Then the requester''s supervisor or the campus principal approves it.';
    select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.full_name, 'title', s.title, 'near', s.near)), '[]') into owners from _tr_trip_schedulers() s;
    mine := _tr_can('transportation.trip.schedule');
  elsif _tr_trip_stopped(t.id) then
    code := 'fix';
    what := format('Transportation fixes what the check card says stops %s.', place);
    nxt := 'Then the requester''s supervisor or the campus principal approves it.';
    select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.full_name, 'title', s.title, 'near', s.near)), '[]') into owners from _tr_trip_schedulers() s;
    mine := _tr_can('transportation.trip.schedule');
  else
    code := 'approve';
    what := format('The requester''s supervisor or the campus principal approves %s%s.', place, case when buses is not null then ' (' || buses || ')' else '' end);
    nxt := 'Approving it sets the cost aside and tells Transportation the trip is on.';
    select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'name', d.full_name, 'title', d.title, 'near', d.near)), '[]') into owners from _tr_trip_deciders(t.id) d;
    mine := _tr_trip_may_decide(t.requested_by, t.campus);
  end if;

  if code <> 'done' then
    since := (t.requested_at at time zone _tr_tz())::date;
    if days <= 3 then tone := 'bad'; end if;
    -- A nudge reaches the nearest owners: those who normally take the step, or the first three who may.
    ids := coalesce((select jsonb_agg(x -> 'id') from jsonb_array_elements(owners) x where (x ->> 'near')::boolean),
                    (select jsonb_agg(x -> 'id') from (select x from jsonb_array_elements(owners) x limit 3) y), '[]');
  end if;

  decide := case when not mine then null
                 when code = 'approve' then jsonb_build_object('source', 'transportation.trips', 'key', 'tr-trip:' || t.id || ':approve',
                        'title', 'Approve the trip to ' || t.destination,
                        'detail', format('%s, %s. Asked by %s', _tr_campus_name(t.campus), _tr_when(t.leaves_at), _tr_person(t.requested_by)))
                 when code in ('seat', 'fix') then jsonb_build_object('source', 'transportation.trips', 'key', 'tr-trip:' || t.id || ':schedule',
                        'title', 'Find a bus for the trip to ' || t.destination,
                        'detail', format('%s, %s: %s students and %s adults', _tr_campus_name(t.campus), _tr_when(t.leaves_at), t.students, t.adults))
                 end;

  return jsonb_build_object(
    'ref', t.id, 'code', code, 'title', concat_ws(' · ', t.purpose, _tr_when(t.leaves_at)),
    'step', what, 'next', nxt, 'tone', tone, 'mine', mine,
    'who', case when code = 'done' then '' when mine then 'You' else _who_words(owners) end,
    'since', case when since is null then ''
                  when _tr_today() - since <= 0 then 'Waiting since today'
                  else 'Waiting ' || _n_words(_tr_today() - since, 'day', 'days') end
             || case when since is null then ''
                     when days <= 0 then '. It leaves today.'
                     when days = 1 then '. It leaves tomorrow.'
                     else format('. It leaves in %s.', _n_words(days, 'day', 'days')) end,
    'decide', decide,
    'nudge', case when code <> 'done' and not mine and jsonb_array_length(ids) > 0
                  then jsonb_build_object('source', 'transportation.trip', 'ref', t.id) end,
    'ids', ids);
end $$;
revoke all on function _tr_trip_step(text) from public, anon, authenticated;

-- Every trip the person can see that is still ahead: the person's own steps first, then the ones leaving soonest.
create or replace function _tr_trip_steps() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(s - 'ids' - 'code'
           order by (s ->> 'mine')::boolean desc, (s ->> 'code') = 'done', s ->> 'tone' = 'bad' desc, lv), '[]')
    from (select _tr_trip_step(t.id) s, t.leaves_at lv from tr_trips t
           where t.org_id = current_org() and t.status in ('Requested', 'Approved') and t.returns_at > now()
           order by t.leaves_at limit 40) x
   where s is not null
$$;
revoke all on function _tr_trip_steps() from public, anon, authenticated;

-- ---------------------------------------------------------------- Where my trips stand
create or replace function transportation_my_trips_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff(); steps jsonb; n int; open_n int; lead_step jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where my trips stand', 'app', 'transportation', 'can', can, 'private', false,
      'say', jsonb_build_array('my trip', 'my trips', 'my field trip', 'my field trips', 'trip approved', 'trips waiting', 'trip requests', 'my trip request', 'trips stand'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  steps := _tr_trip_steps();
  n := jsonb_array_length(steps);
  open_n := (select count(*) from jsonb_array_elements(steps) s where s ->> 'who' <> '');
  lead_step := (select s from jsonb_array_elements(steps) s where s ->> 'who' <> '' limit 1);
  say := case when n = 0 then 'No trip you can see is coming up.'
              when lead_step is null then format('%s approved and coming up. Nothing is waiting.', _n_words(n, 'trip is', 'trips are'))
              when (lead_step ->> 'mine')::boolean then 'The next step is yours: ' || (lead_step ->> 'title') || '. ' || (lead_step ->> 'step')
              else (lead_step ->> 'title') || ': ' || (lead_step ->> 'step') || ' Waiting on ' || (lead_step ->> 'who') || '.' end
         || case when open_n = 2 then ' 1 more trip has a step waiting.'
                 when open_n > 2 then format(' %s more trips have a step waiting.', open_n - 1) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n,
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('label', s ->> 'title', 'value', case when s ->> 'who' = '' then 'Approved' else 'Waiting' end,
               'detail', s ->> 'step', 'tone', s ->> 'tone')), '[]') from jsonb_array_elements(steps) s),
    'steps', steps, 'link', '#/transportation/trips', 'say', say);
end $$;
revoke all on function transportation_my_trips_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'transportation.my_trips', 'transportation', 'transportation_my_trips_answer(jsonb)', 'Where my trips stand');

-- ---------------------------------------------------------------- nudges
create table tr_trip_nudges (
  id        uuid primary key default gen_random_uuid(),
  trip      text not null references tr_trips(id) on delete cascade,
  step      text not null,                -- the step's code when asked
  person    uuid not null references people(id) on delete cascade,
  asked_by  uuid not null references people(id),
  asked_at  timestamptz not null default now()
);
select _org_table('tr_trip_nudges');
create unique index tr_trip_nudges_one on tr_trip_nudges (org_id, trip, step, person);
create index on tr_trip_nudges (person);
revoke select, insert, update, delete on tr_trip_nudges from authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('transportation.trip_nudge', 'transportation', 'A trip is waiting on you', false, '{inapp}',
   'A trip is waiting on you',
   '{asker} asked about {trip}: {step}', '#/transportation/trips')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic = 'transportation.trip_nudge' on conflict do nothing;

create or replace function _nudge_trip(p_trip text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s jsonb; who uuid; asked text[] := '{}'; already text[] := '{}'; nm text;
begin
  s := _tr_trip_step(p_trip);
  if s is null then return jsonb_build_object('allowed', false, 'reason', 'That trip is not one you can see. Ask where your trips stand to see the ones you can.'); end if;
  if s ->> 'code' = 'done' then return jsonb_build_object('allowed', false, 'reason', 'That trip is approved. Nothing is waiting on it.'); end if;
  if (s ->> 'mine')::boolean then return jsonb_build_object('allowed', false, 'reason', 'This step is yours. Open it on your list to take it.'); end if;
  for who in select (x #>> '{}')::uuid from jsonb_array_elements(s -> 'ids') x loop
    nm := (select full_name from people where id = who);
    if exists (select 1 from tr_trip_nudges n where n.trip = p_trip and n.step = s ->> 'code' and n.person = who
                and n.asked_at > now() - interval '1 day') then
      already := already || nm;
      continue;
    end if;
    insert into tr_trip_nudges (trip, step, person, asked_by) values (p_trip, s ->> 'code', who, me)
      on conflict (org_id, trip, step, person) do update set asked_by = excluded.asked_by, asked_at = now();
    perform notify(who, 'transportation.trip_nudge', jsonb_build_object(
      'asker', (select full_name from people where id = me), 'trip', s ->> 'title', 'step', s ->> 'step'));
    asked := asked || nm;
  end loop;
  perform write_audit('transportation.trip.nudge', 'Allowed', format('%s %s', p_trip, s ->> 'code'));
  return jsonb_build_object('allowed', true, 'asked', to_jsonb(asked), 'already', to_jsonb(already),
    'say', case when cardinality(asked) = 0 then format('%s was already asked today.', _tr_list(already))
                else format('I asked %s. It is on their list and their phone.', _tr_list(asked))
                     || case when cardinality(already) > 0 then format(' %s was already asked today.', _tr_list(already)) else '' end end);
end $$;
revoke all on function _nudge_trip(text) from public, anon, authenticated;

-- The one nudge the phone calls (0249), now with trips. Only sources listed here can be nudged.
create or replace function nudge_step(p_source text, p_ref text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if current_person_id() is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  if p_source = 'capital.contractor_pay' then return _nudge_pay_app(p_ref); end if;
  if p_source = 'transportation.trip' then return _nudge_trip(p_ref); end if;
  return jsonb_build_object('allowed', false, 'reason', 'That step can''t be nudged.');
end $$;
revoke all on function nudge_step(text, text) from public, anon;
grant execute on function nudge_step(text, text) to authenticated;

select _hand_functions_to_app();
