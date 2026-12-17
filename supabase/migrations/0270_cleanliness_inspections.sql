-- 0270 Cleanliness inspections for the Work Order Stack (docs/work-orders/2026-12-16-cleanliness-inspections.md).
--
-- The owner, 2026-12-16: "I want inspections in the maintenance module if they are not there. It needs to be grounded in
-- cleanliness levels and the supervisors and up can access the inspections. They cover the different locations that
-- should be checked and the levels of cleanliness to choose. I need to know how clean my schools are."
--
-- What was there: pass or fail checklists (0004), one of them a weekly custodial walkthrough in the demo, and an answer
-- built on its pass rate (0228). Nothing held a cleanliness level, the areas of a campus, or a rule on who may see it.
--
-- What this adds:
--   1. Five cleanliness levels, 1 the cleanest. They are the five appearance levels of APPA's custodial guidelines
--      (Operational Guidelines for Educational Facilities: Custodial; first set out in APPA's 1992 custodial staffing
--      guidelines), which the federal Planning Guide for Maintaining School Facilities (NCES 2003-347, chapter 5)
--      applies to schools. The meanings are written in K12 Stack's own words. A district may rename both.
--   2. The areas of a campus that get checked, each with the level the district expects there. The starting targets
--      follow the school guide: Level 2 for restrooms, food service, and early childhood and special education rooms,
--      Level 3 for the rest. The clinic at Level 2 is this build's own default.
--   3. A cleanliness inspection: one walk of one campus on one day, a level chosen for each area checked. An area at
--      the follow-up level or worse opens one custodial work order.
--   4. Who: Maintenance managers and above (a district's "Supervisor" role sits on the Manager base), and the chief
--      over the department. The superintendent reads, as everywhere (0224). Technicians and clerks do not.
--   5. The numbers: each campus's latest walk, the months before it, and each kind of area across the district.
--
-- Levels, meanings, areas, the follow-up level and the days between walks are settings (category Facilities), so a
-- new district and every demo sandbox start with them, and a district loads its own with the settings import.
-- Nothing here leaves the database: no AI call and no outside service.

-- ---------------------------------------------------------------- 1. The district's choices
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, x.k, x.v::jsonb, x.b, 'Facilities', x.l, x.d, x.t, 'department:facilities', null, x.lo, x.hi
  from organizations o, (values
  ('cleanliness_levels',
   '["Orderly spotlessness", "Ordinary tidiness", "Casual inattention", "Moderate dinginess", "Unkempt neglect"]',
   'The five appearance levels of APPA''s custodial guidelines (Operational Guidelines for Educational Facilities: Custodial), 1 the cleanest. There are always five, in this order. A district may rename them.',
   'Cleanliness levels, cleanest first',
   'The names an inspector chooses from. Keep five, one a line, from the cleanest to the worst.', 'list', null::numeric, null::numeric),
  ('cleanliness_level_meanings',
   '["Floors and base moldings shine. Surfaces are freshly cleaned, with no dust, marks or smudges. Restrooms are stocked and free of odor. Trash is empty.", "Floors are clean and bright, with at most a couple of days of dust or tracked dirt in corners and along walls. Surfaces are clean, though dust shows on a close look. Restrooms are stocked and free of odor. Trash is empty or close to it.", "Floors are swept or vacuumed but dull, with buildup in corners and along walls. Dust, marks and fingerprints are easy to find. Trash holds only the day''s waste.", "Floors are dull, dingy or stained, with dirt you can see. Surfaces are plainly dusty, dirty or smudged. Trash is old and the containers smell.", "Floors and carpets are dirty and worn, with heavy buildup. Surfaces carry dirt and marks that will be hard to remove. Trash overflows and smells."]',
   'K12 Stack''s own wording of what an inspector sees at each of the five levels (floors, surfaces, restrooms, trash), after APPA''s custodial guidelines. A district may rewrite them.',
   'What each cleanliness level looks like',
   'Shown beside the level names when an inspector chooses. One a line, in the same order as the levels.', 'list', null, null),
  ('cleanliness_areas',
   '{"Entrance and lobby": 3, "Hallways and stairs": 3, "Classrooms": 3, "Early childhood and special education rooms": 2, "Restrooms": 2, "Cafeteria and kitchen": 2, "Clinic": 2, "Gym and locker rooms": 3, "Library": 3, "Offices": 3}',
   'The Planning Guide for Maintaining School Facilities (NCES 2003-347, chapter 5) gives Level 2 as the top standard for most school cleaning, generally for restrooms, special education areas, kindergarten areas and food service areas, and Level 3 as the norm for most school facilities. The clinic at Level 2 is K12 Stack''s own starting point. A district sets its own areas and targets.',
   'Areas checked on a cleanliness inspection, and the level expected in each',
   'Each area an inspector rates, with the level the district expects there (1 the cleanest, 5 the worst).', 'object', null, null),
  ('cleanliness_followup_level', '4',
   'A district choice. The Planning Guide for Maintaining School Facilities (NCES 2003-347, chapter 5) calls Level 4 not normally acceptable in a school.',
   'Open custodial work when an area is rated at this level or worse',
   'One work order opens for the walk, listing each area at this level or worse. 0 turns it off.', 'number', 0, 5),
  ('cleanliness_inspection_days', '30',
   'A district choice. No standard sets how often a campus is inspected.',
   'Days between cleanliness inspections of a campus',
   'A campus not inspected within this many days shows as due.', 'number', 1, 365)
  ) x(k, v, b, l, d, t, lo, hi)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- Who may see and who may record. role_min is a role base: Manager is where a district's supervisors sit.
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('facilities.cleanliness.view',    'Manager', null::int, 'Maintenance supervisors and above read cleanliness inspections (owner, 2026-12-16)'),
  ('facilities.cleanliness.inspect', 'Manager', null::int, 'Maintenance supervisors and above record cleanliness inspections (owner, 2026-12-16)')
  ) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);

