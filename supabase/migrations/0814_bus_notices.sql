-- 0814: a family hears on the phone that the bus is late, and hears when their child's stop, time or bus changes.
-- (Build 1, notices that arrive; docs/design/transportation.md, rules 7 and 8)
--
-- Late buses (0243). The one email for a run and day stays as it was, off until the district turns it on. With it, a parent who
-- turned notices on for a phone or a browser (0686) gets one there too, unless they chose none on that device or it is in their quiet
-- hours: a late bus is not news by morning, so it is never held for later.
--
-- A change. Every hour from 6 in the morning to 8 at night, with the district's other hourly work (no new timer), each rider's plan
-- for the next week day is compared with the plan the family was last told: the stops, the times and the route. When it is
-- different the parents get one email and one notice on their devices: the words say it changed and send them to the bus card, and
-- never name the child, the stop or the time. However many times the office saves in a day, a family is told once that day; what
-- changed after that is told the next morning. The first time this runs it only writes down the plans, so nothing already changed is
-- news, and a child placed on a bus for the first time is not a "change". A child taken off every bus is not told here: the office calls.
--
-- Who hears is who may open that child's bus card (_tr_family_bus): a parent an order keeps from pickup or possession, a restricted
-- contact, and a family where the other parent's address is confidential hear nothing. Never in a visitor's sandbox.
--
-- The card, on the website and the phone, says the day something changed and, when the next day's plan is different, what it will be.
--
-- Space: one row of about 100 bytes for each rider, written again only when the plan changes, and at most two for each parent.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0814: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'transportation_notices_on', 'true'::jsonb, 'A district choice.', 'Transportation', 'Tell families when their child''s bus stop or time changes',
       'Parents who may see the bus card get one email, and a notice on their phone if they turned those on. Turn it off while next year''s routes are being built: what changes while it is off is not told later.', 'boolean', 'department:transportation'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'transportation_notices_on');
update settings set description = 'When on, the parents of riders whose stop the late bus has not reached get one email per run and day, naming the bus and the minutes, and a notice on their phone if they turned those on. Never from the simulator.'
 where key = 'transportation_family_late_email';

-- What each family was last told their child's plan is. Hashes: the plan itself stays where it is.
create table tr_rider_told (
  rider uuid primary key references tr_riders(id) on delete cascade,
  place uuid not null,                  -- the stops, where they are and the times, both ways
  route uuid not null,                  -- the routes, so a different bus counts
  told_on date                          -- the last day the family was told of a change
);
-- When a parent was last told of a late bus or a change, for the phone's own look for news (family_news, 0553)
create table tr_family_told (
  guardian uuid not null references guardians(id) on delete cascade, kind text not null check (kind in ('late', 'changed')), at timestamptz not null default now(), primary key (guardian, kind)
);
select _org_table('tr_rider_told'), _org_table('tr_family_told');
select _legal_hold_guard_on('tr_rider_told'), _legal_hold_guard_on('tr_family_told');
revoke all on tr_rider_told, tr_family_told from anon, authenticated;

-- A notice on a parent's own devices, by their own choices (0686). True when one was written.
create function _tr_ring(p_guardian uuid, p_kind text, p_words text) returns boolean language plpgsql security definer set search_path = public as $$
declare ch class_notice_choices; n int; at_ timestamptz;
begin
  insert into tr_family_told (guardian, kind) values (p_guardian, p_kind) on conflict (guardian, kind) do update set at = now();
  select * into ch from class_notice_choices where guardian = p_guardian;
  if not coalesce(ch.push, true) then return false; end if;
  at_ := _after_quiet(case when ch.id is null then '21:00' else ch.quiet_from end, case when ch.id is null then '06:00' else ch.quiet_to end);
  if p_kind = 'late' and at_ > now() then return false; end if;
  insert into push_outbox (subscription, topic, title, body, next_try_at) select s.id, 'transportation.family_' || p_kind, 'K12 Stack', p_words, at_ from push_subscriptions s where s.guardian = p_guardian;
  get diagnostics n = row_count;
  return n > 0;
end $$;

select pg_temp.swap('_tr_check_late(uuid,date,timestamp with time zone,boolean)', $x$a.channel_hints ->> 'name' as name
        from$x$, $x$a.channel_hints ->> 'name' as name, a.channel_hints ->> 'language' as lang
        from$x$);
