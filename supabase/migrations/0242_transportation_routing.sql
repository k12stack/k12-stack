-- 0242 Transportation Stack, phase 5: the routing worker (docs/work-orders/2026-12-12-transportation.md,
-- docs/design/transportation.md).
--
-- The built-in planner (0241) estimates from straight lines. A district that wants road miles and drive times runs
-- a small program beside its own road data (routing-worker/). This migration is the receiving side: workers and
-- their one-time setup codes, routing jobs, the check on an answer, and the step where a person applies an answer
-- to a draft scenario.
--
-- What holds, by construction:
--   * A job is points and counts. It carries the campus point, each stop where riders board with how many, each
--     bus with its seats and its bell, a direction and two district settings. It carries no rider, no home, no
--     name of a stop, a campus, a run, a route or a person, and no id from the database: stops and buses are
--     numbered from one, and what the numbers stand for stays in columns beside the job.
--   * The worker reads jobs and answers them through two functions only the service role may call. It reads and
--     writes nothing else. A removed worker is refused and its secret is gone.
--   * An answer is untrusted. It is checked whole before it is kept: every stop once, on a bus the job listed that
--     seats its riders, with a sensible drive time for every leg. Only the checked numbers and the engine's name
--     are kept. Anything else the worker sends is dropped.
--   * An answer changes nothing by itself. A Specialist or above applies it, only to a draft, and only while the
--     scenario still matches what was asked. Applying writes a proposal like the planner's: a person reviews it,
--     drivers drive it, a Manager or above publishes it (0241).
--   * Stop times come from the bell, the worker's drive minutes and the district's minutes at a stop. Road data
--     does not know today's traffic, so they stay marked as worked out, not set by a person.
-- Not here: road distance from a rider's home (a home point never goes into a job); matrices; a worker picked per
-- campus; Google as a provider.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select 'transportation.worker.manage', 'Manager', null::int, 'Transportation Manager and above add or remove a routing worker', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'transportation.worker.manage');
update authority_rules set department = 'transportation' where action like 'transportation.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, 'transportation_stop_minutes', '1'::jsonb, 'A district choice. No law sets it.', 'Transportation', 'Minutes a bus spends at a stop',
       'When a routing worker''s drive times are turned into stop times, this many minutes are added at each stop for riders to board or leave. From 0 to 10. The built-in planner does not use it: its low speed already allows for stops.',
       'number', 'department:transportation', null::jsonb, 0::numeric, 10::numeric
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'transportation_stop_minutes');

