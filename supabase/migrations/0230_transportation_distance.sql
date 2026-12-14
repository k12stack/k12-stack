-- 0230 Transportation Stack, phase 4: distance and eligibility (docs/work-orders/2026-12-12-transportation.md;
-- design in docs/design/transportation.md). Module `transportation`.
--
-- What this is: how far a rider lives from the campus, with how that was measured; the board's hazardous areas as
-- shapes that rest on the policy the board adopted; and a check card that sets the record beside what was read.
--
-- Rules of the stack, set here:
--   * Eligibility shows its measurement and its source (design rule 4). A distance on record says how it was
--     measured and who recorded it. No function and no screen says a rider qualifies for anything: the card says
--     what the record shows and what the law and the handbook ask, as read in 0227.
--   * Nothing is decided on an estimate. The built-in estimate is a straight line times the district's factor. The
--     server works it out from the rider's home point and the campus's point; a person cannot type one. It is kept
--     with what it was made from, and a category resting on it is never confirmed.
--   * The distance provider is a district setting behind one function. Only the built-in estimate works today. A
--     road engine (OSRM, Valhalla) answers through the district's routing worker, which comes in a later phase;
--     Google is not built (owner decision T5). Asked for one of those, the function says so and works nothing out.
--   * A hazardous area is a shape, a name, which of the two kinds the law names, and what the board said makes it
--     so. It belongs to a policy: a title, the date the board adopted it and where the adopted document is kept. A
--     second person confirms the policy against the board's record (design rule 5: a dated value a person
--     confirmed). An area carries a confirmation only while it is in use and its policy is confirmed, adopted and
--     not ended. A changed policy waits for a second person again.
--   * The Hazardous area category is confirmed with an area chosen from those, not with a typed sentence. Whether
--     the home point falls inside the shape is shown and decides nothing: the category is about the walk to school.
--   * The check card is for those who record eligibility. It says how far and whether a home point is inside an
--     area, and never where the home is. The point itself stays behind the logged reveal (0228).
--   * The campus's point is the campus's own location record (Core). Transportation reads it and keeps no copy.
-- Not here: road distance, drive time and the routing worker; drawing a shape by clicking on the map; the adopted
-- document as a file; hazardous-area miles and the 10 percent limit (state reports, a later phase).

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Transportation', v.label, v.description, v.value_type, 'department:transportation', v.options, v.min_value, v.max_value
  from organizations o, (values
  ('transportation_distance_provider', '"Built-in estimate"'::jsonb,
   'A district choice. No law sets it. The agency asks that distance be measured reasonably accurately and consistently (handbook, as read through a summary).',
   'How distance is worked out',
   'Built-in estimate is a straight line from the home point to the campus point, times the factor below. It is always labelled an estimate and never decides eligibility. Road distance from a routing engine comes with the district''s routing worker, which is not built yet.',
   'text', '["Built-in estimate"]'::jsonb, null::numeric, null::numeric),
  ('transportation_estimate_factor', '1.3'::jsonb,
   'A district choice. No law sets it. It only shapes an estimate.',
   'Factor for the built-in estimate',
   'The straight line is multiplied by this number to stand in for the road. From 1 to 2. Roads are rarely straight, so 1.3 is a common starting point. An estimate never decides eligibility.',
   'number', null::jsonb, 1::numeric, 2::numeric),
  ('transportation_measuring_standard', '""'::jsonb,
   'A district choice. The agency asks that distance be measured consistently, between a landmark at the campus and one at the residence (handbook, as read through a summary).',
   'How the district measures distance',
   'One sentence on the landmarks the district measures between, for example from the campus flagpole to the end of the driveway, along public roads. It is shown on every eligibility check card.',
   'text', null::jsonb, null::numeric, null::numeric)
  ) v(key, value, basis, label, description, value_type, options, min_value, max_value)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table tr_hazard_policies (
  id uuid primary key default gen_random_uuid(), title text not null check (length(trim(title)) >= 5),
  adopted_on date not null,                                        -- the date the board adopted it, as a person read it from the board's record
  kept_at text not null check (length(trim(kept_at)) >= 5),        -- where the adopted document is kept: the meeting and item, or the policy code
  ended_on date,
  state text not null default 'Pause and confirm' check (state in ('Pause and confirm', 'Confirmed')),
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(),
  confirmed_by uuid references people(id), confirmed_at timestamptz,
  sample boolean not null default false,
  check ((state = 'Confirmed') = (confirmed_by is not null))
);
create table tr_hazard_areas (
  id uuid primary key default gen_random_uuid(), policy uuid not null references tr_hazard_policies(id) on delete cascade,
  name text not null check (length(trim(name)) >= 3),
  kind text not null check (kind in ('Hazardous traffic conditions', 'High risk of violence')),
  conditions text not null check (length(trim(conditions)) >= 5),  -- what the board said makes it so
  shape jsonb not null,                                            -- a list of [latitude, longitude] corners, in order. No ids.
  active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz
);
-- The landmark Transportation measures to at a campus (the agency asks for a landmark at each end, handbook as read through a summary).
-- A campus's own point stays on the campus's own record (Core); this is Transportation's choice of where on the campus it measures to.
create table tr_campus_points (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id) on delete cascade,
  lat numeric not null check (lat between -90 and 90), lng numeric not null check (lng between -180 and 180),
  landmark text not null check (length(trim(landmark)) >= 3),      -- "Flagpole at the front door"
  sample boolean not null default false, set_by uuid references people(id), set_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['tr_hazard_policies', 'tr_hazard_areas', 'tr_campus_points']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_hazard_policies', 'tr_hazard_areas', 'tr_campus_points']::regclass[]) t;
