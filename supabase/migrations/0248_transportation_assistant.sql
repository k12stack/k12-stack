-- 0248 Transportation Stack, phase 11: questions for K12 Stack's assistant, how transportation records are kept, and
-- GPS readings kept while a legal hold is on (docs/work-orders/2026-12-12-transportation.md, row 11).
--
-- What holds, by construction:
--   * Three answers (0226's contract): "Where is bus 14", "Who rides a stop" and "What if bus 14 is out". The person's
--     device matches the words; the server answers as that person, in a read-only transaction. No AI service and no
--     outside service sees a question or an answer.
--   * Only people who read the live map ask them (transportation.view: Transportation office staff, and chiefs). A
--     driver does not.
--   * An answer carries runs, counts and times. Never a rider's name (names open on Riders, where opening them is
--     written down), a stop's name in "where is bus" (a door-to-door stop can be a family's home), or a coordinate.
--   * "What if bus 14 is out" only reads. It names what would need another bus and which buses have no route. A person
--     changes the route.
--   * Records are classified to the State's records schedule (TSLAC Schedule SD, SD3500, as verified in
--     docs/knowledge-base/texas-records-management; retention_series, 0068) at their own close point, from a map that
--     only migrations write, as Elevate does (0198). No destruction date is set here and nothing is destroyed: Core's
--     disposition needs a person's approval (0071). A district may keep records longer, never shorter (Loc. Gov't Code
--     §203.042). Not legal advice; no attorney has reviewed these readings.
--   * GPS readings follow no transportation series. The nearest is Transitory information (GR1000-50), which is AV:
--     the district sets the period in writing. Until it does, the 30-day setting from phase 6 stands, and the readings
--     are not deleted while any legal hold is on in the district.

-- ------------------------------------------------------------------ helpers
create or replace function _tr_vehicle_label(p_kind text, p_number text) returns text language sql immutable set search_path = public as $$
  select case when p_kind ilike '%bus%' then 'Bus ' || p_number else p_kind || ' ' || p_number end
$$;
create or replace function _tr_lower_first(p text) returns text language sql immutable set search_path = public as $$
  select lower(left(p, 1)) || substr(p, 2)
$$;
create or replace function _tr_n(p_n bigint, p_one text, p_many text default null) returns text language sql immutable set search_path = public as $$
  select p_n || ' ' || case when p_n = 1 then p_one else coalesce(p_many, p_one || 's') end
$$;
create or replace function _tr_list(p text[]) returns text language sql immutable set search_path = public as $$
  select case cardinality(p) when 0 then '' when 1 then p[1] when 2 then p[1] || ' and ' || p[2]
              else array_to_string(p[1:cardinality(p) - 1], ', ') || ' and ' || p[cardinality(p)] end
$$;
-- Assignments in force on a day.
create or replace function _tr_in_force(a tr_assignments, d date) returns boolean language sql immutable set search_path = public as $$
  select a.starts_on <= d and (a.ends_on is null or a.ends_on >= d)
$$;