-- ---------------------------------------------------------------- 2. The records
-- One walk of one campus or building on one day.
create table cleanliness_inspections (
  id         uuid primary key default gen_random_uuid(),
  location   uuid not null references records(id),
  day        date not null,
  inspector  uuid references people(id),
  note       text,
  client_ref text,                                -- made on the device, so a retried submission is the same inspection
  follow_up  text references work_orders(id),
  trace      bigint references events(id),
  sample     boolean not null default false,      -- demo data
  created_at timestamptz not null default now()
);
select _org_table('cleanliness_inspections');
select _legal_hold_guard_on('cleanliness_inspections');
create index on cleanliness_inspections (location, day desc);
create unique index cleanliness_inspections_client_ref on cleanliness_inspections (inspector, client_ref) where client_ref is not null;

-- One area rated on that walk. The area's name and its target are kept as they stood that day, so a later change to
-- the district's list does not rewrite what an inspector recorded.
create table cleanliness_ratings (
  id         uuid primary key default gen_random_uuid(),
  inspection uuid not null references cleanliness_inspections(id) on delete cascade,
  area       text not null,
  place      text,                                -- where exactly, when an area is rated more than once ("Second floor, boys")
  level      int not null check (level between 1 and 5),
  target     int not null check (target between 1 and 5),
  note       text
);
select _org_table('cleanliness_ratings');
select _legal_hold_guard_on('cleanliness_ratings');
create index on cleanliness_ratings (inspection);

-- Read and written only through the functions below.
revoke all on cleanliness_inspections, cleanliness_ratings from anon, authenticated;

-- ---------------------------------------------------------------- 3. Helpers
create or replace function _cleanliness_today() returns date
language sql stable security definer set search_path = public as $$
  select (now() at time zone _tz())::date
$$;

-- The five levels as the district names them. Always five: a missing or blank name falls back to the standard one.
create or replace function _cleanliness_levels() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_agg(jsonb_build_object('level', s.n,
           'name', coalesce(nullif(btrim(case when jsonb_typeof(n.v) = 'array' then n.v ->> (s.n - 1) end), ''), s.name),
           'meaning', coalesce(nullif(btrim(case when jsonb_typeof(m.v) = 'array' then m.v ->> (s.n - 1) end), ''), '')) order by s.n)
    from (values (1, 'Orderly spotlessness'), (2, 'Ordinary tidiness'), (3, 'Casual inattention'),
                 (4, 'Moderate dinginess'), (5, 'Unkempt neglect')) s(n, name),
         (select _setting('cleanliness_levels') as v) n, (select _setting('cleanliness_level_meanings') as v) m
$$;

create or replace function _cleanliness_level_name(p_level int) returns text
language sql stable security definer set search_path = public as $$
  select l ->> 'name' from jsonb_array_elements(_cleanliness_levels()) l where (l ->> 'level')::int = p_level
