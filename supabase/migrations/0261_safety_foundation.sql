-- 0261 Safety and Security Stack, phase 1: the foundation (docs/work-orders/2026-12-17-safety.md; design in
-- docs/design/safety.md; sources in docs/knowledge-base/safety/). Module `safety`, department Safety and Security.
--
-- What this is: every dated duty Texas puts on a campus or the district, as a task with an owner, a due day, the
-- source it comes from and what proves it was done. Nothing here says a district has met a duty. It says what the
-- record shows.
--
-- Rules of the stack, set here:
--   * Safety and Security staff see every campus. A principal or assistant principal sees and works their own
--     campus and no other. The superintendent reads everything and each read is written down. Other chiefs, and
--     trustees, open nothing: these records are need-to-know.
--   * Three things open only by a grant made to a person by name, for a written reason, with an end date: the
--     threat process log, restricted plan annexes and the reunification roster. The grants are kept here so the
--     later phases have one door. Holding a role in the department is not a grant.
--   * The school year and its semesters are the district's own days, kept as settings. The stack reads no other
--     stack's calendar.
--   * The weekly door inspection is not a calendar item. It is counted week by week from the inspections
--     themselves (0262), so a missed week shows as a gap and cannot be ticked afterwards.
--   * Counsel has eight open questions. Each is a setting with the design's recommendation as its default, and each
--     says so on screen until the district records that counsel has answered.
--   * Nothing is deleted. Retention periods come only from the state schedule or a statute (ss_retention, 0260).
--   * No student is named anywhere in this phase. No outside model is called anywhere in this stack.
--   * Screens read server functions, never an ss_ table.

