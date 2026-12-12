-- 0196 Elevate Stack, phase 10: the Teacher Incentive Allotment workspace (docs/work-orders/2026-12-09-elevate.md;
-- design in docs/design/elevate.md, "Phase 10"; decision D13). Rules: Educ. Code 21.3521; 19 TAC 150.1041-150.1043,
-- read 2026-12-09 (baseline TX-2026.12.1).
--
--   * A designation is not an appraisal. Its records sit apart: they name the teacher and the year, never an
--     appraisal, and nothing here changes an appraisal or is shown on one.
--   * 150.1043 sets the standards as two numbers per designation: a minimum mean of the teacher's T-TESS Domain II
--     and III ratings on a 1 to 5 scale, and a minimum share of students meeting expected growth. Both are read from
--     the baseline. Elevate computes the two figures for a teacher only here, in the workspace, when the district takes
--     part, and stores neither (decision D13). It puts no "eligible" label on anyone.
--   * The district's committee records its recommendation and the conditions of 150.1041(b)(1) it attests. TEA
--     validates. A person records what TEA decided; a designation runs five years (Educ. Code 21.3521(b)).

create or replace view elv_tia_standards with (security_invoker = true) as
select x ->> 'designation' as designation, (x ->> 'average')::numeric as domain_mean_min, (x ->> 'percent')::numeric as growth_share_min,
       r.citation, r.source_url, r.read_on
  from elv_rules r, jsonb_array_elements(r.params -> 'standards') x where r.key = 'tx.apr.tia_standards';
revoke all on elv_tia_standards from public, anon;
grant select on elv_tia_standards to authenticated, k12_app;

insert into authority_rules (action, role_min, level_min, note, org_id)
select 'elevate.tia.manage', 'Manager', null, 'Educator Effectiveness Managers and above keep the district''s designation records for the Teacher Incentive Allotment', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'elevate.tia.manage');
update authority_rules set department = 'educator_effectiveness' where action = 'elevate.tia.manage' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'elevate_tia_participates', '"no"'::jsonb,
  'Educ. Code 21.3521: a district may designate teachers under a local optional designation system that TEA approves. "yes" opens the designation workspace to the Educator Effectiveness office.',
  'Elevate', 'The district has a local designation system for the Teacher Incentive Allotment (no or yes)', 'text', 'department:educator_effectiveness' from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'elevate_tia_participates');

create table elv_tia_records (
  id uuid primary key default gen_random_uuid(), employee uuid not null references people(id),
  school_year text not null check (school_year ~ '^[0-9]{4}-[0-9]{2}$'), assignment text not null check (length(trim(assignment)) >= 3),
  growth_measure uuid references elv_growth_measures(id), growth_students int check (growth_students > 0), growth_met int check (growth_met >= 0),
  attested jsonb not null default '{}',          -- the conditions of 150.1041(b)(1), each attested by the committee
  recommendation text check (recommendation in ('Master', 'Exemplary', 'Recognized', 'Acknowledged', 'None')), committee_note text,
  status text not null default 'Draft' check (status in ('Draft', 'Recommended', 'Designated', 'Not designated')),
  designation text check (designation in ('Master', 'Exemplary', 'Recognized', 'Acknowledged')), decided_on date, expires_on date,
  recorded_by uuid references people(id), recommended_by uuid references people(id), recommended_at timestamptz, decided_by uuid references people(id),
  sample boolean not null default false, created_at timestamptz not null default now(),
  check (growth_met is null or growth_students is null or growth_met <= growth_students),
  check ((status = 'Designated') = (designation is not null))
);
select _org_table('elv_tia_records');
select _legal_hold_guard_on('elv_tia_records');
create unique index elv_tia_records_one on elv_tia_records (org_id, employee, school_year);
revoke select on elv_tia_records from authenticated;