$$;

-- The areas the district checks, each with its target level. A target that is not a number from 1 to 5 reads as 3.
create or replace function _cleanliness_areas() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('area', e.key, 'target',
           case when jsonb_typeof(e.value) = 'number' then greatest(1, least(5, round((e.value #>> '{}')::numeric)::int)) else 3 end)
           order by lower(e.key)), '[]'::jsonb)
    from (select _setting('cleanliness_areas') as v) s,
         jsonb_each(case when jsonb_typeof(s.v) = 'object' then s.v else '{}'::jsonb end) e
   where btrim(e.key) <> ''
$$;

-- May this person do this with cleanliness inspections? The approver list (authority_rules), in any department that
-- runs the Work Order Stack: a manager or above there, or the chief over it.
create or replace function _cleanliness_can(p_action text) returns boolean
language sql stable security definer set search_path = public as $$
  select current_person_id() is not null
     and exists (select 1 from unnest(app_departments('work_orders')) d(id)
                  where check_authority(current_person_id(), p_action, d.id) is null)
$$;

-- Reading: the same people, and the superintendent where nothing can be changed (0224).
create or replace function _cleanliness_reads() returns boolean
language sql stable security definer set search_path = public as $$
  select _cleanliness_can('facilities.cleanliness.view') or reads_all()
$$;

-- Good, watch or poor, from how many of the rated areas are at their target or better: 85% or more is good, 65% or
-- more is one to watch. A colour for the eye only; the figures beside it are what a person reads.
create or replace function _cleanliness_tone(p_met bigint, p_rated bigint) returns text
language sql immutable set search_path = public as $$
  select case when coalesce(p_rated, 0) = 0 then '' when p_met * 100 >= p_rated * 85 then 'ok' when p_met * 100 >= p_rated * 65 then 'warn' else 'bad' end
$$;

-- ---------------------------------------------------------------- 4. Record an inspection
-- p_ratings: [{"area": "Restrooms", "level": 3, "place": "Second floor, boys", "note": "..."}]. The area must be on
-- the district's list; the level is 1 to 5. An area may be rated more than once when each rating names its place.
create or replace function record_cleanliness_inspection(p_location text, p_ratings jsonb, p_day date default null,
  p_note text default null, p_client_ref text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare act constant text := 'facilities.cleanliness.inspect';
        me uuid := current_person_id(); loc records; d date := coalesce(p_day, _cleanliness_today());
        areas jsonb := _cleanliness_areas(); bad text; iid uuid; ev bigint; av numeric; n int; n_met int; worst int;
        thr int := coalesce(setting_num('cleanliness_followup_level'), 4)::int; low text; wo jsonb; ref text := nullif(btrim(p_client_ref), '');
begin
  if not _cleanliness_can(act) then
    return refuse(act, 'Cleanliness inspections are recorded by Maintenance supervisors and above.', p_location);
  end if;
  if ref is not null then
    select id into iid from cleanliness_inspections where inspector = me and client_ref = ref;
    if iid is not null then
      return jsonb_build_object('allowed', true, 'id', iid, 'repeat', true,
        'follow_up', (select follow_up from cleanliness_inspections where id = iid));
    end if;
  end if;
  select * into loc from records where kind = 'location' and (key = p_location or id::text = p_location);
  if not found then return refuse(act, 'Choose a campus or building from the list.', p_location); end if;
  if d > _cleanliness_today() then return refuse(act, 'An inspection can''t be dated in the future.', d::text); end if;
  if jsonb_typeof(p_ratings) is distinct from 'array' or jsonb_array_length(p_ratings) = 0 then
    return refuse(act, 'Rate at least one area.');
  end if;
  if jsonb_array_length(p_ratings) > 300 then return refuse(act, 'An inspection holds at most 300 ratings.'); end if;
  if exists (select 1 from jsonb_array_elements(p_ratings) e where jsonb_typeof(e) <> 'object') then
    return refuse(act, 'Each rating names an area and a level.');
  end if;
  select string_agg(distinct coalesce(nullif(e ->> 'area', ''), '(no area)'), ', ') into bad from jsonb_array_elements(p_ratings) e
   where not exists (select 1 from jsonb_array_elements(areas) x where x ->> 'area' = e ->> 'area');
  if bad is not null then return refuse(act, 'Not on the district''s list of areas: ' || bad || '.'); end if;
  if exists (select 1 from jsonb_array_elements(p_ratings) e where coalesce(e ->> 'level', '') !~ '^[1-5]$') then
    return refuse(act, 'Choose a level from 1 to 5 for every area you rate.');
  end if;
  select string_agg(x.what, ', ') into bad
    from (select (e ->> 'area') || coalesce(' (' || nullif(btrim(e ->> 'place'), '') || ')', '') as what
            from jsonb_array_elements(p_ratings) e
           group by e ->> 'area', nullif(btrim(e ->> 'place'), ''), lower(coalesce(btrim(e ->> 'place'), '')) having count(*) > 1) x;
  if bad is not null then return refuse(act, 'Rated more than once: ' || bad || '. Name the place to rate an area again.'); end if;

  insert into cleanliness_inspections (location, day, inspector, note, client_ref)
    values (loc.id, d, me, nullif(btrim(p_note), ''), ref) returning id into iid;
  insert into cleanliness_ratings (inspection, area, place, level, target, note)
  select iid, e ->> 'area', nullif(btrim(e ->> 'place'), ''), (e ->> 'level')::int,
         (select (x ->> 'target')::int from jsonb_array_elements(areas) x where x ->> 'area' = e ->> 'area'),
         nullif(btrim(e ->> 'note'), '')
    from jsonb_array_elements(p_ratings) e;
  select round(avg(level), 2), count(*), count(*) filter (where level <= target), max(level) into av, n, n_met, worst
    from cleanliness_ratings where inspection = iid;

  ev := _publish('facilities.cleanliness.inspected',
                 jsonb_build_object('inspection', iid, 'location', loc.id, 'day', d, 'average', av, 'rated', n, 'at_target', n_met, 'worst', worst), null);
  update cleanliness_inspections set trace = ev where id = iid;

  if thr between 1 and 5 and worst >= thr then
    select string_agg(format('%s%s: level %s, %s%s', r.area, coalesce(' (' || r.place || ')', ''), r.level,
                             _cleanliness_level_name(r.level), coalesce('. ' || r.note, '')), E'\n' order by r.level desc, r.area, r.place)
      into low from cleanliness_ratings r where r.inspection = iid and r.level >= thr;
    wo := _open_work_order('Cleanliness follow-up: ' || loc.name,
                           format('Rated at level %s or worse on the cleanliness inspection of %s:', thr, to_char(d, 'FMMonth FMDD, YYYY')) || E'\n' || low,
                           loc.id, null, case when worst >= 5 then 'High' else 'Medium' end, 'Inspection', 'Inspection', null,
                           'Inspection follow-up',
                           (select 'Custodial' from settings, jsonb_array_elements_text(value) c where key = 'wo_categories' and c = 'Custodial'),
                           null, 'cleanliness:' || iid, null, ev);
    update cleanliness_inspections set follow_up = wo ->> 'id' where id = iid;
  end if;
  perform write_audit(act, 'Allowed', format('%s, %s: %s areas, average %s', loc.name, d, n, av));
  return jsonb_build_object('allowed', true, 'id', iid, 'average', av, 'level_name', _cleanliness_level_name(round(av)::int),
                            'rated', n, 'at_target', n_met, 'follow_up', wo ->> 'id');
end $$;

-- ---------------------------------------------------------------- 5. How clean the schools are
-- Each campus's latest walk (lowest first), the months before it, and each kind of area across the latest walks.
-- A campus is a location with a zone, as on Campus health; any other building shows once it has been inspected.
create or replace function cleanliness_scorecard(p_months int default 6) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare today date := _cleanliness_today(); m int := greatest(2, least(coalesce(p_months, 6), 24));
        since date := (date_trunc('month', today::timestamp) - make_interval(months => m - 1))::date;
        gap int := greatest(1, coalesce(setting_num('cleanliness_inspection_days'), 30))::int;
        camp jsonb; trend jsonb; dtrend jsonb; area jsonb; dist jsonb;
begin
  if not _cleanliness_reads() then
    return jsonb_build_object('allowed', false, 'reason', 'Cleanliness inspections are open to Maintenance supervisors and above.');
  end if;

  with ins as (select i.id, i.location, i.day, i.follow_up,
                      round(avg(r.level), 2) as average, count(*) as rated, count(*) filter (where r.level <= r.target) as met,
                      row_number() over (partition by i.location order by i.day desc, i.created_at desc, i.id) as rn,
                      count(*) over (partition by i.location) as walks
                 from cleanliness_inspections i join cleanliness_ratings r on r.inspection = i.id group by i.id)
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', l.id, 'key', l.key, 'name', l.name, 'zone', l.data ->> 'zone', 'walks', coalesce(a.walks, 0),
           'last_id', a.id, 'last_day', a.day, 'average', a.average, 'level', round(a.average)::int,
           'level_name', _cleanliness_level_name(round(a.average)::int), 'rated', a.rated, 'met', a.met,
           'tone', _cleanliness_tone(a.met, a.rated), 'prior_average', b.average, 'prior_day', b.day, 'follow_up', a.follow_up,
           'worst', (select jsonb_build_object('area', r.area, 'place', r.place, 'level', r.level, 'target', r.target)
                       from cleanliness_ratings r where r.inspection = a.id order by r.level desc, r.level - r.target desc, r.area, r.place limit 1),
           'days_since', today - a.day, 'due', a.day is null or today - a.day > gap)
           order by a.average desc nulls last, l.name), '[]'::jsonb)
    into camp
    from records l left join ins a on a.location = l.id and a.rn = 1 left join ins b on b.location = l.id and b.rn = 2
   where l.kind = 'location' and (l.data ? 'zone' or a.id is not null);

  with cm as (select i.location, to_char(i.day, 'YYYY-MM') as month, round(avg(r.level), 2) as average, count(*) as rated,
                     count(*) filter (where r.level <= r.target) as met, count(distinct i.id) as walks
                from cleanliness_inspections i join cleanliness_ratings r on r.inspection = i.id
               where i.day >= since and i.day <= today group by 1, 2)
  select coalesce((select jsonb_agg(jsonb_build_object('location', location, 'month', month, 'average', average, 'rated', rated,
                                    'met', met, 'walks', walks) order by month, location) from cm), '[]'::jsonb),
         coalesce((select jsonb_agg(x.j order by x.month) from (
                     select month, jsonb_build_object('month', month, 'average', round(avg(average), 2), 'campuses', count(*)) as j
                       from cm group by month) x), '[]'::jsonb)
    into trend, dtrend;

  with last as (select distinct on (i.location) i.id, i.location from cleanliness_inspections i
                 order by i.location, i.day desc, i.created_at desc, i.id)
  select coalesce(jsonb_agg(jsonb_build_object('area', x.area, 'target', x.target, 'average', x.average, 'rated', x.rated,
           'met', x.met, 'campuses', x.campuses, 'tone', _cleanliness_tone(x.met, x.rated)) order by x.average - x.target desc, x.area), '[]'::jsonb)
    into area
    from (select r.area,
                 coalesce((select (s ->> 'target')::int from jsonb_array_elements(_cleanliness_areas()) s where s ->> 'area' = r.area), min(r.target)) as target,
                 round(avg(r.level), 2) as average, count(*) as rated, count(*) filter (where r.level <= r.target) as met,
                 count(distinct l.location) as campuses
            from last l join cleanliness_ratings r on r.inspection = l.id group by r.area) x;

  select jsonb_build_object('average', round(avg(c.average), 2), 'level', round(avg(c.average))::int,
           'level_name', _cleanliness_level_name(round(avg(c.average))::int),
           'campuses', count(*), 'walked', count(c.average), 'due', count(*) filter (where c.due),
           'rated', coalesce(sum(c.rated), 0), 'met', coalesce(sum(c.met), 0),
           'tone', _cleanliness_tone(coalesce(sum(c.met), 0)::bigint, coalesce(sum(c.rated), 0)::bigint))
    into dist
    from jsonb_to_recordset(camp) as c (average numeric, rated int, met int, due boolean);

  return jsonb_build_object('allowed', true, 'today', today, 'since', since,
    'months', (select jsonb_agg(to_char(g, 'YYYY-MM') order by g)
                 from generate_series(since::timestamp, date_trunc('month', today::timestamp), interval '1 month') g),
    'levels', _cleanliness_levels(), 'areas', _cleanliness_areas(), 'interval_days', gap,
    'followup_level', coalesce(setting_num('cleanliness_followup_level'), 4)::int,
    'can_inspect', _cleanliness_can('facilities.cleanliness.inspect'),
    'can_setup', setting_problem('cleanliness_areas') is null,
    'locations', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'key', r.key, 'name', r.name, 'campus', r.data ? 'zone')
                                            order by not (r.data ? 'zone'), r.name), '[]'::jsonb) from records r where r.kind = 'location'),
    'sample', exists (select 1 from cleanliness_inspections where sample),
    'district', dist, 'campuses', camp, 'trend', trend, 'district_trend', dtrend, 'by_area', area);