select pg_temp.swap('_tr_check_late(uuid,date,timestamp with time zone,boolean)', $x$      if _queue_email('transportation_late'$x$,
  $x$      perform _tr_ring(g.person, 'late', case when g.lang = 'es' then 'El autobús ' || bus || ' va tarde. Abra K12 Stack.' else 'Bus ' || bus || ' is running late. Open K12 Stack.' end);
      if _queue_email('transportation_late'$x$);

-- ------------------------------------------------------------------ the plan, and what changed
-- The next week day after a day: what a family needs to know tonight
create function _tr_next_day(p_day date) returns date language sql immutable set search_path = public as $$
  select p_day + case extract(isodow from p_day)::int when 5 then 3 when 6 then 2 else 1 end
$$;
-- Every rider's plan on a day, as two short marks. A stop that moved about a hundred metres or more is another place.
create function _tr_plans(p_day date) returns table(rider uuid, student uuid, place uuid, route uuid) language sql stable security definer set search_path = public as $$
  select rd.id, rd.student, md5(string_agg(concat_ws('|', x.direction, x.stop, round(s.lat, 3), round(s.lng, 3), rs.at), ';' order by x.direction, x.stop))::uuid, md5(string_agg(concat_ws('|', x.direction, r.route), ';' order by x.direction, x.stop))::uuid
    from tr_riders rd join tr_assignments x on x.rider = rd.id and x.starts_on <= p_day and (x.ends_on is null or x.ends_on >= p_day)
    join tr_runs r on r.id = x.run and r.active join tr_run_stops rs on rs.run = r.id and rs.stop = x.stop and rs.at is not null join tr_stops s on s.id = x.stop
   where rd.enrolled group by rd.id, rd.student
$$;

-- Inside one district, every hour
create function transportation_change_sweep(p_now timestamptz default now()) returns int language plpgsql security definer set search_path = public as $$
declare local_ timestamp := p_now at time zone _tr_tz(); today date := (p_now at time zone _tr_tz())::date; day_ date; g record; n int := 0; es boolean; changed jsonb;
        on_ boolean := coalesce((_setting('transportation_notices_on') #>> '{}')::boolean, true) and coalesce((select kind from organizations where id = current_org()), 'sandbox') <> 'sandbox';
begin
  if local_::time < '06:00' or local_::time >= '20:00' or not exists (select 1 from tr_assignments) then return 0; end if;
  day_ := _tr_next_day(today);
  insert into tr_rider_told (rider, place, route) select p.rider, p.place, p.route from _tr_plans(day_) p on conflict (rider) do nothing;
  if not on_ then
    update tr_rider_told t set place = p.place, route = p.route from _tr_plans(day_) p where p.rider = t.rider and (p.place, p.route) <> (t.place, t.route);
    return 0;
  end if;
  -- a few hundred riders an hour at most, so a day of new routes goes out over the day
  with c as (select p.rider, p.student, p.place, p.route, p.place <> t.place as moved from _tr_plans(day_) p join tr_rider_told t on t.rider = p.rider
              where (p.place, p.route) <> (t.place, t.route) and t.told_on is distinct from today order by p.rider limit 500),
       w as (update tr_rider_told t set place = c.place, route = c.route, told_on = today from c where c.rider = t.rider returning c.student, c.moved)
  select jsonb_agg(jsonb_build_object('student', w.student, 'moved', w.moved)) into changed from w;
  if changed is null then return 0; end if;
  for g in select a.person, a.channel_hints ->> 'email' as email, a.channel_hints ->> 'name' as name, a.channel_hints ->> 'language' as lang, bool_or((c ->> 'moved')::boolean) as moved
             from jsonb_array_elements(changed) c cross join lateral student_guardians_audience(jsonb_build_object('students', jsonb_build_array(c ->> 'student'))) a
            where coalesce((_tr_family_bus((c ->> 'student')::uuid, a.person, p_now) ->> 'allowed')::boolean, false) group by 1, 2, 3, 4
  loop
    es := g.lang = 'es';
    perform _tr_ring(g.person, 'changed', case when g.moved then case when es then 'Cambió la parada o la hora del autobús de su hijo. Abra la aplicación para verla.' else 'Your child''s bus stop or time has changed. Open the app to see it.' end
                                               else case when es then 'Cambió el autobús de su hijo. Abra la aplicación para verlo.' else 'Your child''s bus has changed. Open the app to see it.' end end);
    if _queue_email('transportation:changed', null, g.email, g.name,
         case when g.moved then case when es then 'Cambió la parada o la hora del autobús de su hijo' else 'Your child''s bus stop or time has changed' end else case when es then 'Cambió el autobús de su hijo' else 'Your child''s bus has changed' end end,
         case when g.moved then case when es then 'Cambió la parada o la hora del autobús de su hijo.' else 'Your child''s bus stop or time has changed.' end
              else case when es then 'Su hijo va en otro autobús. La parada y la hora son las mismas.' else 'Your child rides a different bus. The stop and the time are the same.' end end
         || case when es then E' Abra el portal para familias para verlo.\n\nSi tiene preguntas, llame a la oficina de Transporte.' else E' Open the family portal to see it.\n\nQuestions? Call the Transportation office.' end,
         _portal_link('family'), case when es then 'Abrir el portal para familias' else 'Open the family portal' end) is not null then n := n + 1; end if;
  end loop;
  return n;
end $$;
select pg_temp.swap('sweep_all_organizations()', $x$'transfers', transfer_sweep(),$x$, $x$'transfers', transfer_sweep(), 'bus_changes', transportation_change_sweep(),$x$);

-- ------------------------------------------------------------------ the bus card
-- What a parent who may see the card also needs: the day something changed, and the next day's plan when it is not today's
create function _tr_family_more(p_student uuid, p_day date) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare next_ date := _tr_next_day(p_day); now_ jsonb; then_ jsonb; told date;
begin
  select jsonb_agg(z.j order by z.at, z.j::text) filter (where z.d = p_day), jsonb_agg(z.j order by z.at, z.j::text) filter (where z.d = next_) into now_, then_ from (
    select d.d, rs.at, jsonb_build_object('direction', x.direction, 'stop', s.name, 'time', to_char(rs.at, 'FMHH12:MI AM'), 'bus', v.number) as j
      from (values (p_day), (next_)) d(d) join tr_riders rd on rd.student = p_student join tr_assignments x on x.rider = rd.id and x.starts_on <= d.d and (x.ends_on is null or x.ends_on >= d.d)
      join tr_runs r on r.id = x.run and r.active join tr_routes ro on ro.id = r.route join tr_run_stops rs on rs.run = r.id and rs.stop = x.stop and rs.at is not null join tr_stops s on s.id = x.stop
      left join tr_vehicles v on v.id = ro.vehicle) z;
  select t.told_on into told from tr_rider_told t join tr_riders rd on rd.id = t.rider where rd.student = p_student and t.told_on between p_day - 14 and p_day;
  return jsonb_strip_nulls(jsonb_build_object('changed_on', told, 'next', case when then_ is not null and then_ is distinct from now_ then jsonb_build_object('day', next_, 'rides', then_) end));
end $$;
select pg_temp.swap('_tr_family_bus(uuid,uuid,timestamp with time zone)', $x$  return jsonb_build_object('allowed', true, 'day', d, 'rides', ($x$, $x$  return _tr_family_more(p_student, d) || jsonb_build_object('allowed', true, 'day', d, 'rides', ($x$);

create function _fs_bus_more(r jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select case when r ->> 'changed_on' is not null then jsonb_build_array(_gc_sec('What changed', jsonb_build_array(_gc_row(jsonb_build_object('id', 'changed', 'title', format('The stop, the time or the bus changed on %s.', _fs_date((r ->> 'changed_on')::date))))))) else '[]'::jsonb end
      || case when r -> 'next' is not null then jsonb_build_array(_gc_sec(format('Starting %s', _fs_date((r #>> '{next,day}')::date)), (select jsonb_agg(_gc_row(jsonb_build_object('id', 'n' || o, 'title', concat_ws(', ', x ->> 'direction', x ->> 'time'), 'detail', concat_ws(' · ', x ->> 'stop', 'Bus ' || (x ->> 'bus')))) order by o)
           from jsonb_array_elements(r #> '{next,rides}') with ordinality z(x, o)))) else '[]'::jsonb end
$$;
select pg_temp.swap('family_screen(uuid,text,text,text)', $x$'No bus is planned for this student today.'))); end if;$x$, $x$'No bus is planned for this student today.')) || _fs_bus_more(r)); end if;$x$);

-- The phone's own look for news (0553) hears of both, by the same choice
select pg_temp.swap('family_news(timestamp with time zone)', $x$  return jsonb_build_object('allowed', g is not null or s is not null, 'news', yes);$x$,
  $x$  if g is not null and not yes then yes := exists (select 1 from tr_family_told t where t.guardian = g and t.at > since) and coalesce((select push from class_notice_choices where guardian = g), true); end if;
  return jsonb_build_object('allowed', g is not null or s is not null, 'news', yes);$x$);

revoke all on function _tr_ring(uuid, text, text), _tr_next_day(date), _tr_plans(date), transportation_change_sweep(timestamptz), _tr_family_more(uuid, date), _fs_bus_more(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
