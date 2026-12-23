-- 0356: loading a real district's data (docs/work-orders/2026-12-23-load-a-district.md).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - a sheet over 5,000 rows was refused, and one of that size ran past the hosted time limit, so nothing was saved;
--   - one bad row in a sheet refused every other row, which nobody can live with in a file of 10,000 people;
--   - a district could load people and positions, and not who holds which position, what they are paid, their employment
--     contracts, its devices, its bus drivers or its riders. Those could only be typed one at a time;
--   - pay rates that did get in had to be approved one by one.
--
-- What is built:
--   1. A large file is sent in parts, waits, and is loaded in short pieces by the database itself, now or tonight. The person
--      can close the page. Good rows are kept; each row with a problem is listed with its reason, to fix and send again.
--   2. Every row still goes through the function its screen uses, as the person who sent the file. Nothing is loosened: the
--      same authority, limits and second-person rules, and the load stops if that person's access ends.
--   3. Six new sheets: employees already on staff, pay rates, employment contracts, devices, bus drivers and bus riders.
--   4. A second person can approve all the pay rates from one file at once. Their own rate is left for someone else.
-- A row is erased as soon as it is loaded. A row with a problem is kept for load_keep_days and then erased.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'load a district: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- 1. a large file, in parts ----------
alter table import_kinds add column in_pieces boolean not null default false;   -- safe to load row by row, and to send again
create table load_jobs (
  id uuid primary key default gen_random_uuid(),
  kind text not null references import_kinds(kind),
  filename text,
  total int not null check (total between 1 and 200000),
  status text not null default 'Receiving' check (status in ('Receiving', 'Waiting', 'Loading', 'Done', 'Stopped')),
  start_after timestamptz not null default now(),
  loaded int not null default 0, skipped int not null default 0, problems int not null default 0,
  stopped_why text,
  created_by uuid not null references people(id) on delete cascade deferrable,
  created_at timestamptz not null default now(), started_at timestamptz, finished_at timestamptz,
  running_in text                       -- the transaction loading it now; never seen from outside that transaction
);
create table load_rows (
  job uuid not null references load_jobs(id) on delete cascade,
  n int not null, data jsonb,
  state text not null default 'Waiting' check (state in ('Waiting', 'Problem')),
  message text,
  primary key (job, n)
);
select _org_table('load_jobs');
select _org_table('load_rows');
create index load_rows_waiting on load_rows (job, n) where state = 'Waiting';
create index load_jobs_open on load_jobs (org_id, start_after) where status in ('Receiving', 'Waiting', 'Loading');
revoke all on load_jobs, load_rows from anon, authenticated;   -- read through my_loads() and load_problems()

-- Who is signed in rests on this table while a file loads, so a change to it is seen at once (0353)
create trigger a_who_changed after insert or update or delete or truncate on load_jobs for each statement execute function _who_changed();
alter table load_jobs enable always trigger a_who_changed;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.key, x.value, 'District practice.', 'District', x.label, x.about, 'number', 'architect', x.lo, x.hi
  from organizations o, (values
    ('load_night_hour', '20'::jsonb, 'Load files at night from (hour)', 'When someone sends a large file and picks tonight, loading starts at this hour in the district''s time zone.', 17, 23),
    ('load_keep_days', '14'::jsonb, 'Keep rows with a problem (days)', 'A row that loads is erased from the waiting list at once. A row with a problem is kept this many days so it can be fixed and sent again, and is then erased.', 1, 60)) x(key, value, label, about, lo, hi)
on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.load_finished', 'core', 'A large file you sent has finished loading', false, '{inapp,email}',
   '{title}: {loaded} rows loaded, {problems} with a problem', '{next}', '/me')
on conflict (topic) do nothing;

-- One row: the same checks the Import screen makes, then the function its own screen uses. Null for the template's example row
create function _load_one(k import_kinds, r jsonb) returns text language plpgsql set search_path = public as $$
declare extra text; missing text;
begin
  if not exists (select 1 from jsonb_array_elements(k.columns) c
                  where coalesce(_cell(r, c ->> 'name'), '') <> coalesce(nullif(c ->> 'example', ''), '')) then return null; end if;
  select string_agg(x, ', ') into extra from jsonb_object_keys(r) x
    where not exists (select 1 from jsonb_array_elements(k.columns) c where c ->> 'name' = x);
  if extra is not null then raise exception 'Unknown columns: %', extra; end if;
  select string_agg(c ->> 'name', ', ') into missing from jsonb_array_elements(k.columns) c
    where (c ->> 'required')::boolean and _cell(r, c ->> 'name') is null;
  if missing is not null then raise exception 'Missing: %', missing; end if;
  return coalesce(_import_row(k.kind, r), 'Loaded');
end $$;