end $$;

-- The inspections behind a number: one campus, one month, one area or one inspection. Newest first, 200 at most.
create or replace function cleanliness_walks(p_location uuid default null, p_month text default null, p_area text default null,
  p_id uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when not _cleanliness_reads()
    then jsonb_build_object('allowed', false, 'reason', 'Cleanliness inspections are open to Maintenance supervisors and above.')
    else jsonb_build_object('allowed', true, 'walks', coalesce((
      select jsonb_agg(w.j order by w.day desc, w.created_at desc) from (
        select i.day, i.created_at, jsonb_build_object('id', i.id, 'location', i.location, 'campus', l.name, 'day', i.day,
                 'inspector', p.full_name, 'note', i.note, 'follow_up', i.follow_up,
                 'follow_up_status', (select w.status from work_orders w where w.id = i.follow_up), 'sample', i.sample,
                 'average', s.average, 'level_name', _cleanliness_level_name(round(s.average)::int), 'rated', s.rated, 'met', s.met,
                 'tone', _cleanliness_tone(s.met, s.rated),
                 'ratings', (select coalesce(jsonb_agg(jsonb_build_object('area', r.area, 'place', r.place, 'level', r.level,
                                      'target', r.target, 'note', r.note) order by r.area, r.place nulls first), '[]'::jsonb)
                               from cleanliness_ratings r where r.inspection = i.id and (p_area is null or r.area = p_area))) as j
          from cleanliness_inspections i join records l on l.id = i.location left join people p on p.id = i.inspector,
               lateral (select round(avg(r.level), 2) as average, count(*) as rated, count(*) filter (where r.level <= r.target) as met
                          from cleanliness_ratings r where r.inspection = i.id) s
         where (p_location is null or i.location = p_location)
           and (p_month is null or to_char(i.day, 'YYYY-MM') = p_month)
           and (p_area is null or exists (select 1 from cleanliness_ratings r where r.inspection = i.id and r.area = p_area))
           and (p_id is null or i.id = p_id)
         order by i.day desc, i.created_at desc limit 200) w), '[]'::jsonb)) end
$$;

-- ---------------------------------------------------------------- 6. To-dos and dashboard numbers
-- A campus due a walk waits on the people who may record one. A district that has never recorded a cleanliness
-- inspection is not using them yet, and gets no to-dos.
create or replace function facilities_cleanliness_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'cleanliness:' || l.id, 'Inspect ' || l.name || ' for cleanliness',
         case when a.day is null then 'No cleanliness inspection is recorded.'
              else 'Last inspected ' || to_char(a.day, 'FMMonth FMDD') || '. The district inspects every '
                   || greatest(1, coalesce(setting_num('cleanliness_inspection_days'), 30))::int || ' days.' end,
         (a.day + greatest(1, coalesce(setting_num('cleanliness_inspection_days'), 30))::int)::date, '#/work_orders/cleanliness'
    from records l left join lateral (select max(i.day) as day from cleanliness_inspections i where i.location = l.id) a on true
   where l.kind = 'location' and (l.data ? 'zone' or a.day is not null)
     and exists (select 1 from cleanliness_inspections)
     and (a.day is null or _cleanliness_today() - a.day > greatest(1, coalesce(setting_num('cleanliness_inspection_days'), 30))::int)
     and _cleanliness_can('facilities.cleanliness.inspect')
$$;
revoke all on function facilities_cleanliness_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'facilities.cleanliness', 'facilities', 'facilities_cleanliness_todo(jsonb)', 'Campuses due a cleanliness inspection');