create unique index tr_campus_points_campus on tr_campus_points (org_id, campus);
create unique index tr_hazard_policies_title on tr_hazard_policies (org_id, lower(title));
create unique index tr_hazard_areas_name on tr_hazard_areas (org_id, lower(name)) where active;
create index on tr_hazard_areas (policy);
revoke select on tr_hazard_policies, tr_hazard_areas, tr_campus_points from authenticated;

alter table tr_eligibility add column hazard_area uuid references tr_hazard_areas(id), add column measure_detail jsonb;   -- what an estimate was made from. No points, no ids.
create index on tr_eligibility (hazard_area) where hazard_area is not null;

-- ------------------------------------------------------------------ distance: one function, the provider behind it
-- Miles along the globe between two points (the haversine formula). A straight line, not a road.
create or replace function _tr_miles(p_lat1 numeric, p_lng1 numeric, p_lat2 numeric, p_lng2 numeric) returns numeric language sql immutable set search_path = public as $$
  select (2 * 3958.8 * asin(least(1, sqrt(power(sin(radians((p_lat2 - p_lat1)::float8) / 2), 2)
          + cos(radians(p_lat1::float8)) * cos(radians(p_lat2::float8)) * power(sin(radians((p_lng2 - p_lng1)::float8) / 2), 2)))))::numeric
$$;
-- The point Transportation measures to at a campus: the landmark it set, or else the point on the campus's own location record.
-- Null where there is neither.
create or replace function _tr_campus_point(p uuid, out lat numeric, out lng numeric, out landmark text, out source text) language sql stable security definer set search_path = public as $$
  select coalesce(t.lat, c.la), coalesce(t.lng, c.lo), t.landmark,
         case when t.lat is not null then 'Transportation' when c.la is not null then 'Campus record' end
    from (select p as id) q
    left join tr_campus_points t on t.campus = q.id
    left join lateral (select x.la, x.lo
            from (select case when jsonb_typeof(r.data -> 'lat') = 'number' then (r.data ->> 'lat')::numeric end as la,
                         case when jsonb_typeof(r.data -> 'lng') = 'number' then (r.data ->> 'lng')::numeric end as lo
                    from records r where r.id = q.id and r.kind = 'location') x
           where x.la between -90 and 90 and x.lo between -180 and 180) c on true