-- ------------------------------------------------------------------ where is a bus, at a moment
-- The runs the bus has that day, each with its state from the readings up to that moment (0243's _tr_run_state).
create or replace function _tr_bus_answer(p_vehicle uuid, p_at timestamptz) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v tr_vehicles; d date := (p_at at time zone _tr_tz())::date; lbl text; r record; st jsonb; s text; rows_ jsonb := '[]'; n int := 0;
        t time := (p_at at time zone _tr_tz())::time; win_name text; win jsonb;
        cur_name text; cur jsonb; nxt_name text; nxt_at time; open_name text; open_st jsonb; seen timestamptz; say text;
begin
  select * into v from tr_vehicles where id = p_vehicle;
  if v.id is null then return null; end if;
  lbl := _tr_vehicle_label(v.kind, v.number);
  if v.status <> 'In service' then
    return jsonb_build_object('say', format('%s is %s.', lbl, lower(v.status)), 'rows', '[]'::jsonb, 'count', 0);
  end if;
  for r in select x.id, x.name, min(rs.at) as first_at, max(rs.at) as last_at
             from tr_runs x join tr_routes ro on ro.id = x.route join tr_run_stops rs on rs.run = x.id and rs.at is not null
            where ro.vehicle = v.id and x.active and ro.active and is_school_day(d, x.campus)
            group by x.id, x.name order by min(rs.at), x.name loop
    st := _tr_run_state(r.id, d, p_at); s := st ->> 'state'; n := n + 1;
    rows_ := rows_ || jsonb_build_object('label', r.name,
      'value', case s when 'Late' then (st ->> 'minutes_late') || ' minutes late' else s end,
      'detail', format('%s of %s stops made. First stop at %s.', coalesce(st ->> 'stops_done', '0'), coalesce(st ->> 'stops', '0'), to_char(r.first_at, 'HH24:MI')),
      'tone', case when s in ('Late', 'No signal', 'Not finished') then 'warn' when s in ('On time', 'Done') then 'ok' else '' end);
    if cur_name is null and s in ('Late', 'On time', 'No signal') then cur_name := r.name; cur := st; end if;
    -- Runs chained across tiers: the run whose planned span holds the moment is the one the bus is on, the latest
    -- started first, even when an earlier run still reads as late for a stop never marked reached.
    if s in ('Late', 'On time', 'No signal') and t between r.first_at - interval '15 minutes' and r.last_at then win_name := r.name; win := st; end if;
    if nxt_name is null and s = 'Not started' then nxt_name := r.name; nxt_at := r.first_at; end if;
    if s = 'Not finished' then open_name := r.name; open_st := st; end if;
  end loop;
  if win_name is not null then cur_name := win_name; cur := win; end if;
  if n = 0 then
    say := format('%s has no run today.', lbl);
  elsif cur_name is not null then
    seen := (cur ->> 'last_seen')::timestamptz;
    if cur ->> 'state' = 'No signal' then
      say := format('%s should be on %s, but no reading has come from it %s.', lbl, cur_name,
                    case when seen is not null and (seen at time zone _tr_tz())::date = d then 'since ' || _tr_clock(seen) else 'today' end);
    else
      say := format('%s is on %s, %s. It has made %s of %s stops.', lbl, cur_name,
                    case when cur ->> 'state' = 'Late' then _tr_n((cur ->> 'minutes_late')::int, 'minute') || ' late' else 'on time' end,
                    cur ->> 'stops_done', cur ->> 'stops')
             || case when seen is not null then format(' Its last reading came at %s.', _tr_clock(seen)) else '' end
             || case when (select source from tr_positions where vehicle = v.id and at <= p_at order by at desc limit 1) = 'simulator'
                     then ' These are simulated readings.' else '' end;
    end if;
  elsif nxt_name is not null then
    say := format('%s''s next run is %s at %s.', lbl, nxt_name, to_char(nxt_at, 'HH24:MI'))
           || case when open_name is not null then format(' %s ended with %s of %s stops marked made.', open_name, open_st ->> 'stops_done', open_st ->> 'stops') else '' end;
  elsif open_name is not null then
    say := format('%s''s last run, %s, should have finished by now, and %s of %s stops are marked made.', lbl, open_name, open_st ->> 'stops_done', open_st ->> 'stops');
  else
    say := format('%s has made all its runs today.', lbl);
  end if;
  return jsonb_build_object('say', say, 'rows', rows_, 'count', n);
end $$;

create or replace function _tr_bus_named(p text) returns tr_vehicles language sql stable security definer set search_path = public as $$
  select * from tr_vehicles where lower(number) = lower(trim(p)) and status <> 'Retired' order by number limit 1
$$;
create or replace function _tr_bus_choices() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', number, 'label', _tr_vehicle_label(kind, number)) order by number), '[]')
    from tr_vehicles where status <> 'Retired'
$$;

create or replace function transportation_bus_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); want text := nullif(left(trim(f ->> 'bus'), 20), ''); v tr_vehicles; a jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where is a bus', 'app', 'transportation', 'can', _tr_can('transportation.view'), 'private', false,
      'say', jsonb_build_array('where is bus', 'where''s bus', 'where is the bus', 'is bus late', 'bus running late', 'how late is bus', 'bus on time'),
      'facts', jsonb_build_array(jsonb_build_object('key', 'bus', 'label', 'Bus', 'ask', 'Which bus?', 'kind', 'choice')));
  end if;
  if not _tr_can('transportation.view') then return null; end if;
  if op = 'choices' then return case p_args ->> 'fact' when 'bus' then _tr_bus_choices() else '[]'::jsonb end; end if;
  if op <> 'answer' then return null; end if;
  if want is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', jsonb_build_array('bus'), 'private', false); end if;
  v := _tr_bus_named(want);
  if v.id is null then
    return jsonb_build_object('facts', jsonb_build_object('bus', want), 'missing', '[]'::jsonb, 'say', format('I found no bus %s.', want),
                              'rows', '[]'::jsonb, 'count', 0, 'link', '#/transportation/map', 'private', false);
  end if;
  a := _tr_bus_answer(v.id, now());
  return jsonb_build_object('facts', jsonb_build_object('bus', v.number), 'missing', '[]'::jsonb, 'say', a ->> 'say', 'rows', a -> 'rows',
                            'count', a -> 'count', 'link', '#/transportation/map', 'private', false);
