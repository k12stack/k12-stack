-- 0191 Elevate Stack, phase 4: the Texas appraisal rules, counted (docs/work-orders/2026-12-09-elevate.md; design in
-- docs/design/elevate.md, "Phase 4"). The rules are baseline rules R-TX-APR-101 on (TX-2026.12.1, migration 0190),
-- from docs/knowledge-base/legal-governance/data/appraisal_procedures.py: 19 TAC chapter 150 and Education Code
-- sections 21.351 to 21.356, read on 2026-12-09. Every number counted here is read from the baseline; none is in code.
--
-- Rules of this phase:
--   * Subchapter AA's dates and gates apply only to an appraisal under T-TESS as the State publishes it (19 TAC
--     150.1001(e)): a framework adopted from the library entry `ttess`. A pilot framework is the commissioner's to
--     time (150.1001(g)) and a local framework the district's (150.1007), so neither is counted.
--   * The rules count working days and do not define one. Elevate counts the instruction and staff days of the
--     district's instructional calendar, which is one calendar shared by every module (Core's calendar_* functions over
--     Student Records' school years and days), and says so beside every date. Where no school year covers a date,
--     nothing is counted.
--   * A date is shown and a late step is marked. Only two things are refused, because the rule makes them conditions:
--     a formal observation within two weeks of a required orientation (150.1003(d)(1), 150.1006), and sharing a T-TESS
--     summative with no observation of at least 45 minutes (150.1003(b)(4), (g)). A late step is never refused: a
--     teacher is never denied a summary, a response or a request because someone else was late.
--   * A rating changed after the summative is shared is kept beside the one it replaced, and the summative is shared
--     again (150.1003(k); 150.1004). A second appraisal is by a different appraiser (Educ. Code 21.352(c)).
--   * An evaluation is confidential (Educ. Code 21.355(a)). The office may be set to track appraisals without opening
--     them (decision P7).
--   * Not legal advice. No attorney has reviewed the readings (decision P4).

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the rules, as a register
-- Chapter 552's register (0175) read every rule with a procedure; it is the Public Information Stack's own rules only.
create or replace view pir_rules with (security_invoker = true) as
select r.data #>> '{procedure,key}' as key, r.rule_id, r.rule_name as title, r.data #>> '{procedure,kind}' as kind, r.data #>> '{procedure,who}' as who,
       case when r.verification_status = 'VERIFIED' then r.citation end as citation,
       case when r.verification_status = 'VERIFIED' then r.data #>> '{procedure,url}' end as source_url,
       r.verification_status as status,
       case when r.verification_status = 'VERIFIED' then (r.data ->> 'last_verified_date')::date end as read_on,
       (r.data #>> '{procedure,in_force_since}')::date as in_force_since,
       r.data #>> '{procedure,amended_by}' as amended_by, r.superseded_date as superseded_on,
       r.data ->> 'description' as says, r.data #>> '{procedure,note}' as note,
       coalesce(r.data #> '{procedure,params}', '{}'::jsonb) as params,
       coalesce((r.data #>> '{procedure,counted}')::boolean, false) as counted,
       (r.data #>> '{procedure,sort}')::int as sort
  from legal_rules r
 where r.baseline_version = current_legal_baseline() and r.data ? 'procedure' and 'public_information' = any(r.applicable_modules);

-- Elevate's register: the appraisal rules of the district's current baseline.
create view elv_rules with (security_invoker = true) as
select r.data #>> '{procedure,key}' as key, r.rule_id, r.rule_name as title, r.data #>> '{procedure,kind}' as kind, r.data #>> '{procedure,who}' as applies,
       r.citation, r.data #>> '{procedure,url}' as source_url, r.verification_status as status, (r.data ->> 'last_verified_date')::date as read_on,
       (r.data #>> '{procedure,in_force_since}')::date as in_force_since, r.data #>> '{procedure,amended_by}' as amended_by,
       r.data ->> 'description' as says, r.data #>> '{procedure,note}' as note,
       coalesce(r.data #> '{procedure,params}', '{}'::jsonb) as params, coalesce((r.data #>> '{procedure,counted}')::boolean, false) as counted,
       (r.data #>> '{procedure,sort}')::int as sort
  from legal_rules r
 where r.baseline_version = current_legal_baseline() and r.data ? 'procedure' and 'elevate' = any(r.applicable_modules);
revoke all on elv_rules from public, anon;
grant select on elv_rules to authenticated, k12_app;

-- One number of one rule. Null when the district's baseline has no such rule: then nothing is counted.
create or replace function _elv_param(p_key text, p_name text default 'count') returns int language sql stable security definer set search_path = public as $$
  select (params ->> p_name)::int from elv_rules where key = p_key and status = 'VERIFIED'
$$;
create or replace function _elv_rule(p_key text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('key', key, 'rule_id', rule_id, 'title', title, 'citation', citation, 'url', source_url, 'says', says, 'note', note, 'read_on', read_on) from elv_rules where key = p_key
$$;

-- The sources Elevate lists were read on 2026-12-09; say what was read and what the system takes from each.
update elv_sources set read_on = date '2026-12-09', read = 'The section in full, with its history lines, at the Legislature''s site.',
  says = case id
    when 'tec-21.351' then 'The commissioner''s recommended appraisal process. A teacher is not given an area of deficiency solely for making disciplinary referrals (a-1); the conference is diagnostic and prescriptive (d). Rules R-TX-APR in the baseline.'
    when 'tec-21.352' then 'A local system; appraisal every year or less often by written agreement; a written copy promptly; a second appraisal or a rebuttal; more observation for new teachers and those with a deficiency. Rules R-TX-APR in the baseline.'
    when 'tec-21.354' then 'Administrators other than principals are appraised every year; no district funds pay an administrator not appraised in the preceding 15 months (d). Rules R-TX-APR in the baseline.'
    when 'tec-21.3541' then 'Principals are appraised every year under the commissioner''s system or a board-adopted local one (f), (g). Rules R-TX-APR in the baseline.' end
 where id in ('tec-21.351', 'tec-21.352', 'tec-21.354', 'tec-21.3541');
update elv_sources set read_on = date '2026-12-09', url = case id when 'tac-150-aa' then 'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf'
      when 'tac-150-bb' then 'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf'
      else 'https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150dd.pdf' end,
  read = 'Each section in full, with its source note, from TEA''s copy of the rules currently in effect.',
  says = case id
    when 'tac-150-aa' then 'The T-TESS year: orientation, the calendar, the goal-setting plan, a 45-minute observation, conferences and their working-day dates, responses and second appraisals, the less-frequent option. Counted in Elevate for T-TESS appraisals (0191). Rules R-TX-APR in the baseline.'
    when 'tac-150-bb' then 'The T-PESS year: 21 indicators, five levels, at least one practice goal, campus growth, pre-evaluation, mid-year and end-of-year conferences; 150.1028 for other campus administrators. Rules R-TX-APR in the baseline.'
    else 'Designation standards: a minimum average of T-TESS Domains II and III and a minimum share of students meeting expected growth, by designation. Kept apart from appraisal. Rules R-TX-APR in the baseline.' end
 where id in ('tac-150-aa', 'tac-150-bb', 'tac-150-dd');
insert into elv_sources (id, citation, title, kind, status, applies_to, url, read_on, read, says, sort) values
 ('tec-21.353', 'Educ. Code § 21.353', 'Appraisal of teachers with extracurricular duties', 'Statute', 'In effect', 'Teachers', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', date '2026-12-09',
  'The section in full, with its history lines.', 'A teacher is appraised only on classroom teaching, not on extracurricular activities.', 14),
 ('tec-21.355', 'Educ. Code § 21.355', 'Confidentiality', 'Statute', 'In effect', 'Teachers and administrators', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', date '2026-12-09',
  'The section in full, with its history lines.', 'An evaluation is confidential and not subject to the Public Information Act. It is given to a school where the person applied, at that school''s request, and to TEA for an investigation.', 15),
 ('tec-21.356', 'Educ. Code § 21.356', 'Appraisal of counselors', 'Statute', 'In effect', 'Counselors', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm', date '2026-12-09',
  'The section in full, with its history lines.', 'The commissioner develops a counselor job description and evaluation form. The form was not read; a district enters a counselor framework as a local framework.', 16)
on conflict (id) do nothing;

-- ------------------------------------------------------------------ settings
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Elevate', v.label, v.value_type, 'department:educator_effectiveness'
  from organizations o, (values
  ('elevate_office_reads', '"track_only"'::jsonb, 'A district choice (decision P7). An evaluation is confidential (Educ. Code 21.355). "track_only" (the default): the Educator Effectiveness office assigns and tracks, and sees each appraisal''s stage and dates but not its visits, evidence or ratings. "open": the office opens an appraisal to support it.', 'What the Educator Effectiveness office may open (open, or track_only)', 'text'),
  ('elevate_less_frequent_offered', '"no"'::jsonb, '19 TAC 150.1003(l): district policy decides whether a teacher who meets the conditions may be appraised less often than every year, and how. "yes" lets the office record a less-frequent year for a teacher who agrees in writing and meets the conditions.', 'Offer less-frequent appraisal to teachers who qualify (no or yes)', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ the instructional calendar, shared by every module
-- Core. The district's instructional calendar is one calendar for every module: the school years and their days kept
-- by Student Records (school_years, school_days, 0153; capability sis.calendar.manage). Any module's server functions
-- read it through these functions; none keeps a calendar of its own. A day the calendar marks for a campus overrides
-- the district's day. A working day is a day the calendar marks for instruction or as a staff day; a holiday, a
-- closure, a weekend and a day outside every school year are not. Where no school year covers a date, nothing is
-- counted: the answer is null, never a guess.
create or replace function calendar_day_kind(p_day date, p_campus uuid default null) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select kind from school_days where day = p_day and campus = p_campus limit 1), (select kind from school_days where day = p_day and campus is null limit 1))
$$;
create or replace function calendar_add_working_days(p_from date, p_n int, p_campus uuid default null) returns date language plpgsql stable security definer set search_path = public as $$
declare d date := p_from; k int := 0; step int := case when p_n < 0 then -1 else 1 end;
begin
  if p_from is null or p_n is null then return null; end if;
  while k < abs(p_n) loop
    d := d + step;
    if not exists (select 1 from school_years y where d between y.starts_on and y.ends_on) then return null; end if;
    if calendar_day_kind(d, p_campus) in ('instruction', 'staff_day') then k := k + 1; end if;
  end loop;
  return d;
end $$;
-- The school year that overlaps a period most, with its first and last day of instruction (district-wide days).
create or replace function calendar_year_for(p_from date, p_to date) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('year', y.id, 'name', y.name, 'starts_on', y.starts_on, 'ends_on', y.ends_on, 'status', y.status,
      'first_instruction', (select min(day) from school_days d where d.year = y.id and d.campus is null and d.kind = 'instruction'),
      'last_instruction', (select max(day) from school_days d where d.year = y.id and d.campus is null and d.kind = 'instruction'),
      'instruction_days', (select count(*) from school_days d where d.year = y.id and d.campus is null and d.kind = 'instruction'),
      'staff_days', (select count(*) from school_days d where d.year = y.id and d.campus is null and d.kind = 'staff_day'))
    from school_years y where y.starts_on <= p_to and y.ends_on >= p_from
   order by least(y.ends_on, p_to) - greatest(y.starts_on, p_from) desc limit 1
$$;
revoke all on function calendar_day_kind(date, uuid), calendar_add_working_days(date, int, uuid), calendar_year_for(date, date) from public, anon, authenticated;

-- Elevate counts with the shared calendar. The only calendar fact Elevate keeps is its own: the day the appraisal
-- calendar was given to teachers (150.1003(d)).
alter table elv_cycles add column calendar_given_on date;
create or replace function _elv_cycle_year(p_cycle uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select calendar_year_for(c.starts, c.ends) from elv_cycles c where c.id = p_cycle
$$;
create or replace function _elv_working(p_from date, p_n int) returns date language sql stable security definer set search_path = public as $$
  select calendar_add_working_days(p_from, p_n)
$$;

create or replace function elevate_cycle_calendar(p_cycle uuid, p_given_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from elv_cycles where id = p_cycle) then return refuse('elevate.office.manage', 'No such cycle.'); end if;
  if p_given_on is not null and p_given_on > _elv_today() then return refuse('elevate.office.manage', 'The day the calendar was given cannot be in the future.'); end if;
  update elv_cycles set calendar_given_on = p_given_on where id = p_cycle;
  return a;
end $$;

-- ------------------------------------------------------------------ orientation, consent, the scope of a year
create table elv_orientations (
  id uuid primary key default gen_random_uuid(), employee uuid not null references people(id), framework_short text not null,
  held_on date not null, how text not null default 'Face to face' check (how in ('Face to face', 'Online', 'Other')), note text,
  recorded_by uuid references people(id), created_at timestamptz not null default now()
);
-- Written agreement, recorded by each person in their own name: observation in segments (150.1003(g)), a less-frequent
-- year (150.1003(l)). Each side is recorded once and never edited.
create table elv_consents (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id),
  kind text not null check (kind in ('Observation in segments', 'Less-frequent appraisal')),
  employee_at timestamptz, appraiser_at timestamptz, unique (evaluation, kind)
);
alter table elv_evaluations add column scope text not null default 'Full' check (scope in ('Full', 'Less frequent'));
alter table elv_conferences add column observation uuid references elv_observations(id);
alter table elv_evidence add column learned_on date;
select _org_table(t) from unnest(array['elv_orientations', 'elv_consents']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_orientations', 'elv_consents']::regclass[]) t;
create index on elv_orientations (employee);
revoke select on elv_orientations, elv_consents from authenticated;
create or replace function _elv_consent_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if (old.employee_at is not null and new.employee_at is distinct from old.employee_at) or (old.appraiser_at is not null and new.appraiser_at is distinct from old.appraiser_at) or new.evaluation <> old.evaluation or new.kind <> old.kind then
    raise exception 'A written agreement, once recorded, is not changed.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger elv_consent_keep before update on elv_consents for each row execute function _elv_consent_keep();

-- Which of the State's rulebooks an appraisal is counted by: T-TESS or T-PESS as the State publishes them. A pilot
-- or local framework is counted by none.
create or replace function _elv_rulebook(p_framework uuid) returns text language sql stable security definer set search_path = public as $$
  select case when f.library_key = 'ttess' then 'T-TESS' when f.library_key like 'tpess%' then 'T-PESS' end from elv_frameworks f where f.id = p_framework
$$;
-- A teacher needs T-TESS orientation in a year when they have never been appraised under T-TESS in this district.
-- (A change in district appraisal policy also requires one, 150.1006(a): the office records that orientation itself.)
create or replace function _elv_needs_orientation(p_evaluation uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _elv_rulebook(e.framework) = 'T-TESS' and not exists (select 1 from elv_evaluations x join elv_cycles cx on cx.id = x.cycle
      where x.employee = e.employee and x.id <> e.id and _elv_rulebook(x.framework) = 'T-TESS' and cx.starts < c.starts)
    from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.id = p_evaluation
$$;
create or replace function _elv_orientation(p_evaluation uuid) returns date language sql stable security definer set search_path = public as $$
  select max(o.held_on) from elv_evaluations e join elv_cycles c on c.id = e.cycle join elv_frameworks f on f.id = e.framework
    join elv_orientations o on o.employee = e.employee and o.framework_short = f.short and o.held_on between c.starts - 120 and c.ends
   where e.id = p_evaluation
$$;
create or replace function _elv_consented(p_evaluation uuid, p_kind text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from elv_consents where evaluation = p_evaluation and kind = p_kind and employee_at is not null and (appraiser_at is not null or p_kind = 'Less-frequent appraisal'))
$$;

create or replace function elevate_orientation_record(p_employee uuid, p_framework_short text, p_held_on date, p_how text default 'Face to face', p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare ev uuid := _elv_open_evaluation(p_employee); act text; a jsonb;
begin
  act := case when exists (select 1 from elv_evaluations where id = ev and appraiser = current_person_id()) then 'elevate.appraise' else 'elevate.office.manage' end;
  a := authorize(act, case when act = 'elevate.office.manage' then 'educator_effectiveness' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from people where id = p_employee and active) then return refuse(act, 'No such employee.'); end if;
  if not exists (select 1 from elv_frameworks where short = p_framework_short) then return refuse(act, 'Name the framework the orientation was for.'); end if;
  if p_held_on is null or p_held_on > _elv_today() then return refuse(act, 'Give the day the orientation was held. It cannot be in the future.'); end if;
  if coalesce(p_how, '') not in ('Face to face', 'Online', 'Other') then return refuse(act, 'Say how it was held.'); end if;
  insert into elv_orientations (employee, framework_short, held_on, how, note, recorded_by) values (p_employee, p_framework_short, p_held_on, p_how, nullif(trim(p_note), ''), current_person_id());
  if ev is not null then perform _elv_log(ev, 'Orientation recorded', format('%s orientation held %s (%s).', p_framework_short, p_held_on, lower(p_how))); end if;
  return a;
end $$;

-- Record one side of a written agreement. The employee and the appraiser each record their own.
create or replace function elevate_consent(p_evaluation uuid, p_kind text) returns jsonb language plpgsql security definer set search_path = public as $$
declare e elv_evaluations; me uuid := current_person_id(); act text; a jsonb;
begin
  select * into e from elv_evaluations where id = p_evaluation;
  act := case when e.employee = me then 'elevate.self' else 'elevate.appraise' end;
  a := authorize(act);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null or me not in (e.employee, e.appraiser) then return refuse(act, 'Only the employee and the appraiser record their agreement.'); end if;
  if e.status = 'Closed' then return refuse(act, 'This appraisal is closed.'); end if;
  if coalesce(p_kind, '') not in ('Observation in segments', 'Less-frequent appraisal') then return refuse(act, 'Say what is agreed.'); end if;
  if p_kind = 'Less-frequent appraisal' and me <> e.employee then return refuse(act, 'The teacher agrees in writing to a less-frequent year (19 TAC 150.1003(l)).'); end if;
  insert into elv_consents (evaluation, kind) values (p_evaluation, p_kind) on conflict (evaluation, kind) do nothing;
  if me = e.employee then update elv_consents set employee_at = coalesce(employee_at, now()) where evaluation = p_evaluation and kind = p_kind;
  else update elv_consents set appraiser_at = coalesce(appraiser_at, now()) where evaluation = p_evaluation and kind = p_kind; end if;
  perform _elv_log(p_evaluation, 'Agreement recorded', format('%s agreed in writing: %s.', case when me = e.employee then 'The employee' else 'The appraiser' end, lower(p_kind)));
  return a;
end $$;

-- Whether a teacher's last full T-TESS appraisal meets 150.1003(l). The counts come from the rule.
create or replace function _elv_less_frequent_check(p_evaluation uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare e elv_evaluations; c elv_cycles; prior uuid; pc elv_cycles; need int := _elv_param('tx.apr.less_frequent', 'dimensions_proficient'); yrs int := _elv_param('tx.apr.less_frequent', 'years');
        prof int; low int; n int; lowcount int; sp_low boolean; why text[] := '{}';
begin
  select * into e from elv_evaluations where id = p_evaluation;
  select * into c from elv_cycles where id = e.cycle;
  if need is null or yrs is null then return jsonb_build_object('ok', false, 'why', jsonb_build_array('The rule is not in the district''s baseline. Pause and confirm.')); end if;
  select x.id into prior from elv_evaluations x join elv_cycles cx on cx.id = x.cycle
   where x.employee = e.employee and x.id <> e.id and x.status = 'Closed' and x.scope = 'Full' and _elv_rulebook(x.framework) = 'T-TESS' and cx.starts < c.starts order by cx.starts desc limit 1;
  select cx.* into pc from elv_cycles cx join elv_evaluations x on x.cycle = cx.id where x.id = prior;
  if prior is null then return jsonb_build_object('ok', false, 'why', jsonb_build_array('There is no earlier full T-TESS appraisal in this district to look at.')); end if;
  select rank into prof from elv_framework_levels where framework = (select framework from elv_evaluations where id = prior) and lower(name) = 'proficient';
  select min(rank) into low from elv_framework_levels where framework = (select framework from elv_evaluations where id = prior);
  select count(*) filter (where level_rank >= prof), count(*) filter (where level_rank = low) into n, lowcount from elv_ratings r
   where r.evaluation = prior and exists (select 1 from elv_framework_items i where i.framework = (select framework from elv_evaluations where id = prior) and i.code = r.code and i.kind = 'dimension');
  sp_low := exists (select 1 from elv_ratings where evaluation = prior and code = 'SP' and level_rank = low);
  if prof is null or n < need then why := why || format('The last full appraisal (%s) rated %s dimensions proficient or higher; the rule asks for at least %s.', pc.name, coalesce(n, 0), need); end if;
  if lowcount > 0 then why := why || format('The last full appraisal rated %s dimension(s) improvement needed.', lowcount); end if;
  if sp_low then why := why || 'The last full appraisal rated student performance improvement needed.'::text; end if;
  if c.starts >= (pc.starts + make_interval(years => yrs)) then why := why || format('The last full appraisal was in %s. A full appraisal is due at least once every %s school years.', pc.name, yrs); end if;
  return jsonb_build_object('ok', cardinality(why) = 0, 'why', to_jsonb(why), 'prior', prior, 'prior_cycle', pc.name, 'rule', _elv_rule('tx.apr.less_frequent'));
end $$;

-- The office records a less-frequent year: the district offers it, the teacher agreed in writing, the conditions are met.
create or replace function elevate_scope_set(p_evaluation uuid, p_scope text, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); e elv_evaluations; chk jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if not found or e.status not in ('Assigned', 'In progress') then return refuse('elevate.office.manage', 'Only an appraisal not yet summarized can change its scope.'); end if;
  if p_scope = 'Full' then
    if length(coalesce(trim(p_reason), '')) < 5 then return refuse('elevate.office.manage', 'Say why this year is a full appraisal again.'); end if;
    update elv_evaluations set scope = 'Full' where id = p_evaluation;
    perform _elv_log(p_evaluation, 'Scope set', 'A full appraisal this year. ' || trim(p_reason));
    return a;
  end if;
  if p_scope <> 'Less frequent' then return refuse('elevate.office.manage', 'A year is full or less frequent.'); end if;
  if coalesce(_setting('elevate_less_frequent_offered') #>> '{}', 'no') <> 'yes' then return refuse('elevate.office.manage', 'The district''s setting does not offer less-frequent appraisal (19 TAC 150.1003(l): district policy decides).'); end if;
  if _elv_rulebook(e.framework) is distinct from 'T-TESS' then return refuse('elevate.office.manage', 'The less-frequent option in 19 TAC 150.1003(l) is for T-TESS. A local system follows its own adopted policy.'); end if;
  if not _elv_consented(p_evaluation, 'Less-frequent appraisal') then return refuse('elevate.office.manage', 'The teacher has not agreed in writing. The teacher records the agreement on their appraisal.'); end if;
  chk := _elv_less_frequent_check(p_evaluation);
  if not (chk ->> 'ok')::boolean then return refuse('elevate.office.manage', 'The conditions in 19 TAC 150.1003(l) are not met: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'why') x)); end if;
  update elv_evaluations set scope = 'Less frequent' where id = p_evaluation;
  perform _elv_log(p_evaluation, 'Scope set', format('A less-frequent year: the teacher agreed in writing and the full appraisal of %s meets 19 TAC 150.1003(l). This year: the goal-setting plan, student performance and a modified end-of-year conference.', chk ->> 'prior_cycle'));
  return a;
end $$;

-- ------------------------------------------------------------------ second appraisals and changed ratings
create table elv_second_appraisals (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id),
  scope text not null check (scope in ('Observation summary', 'Summative')), observation uuid references elv_observations(id),
  reason text not null check (length(trim(reason)) >= 5), requested_at timestamptz not null default now(), window_ends date, late boolean not null default false,
  second_appraiser uuid references people(id), assigned_by uuid references people(id), assigned_at timestamptz,
  result text, recorded_at timestamptz, status text not null default 'Requested' check (status in ('Requested', 'Assigned', 'Recorded')),
  check ((scope = 'Observation summary') = (observation is not null))
);
create table elv_rating_history (
  id bigserial primary key, evaluation uuid not null references elv_evaluations(id), code text not null,
  level_rank int, not_applicable boolean not null, rationale text not null, by uuid not null references people(id), at timestamptz not null,
  replaced_at timestamptz not null default now(), replaced_by uuid references people(id), basis text not null
);
select _org_table(t) from unnest(array['elv_second_appraisals', 'elv_rating_history']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_second_appraisals', 'elv_rating_history']::regclass[]) t;
create index on elv_second_appraisals (evaluation);
create index on elv_rating_history (evaluation, code);
revoke select on elv_second_appraisals, elv_rating_history from authenticated;
create trigger elv_rating_history_once before update or delete on elv_rating_history for each row execute function _elv_history_only_grows();

-- The teacher asks. A request after the window is kept and marked late; the district's written procedures decide what follows.
create or replace function elevate_second_request(p_evaluation uuid, p_observation uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.self'); e elv_evaluations; o elv_observations; sc text; base date; ends date; sid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if not found or e.employee <> current_person_id() then return refuse('elevate.self', 'No such appraisal of yours.'); end if;
  if e.status = 'Closed' then return refuse('elevate.self', 'This appraisal is closed. Ask the Educator Effectiveness office.'); end if;
  if length(coalesce(trim(p_reason), '')) < 5 then return refuse('elevate.self', 'Say what you disagree with.'); end if;
  if p_observation is not null then
    select * into o from elv_observations where id = p_observation and evaluation = p_evaluation and status = 'Shared' and in_appraisal;
    if not found then return refuse('elevate.self', 'Name a visit of this appraisal that was shared with you.'); end if;
    sc := 'Observation summary'; base := o.shared_at::date;
  else
    if e.summative_shared_at is null then return refuse('elevate.self', 'The summative has not been shared yet. You may ask about a visit''s summary.'); end if;
    sc := 'Summative'; base := e.summative_shared_at::date;
  end if;
  if exists (select 1 from elv_second_appraisals where evaluation = p_evaluation and scope = sc and observation is not distinct from p_observation) then return refuse('elevate.self', 'You have already asked for a second appraisal of this.'); end if;
  ends := _elv_working(base, _elv_param('tx.apr.second_appraisal'));
  insert into elv_second_appraisals (evaluation, scope, observation, reason, window_ends, late) values (p_evaluation, sc, p_observation, trim(p_reason), ends, ends is not null and _elv_today() > ends) returning id into sid;
  perform _elv_log(p_evaluation, 'Second appraisal requested', format('The employee asked for a second appraisal of the %s.%s', lower(sc), case when ends is not null and _elv_today() > ends then format(' Asked after the window that ended %s; kept and marked late.', ends) else '' end));
  perform _publish('elevate.second_appraisal.requested', jsonb_build_object('evaluation', p_evaluation, 'request', sid, 'scope', sc), null);
  return a || jsonb_build_object('id', sid);
end $$;

-- The office assigns a different appraiser: never the first, never the employee (Educ. Code 21.352(c)).
create or replace function elevate_second_assign(p_id uuid, p_appraiser uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); s elv_second_appraisals; e elv_evaluations; fw elv_frameworks;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from elv_second_appraisals where id = p_id;
  select * into e from elv_evaluations where id = s.evaluation;
  if s.id is null or s.status = 'Recorded' then return refuse('elevate.office.manage', 'No such open request.'); end if;
  if p_appraiser in (e.appraiser, e.employee) then return refuse('elevate.office.manage', 'A second appraisal is by a different appraiser: not the first appraiser and not the employee.'); end if;
  if not exists (select 1 from people where id = p_appraiser and active and level between 1 and 5) then return refuse('elevate.office.manage', 'No such appraiser.'); end if;
  select * into fw from elv_frameworks where id = e.framework;
  if (_setting('elevate_require_authorization') #>> '{}')::boolean and not _elv_authorized(p_appraiser, fw.short) then
    return refuse('elevate.office.manage', format('That person has no current authorization on file to appraise under %s.', fw.short)); end if;
  update elv_second_appraisals set second_appraiser = p_appraiser, assigned_by = current_person_id(), assigned_at = now(), status = 'Assigned' where id = p_id;
  perform _elv_log(e.id, 'Second appraiser assigned', format('%s is the second appraiser for the %s.', (select full_name from people where id = p_appraiser), lower(s.scope)));
  return a;
end $$;

-- A changed rating: the old one is kept beside it, and the summative goes to the employee again.
create or replace function _elv_amend(p_evaluation uuid, p_code text, p_rank int, p_rationale text, p_basis text) returns void language plpgsql security definer set search_path = public as $$
declare r elv_ratings;
begin
  select * into r from elv_ratings where evaluation = p_evaluation and code = p_code;
  if r.evaluation is not null then
    insert into elv_rating_history (evaluation, code, level_rank, not_applicable, rationale, by, at, replaced_by, basis)
      values (r.evaluation, r.code, r.level_rank, r.not_applicable, r.rationale, r."by", r.at, current_person_id(), p_basis);
  end if;
  insert into elv_ratings (evaluation, code, level_rank, not_applicable, rationale, by) values (p_evaluation, p_code, p_rank, false, trim(p_rationale), current_person_id())
  on conflict (evaluation, code) do update set level_rank = excluded.level_rank, not_applicable = false, rationale = excluded.rationale, by = excluded.by, at = now();
end $$;
revoke all on function _elv_amend(uuid, text, int, text, text) from public, anon, authenticated;

create or replace function elevate_rate_amend(p_evaluation uuid, p_code text, p_rank int, p_rationale text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); e elv_evaluations; c elv_cycles; me uuid := current_person_id(); basis text; sa elv_second_appraisals;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  select * into c from elv_cycles where id = e.cycle;
  if e.id is null then return refuse('elevate.appraise', 'No such appraisal.'); end if;
  if e.status not in ('Summative shared', 'Acknowledged') then return refuse('elevate.appraise', 'A rating is changed this way only after the summative is shared, and before the appraisal is closed.'); end if;
  if e.appraiser = me then
    basis := 'Documentation after the end-of-year conference (19 TAC 150.1003(k))';
    if _elv_today() > c.ends then return refuse('elevate.appraise', 'The contract term this cycle covers has ended (19 TAC 150.1003(k)).'); end if;
  else
    select * into sa from elv_second_appraisals where evaluation = p_evaluation and second_appraiser = me and status = 'Assigned' order by requested_at desc limit 1;
    if sa.id is null then return refuse('elevate.appraise', 'Only the appraiser, or a second appraiser assigned by the office, changes a rating.'); end if;
    basis := 'Second appraisal (19 TAC 150.1004; Educ. Code 21.352(c))';
  end if;
  if not exists (select 1 from elv_framework_items i where i.framework = e.framework and i.code = p_code and i.kind = 'dimension') and p_code not in ('SP', 'CG') then
    return refuse('elevate.appraise', 'That is not a rated part of the framework this appraisal uses.'); end if;
  if not exists (select 1 from elv_framework_levels l where l.framework = e.framework and l.rank = p_rank) then return refuse('elevate.appraise', 'That is not a performance level of this framework.'); end if;
  if length(coalesce(trim(p_rationale), '')) < 20 then return refuse('elevate.appraise', 'Write the reason for the change, pointing at the documentation.'); end if;
  perform _elv_amend(p_evaluation, p_code, p_rank, p_rationale, basis);
  update elv_evaluations set status = 'Summative shared', summative_shared_at = now(), acknowledged_at = null where id = p_evaluation;
  perform _elv_log(p_evaluation, 'Rating changed', format('%s changed after the summative was shared. %s. The earlier rating is kept; the summative was shared again.', p_code, basis));
  perform _publish('elevate.summative.shared', jsonb_build_object('evaluation', p_evaluation, 'employee', e.employee, 'again', true), null);
  return a;
end $$;

-- The second appraiser records what they found. Which rating stands is the district's written procedure (150.1004).
create or replace function elevate_second_record(p_id uuid, p_result text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); s elv_second_appraisals;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from elv_second_appraisals where id = p_id;
  if s.id is null or s.second_appraiser is distinct from current_person_id() or s.status <> 'Assigned' then return refuse('elevate.appraise', 'Only the assigned second appraiser records the result.'); end if;
  if length(coalesce(trim(p_result), '')) < 20 then return refuse('elevate.appraise', 'Write what the second appraisal found.'); end if;
  update elv_second_appraisals set result = trim(p_result), recorded_at = now(), status = 'Recorded' where id = p_id;
  perform _elv_log(s.evaluation, 'Second appraisal recorded', 'The second appraiser recorded the result. The district''s written procedures (19 TAC 150.1004) decide which rating stands; any changed rating is kept beside the earlier one.');
  return a;
end $$;

-- ------------------------------------------------------------------ the dates
-- Every date the rules set for one appraisal, with whether it was met. Counted only for T-TESS.
create or replace function _elv_status(p_due date, p_done date) returns text language sql stable security definer set search_path = public as $$
  select case when p_due is null then 'Not counted' when p_done is not null then case when p_done <= p_due then 'Met' else 'Late' end
              when _elv_today() > p_due then 'Overdue' when _elv_today() >= p_due - 3 then 'Due soon' else 'Open' end
$$;
create or replace function _elv_deadlines(p_evaluation uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare e elv_evaluations; c elv_cycles; y jsonb; first_day date; last_day date; book text; out jsonb := '[]'; o record; due date; done date; eoy date; latest date; ori date; wk int;
begin
  select * into e from elv_evaluations where id = p_evaluation;
  select * into c from elv_cycles where id = e.cycle;
  book := _elv_rulebook(e.framework);
  if book is distinct from 'T-TESS' then return out; end if;
  y := _elv_cycle_year(c.id);
  first_day := (y ->> 'first_instruction')::date; last_day := (y ->> 'last_instruction')::date;
  ori := _elv_orientation(p_evaluation);
  -- orientation, for a teacher new to T-TESS in the district
  if _elv_needs_orientation(p_evaluation) then
    wk := _elv_param('tx.apr.orientation');
    due := first_day + wk * 7 - 1;
    out := out || jsonb_build_object('key', 'tx.apr.orientation', 'what', 'T-TESS orientation', 'who', 'Office or appraiser', 'due', due, 'done', ori, 'status', _elv_status(due, ori), 'rule', _elv_rule('tx.apr.orientation'));
  end if;
  -- the goal-setting and professional development plan
  wk := _elv_param(case when _elv_needs_orientation(p_evaluation) then 'tx.apr.gspd_new' else 'tx.apr.gspd' end);
  due := case when _elv_needs_orientation(p_evaluation) then ori + wk * 7 else first_day + wk * 7 end;
  select min(agreed_at)::date into done from elv_goals where evaluation = p_evaluation and status <> 'Draft';
  out := out || jsonb_build_object('key', 'tx.apr.gspd', 'what', 'Goal-setting and professional development plan approved', 'who', 'Employee and appraiser', 'due', due, 'done', done, 'status', _elv_status(due, done),
                                   'rule', _elv_rule(case when _elv_needs_orientation(p_evaluation) then 'tx.apr.gspd_new' else 'tx.apr.gspd' end),
                                   'note', case when due is null and _elv_needs_orientation(p_evaluation) and ori is null then 'Counted from the orientation, which is not recorded yet.' end);
  -- each visit that counts toward the appraisal
  for o in select * from elv_observations where evaluation = p_evaluation and status <> 'Discarded' and in_appraisal order by started_at loop
    due := _elv_working(o.started_at::date, _elv_param(case when o.kind = 'Formal observation' then 'tx.apr.post_conference' else 'tx.apr.walkthrough' end));
    if o.kind = 'Formal observation' then
      select min(held_at)::date into done from elv_conferences where evaluation = p_evaluation and observation = o.id and kind = 'Post-conference' and held_at is not null;
      out := out || jsonb_build_object('key', 'tx.apr.post_conference', 'what', format('Post-conference for the formal observation of %s', o.started_at::date), 'who', 'Appraiser', 'due', due, 'done', done, 'status', _elv_status(due, done),
                                       'observation', o.id, 'rule', _elv_rule('tx.apr.post_conference'));
    else
      done := o.shared_at::date;
      out := out || jsonb_build_object('key', 'tx.apr.walkthrough', 'what', format('Written summary of the %s of %s', lower(o.kind), o.started_at::date), 'who', 'Appraiser', 'due', due, 'done', done, 'status', _elv_status(due, done),
                                       'observation', o.id, 'rule', _elv_rule('tx.apr.walkthrough'));
    end if;
    -- the employee's window to answer it, once it is shared
    if o.status = 'Shared' then
      due := _elv_working(o.shared_at::date, _elv_param('tx.apr.response'));
      out := out || jsonb_build_object('key', 'tx.apr.response', 'what', format('Window to answer, or ask for a second appraisal of, the %s of %s', lower(o.kind), o.started_at::date), 'who', 'Employee', 'due', due,
                                       'done', (select min(at)::date from elv_responses r where r.observation = o.id), 'status', case when due is null then 'Not counted' when _elv_today() > due then 'Closed' else 'Open' end,
                                       'observation', o.id, 'window', true, 'rule', _elv_rule('tx.apr.response'));
    end if;
  end loop;
  -- documentation outside visits, from when the appraiser learned of it
  for o in select * from elv_evidence where evaluation = p_evaluation and observation is null and learned_on is not null and not superseded and author <> e.employee order by learned_on loop
    due := _elv_working(o.learned_on, _elv_param('tx.apr.cumulative'));
    out := out || jsonb_build_object('key', 'tx.apr.cumulative', 'what', format('Documentation learned of on %s shared in writing', o.learned_on), 'who', 'Appraiser', 'due', due, 'done', o.noted_at::date, 'status', _elv_status(due, o.noted_at::date), 'rule', _elv_rule('tx.apr.cumulative'));
  end loop;
  -- the end-of-year conference and the summative
  latest := _elv_working(last_day, -_elv_param('tx.apr.eoy_conference'));
  select min(held_at)::date into eoy from elv_conferences where evaluation = p_evaluation and kind = 'End of year' and held_at is not null;
  out := out || jsonb_build_object('key', 'tx.apr.eoy_conference', 'what', case when e.scope = 'Less frequent' then 'Modified end-of-year conference' else 'End-of-year conference' end, 'who', 'Appraiser and employee',
                                   'due', latest, 'done', eoy, 'status', _elv_status(latest, eoy), 'rule', _elv_rule('tx.apr.eoy_conference'));
  if e.scope = 'Full' then
    due := least(_elv_working(eoy, _elv_param('tx.apr.summative')), latest);
    out := out || jsonb_build_object('key', 'tx.apr.summative', 'what', 'Written summative report given to the teacher', 'who', 'Appraiser', 'due', coalesce(due, latest),
                                     'done', e.summative_shared_at::date, 'status', _elv_status(coalesce(due, latest), e.summative_shared_at::date), 'rule', _elv_rule('tx.apr.summative'),
                                     'note', case when eoy is null and latest is not null then 'Until the end-of-year conference is held, the latest date is shown.' end);
    if e.summative_shared_at is not null then
      due := _elv_working(e.summative_shared_at::date, _elv_param('tx.apr.response'));
      out := out || jsonb_build_object('key', 'tx.apr.response', 'what', 'Window to answer, or ask for a second appraisal of, the summative', 'who', 'Employee', 'due', due, 'window', true,
                                       'done', (select min(at)::date from elv_responses r where r.evaluation = p_evaluation and r.observation is null and r.at >= e.summative_shared_at),
                                       'status', case when due is null then 'Not counted' when _elv_today() > due then 'Closed' else 'Open' end, 'rule', _elv_rule('tx.apr.response'));
    end if;
  end if;
  return jsonb_build_object('items', out, 'calendar', first_day is not null and last_day is not null, 'school_year', y ->> 'name',
    'working_day', 'The rules count working days and do not define one. These dates count the instruction and staff days of the district''s instructional calendar, the one calendar every module uses (Student Records, School year); holidays, closures and weekends are not counted. Not legal advice; no attorney has reviewed this reading.');
end $$;
revoke all on function _elv_param(text, text), _elv_rule(text), _elv_working(date, int), _elv_cycle_year(uuid), _elv_rulebook(uuid), _elv_needs_orientation(uuid), _elv_orientation(uuid), _elv_consented(uuid, text),
  _elv_less_frequent_check(uuid), _elv_status(date, date), _elv_deadlines(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ the gates, in the functions that do the work
-- No formal observation within two weeks of a required orientation (150.1003(d)(1); 150.1006(a)).
select pg_temp._elv_patch('elevate_observation_save(uuid, jsonb)'::regprocedure,
  $x$      if coalesce(f ->> 'kind', '') not in ('Formal observation', 'Walkthrough') then return refuse('elevate.appraise', 'A formal appraisal visit is a formal observation or a walkthrough.'); end if;$x$,
  $x$      if coalesce(f ->> 'kind', '') not in ('Formal observation', 'Walkthrough') then return refuse('elevate.appraise', 'A formal appraisal visit is a formal observation or a walkthrough.'); end if;
      if f ->> 'kind' = 'Formal observation' and _elv_needs_orientation(e.id) and _elv_param('tx.apr.no_observation_after_orientation') is not null then
        if _elv_orientation(e.id) is null then return refuse('elevate.appraise', 'This teacher needs T-TESS orientation this year, and none is recorded. No observation takes place until two weeks after it (19 TAC 150.1003(d)(1); 150.1006).'); end if;
        if (f ->> 'started_at')::timestamptz::date < _elv_orientation(e.id) + _elv_param('tx.apr.no_observation_after_orientation') then
          return refuse('elevate.appraise', format('The teacher''s T-TESS orientation was %s. No observation takes place for two weeks after it, until %s (19 TAC 150.1003(d)(1); 150.1006).',
            _elv_orientation(e.id), _elv_orientation(e.id) + _elv_param('tx.apr.no_observation_after_orientation'))); end if;
      end if;$x$);

-- A T-TESS summative needs a 45-minute observation, or shorter ones that add up to it with written consent (150.1003(b)(4), (g)).
-- A less-frequent year has no dimension ratings to share.
select pg_temp._elv_patch('elevate_summative_share(uuid)'::regprocedure,
  $x$  select string_agg(i.code, ', ' order by i.code) into missing from elv_framework_items i where i.framework = e.framework and i.kind = 'dimension' and not exists (select 1 from elv_ratings r where r.evaluation = e.id and r.code = i.code);$x$,
  $x$  select string_agg(i.code, ', ' order by i.code) into missing from elv_framework_items i where i.framework = e.framework and i.kind = 'dimension' and e.scope = 'Full' and not exists (select 1 from elv_ratings r where r.evaluation = e.id and r.code = i.code);
  if _elv_rulebook(e.framework) = 'T-TESS' and e.scope = 'Full' and _elv_param('tx.apr.observation', 'minutes') is not null
     and not exists (select 1 from elv_observations o where o.evaluation = e.id and o.status = 'Shared' and o.in_appraisal and o.kind = 'Formal observation' and o.minutes >= _elv_param('tx.apr.observation', 'minutes'))
     and not (_elv_consented(e.id, 'Observation in segments') and (select coalesce(sum(o.minutes), 0) from elv_observations o where o.evaluation = e.id and o.status = 'Shared' and o.in_appraisal and o.kind = 'Formal observation') >= _elv_param('tx.apr.observation', 'minutes')) then
    return refuse('elevate.appraise', format('A full T-TESS appraisal includes at least one observation of at least %s minutes, or shorter ones that total %s minutes with the written consent of the teacher and the appraiser (19 TAC 150.1003(b)(4), (g)). Share one first.',
      _elv_param('tx.apr.observation', 'minutes'), _elv_param('tx.apr.observation', 'minutes'))); end if;$x$);

-- A post-conference names the formal observation it is for.
select pg_temp._elv_patch('elevate_conference_save(uuid, jsonb)'::regprocedure,
  $x$    insert into elv_conferences (evaluation, kind, scheduled_at, held_at, notes, by) values (e.id, f ->> 'kind', nullif(f ->> 'scheduled_at', '')::timestamptz, nullif(f ->> 'held_at', '')::timestamptz, nullif(trim(f ->> 'notes'), ''), me) returning id into cid;$x$,
  $x$    if nullif(f ->> 'observation', '') is not null and not exists (select 1 from elv_observations o where o.id = (f ->> 'observation')::uuid and o.evaluation = e.id and o.kind = 'Formal observation' and o.status <> 'Discarded') then
      return refuse('elevate.appraise', 'Name a formal observation of this appraisal.'); end if;
    insert into elv_conferences (evaluation, kind, scheduled_at, held_at, notes, by, observation) values (e.id, f ->> 'kind', nullif(f ->> 'scheduled_at', '')::timestamptz, nullif(f ->> 'held_at', '')::timestamptz, nullif(trim(f ->> 'notes'), ''), me,
      case when f ->> 'kind' = 'Post-conference' then nullif(f ->> 'observation', '')::uuid end) returning id into cid;$x$);

-- Documentation outside a visit may say when the appraiser learned of it (150.1003(b)(6)).
select pg_temp._elv_patch('elevate_evidence_add(jsonb)'::regprocedure, $x$author, document, supersedes)$x$, $x$author, document, supersedes, learned_on)$x$);
select pg_temp._elv_patch('elevate_evidence_add(jsonb)'::regprocedure, $x$old.id) returning id into vid;$x$,
  $x$old.id, case when o.id is null and nullif(f ->> 'learned_on', '') is not null and (f ->> 'learned_on')::date <= _elv_today() then (f ->> 'learned_on')::date end) returning id into vid;$x$);

-- What the office may open: the setting (P7).
select pg_temp._elv_patch('_elv_role(uuid)'::regprocedure,
  $x$when _elv_can('elevate.office.view') and exists$x$,
  $x$when coalesce(_setting('elevate_office_reads') #>> '{}', 'track_only') = 'open' and _elv_can('elevate.office.view') and exists$x$);

-- The appraisal screen: its dates, its agreements, its requests, its changed ratings and the rules beside it.
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$'may_mark', coalesce(_setting('elevate_formative_in_appraisal') #>> '{}', 'no') = 'appraiser_marks_each',$x$,
  $x$'may_mark', coalesce(_setting('elevate_formative_in_appraisal') #>> '{}', 'no') = 'appraiser_marks_each',
      'rulebook', _elv_rulebook(e.framework), 'scope', e.scope, 'deadlines', _elv_deadlines(e.id),
      'orientation', jsonb_build_object('needed', _elv_needs_orientation(e.id), 'held_on', _elv_orientation(e.id)),
      'consents', (select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'employee_at', k.employee_at, 'appraiser_at', k.appraiser_at) order by k.kind), '[]') from elv_consents k where k.evaluation = e.id),
      'less_frequent', case when e.role in ('employee', 'office') and _elv_rulebook(e.framework) = 'T-TESS' and coalesce(_setting('elevate_less_frequent_offered') #>> '{}', 'no') = 'yes' then _elv_less_frequent_check(e.id) end,
      'second_appraisals', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'scope', s.scope, 'observation', s.observation, 'reason', s.reason, 'requested_at', s.requested_at, 'window_ends', s.window_ends, 'late', s.late,
          'second_appraiser', sp.full_name, 'mine', s.second_appraiser = current_person_id(), 'result', s.result, 'status', s.status) order by s.requested_at), '[]')
          from elv_second_appraisals s left join people sp on sp.id = s.second_appraiser where s.evaluation = e.id),
      'changed', case when (select ok from show_ratings) then (select coalesce(jsonb_agg(jsonb_build_object('code', h.code, 'level', l.name, 'rationale', h.rationale, 'at', h.at, 'replaced_at', h.replaced_at, 'basis', h.basis) order by h.replaced_at), '[]')
          from elv_rating_history h left join elv_framework_levels l on l.framework = e.framework and l.rank = h.level_rank where h.evaluation = e.id) else '[]'::jsonb end,
      'advice', case when f.kind = 'Teacher' then (select coalesce(jsonb_agg(_elv_rule(k) order by k), '[]') from unnest(array['tx.apr.extracurricular', 'tx.apr.no_deficiency_from_referrals']) k where _elv_rule(k) is not null) else '[]'::jsonb end,$x$);
-- A second appraiser assigned by the office opens the appraisal they are asked to look at.
select pg_temp._elv_patch('_elv_role(uuid)'::regprocedure,
  $x$when e.employee = current_person_id() then 'employee'$x$,
  $x$when e.employee = current_person_id() then 'employee'
              when exists (select 1 from elv_second_appraisals s where s.evaluation = e.id and s.second_appraiser = current_person_id()) then 'second'$x$);
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$or e.role in ('employee', 'lead', 'office') and$x$, $x$or e.role in ('employee', 'lead', 'office', 'second') and$x$);
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$show_ratings as (select (role = 'appraiser' or status in$x$, $x$show_ratings as (select (role in ('appraiser', 'second') or status in$x$);

-- ------------------------------------------------------------------ the office's calendar and checks
-- What is due across the district, and what the statute asks of administrators (Educ. Code 21.354(d)).
create or replace function elevate_calendar() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id),
       office as (select _elv_can('elevate.office.view') and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra)) ok),
       mine as (select e.id, e.employee, e.appraiser from elv_evaluations e join elv_cycles c on c.id = e.cycle
                 where e.status <> 'Closed' and c.status = 'Open' and (e.appraiser = (select id from me) or e.employee = (select id from me) or (select ok from office))),
       items as (select m.id evaluation, ep.full_name employee, ap.full_name appraiser, m.employee = (select id from me) as mine, x
                   from mine m join people ep on ep.id = m.employee join people ap on ap.id = m.appraiser, jsonb_array_elements(_elv_deadlines(m.id) -> 'items') x)
  select jsonb_build_object('allowed', true, 'today', _elv_today(), 'office', (select ok from office),
    'says', 'Dates the rules set, for T-TESS appraisals in open cycles. A late step is marked, never refused. Working days are the instruction and staff days of the district''s instructional calendar. Not legal advice; no attorney has reviewed these readings.',
    'due', (select coalesce(jsonb_agg(jsonb_build_object('evaluation', i.evaluation, 'employee', i.employee, 'appraiser', i.appraiser, 'mine', i.mine) || i.x
              order by (i.x ->> 'status') not in ('Overdue', 'Due soon'), i.x ->> 'due', i.employee), '[]')
              from items i where i.x ->> 'status' in ('Open', 'Due soon', 'Overdue', 'Late', 'Not counted')),
    'cycles', case when (select ok from office) then (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'starts', c.starts, 'ends', c.ends, 'status', c.status,
        'school_year', _elv_cycle_year(c.id), 'calendar_given_on', c.calendar_given_on,
        'calendar_due', (_elv_cycle_year(c.id) ->> 'first_instruction')::date + _elv_param('tx.apr.calendar') * 7,
        'calendar_late', c.calendar_given_on > (_elv_cycle_year(c.id) ->> 'first_instruction')::date + _elv_param('tx.apr.calendar') * 7) order by c.starts desc), '[]') from elv_cycles c where c.status <> 'Closed') end,
    'orientation', case when (select ok from office) then (select coalesce(jsonb_agg(jsonb_build_object('evaluation', e.id, 'employee', p.full_name, 'framework', f.short, 'held_on', _elv_orientation(e.id)) order by p.full_name), '[]')
        from elv_evaluations e join elv_cycles c on c.id = e.cycle and c.status = 'Open' join people p on p.id = e.employee join elv_frameworks f on f.id = e.framework where e.status <> 'Closed' and _elv_needs_orientation(e.id)) end,
    -- 21.354(d): administrators whose last closed appraisal is more than 15 months old, or who have none
    'administrators', case when (select ok from office) then (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.full_name, 'title', x.title, 'last_closed', x.last_closed,
          'months', _elv_param('tx.apr.admin_pay'), 'rule', _elv_rule('tx.apr.admin_pay')) order by x.last_closed nulls first, x.full_name), '[]')
        from (select p.id, p.full_name, p.title, (select max(e.closed_at)::date from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.employee = p.id and e.status = 'Closed' and f.kind in ('Principal', 'Campus administrator')) last_closed
                from people p where p.active and (exists (select 1 from org_units u where u.head_person = p.id and u.kind = 'campus')
                  or exists (select 1 from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.employee = p.id and f.kind in ('Principal', 'Campus administrator')))) x
       where _elv_param('tx.apr.admin_pay') is not null and (x.last_closed is null or x.last_closed < _elv_today() - make_interval(months => _elv_param('tx.apr.admin_pay')))) end,
    'office_reads', coalesce(_setting('elevate_office_reads') #>> '{}', 'track_only'),
    'second_appraisals', case when (select ok from office) then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'evaluation', s.evaluation, 'employee', ep.full_name, 'first_appraiser', ap.full_name, 'scope', s.scope, 'requested_at', s.requested_at,
          'late', s.late, 'status', s.status, 'second_appraiser', sp.full_name) order by s.requested_at), '[]')
        from elv_second_appraisals s join elv_evaluations e on e.id = s.evaluation join people ep on ep.id = e.employee join people ap on ap.id = e.appraiser left join people sp on sp.id = s.second_appraiser where s.status <> 'Recorded') end)
   where current_person_id() is not null
$$;

-- The rules screen lists the counted rules from the baseline, beside the sources.
select pg_temp._elv_patch('elevate_rules()'::regprocedure,
  $x$'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]') from elv_sources s),$x$,
  $x$'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]') from elv_sources s),
    'baseline', current_legal_baseline(),
    'rules', (select coalesce(jsonb_agg(jsonb_build_object('key', r.key, 'rule_id', r.rule_id, 'title', r.title, 'citation', r.citation, 'url', r.source_url, 'applies', r.applies, 'kind', r.kind,
        'says', r.says, 'note', r.note, 'params', r.params, 'counted', r.counted, 'read_on', r.read_on, 'in_force_since', r.in_force_since) order by r.sort), '[]') from elv_rules r),$x$);

grant execute on function elevate_cycle_calendar(uuid, date), elevate_orientation_record(uuid, text, date, text, text), elevate_consent(uuid, text), elevate_scope_set(uuid, text, text),
  elevate_second_request(uuid, uuid, text), elevate_second_assign(uuid, uuid), elevate_rate_amend(uuid, text, int, text), elevate_second_record(uuid, text), elevate_calendar() to authenticated;
select _hand_functions_to_app();