update stack_catalog set status = 'live' where app_id = 'safety';

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.view',              'Clerk', null::int, 'Safety and Security staff see every campus''s duties, doors and drills. The threat process log is not part of this: it opens only by a grant made by name'),
  ('safety.view',              null, 5, 'The superintendent reads the Safety and Security screens, and each read is written down. Other chiefs do not: these records are need-to-know'),
  ('safety.setup',             'Manager', null, 'Safety and Security Manager and above keep each campus''s profile'),
  ('safety.calendar.manage',   'Specialist', null, 'Safety and Security Specialist and above build the year''s calendar and change a duty''s day or owner'),
  ('safety.calendar.complete', 'Clerk', null, 'Safety and Security staff mark a duty done with what proves it. A principal or assistant principal does the same for their own campus'),
  ('safety.grant.manage',      'Director', null, 'The Safety and Security Director, or the chief the department reports to, gives and ends the named grants')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, options, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Safety and Security', v.label, v.description, v.value_type, 'department:safety', v.options, null::numeric, null::numeric
  from organizations o, (values
  ('safety_year_starts', '"08-01"'::jsonb,
   'A district choice. The drill rule counts by school year and by semester (19 TAC 103.1209). The district''s own calendar says when those begin.',
   'School year starts (month-day)', 'Month and day, as 08-01. Drills and yearly duties are counted from this day.', 'text', null::jsonb),
  ('safety_second_semester_starts', '"01-01"'::jsonb,
   'A district choice. See the school year setting.',
   'Second semester starts (month-day)', 'Month and day, as 01-01. Each-semester duties are counted once before this day and once after.', 'text', null),
  ('safety_summer_starts', '"06-01"'::jsonb,
   'A district choice. Educ. Code 37.109 has the safety and security committee meet once each semester and once in the summer.',
   'Summer starts (month-day)', 'Month and day, as 06-01. The committee''s summer meeting is counted from this day to the next school year.', 'text', null),
  ('safety_audit_cycle_started', '"2026-09-01"'::jsonb,
   'From the Texas School Safety Center''s audit guidance, read December 17, 2026: the current three-year district audit cycle began September 1, 2026. Guidance, not law. Confirm with the Center.',
   'Three-year audit cycle started', 'A date, as 2026-09-01. The safety and security audit of Educ. Code 37.108(b) is due once in each three years from this day.', 'text', null),
  ('safety_counsel_confirmed', '[]'::jsonb,
   'A record the district keeps. Empty until the district''s counsel answers.',
   'Counsel questions answered', 'The questions, C1 to C8, that the district''s counsel has answered. Until a question is listed here, every screen that rests on it says counsel has not confirmed the default.', 'list',
   '["C1","C2","C3","C4","C5","C6","C7","C8"]'),
  ('safety_threat_log_record_class', '"Education record"'::jsonb,
   'Counsel question C1, not yet answered. Default from the design''s recommendation: treat a threat process log kept outside Sentinel as an education record and keep it as Educ. Code 37.115(j-1) keeps the student record.',
   'C1. How the threat process log is treated', 'One choice until counsel answers.', 'text', '["Education record"]'),
  ('safety_threat_log_access', '"Campus team"'::jsonb,
   'Counsel question C1, not yet answered. Default from the design''s recommendation: limit the log to the campus''s own threat assessment team, each by a named grant.',
   'C1. Who may open the threat process log', 'One choice until counsel answers.', 'text', '["Campus team"]'),
  ('safety_retention_action', '"Keep everything"'::jsonb,
   'Counsel question C2, not yet answered. Default from the design''s recommendation: delete nothing. The state schedule has no series for weekly door inspections, drills other than fire drills, audits, state findings or corrective actions.',
   'C2. What happens when a retention period ends', 'One choice until counsel answers. Nothing in this stack deletes a record.', 'text', '["Keep everything"]'),
  ('safety_confidential_kinds', '["Audits","Plans","Site plans","Door registers","Findings"]'::jsonb,
   'Counsel question C3, not yet answered. Default from the design''s recommendation. Gov. Code 418.177 and 418.181 were not read for this build.',
   'C3. Records marked security confidential', 'Each kind listed is stamped security confidential on screen and in every export.', 'list',
   '["Audits","Plans","Site plans","Door registers","Findings","Drills","Equipment","Events"]'),
  ('safety_public_request_route', '"Records officer"'::jsonb,
   'Counsel question C3, not yet answered. Default from the design''s recommendation: every public request for a safety record goes to the district''s records officer.',
   'C3. Where a public request goes', 'One choice until counsel answers.', 'text', '["Records officer"]'),
  ('safety_committee_notice', '"As the board posts notice"'::jsonb,
   'Counsel question C4, not yet answered. Default from the design''s recommendation: post notice as the board does, mark each agenda item open or closed, and keep closed material out of the public packet.',
   'C4. How committee meetings are noticed', 'One choice until counsel answers.', 'text', '["As the board posts notice"]'),
  ('safety_police_records', '"Kept out"'::jsonb,
   'Counsel question C5, not yet answered. Default from the design''s recommendation: records a district police department or a school resource officer makes stay with that unit.',
   'C5. Law enforcement unit records', 'One choice until counsel answers. Officers use the stack for site plans, drills and events only.', 'text', '["Kept out"]'),
  ('safety_site_plan_storage', 'true'::jsonb,
   'Counsel question C6, not yet answered. Default from the design''s recommendation: a district can switch site plan storage off until counsel confirms a hosted system may hold them.',
   'C6. Store site plans here', 'Off: the stack keeps only that a site plan exists, its version and who it was shared with, and no file.', 'boolean', null),
  ('safety_drill_accommodations', '"Counts only"'::jsonb,
   'Counsel question C7, not yet answered. Default from the design''s recommendation: a drill records how many accommodations were planned for, never whose.',
   'C7. Drill accommodations', 'One choice until counsel answers. No student is named in a drill record.', 'text', '["Counts only"]'),
  ('safety_notice_templates_approved', 'false'::jsonb,
   'Counsel question C8, not yet answered. Default from the design''s recommendation: notices come from templates counsel has approved; the stack drafts and a named person sends.',
   'C8. Counsel has approved the notice templates', 'Off: every notice draft says counsel has not approved its template.', 'boolean', null)) v(key, value, basis, label, description, value_type, options)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table ss_campus_profile (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),                     -- the campus's location record
  in_use boolean not null default true,                            -- false: no duties are made for it
  near_rail boolean,                                               -- within 1,000 yards of a railroad track (37.108(a)(5)). null: not answered
  polling_place boolean,                                           -- used as a polling place (37.108(e)). null: not answered
  fire_drills_per_semester int check (fire_drills_per_semester between 0 and 12),   -- what the local fire authority asks. null: use the rule's number
  fire_authority text,                                             -- who said so
  note text,
  updated_by uuid references people(id), updated_at timestamptz,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_calendar_items (
  id uuid primary key default gen_random_uuid(),
  requirement text not null references ss_requirements(code),
  campus uuid references records(id),                              -- null: the district's duty
  year text not null,                                              -- '2026-27', or the cycle '2026-2029'
  period text not null check (period in ('Year', 'Fall', 'Spring', 'Summer', 'First half', 'Second half', 'Cycle')),
  seq int not null default 1 check (seq between 1 and 12),
  title text not null,
  starts_on date not null, due_on date not null,
  owner uuid references people(id),
  status text not null default 'Open' check (status in ('Open', 'Done', 'Not applicable')),
  done_on date, done_by uuid references people(id),
  evidence text,                                                   -- what proves it: a record here, or where the paper is
  source_kind text, source_id uuid,                                -- the record in this stack that closed it
  note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (due_on >= starts_on),
  check ((status = 'Done') = (done_on is not null)),
  check (status <> 'Done' or length(trim(coalesce(evidence, ''))) >= 5),
  check (status <> 'Not applicable' or length(trim(coalesce(note, ''))) >= 10)
);
create table ss_grants (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id),
  kind text not null check (kind in ('Threat process log', 'Restricted plan annexes', 'Reunification roster')),
  campus uuid references records(id),                              -- null: every campus
  reason text not null check (length(trim(reason)) >= 10),
  granted_by uuid not null references people(id), granted_at timestamptz not null default now(),
  ends_on date not null,
  revoked_by uuid references people(id), revoked_at timestamptz, revoke_reason text,
  sample boolean not null default false,
  check ((revoked_at is null) = (revoked_by is null))
);
create table ss_access_log (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id),
  what text not null,                                              -- the screen or record kind, never its content
  campus uuid references records(id), record uuid,
  reason text, at timestamptz not null default now()
);
select _org_table(t) from unnest(array['ss_campus_profile', 'ss_calendar_items', 'ss_grants', 'ss_access_log']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_campus_profile', 'ss_calendar_items', 'ss_grants', 'ss_access_log']::regclass[]) t;
create unique index ss_campus_profile_campus on ss_campus_profile (org_id, campus);
create unique index ss_calendar_items_one on ss_calendar_items (org_id, requirement, coalesce(campus, '00000000-0000-0000-0000-000000000000'::uuid), year, period, seq);
create index on ss_calendar_items (campus, status, due_on); create index on ss_grants (person, kind); create index on ss_access_log (at);
revoke select on ss_campus_profile, ss_calendar_items, ss_grants, ss_access_log from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'))::date
$$;
create or replace function _ss_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'safety') is null
$$;
create or replace function _ss_person(p uuid) returns text language sql stable security definer set search_path = public as $$
  select full_name from people where id = p