end $$;

-- ------------------------------------------------------------------ who rides a stop: counts by run, never names
create or replace function transportation_stop_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); s tr_stops; d date := _tr_today(); riders int; parts text; rows_ jsonb;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Who rides a stop', 'app', 'transportation', 'can', _tr_can('transportation.view'), 'private', false,
      'say', jsonb_build_array('who rides', 'who gets on at', 'riders at', 'how many ride', 'how many riders at', 'who is at stop'),
      'facts', jsonb_build_array(jsonb_build_object('key', 'stop', 'label', 'Stop', 'ask', 'Which stop?', 'kind', 'choice')));
  end if;
  if not _tr_can('transportation.view') then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact' when 'stop' then (select coalesce(jsonb_agg(jsonb_build_object('value', id::text, 'label', name) order by name), '[]')
                                                     from tr_stops where active) else '[]'::jsonb end;
  end if;
  if op <> 'answer' then return null; end if;
  select * into s from tr_stops where id::text = f ->> 'stop';
  if s.id is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', jsonb_build_array('stop'), 'private', false); end if;
  with a as (select a.rider, x.name, x.direction from tr_assignments a join tr_runs x on x.id = a.run
              where a.stop = s.id and _tr_in_force(a, d) and x.active),
       by_run as (select name, direction, count(distinct rider) as n from a group by name, direction)
  select (select count(distinct rider) from a),
         (select string_agg(format('%s on %s', n, name), ', ' order by name) from by_run),
         (select coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', _tr_n(n, 'rider'), 'detail', direction, 'tone', '') order by name), '[]') from by_run)
    into riders, parts, rows_;
  return jsonb_build_object('facts', jsonb_build_object('stop', s.id::text), 'missing', '[]'::jsonb, 'private', false,
    'count', riders, 'rows', rows_, 'link', '#/transportation/riders',
    'say', case when riders = 0 then format('No rider is assigned to %s today.', s.name)
                else format('%s has %s assigned today: %s. Their names open on Riders, where opening them is written down.', s.name, _tr_n(riders, 'rider'), parts) end);
end $$;

-- ------------------------------------------------------------------ what if a bus is out: reads only
create or replace function transportation_bus_out_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); want text := nullif(left(trim(f ->> 'bus'), 20), ''); v tr_vehicles;
        d date := _tr_today(); lbl text; routes_ text[]; n_runs int; n_riders int; n_trips int; n_spare int; spares text[]; rows_ jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'What if a bus is out', 'app', 'transportation', 'can', _tr_can('transportation.view'), 'private', false,
      'say', jsonb_build_array('what if bus', 'if bus is out', 'bus is out', 'bus breaks down', 'bus broke down', 'bus is down', 'without bus', 'spare bus'),
      'facts', jsonb_build_array(jsonb_build_object('key', 'bus', 'label', 'Bus', 'ask', 'Which bus?', 'kind', 'choice')));
  end if;
  if not _tr_can('transportation.view') then return null; end if;
  if op = 'choices' then return case p_args ->> 'fact' when 'bus' then _tr_bus_choices() else '[]'::jsonb end; end if;
  if op <> 'answer' then return null; end if;
  if want is null then return jsonb_build_object('facts', '{}'::jsonb, 'missing', jsonb_build_array('bus'), 'private', false); end if;
  v := _tr_bus_named(want);
  if v.id is null then
    return jsonb_build_object('facts', jsonb_build_object('bus', want), 'missing', '[]'::jsonb, 'say', format('I found no bus %s.', want),
                              'rows', '[]'::jsonb, 'count', 0, 'link', '#/transportation/stops-and-routes', 'private', false);
  end if;
  lbl := _tr_vehicle_label(v.kind, v.number);
  select coalesce(array_agg(ro.name order by ro.name), '{}') into routes_ from tr_routes ro where ro.vehicle = v.id and ro.active;
  select count(*) into n_runs from tr_runs x join tr_routes ro on ro.id = x.route where ro.vehicle = v.id and ro.active and x.active;
  select count(distinct a.rider) into n_riders from tr_assignments a join tr_runs x on x.id = a.run join tr_routes ro on ro.id = x.route
   where ro.vehicle = v.id and ro.active and x.active and _tr_in_force(a, d);
  select count(distinct t.id) into n_trips from tr_trip_vehicles tv join tr_trips t on t.id = tv.trip
   where tv.vehicle = v.id and t.status in ('Requested', 'Approved') and t.leaves_at >= now() and t.leaves_at < now() + interval '14 days';
  with sp as (select w.* from tr_vehicles w where w.status = 'In service' and w.id <> v.id
                 and not exists (select 1 from tr_routes ro where ro.vehicle = w.id and ro.active))
  select count(*), (select coalesce(array_agg(format('%s with %s seats', _tr_vehicle_label(kind, number), capacity) order by capacity desc, number), '{}')
                      from (select * from sp order by capacity desc, number limit 3) t3),
         (select coalesce(jsonb_agg(jsonb_build_object('label', _tr_vehicle_label(kind, number), 'value', capacity || ' seats',
                    'detail', case when wheelchair_positions > 0 then _tr_n(wheelchair_positions, 'wheelchair position') else 'No wheelchair position' end, 'tone', 'ok')
                    order by capacity desc, number), '[]') from sp)
    into n_spare, spares, rows_ from sp;
  rows_ := coalesce((select jsonb_agg(jsonb_build_object('label', r, 'value', 'Needs another bus', 'detail', '', 'tone', 'warn')) from unnest(routes_) r), '[]')
           || case when n_trips > 0 then jsonb_build_array(jsonb_build_object('label', 'Trips in the next 14 days', 'value', n_trips::text, 'detail', '', 'tone', 'warn')) else '[]' end
           || coalesce(rows_, '[]');
  if cardinality(routes_) = 0 and n_trips = 0 then
    say := format('%s has no route and no trip in the next 14 days.', lbl);
  else
    say := format('If %s is out, ', _tr_lower_first(lbl))
           || case when cardinality(routes_) > 0
                   then format('%s %s another bus for %s carrying %s', _tr_list(routes_), case when cardinality(routes_) = 1 then 'needs' else 'need' end,
                               _tr_n(n_runs, 'run'), _tr_n(n_riders, 'rider'))
                        || case when n_trips > 0 then format(', and %s in the next 14 days %s one too', _tr_n(n_trips, 'trip'), case when n_trips = 1 then 'needs' else 'need' end) else '' end
                   else format('%s in the next 14 days %s another bus', _tr_n(n_trips, 'trip'), case when n_trips = 1 then 'needs' else 'need' end) end
           || '.'
           || case when n_spare = 0 then ' Every bus in service has a route.'
                   when n_spare = 1 then format(' 1 bus in service has no route: %s.', spares[1])
                   else format(' %s buses in service have no route: %s%s.', n_spare, array_to_string(spares, ', '),
                               case when n_spare > 3 then format(', and %s more', n_spare - 3) else '' end) end
           || case when v.wheelchair_positions > 0 then format(' %s has %s.', lbl, _tr_n(v.wheelchair_positions, 'wheelchair position')) else '' end
           || case when cardinality(routes_) > 0 then format(' Nothing is changed until a person changes %s.', _tr_list(routes_))
                   else ' Nothing is changed until a person changes the trips.' end;
  end if;
  return jsonb_build_object('facts', jsonb_build_object('bus', v.number), 'missing', '[]'::jsonb, 'say', say, 'rows', rows_,
                            'count', cardinality(routes_) + n_trips, 'link', '#/transportation/stops-and-routes', 'private', false);