-- ------------------------------------------------------------------ tables
create table tr_workers (
  id uuid primary key default gen_random_uuid(), name text not null, secret_hash text, version text, host_info text,
  engine text,                                                     -- what the worker says it runs, in its own words
  enrolled_at timestamptz, last_seen timestamptz, revoked_at timestamptz, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table tr_worker_enrollments (
  id uuid primary key default gen_random_uuid(), code_hash text not null unique, name text not null, expires_at timestamptz not null, used_at timestamptz,
  worker uuid references tr_workers(id) on delete set null, created_by uuid references people(id), created_at timestamptz not null default now()
);
-- No id is kept inside jsonb (a sandbox copy renumbers ids through foreign keys and uuid lists): the job and the
-- answer speak in numbers, and the four lists say what stop n and bus n are.
create table tr_routing_jobs (
  id uuid primary key default gen_random_uuid(), scenario uuid not null references tr_scenarios(id) on delete cascade,
  campus uuid not null references records(id), direction text not null check (direction in ('To school', 'From school')),
  state text not null default 'Waiting' check (state in ('Waiting', 'Taken', 'Answered', 'Applied', 'Failed', 'Cancelled')),
  runs uuid[] not null, seats int[] not null,                      -- bus n of the job is runs[n], and seats[n] is what it seats
  stops uuid[] not null, riders int[] not null,                    -- stop n of the job is stops[n], and riders[n] board there
  job jsonb not null,                                              -- what the worker reads: points and counts
  answer jsonb, problem text,                                      -- the checked answer, or why there is none
  worker uuid references tr_workers(id) on delete set null,
  requested_by uuid references people(id), requested_at timestamptz not null default clock_timestamp(),
  taken_at timestamptz, answered_at timestamptz, decided_by uuid references people(id), decided_at timestamptz
);
select _org_table(t) from unnest(array['tr_workers', 'tr_worker_enrollments', 'tr_routing_jobs']::regclass[]) t;
select _legal_hold_guard_on('tr_routing_jobs');
create unique index tr_routing_jobs_open on tr_routing_jobs (scenario, campus, direction) where state in ('Waiting', 'Taken', 'Answered');
create index on tr_routing_jobs (scenario, requested_at desc); create index on tr_routing_jobs (state, requested_at);
revoke select on tr_workers, tr_worker_enrollments, tr_routing_jobs from authenticated;
grant all on tr_workers, tr_worker_enrollments to service_role;
-- A sandbox copy mints its own codes and secrets, so a copied worker can never sign in (the 0102 pattern).
create trigger tr_worker_enrollments_fresh before insert on tr_worker_enrollments for each row execute function _clone_fresh_token('code_hash');
create trigger tr_workers_fresh before insert on tr_workers for each row execute function _clone_fresh_token('secret_hash');

-- What the worker measured for a run, and the stop order it measured it for. Shown as current only while the run
-- still makes those stops in that order.
alter table tr_scenario_runs add column road_miles numeric, add column road_minutes int, add column road_stops uuid[], add column road_at timestamptz;

-- ------------------------------------------------------------------ small readers of untrusted json
-- A whole number in a range, or null. The CASE keeps a string or a fraction from ever reaching the cast.
create or replace function _tr_json_int(x jsonb, p_low int, p_high int) returns int language sql immutable set search_path = public as $$
  select case when jsonb_typeof(x) = 'number' and (x #>> '{}') ~ '^\d{1,6}$' then case when (x #>> '{}')::int between p_low and p_high then (x #>> '{}')::int end end
$$;
create or replace function _tr_json_num(x jsonb, p_low numeric, p_high numeric) returns numeric language sql immutable set search_path = public as $$
  select case when jsonb_typeof(x) = 'number' then case when (x #>> '{}')::numeric between p_low and p_high then (x #>> '{}')::numeric end end
$$;

-- ------------------------------------------------------------------ the problem, as points and counts
-- One builder for the request and for the check before an answer is applied, so "still matches" means the same
-- thing both times. Buses are numbered biggest first, stops by name. Says why in `problem` when there is no job.
create or replace function _tr_routing_problem(p_scenario uuid, p_campus uuid, p_direction text,
  out runs uuid[], out seats int[], out stops uuid[], out riders int[], out job jsonb, out problem text)
language plpgsql stable security definer set search_path = public as $$
declare cp record; missing text; ns int; nr int; bells text[]; la numeric[]; lo numeric[];
begin
  select * into cp from _tr_campus_point(p_campus);
  if cp.lat is null then
    problem := format('Road routing needs the point Transportation measures to at %s. Set it on the Distance screen first.', _tr_campus_name(p_campus)); return; end if;
  select array_agg(g.id order by g.capacity desc nulls last, g.name, g.id), array_agg(g.capacity order by g.capacity desc nulls last, g.name, g.id),
         array_agg(g.bell order by g.capacity desc nulls last, g.name, g.id), count(*)::int, string_agg(g.name, ', ' order by g.name) filter (where g.capacity is null)
    into runs, seats, bells, nr, missing
    from (select sr.id, sr.name, v.capacity, to_char(case when p_direction = 'To school' then tt.morning_bell else tt.afternoon_bell end, 'HH24:MI') as bell
            from tr_scenario_runs sr left join tr_routes rt on rt.id = sr.route left join tr_vehicles v on v.id = rt.vehicle left join tr_tiers tt on tt.id = sr.tier
           where sr.scenario = p_scenario and sr.campus = p_campus and sr.direction = p_direction and sr.keep) g;
  if coalesce(nr, 0) = 0 then problem := 'This scenario keeps no run for that campus and direction.'; return; end if;
  if missing is not null then problem := format('Give every run a route with a bus first, or set it to close: %s.', missing); return; end if;
  select array_agg(t.id order by t.name, t.id), array_agg(c.boarding order by t.name, t.id), array_agg(t.lat order by t.name, t.id), array_agg(t.lng order by t.name, t.id)
    into stops, riders, la, lo
    from (select l.stop, count(*)::int as boarding from tr_scenario_riders l where l.scenario = p_scenario and l.scenario_run = any (runs) group by l.stop) c join tr_stops t on t.id = c.stop;
  ns := coalesce(cardinality(stops), 0);
  if ns = 0 then problem := 'No rider is on a run for that campus and direction in this scenario, so there is nothing to route.'; return; end if;
  select x.name into missing from tr_stops x where x.id = any (stops) and (x.lat is null or x.lng is null) order by x.name limit 1;
  if missing is not null then problem := format('%s has no point on the map, and routing does not guess one. Place the stop first.', missing); return; end if;
  if ns > 1000 then problem := format('One routing request takes up to 1,000 stops, and this has %s.', ns); return; end if;
  select x.name into missing from tr_stops x join unnest(stops, riders) u(id, boarding) on u.id = x.id where u.boarding > seats[1] order by x.name limit 1;
  if missing is not null then
    problem := format('More riders board at %s than the biggest bus on these runs seats (%s). Split the stop, or put a bigger bus on a route.', missing, seats[1]); return; end if;
  if (select sum(x) from unnest(riders) x) > (select sum(x) from unnest(seats) x) then
    problem := format('These runs seat %s between them and %s riders board. Add a run, or put bigger buses on these routes.', (select sum(x) from unnest(seats) x), (select sum(x) from unnest(riders) x)); return; end if;
  job := jsonb_build_object('campus', jsonb_build_object('lat', cp.lat, 'lng', cp.lng), 'direction', p_direction,
    'margin_minutes', _tr_setting_num('transportation_bell_margin_minutes', 0, 60, 10)::int, 'stop_minutes', _tr_setting_num('transportation_stop_minutes', 0, 10, 1),
    'stops', (select jsonb_agg(jsonb_build_object('n', o, 'lat', la[o], 'lng', lo[o], 'riders', riders[o]) order by o) from generate_series(1, ns) o),
    'vehicles', (select jsonb_agg(jsonb_build_object('n', o, 'seats', seats[o], 'bell', bells[o]) order by o) from generate_series(1, nr) o));
end $$;

-- ------------------------------------------------------------------ workers (Manager and above)
create or replace function tr_create_worker_enrollment(p_name text) returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare a jsonb := authorize('transportation.worker.manage', 'transportation'); code text := ''; alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int; b bytea;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_name), '') = '' then return refuse('transportation.worker.manage', 'Name the routing worker, for example "District server".'); end if;
  if (select count(*) from tr_worker_enrollments where used_at is null and expires_at > now()) >= 5 then
    return refuse('transportation.worker.manage', 'Five setup codes are already waiting. Use one or let them expire.'); end if;
  b := gen_random_bytes(12);
  for i in 0..11 loop code := code || substr(alphabet, (get_byte(b, i) % 32) + 1, 1); if i in (3, 7) then code := code || '-'; end if; end loop;
  insert into tr_worker_enrollments (code_hash, name, expires_at, created_by) values (encode(digest(code, 'sha256'), 'hex'), left(trim(p_name), 80), now() + interval '1 hour', current_person_id());
  return a || jsonb_build_object('code', code, 'expires_at', now() + interval '1 hour', 'note', 'Shown once. It works one time, for one hour.');
end $$;

-- Removes a worker. A job it had taken goes back to waiting for another worker.
create or replace function tr_revoke_worker(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.worker.manage', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update tr_workers set revoked_at = now(), secret_hash = null where id = p_id and revoked_at is null;
  if not found then return refuse('transportation.worker.manage', 'No such routing worker.'); end if;
  update tr_routing_jobs set state = 'Waiting', worker = null, taken_at = null where worker = p_id and state = 'Taken';
  return a;
end $$;

-- ------------------------------------------------------------------ asking (Specialist and above)
create or replace function tr_request_routing(p_scenario uuid, p_campus uuid, p_direction text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); s tr_scenarios; pr record; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from tr_scenarios where id = p_scenario for update;
  if not found then return refuse('transportation.scenario.manage', 'No such scenario.'); end if;
  if s.state <> 'Draft' then return refuse('transportation.scenario.manage', 'Road routing is asked for only in a draft. Put the scenario back to Draft, or start a new one.'); end if;
  if p_direction is null or p_direction not in ('To school', 'From school') then return refuse('transportation.scenario.manage', 'A run goes To school or From school.'); end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.scenario.manage', 'Choose the campus to route for.'); end if;
  if not exists (select 1 from tr_workers where revoked_at is null and secret_hash is not null) then
    return refuse('transportation.scenario.manage', 'No routing worker is connected to this district. A Transportation Manager adds one here. Until then, use the built-in planner, which estimates from straight lines.'); end if;
  if exists (select 1 from tr_routing_jobs where scenario = p_scenario and campus = p_campus and direction = p_direction and state in ('Waiting', 'Taken', 'Answered')) then
    return refuse('transportation.scenario.manage', 'A request for this campus and direction is already open. Apply it or cancel it first.'); end if;
  select * into pr from _tr_routing_problem(p_scenario, p_campus, p_direction);
  if pr.problem is not null then return refuse('transportation.scenario.manage', pr.problem); end if;
  insert into tr_routing_jobs (scenario, campus, direction, runs, seats, stops, riders, job, requested_by)
  values (p_scenario, p_campus, p_direction, pr.runs, pr.seats, pr.stops, pr.riders, pr.job, current_person_id()) returning id into id_;
  return a || jsonb_build_object('job', id_, 'stops', cardinality(pr.stops), 'riders', (select sum(x)::int from unnest(pr.riders) x), 'vehicles', cardinality(pr.runs))
           || case when exists (select 1 from tr_workers where revoked_at is null and last_seen > now() - interval '10 minutes') then '{}'::jsonb
                   else jsonb_build_object('note', 'The request waits: the routing worker has not been heard from in the last ten minutes.') end;
end $$;

create or replace function tr_cancel_routing(p_job uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); j tr_routing_jobs;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into j from tr_routing_jobs where id = p_job for update;
  if not found then return refuse('transportation.scenario.manage', 'No such routing request.'); end if;
  if j.state not in ('Waiting', 'Taken', 'Answered') then return refuse('transportation.scenario.manage', format('This request is already %s.', lower(j.state))); end if;
  update tr_routing_jobs set state = 'Cancelled', decided_by = current_person_id(), decided_at = now() where id = p_job;
  return a || jsonb_build_object('job', p_job);
end $$;

-- ------------------------------------------------------------------ the check on an answer
-- Null when the answer is whole. Otherwise the first thing wrong with it, in plain words. Reads only numbers.
create or replace function _tr_answer_problem(p_job uuid, p_answer jsonb) returns text language plpgsql stable security definer set search_path = public as $$
declare j tr_routing_jobs; r jsonb; x jsonb; nv int; ns int; seen_v int[] := '{}'; seen_s int[] := '{}'; vn int; sn int; load int; k int;
begin
  select * into j from tr_routing_jobs where id = p_job;
  if not found then return 'No such routing request.'; end if;
  nv := cardinality(j.runs); ns := cardinality(j.stops);
  if p_answer is null or jsonb_typeof(p_answer) is distinct from 'object' or jsonb_typeof(p_answer -> 'routes') is distinct from 'array' then return 'The answer is not a list of routes.'; end if;
  if jsonb_array_length(p_answer -> 'routes') > nv then return 'The answer has more routes than the job has buses.'; end if;
  for r in select value from jsonb_array_elements(p_answer -> 'routes') loop
    if jsonb_typeof(r) <> 'object' then return 'The answer is not a list of routes.'; end if;
    vn := _tr_json_int(r -> 'vehicle', 1, nv);
    if vn is null then return 'The answer names a bus the job did not list.'; end if;
    if vn = any (seen_v) then return format('The answer uses bus %s twice.', vn); end if;
    seen_v := seen_v || vn;
    if jsonb_typeof(r -> 'stops') is distinct from 'array' then return 'The answer names a stop the job did not list.'; end if;
    k := jsonb_array_length(r -> 'stops'); load := 0;
    continue when k = 0;
    for x in select value from jsonb_array_elements(r -> 'stops') loop
      sn := _tr_json_int(x, 1, ns);
      if sn is null then return 'The answer names a stop the job did not list.'; end if;
      if sn = any (seen_s) then return format('The answer visits stop %s twice.', sn); end if;
      seen_s := seen_s || sn; load := load + j.riders[sn];
    end loop;
    if load > j.seats[vn] then return format('The answer puts %s on bus %s, which seats %s.', _tr_count(load, 'rider', 'riders'), vn, j.seats[vn]); end if;
    if jsonb_typeof(r -> 'leg_minutes') is distinct from 'array' then return 'The answer needs a drive time for every leg of every route.'; end if;
    if jsonb_array_length(r -> 'leg_minutes') <> k then return 'The answer needs a drive time for every leg of every route.'; end if;
    if exists (select 1 from jsonb_array_elements(r -> 'leg_minutes') e where _tr_json_num(e.value, 0, 600) is null) then
      return 'A drive time in the answer is not a number of minutes from 0 to 600.'; end if;
    if jsonb_typeof(r -> 'leg_miles') is not null and jsonb_typeof(r -> 'leg_miles') <> 'null' then
      if jsonb_typeof(r -> 'leg_miles') <> 'array' then return 'When the answer gives miles, it gives them for every leg.'; end if;
      if jsonb_array_length(r -> 'leg_miles') <> k then return 'When the answer gives miles, it gives them for every leg.'; end if;
      if exists (select 1 from jsonb_array_elements(r -> 'leg_miles') e where _tr_json_num(e.value, 0, 500) is null) then
        return 'A distance in the answer is not a number of miles from 0 to 500.'; end if;
    end if;
  end loop;
  if cardinality(seen_s) <> ns then return format('%s left out of the answer.', _tr_count(ns - cardinality(seen_s), 'stop is', 'stops are')); end if;
  return null;
end $$;

-- ------------------------------------------------------------------ the worker's door (service role only)
-- The edge function has already matched the worker's id and secret. It passes the worker's own district.
create or replace function tr_worker_jobs(p_org uuid, p_worker uuid, p_version text default null, p_engine text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare got jsonb;
begin
  perform set_config('k12.org', p_org::text, true);
  update tr_workers set last_seen = now(), version = coalesce(left(nullif(trim(p_version), ''), 40), version), engine = coalesce(left(nullif(trim(p_engine), ''), 80), engine)
   where id = p_worker and org_id = p_org and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or removed routing worker.'); end if;
  with picked as (
    select w.id from tr_routing_jobs w
     where w.org_id = p_org and (w.state = 'Waiting' or (w.state = 'Taken' and w.taken_at < now() - interval '15 minutes'))
     order by w.requested_at limit 3 for update skip locked),
  took as (
    update tr_routing_jobs w set state = 'Taken', worker = p_worker, taken_at = now() from picked where w.id = picked.id returning w.id, w.job, w.requested_at)
  select coalesce(jsonb_agg(jsonb_build_object('id', took.id, 'job', took.job) order by took.requested_at), '[]') into got from took;
  return jsonb_build_object('jobs', got, 'poll_seconds', 30);
end $$;

create or replace function tr_worker_answer(p_org uuid, p_worker uuid, p_job uuid, p_answer jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare j tr_routing_jobs; prob text; kept jsonb;
begin
  perform set_config('k12.org', p_org::text, true);
  update tr_workers set last_seen = now() where id = p_worker and org_id = p_org and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or removed routing worker.'); end if;
  select * into j from tr_routing_jobs where id = p_job and org_id = p_org for update;
  if not found or j.state <> 'Taken' or j.worker is distinct from p_worker then return jsonb_build_object('error', 'That job is not this worker''s to answer.'); end if;
  if jsonb_typeof(p_answer) = 'object' and jsonb_typeof(p_answer -> 'error') = 'string' then
    prob := 'The routing worker could not solve it: ' || left(regexp_replace(p_answer ->> 'error', '[[:cntrl:]]+', ' ', 'g'), 200);
  else
    prob := _tr_answer_problem(p_job, p_answer);
  end if;
  if prob is not null then
    update tr_routing_jobs set state = 'Failed', problem = prob, answer = null, answered_at = now() where id = p_job;
    return jsonb_build_object('accepted', false, 'problem', prob);
  end if;
  -- keep the checked numbers and the engine's name, and nothing else that was sent
  select case when jsonb_typeof(p_answer -> 'engine') = 'string' then jsonb_build_object('engine', left(regexp_replace(p_answer ->> 'engine', '[[:cntrl:]]+', ' ', 'g'), 80)) else '{}'::jsonb end
         || jsonb_build_object('routes', coalesce(jsonb_agg(
              jsonb_build_object('vehicle', e.value -> 'vehicle', 'stops', e.value -> 'stops', 'leg_minutes', e.value -> 'leg_minutes')
              || case when jsonb_typeof(e.value -> 'leg_miles') = 'array' then jsonb_build_object('leg_miles', e.value -> 'leg_miles') else '{}'::jsonb end
              order by e.o) filter (where jsonb_array_length(e.value -> 'stops') > 0), '[]'))
    into kept from jsonb_array_elements(p_answer -> 'routes') with ordinality e(value, o);
  update tr_routing_jobs set state = 'Answered', answer = kept, problem = null, answered_at = now() where id = p_job;
  return jsonb_build_object('accepted', true);
end $$;

-- ------------------------------------------------------------------ applying an answer (Specialist and above)
-- Writes the answer into the draft as a proposal. Stops on these runs where no rider boards are dropped, as the
-- built-in planner does. Nothing in force moves: that takes a publish.
create or replace function tr_apply_routing(p_job uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.scenario.manage', 'transportation'); j tr_routing_jobs; s tr_scenarios; pr record; rt jsonb; rid uuid; h text;
  margin int; dwell numeric; bell time; t time; sn int[]; lm numeric[]; at_ time[]; k int; i int; q int; used int := 0; emptied int := 0; before_stops int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into j from tr_routing_jobs where id = p_job for update;
  if not found then return refuse('transportation.scenario.manage', 'No such routing request.'); end if;
  if j.state <> 'Answered' then return refuse('transportation.scenario.manage', format('Only an answered request is applied. This one is %s.', lower(j.state))); end if;
  select * into s from tr_scenarios where id = j.scenario for update;
  if s.state <> 'Draft' then return refuse('transportation.scenario.manage', 'A routing answer is applied only to a draft. Put the scenario back to Draft first.'); end if;
  select * into pr from _tr_routing_problem(j.scenario, j.campus, j.direction);
  if pr.problem is not null or pr.runs is distinct from j.runs or pr.seats is distinct from j.seats or pr.stops is distinct from j.stops or pr.riders is distinct from j.riders
     or pr.job is distinct from j.job then
    return refuse('transportation.scenario.manage', 'The scenario has changed since this was asked, so the answer no longer fits it. Cancel it and ask again.'); end if;
  margin := (j.job ->> 'margin_minutes')::int; dwell := (j.job ->> 'stop_minutes')::numeric;
  select count(distinct ss.stop)::int into before_stops from tr_scenario_stops ss where ss.scenario_run = any (j.runs);
  begin
    delete from tr_scenario_stops where scenario_run = any (j.runs);
    for i in 1 .. cardinality(j.runs) loop
      rid := j.runs[i];
      select e.value into rt from jsonb_array_elements(j.answer -> 'routes') e where (e.value ->> 'vehicle')::int = i;
      if not found then
        update tr_scenario_runs set proposed_by = 'Routing worker', times_estimated = false, changed_at = clock_timestamp(), road_miles = null, road_minutes = null, road_stops = null, road_at = null where id = rid;
        emptied := emptied + 1; continue;
      end if;
      select array_agg((e.value #>> '{}')::int order by e.o) into sn from jsonb_array_elements(rt -> 'stops') with ordinality e(value, o);
      select array_agg((e.value #>> '{}')::numeric order by e.o) into lm from jsonb_array_elements(rt -> 'leg_minutes') with ordinality e(value, o);
      k := cardinality(sn);
      bell := nullif(j.job #>> array['vehicles', (i - 1)::text, 'bell'], '')::time;
      at_ := array_fill(null::time, array[k]);
      if bell is not null then
        if j.direction = 'To school' then
          -- leg q is the drive from stop q to the next point; the bus is at the campus `margin` minutes before the bell
          t := bell - make_interval(mins => margin);
          for q in reverse k .. 1 loop
            t := t - make_interval(secs => ((lm[q] + dwell) * 60)::float8);
            at_[q] := date_trunc('minute', t);
          end loop;
        else
          -- leg q is the drive to stop q from the point before it; the bus leaves the campus `margin` minutes after the bell
          t := bell + make_interval(mins => margin);
          for q in 1 .. k loop
            t := t + make_interval(secs => (lm[q] * 60)::float8);
            at_[q] := date_trunc('minute', t + interval '59 seconds');
            t := t + make_interval(secs => (dwell * 60)::float8);
          end loop;
        end if;
      end if;
      insert into tr_scenario_stops (scenario_run, stop, seq, at) select rid, j.stops[u.x], u.o, at_[u.o] from unnest(sn) with ordinality u(x, o);
      update tr_scenario_riders l set scenario_run = rid
       where l.scenario = j.scenario and l.scenario_run = any (j.runs) and l.stop in (select j.stops[u.x] from unnest(sn) u(x));
      update tr_scenario_runs set proposed_by = 'Routing worker', times_estimated = bell is not null, changed_at = clock_timestamp(),
             road_miles = case when jsonb_typeof(rt -> 'leg_miles') = 'array' then (select round(sum((e.value #>> '{}')::numeric), 2) from jsonb_array_elements(rt -> 'leg_miles') e) end,
             road_minutes = (select round(sum(u.x))::int from unnest(lm) u(x)),
             road_stops = (select array_agg(j.stops[u.x] order by u.o) from unnest(sn) with ordinality u(x, o)), road_at = j.answered_at
       where id = rid;
      used := used + 1;
    end loop;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.scenario.manage', 'A legal hold covers a run of this scenario, so a routing answer cannot rewrite it.'); end if;
    raise;
  end;
  update tr_routing_jobs set state = 'Applied', decided_by = current_person_id(), decided_at = now() where id = p_job;
  return a || jsonb_build_object('scenario', j.scenario, 'runs_used', used, 'runs_left_empty', emptied, 'stops', cardinality(j.stops), 'riders', (select sum(x)::int from unnest(j.riders) x),
    'stops_dropped', greatest(before_stops - cardinality(j.stops), 0),
    'label', 'Proposed by the district''s routing worker from road data. Road data does not know today''s traffic. A person reviews the proposal, drivers drive it, and a Manager or above publishes it.');
end $$;

-- ------------------------------------------------------------------ the screen's read
-- Workers and waiting codes for the district, and for one scenario its requests and what was measured for its runs.
create or replace function tr_routing(p_scenario uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _tr_can('transportation.worker.manage'), 'can_ask', _tr_can('transportation.scenario.manage'),
    'workers', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'name', w.name, 'engine', w.engine, 'version', w.version, 'host', w.host_info, 'enrolled_at', w.enrolled_at,
                  'last_seen', w.last_seen, 'removed', w.revoked_at is not null, 'connected', w.revoked_at is null and coalesce(w.last_seen > now() - interval '10 minutes', false))
                  order by (w.revoked_at is not null), w.name, w.id), '[]') from tr_workers w),
    'codes_waiting', (select count(*)::int from tr_worker_enrollments e where e.used_at is null and e.expires_at > now()),
    'jobs', (select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'campus', j.campus, 'campus_name', _tr_campus_name(j.campus), 'direction', j.direction, 'state', j.state,
                  'requested_by', _tr_person(j.requested_by), 'requested_at', j.requested_at, 'taken_at', j.taken_at, 'answered_at', j.answered_at,
                  'decided_by', _tr_person(j.decided_by), 'decided_at', j.decided_at, 'problem', j.problem,
                  'stops', cardinality(j.stops), 'riders', (select sum(x)::int from unnest(j.riders) x), 'vehicles', cardinality(j.runs),
                  'worker_name', w.name, 'engine', case when j.answer is not null then coalesce(j.answer ->> 'engine', w.engine) end,
                  'runs_used', case when j.answer is not null then jsonb_array_length(j.answer -> 'routes') end,
                  'drive_minutes', (select round(sum((m.value #>> '{}')::numeric))::int from jsonb_array_elements(j.answer -> 'routes') e, jsonb_array_elements(e.value -> 'leg_minutes') m),
                  'road_miles', case when j.answer is not null and not exists (select 1 from jsonb_array_elements(j.answer -> 'routes') e where not e.value ? 'leg_miles') then
                                  (select round(sum((m.value #>> '{}')::numeric), 2) from jsonb_array_elements(j.answer -> 'routes') e, jsonb_array_elements(e.value -> 'leg_miles') m) end,
                  'stale', j.state = 'Answered' and (pr.problem is not null or pr.runs is distinct from j.runs or pr.seats is distinct from j.seats or pr.stops is distinct from j.stops
                                                     or pr.riders is distinct from j.riders or pr.job is distinct from j.job))
                order by j.requested_at desc), '[]')
               from tr_routing_jobs j left join tr_workers w on w.id = j.worker
               left join lateral (select * from _tr_routing_problem(j.scenario, j.campus, j.direction)) pr on j.state = 'Answered'
              where j.scenario = p_scenario),
    'road', (select coalesce(jsonb_agg(jsonb_build_object('run', sr.id, 'name', sr.name, 'miles', sr.road_miles, 'minutes', sr.road_minutes, 'measured_at', sr.road_at,
                  'fresh', sr.road_stops = (select coalesce(array_agg(ss.stop order by ss.seq), '{}') from tr_scenario_stops ss where ss.scenario_run = sr.id)) order by sr.name), '[]')
               from tr_scenario_runs sr where sr.scenario = p_scenario and sr.road_stops is not null),
    'note', 'A routing job holds points and counts: the campus point, each stop where riders board with how many, and each bus with its seats and its bell. It holds no name and no rider. An answer changes nothing until a person applies it to a draft.')
   where _tr_can('transportation.view')
$$;

revoke all on function _tr_json_int(jsonb, int, int), _tr_json_num(jsonb, numeric, numeric), _tr_routing_problem(uuid, uuid, text), _tr_answer_problem(uuid, jsonb) from public, anon, authenticated;
revoke all on function tr_worker_jobs(uuid, uuid, text, text), tr_worker_answer(uuid, uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function tr_worker_jobs(uuid, uuid, text, text), tr_worker_answer(uuid, uuid, uuid, jsonb) to service_role;

select _hand_functions_to_app();