create function start_load(p_kind text, p_total int, p_filename text default null, p_tonight boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k import_kinds; tz text; at_ timestamptz := now(); h int; id_ uuid;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Only district staff can import.'); end if;
  if me is distinct from _signed_in_person() then
    return refuse('core.load.start', 'A large file loads after you have signed out of the architect''s account. Ask a System Architect to send it, or load it in parts of 5,000 rows on this screen.', p_kind); end if;
  select * into k from import_kinds where kind = p_kind;
  if not found then return refuse('core.load.start', 'Unknown import kind: ' || coalesce(p_kind, ''), p_kind); end if;
  if not k.in_pieces then return refuse('core.load.start', format('%s has to balance or be checked as a whole, so it loads as one file of up to 5,000 rows.', k.title), p_kind); end if;
  if coalesce(p_total, 0) not between 1 and 200000 then return refuse('core.load.start', 'Send between 1 and 200,000 rows in one file.', p_kind); end if;
  if p_total > 5000 and (select kind from organizations where id = current_org()) <> 'district' then
    return refuse('core.load.start', 'The demo loads files of up to 5,000 rows. A district''s own copy takes up to 200,000.', p_kind); end if;
  if (select count(*) from load_jobs where created_by = me and status in ('Receiving', 'Waiting', 'Loading')) >= 10 then
    return refuse('core.load.start', 'You have ten files waiting. Let some finish, or stop one.', p_kind); end if;
  if p_tonight then
    tz := coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago');
    h := coalesce((select (value #>> '{}')::int from settings where key = 'load_night_hour'), 20);
    at_ := greatest(now(), ((now() at time zone tz)::date + make_interval(hours => h)) at time zone tz);
  end if;
  insert into load_jobs (kind, filename, total, start_after, created_by) values (p_kind, left(p_filename, 200), p_total, at_, me) returning id into id_;
  perform write_audit('core.load.start', 'Allowed', format('%s: %s rows', p_kind, p_total));
  return jsonb_build_object('allowed', true, 'id', id_, 'part', 2000, 'starts', at_);
end $$;

-- A part can be sent twice (a dropped connection) and counts once
create function add_load_rows(p_id uuid, p_from int, p_rows jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare j load_jobs; have int;
begin
  select * into j from load_jobs where id = p_id and created_by = current_person_id() for update;
  if not found or j.status <> 'Receiving' then return jsonb_build_object('allowed', false, 'reason', 'This file is not being sent any more. Start again.'); end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 2000 or p_from < 1 or p_from + jsonb_array_length(p_rows) - 1 > j.total then
    return jsonb_build_object('allowed', false, 'reason', 'That part does not fit this file.'); end if;
  insert into load_rows (job, n, data) select p_id, p_from + (o - 1)::int, v from jsonb_array_elements(p_rows) with ordinality x(v, o)
    on conflict (job, n) do update set data = excluded.data;
  select count(*) into have from load_rows where job = p_id;
  if have = j.total then update load_jobs set status = 'Waiting' where id = p_id; end if;
  return jsonb_build_object('allowed', true, 'received', have, 'complete', have = j.total);
end $$;

create function stop_load(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare j load_jobs; me uuid := current_person_id();
begin
  select * into j from load_jobs where id = p_id and (created_by = me or current_level() = 6) for update;
  if not found then return refuse('core.load.stop', 'No such file.', p_id::text); end if;
  if j.status in ('Done', 'Stopped') then return refuse('core.load.stop', 'This file has already finished.', p_id::text); end if;
  delete from load_rows where job = p_id and state = 'Waiting';
  update load_jobs set status = 'Stopped', finished_at = now(), stopped_why = case when created_by = me then 'You stopped it.' else 'A System Architect stopped it.' end where id = p_id;
  perform write_audit('core.load.stop', 'Allowed', format('%s after %s rows', j.kind, j.loaded));
  return jsonb_build_object('allowed', true, 'loaded', j.loaded);
end $$;

-- The files I sent. A System Architect sees that others are loading, and not what is in them
create function my_loads() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'kind', j.kind, 'title', k.title, 'filename', case when j.created_by = current_person_id() then j.filename end,
      'mine', j.created_by = current_person_id(), 'by', p.full_name, 'total', j.total, 'loaded', j.loaded, 'skipped', j.skipped, 'problems', j.problems,
      'status', j.status, 'starts', j.start_after, 'why', j.stopped_why, 'created_at', j.created_at, 'finished_at', j.finished_at,
      'open', j.status in ('Receiving', 'Waiting', 'Loading')) order by j.created_at desc), '[]')
    from (select * from load_jobs where created_by = current_person_id() or current_level() = 6 order by created_at desc limit 30) j
    join import_kinds k on k.kind = j.kind join people p on p.id = j.created_by
$$;

create function load_problems(p_id uuid, p_from int default 0) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare j load_jobs;
begin
  select * into j from load_jobs where id = p_id and created_by = current_person_id();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Only the person who sent a file can see its rows.'); end if;
  return jsonb_build_object('allowed', true, 'kind', j.kind, 'title', (select title from import_kinds where kind = j.kind), 'problems', j.problems,
    'columns', (select columns from import_kinds where kind = j.kind),
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('row', n, 'message', message, 'data', data) order by n), '[]')
               from (select * from load_rows where job = p_id and state = 'Problem' and n > p_from order by n limit 2000) x));