$$;
create or replace function _tr_factor() returns numeric language sql stable security definer set search_path = public as $$
  select case when f between 1 and 2 then f else 1.3 end
    from (select case when jsonb_typeof(v) = 'number' then (v #>> '{}')::numeric end as f from (select _setting('transportation_estimate_factor') as v) s) x
$$;
-- The provider interface. Answers {ok, provider, how, miles, ...} or {ok: false, reason}. The caller passes points
-- and gets a number back: no name and no rider goes in.
create or replace function _tr_distance(p_lat1 numeric, p_lng1 numeric, p_lat2 numeric, p_lng2 numeric) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare prov text := lower(coalesce(nullif(trim(_setting('transportation_distance_provider') #>> '{}'), ''), 'built-in estimate')); f numeric; s numeric;
begin
  if prov in ('built-in estimate', 'builtin') then
    if p_lat1 is null or p_lng1 is null or p_lat2 is null or p_lng2 is null then
      return jsonb_build_object('ok', false, 'provider', 'builtin', 'reason', 'The built-in estimate needs the rider''s home point and the campus''s point.'); end if;
    f := _tr_factor(); s := _tr_miles(p_lat1, p_lng1, p_lat2, p_lng2);
    return jsonb_build_object('ok', true, 'provider', 'builtin', 'how', 'Built-in estimate', 'estimate', true, 'straight_miles', round(s, 2), 'factor', f, 'miles', round(s * f, 2));
  elsif prov in ('osrm', 'valhalla') then
    return jsonb_build_object('ok', false, 'provider', prov, 'reason', 'Road distance comes from the district''s routing worker, and no routing worker is connected to this district yet. A person can still measure the distance and record how.');
  elsif prov = 'google' then
    return jsonb_build_object('ok', false, 'provider', prov, 'reason', 'Google as a distance provider is not built. A person can still measure the distance and record how.');
  end if;
  return jsonb_build_object('ok', false, 'provider', prov, 'reason', 'The distance provider in Settings is not one this system knows. Choose Built-in estimate.');
end $$;

-- ------------------------------------------------------------------ shapes
-- What is wrong with a shape, in words, or null.
create or replace function _tr_shape_problem(p jsonb) returns text language plpgsql immutable set search_path = public as $$
declare e jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'array' then return 'An area is a list of points, each a latitude and a longitude.'; end if;
  if jsonb_array_length(p) < 3 then return 'An area needs three or more points.'; end if;
  if jsonb_array_length(p) > 200 then return 'An area has at most 200 points.'; end if;
  for e in select * from jsonb_array_elements(p) loop
    if jsonb_typeof(e) <> 'array' or jsonb_array_length(e) <> 2 or jsonb_typeof(e -> 0) <> 'number' or jsonb_typeof(e -> 1) <> 'number' then
      return 'Each point is a latitude and a longitude, as two numbers.'; end if;
    if not ((e ->> 0)::numeric between -90 and 90 and (e ->> 1)::numeric between -180 and 180) then
      return 'A point is a latitude from -90 to 90 and a longitude from -180 to 180.'; end if;
  end loop;
  return null;
end $$;
create or replace function _tr_shape_clean(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_agg(jsonb_build_array(round((e ->> 0)::numeric, 6), round((e ->> 1)::numeric, 6)) order by ord) from jsonb_array_elements(p) with ordinality t(e, ord)
$$;
-- Is the point inside the shape as drawn? Counts the edges a line east of the point crosses.
create or replace function _tr_in_shape(p_shape jsonb, p_lat numeric, p_lng numeric) returns boolean language sql immutable set search_path = public as $$
  with c as (select (e ->> 0)::numeric as lat, (e ->> 1)::numeric as lng, ord, count(*) over () as n from jsonb_array_elements(p_shape) with ordinality t(e, ord))
  select coalesce(sum(case when (a.lat > p_lat) <> (b.lat > p_lat) and p_lng < (b.lng - a.lng) * (p_lat - a.lat) / nullif(b.lat - a.lat, 0) + a.lng then 1 else 0 end) % 2 = 1, false)
    from c a join c b on b.ord = case when a.ord = a.n then 1 else a.ord + 1 end
   where p_lat is not null and p_lng is not null
$$;
-- Why an area carries no confirmation today, in words, or null when it does.
create or replace function _tr_area_problem(p_area uuid) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select case
      when not x.active then format('%s is out of use.', x.name)
      when p.state <> 'Confirmed' then format('The policy that names %s, "%s", has not been confirmed by a second person.', x.name, p.title)
      when p.adopted_on > _tr_today() then format('The adoption date of "%s", %s, has not come.', p.title, to_char(p.adopted_on, 'FMMonth FMDD, YYYY'))
      when p.ended_on is not null and p.ended_on < _tr_today() then format('"%s" ended on %s.', p.title, to_char(p.ended_on, 'FMMonth FMDD, YYYY'))
      else '' end
    from tr_hazard_areas x join tr_hazard_policies p on p.id = x.policy where x.id = p_area), 'That area is not one of this district''s.') as t
$$;
create or replace function _tr_fmt_miles(p numeric) returns text language sql immutable set search_path = public as $$ select to_char(p, 'FM990.00') $$;
create or replace function _tr_fmt_day(p timestamptz) returns text language sql stable set search_path = public as $$
  select to_char(p at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'), 'FMMonth FMDD, YYYY')
$$;

-- ------------------------------------------------------------------ the board's policy
-- What a second person confirmed is the policy and its areas as they stood. Any later change to either is the changer's
-- own work, so a confirmed policy goes back to wait for a second person, and the changer is not that person.
create or replace function _tr_policy_reopen(p_policy uuid) returns void language sql security definer set search_path = public as $$
  update tr_hazard_policies set state = 'Pause and confirm', confirmed_by = null, confirmed_at = null, recorded_by = current_person_id(), recorded_at = now()
   where id = p_policy and state = 'Confirmed'
$$;
create or replace function tr_save_hazard_policy(p_id uuid, p_title text, p_adopted_on date, p_kept_at text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); id_ uuid; was tr_hazard_policies; t text := trim(coalesce(p_title, '')); k text := trim(coalesce(p_kept_at, ''));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(t) < 5 then return refuse('transportation.eligibility.record', 'Give the policy its title, as the board adopted it.'); end if;
  if p_adopted_on is null then return refuse('transportation.eligibility.record', 'Give the date the board adopted the policy.'); end if;
  if length(k) < 5 then return refuse('transportation.eligibility.record', 'Say where the adopted document is kept: the meeting and agenda item, or the policy code.'); end if;
  if exists (select 1 from tr_hazard_policies where lower(title) = lower(t) and id is distinct from p_id) then return refuse('transportation.eligibility.record', 'Another policy has that title.'); end if;
  if p_id is null then
    insert into tr_hazard_policies (title, adopted_on, kept_at, recorded_by) values (t, p_adopted_on, k, current_person_id()) returning id into id_;
    return a || jsonb_build_object('id', id_, 'state', 'Pause and confirm');
  end if;
  select * into was from tr_hazard_policies where id = p_id for update;
  if not found then return refuse('transportation.eligibility.record', 'No such policy.'); end if;
  if was.title = t and was.adopted_on = p_adopted_on and was.kept_at = k then return a || jsonb_build_object('id', p_id, 'state', was.state); end if;
  -- A changed policy is the changer's own work: it waits for a second person again.
  update tr_hazard_policies set title = t, adopted_on = p_adopted_on, kept_at = k, state = 'Pause and confirm', confirmed_by = null, confirmed_at = null,
         recorded_by = current_person_id(), recorded_at = now() where id = p_id;
  return a || jsonb_build_object('id', p_id, 'state', 'Pause and confirm');
end $$;

create or replace function tr_confirm_hazard_policy(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.confirm', 'transportation'); p tr_hazard_policies;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from tr_hazard_policies where id = p_id for update;
  if not found or p.state <> 'Pause and confirm' then return refuse('transportation.eligibility.confirm', 'Nothing is waiting to be confirmed on that policy.'); end if;
  a := authorize('transportation.eligibility.confirm', 'transportation', null, array[p.recorded_by]);   -- no one confirms what they recorded
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p.adopted_on > _tr_today() then
    return refuse('transportation.eligibility.confirm', format('The adoption date, %s, has not come. A policy is confirmed once the board has adopted it.', to_char(p.adopted_on, 'FMMonth FMDD, YYYY'))); end if;
  update tr_hazard_policies set state = 'Confirmed', confirmed_by = current_person_id(), confirmed_at = now() where id = p_id;
  return a || jsonb_build_object('id', p_id, 'state', 'Confirmed');
end $$;

create or replace function tr_end_hazard_policy(p_id uuid, p_ended_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); p tr_hazard_policies;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from tr_hazard_policies where id = p_id for update;
  if not found then return refuse('transportation.eligibility.record', 'No such policy.'); end if;
  if p_ended_on is not null and p_ended_on < p.adopted_on then return refuse('transportation.eligibility.record', 'A policy does not end before the board adopted it.'); end if;
  if p_ended_on is not null and p_ended_on > _tr_today() + 366 then return refuse('transportation.eligibility.record', 'An end date is within the coming year. Check the date.'); end if;
  update tr_hazard_policies set ended_on = p_ended_on where id = p_id;
  -- Ending a policy takes something away, so one person may. Taking the end date off puts its areas back in force,
  -- so that is a change a second person confirms.
  if p_ended_on is null and p.ended_on is not null then perform _tr_policy_reopen(p_id); end if;
  return a || jsonb_build_object('id', p_id, 'ended_on', p_ended_on, 'state', (select state from tr_hazard_policies where id = p_id));
end $$;

-- ------------------------------------------------------------------ areas
create or replace function tr_save_hazard_area(p_id uuid, p_policy uuid, p_name text, p_kind text, p_conditions text, p_shape jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); id_ uuid; n text := trim(coalesce(p_name, '')); c text := trim(coalesce(p_conditions, '')); bad text;
        was tr_hazard_areas; sh jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_hazard_policies where id = p_policy) then return refuse('transportation.eligibility.record', 'Choose the board policy that names this area. Record the policy first if it is not here.'); end if;
  if length(n) < 3 then return refuse('transportation.eligibility.record', 'Give the area the name the policy gives it.'); end if;
  if p_kind is null or p_kind not in ('Hazardous traffic conditions', 'High risk of violence') then
    return refuse('transportation.eligibility.record', 'Say which kind it is: Hazardous traffic conditions or High risk of violence.'); end if;
  if length(c) < 5 then return refuse('transportation.eligibility.record', 'Say what the board said makes this area hazardous, in the policy''s words.'); end if;
  bad := _tr_shape_problem(p_shape);
  if bad is not null then return refuse('transportation.eligibility.record', bad); end if;
  if exists (select 1 from tr_hazard_areas where active and lower(name) = lower(n) and id is distinct from p_id) then return refuse('transportation.eligibility.record', 'Another area in use has that name.'); end if;
  sh := _tr_shape_clean(p_shape);
  if p_id is null then
    insert into tr_hazard_areas (policy, name, kind, conditions, shape, created_by) values (p_policy, n, p_kind, c, sh, current_person_id()) returning id into id_;
  else
    select * into was from tr_hazard_areas where id = p_id for update;
    if not found then return refuse('transportation.eligibility.record', 'No such area.'); end if;
    id_ := p_id;
    if was.policy = p_policy and was.name = n and was.kind = p_kind and was.conditions = c and was.shape = sh then return a || jsonb_build_object('id', id_, 'changed', false); end if;
    update tr_hazard_areas set policy = p_policy, name = n, kind = p_kind, conditions = c, shape = sh, updated_by = current_person_id(), updated_at = now() where id = p_id;
    if was.policy <> p_policy then perform _tr_policy_reopen(was.policy); end if;
  end if;
  -- A new, redrawn or moved area is not what the second person confirmed.
  perform _tr_policy_reopen(p_policy);
  return a || jsonb_build_object('id', id_, 'changed', true, 'policy_state', (select state from tr_hazard_policies where id = p_policy));
end $$;

create or replace function tr_retire_hazard_area(p_id uuid, p_active boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); x tr_hazard_areas;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from tr_hazard_areas where id = p_id for update;
  if not found then return refuse('transportation.eligibility.record', 'No such area.'); end if;
  if coalesce(p_active, false) and not x.active and exists (select 1 from tr_hazard_areas where active and lower(name) = lower(x.name) and id <> p_id) then
    return refuse('transportation.eligibility.record', 'Another area in use has that name. Rename one of them first.'); end if;
  update tr_hazard_areas set active = coalesce(p_active, false), updated_by = current_person_id(), updated_at = now() where id = p_id;
  return a || jsonb_build_object('id', p_id, 'active', coalesce(p_active, false));
end $$;

-- Where on a campus Transportation measures to. Both numbers empty takes the landmark off, and the campus's own record is used again.
create or replace function tr_set_campus_point(p_campus uuid, p_lat numeric, p_lng numeric, p_landmark text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.route.manage', 'That is not one of this district''s campuses.'); end if;
  if not _tr_point_ok(p_lat, p_lng) then return refuse('transportation.route.manage', 'A point is a latitude from -90 to 90 and a longitude from -180 to 180, both or neither.'); end if;
  -- Where a campus is measured to changes every estimate for its riders, so each change is written down with the point.
  -- A campus's place is not restricted.
  if p_lat is null then
    delete from tr_campus_points where campus = p_campus;
    perform write_audit('transportation.campus_point.set', 'Allowed', format('campus=%s; landmark taken off', coalesce(_tr_campus_name(p_campus), p_campus::text)));
    return a || jsonb_build_object('campus', p_campus, 'set', false);
  end if;
  if length(trim(coalesce(p_landmark, ''))) < 3 then
    return refuse('transportation.route.manage', 'Name the landmark the point stands for, for example the flagpole at the front door, so every distance is measured to the same place.'); end if;
  update tr_campus_points set lat = p_lat, lng = p_lng, landmark = trim(p_landmark), set_by = current_person_id(), set_at = now(), sample = false where campus = p_campus returning id into id_;
  if id_ is null then
    insert into tr_campus_points (campus, lat, lng, landmark, set_by) values (p_campus, p_lat, p_lng, trim(p_landmark), current_person_id()) returning id into id_;
  end if;
  perform write_audit('transportation.campus_point.set', 'Allowed', format('campus=%s; landmark=%s; point=%s, %s', coalesce(_tr_campus_name(p_campus), p_campus::text), trim(p_landmark), p_lat, p_lng));
  return a || jsonb_build_object('campus', p_campus, 'set', true);
end $$;

create or replace function tr_hazards() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_write', _tr_can('transportation.eligibility.record'), 'can_confirm', _tr_can('transportation.eligibility.confirm'),
    'can_route', _tr_can('transportation.route.manage'),
    'sample', exists (select 1 from tr_hazard_policies where sample),
    -- Where each campus is measured to, and where that point came from. A campus's place is not restricted.
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', _tr_campus_name(u.location), 'lat', cp.lat, 'lng', cp.lng, 'landmark', cp.landmark, 'source', cp.source,
                       'set_by', _tr_person(tp.set_by), 'set_at', tp.set_at)
                     order by _tr_campus_name(u.location)), '[]')
                   from org_units u cross join lateral _tr_campus_point(u.location) cp left join tr_campus_points tp on tp.campus = u.location
                  where u.kind = 'campus' and u.location is not null),
    'kinds', jsonb_build_array('Hazardous traffic conditions', 'High risk of violence'),
    'policies', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'title', p.title, 'adopted_on', p.adopted_on, 'kept_at', p.kept_at, 'ended_on', p.ended_on, 'state', p.state,
                     'recorded_by', _tr_person(p.recorded_by), 'recorded_at', p.recorded_at, 'confirmed_by', _tr_person(p.confirmed_by), 'confirmed_at', p.confirmed_at,
                     'mine', p.recorded_by is not distinct from current_person_id(),
                     'areas', (select count(*) from tr_hazard_areas x where x.policy = p.id and x.active)) order by p.adopted_on desc, p.title), '[]') from tr_hazard_policies p),
    'areas', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'policy', x.policy, 'policy_title', p.title, 'name', x.name, 'kind', x.kind, 'conditions', x.conditions, 'shape', x.shape,
                     'active', x.active, 'counts', _tr_area_problem(x.id) = '', 'why_not', nullif(_tr_area_problem(x.id), ''),
                     'riders', (select count(*) from tr_eligibility e where e.hazard_area = x.id and e.current)) order by x.active desc, x.name), '[]')
                from tr_hazard_areas x join tr_hazard_policies p on p.id = x.policy),
    -- Riders confirmed in the category whose area carries no confirmation today, or who were confirmed before areas were chosen.
    'to_review', (select count(*) from tr_eligibility e where e.current and e.category = 'Hazardous area' and e.state = 'Confirmed'
                     and (e.hazard_area is null or _tr_area_problem(e.hazard_area) <> '')),
    'rules', (select coalesce(jsonb_agg(_tr_rule(c) || jsonb_build_object('code', c) order by o), '[]')
                from unnest(array['fund.hazard', 'fund.hazard_board', 'hazard.policy', 'guide.hazard_effective', 'hazard.limit']) with ordinality t(c, o) where _tr_rule(c) is not null))
   where _tr_can('transportation.view')