$$;
create or replace function _ss_int(t text) returns int language sql immutable set search_path = public as $$
  select case when t ~ '^\s*-?\d{1,6}\s*$' then trim(t)::int end
$$;
create or replace function _ss_bool(t text) returns boolean language sql immutable set search_path = public as $$
  select case when lower(trim(t)) in ('true', 'yes', 'y', '1') then true when lower(trim(t)) in ('false', 'no', 'n', '0') then false end
$$;
create or replace function _ss_date(t text) returns date language plpgsql immutable set search_path = public as $$
begin
  if t ~ '^\s*\d{4}-\d{2}-\d{2}\s*$' then return trim(t)::date; end if;
  return null;
exception when others then return null;
end $$;
create or replace function _ss_uuid(t text) returns uuid language sql immutable set search_path = public as $$
  select case when t ~* '^\s*[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\s*$' then trim(t)::uuid end
$$;
create or replace function _ss_campus_ok(p uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_units u where u.kind = 'campus' and u.location = p)
$$;
create or replace function _ss_campus_name(p uuid) returns text language sql stable security definer set search_path = public as $$
  select name from records where id = p
$$;
-- The principal of a campus: the head of its org unit, for a notice or as an owner.
create or replace function _ss_campus_head(p uuid) returns uuid language sql stable security definer set search_path = public as $$
  select u.head_person from org_units u where u.kind = 'campus' and u.location = p limit 1