end $$;

-- ---------- 2. the database loads it, as the person who sent it ----------
-- While a piece of a file is loading and nobody is signed in, the current person is whoever sent the file. The row that says
-- so is written and taken back inside one transaction, so no other connection can ever see it or use it.
create function _loading_for() returns uuid language sql stable security definer set search_path = public as $$
  select p.id from load_jobs j join people p on p.id = j.created_by and p.active
   where auth.uid() is null and j.running_in = pg_current_xact_id_if_assigned()::text and _access_state(p.id) is null
$$;
do $do$
begin
  perform pg_temp.swap('_signed_in_person()', E'order by (p.template_id is not null) desc limit 1))', E'order by (p.template_id is not null) desc limit 1),\n    _loading_for())');
end $do$;

-- About two seconds of work, so nobody else waits long for a row it is holding. True when there may be more to do
create function _load_piece(p_org uuid, p_seconds numeric default 2) returns boolean language plpgsql security definer set search_path = public as $$
declare j load_jobs; k import_kinds; r record; t0 timestamptz := clock_timestamp(); good int := 0; bad int := 0; skip int := 0; msg text; left_ boolean; same int; bid uuid;
begin
  perform set_config('k12.org', p_org::text, true), set_config('request.jwt.claims', '', true), set_config('request.jwt.claim.sub', '', true);
  select * into j from load_jobs where status in ('Waiting', 'Loading') and start_after <= now() order by start_after, created_at limit 1 for update skip locked;
  if j.id is null then return false; end if;
  select * into k from import_kinds where kind = j.kind;
  update load_jobs set status = 'Loading', started_at = coalesce(started_at, now()), running_in = pg_current_xact_id()::text where id = j.id;
  if _loading_for() is null then
    delete from load_rows where job = j.id and state = 'Waiting';
    update load_jobs set status = 'Stopped', finished_at = now(), running_in = null, stopped_why = 'The person who sent it no longer has access.' where id = j.id;
    return true;
  end if;
  perform set_config('k12.load', j.id::text, true);
  for r in select n, data from load_rows where job = j.id and state = 'Waiting' order by n limit 1000 loop
    exit when clock_timestamp() - t0 > make_interval(secs => p_seconds::double precision);
    begin
      msg := _load_one(k, r.data);
      if msg is null then skip := skip + 1; else good := good + 1; end if;
      delete from load_rows where job = j.id and n = r.n;
    exception when others then
      bad := bad + 1;
      update load_rows set state = 'Problem', message = left(sqlerrm, 500) where job = j.id and n = r.n;
    end;
  end loop;
  update load_jobs set loaded = loaded + good, problems = problems + bad, skipped = skipped + skip where id = j.id returning * into j;
  left_ := exists (select 1 from load_rows where job = j.id and state = 'Waiting');
  -- The first 200 rows all failed the same way: the file or the person's authority is wrong, so 40,000 more would too
  if left_ and j.loaded = 0 and j.problems >= 200 then
    select count(distinct message) into same from load_rows where job = j.id and state = 'Problem';
    if same = 1 then
      delete from load_rows where job = j.id and state = 'Waiting';
      update load_jobs set status = 'Stopped', stopped_why = 'Every row so far had the same problem: ' || (select message from load_rows where job = j.id and state = 'Problem' limit 1) where id = j.id returning * into j;
      left_ := false;
    end if;
  end if;
  if not left_ then
    update load_jobs set status = case when status = 'Stopped' then status else 'Done' end, finished_at = now() where id = j.id returning * into j;
    insert into import_batches (id, kind, filename, row_count, error_count, status, results, created_by)
      values (j.id, j.kind, j.filename, j.loaded + j.skipped + j.problems, j.problems, case when j.loaded > 0 then 'Committed' else 'Rejected' end,
              (select coalesce(jsonb_agg(jsonb_build_object('row', n, 'ok', false, 'message', message) order by n), '[]') from (select * from load_rows where job = j.id and state = 'Problem' order by n limit 200) x), j.created_by);
    perform write_audit('core.import.' || case when j.loaded > 0 then 'committed' else 'rejected' end, case when j.loaded > 0 then 'Allowed' else 'Denied' end,
                        format('%s: %s rows, %s errors', j.kind, j.loaded, j.problems));
    if j.loaded > 0 then perform _publish('core.import.committed', jsonb_build_object('kind', j.kind, 'rows', j.loaded, 'batch', j.id), null); end if;
    perform notify(j.created_by, 'core.load_finished', jsonb_build_object('title', k.title, 'loaded', j.loaded, 'problems', j.problems,
      'next', case when j.status = 'Stopped' then j.stopped_why
                   when j.problems > 0 then 'Open Bulk import, download the rows with a problem, fix them and send that file. The rows that loaded are not in it.'
                   else 'Nothing is left to do.' end), null);
  end if;
  update load_jobs set running_in = null where id = j.id;
  perform set_config('k12.load', '', true);
  return true;
