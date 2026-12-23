-- 0570: Service records (gap review rank 25). The years a person has worked, here and elsewhere: entered or loaded from a
-- file, checked by a second person, closed each summer from our own records, and printed for the person when they leave.
-- Pay plans (0571) place a person by the years counted here.
-- What a record holds and how many days make a year come from the State's service record form and the commissioner's rule
-- on creditable service, read on the State's own site on 2026-12-23. The two figures for a year are settings.
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, k, v::jsonb, b, 'Human Resources', l, d, 'number', 'department:human_resources', lo, hi from organizations o cross join (values
  ('hr_service_full_days', '90', 'The commissioner''s rule on creditable service: 90 days at 100 percent of the day, for years since 1998-1999.', 'Days that make a year of service, full time', 'A person employed the whole day must work this many days for the year to count.', 1, 260),
  ('hr_service_half_days', '180', 'The commissioner''s rule on creditable service: 180 days at 50 to 99 percent of the day, for years since 1998-1999.', 'Days that make a year of service, half time or more', 'A person employed at least half the day must work this many days for the year to count.', 1, 260),
  ('hr_service_work_years', '2', 'The commissioner''s rule on creditable service allows up to two years for work experience, for some career and technical and aide service.', 'Most years counted for work experience', 'Work outside a school that a second person agreed to count.', 0, 10),
  ('hr_retiree_month_hours', '92', 'The Teacher Retirement System''s brochure on working after retirement, September 2025: half time is at most 92 hours in a calendar month, for all covered employers together.', 'Hours a month before a retiree''s work is flagged', 'A warning only. It counts the hours recorded here, not work for another covered employer.', 1, 200)) z(k, v, b, l, d, lo, hi)
on conflict do nothing;
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('people.service.enter', 'Clerk', 'Enter years of service from another district''s record, and ask for or send a record'),
  ('people.service.verify', 'Specialist', 'Second person on a year of service; never your own record or your own entry'),
  ('people.service.close_year', 'Manager', 'Add this district''s year to every employee''s service record')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