end $$;

revoke all on function _tr_bus_answer(uuid, timestamptz), _tr_bus_named(text), _tr_bus_choices(), transportation_bus_answer(jsonb),
  transportation_stop_answer(jsonb), transportation_bus_out_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'transportation.bus', 'transportation', 'transportation_bus_answer(jsonb)', 'Where is a bus');
select _register_provider('answer', 'transportation.stop', 'transportation', 'transportation_stop_answer(jsonb)', 'Who rides a stop');
select _register_provider('answer', 'transportation.bus_out', 'transportation', 'transportation_bus_out_answer(jsonb)', 'What if a bus is out');

-- ------------------------------------------------------------------ how records are kept
create table tr_retention_map (
  record text primary key, table_name text not null, series_number text, auto boolean not null, what text not null, note text, sort int not null
);
insert into tr_retention_map (record, table_name, series_number, auto, what, note, sort) values
  ('vehicle', 'tr_vehicles', 'SD3500-07a', true, 'A vehicle: its description, numbers and history',
   'Vehicle master record. LA: kept for as long as it has value; no date is computed.', 1),
  ('inspection', 'tr_inspections', 'SD3500-07c', true, 'A pre-trip or post-trip inspection', 'Daily activity report: 2 years from its day.', 2),
  ('reading', 'tr_vehicle_readings', 'SD3500-07c', true, 'An odometer or fuel reading', 'Daily activity report: 2 years from its day.', 3),
  ('trip', 'tr_trips', 'SD3500-07d', true, 'A completed field trip or extracurricular trip', 'School bus usage report: 2 years from the day it returned. A trip that was denied or cancelled is not one.', 4),
  ('assignment', 'tr_assignments', 'SD3500-04', true, 'A rider''s assignment to a run and stop, once it ends',
   'Eligible rider documentation (lists of riders by route): 3 years from the last day it was in force.', 5),
  ('rider_count', 'tr_rider_counts', 'SD3500-04', true, 'A count of riders on a route', 'Source for the ridership sections of the State reports: 3 years from the count.', 6),
  ('route', 'tr_routes', 'SD3500-06', false, 'A route and its runs, stops and times',
   'Route description: US + 3 years. The date a route is superseded is not recorded, so a person classifies it.', 7),
  ('collision', 'tr_collisions', 'SD3300-01', false, 'A bus collision', 'Accident report, when a student was hurt; a compound period. A person classifies it.', 8),
  ('incident', 'tr_incidents', null, false, 'A bus incident', 'Classified by a person, by what happened: a student''s discipline or an accident follows that record''s series.', 9),
  ('report', 'tr_report_dates', null, false, 'That a State report was filed',
   'The report itself is in the State''s system: keep the copy filed there under SD3500-05 (Route Services, 3 years) or SD3500-07e (Operations, FE + 5 years).', 10),
  ('position', 'tr_positions', null, false, 'A GPS reading',
   'No transportation series describes it. The nearest is Transitory information (GR1000-50), which is AV: the district sets the period in writing. Until then the district''s days setting (30 to start) applies, and readings are kept while a legal hold is on.', 11);