-- Two numbers a person may add to their dashboard. Not starters: nobody's dashboard changes until they choose them.
create or replace function facilities_cleanliness_measures(p_args jsonb) returns table (key text, label text, value text, tone text, link text, starter boolean)
language sql stable security definer set search_path = public as $$
  with last as (select distinct on (i.location) i.id, i.location, i.day from cleanliness_inspections i
                 order by i.location, i.day desc, i.created_at desc, i.id),
       c as (select l.location, avg(r.level) as average, count(*) as rated, count(*) filter (where r.level <= r.target) as met
               from last l join cleanliness_ratings r on r.inspection = l.id group by l.location),
       d as (select round(avg(average), 1) as average, coalesce(sum(rated), 0)::bigint as rated, coalesce(sum(met), 0)::bigint as met from c)
  select m.key, m.label, m.value, m.tone, '#/work_orders/cleanliness', false
    from d, lateral (values
      ('cleanliness_level', 'Cleanliness level, campus average',
       case when d.average is null then 'No inspections' else trim_scale(d.average)::text || ' ' || _cleanliness_level_name(round(d.average)::int) end,
       _cleanliness_tone(d.met, d.rated)),
      ('cleanliness_target', 'Areas at their cleanliness target',
       case when d.rated = 0 then 'No inspections' else round(100.0 * d.met / d.rated) || '%' end, _cleanliness_tone(d.met, d.rated))
    ) m (key, label, value, tone)
   where _cleanliness_reads()