create table service_years (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable,
  school_year text not null check (school_year ~ '^\d{4}-\d{4}$' and right(school_year, 4)::int = left(school_year, 4)::int + 1),
  kind text not null default 'Another district' check (kind in ('Another district', 'This district', 'Work experience')),
  employer text not null check (length(trim(employer)) between 1 and 200), county text, state text not null default 'Texas', position text,
  percent_day numeric(5,2) not null default 100 check (percent_day > 0 and percent_day <= 100),
  days numeric(5,1) not null check (days >= 0 and days <= 366), first_day date, last_day date, check (last_day is null or first_day is null or last_day >= first_day),
  sick_before numeric(7,2), sick_earned numeric(7,2), sick_used numeric(7,2), personal_before numeric(7,2), personal_earned numeric(7,2), personal_used numeric(7,2),
  decision text check (decision in ('Count', 'Do not count')), decision_why text, check (decision is null or nullif(trim(decision_why), '') is not null),
  source text not null default 'Entered' check (source in ('Entered', 'From a file', 'Our own records')), file uuid, note text,
  entered_by uuid references people(id) deferrable, entered_at timestamptz not null default now(), verified_by uuid references people(id) deferrable, verified_at timestamptz,
  check (verified_by is null or verified_by is distinct from entered_by), was jsonb not null default '[]'
);
select _org_table('service_years');
create unique index service_years_one on service_years (org_id, person, school_year, kind, lower(employer), lower(coalesce(position, '')));
create index service_years_waiting on service_years (org_id, entered_at) where verified_at is null;
select _legal_hold_guard_on('service_years');
create table service_requests (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, way text not null check (way in ('Ask for it', 'Send it')),
  district text not null check (length(trim(district)) between 1 and 200), contact text, asked_on date not null, closed_on date, note text, entered_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('service_requests');
create index service_requests_person on service_requests (person);
create index service_requests_open on service_requests (org_id, asked_on) where closed_on is null;
select _legal_hold_guard_on('service_requests');
-- A copy that left the building: what it said that day, and who has to sign it on paper
create table service_records_issued (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, given_to text not null, years numeric(4,1) not null, blocks jsonb not null, sha256 text not null,
  issued_by uuid references people(id) deferrable, issued_at timestamptz not null default now()
);
select _org_table('service_records_issued');
create index service_records_issued_person on service_records_issued (person);
select _legal_hold_guard_on('service_records_issued');

-- A hire date moves when someone comes back. The first one is kept.
alter table hr_employees add column first_hired date, add column trs_retired_on date;
update hr_employees set first_hired = hire_date;
create function _hr_first_hired() returns trigger language plpgsql set search_path = public as $$
begin
  new.first_hired := least(coalesce(new.first_hired, new.hire_date), new.hire_date, case when tg_op = 'UPDATE' then coalesce(old.first_hired, old.hire_date) end);
  return new;
end $$;
create trigger hr_first_hired before insert or update of hire_date, first_hired on hr_employees for each row execute function _hr_first_hired();

-- ---------------------------------------------------------------- what counts
create function _hr_sees() returns boolean language sql stable security definer set search_path = public as $$ select coalesce(hr_staff() or reads_all(), false) $$;
-- Years since 1998-1999 use the district's settings. From 1978-1979 to 1997-1998 a year took 85 days, or 170 at half the day. Before that a person decides.
create function _service_year_counts(p_year text, p_percent numeric, p_days numeric, p_full int, p_half int) returns boolean language sql immutable set search_path = public as $$
  select case when left(p_year, 4)::int < 1978 then null
    else (p_percent >= 100 and p_days >= case when left(p_year, 4)::int >= 1998 then p_full else 85 end) or (p_percent >= 50 and p_days >= case when left(p_year, 4)::int >= 1998 then p_half else 170 end)
      or p_days * p_percent / 100 >= case when left(p_year, 4)::int >= 1998 then p_full else 85 end end $$;
-- One person, or everyone: years a second person has checked. A school year counts once, however many places it was worked in,
-- and a year that already counts as school service isn't also a year of work experience.
-- The rule is written out here, the same as _service_year_counts: calling it once a year is eight times slower for a whole district
create function _service_credit(p_person uuid default null) returns table (person uuid, years numeric, waiting int) language sql stable security definer set search_path = public as $$
  with r as (select hr_setting_int('hr_service_full_days', 90) f, hr_setting_int('hr_service_half_days', 180) h, hr_setting_int('hr_service_work_years', 2) w),
  y as (select s.person, s.school_year, s.kind = 'Work experience' as work, s.verified_at is not null as ok, case s.decision when 'Count' then true when 'Do not count' then false else s.kind <> 'Work experience' and left(s.school_year, 4)::int >= 1978 and ((s.percent_day >= 100 and s.days >= z.f) or (s.percent_day >= 50 and s.days >= z.h) or s.days * s.percent_day / 100 >= z.f) end as c
          from service_years s, r, lateral (select case when left(s.school_year, 4)::int >= 1998 then r.f else 85 end f, case when left(s.school_year, 4)::int >= 1998 then r.h else 170 end h) z where s.org_id = current_org() and (p_person is null or s.person = p_person))
  select z.person, (count(*) filter (where z.school) + least((select w from r), count(*) filter (where z.work and not z.school)))::numeric, sum(z.waits)::int
    from (select y.person, coalesce(bool_or(y.ok and y.c and not y.work), false) as school, coalesce(bool_or(y.ok and y.c and y.work), false) as work, count(*) filter (where not y.ok) waits from y group by y.person, y.school_year) z group by z.person $$;
create function _years_credited(p_person uuid) returns numeric language sql stable security definer set search_path = public as $$ select coalesce((select years from _service_credit(p_person)), 0) $$;
create function _district_name() returns text language sql stable security definer set search_path = public as $$ select coalesce(nullif(trim(_setting('district_name') #>> '{}'), ''), 'This district') $$;

-- ---------------------------------------------------------------- the steps
create function save_service_year(p_id uuid, p_person uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.service.enter', 'human_resources', null, array[p_person]); s service_years; yr text; k text; had boolean := false;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person) then return refuse('people.service.enter', 'Only someone hired here has a service record.', p_person::text); end if;
  yr := replace(replace(trim(coalesce(p ->> 'school_year', '')), ' ', ''), '/', '-');
  if yr ~ '^\d{4}-\d{2}$' then yr := left(yr, 5) || (left(yr, 4)::int + 1)::text; end if;
  if yr !~ '^\d{4}-\d{4}$' or right(yr, 4)::int <> left(yr, 4)::int + 1 then return refuse('people.service.enter', 'Write the school year like 2025-2026.', p_person::text); end if;
  if left(yr, 4)::int > extract(year from _gov_today()) or left(yr, 4)::int < 1940 then return refuse('people.service.enter', 'That school year hasn''t happened, or it is before 1940.', p_person::text); end if;
  k := coalesce(nullif(p ->> 'kind', ''), 'Another district');
  if k not in ('Another district', 'This district', 'Work experience') then return refuse('people.service.enter', 'Say whether it was another district, this district or work experience.', p_person::text); end if;
  if nullif(trim(coalesce(p ->> 'employer', case when k = 'This district' then _district_name() end)), '') is null then return refuse('people.service.enter', 'Name the district or employer.', p_person::text); end if;
  if nullif(p ->> 'days', '') is null or (p ->> 'days')::numeric not between 0 and 366 then return refuse('people.service.enter', 'Enter the days employed, 0 to 366.', p_person::text); end if;
  if coalesce(nullif(p ->> 'percent_day', '')::numeric, 100) not between 1 and 100 then return refuse('people.service.enter', 'The share of the day is 1 to 100 percent.', p_person::text); end if;
  if nullif(p ->> 'decision', '') is not null and p ->> 'decision' not in ('Count', 'Do not count') then return refuse('people.service.enter', 'A year is counted or it isn''t.', p_person::text); end if;
  if nullif(p ->> 'decision', '') is not null and nullif(trim(p ->> 'decision_why'), '') is null then return refuse('people.service.enter', 'Say why you decided it by hand.', p_person::text); end if;
  if nullif(p ->> 'last_day', '')::date < nullif(p ->> 'first_day', '')::date then return refuse('people.service.enter', 'The last day is before the first.', p_person::text); end if;
  if p_id is not null then
    select * into s from service_years where id = p_id and person = p_person for update;
    if s.id is null then return refuse('people.service.enter', 'That year is no longer on the record.', p_person::text); end if;
    had := s.verified_at is not null;
  else s.id := gen_random_uuid(); end if;
  begin
    insert into service_years (id, person, school_year, kind, employer, county, state, position, percent_day, days, first_day, last_day, sick_before, sick_earned, sick_used, personal_before, personal_earned, personal_used, decision, decision_why, source, file, note, entered_by)
    values (s.id, p_person, yr, k, trim(coalesce(nullif(trim(p ->> 'employer'), ''), _district_name())), nullif(trim(p ->> 'county'), ''), coalesce(nullif(trim(p ->> 'state'), ''), 'Texas'), nullif(trim(p ->> 'position'), ''), coalesce(nullif(p ->> 'percent_day', '')::numeric, 100), (p ->> 'days')::numeric,
      nullif(p ->> 'first_day', '')::date, nullif(p ->> 'last_day', '')::date, nullif(p ->> 'sick_before', '')::numeric, nullif(p ->> 'sick_earned', '')::numeric, nullif(p ->> 'sick_used', '')::numeric, nullif(p ->> 'personal_before', '')::numeric, nullif(p ->> 'personal_earned', '')::numeric, nullif(p ->> 'personal_used', '')::numeric,
      nullif(p ->> 'decision', ''), nullif(trim(p ->> 'decision_why'), ''), case when nullif(current_setting('k12.load', true), '') is not null then 'From a file' else 'Entered' end, nullif(current_setting('k12.load', true), '')::uuid, nullif(trim(p ->> 'note'), ''), current_person_id())
    on conflict (id) do update set school_year = excluded.school_year, kind = excluded.kind, employer = excluded.employer, county = excluded.county, state = excluded.state, position = excluded.position, percent_day = excluded.percent_day, days = excluded.days, first_day = excluded.first_day, last_day = excluded.last_day,
      sick_before = excluded.sick_before, sick_earned = excluded.sick_earned, sick_used = excluded.sick_used, personal_before = excluded.personal_before, personal_earned = excluded.personal_earned, personal_used = excluded.personal_used, decision = excluded.decision, decision_why = excluded.decision_why, note = excluded.note,
      entered_by = excluded.entered_by, entered_at = now(), verified_by = null, verified_at = null, was = service_years.was || jsonb_build_array(to_jsonb(service_years) - 'was' - 'org_id');
  exception when unique_violation then return refuse('people.service.enter', format('%s at that employer is already on the record. Open it to change it.', yr), p_person::text); end;
  return a || jsonb_build_object('id', s.id, 'say', case when had then 'Changed. A second person checks it again before it counts.' else 'Added. A second person checks it before it counts.' end);
exception when invalid_text_representation or datetime_field_overflow or numeric_value_out_of_range or invalid_datetime_format then
  return refuse('people.service.enter', 'One of the numbers or dates isn''t readable.', p_person::text);
end $$;
-- One year, one person's record, or one school year for everyone. A year never counts on one person's word.
create function verify_service_years(p_id uuid default null, p_person uuid default null, p_year text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb; n int; own int;
begin
  if p_id is null and p_person is null and p_year is null then return jsonb_build_object('allowed', false, 'reason', 'Choose what to check.'); end if;
  a := authorize('people.service.verify', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select count(*) into own from service_years where org_id = current_org() and verified_at is null and (p_id is null or id = p_id) and (p_person is null or person = p_person) and (p_year is null or (school_year = p_year and source = 'Our own records')) and (entered_by = me or person = me);
  update service_years set verified_by = me, verified_at = now() where org_id = current_org() and verified_at is null and (p_id is null or id = p_id) and (p_person is null or person = p_person) and (p_year is null or (school_year = p_year and source = 'Our own records')) and entered_by is distinct from me and person <> me;
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.service.verify', case when own > 0 then 'Someone else checks the years you entered, and your own record.' else 'Nothing is waiting there.' end, coalesce(p_id, p_person)::text); end if;
  return a || jsonb_build_object('checked', n, 'say', _n_words(n, 'year', 'years') || ' checked.' || case when own > 0 then format(' %s left for someone else, because you entered them or they are yours.', own) else '' end);
end $$;
create function remove_service_year(p_id uuid, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare s service_years; a jsonb;
begin
  select * into s from service_years where id = p_id;
  if s.id is null then return jsonb_build_object('allowed', false, 'reason', 'That year is no longer on the record.'); end if;
  a := authorize(case when s.verified_at is null and s.was = '[]' then 'people.service.enter' else 'people.service.close_year' end, 'human_resources', null, array[s.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(trim(p_why), '') is null then return refuse('people.service.enter', 'Say why it comes off the record.', p_id::text); end if;
  delete from service_years where id = p_id;
  perform write_audit('people.service.remove', 'Allowed', format('%s for %s: %s', s.school_year, s.person, left(trim(p_why), 200)));
  return a;
end $$;
-- What each person worked here in a school year, through its last day or through p_through: the days and the share of the day, from
-- every position they held. One position after another adds days, two at once add to the share, and unpaid days come off.
create function _year_worked(p_year text, p_person uuid default null, p_through date default null) returns table (person uuid, n numeric, pct numeric, f date, l date, over_ boolean) language sql stable security definer set search_path = public set jit = off as $$
  with cal as (select w.id, w.code, w.first_day, w.last_day from work_calendars w where w.org_id = current_org() and w.school_year = p_year),
  upto as (select cal.id, g.d::date d, count(w.day) over (partition by cal.id order by g.d) n from cal cross join lateral generate_series(cal.first_day - 1, cal.last_day, interval '1 day') g(d) left join calendar_workdays w on w.calendar = cal.id and w.day = g.d::date),
  spans as (select x.person, c.id cal, c.last_day cal_end, p.fte, greatest(x.starts, c.first_day) f, least(x.ends, h.last_day, c.last_day, p_through) l
      from position_assignments x join positions p on p.id = x.position join hr_employees h on h.person = x.person join cal c on c.code = p.calendar_code where x.org_id = current_org() and (p_person is null or x.person = p_person)),
  worked as (select s.*, b.n - a.n n from spans s join upto a on a.id = s.cal and a.d = s.f - 1 join upto b on b.id = s.cal and b.d = s.l where s.l >= s.f),
  whole as (select w.person, sum(w.n) s, sum(w.n * w.fte) part, min(w.f) f, max(w.l) l, max(w.cal_end) <= _gov_today() over_, count(*) k, array_agg(distinct w.cal) cals from worked w where w.n > 0 group by w.person),
  -- No more days than the longest of their calendars has between their first day and their last
  each as (select o.*, case when o.k = 1 then o.s else least(o.s, (select max(b.n - a.n) from unnest(o.cals) k(id) join cal c on c.id = k.id join upto a on a.id = c.id and a.d = greatest(o.f, c.first_day) - 1 join upto b on b.id = c.id and b.d = least(o.l, c.last_day))) end n from whole o),
  unpaid as (select b.person, sum((z.v)::numeric) d from absences b join whole on whole.person = b.person cross join lateral jsonb_each_text(b.charged) z(k, v) where z.k = 'UNPD' and b.status = 'Approved' and b.starts between whole.f and whole.l group by b.person)
  select e.person, greatest(e.n - coalesce(u.d, 0), 0), least(100, round(100 * e.part / nullif(e.n, 0), 2)), e.f, e.l, e.over_ from each e left join unpaid u on u.person = e.person $$;
-- Adds this district's year for one person who is leaving, or for everyone when the year is over. A year already there stays unless nobody has checked it.
create function close_service_year(p_year text, p_person uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a jsonb := authorize(case when p_person is null then 'people.service.close_year' else 'people.service.enter' end, 'human_resources', null, array[p_person]); ends_ date; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select max(last_day) into ends_ from work_calendars where org_id = current_org() and school_year = p_year;
  if ends_ is null then return refuse('people.service.close_year', 'No work calendar is on file for ' || coalesce(p_year, 'that year') || '.', p_year); end if;
  if p_person is null and (select min(last_day) from work_calendars where org_id = current_org() and school_year = p_year) > _gov_today() then return refuse('people.service.close_year', 'That school year isn''t over.', p_year); end if;
  with one as (select w.* from _year_worked(p_year, p_person, case when p_person is not null then coalesce((select last_day from hr_employees where person = p_person), _gov_today()) end) w where p_person is not null or w.over_),
  lv as (select g.person, sum(g.days) filter (where g.school_year < p_year or (g.school_year = p_year and g.kind = 'Carryover')) b4, sum(g.days) filter (where g.school_year = p_year and g.kind in ('Grant', 'Adjustment')) e, -sum(g.days) filter (where g.school_year = p_year and g.kind in ('Use', 'Reversal')) u   -- a cancelled absence gives its days back
           from leave_ledger g join one on one.person = g.person where g.leave_type = 'STPB' group by g.person)
  insert into service_years (person, school_year, kind, employer, position, percent_day, days, first_day, last_day, personal_before, personal_earned, personal_used, source, entered_by)
  select o.person, p_year, 'This district', _district_name(), null, greatest(o.pct, 1), o.n, o.f, o.l, coalesce(lv.b4, 0), coalesce(lv.e, 0), coalesce(lv.u, 0), 'Our own records', me
    from one o left join lv on lv.person = o.person
  on conflict (org_id, person, school_year, kind, lower(employer), lower(coalesce(position, ''))) do update set percent_day = excluded.percent_day, days = excluded.days, first_day = excluded.first_day, last_day = excluded.last_day,
      personal_before = excluded.personal_before, personal_earned = excluded.personal_earned, personal_used = excluded.personal_used, entered_by = excluded.entered_by, entered_at = now(), verified_by = null, verified_at = null,
      was = service_years.was || case when service_years.verified_at is null then '[]'::jsonb else jsonb_build_array(to_jsonb(service_years) - 'was' - 'org_id') end
    where service_years.source = 'Our own records' and (service_years.verified_at is null or excluded.last_day > service_years.last_day);   -- a year checked partway through is brought up to date
  get diagnostics n = row_count;
  if n = 0 then return refuse('people.service.close_year', 'Nothing to add. Everyone who worked that year already has it, or no position has a work calendar for it.', p_year); end if;
  return a || jsonb_build_object('added', n, 'say', format('%s added from our own records. A second person checks them.', _n_words(n, 'year', 'years')));
end $$;
create function save_service_request(p_id uuid, p_person uuid, p_way text, p_district text, p_contact text default null, p_asked_on date default null, p_closed_on date default null, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.service.enter', 'human_resources', null, array[p_person]); id_ uuid := coalesce(p_id, gen_random_uuid());
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from hr_employees where person = p_person) or p_way is null or p_way not in ('Ask for it', 'Send it') or nullif(trim(p_district), '') is null then return refuse('people.service.enter', 'Say whose record it is, and which district.', p_person::text); end if;
  if p_closed_on > _gov_today() or p_closed_on < p_asked_on then return refuse('people.service.enter', 'The day it was finished is between the day it was asked for and today.', p_person::text); end if;
  insert into service_requests (id, person, way, district, contact, asked_on, closed_on, note, entered_by) values (id_, p_person, p_way, trim(p_district), nullif(trim(p_contact), ''), coalesce(p_asked_on, _gov_today()), p_closed_on, nullif(trim(p_note), ''), current_person_id())
    on conflict (id) do update set district = excluded.district, contact = excluded.contact, closed_on = excluded.closed_on, note = excluded.note where service_requests.person = excluded.person;
  return a || jsonb_build_object('id', id_);
end $$;
create function set_retiree(p_person uuid, p_retired_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.service.verify', 'human_resources', null, array[p_person]);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_retired_on > _gov_today() then return refuse('people.service.verify', 'That day hasn''t come.', p_person::text); end if;
  update hr_employees set trs_retired_on = p_retired_on where person = p_person;
  if not found then return refuse('people.service.verify', 'Only an employee can be marked as a retiree.', p_person::text); end if;
  return a;
end $$;

-- ---------------------------------------------------------------- the record on paper
create function _service_blocks(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare p people; h hr_employees; s record; out jsonb; f int := hr_setting_int('hr_service_full_days', 90); hf int := hr_setting_int('hr_service_half_days', 180); c record;
begin
  select * into p from people where id = p_person; select * into h from hr_employees where person = p_person; select * into c from _service_credit(p_person);
  out := _paper('h1', 'Service record') || _paper_facts('Name', p.full_name, 'Employee ID', p.employee_id, 'District', _district_name(), 'First hired here', _gc_day(h.first_hired), 'Last day', _gc_day(h.last_day), 'Years counted', trim_scale(coalesce(c.years, 0))::text);
  for s in select y.*, case y.decision when 'Count' then true when 'Do not count' then false else _service_year_counts(y.school_year, y.percent_day, y.days, f, hf) end as c from service_years y where y.person = p_person and y.verified_at is not null order by y.school_year, y.employer loop
    out := out || _paper('h2', s.school_year || ', ' || s.employer) || _paper_facts('Position', s.position, 'County and state', concat_ws(', ', s.county, s.state), 'Share of the day', trim_scale(s.percent_day) || '%', 'Days employed', trim_scale(s.days)::text, 'Dates', case when s.first_day is not null then _gc_day(s.first_day) || ' to ' || coalesce(_gc_day(s.last_day), 'now') end,
      'Counts as a year', case when s.kind = 'Work experience' then coalesce(s.decision, 'Do not count') when s.c then 'Yes' when s.c is null then 'Decided by hand' else 'No' end,
      'State sick leave', case when num_nonnulls(s.sick_before, s.sick_earned, s.sick_used) > 0 then format('%s before, %s earned, %s used, %s at the end', trim_scale(coalesce(s.sick_before, 0)), trim_scale(coalesce(s.sick_earned, 0)), trim_scale(coalesce(s.sick_used, 0)), trim_scale(coalesce(s.sick_before, 0) + coalesce(s.sick_earned, 0) - coalesce(s.sick_used, 0))) end,
      'State personal leave', case when num_nonnulls(s.personal_before, s.personal_earned, s.personal_used) > 0 then format('%s before, %s earned, %s used, %s at the end', trim_scale(coalesce(s.personal_before, 0)), trim_scale(coalesce(s.personal_earned, 0)), trim_scale(coalesce(s.personal_used, 0)), trim_scale(coalesce(s.personal_before, 0) + coalesce(s.personal_earned, 0) - coalesce(s.personal_used, 0))) end);
  end loop;
  return out || _paper('note', case when c.waiting > 0 then format('%s not shown, because a second person hasn''t checked %s.', _n_words(c.waiting, 'year is', 'years are'), case when c.waiting = 1 then 'it' else 'them' end) end)
    || _paper('h2', 'Signature') || _paper('p', 'Signed by the superintendent or the person they named: ______________________________') || _paper('p', 'Title and date: ______________________________');
end $$;
create function service_record_paper(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare n text;
begin
  if not coalesce(_hr_sees() or (p_person = current_person_id()), false) or not exists (select 1 from hr_employees where person = p_person) then return jsonb_build_object('allowed', false, 'reason', 'That record isn''t yours to open.'); end if;
  select full_name into n from people where id = p_person;
  return jsonb_build_object('allowed', true, 'title', 'Service record, ' || n, 'made_at', now(), 'blocks', _service_blocks(p_person), 'foot', format('Printed %s by %s. Not official until it is signed.', to_char(now() at time zone _tz(), 'FMMonth FMDD, YYYY'), _time_name(current_person_id())));
end $$;
create function issue_service_record(p_person uuid, p_given_to text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.service.verify', 'human_resources', null, array[p_person]); b jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(trim(p_given_to), '') is null then return refuse('people.service.verify', 'Say who gets the copy.', p_person::text); end if;
  if not exists (select 1 from service_years where person = p_person and verified_at is not null) then return refuse('people.service.verify', 'No year on this record has been checked.', p_person::text); end if;
  b := _service_blocks(p_person);
  insert into service_records_issued (person, given_to, years, blocks, sha256, issued_by) values (p_person, trim(p_given_to), _years_credited(p_person), b, encode(sha256(convert_to(b::text, 'UTF8')), 'hex'), current_person_id());
  update service_requests set closed_on = _gov_today() where person = p_person and way = 'Send it' and closed_on is null and lower(district) = lower(trim(p_given_to));
  return a;
end $$;

-- ---------------------------------------------------------------- the screen
create function _gc_print(p_label text, p_call text, p_args jsonb) returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('id', 'print-' || p_call, 'label', p_label, 'kind', 'print', 'call', p_call, 'args', p_args, 'fields', '[]'::jsonb) $$;
create function _service_fields(s service_years) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('school_year', 'School year', 'text', true, s.school_year, '{"arg":"p.school_year","help":"Like 2025-2026."}'), _gc_f('kind', 'Where', 'choice', true, coalesce(s.kind, 'Another district'), jsonb_build_object('arg', 'p.kind', 'options', _gc_words(array['Another district', 'This district', 'Work experience']))),
    _gc_f('employer', 'District or employer', 'text', false, s.employer, '{"arg":"p.employer","help":"Leave it empty for this district."}'), _gc_f('position', 'Position', 'text', false, s.position, '{"arg":"p.position"}'), _gc_f('county', 'County', 'text', false, s.county, '{"arg":"p.county"}'), _gc_f('state', 'State', 'text', false, coalesce(s.state, 'Texas'), '{"arg":"p.state"}'),
    _gc_f('percent_day', 'Percent of the day', 'number', true, trim_scale(coalesce(s.percent_day, 100))::text, '{"arg":"p.percent_day","as":"number"}'), _gc_f('days', 'Days employed', 'number', true, trim_scale(s.days)::text, '{"arg":"p.days","as":"number"}'), _gc_f('first_day', 'First day', 'date', false, s.first_day::text, '{"arg":"p.first_day"}'), _gc_f('last_day', 'Last day', 'date', false, s.last_day::text, '{"arg":"p.last_day"}'),
    _gc_f('sick_before', 'State sick leave before', 'number', false, trim_scale(s.sick_before)::text, '{"arg":"p.sick_before","as":"number"}'), _gc_f('sick_earned', 'State sick leave earned', 'number', false, trim_scale(s.sick_earned)::text, '{"arg":"p.sick_earned","as":"number"}'), _gc_f('sick_used', 'State sick leave used', 'number', false, trim_scale(s.sick_used)::text, '{"arg":"p.sick_used","as":"number"}'),
    _gc_f('personal_before', 'State personal leave before', 'number', false, trim_scale(s.personal_before)::text, '{"arg":"p.personal_before","as":"number"}'), _gc_f('personal_earned', 'State personal leave earned', 'number', false, trim_scale(s.personal_earned)::text, '{"arg":"p.personal_earned","as":"number"}'), _gc_f('personal_used', 'State personal leave used', 'number', false, trim_scale(s.personal_used)::text, '{"arg":"p.personal_used","as":"number"}'),
    _gc_f('decision', 'Decide it by hand', 'choice', false, s.decision, jsonb_build_object('arg', 'p.decision', 'none', 'Use the days', 'options', _gc_words(array['Count', 'Do not count']))), _gc_f('decision_why', 'Why, if you decided it', 'text', false, s.decision_why, '{"arg":"p.decision_why"}'), _gc_f('note', 'Note', 'text', false, s.note, '{"arg":"p.note"}')) $$;
create function _request_rows(p_person uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', case when p_person is null then p.full_name else r.district end, 'detail', concat_ws(' · ', case r.way when 'Ask for it' then 'Asked ' || r.district when 'Send it' then r.district || ' asked for it' end, _gc_day(r.asked_on), r.contact, r.note),
      'status', case when r.closed_on is not null then 'Done ' || _gc_day(r.closed_on) else _n_words(_gov_today() - r.asked_on, 'day', 'days') end, 'tone', case when r.closed_on is not null then 'ok' when _gov_today() - r.asked_on > 30 then 'warn' end, 'open', case when p_person is null then jsonb_build_object('screen', 'Service records', 'ref', r.person) end,
      'actions', case when r.closed_on is null and _hr_at_least(1) then jsonb_build_array(_gc_a('done', case r.way when 'Ask for it' then 'It came in' else 'It was sent' end, 'save_service_request', jsonb_build_object('p_id', r.id, 'p_person', r.person, 'p_way', r.way, 'p_district', r.district, 'p_contact', r.contact, 'p_asked_on', r.asked_on, 'p_note', r.note), jsonb_build_array(_gc_f('p_closed_on', 'Day', 'date', true, _gov_today()::text)), '{"done":"Saved."}')) end)) order by r.closed_on nulls first, r.asked_on)
    from (select * from service_requests where org_id = current_org() and (p_person is null and closed_on is null or person = p_person) order by asked_on limit 100) r join people p on p.id = r.person $$;
-- Retirees and the hours recorded for them this month and last. Work for another covered employer isn't known here.
create function _retiree_rows() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', h.person, 'title', p.full_name, 'value', trim_scale(round(t.now_, 1)) || ' hours', 'detail', concat_ws(' · ', 'Retired ' || _gc_day(h.trs_retired_on), trim_scale(round(t.last_, 1)) || ' hours last month'), 'open', jsonb_build_object('screen', 'Service records', 'ref', h.person),
      'status', case when greatest(t.now_, t.last_) > cap then 'Over the hours' when t.now_ > cap * 0.8 then 'Close to the hours' end, 'tone', case when greatest(t.now_, t.last_) > cap then 'bad' when t.now_ > cap * 0.8 then 'warn' end)) order by t.now_ desc, p.full_name)
    from hr_employees h join people p on p.id = h.person cross join (select hr_setting_int('hr_retiree_month_hours', 92) cap, date_trunc('month', _gov_today())::date m) k
    cross join lateral (select coalesce(sum((d ->> 'hours')::numeric) filter (where (d ->> 'day')::date >= k.m), 0) now_, coalesce(sum((d ->> 'hours')::numeric) filter (where (d ->> 'day')::date < k.m), 0) last_
       from timesheets s cross join lateral jsonb_array_elements(s.days) d where s.person = h.person and s.week_start >= k.m - 38 and (d ->> 'day')::date >= (k.m - interval '1 month')::date) t
   where h.org_id = current_org() and h.trs_retired_on is not null and h.status <> 'Terminated' $$;
create function people_service_records_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); q text := lower(trim(coalesce(p_args ->> 'q', ''))); p people; h hr_employees; c record; may boolean := _hr_at_least(1); chk boolean := _hr_at_least(2); blank_ service_years; f int := hr_setting_int('hr_service_full_days', 90); hf int := hr_setting_int('hr_service_half_days', 180); yr text; ret jsonb; waiting int; ours int;
begin
  if not _hr_sees() then return null; end if;
  if p_args ->> 'ref' is not null then
    select x.* into p from people x join hr_employees e on e.person = x.id where x.id::text = p_args ->> 'ref';
    if p.id is null then return null; end if;
    select * into h from hr_employees where person = p.id; select * into c from _service_credit(p.id);
    select school_year into yr from work_calendars w where w.org_id = current_org() and w.id = _hr_person_calendar(p.id, least(coalesce(h.last_day, _gov_today()), _gov_today()));
    may := may and p.id <> me; chk := chk and p.id <> me;
    return jsonb_build_object('title', p.full_name, 'intro', 'The years they have worked, here and elsewhere. A year counts once a second person has checked it.', 'private', true, 'back', jsonb_build_object('screen', 'Service records', 'label', 'All service records'),
      'tiles', jsonb_build_array(_gc_tile('Years counted', trim_scale(coalesce(c.years, 0))::text), _gc_tile('Waiting for a second person', coalesce(c.waiting, 0)::text, case when c.waiting > 0 then 'warn' end), _gc_tile('First hired here', _gc_day(h.first_hired), null, case when h.first_hired <> h.hire_date then 'Came back ' || _gc_day(h.hire_date) end), _gc_tile('Retired from TRS', coalesce(_gc_day(h.trs_retired_on), 'No'))),
      'actions', jsonb_build_array(_gc_print('Print the record', 'service_record_paper', jsonb_build_object('p_person', p.id)))
        || case when may then jsonb_build_array(_gc_a('add', 'Add a year', 'save_service_year', jsonb_build_object('p_id', null, 'p_person', p.id), _service_fields(blank_), '{"done":"{say}","style":"primary"}'),
             _gc_a('ask', 'Ask for or send a record', 'save_service_request', jsonb_build_object('p_id', null, 'p_person', p.id), jsonb_build_array(_gc_f('p_way', 'Which way', 'choice', true, null, '{"options":[{"value":"Ask for it","label":"We asked their old district"},{"value":"Send it","label":"A new district asked us"}]}'), _gc_f('p_district', 'District', 'text', true), _gc_f('p_contact', 'Who to reach there'), _gc_f('p_asked_on', 'Day it was asked for', 'date', true, _gov_today()::text), _gc_f('p_note', 'Note')), '{"done":"Saved."}')) else '[]'::jsonb end
        || case when may and yr is not null then jsonb_build_array(_gc_a('ours', 'Add our own ' || yr, 'close_service_year', jsonb_build_object('p_year', yr, 'p_person', p.id), '[]', jsonb_build_object('confirm', format('Add %s from our own records, up to %s?', yr, coalesce(_gc_day(h.last_day), 'today')), 'done', '{say}'))) else '[]'::jsonb end
        || case when chk and c.waiting > 0 then jsonb_build_array(_gc_a('all', 'I checked them all', 'verify_service_years', jsonb_build_object('p_person', p.id), '[]', '{"confirm":"Did you compare every waiting year with the record it came from?","done":"{say}"}')) else '[]'::jsonb end
        || case when chk then jsonb_build_array(_gc_a('gave', 'Record that you gave a copy', 'issue_service_record', jsonb_build_object('p_person', p.id), jsonb_build_array(_gc_f('p_given_to', 'Who got it', 'text', true, null, '{"help":"The person, or the district that asked."}')), '{"intro":"Print it and have it signed first. This keeps what the copy said.","done":"Saved."}'),
             _gc_a('retiree', 'TRS retiree', 'set_retiree', jsonb_build_object('p_person', p.id), jsonb_build_array(_gc_f('p_retired_on', 'Day they retired', 'date', false, h.trs_retired_on::text, '{"help":"Leave it empty if they aren''t a retiree."}')), '{"done":"Saved."}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Years', (select jsonb_agg(_gc_row(jsonb_build_object('id', s.id, 'title', s.school_year || ', ' || s.employer, 'detail', concat_ws(' · ', s.position, trim_scale(s.percent_day) || '% of the day', trim_scale(s.days) || ' days'),
          'status', case when s.verified_at is null then 'Not checked' when coalesce(z.c, false) then 'Counts' when z.c is null then 'Decide by hand' else 'Doesn''t count' end, 'tone', case when s.verified_at is null then 'warn' when z.c then 'ok' when z.c is null then 'warn' end,
          'facts', jsonb_build_array(jsonb_build_array('Dates', case when s.first_day is not null then _gc_day(s.first_day) || ' to ' || coalesce(_gc_day(s.last_day), 'now') end), jsonb_build_array('County and state', concat_ws(', ', s.county, s.state)), jsonb_build_array('State sick leave', case when num_nonnulls(s.sick_before, s.sick_earned, s.sick_used) > 0 then trim_scale(coalesce(s.sick_before, 0) + coalesce(s.sick_earned, 0) - coalesce(s.sick_used, 0)) || ' at the end' end),
            jsonb_build_array('State personal leave', case when num_nonnulls(s.personal_before, s.personal_earned, s.personal_used) > 0 then trim_scale(coalesce(s.personal_before, 0) + coalesce(s.personal_earned, 0) - coalesce(s.personal_used, 0)) || ' at the end' end), jsonb_build_array('Decided by hand', s.decision || ': ' || s.decision_why), jsonb_build_array('Where it came from', concat_ws(', ', s.source, _time_name(s.entered_by), _gc_day((s.entered_at at time zone _tz())::date))),
            jsonb_build_array('Checked by', concat_ws(', ', _time_name(s.verified_by), _gc_day((s.verified_at at time zone _tz())::date))), jsonb_build_array('Changed', case when jsonb_array_length(s.was) > 0 then _n_words(jsonb_array_length(s.was), 'time', 'times') end), jsonb_build_array('Note', s.note)),
          'actions', case when chk and s.verified_at is null and s.entered_by is distinct from me then jsonb_build_array(_gc_a('ok', 'I checked it', 'verify_service_years', jsonb_build_object('p_id', s.id), '[]', '{"done":"{say}"}')) else '[]'::jsonb end || case when may then jsonb_build_array(_gc_a('edit', 'Change it', 'save_service_year', jsonb_build_object('p_id', s.id, 'p_person', p.id), _service_fields(s), '{"done":"{say}"}'),
            _gc_a('off', 'Take it off', 'remove_service_year', jsonb_build_object('p_id', s.id), jsonb_build_array(_gc_f('p_why', 'Why', 'text', true)), '{"style":"destructive","done":"Removed."}')) else '[]'::jsonb end)) order by s.school_year desc, s.employer)
        from service_years s cross join lateral (select case s.decision when 'Count' then true when 'Do not count' then false else case when s.kind <> 'Work experience' then _service_year_counts(s.school_year, s.percent_day, s.days, f, hf) end end c) z where s.person = p.id), 'No years yet. Add them from the record their last district sent.', jsonb_build_object('footer', format('Since 1998-1999 a year takes %s days at the whole day, or %s at half the day or more.', f, hf))),
        _gc_sec('Asked for or sent', _request_rows(p.id), 'Nothing yet.'), _gc_sec('Copies given', (select jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', i.given_to, 'detail', concat_ws(' · ', _gc_when(i.issued_at), _time_name(i.issued_by)), 'value', trim_scale(i.years) || ' years')) order by i.issued_at desc) from service_records_issued i where i.person = p.id), 'No copy has been given.')));
  end if;
  select count(*), count(*) filter (where source = 'Our own records') into waiting, ours from service_years where org_id = current_org() and verified_at is null;
  select school_year into yr from work_calendars where org_id = current_org() group by school_year having min(last_day) <= _gov_today() order by school_year desc limit 1;
  ret := _retiree_rows();
  return jsonb_build_object('intro', 'Where each person has worked, and how many years count for pay.', 'private', true, 'search', jsonb_build_object('prompt', 'Find an employee by name or ID', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('Employees with a record', _sc_int((select count(distinct s.person) from service_years s join hr_employees e on e.person = s.person and e.status <> 'Terminated' where s.org_id = current_org())), null, 'of ' || _sc_int((select count(*) from hr_employees where org_id = current_org() and status <> 'Terminated'))),
      _gc_tile('Years waiting for a second person', _sc_int(waiting), case when waiting > 0 then 'warn' end), _gc_tile('Records asked for', _sc_int((select count(*) from service_requests where org_id = current_org() and closed_on is null))), _gc_tile('Retirees working', coalesce(jsonb_array_length(ret), 0)::text)),
    'actions', case when _hr_at_least(3) and yr is not null then jsonb_build_array(_gc_a('close', 'Add ' || yr || ' for everyone', 'close_service_year', jsonb_build_object('p_year', yr), '[]', jsonb_build_object('confirm', format('Add %s to every employee''s record, from positions, work calendars and leave? A second person checks it before it counts.', yr), 'done', '{say}'))) else '[]'::jsonb end
      || case when chk and ours > 0 then (select jsonb_agg(_gc_a('ok-' || z.school_year, 'I checked our own ' || z.school_year, 'verify_service_years', jsonb_build_object('p_year', z.school_year), '[]', jsonb_build_object('confirm', format('Mark %s from our own records as checked? Open a few people first.', _n_words(z.n, 'year', 'years')), 'done', '{say}'))) from (select school_year, count(*) n from service_years where org_id = current_org() and verified_at is null and source = 'Our own records' group by 1 order by 1 desc limit 2) z) else '[]'::jsonb end,
    'sections', case when q <> '' then jsonb_build_array(_gc_sec('Employees', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.full_name, 'detail', concat_ws(' · ', z.employee_id, z.title), 'value', trim_scale(coalesce(c2.years, 0)) || ' years', 'status', case when c2.waiting > 0 then c2.waiting || ' waiting' end, 'tone', case when c2.waiting > 0 then 'warn' end, 'open', jsonb_build_object('screen', 'Service records', 'ref', z.id))) order by z.full_name)
          from (select x.id, x.full_name, x.employee_id, x.title from people x join hr_employees e on e.person = x.id where x.org_id = current_org() and (lower(x.full_name) like '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%' or lower(x.employee_id) = q) order by x.full_name limit 50) z left join lateral _service_credit(z.id) c2 on true), 'No employee matches that.')) else '[]'::jsonb end
      || jsonb_build_array(_gc_sec('Waiting for a second person', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.person, 'title', z.full_name, 'detail', concat_ws(' · ', z.employers, 'Entered by ' || z.by_), 'value', _n_words(z.n, 'year', 'years'), 'open', jsonb_build_object('screen', 'Service records', 'ref', z.person))) order by z.since, z.full_name)
          from (select s.person, x.full_name, string_agg(distinct s.employer, ', ') employers, min(_time_name(s.entered_by)) by_, count(*) n, min(s.entered_at) since from (select * from service_years where org_id = current_org() and verified_at is null order by entered_at limit 400) s join people x on x.id = s.person group by s.person, x.full_name order by min(s.entered_at), x.full_name limit 50) z), 'Every year has been checked.', case when waiting > 400 then jsonb_build_object('footer', 'These are the oldest. Find a person above to see theirs.') else '{}'::jsonb end),
        _gc_sec('Asked for or sent', _request_rows(), 'No record is out.'), _gc_sec('Retirees working here', ret, 'Nobody is marked as a retiree.', jsonb_build_object('footer', format('Past %s hours in a month, check with TRS before they work more. Work for another covered employer counts too, and isn''t known here.', hr_setting_int('hr_retiree_month_hours', 92))))));
end $$;

-- ---------------------------------------------------------------- a file of years
create function people_service_year_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where employee_id = _cell(p_args, 'employee_id') and level between 1 and 5 order by active desc limit 1); r jsonb;
begin
  if who is null then return jsonb_build_object('allowed', false, 'reason', format('No employee has the ID %s.', _cell(p_args, 'employee_id'))); end if;
  r := save_service_year((select id from service_years where person = who and school_year = _cell(p_args, 'school_year') and kind = coalesce(_cell(p_args, 'kind'), 'Another district') and lower(employer) = lower(coalesce(_cell(p_args, 'employer'), _district_name())) and lower(coalesce(position, '')) = lower(coalesce(_cell(p_args, 'position'), '')) and verified_at is null),
    who, jsonb_strip_nulls(jsonb_build_object('school_year', _cell(p_args, 'school_year'), 'kind', _cell(p_args, 'kind'), 'employer', _cell(p_args, 'employer'), 'position', _cell(p_args, 'position'), 'county', _cell(p_args, 'county'), 'state', _cell(p_args, 'state'), 'percent_day', _cell(p_args, 'percent_day'), 'days', _cell(p_args, 'days'), 'first_day', _cell(p_args, 'first_day'), 'last_day', _cell(p_args, 'last_day'),
      'sick_before', _cell(p_args, 'sick_before'), 'sick_earned', _cell(p_args, 'sick_earned'), 'sick_used', _cell(p_args, 'sick_used'), 'personal_before', _cell(p_args, 'personal_before'), 'personal_earned', _cell(p_args, 'personal_earned'), 'personal_used', _cell(p_args, 'personal_used'), 'note', _cell(p_args, 'note'))));
  return case when (r ->> 'allowed')::boolean then r || jsonb_build_object('said', _cell(p_args, 'employee_id') || ', ' || _cell(p_args, 'school_year') || ', waiting for a second person') else r end;
end $$;
select _register_provider('screen', 'people.service_records', 'people', 'people_service_records_screen(jsonb)', 'hr/Service records');
select _register_provider('import_row', 'people.service_years', 'people', 'people_service_year_row(jsonb)', 'service_years');
revoke all on function _hr_sees(), _service_credit(uuid), _year_worked(text, uuid, date), _years_credited(uuid), _district_name(), _service_blocks(uuid), _service_fields(service_years), _request_rows(uuid), _retiree_rows(), people_service_records_screen(jsonb), people_service_year_row(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