end $$;

create function _forget_loads(p_org uuid) returns int language plpgsql security definer set search_path = public as $$
declare days int; n int;
begin
  perform set_config('k12.org', p_org::text, true);
  days := coalesce((select (value #>> '{}')::int from settings where key = 'load_keep_days'), 14);
  delete from load_rows r using load_jobs j where j.id = r.job and (j.finished_at < now() - make_interval(days => days) or (j.status = 'Receiving' and j.created_at < now() - interval '1 day'));
  get diagnostics n = row_count;
  update load_jobs set status = 'Stopped', finished_at = now(), stopped_why = 'The whole file never arrived. Send it again.' where status = 'Receiving' and created_at < now() - interval '1 day';
  return n;
end $$;

-- Each piece is its own transaction. The database starts this every minute; it works for up to 50 seconds
create procedure run_loads(p_seconds numeric default 50) language plpgsql as $$
declare orgs uuid[]; o uuid; t0 timestamptz := clock_timestamp(); more boolean := true;
begin
  if not pg_try_advisory_lock(35600) then return; end if;   -- the last run is still going
  select array_agg(id) into orgs from public.organizations where status = 'Active' and (expires_at is null or expires_at > now());
  while more and clock_timestamp() - t0 < make_interval(secs => p_seconds::double precision) loop
    more := false;
    foreach o in array coalesce(orgs, '{}') loop   -- a piece each, so one district's file never holds up another's
      if public._load_piece(o) then more := true; end if;
      commit;
    end loop;
  end loop;
  if extract(minute from now()) = 0 then
    foreach o in array coalesce(orgs, '{}') loop perform public._forget_loads(o); commit; end loop;
  end if;
  perform pg_advisory_unlock(35600);
end $$;
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then perform cron.schedule('run-loads', '* * * * *', 'call public.run_loads()'); end if;
end $do$;

-- ---------- 3. six sheets a district needs on the first day ----------
-- Someone already on staff. Hiring is a decision, with its clearance and registry checks first; this records a fact, says what
-- is missing, and sends no new hire notices
create function load_employee(p_employee_id text, p_hire_date date, p_position_code text default null, p_employment_type text default null, p_pay_type text default null, p_flsa text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; who people; e hr_employees; pos positions; et text := coalesce(nullif(trim(p_employment_type), ''), 'Full time'); pt text := coalesce(nullif(trim(p_pay_type), ''), 'Salaried');
        fl text := coalesce(nullif(trim(p_flsa), ''), case when pt = 'Hourly' then 'Nonexempt' else 'Exempt' end); note text;
begin
  select * into who from people where employee_id = trim(p_employee_id) and active and level < 6;
  a := authorize('people.employee.hire', 'human_resources', null, array_remove(array[who.id], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who.id is null then return refuse('people.employee.hire', format('There is no active person with employee id %s. Load Staff and accounts first.', p_employee_id), p_employee_id); end if;
  if p_hire_date is null or p_hire_date > _access_today() then return refuse('people.employee.hire', 'This sheet is for people already on staff. Use Hire for someone who has not started.', p_employee_id); end if;
  if et not in ('Full time', 'Part time', 'Substitute', 'Temporary') then return refuse('people.employee.hire', 'Employment type is Full time, Part time, Substitute or Temporary.', et); end if;
  if pt not in ('Salaried', 'Hourly') then return refuse('people.employee.hire', 'Pay type is Salaried or Hourly.', pt); end if;
  if fl not in ('Exempt', 'Nonexempt') then return refuse('people.employee.hire', 'Overtime status is Exempt or Nonexempt.', fl); end if;
  select * into e from hr_employees where person = who.id;
  if e.status = 'Terminated' then return refuse('people.employee.hire', format('%s left on %s. Rehire them on the Employees screen.', who.full_name, to_char(e.last_day, 'FMMon FMDD, YYYY')), p_employee_id); end if;
  if nullif(trim(p_position_code), '') is not null then
    select * into pos from positions where code = trim(p_position_code) for update;
    if not found then return refuse('people.employee.hire', format('No position %s. Load Positions first.', p_position_code), p_position_code); end if;
    if exists (select 1 from position_assignments x where x.position = pos.id and x.ends is null and x.person <> who.id) then
      return refuse('people.employee.hire', format('Position %s is already held by someone else.', pos.code), pos.code); end if;
    if pos.status not in ('Vacant', 'Filled') then return refuse('people.employee.hire', format('Position %s is %s.', pos.code, lower(pos.status)), pos.code); end if;
  end if;
  insert into hr_employees (person, hire_date, employment_type, pay_type, flsa, status, created_by) values (who.id, p_hire_date, et, pt, fl, 'Active', current_person_id())
    on conflict (person) do update set hire_date = excluded.hire_date, employment_type = excluded.employment_type, pay_type = excluded.pay_type, flsa = excluded.flsa;
  if pos.id is not null and not exists (select 1 from position_assignments x where x.position = pos.id and x.person = who.id and x.ends is null) then
    insert into position_assignments (position, person, starts, created_by) values (pos.id, who.id, p_hire_date, current_person_id());
    update positions set status = 'Filled' where id = pos.id;
  end if;
  if not exists (select 1 from background_checks b where b.person = who.id and b.result = 'Cleared') then note := ' No cleared fingerprint check is on file: load Clearances.'; end if;
  return a || jsonb_build_object('person', who.id, 'warning', note);
end $$;

alter table pay_rates add column file uuid;   -- the file it came in, so a second person can approve the file
create index pay_rates_file on pay_rates (file) where status = 'Pending';
create function _load_pay_rate(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where employee_id = _cell(r, 'employee_id') and active and level < 6); res jsonb; an numeric := _cell(r, 'annual_rate')::numeric; hr numeric := _cell(r, 'hourly_rate')::numeric;
        eff date := _cell(r, 'effective')::date;
begin
  if who is null then raise exception 'There is no active person with employee id %.', _cell(r, 'employee_id'); end if;
  if exists (select 1 from pay_rates where person = who and effective = eff and calendar = _hr_calendar(_cell(r, 'calendar_code'), _cell(r, 'school_year'), eff) and status in ('Pending', 'Approved')
              and annual_rate is not distinct from an and hourly_rate is not distinct from hr) and check_authority(current_person_id(), 'people.pay_rate.enter', 'human_resources') is null then
    return 'Already on file'; end if;
  res := _ok(enter_pay_rate(who, _cell(r, 'calendar_code'), eff, _cell(r, 'basis'), an, hr, coalesce(_cell(r, 'hours_per_day')::numeric, 8), _cell(r, 'position_code'), _cell(r, 'school_year')));
  update pay_rates set file = nullif(current_setting('k12.load', true), '')::uuid where id = (res ->> 'id')::uuid;
  return format('%s, waiting for a second person to approve it', _cell(r, 'employee_id'));
end $$;

create function _load_rider(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare st uuid := (select id from students where local_id = _cell(r, 'student_id')); rid uuid; run_ uuid; stop_ uuid; n int; d date := coalesce(_cell(r, 'starts_on')::date, _tr_today());
begin
  select id into rid from tr_riders where student = st;
  if st is null or rid is null then raise exception 'Student % is not on the riders list. Open Riders and bring the list from Student Records first.', _cell(r, 'student_id'); end if;
  select count(*), min(u.id::text)::uuid into n, run_ from tr_runs u join tr_routes t on t.id = u.route
   where lower(u.name) = lower(_cell(r, 'run')) and u.active and (_cell(r, 'route') is null or lower(t.name) = lower(_cell(r, 'route')));
  if n = 0 then raise exception 'There is no run named "%" in use.', _cell(r, 'run'); end if;
  if n > 1 then raise exception 'More than one run is named "%". Give the route too.', _cell(r, 'run'); end if;
  select s.id into stop_ from tr_stops s join tr_run_stops x on x.stop = s.id and x.run = run_ where lower(s.name) = lower(_cell(r, 'stop')) limit 1;
  if stop_ is null then raise exception 'Run "%" does not make a stop named "%".', _cell(r, 'run'), _cell(r, 'stop'); end if;
  if exists (select 1 from tr_assignments a where a.rider = rid and a.run = run_ and a.stop = stop_ and a.ends_on is null) then return 'Already on that run'; end if;
  perform _ok(tr_assign_rider(rid, run_, stop_, d));
  return 'Student ' || _cell(r, 'student_id') || ' rides ' || _cell(r, 'run');
end $$;

create function _load_driver(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where employee_id = _cell(r, 'employee_id') and active and level < 6); dep uuid;
begin
  if who is null then raise exception 'There is no active person with employee id %.', _cell(r, 'employee_id'); end if;
  if _cell(r, 'depot') is not null then
    select id into dep from tr_depots where lower(name) = lower(_cell(r, 'depot'));
    if dep is null then raise exception 'There is no depot named "%".', _cell(r, 'depot'); end if;
  end if;
  perform _ok(tr_save_driver((select id from tr_drivers where person = who), who, dep, coalesce(_cell(r, 'status'), 'Active'), _cell(r, 'note')));
  return 'Driver ' || _cell(r, 'employee_id');
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'mfa_rules' then$x$, $x$  case p_kind
  when 'employees' then
    res := _ok(load_employee(_cell(r,'employee_id'), _cell(r,'hire_date')::date, _cell(r,'position_code'), _cell(r,'employment_type'), _cell(r,'pay_type'), _cell(r,'overtime')));
    return 'Employee ' || _cell(r,'employee_id') || '.' || coalesce(res ->> 'warning', '');
  when 'pay_rates' then return _load_pay_rate(r);
  when 'employment_contracts' then
    v := (select id from people where employee_id = _cell(r,'employee_id') and active and level < 6);
    if v is null then raise exception 'There is no active person with employee id %.', _cell(r,'employee_id'); end if;
    perform _ok(save_contract(p_person => v, p_type => _cell(r,'contract_type'), p_starts => _cell(r,'starts')::date, p_ends => _cell(r,'ends')::date,
                              p_board_date => _cell(r,'board_date')::date, p_board_action => _cell(r,'board_action'), p_note => _cell(r,'note')));
    return 'Contract for ' || _cell(r,'employee_id');
  when 'devices' then
    perform _ok(save_device(_cell(r,'asset_tag'), _cell(r,'name'), _cell(r,'category'), _cell(r,'location_key'), _cell(r,'model'), _cell(r,'serial'), _cell(r,'assigned_to'),
                            _cell(r,'purchased')::date, _cell(r,'warranty_ends')::date, _cell(r,'cost')::numeric, _cell(r,'replacement_cost')::numeric,
                            coalesce(_cell(r,'life_years')::int, 4), coalesce(_cell(r,'status'), 'In service')));
    return 'Device ' || _cell(r,'asset_tag');
  when 'transportation_drivers' then return _load_driver(r);
  when 'transportation_riders' then return _load_rider(r);
  when 'mfa_rules' then$x$);
  -- The Import screen uses the same row function, and its file id marks what came in it
  perform pg_temp.swap('import_rows(text,jsonb,boolean,text)', $x$'Load at most 5,000 rows at a time.'$x$, $x$case when k.in_pieces then 'This file is over 5,000 rows. Send it as a large file.' else 'Load at most 5,000 rows at a time.' end$x$);
  perform pg_temp.swap('import_rows(text,jsonb,boolean,text)', $x$    for r in select value from jsonb_array_elements(p_rows) loop
      i := i + 1;
      -- The template's example row, left unchanged, is skipped
      if not exists (select 1 from jsonb_array_elements(k.columns) c
                     where coalesce(_cell(r, c ->> 'name'), '') <> coalesce(nullif(c ->> 'example', ''), '')) then
        results := results || jsonb_build_object('row', i, 'ok', true, 'skipped', true, 'message', 'Example row skipped');
        continue;
      end if;
      select string_agg(x, ', ') into extra from jsonb_object_keys(r) x
        where not exists (select 1 from jsonb_array_elements(k.columns) c where c ->> 'name' = x);
      select string_agg(c ->> 'name', ', ') into missing from jsonb_array_elements(k.columns) c
        where (c ->> 'required')::boolean and _cell(r, c ->> 'name') is null;
      begin
        if extra is not null then raise exception 'Unknown columns: %', extra; end if;
        if missing is not null then raise exception 'Missing: %', missing; end if;
        msg := _import_row(p_kind, r);
        results := results || jsonb_build_object('row', i, 'ok', true, 'message', msg);$x$, $x$    perform set_config('k12.load', bid::text, true);
    for r in select value from jsonb_array_elements(p_rows) loop
      i := i + 1;
      begin
        msg := _load_one(k, r);
        results := results || case when msg is null then jsonb_build_object('row', i, 'ok', true, 'skipped', true, 'message', 'Example row skipped')
                                   else jsonb_build_object('row', i, 'ok', true, 'message', msg) end;$x$);
  perform pg_temp.swap('import_rows(text,jsonb,boolean,text)', $x$insert into import_batches (kind, filename, row_count, error_count, status, results, created_by)
    values (p_kind, p_filename, i, errors, status, results, me) returning id into bid;$x$, $x$insert into import_batches (id, kind, filename, row_count, error_count, status, results, created_by)
    values (bid, p_kind, p_filename, i, errors, status, results, me);
  perform set_config('k12.load', '', true);$x$);
  perform pg_temp.swap('import_rows(text,jsonb,boolean,text)', $x$msg text; extra text; missing text; status text; bid uuid;$x$, $x$msg text; status text; bid uuid := gen_random_uuid();$x$);
end $do$;

-- ---------- 4. approve a file of pay rates ----------
create function pay_rate_files() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if not hr_staff() then return '[]'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('file', x.file, 'filename', x.filename, 'by', x.by_, 'when', x.at_, 'waiting', x.n, 'yearly', x.yearly, 'hourly', x.hourly,
                                                       'lowest', x.lo, 'highest', x.hi, 'no', check_authority(me, 'people.pay_rate.approve', 'human_resources', null, array[x.who])) order by x.at_ desc), '[]')
            from (select r.file, b.filename, p.full_name by_, r.entered_by who, min(r.entered_at) at_, count(*) n, count(*) filter (where r.pay_type = 'Salaried') yearly, count(*) filter (where r.pay_type = 'Hourly') hourly,
                         min(r.contract_amount) lo, max(r.contract_amount) hi
                    from pay_rates r left join import_batches b on b.id = r.file left join people p on p.id = r.entered_by
                   where r.status = 'Pending' and r.file is not null group by r.file, b.filename, p.full_name, r.entered_by) x);
end $$;

-- Up to 200 at a time; the screen asks again until none is left. The approver's own rate stays for someone else
create function approve_pay_rate_file(p_file uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); by_ uuid; a jsonb; r record; done int := 0; left_ int;
begin
  select entered_by into by_ from pay_rates where file = p_file and status = 'Pending' limit 1;
  if by_ is null then return refuse('people.pay_rate.approve', 'Nothing in this file is waiting.', p_file::text); end if;
  a := authorize('people.pay_rate.approve', 'human_resources', null, array[by_]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  for r in select id from pay_rates where file = p_file and status = 'Pending' and person <> me and entered_by <> me order by entered_at, id limit 200 loop
    perform _ok(approve_pay_rate(r.id)); done := done + 1;
  end loop;
  select count(*) into left_ from pay_rates where file = p_file and status = 'Pending' and person <> me and entered_by <> me;
  return a || jsonb_build_object('approved', done, 'left', left_, 'own', exists (select 1 from pay_rates where file = p_file and status = 'Pending' and person = me));
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('employees', 'Employees already on staff', 'People already working for the district: when they were hired and the position they hold. Load Staff and accounts, Positions and Clearances first. Nobody is hired by this sheet and no new hire notices go out. Someone with no cleared fingerprint check on file loads with a note saying so. Use Hire for a person who has not started.', 'Human Resources (Manager and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id, as on Staff and accounts.", "example": "E10442"}, {"name": "hire_date", "required": true, "type": "date YYYY-MM-DD", "help": "Their first day. Today or earlier.", "example": "2019-08-05"}, {"name": "position_code", "required": false, "type": "position code", "help": "The position they hold now. Blank for someone in no single position.", "example": "T-RBE-104"}, {"name": "employment_type", "required": false, "type": "Full time | Part time | Substitute | Temporary", "help": "Blank means Full time.", "example": "Full time"}, {"name": "pay_type", "required": false, "type": "Salaried | Hourly", "help": "Blank means Salaried.", "example": "Salaried"}, {"name": "overtime", "required": false, "type": "Exempt | Nonexempt", "help": "Overtime status. Blank means Nonexempt for hourly staff and Exempt for salaried.", "example": "Exempt"}]'::jsonb, 90),
  ('pay_rates', 'Pay rates', 'What each employee is paid on this year''s work calendar. Load Employees first. Every rate waits until a second person approves the file under Pay; payroll hears of a rate only then. A row already on file is left alone.', 'Human Resources (Specialist and above); someone else approves the file', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "calendar_code", "required": true, "type": "calendar code", "help": "The work calendar, from Work calendars.", "example": "187"}, {"name": "school_year", "required": false, "type": "YYYY-YYYY", "help": "Blank means the calendar in force on the effective date.", "example": "2026-2027"}, {"name": "effective", "required": true, "type": "date YYYY-MM-DD", "help": "The day this rate starts.", "example": "2026-08-05"}, {"name": "annual_rate", "required": false, "type": "money", "help": "A yearly amount for salaried staff. Give this or hourly_rate, not both.", "example": "62500.00"}, {"name": "hourly_rate", "required": false, "type": "money", "help": "For hourly staff.", "example": ""}, {"name": "hours_per_day", "required": false, "type": "number", "help": "Blank means 8.", "example": "8"}, {"name": "position_code", "required": false, "type": "position code", "help": "Blank means the position they hold now.", "example": ""}, {"name": "basis", "required": true, "type": "text", "help": "Where the rate comes from.", "example": "2026-2027 teacher pay scale, step 7"}]'::jsonb, 91),
  ('employment_contracts', 'Employment contracts', 'The employment contract each person is under. Load Employees first. A row with the same person and start date replaces what is on file, and a new start date ends the contract before it.', 'Human Resources (Manager and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "contract_type", "required": true, "type": "Probationary | Term | Continuing | Non-Chapter 21 | At-will", "help": "", "example": "Term"}, {"name": "starts", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-08-05"}, {"name": "ends", "required": false, "type": "date YYYY-MM-DD", "help": "Required for Probationary and Term.", "example": "2027-05-28"}, {"name": "board_date", "required": false, "type": "date YYYY-MM-DD", "help": "The meeting that approved it.", "example": "2026-04-20"}, {"name": "board_action", "required": false, "type": "text", "help": "The agenda item.", "example": "9.B"}, {"name": "note", "required": false, "type": "text", "help": "", "example": ""}]'::jsonb, 92),
  ('devices', 'Devices', 'Laptops, tablets, printers and other equipment Technology keeps, by asset tag. A tag already on file is replaced by its row, so the sheet can be loaded again.', 'Technology staff who may add and edit devices', '[{"name": "asset_tag", "required": true, "type": "text", "help": "The number on the sticker.", "example": "CB-RBE-0412"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Chromebook 0412"}, {"name": "category", "required": false, "type": "text", "help": "As the district sorts its equipment.", "example": "Chromebook"}, {"name": "location_key", "required": true, "type": "location key", "help": "Where it is kept.", "example": "RBE"}, {"name": "model", "required": false, "type": "text", "help": "", "example": "Dell Chromebook 3110"}, {"name": "serial", "required": false, "type": "text", "help": "", "example": "SN933813EE4"}, {"name": "assigned_to", "required": false, "type": "text", "help": "A cart, a room or a job. Never a student''s name.", "example": "Grade 4 cart B"}, {"name": "purchased", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2023-05-16"}, {"name": "warranty_ends", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2026-05-15"}, {"name": "cost", "required": false, "type": "money", "help": "", "example": "289.00"}, {"name": "replacement_cost", "required": false, "type": "money", "help": "", "example": "310.00"}, {"name": "life_years", "required": false, "type": "number", "help": "Blank means 4.", "example": "4"}, {"name": "status", "required": false, "type": "text", "help": "Blank means In service.", "example": "In service"}]'::jsonb, 93),
  ('transportation_drivers', 'Bus drivers', 'Who drives. Each person must already have a role in the Transportation department. A driver already on file is updated.', 'Transportation (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E20318"}, {"name": "depot", "required": false, "type": "depot name", "help": "", "example": "North yard"}, {"name": "status", "required": false, "type": "Active | Inactive", "help": "Blank means Active.", "example": "Active"}, {"name": "note", "required": false, "type": "text", "help": "Never anything about their health.", "example": ""}]'::jsonb, 94),
  ('transportation_riders', 'Bus riders', 'Which run and stop each student rides. Bring the riders list from Student Records and load the runs first. A student has one morning and one afternoon run; a new row for the same direction replaces the old one.', 'Transportation (Specialist and above)', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number. No names.", "example": "S100245"}, {"name": "run", "required": true, "type": "run name", "help": "", "example": "Riverbend north, morning"}, {"name": "route", "required": false, "type": "route name", "help": "Only needed when two runs share a name.", "example": ""}, {"name": "stop", "required": true, "type": "stop name", "help": "A stop the run makes.", "example": "Elm and 3rd"}, {"name": "starts_on", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means today.", "example": "2026-08-12"}]'::jsonb, 95)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('hr', 'employees'), ('hr', 'pay_rates'), ('hr', 'employment_contracts'), ('technology', 'devices'),
  ('transportation', 'transportation_drivers'), ('transportation', 'transportation_riders') on conflict do nothing;

do $do$ begin perform pg_temp.swap('my_import_kinds(text)', $x$'who', k.who, 'columns', k.columns)$x$, $x$'who', k.who, 'columns', k.columns, 'in_pieces', k.in_pieces)$x$); end $do$;
-- Technology had no Import screen. It opens for whoever may add and edit devices, on the website and the phone
insert into app_shared_screens (stack, screen, area, needs, sort) values
  ('technology', 'Import', 'Technology', array['technology.device.manage']::text[], 910);