$$;

-- ------------------------------------------------------------------ recording and confirming, with the area and the estimate
drop function tr_record_eligibility(uuid, text, numeric, text, text);
create or replace function tr_record_eligibility(p_rider uuid, p_category text, p_distance numeric default null, p_measured_how text default null, p_note text default null, p_area uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.record', 'transportation'); id_ uuid; how text := coalesce(nullif(trim(p_measured_how), ''), 'Not measured');
        r tr_riders; cp record; d jsonb; dist numeric := p_distance; detail jsonb; ap text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return refuse('transportation.eligibility.record', 'No such rider.'); end if;
  if p_category in ('Special transportation in a plan', 'School of origin') then
    return refuse('transportation.eligibility.record', 'Plan-required transportation and school of origin are not recorded here yet. They come as restricted records in a later phase. Nothing about a student''s plan or housing is kept in this list.'); end if;
  if p_category is null or p_category not in ('Two or more miles', 'Hazardous area', 'District choice', 'Not eligible') then
    return refuse('transportation.eligibility.record', 'Choose a category: Two or more miles, Hazardous area, District choice or Not eligible.'); end if;
  if how = 'From a routing engine' then
    return refuse('transportation.eligibility.record', 'A routing engine''s answer is recorded by the district''s routing worker, not typed, and no routing worker is connected yet. Record a distance a person measured, or the built-in estimate.'); end if;
  if how not in ('Not measured', 'Measured on a map by a person', 'Driven and read from the odometer', 'Built-in estimate') then
    return refuse('transportation.eligibility.record', 'Say how the distance was measured: on a map by a person, driven and read from the odometer, or the built-in estimate.'); end if;
  if how = 'Built-in estimate' then
    if p_distance is not null then return refuse('transportation.eligibility.record', 'The built-in estimate is worked out from the points on the map, not typed. Leave the distance empty.'); end if;
    if r.home_lat is null then return refuse('transportation.eligibility.record', 'This rider has no home point, so there is nothing to estimate from. Enter the home point first.'); end if;
    select * into cp from _tr_campus_point(r.campus);
    if cp.lat is null then
      return refuse('transportation.eligibility.record', format('The campus, %s, has no point to measure to: no landmark is set and its own record has none. So there is nothing to estimate to.', coalesce(_tr_campus_name(r.campus), 'not named'))); end if;
    d := _tr_distance(r.home_lat, r.home_lng, cp.lat, cp.lng);
    if not (d ->> 'ok')::boolean then return refuse('transportation.eligibility.record', d ->> 'reason'); end if;
    dist := (d ->> 'miles')::numeric; detail := jsonb_build_object('provider', d -> 'provider', 'straight_miles', d -> 'straight_miles', 'factor', d -> 'factor');
  end if;
  if dist is not null and (dist < 0 or dist > 200) then return refuse('transportation.eligibility.record', 'The distance is in miles, from 0 to 200.'); end if;
  if p_distance is not null and p_distance <> round(p_distance, 2) then
    return refuse('transportation.eligibility.record', 'Give the distance to two decimal places at most. It is kept as typed, not rounded, so 1.996 does not become 2.'); end if;
  if (dist is null) <> (how = 'Not measured') then return refuse('transportation.eligibility.record', 'A distance comes with how it was measured, and the other way round.'); end if;
  if p_area is not null then
    if p_category <> 'Hazardous area' then return refuse('transportation.eligibility.record', 'An area goes with the Hazardous area category only.'); end if;
    if not exists (select 1 from tr_hazard_areas where id = p_area and active) then return refuse('transportation.eligibility.record', 'Choose one of the district''s hazardous areas in use.'); end if;
  end if;
  update tr_eligibility set current = false where rider = p_rider and current;
  insert into tr_eligibility (rider, category, distance_miles, measured_how, measure_detail, note, hazard_area, recorded_by)
    values (p_rider, p_category, round(dist, 2), how, detail, nullif(trim(p_note), ''), p_area, current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_, 'state', 'Pause and confirm', 'distance', round(dist, 2));
end $$;

create or replace function tr_confirm_eligibility(p_rider uuid, p_basis text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.eligibility.confirm', 'transportation'); e tr_eligibility; ap text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from tr_eligibility where rider = p_rider and current;
  if not found or e.state <> 'Pause and confirm' then return refuse('transportation.eligibility.confirm', 'Nothing is waiting to be confirmed for this rider.'); end if;
  a := authorize('transportation.eligibility.confirm', 'transportation', null, array[e.recorded_by]);   -- no one confirms what they recorded
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.category = 'Two or more miles' then
    if e.distance_miles is null then return refuse('transportation.eligibility.confirm', 'Record the distance and how it was measured first.'); end if;
    if e.measured_how = 'Built-in estimate' then
      return refuse('transportation.eligibility.confirm', 'The distance on record is an estimate. An estimate is never enough to confirm. Measure it and record how.'); end if;
    if e.distance_miles < 2 then
      return refuse('transportation.eligibility.confirm', format('The record shows %s miles. This category is for two or more miles along the shortest route on public roads (Educ. Code 48.151(b)(1), as read). Choose another category or correct the measurement.', e.distance_miles)); end if;
  elsif e.category = 'Hazardous area' then
    if e.hazard_area is null then
      return refuse('transportation.eligibility.confirm', 'Choose the area in the board''s hazardous-area policy this rests on, then confirm. A sentence is not enough: the area is one the district has drawn from the policy.'); end if;
    ap := _tr_area_problem(e.hazard_area);
    if ap <> '' then return refuse('transportation.eligibility.confirm', ap || ' An area carries a confirmation while it is in use and its policy is confirmed, adopted and not ended.'); end if;
    if e.measured_how = 'Built-in estimate' then
      return refuse('transportation.eligibility.confirm', 'The distance on record is an estimate. An estimate is never enough to confirm. Measure it and record how, or record the category with no distance.'); end if;
    if e.distance_miles >= 2 then
      return refuse('transportation.eligibility.confirm', format('The record shows %s miles. This category is for riders who live within two miles of their campus (Educ. Code 48.151(d), as read). Choose another category or correct the measurement.', e.distance_miles)); end if;
  elsif e.category = 'Not eligible' then
    -- The answer that leaves a student without a ride is not decided on an estimate either. A measured distance of two
    -- miles or more is not refused: the reason can be something other than distance, and the card asks a person to look.
    if e.measured_how = 'Built-in estimate' then
      return refuse('transportation.eligibility.confirm', 'The distance on record is an estimate. An estimate is never enough to confirm. Measure it and record how, or record the category with no distance.'); end if;
  end if;
  update tr_eligibility set state = 'Confirmed', confirmed_by = current_person_id(), confirmed_at = now(), basis = nullif(trim(p_basis), '') where id = e.id;
  return a || jsonb_build_object('id', e.id, 'state', 'Confirmed');
end $$;

-- ------------------------------------------------------------------ the check card
-- What the record shows beside what was read, for one rider. Each check is {name, text, ok, fix}: ok true passed,
-- false is a stop, null asks a person to look. The card decides nothing and never says where the home is.
create or replace function tr_eligibility_check(p_rider uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r tr_riders; e tr_eligibility; has_e boolean; cp record; d jsonb; est jsonb; note text; chk jsonb := '[]'::jsonb; ar tr_hazard_areas; ap text;
        std text := trim(coalesce(_setting('transportation_measuring_standard') #>> '{}', '')); who text; m text; em numeric; gap numeric;
begin
  if not _tr_can('transportation.eligibility.record') then return null; end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return null; end if;
  select * into e from tr_eligibility where rider = p_rider and current; has_e := found;
  select * into cp from _tr_campus_point(r.campus);

  if r.home_lat is null then
    chk := chk || jsonb_build_object('name', 'Home point', 'ok', null, 'text', 'No home point is on record for this rider, so nothing can be worked out from the map.', 'fix', 'Enter the home point on the rider''s row.');
  else
    chk := chk || jsonb_build_object('name', 'Home point', 'ok', true, 'text', format('A home point is on record (%s). It is not shown here.', lower(left(r.home_source, 1)) || substr(r.home_source, 2)));
  end if;
  if cp.lat is null then
    chk := chk || jsonb_build_object('name', 'Campus point', 'ok', null, 'text', format('%s has no point to measure to: no landmark is set and its own record has none.', coalesce(_tr_campus_name(r.campus), 'The campus')),
             'fix', 'Set the landmark Transportation measures to at this campus, on the Map screen.');
  elsif cp.source = 'Transportation' then
    chk := chk || jsonb_build_object('name', 'Campus point', 'ok', true, 'text', format('%s is measured to at the landmark Transportation set: %s.', coalesce(_tr_campus_name(r.campus), 'The campus'), cp.landmark));
  else
    chk := chk || jsonb_build_object('name', 'Campus point', 'ok', true, 'text', format('%s is measured to at the point on the campus''s own record. No landmark has been set for it.', coalesce(_tr_campus_name(r.campus), 'The campus')));
  end if;
  if r.home_lat is not null and cp.lat is not null then
    d := _tr_distance(r.home_lat, r.home_lng, cp.lat, cp.lng);
    if (d ->> 'ok')::boolean then est := d - 'ok'; else note := d ->> 'reason'; end if;
  else
    note := 'The built-in estimate needs the rider''s home point and the campus''s point.';
  end if;

  if not has_e then
    chk := chk || jsonb_build_object('name', 'Record', 'ok', null, 'text', 'Nothing is recorded for this rider yet.', 'fix', 'Record a category, and the distance with how it was measured.');
  else
    who := format('recorded by %s on %s', coalesce(_tr_person(e.recorded_by), 'a person no longer listed'), _tr_fmt_day(e.recorded_at));
    m := lower(left(e.measured_how, 1)) || substr(e.measured_how, 2);
    if e.category in ('Two or more miles', 'Hazardous area') then
      if e.distance_miles is null and e.category = 'Two or more miles' then
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', false, 'text', 'No distance is on record.', 'fix', 'Measure the distance and record how it was measured.');
      elsif e.distance_miles is null then
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', null, 'text', 'No distance is on record. This category is for riders who live within two miles of their campus.', 'fix', 'Measure the distance and record how, if the district keeps one for this category.');
      elsif e.measured_how = 'Built-in estimate' then
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', false, 'text', format('The record shows %s miles, a built-in estimate, %s. An estimate is never enough to decide.', _tr_fmt_miles(e.distance_miles), who),
                 'fix', 'Measure the distance and record how it was measured.');
      elsif e.category = 'Two or more miles' and e.distance_miles < 2 then
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', false, 'text', format('The record shows %s miles, %s, %s. This category is for two or more miles.', _tr_fmt_miles(e.distance_miles), m, who),
                 'fix', 'Correct the measurement or choose another category.');
      elsif e.category = 'Hazardous area' and e.distance_miles >= 2 then
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', false, 'text', format('The record shows %s miles, %s, %s. This category is for riders within two miles.', _tr_fmt_miles(e.distance_miles), m, who),
                 'fix', 'Correct the measurement or choose another category.');
      else
        chk := chk || jsonb_build_object('name', 'Distance', 'ok', true, 'text', format('The record shows %s miles, %s, %s.', _tr_fmt_miles(e.distance_miles), m, who));
      end if;
    elsif e.category = 'Not eligible' and e.measured_how = 'Built-in estimate' then
      chk := chk || jsonb_build_object('name', 'Distance', 'ok', false, 'text', format('The record shows %s miles, a built-in estimate, %s. An estimate is never enough to decide.', _tr_fmt_miles(e.distance_miles), who),
               'fix', 'Measure the distance and record how it was measured, or record the category with no distance.');
    elsif e.category = 'Not eligible' and e.distance_miles >= 2 then
      chk := chk || jsonb_build_object('name', 'Distance', 'ok', null, 'text', format('The record shows %s miles, %s, %s. That is two miles or more, so this answer rests on something other than distance.', _tr_fmt_miles(e.distance_miles), m, who),
               'fix', 'Say what it rests on when it is confirmed, or correct the category or the measurement.');
    elsif e.category = 'Not eligible' and e.distance_miles is not null then
      chk := chk || jsonb_build_object('name', 'Distance', 'ok', true, 'text', format('The record shows %s miles, %s, %s.', _tr_fmt_miles(e.distance_miles), m, who));
    else
      chk := chk || jsonb_build_object('name', 'Distance', 'skipped', true, 'text', 'This category does not rest on a distance.');
    end if;
    if est is not null and e.distance_miles is not null and e.measured_how <> 'Built-in estimate' then
      em := (est ->> 'miles')::numeric; gap := abs(em - e.distance_miles);
      if gap > 0.5 and gap > 0.25 * greatest(em, e.distance_miles) then
        chk := chk || jsonb_build_object('name', 'Record and estimate', 'ok', null,
                 'text', format('The record shows %s miles and the built-in estimate is %s. They are far apart. The estimate decides nothing.', _tr_fmt_miles(e.distance_miles), _tr_fmt_miles(em)),
                 'fix', 'Look again at the measurement, or at the home point and the campus point on the map.');
      else
        chk := chk || jsonb_build_object('name', 'Record and estimate', 'ok', true, 'text', format('The record (%s miles) and the built-in estimate (%s) are close.', _tr_fmt_miles(e.distance_miles), _tr_fmt_miles(em)));
      end if;
    end if;
    if e.category = 'Hazardous area' then
      if e.hazard_area is null then
        chk := chk || jsonb_build_object('name', 'Hazardous area', 'ok', false, 'text', 'No area is chosen.', 'fix', 'Record the category again with the area in the board''s policy this rests on.');
      else
        select * into ar from tr_hazard_areas where id = e.hazard_area;
        ap := _tr_area_problem(e.hazard_area);
        if ap = '' then
          chk := chk || (select jsonb_build_object('name', 'Hazardous area', 'ok', true, 'text', format('%s, named in "%s", which the board adopted on %s. Confirmed against the board''s record by %s.', ar.name, p.title,
                            to_char(p.adopted_on, 'FMMonth FMDD, YYYY'), coalesce(_tr_person(p.confirmed_by), 'a person no longer listed'))) from tr_hazard_policies p where p.id = ar.policy);
        else
          chk := chk || jsonb_build_object('name', 'Hazardous area', 'ok', false, 'text', ap, 'fix', 'A Manager or above confirms the policy against the board''s record, or another area is chosen.');
        end if;
        -- Only against a shape a second person has confirmed: otherwise one person could redraw an area and read here,
        -- step by step, where a home is, without the logged opening the reveal asks for.
        if r.home_lat is not null and ap = '' then
          if _tr_in_shape(ar.shape, r.home_lat, r.home_lng) then
            chk := chk || jsonb_build_object('name', 'Home point and the area', 'ok', true, 'text', 'The home point is inside the area as drawn.');
          else
            chk := chk || jsonb_build_object('name', 'Home point and the area', 'ok', null, 'text', 'The home point is outside the area as drawn. The category is about the walk to school, so a person decides.',
                     'fix', 'Look at the walk from the home to the campus against the policy, or correct the shape.');
          end if;
        end if;
        if ar.kind = 'High risk of violence' then
          chk := chk || jsonb_build_object('name', 'Law enforcement records', 'ok', null, 'text', 'A request for a high-risk area includes law enforcement records (19 TAC 61.1016, read through a summary).',
                   'fix', 'Confirm the records are with the policy the district sent.');
        end if;
      end if;
    end if;
  end if;

  if std = '' then
    chk := chk || jsonb_build_object('name', 'Measuring standard', 'ok', null, 'text', 'The district has not written down the landmarks it measures between. The agency asks that distance be measured consistently (handbook, read through a summary).',
             'fix', 'Write it in Settings, under Transportation.');
  else
    chk := chk || jsonb_build_object('name', 'Measuring standard', 'ok', true, 'text', 'The district measures: ' || std);
  end if;
  if has_e then
    if e.state = 'Confirmed' then
      chk := chk || jsonb_build_object('name', 'Confirmed by a second person', 'ok', true, 'text', format('Confirmed by %s on %s.', coalesce(_tr_person(e.confirmed_by), 'a person no longer listed'), _tr_fmt_day(e.confirmed_at)));
    else
      chk := chk || jsonb_build_object('name', 'Confirmed by a second person', 'ok', null, 'text', 'It waits for a Manager or above who did not record it.');
    end if;
  end if;

  return jsonb_build_object('allowed', true, 'rider', r.id, 'campus_name', _tr_campus_name(r.campus), 'has_home', r.home_lat is not null, 'campus_has_point', cp.lat is not null,
    'record', case when has_e then jsonb_build_object('category', e.category, 'state', e.state, 'distance', e.distance_miles, 'measured_how', e.measured_how, 'detail', e.measure_detail, 'note', e.note, 'basis', e.basis,
                'area', (select jsonb_build_object('id', x.id, 'name', x.name) from tr_hazard_areas x where x.id = e.hazard_area),
                'recorded_by', _tr_person(e.recorded_by), 'recorded_at', e.recorded_at, 'confirmed_by', _tr_person(e.confirmed_by), 'confirmed_at', e.confirmed_at) end,
    'estimate', est, 'estimate_note', note, 'checks', chk, 'standard', std,
    'areas', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'kind', x.kind, 'policy', p.title, 'counts', _tr_area_problem(x.id) = '', 'why_not', nullif(_tr_area_problem(x.id), '')) order by x.name), '[]')
                from tr_hazard_areas x join tr_hazard_policies p on p.id = x.policy where x.active),
    'categories', jsonb_build_array('Two or more miles', 'Hazardous area', 'District choice', 'Not eligible'),
    'measures', jsonb_build_array('Measured on a map by a person', 'Driven and read from the odometer', 'Built-in estimate'),
    'rules', (select coalesce(jsonb_agg(_tr_rule(c) || jsonb_build_object('code', c) order by o), '[]')
                from unnest(array['elig.two_miles', 'guide.distance', 'fund.hazard', 'fund.hazard_board', 'guide.hazard_effective']) with ordinality t(c, o) where _tr_rule(c) is not null),
    'can_record', true,
    'can_confirm', has_e and e.state = 'Pause and confirm' and _tr_can('transportation.eligibility.confirm') and e.recorded_by is distinct from current_person_id());
end $$;

revoke all on function _tr_policy_reopen(uuid), _tr_miles(numeric, numeric, numeric, numeric), _tr_campus_point(uuid), _tr_factor(), _tr_distance(numeric, numeric, numeric, numeric), _tr_shape_problem(jsonb), _tr_shape_clean(jsonb),
  _tr_in_shape(jsonb, numeric, numeric), _tr_area_problem(uuid), _tr_fmt_miles(numeric), _tr_fmt_day(timestamptz) from public, anon, authenticated;

select _hand_functions_to_app();