alter table tr_retention_map enable row level security;
-- Read through tr_records_kept(): like every transportation table, no screen reads it directly.
create policy tr_retention_map_read on tr_retention_map for select to k12_app using (true);
revoke all on tr_retention_map from public, anon, authenticated;
revoke insert, update, delete, truncate on tr_retention_map from k12_app;
grant select on tr_retention_map to k12_app;

create or replace function _tr_classify_one(p_org uuid, p_table text, p_id text, p_series text, p_triggers jsonb) returns void
language sql security definer set search_path = public as $$
  insert into record_classifications (org_id, table_name, record_id, series_number, trigger_dates, source, classified_by)
  select p_org, p_table, p_id, p_series, coalesce(p_triggers, '{}'), 'default_map', current_person_id()
   where exists (select 1 from retention_series where series_number = p_series and record_type = 'series')
  on conflict (org_id, table_name, record_id, series_number) do update set trigger_dates = record_classifications.trigger_dates || excluded.trigger_dates
$$;
-- At each record's own close point. One trigger function for the six tables; the row is read as JSON so each branch
-- names only its own table's columns.
create or replace function _tr_keep() returns trigger language plpgsql security definer set search_path = public as $$
declare j jsonb := to_jsonb(new); o uuid := (to_jsonb(new) ->> 'org_id')::uuid;
begin
  -- A sandbox copy being made (0102's trap): files nothing, and reads no district while the copy is half made.
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  case tg_table_name
    when 'tr_vehicles' then
      perform _tr_classify_one(o, tg_table_name, j ->> 'id', 'SD3500-07a', jsonb_build_object('created', ((j ->> 'created_at')::timestamptz at time zone _tr_tz())::date));
    when 'tr_inspections', 'tr_vehicle_readings' then
      perform _tr_classify_one(o, tg_table_name, j ->> 'id', 'SD3500-07c', jsonb_build_object('created', j ->> 'day'));
    when 'tr_rider_counts' then
      perform _tr_classify_one(o, tg_table_name, j ->> 'id', 'SD3500-04', jsonb_build_object('created', j ->> 'counted_on'));
    when 'tr_assignments' then
      if j ->> 'ends_on' is not null then
        perform _tr_classify_one(o, tg_table_name, j ->> 'id', 'SD3500-04', jsonb_build_object('created', j ->> 'ends_on'));
      end if;
    when 'tr_trips' then
      if j ->> 'status' = 'Completed' then
        perform _tr_classify_one(o, tg_table_name, j ->> 'id', 'SD3500-07d', jsonb_build_object('created', ((j ->> 'returns_at')::timestamptz at time zone _tr_tz())::date));
      end if;
  end case;
  return new;
end $$;
create trigger tr_keep after insert on tr_vehicles for each row execute function _tr_keep();
create trigger tr_keep after insert on tr_inspections for each row execute function _tr_keep();
create trigger tr_keep after insert on tr_vehicle_readings for each row execute function _tr_keep();
create trigger tr_keep after insert on tr_rider_counts for each row execute function _tr_keep();
create trigger tr_keep after insert or update of ends_on on tr_assignments for each row execute function _tr_keep();
create trigger tr_keep after insert or update of status on tr_trips for each row execute function _tr_keep();
-- A record removed (a count entered by mistake, say) takes its filing with it, so no filing points at nothing. Legal
-- holds still stop the delete itself where they cover the row (0070).
create or replace function _tr_unkeep() returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from record_classifications where org_id = old.org_id and table_name = tg_table_name and record_id = old.id::text;
  return old;
end $$;
create trigger tr_unkeep after delete on tr_vehicles for each row execute function _tr_unkeep();
create trigger tr_unkeep after delete on tr_inspections for each row execute function _tr_unkeep();
create trigger tr_unkeep after delete on tr_vehicle_readings for each row execute function _tr_unkeep();
create trigger tr_unkeep after delete on tr_rider_counts for each row execute function _tr_unkeep();
create trigger tr_unkeep after delete on tr_assignments for each row execute function _tr_unkeep();
create trigger tr_unkeep after delete on tr_trips for each row execute function _tr_unkeep();

-- What is already there, in every district.
insert into record_classifications (org_id, table_name, record_id, series_number, trigger_dates, source)
select x.org_id, x.t, x.id, x.s, x.trig, 'default_map' from (
  select org_id, 'tr_vehicles' t, id::text id, 'SD3500-07a' s, jsonb_build_object('created', created_at::date) trig from tr_vehicles
  union all select org_id, 'tr_inspections', id::text, 'SD3500-07c', jsonb_build_object('created', day) from tr_inspections
  union all select org_id, 'tr_vehicle_readings', id::text, 'SD3500-07c', jsonb_build_object('created', day) from tr_vehicle_readings
  union all select org_id, 'tr_rider_counts', id::text, 'SD3500-04', jsonb_build_object('created', counted_on) from tr_rider_counts
  union all select org_id, 'tr_assignments', id::text, 'SD3500-04', jsonb_build_object('created', ends_on) from tr_assignments where ends_on is not null
  union all select org_id, 'tr_trips', id, 'SD3500-07d', jsonb_build_object('created', returns_at::date) from tr_trips where status = 'Completed') x
 where exists (select 1 from retention_series r where r.series_number = x.s and r.record_type = 'series')
on conflict (org_id, table_name, record_id, series_number) do nothing;

-- What the office reads.
-- p_year is the State reports screen's school year; the map does not change with it.
create or replace function tr_records_kept(p_year uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'says', 'How Transportation''s records are kept, from TSLAC Schedule SD, items SD3500 and SD3300. No destruction date is set here, and any destruction needs a person''s approval in Core. A district may keep records longer, never shorter (Loc. Gov''t Code §203.042). Not legal advice; no attorney has reviewed these readings.',
    'positions', 'GPS readings follow no transportation series. The nearest is Transitory information (GR1000-50), which is AV: the district sets the period in writing. Until it does, readings are deleted after the district''s days setting, and kept while a legal hold is on.',
    'records', (select coalesce(jsonb_agg(jsonb_build_object('record', m.record, 'what', m.what, 'series', coalesce(m.series_number, 'A person classifies it'),
        'title', s.title, 'period', s.retention_period, 'automatic', m.auto, 'note', m.note,
        'classified', case when m.series_number is null then null
                           else (select count(*) from record_classifications c where c.table_name = m.table_name and c.series_number = m.series_number) end) order by m.sort), '[]')
        from tr_retention_map m left join retention_series s on s.series_number = m.series_number and s.record_type = 'series'))
   where _tr_can('transportation.view')
$$;
revoke all on function tr_records_kept(uuid) from public, anon;
grant execute on function tr_records_kept(uuid) to authenticated;
revoke all on function _tr_classify_one(uuid, text, text, text, jsonb), _tr_keep(), _tr_unkeep() from public, anon, authenticated;

-- ------------------------------------------------------------------ GPS readings stay while a hold on them is on
-- The purge (0243) decides once, not row by row: while a hold on the buses' records is active in a real district, it
-- deletes no reading, so a claim about a bus keeps its track. A hold covers them when it names the readings or the
-- vehicles (as tables or records) or the Transportation department. A public information request's automatic hold
-- names only the request (0070), so it does not stop the purge. A demo or sandbox holds made-up data, so its readings
-- go as usual. A person deleting a reading is not stopped. When the hold is released, the next purge runs.
create or replace function _tr_positions_held() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from organizations o where o.id = current_org() and o.kind = 'district')
     and exists (select 1 from legal_holds h where h.org_id = current_org() and h.status = 'active'
                   and (coalesce(h.scope -> 'tables', '[]') ?| array['tr_positions', 'tr_vehicles']
                        or coalesce(h.scope -> 'departments', '[]') ? 'transportation'
                        or exists (select 1 from jsonb_array_elements_text(coalesce(h.scope -> 'records', '[]')) r
                                    where r like 'tr\_positions:%' or r like 'tr\_vehicles:%')))
$$;
create or replace function _tr_purge_positions() returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if _tr_positions_held() then
    raise notice 'GPS readings kept: a legal hold on Transportation''s records is active';
    return 0;
  end if;
  delete from tr_positions where at < now() - make_interval(days => _tr_setting_num('transportation_position_days', 1, 365, 30)::int);
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function _tr_positions_held(), _tr_purge_positions() from public, anon, authenticated;

select _hand_functions_to_app();