create or replace function _elv_tia_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(_setting('elevate_tia_participates') #>> '{}', 'no') = 'yes'
$$;
-- The mean of a teacher's Domain II and III ratings in their latest full T-TESS appraisal with a shared summative,
-- on the framework's five levels. Computed for the workspace only; never stored, never shown on an appraisal.
create or replace function _elv_tia_domain_mean(p_employee uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with last as (select e.id, e.framework, c.name cycle from elv_evaluations e join elv_cycles c on c.id = e.cycle
                 where e.employee = p_employee and e.summative_shared_at is not null and e.scope = 'Full' and _elv_rulebook(e.framework) = 'T-TESS'
                   and (select count(*) from elv_framework_levels l where l.framework = e.framework) = 5 order by c.starts desc limit 1)
  select jsonb_build_object('cycle', last.cycle, 'ratings', count(r.*),
      'mean', round(avg(r.level_rank)::numeric, 2),
      'observed_minutes', (select coalesce(sum(o.minutes), 0) from elv_observations o where o.evaluation = last.id and o.status = 'Shared' and o.in_appraisal and o.kind = 'Formal observation'))
    from last join elv_framework_items i on i.framework = last.framework and i.kind = 'dimension' and i.parent in ('2', '3')
    left join elv_ratings r on r.evaluation = last.id and r.code = i.code and r.level_rank is not null
   group by last.id, last.cycle
$$;
revoke all on function _elv_tia_on(), _elv_tia_domain_mean(uuid) from public, anon, authenticated;

create or replace function elevate_tia_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.tia.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); t elv_tia_records; tid uuid := p_id; att jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not _elv_tia_on() then return refuse('elevate.tia.manage', 'The district''s setting says it has no local designation system.'); end if;
  if p_id is not null then
    select * into t from elv_tia_records where id = p_id;
    if not found then return refuse('elevate.tia.manage', 'No such record.'); end if;
    if t.status <> 'Draft' then return refuse('elevate.tia.manage', 'A recommended record is not changed. Record TEA''s decision on it.'); end if;
  else
    if not exists (select 1 from people where id = nullif(f ->> 'employee', '')::uuid and active) then return refuse('elevate.tia.manage', 'No such teacher.'); end if;
    if coalesce(f ->> 'school_year', '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('elevate.tia.manage', 'Give the school year the data were collected in, such as 2025-26.'); end if;
    if length(coalesce(trim(f ->> 'assignment'), '')) < 3 then return refuse('elevate.tia.manage', 'Name the teaching assignment.'); end if;
    if exists (select 1 from elv_tia_records where employee = (f ->> 'employee')::uuid and school_year = f ->> 'school_year') then return refuse('elevate.tia.manage', 'That teacher already has a record for that year.'); end if;
    insert into elv_tia_records (employee, school_year, assignment, recorded_by) values ((f ->> 'employee')::uuid, f ->> 'school_year', trim(f ->> 'assignment'), current_person_id()) returning id into tid;
    select * into t from elv_tia_records where id = tid;
  end if;
  if nullif(f ->> 'growth_measure', '') is not null and not exists (select 1 from elv_growth_measures where id = (f ->> 'growth_measure')::uuid and status = 'Active' and for_kind = 'Teacher') then
    return refuse('elevate.tia.manage', 'Use an approved growth measure for teachers.'); end if;
  if (f ? 'growth_students' or f ? 'growth_met') and (nullif(f ->> 'growth_students', '') is null or nullif(f ->> 'growth_met', '') is null or (f ->> 'growth_students')::int < 1
       or (f ->> 'growth_met')::int < 0 or (f ->> 'growth_met')::int > (f ->> 'growth_students')::int) then
    return refuse('elevate.tia.manage', 'Give how many students and how many met expected growth. No student is named here.'); end if;
  att := t.attested || (select coalesce(jsonb_object_agg(k, (f -> 'attested' ->> k)::boolean), '{}') from unnest(array['employed_as_teacher', 'employed_in_data_year', 'not_already_designated', 'certificate_in_good_standing']) k where f -> 'attested' ? k);
  update elv_tia_records set assignment = coalesce(nullif(trim(f ->> 'assignment'), ''), assignment),
      growth_measure = case when f ? 'growth_measure' then nullif(f ->> 'growth_measure', '')::uuid else growth_measure end,
      growth_students = case when f ? 'growth_students' then (f ->> 'growth_students')::int else growth_students end, growth_met = case when f ? 'growth_met' then (f ->> 'growth_met')::int else growth_met end,
      attested = att, committee_note = case when f ? 'committee_note' then nullif(trim(f ->> 'committee_note'), '') else committee_note end where id = tid;
  return a || jsonb_build_object('id', tid);
end $$;

-- The committee's recommendation, with every condition of 150.1041(b)(1) attested.
create or replace function elevate_tia_recommend(p_id uuid, p_recommendation text, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.tia.manage', 'educator_effectiveness'); t elv_tia_records;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from elv_tia_records where id = p_id;
  if t.id is null or t.status <> 'Draft' then return refuse('elevate.tia.manage', 'Only a draft record is recommended.'); end if;
  if coalesce(p_recommendation, '') not in ('Master', 'Exemplary', 'Recognized', 'Acknowledged', 'None') then return refuse('elevate.tia.manage', 'Recommend a designation, or none.'); end if;
  if length(coalesce(trim(p_note), '')) < 10 then return refuse('elevate.tia.manage', 'Write the committee''s reason.'); end if;
  if p_recommendation <> 'None' and (select count(*) from jsonb_each(t.attested) x where x.value = 'true'::jsonb) < 4 then
    return refuse('elevate.tia.manage', 'Attest each condition of 19 TAC 150.1041(b)(1) before recommending a designation.'); end if;
  if p_recommendation <> 'None' and (t.growth_students is null or t.growth_measure is null) then return refuse('elevate.tia.manage', 'Record the student growth data the recommendation rests on.'); end if;
  update elv_tia_records set recommendation = p_recommendation, committee_note = trim(p_note), status = 'Recommended', recommended_by = current_person_id(), recommended_at = now() where id = p_id;
  return a;
end $$;

-- What TEA decided. A designation runs five school years (Educ. Code 21.3521(b)).
create or replace function elevate_tia_decide(p_id uuid, p_designation text, p_decided_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.tia.manage', 'educator_effectiveness'); t elv_tia_records; yrs int := _elv_param('tx.apr.tia_designation', 'years');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from elv_tia_records where id = p_id;
  if t.id is null or t.status <> 'Recommended' then return refuse('elevate.tia.manage', 'Record TEA''s decision on a recommended record.'); end if;
  if p_decided_on is null or p_decided_on > _elv_today() then return refuse('elevate.tia.manage', 'Give the day TEA decided.'); end if;
  if p_designation is not null and p_designation not in ('Master', 'Exemplary', 'Recognized', 'Acknowledged') then return refuse('elevate.tia.manage', 'Name the designation TEA validated, or none.'); end if;
  update elv_tia_records set status = case when p_designation is null then 'Not designated' else 'Designated' end, designation = p_designation, decided_on = p_decided_on,
      expires_on = case when p_designation is not null and yrs is not null then p_decided_on + make_interval(years => yrs) end, decided_by = current_person_id() where id = p_id;
  return a;
end $$;

create or replace function elevate_tia() returns jsonb language sql stable security definer set search_path = public as $$
  select case when not _elv_tia_on() then jsonb_build_object('allowed', false, 'reason', 'The district''s setting says it has no local designation system for the Teacher Incentive Allotment.') else
    jsonb_build_object('allowed', true,
    'says', 'A designation is not an appraisal. The two figures beside each teacher are computed here, for the committee, from the latest full T-TESS appraisal and the growth data on the record. They are stored nowhere and shown nowhere else. The committee recommends; TEA validates. Not legal advice.',
    'standards', (select jsonb_agg(jsonb_build_object('designation', s.designation, 'domain_mean_min', s.domain_mean_min, 'growth_share_min', s.growth_share_min) order by s.domain_mean_min desc) from elv_tia_standards s),
    'rules', (select coalesce(jsonb_agg(_elv_rule(k) order by k), '[]') from unnest(array['tx.apr.tia_designation', 'tx.apr.tia_standards', 'tx.apr.tia_observation', 'tx.apr.tia_eligibility', 'tx.apr.tia_components']) k where _elv_rule(k) is not null),
    'conditions', jsonb_build_array(
      jsonb_build_object('key', 'employed_as_teacher', 'label', 'Employed as a teacher for the required days, as TSDS reports'),
      jsonb_build_object('key', 'employed_in_data_year', 'label', 'Employed in the year the data were collected'),
      jsonb_build_object('key', 'not_already_designated', 'label', 'Not already designated, unless for a higher designation or one expiring within a year'),
      jsonb_build_object('key', 'certificate_in_good_standing', 'label', 'Certificate in good standing and not on the do-not-hire registry')),
    'measures', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name) order by m.name), '[]') from elv_growth_measures m where m.status = 'Active' and m.for_kind = 'Teacher'),
    'records', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'employee', p.full_name, 'employee_id', t.employee, 'school_year', t.school_year, 'assignment', t.assignment,
        'growth_measure', (select m.name from elv_growth_measures m where m.id = t.growth_measure), 'growth_students', t.growth_students, 'growth_met', t.growth_met,
        'growth_share', case when t.growth_students > 0 then round(100.0 * t.growth_met / t.growth_students, 1) end,
        'appraisal', _elv_tia_domain_mean(t.employee), 'attested', t.attested, 'recommendation', t.recommendation, 'committee_note', t.committee_note,
        'status', t.status, 'designation', t.designation, 'decided_on', t.decided_on, 'expires_on', t.expires_on, 'sample', t.sample) order by t.school_year desc, p.full_name), '[]')
        from elv_tia_records t join people p on p.id = t.employee),
    'teachers', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p
                  where p.active and exists (select 1 from elv_evaluations e where e.employee = p.id and _elv_rulebook(e.framework) = 'T-TESS')))
  end
   where _elv_can('elevate.tia.manage')
$$;

grant execute on function elevate_tia_save(uuid, jsonb), elevate_tia_recommend(uuid, text, text), elevate_tia_decide(uuid, text, date), elevate_tia() to authenticated;
select _hand_functions_to_app();