$$;
revoke all on function facilities_cleanliness_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'facilities.cleanliness', 'facilities', 'facilities_cleanliness_measures(jsonb)', 'Cleanliness');

-- ---------------------------------------------------------------- 7. The answer to "how clean are our campuses"
-- 0228 answered from the pass rate of custodial pass or fail walkthroughs. A person who may read cleanliness
-- inspections now hears the levels once a district has recorded any: the average of each campus's latest inspection,
-- the lowest campus, and how many are due. Everyone else who was offered the answer, and a district with no
-- cleanliness inspections yet, hears the 0228 answer unchanged.
alter function facilities_cleanliness_answer(jsonb) rename to _facilities_walkthrough_answer;

create or replace function facilities_cleanliness_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; s jsonb; d jsonb; low jsonb; rows jsonb; say text; n_due int;
begin
  if coalesce(op, '') <> 'answer' or not (_answer_staff() and app_staff('work_orders') and _cleanliness_reads())
     or not exists (select 1 from cleanliness_inspections) then
    return _facilities_walkthrough_answer(p_args);
  end if;
  s := cleanliness_scorecard(2);
  d := s -> 'district';
  n_due := (d ->> 'due')::int;
  select c into low from jsonb_array_elements(s -> 'campuses') c where c ->> 'average' is not null
   order by (c ->> 'average')::numeric desc, c ->> 'name' limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('label', c ->> 'name',
           'value', case when c ->> 'average' is null then 'Not inspected'
                         else 'Level ' || trim_scale((c ->> 'average')::numeric)::text || ', ' || (c ->> 'level_name') end,
           'detail', case when c ->> 'average' is null then 'No cleanliness inspection is recorded.'
                          else format('Inspected %s. %s of %s at target or better.', to_char((c ->> 'last_day')::date, 'FMMonth FMDD'),
                                      c ->> 'met', _n_words((c ->> 'rated')::bigint, 'area', 'areas'))
                               || coalesce(format(' Lowest: %s, level %s.', c #>> '{worst,area}', c #>> '{worst,level}'), '') end,
           'tone', coalesce(c ->> 'tone', ''))), '[]'::jsonb)
    into rows from jsonb_array_elements(s -> 'campuses') c;
  say := format('On their latest cleanliness inspections the campuses average level %s, %s. Level 1 is the cleanest and 5 the worst.',
                trim_scale((d ->> 'average')::numeric), d ->> 'level_name')
         || case when (d ->> 'walked')::int > 1 then format(' The lowest is %s at %s, %s.', low ->> 'name', trim_scale((low ->> 'average')::numeric), low ->> 'level_name') else '' end
         || case when n_due = 0 then '' when n_due = 1 then ' 1 building is due an inspection.' else format(' %s buildings are due an inspection.', n_due) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', (d ->> 'walked')::int, 'rows', rows,
    'link', '#/work_orders/cleanliness', 'say', say);
end $$;
revoke all on function facilities_cleanliness_answer(jsonb), _facilities_walkthrough_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'facilities.cleanliness', 'facilities', 'facilities_cleanliness_answer(jsonb)', 'How clean the campuses are');

revoke all on function _cleanliness_today(), _cleanliness_levels(), _cleanliness_level_name(int), _cleanliness_areas(),
  _cleanliness_can(text), _cleanliness_reads(), _cleanliness_tone(bigint, bigint) from public, anon, authenticated;

select _hand_functions_to_app();