do $do$ begin perform pg_temp.swap('_app_shared_may(text,text)', $x$    if n like 'role:%' and$x$, $x$    if n not like '%:%' and has_capability(current_person_id(), n) then return true; end if;
    if n like 'role:%' and$x$); end $do$;
select _register_app_screen('technology', 'Import', 'Technology', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);

update import_kinds set in_pieces = true where kind in ('people', 'records', 'account_codes', 'vendors', 'assets', 'inventory', 'inspection_points', 'students', 'student_families', 'courses', 'standards',
  'positions', 'credentials', 'clearances', 'classes', 'enrollments', 'time_punches', 'substitutes', 'training_records', 'transportation_vehicles', 'transportation_stops', 'transportation_runs',
  'safety_doors', 'utility_accounts', 'utility_meters', 'energy_sites', 'employees', 'pay_rates', 'employment_contracts', 'devices', 'transportation_drivers', 'transportation_riders');

revoke all on function _load_one(import_kinds, jsonb), _loading_for(), _load_piece(uuid, numeric), _forget_loads(uuid), _load_pay_rate(jsonb), _load_rider(jsonb), _load_driver(jsonb),
  load_employee(text, date, text, text, text, text) from public, anon, authenticated;
revoke all on procedure run_loads(numeric) from public, anon, authenticated;
revoke all on function start_load(text, int, text, boolean), add_load_rows(uuid, int, jsonb), stop_load(uuid), my_loads(), load_problems(uuid, int), pay_rate_files(), approve_pay_rate_file(uuid) from public, anon;
grant execute on function start_load(text, int, text, boolean), add_load_rows(uuid, int, jsonb), stop_load(uuid), my_loads(), load_problems(uuid, int), pay_rate_files(), approve_pay_rate_file(uuid) to authenticated;

select _hand_functions_to_app();