$$;
-- A principal or assistant principal of this campus, or its head. Their own campus and no other.
create or replace function _ss_campus_lead(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and exists (
    select 1 from org_units u where u.kind = 'campus' and u.location = p_campus
       and (u.head_person = current_person_id()
            or exists (select 1 from role_assignments a join roles r on r.name = a.role
                        where a.person_id = current_person_id() and a.department_id = u.id and assignment_active(a)
                          and r.base in ('Principal', 'Assistant Principal'))))
     and exists (select 1 from people p where p.id = current_person_id() and p.active and p.level between 1 and 5)
$$;
-- What a campus lead may do on their own campus without a role in the department.
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record']
$$;
create or replace function _ss_sees(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _ss_can('safety.view') or _ss_campus_lead(p_campus)
$$;
-- The campuses the person may open: all of them with the department's authority, their own as a campus lead.
create or replace function _ss_my_campuses() returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(u.location order by u.name), '{}') from org_units u
   where u.kind = 'campus' and u.location is not null and (_ss_can('safety.view') or _ss_campus_lead(u.location))
$$;
-- A person named for one job at one campus (0262 names the people who walk the weekly door sweep). Nobody, here.
create or replace function _ss_named(p_action text, p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select false
$$;
-- May the person do this, at this campus? A campus lead may do the campus actions on their own campus, a person
-- named for a job at a campus may do that job there, and everyone else goes through authorize(). Either way the
-- answer is written to the audit log.
create or replace function _ss_allow(p_action text, p_campus uuid, p_creators uuid[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is not null and p_campus is not null and p_action = any (_ss_campus_actions()) and _ss_campus_lead(p_campus)
     and check_authority(me, p_action, 'safety', null, p_creators) is not null then
    if me = any (coalesce(p_creators, '{}')) then
      perform write_audit(p_action, 'Denied', 'No one checks their own work; campus=' || p_campus);
      return jsonb_build_object('allowed', false, 'reason', 'No one checks their own work. Ask someone else to do this.');
    end if;
    perform write_audit(p_action, 'Allowed', 'campus lead; campus=' || p_campus);
    return jsonb_build_object('allowed', true, 'reason', null);
  end if;
  if me is not null and p_campus is not null and _ss_named(p_action, p_campus) and not (me = any (coalesce(p_creators, '{}')))
     and check_authority(me, p_action, 'safety', null, p_creators) is not null then
    perform write_audit(p_action, 'Allowed', 'named for this at the campus; campus=' || p_campus);
    return jsonb_build_object('allowed', true, 'reason', null);
  end if;
  return authorize(p_action, 'safety', null, p_creators);
end $$;
-- A read by the superintendent's standing, not by a role in the department or at the campus, is written down.
create or replace function _ss_note_read(p_what text, p_campus uuid default null, p_record uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce((select level from people where id = me), 0) < 5 then return; end if;
  if exists (select 1 from role_assignments a where a.person_id = me and a.department_id = 'safety' and assignment_active(a)) then return; end if;
  insert into ss_access_log (person, what, campus, record) values (me, p_what, p_campus, p_record);
end $$;
-- An item in what was read (0260), with its source, the day read and what to confirm.
create or replace function _ss_rule(p_code text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('code', r.code, 'standing', r.standing, 'cite', r.cite, 'citation', s.citation, 'label', r.label, 'asks', r.asks,
           'confirm', r.confirm, 'read_on', s.read_on, 'url', s.url)
    from ss_requirements r join ss_sources s on s.id = r.source where r.code = p_code
$$;
-- A counsel question is confirmed once the district lists it.
create or replace function _ss_counsel_ok(p_c text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(_setting('safety_counsel_confirmed') ? p_c, false)
$$;
-- Is this kind of record stamped security confidential (counsel question C3)?
create or replace function _ss_confidential(p_kind text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(_setting('safety_confidential_kinds') ? p_kind, true)
$$;
create or replace function _ss_stamp(p_kind text) returns jsonb language sql stable security definer set search_path = public as $$
  select case when _ss_confidential(p_kind) then jsonb_build_object('label', 'Security confidential',
    'says', 'Do not release. Send every public request to the district''s ' || lower(coalesce(_setting('safety_public_request_route') #>> '{}', 'Records officer')) || '.',
    'counsel', case when _ss_counsel_ok('C3') then null else 'Counsel has not confirmed which records may be withheld (question C3). This is the default.' end) end
$$;
-- Does the person hold a named grant of this kind, for this campus, today?
create or replace function _ss_has_grant(p_kind text, p_campus uuid default null) returns boolean language sql stable security definer set search_path = public as $$
  select current_person_id() is not null and exists (
    select 1 from ss_grants g where g.person = current_person_id() and g.kind = p_kind and g.revoked_at is null and g.ends_on >= _ss_today()
       and (g.campus is null or g.campus = p_campus))
$$;

-- ---- the school year
create or replace function _ss_md(p_key text, p_default text) returns text language sql stable security definer set search_path = public as $$
  select case when v ~ '^(0[1-9]|1[0-2])-(0[1-9]|1[0-9]|2[0-8])$' then v else p_default end from (select (select value #>> '{}' from settings where key = p_key) as v) s
$$;
create or replace function _ss_on(p_year int, p_md text) returns date language sql immutable set search_path = public as $$
  select make_date(p_year, split_part(p_md, '-', 1)::int, split_part(p_md, '-', 2)::int)
$$;
create or replace function _ss_after(p_day date, p_md text) returns date language sql immutable set search_path = public as $$
  select case when _ss_on(extract(year from p_day)::int, p_md) > p_day then _ss_on(extract(year from p_day)::int, p_md) else _ss_on(extract(year from p_day)::int + 1, p_md) end
$$;
create or replace function _ss_year_start(p_day date) returns date language sql stable security definer set search_path = public as $$
  select case when p_day >= _ss_on(y, md) then _ss_on(y, md) else _ss_on(y - 1, md) end
    from (select extract(year from p_day)::int as y, _ss_md('safety_year_starts', '08-01') as md) s
$$;
create or replace function _ss_year_label(p_start date) returns text language sql immutable set search_path = public as $$
  select extract(year from p_start)::int::text || '-' || lpad(((extract(year from p_start)::int + 1) % 100)::text, 2, '0')
$$;
-- The windows of one school year. A semester that the settings put outside the year collapses to the year's end.
create or replace function _ss_periods(p_start date) returns table (period text, starts_on date, ends_on date)
language sql stable security definer set search_path = public as $$
  with y as (select p_start as ys, (p_start + interval '1 year')::date as nx),
       s as (select ys, nx, least(_ss_after(ys, _ss_md('safety_second_semester_starts', '01-01')), nx - 1) as sp from y),
       t as (select ys, nx, sp, least(greatest(_ss_after(sp, _ss_md('safety_summer_starts', '06-01')), sp + 1), nx - 1) as su from s)
  select 'Year', ys, nx - 1 from t union all
  select 'Fall', ys, sp - 1 from t union all
  select 'Spring', sp, su - 1 from t union all
  select 'Summer', su, nx - 1 from t union all
  select 'First half', ys, (ys + interval '6 months')::date - 1 from t union all
  select 'Second half', (ys + interval '6 months')::date, nx - 1 from t
$$;
create or replace function _ss_term(p_day date) returns text language sql stable security definer set search_path = public as $$
  select p.period from _ss_periods(_ss_year_start(p_day)) p where p.period in ('Fall', 'Spring', 'Summer') and p_day between p.starts_on and p.ends_on limit 1
$$;
-- The three-year audit cycle that holds a day.
create or replace function _ss_cycle(p_day date) returns table (starts_on date, ends_on date) language sql stable security definer set search_path = public as $$
  with c as (select coalesce(_ss_date(_setting('safety_audit_cycle_started') #>> '{}'), date '2026-09-01') as c0),
       k as (select c0, greatest(0, floor(extract(epoch from (p_day::timestamp - c0::timestamp)) / 86400 / 365.25 / 3)::int) as n from c)
  select (c0 + make_interval(years => 3 * n))::date, (c0 + make_interval(years => 3 * (n + 1)))::date - 1 from k
$$;
revoke all on function _ss_today(), _ss_can(text), _ss_person(uuid), _ss_campus_ok(uuid), _ss_campus_name(uuid), _ss_campus_head(uuid), _ss_campus_lead(uuid), _ss_named(text, uuid),
  _ss_sees(uuid), _ss_my_campuses(), _ss_allow(text, uuid, uuid[]), _ss_note_read(text, uuid, uuid), _ss_rule(text), _ss_counsel_ok(text), _ss_confidential(text),
  _ss_stamp(text), _ss_has_grant(text, uuid), _ss_md(text, text), _ss_year_start(date), _ss_periods(date), _ss_term(date), _ss_cycle(date) from public, anon, authenticated;

-- ------------------------------------------------------------------ campus profile
-- p_fields: in_use, near_rail, polling_place, fire_drills_per_semester, fire_authority, note. Saving replaces every field.
create or replace function ss_save_campus_profile(p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.setup', 'safety'); f jsonb := coalesce(p_fields, '{}'); n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _ss_campus_ok(p_campus) then return refuse('safety.setup', 'No such campus.'); end if;
  n := _ss_int(f ->> 'fire_drills_per_semester');
  if nullif(trim(f ->> 'fire_drills_per_semester'), '') is not null and (n is null or n not between 0 and 12) then
    return refuse('safety.setup', 'Fire drills each semester is a whole number from 0 to 12, or blank to use the rule''s number.'); end if;
  if n is not null and length(trim(coalesce(f ->> 'fire_authority', ''))) < 3 then
    return refuse('safety.setup', 'Say which fire authority set the number of fire drills.'); end if;
  insert into ss_campus_profile (campus, in_use, near_rail, polling_place, fire_drills_per_semester, fire_authority, note, updated_by, updated_at, created_by)
  values (p_campus, coalesce(_ss_bool(f ->> 'in_use'), true), _ss_bool(f ->> 'near_rail'), _ss_bool(f ->> 'polling_place'), n,
          nullif(trim(f ->> 'fire_authority'), ''), nullif(trim(f ->> 'note'), ''), current_person_id(), now(), current_person_id())
  on conflict (org_id, campus) do update set in_use = excluded.in_use, near_rail = excluded.near_rail, polling_place = excluded.polling_place,
    fire_drills_per_semester = excluded.fire_drills_per_semester, fire_authority = excluded.fire_authority, note = excluded.note,
    updated_by = excluded.updated_by, updated_at = excluded.updated_at;
  return a || jsonb_build_object('campus', p_campus);
end $$;

-- The campuses the person may open, each with its profile.
create or replace function ss_campuses() returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 and not _ss_can('safety.view') then return null; end if;
  perform _ss_note_read('Campuses');
  return jsonb_build_object('can_setup', _ss_can('safety.setup'),
    'campuses', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location), 'principal', _ss_person(u.head_person),
        'in_use', coalesce(p.in_use, true), 'near_rail', p.near_rail, 'polling_place', p.polling_place,
        'fire_drills_per_semester', p.fire_drills_per_semester, 'fire_authority', p.fire_authority, 'note', p.note,
        'profile_saved', p.id is not null) order by _ss_campus_name(u.location))
      from org_units u left join ss_campus_profile p on p.campus = u.location
     where u.kind = 'campus' and u.location = any (mine)), '[]'),
    'rules', jsonb_build_object('rail', _ss_rule('plan.rail'), 'polling', _ss_rule('plan.polling'), 'fire', _ss_rule('drill.fire')));
end $$;

-- ------------------------------------------------------------------ the calendar
-- Builds the year's dated duties from what was read: one item for each time a rule asks, for each campus in use or
-- once for the district. Running it again adds what is missing and changes nothing that is there.
create or replace function _ss_build_calendar(p_day date) returns int
language plpgsql security definer set search_path = public as $$
declare d date := coalesce(p_day, _ss_today()); ys date; yl text;
        r ss_requirements; c record; p record; n int; i int; added int := 0; one int; cy record; dept_head uuid;
begin
  ys := _ss_year_start(d); yl := _ss_year_label(ys);
  select head_person into dept_head from org_units where id = 'safety';
  for r in select * from ss_requirements where cadence is not null and cadence <> 'Each week' order by sort loop
    for c in select u.location as campus, u.head_person as head, pr.fire_drills_per_semester as fire
               from org_units u left join ss_campus_profile pr on pr.campus = u.location
              where r.scope = 'Campus' and u.kind = 'campus' and u.location is not null and coalesce(pr.in_use, true)
             union all select null::uuid, dept_head, null::int where r.scope = 'District' loop
      n := case when r.code = 'drill.fire' and c.fire is not null then c.fire else r.times end;
      if r.cadence = 'Every three years' then
        select * into cy from _ss_cycle(d);
        insert into ss_calendar_items (requirement, campus, year, period, seq, title, starts_on, due_on, owner, created_by)
        values (r.code, c.campus, extract(year from cy.starts_on)::int::text || '-' || extract(year from cy.ends_on)::int::text, 'Cycle', 1, r.label, cy.starts_on, cy.ends_on, c.head, current_person_id())
        on conflict do nothing;
        get diagnostics one = row_count; added := added + one;
      else
        for p in select * from _ss_periods(ys) q where q.period = any (case r.cadence
                   when 'Each school year' then array['Year'] when 'Each semester' then array['Fall', 'Spring']
                   when 'Each semester and summer' then array['Fall', 'Spring', 'Summer'] when 'Twice a year' then array['First half', 'Second half'] end) loop
          for i in 1 .. n loop
            insert into ss_calendar_items (requirement, campus, year, period, seq, title, starts_on, due_on, owner, created_by)
            values (r.code, c.campus, yl, p.period, i, r.label || case when n > 1 then ' (' || i || ' of ' || n || ')' else '' end, p.starts_on, p.ends_on, c.head, current_person_id())
            on conflict do nothing;
            get diagnostics one = row_count; added := added + one;
          end loop;
        end loop;
      end if;
    end loop;
  end loop;
  return added;
end $$;
revoke all on function _ss_build_calendar(date) from public, anon, authenticated;
create or replace function ss_build_calendar(p_day date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.calendar.manage', 'safety'); d date := coalesce(p_day, _ss_today());
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  return a || jsonb_build_object('added', _ss_build_calendar(d), 'year', _ss_year_label(_ss_year_start(d)));
end $$;

-- One item, as a screen shows it. Never says a duty is met: it says Open, Overdue, Due soon, Done or Not applicable.
create or replace function _ss_item(i ss_calendar_items) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', i.id, 'requirement', i.requirement, 'rule', _ss_rule(i.requirement), 'title', i.title,
    'campus', i.campus, 'campus_name', coalesce(_ss_campus_name(i.campus), 'District'), 'year', i.year, 'period', i.period, 'seq', i.seq,
    'starts_on', i.starts_on, 'due_on', i.due_on, 'status', i.status,
    'state', case when i.status <> 'Open' then i.status when i.due_on < _ss_today() then 'Overdue'
                  when i.due_on <= _ss_today() + 30 then 'Due soon' when i.starts_on > _ss_today() then 'Not yet open' else 'Open' end,
    'owner', i.owner, 'owner_name', _ss_person(i.owner), 'done_on', i.done_on, 'done_by', _ss_person(i.done_by),
    'evidence', i.evidence, 'from_record', i.source_kind, 'note', i.note)
$$;
revoke all on function _ss_item(ss_calendar_items) from public, anon, authenticated;

-- The calendar. p_show: 'Open' (default), 'Done', 'All'. A campus lead gets their own campus's items; the
-- district's own items open only with the department's authority.
create or replace function ss_calendar(p_campus uuid default null, p_year text default null, p_show text default 'Open') returns jsonb
language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view'); yl text := coalesce(nullif(trim(p_year), ''), _ss_year_label(_ss_year_start(_ss_today())));
begin
  if cardinality(mine) = 0 and not dept then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Calendar', p_campus);
  return jsonb_build_object('year', yl, 'today', _ss_today(), 'term', _ss_term(_ss_today()),
    'can_manage', _ss_can('safety.calendar.manage'), 'can_complete_district', _ss_can('safety.calendar.complete'),
    'years', coalesce((select jsonb_agg(distinct i.year) from ss_calendar_items i where i.period <> 'Cycle'), '[]'),
    'items', coalesce((select jsonb_agg(_ss_item(i) order by i.due_on, _ss_campus_name(i.campus) nulls first, i.title, i.seq)
      from ss_calendar_items i
     where (i.year = yl or i.period = 'Cycle')
       and (case when p_campus is not null then i.campus = p_campus else (i.campus = any (mine) or (i.campus is null and dept)) end)
       and (coalesce(p_show, 'Open') = 'All' or (coalesce(p_show, 'Open') = 'Open' and i.status = 'Open') or (p_show = 'Done' and i.status <> 'Open'))), '[]'));
end $$;

-- Mark a duty done, with the day and what proves it.
create or replace function ss_complete_item(p_id uuid, p_done_on date, p_evidence text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i ss_calendar_items; a jsonb;
begin
  select * into i from ss_calendar_items where id = p_id;
  a := _ss_allow('safety.calendar.complete', i.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.id is null then return refuse('safety.calendar.complete', 'No such item.'); end if;
  if i.status <> 'Open' then return refuse('safety.calendar.complete', 'This item is already ' || lower(i.status) || '.'); end if;
  if p_done_on is null or p_done_on > _ss_today() then return refuse('safety.calendar.complete', 'Give the day it was done. It cannot be a day that has not come.'); end if;
  if p_done_on < i.starts_on then return refuse('safety.calendar.complete', 'That day is before this item''s period began on ' || i.starts_on || '.'); end if;
  if length(trim(coalesce(p_evidence, ''))) < 5 then return refuse('safety.calendar.complete', 'Say what proves it: the record, or where the paper is kept.'); end if;
  update ss_calendar_items set status = 'Done', done_on = p_done_on, done_by = current_person_id(), evidence = trim(p_evidence),
         note = coalesce(nullif(trim(p_note), ''), note) where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

-- Change a duty's day or owner, set it aside as not applicable with the reason, or open it again.
-- p_fields: due_on, owner, status ('Open' or 'Not applicable'), note. Only what is given changes.
create or replace function ss_set_item(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.calendar.manage', 'safety'); i ss_calendar_items; f jsonb := coalesce(p_fields, '{}'); d date; o uuid; st text; nt text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from ss_calendar_items where id = p_id;
  if i.id is null then return refuse('safety.calendar.manage', 'No such item.'); end if;
  d := coalesce(_ss_date(f ->> 'due_on'), i.due_on); o := case when f ? 'owner' then _ss_uuid(f ->> 'owner') else i.owner end;
  st := coalesce(nullif(trim(f ->> 'status'), ''), i.status); nt := coalesce(nullif(trim(f ->> 'note'), ''), i.note);
  if f ? 'due_on' and _ss_date(f ->> 'due_on') is null then return refuse('safety.calendar.manage', 'Give the day as a date.'); end if;
  if d < i.starts_on then return refuse('safety.calendar.manage', 'The day cannot be before the period began on ' || i.starts_on || '.'); end if;
  if o is not null and not exists (select 1 from people where id = o and active) then return refuse('safety.calendar.manage', 'No such person.'); end if;
  if st not in ('Open', 'Not applicable') then return refuse('safety.calendar.manage', 'An item is set to Open or Not applicable here. Marking it done takes the day and what proves it.'); end if;
  if st = 'Not applicable' and length(trim(coalesce(f ->> 'note', ''))) < 10 then
    return refuse('safety.calendar.manage', 'Say why this does not apply to this campus. The reason is kept with the item.'); end if;
  update ss_calendar_items set due_on = d, owner = o, status = st, note = nt,
         done_on = case when st = 'Open' then null else done_on end, done_by = case when st = 'Open' then null else done_by end,
         evidence = case when st = 'Open' then null else evidence end, source_kind = case when st = 'Open' then null else source_kind end,
         source_id = case when st = 'Open' then null else source_id end
   where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

-- A record made elsewhere in the stack (a drill, a door check) closes the first open item it answers.
create or replace function _ss_tick(p_requirement text, p_campus uuid, p_day date, p_kind text, p_record uuid, p_evidence text) returns uuid
language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  select i.id into id_ from ss_calendar_items i
   where i.requirement = p_requirement and i.campus is not distinct from p_campus and i.status = 'Open' and p_day between i.starts_on and i.due_on
   order by i.due_on, i.seq limit 1;
  if id_ is null then return null; end if;
  update ss_calendar_items set status = 'Done', done_on = p_day, done_by = current_person_id(), evidence = p_evidence, source_kind = p_kind, source_id = p_record where id = id_;
  return id_;
end $$;
-- And opens it again when that record is taken back.
create or replace function _ss_untick(p_kind text, p_record uuid) returns void language sql security definer set search_path = public as $$
  update ss_calendar_items set status = 'Open', done_on = null, done_by = null, evidence = null, source_kind = null, source_id = null
   where source_kind = p_kind and source_id = p_record and status = 'Done'
$$;
revoke all on function _ss_tick(text, uuid, date, text, uuid, text), _ss_untick(text, uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ named grants
create or replace function ss_grant(p_person uuid, p_kind text, p_campus uuid, p_reason text, p_ends_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.grant.manage', 'safety'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_person = current_person_id() then return refuse('safety.grant.manage', 'No one gives a grant to themselves. Ask the chief the department reports to.'); end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return refuse('safety.grant.manage', 'No such person.'); end if;
  if p_kind is null or p_kind not in ('Threat process log', 'Restricted plan annexes', 'Reunification roster') then
    return refuse('safety.grant.manage', 'A grant is for the threat process log, restricted plan annexes or the reunification roster.'); end if;
  if p_campus is not null and not _ss_campus_ok(p_campus) then return refuse('safety.grant.manage', 'No such campus.'); end if;
  if p_kind = 'Threat process log' and p_campus is null then
    return refuse('safety.grant.manage', 'A grant to the threat process log names one campus. The log is limited to that campus''s team.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse('safety.grant.manage', 'Say why this person needs it. The reason is kept.'); end if;
  if p_ends_on is null or p_ends_on < _ss_today() or p_ends_on > _ss_today() + 400 then
    return refuse('safety.grant.manage', 'Give an end day, no more than 400 days from today. A grant is renewed, never open-ended.'); end if;
  insert into ss_grants (person, kind, campus, reason, granted_by, ends_on) values (p_person, p_kind, p_campus, trim(p_reason), current_person_id(), p_ends_on) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;
create or replace function ss_revoke_grant(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.grant.manage', 'safety');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('safety.grant.manage', 'Say why the grant is ending.'); end if;
  update ss_grants set revoked_by = current_person_id(), revoked_at = now(), revoke_reason = trim(p_reason) where id = p_id and revoked_at is null;
  if not found then return refuse('safety.grant.manage', 'No such grant, or it has already ended.'); end if;
  return a || jsonb_build_object('id', p_id);
end $$;
-- The grants and who gave them, and the superintendent's reads. For the people who give grants, and each person's own.
create or replace function ss_grants() returns jsonb language plpgsql security definer set search_path = public as $$
declare mgr boolean := _ss_can('safety.grant.manage'); me uuid := current_person_id();
begin
  if not mgr and not exists (select 1 from ss_grants where person = me) then return null; end if;
  return jsonb_build_object('can_manage', mgr, 'today', _ss_today(),
    'grants', coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'person', g.person, 'person_name', _ss_person(g.person), 'kind', g.kind,
        'campus', g.campus, 'campus_name', coalesce(_ss_campus_name(g.campus), 'Every campus'), 'reason', g.reason,
        'granted_by', _ss_person(g.granted_by), 'granted_on', (g.granted_at at time zone 'America/Chicago')::date, 'ends_on', g.ends_on,
        'state', case when g.revoked_at is not null then 'Ended' when g.ends_on < _ss_today() then 'Lapsed' when g.ends_on <= _ss_today() + 30 then 'Ends soon' else 'Active' end,
        'ended_by', _ss_person(g.revoked_by), 'end_reason', g.revoke_reason) order by g.revoked_at nulls first, g.ends_on)
      from ss_grants g where mgr or g.person = me), '[]'),
    'reads', case when mgr then coalesce((select jsonb_agg(jsonb_build_object('person', _ss_person(l.person), 'what', l.what,
        'campus_name', _ss_campus_name(l.campus), 'at', l.at) order by l.at desc)
      from (select * from ss_access_log order by at desc limit 200) l), '[]') end);
end $$;

-- ------------------------------------------------------------------ what was read, and counsel's questions
create or replace function ss_rules() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ss_can('safety.view') and cardinality(_ss_my_campuses()) = 0 then return null; end if;
  return jsonb_build_object(
    'note', 'What each source says, as read for this build. Statutes were read from an unofficial copy last verified May 26, 2025. Law, rule and guidance are kept apart. Nothing here is legal advice.',
    'sources', (select jsonb_agg(jsonb_build_object('id', s.id, 'citation', s.citation, 'title', s.title, 'kind', s.kind, 'url', s.url,
        'read_on', s.read_on, 'read', s.read, 'says', s.says) order by s.sort) from ss_sources s),
    'topics', (select jsonb_agg(jsonb_build_object('topic', t.topic, 'items', t.items) order by t.first)
      from (select r.topic, min(r.sort) as first, jsonb_agg(jsonb_build_object('code', r.code, 'standing', r.standing, 'cite', r.cite, 'citation', s.citation,
              'label', r.label, 'asks', r.asks, 'cadence', r.cadence, 'times', r.times, 'scope', r.scope, 'confirm', r.confirm, 'read_on', s.read_on, 'url', s.url) order by r.sort) as items
              from ss_requirements r join ss_sources s on s.id = r.source group by r.topic) t),
    'retention', (select jsonb_agg(jsonb_build_object('record', x.record, 'what', x.what, 'series', x.series_number, 'period', x.period, 'basis', x.basis) order by x.sort) from ss_retention x),
    'retention_action', _setting('safety_retention_action') #>> '{}');
end $$;

-- Counsel's eight questions, the default in effect for each, and whether the district has recorded an answer.
create or replace function ss_counsel() returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _ss_can('safety.view') then return null; end if;
  return jsonb_build_object(
    'note', 'Each default is the design''s recommendation, not legal advice. It stays marked until the district records that its counsel has answered.',
    'questions', (select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'default', q.dflt,
        'settings', (select jsonb_agg(jsonb_build_object('key', s.key, 'label', s.label, 'value', s.value) order by s.key) from settings s where s.key = any (q.keys)),
        'confirmed', _ss_counsel_ok(q.id)) order by q.id)
      from (values
        ('C1', 'Is a threat process log kept outside Sentinel an education record, and must it follow the keep-until-24 rule in Educ. Code 37.115(j-1)?',
               'Treated as one. Kept with the student record''s retention and limited to the campus team.', array['safety_threat_log_record_class', 'safety_threat_log_access']),
        ('C2', 'What retention applies to records with no series in the state schedule: weekly door inspections, drills other than fire drills, audits, state findings and corrective actions?',
               'Nothing is deleted until counsel answers.', array['safety_retention_action']),
        ('C3', 'Which records may be withheld under Gov. Code 418.177 and 418.181, and is the 37.108(c-2) verification sheet the full extent of what must be released?',
               'Audits, plans, site plans, door registers and findings are marked security confidential. Every public request goes to the records officer.', array['safety_confidential_kinds', 'safety_public_request_route']),
        ('C4', 'Which committee records are public, and what may be heard in closed session?',
               'Notice is posted as the board posts it. Each agenda item is marked open or closed. Closed material stays out of the public packet.', array['safety_committee_notice']),
        ('C5', 'Are records made by a district police department or a school resource officer law enforcement unit records, and should any sit in this stack?',
               'Kept out. Officers use the stack for site plans, drills and events only.', array['safety_police_records']),
        ('C6', 'May security-sensitive records such as site plans be held in a hosted system, and does any state standard apply to that choice?',
               'Site plan storage is on, and a district can switch it off until counsel confirms.', array['safety_site_plan_storage']),
        ('C7', 'May the stack record that a student has a drill accommodation, or only a count?',
               'Counts only. No student is named in a drill record.', array['safety_drill_accommodations']),
        ('C8', 'What must parent and staff notices say after an incident or before an active threat exercise, and who approves them?',
               'The stack drafts from templates, a named person sends, and every draft says so until counsel approves the templates.', array['safety_notice_templates_approved'])
      ) q(id, question, dflt, keys)));
end $$;

-- ------------------------------------------------------------------ Today
-- One campus's open duties, soonest first. Later phases add doors and drills to the same answer.
create or replace function _ss_today_calendar(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'overdue', count(*) filter (where i.status = 'Open' and i.due_on < _ss_today()),
    'due_soon', count(*) filter (where i.status = 'Open' and i.due_on between _ss_today() and _ss_today() + 30),
    'open', count(*) filter (where i.status = 'Open'),
    'done', count(*) filter (where i.status = 'Done'),
    'next', coalesce((select jsonb_agg(_ss_item(n) order by n.due_on, n.title, n.seq) from (
        select * from ss_calendar_items x where x.campus is not distinct from p_campus and x.status = 'Open' and x.starts_on <= _ss_today()
           and (x.year = _ss_year_label(_ss_year_start(_ss_today())) or x.period = 'Cycle' or x.due_on < _ss_today())
         order by x.due_on, x.title, x.seq limit 8) n), '[]'))
    from ss_calendar_items i
   where i.campus is not distinct from p_campus and (i.year = _ss_year_label(_ss_year_start(_ss_today())) or i.period = 'Cycle' or (i.status = 'Open' and i.due_on < _ss_today()))
$$;
revoke all on function _ss_today_calendar(uuid) from public, anon, authenticated;
-- What later phases add to a campus's Today, and to the district's. Each phase replaces these and keeps what was there.
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select '{}'::jsonb
$$;
create or replace function _ss_today_district_more() returns jsonb language sql stable security definer set search_path = public as $$
  select '{}'::jsonb
$$;
revoke all on function _ss_today_more(uuid), _ss_today_district_more() from public, anon, authenticated;

create or replace function ss_today(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses(); dept boolean := _ss_can('safety.view');
begin
  if cardinality(mine) = 0 and not dept then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Today', p_campus);
  return jsonb_build_object('today', _ss_today(), 'year', _ss_year_label(_ss_year_start(_ss_today())), 'term', _ss_term(_ss_today()),
    'whole_district', dept,
    'can', jsonb_build_object('setup', _ss_can('safety.setup'), 'calendar', _ss_can('safety.calendar.manage'), 'grants', _ss_can('safety.grant.manage')),
    'calendar_built', exists (select 1 from ss_calendar_items where year = _ss_year_label(_ss_year_start(_ss_today()))),
    'counsel_open', case when dept then 8 - (select count(*) from unnest(array['C1','C2','C3','C4','C5','C6','C7','C8']) c where _ss_counsel_ok(c)) end,
    'district', case when dept and p_campus is null then _ss_today_calendar(null) end,
    'district_more', case when dept and p_campus is null then _ss_today_district_more() end,
    'campuses', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location), 'principal', _ss_person(u.head_person),
        'calendar', _ss_today_calendar(u.location)) || _ss_today_more(u.location) order by _ss_campus_name(u.location))
      from org_units u where u.kind = 'campus' and u.location = any (mine) and (p_campus is null or u.location = p_campus)), '[]'));
end $$;

-- Whether this district holds the made-up sample data, so every screen can say so.
create or replace function ss_sample() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from ss_campus_profile where sample)
      or exists (select 1 from ss_calendar_items where sample)
$$;

select _hand_functions_to_app();
