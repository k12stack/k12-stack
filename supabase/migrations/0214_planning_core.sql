-- 0214 Planning and Funding Stack, phase 2: core planning (docs/work-orders/2026-12-11-planning-funding.md; design in
-- docs/design/planning-funding.md; decisions in docs/decisions/0009-planning-funding.md; sources in
-- docs/knowledge-base/planning-funding/). Module `planning`, department Planning and Accountability.
--
-- What this is: one record from a district priority to a measured outcome.
--   priority -> goal -> performance objective -> strategy -> action step -> person -> planned funding -> measurement
--
-- Rules of the stack, set here:
--   * A draft decides nothing. A plan is submitted, then approved by someone other than the person who submitted it.
--   * Approved means sealed: the plan's needs, goals, objectives, strategies and planned funding are fingerprinted
--     (SHA-256) and a trigger refuses later edits. Doing the work carries on: action steps and measurements.
--   * An objective is measurable or it says what is missing. No model is involved.
--   * What the law asks is data. pf_sources and pf_requirements are universal (the same for every district, written
--     only by migrations): what Educ. Code 11.252(a) and 11.253(d) say a plan provides for, as read on 2026-12-11.
--     A person points a need, objective or strategy at an item. The system reports what was pointed at. It never
--     says a plan is compliant.
--   * Planned money is entered here and labelled planned. Actual spending stays in Business and Finance and is not
--     shown until that stack announces it. Nothing here creates a purchase order, a journal entry or a payment.
--   * No student is named in a need, an objective or a measurement.
--   * The board's action is recorded on the plan and is not a gate (decision D9; Educ. Code 11.251(a) as read).
--   * Screens read server functions, never a pf_ table.

update stack_catalog set status = 'live' where app_id = 'planning_funding';

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('planning.view',            'Clerk', null::int, 'Planning and Accountability: see every plan, the funding and the progress'),
  ('planning.view',            null, 4, 'Chiefs and the superintendent see every plan'),
  ('planning.priority.manage', 'Manager', null, 'Planning and Accountability Manager and above keep the district''s strategic priorities'),
  ('planning.plan.manage',     'Specialist', null, 'Planning and Accountability Specialist and above start and edit any plan'),
  ('planning.plan.contribute', null, 1, 'Staff edit only the plan of the campus or department they lead, or one they own, and do only the work assigned to them'),
  ('planning.plan.approve',    'Director', null, 'The Director of Planning and Accountability approves a plan someone else submitted'),
  ('planning.plan.approve',    null, 4, 'A chief or the superintendent approves a plan someone else submitted')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'improvement_planning' where action like 'planning.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'improvement_planning');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Planning and Funding', v.label, v.value_type, 'department:improvement_planning'
  from organizations o, (values
  ('planning_progress_stale_days', '60'::jsonb, 'A district choice. No law sets the number. An objective with no measurement in this many days is listed as needing an update. Educ. Code 11.253(d)(7) asks that progress be measured periodically and does not say how often.', 'Days without a measurement before an objective needs an update', 'number')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('planning.assigned', 'planning', 'A strategy or action step was assigned to you', false, '{inapp}', 'Assigned to you: {title}', '{plan}: {title}', '#/planning_funding/overview'),
  ('planning.plan_decided', 'planning', 'A plan you submitted was approved or returned', false, '{inapp}', '{plan}: {decision}', '{plan} was {decision}. {reason}', '#/planning_funding/plans')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ what the law asks (universal data)
create table pf_sources (
  id text primary key, citation text not null, title text not null,
  kind text not null check (kind in ('Statute', 'Regulation', 'Agency guidance')),
  url text not null,
  read_on date,                 -- the day this build read it at the source; null means it was not read
  read text,                    -- what was read, and how
  says text not null,           -- what the system takes from it, in plain words
  sort int not null default 0
);
create table pf_requirements (
  code text primary key, source text not null references pf_sources(id),
  applies_to text not null check (applies_to in ('District', 'Campus')),
  cite text not null,           -- the subsection, as printed
  label text not null,          -- a short name, the system's own words
  asks text not null,           -- a faithful paraphrase of what the subsection asks for
  sort int not null
);
do $$
declare t text;
begin
  foreach t in array array['pf_sources', 'pf_requirements'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('revoke all on %I from public, anon', t);
    execute format('revoke insert, update, delete, truncate on %I from k12_app, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

insert into pf_sources (id, citation, title, kind, url, read_on, read, says, sort) values
 ('tec-11.251', 'Educ. Code § 11.251', 'Planning and decision-making process', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.11.htm', date '2026-12-11',
  'The whole section and its history notes, on the official page.',
  'The board ensures a district plan and a plan for each campus are developed, reviewed and revised every year, and approves district and campus performance objectives every year. The text does not say the board approves the plan document: pause and confirm with board policy. Committee rules are in (b) to (e) and are not built yet.', 10),
 ('tec-11.252', 'Educ. Code § 11.252', 'District-level planning and decision-making', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.11.htm', date '2026-12-11',
  'The whole section and its history notes, on the official page.',
  'The superintendent develops, evaluates and revises the district plan every year with the district-level committee. Subsection (a) lists ten things the plan must provide for; they are the District rows below. The plan is not filed with the agency and is made available to it on request (b). No rule about posting it for the public was found in this section.', 20),
 ('tec-11.253', 'Educ. Code § 11.253', 'Campus planning and site-based decision-making', 'Statute', 'https://statutes.capitol.texas.gov/Docs/ED/htm/ED.11.htm', date '2026-12-11',
  'The whole section and its history notes, on the official page.',
  'Each school year the principal develops, reviews and revises the campus plan with the campus-level committee (c). Subsection (d) lists ten things each campus plan must do; they are the Campus rows below. Item (d)(10) applies to elementary, middle and junior high schools.', 30),
 ('tea-self-check-8.2', 'TEA, Program Compliance Self-Check Guide, V 8.2 (March 2026)', 'Program Compliance Self-Check Guide, Every Student Succeeds Act', 'Agency guidance',
  'https://tea.texas.gov/data-reports/grants/essa-program/programcomplianceselfcheckguide2025-1.pdf', date '2026-12-11',
  'A stored copy from 2026-10-07, in paraphrase, not word for word.',
  'Guidance, not law. It calls its items a selection and not an all-inclusive list, and says the agency or audit staff decide whether documentation is enough. Nothing in this stack is counted from it yet; it becomes the first compliance template when grants and compliance are built.', 40);

insert into pf_requirements (code, source, applies_to, cite, label, asks, sort) values
 ('TEC-11.252-a-1',  'tec-11.252', 'District', '11.252(a)(1)',  'Comprehensive needs assessment', 'A comprehensive needs assessment of district student performance on the achievement indicators and other appropriate measures, broken out by every student group served, including ethnicity, socioeconomic status, sex and special-program populations.', 1),
 ('TEC-11.252-a-2',  'tec-11.252', 'District', '11.252(a)(2)',  'Measurable performance objectives', 'Measurable district performance objectives for all appropriate achievement indicators for all student populations, and for other measures the needs assessment identifies.', 2),
 ('TEC-11.252-a-3',  'tec-11.252', 'District', '11.252(a)(3)',  'Strategies to improve student performance', 'Strategies that include: instructional methods for groups not reaching their potential; evidence-based practices for students in special programs (suicide prevention with parent notice, conflict resolution, violence prevention, dyslexia treatment); dropout reduction; technology in instruction and administration; positive behavior supports, including grief-informed and trauma-informed practices; staff development; career education; accelerated education; and a comprehensive school counseling program.', 3),
 ('TEC-11.252-a-4',  'tec-11.252', 'District', '11.252(a)(4)',  'College admissions and financial aid information', 'Strategies for giving students at every level, their teachers, counselors and parents information about higher education admissions and financial aid, the need for informed curriculum choices, and where to find that information.', 4),
 ('TEC-11.252-a-5',  'tec-11.252', 'District', '11.252(a)(5)',  'Resources needed', 'The resources needed to carry out the strategies.', 5),
 ('TEC-11.252-a-6',  'tec-11.252', 'District', '11.252(a)(6)',  'Staff responsible', 'The staff responsible for each strategy.', 6),
 ('TEC-11.252-a-7',  'tec-11.252', 'District', '11.252(a)(7)',  'Monitoring timelines', 'Timelines for ongoing monitoring of each strategy.', 7),
 ('TEC-11.252-a-8',  'tec-11.252', 'District', '11.252(a)(8)',  'Formative evaluation criteria', 'Formative evaluation criteria for checking periodically whether the strategies are improving student performance.', 8),
 ('TEC-11.252-a-9',  'tec-11.252', 'District', '11.252(a)(9)',  'Child maltreatment policy', 'The district''s policy on sexual abuse and other maltreatment of children, which another section of the Education Code requires.', 9),
 ('TEC-11.252-a-10', 'tec-11.252', 'District', '11.252(a)(10)', 'Trauma-informed care policy', 'The district''s trauma-informed care policy, which another section of the Education Code requires.', 10),
 ('TEC-11.253-d-1',  'tec-11.253', 'Campus', '11.253(d)(1)',  'Assess academic achievement', 'Assess the academic achievement of each student in the school using the state''s achievement indicator system.', 1),
 ('TEC-11.253-d-2',  'tec-11.253', 'Campus', '11.253(d)(2)',  'Campus performance objectives', 'Set campus performance objectives based on that system, including objectives for special needs populations and students in special education.', 2),
 ('TEC-11.253-d-3',  'tec-11.253', 'Campus', '11.253(d)(3)',  'How goals will be met', 'Identify how the campus goals will be met for each student.', 3),
 ('TEC-11.253-d-4',  'tec-11.253', 'Campus', '11.253(d)(4)',  'Resources needed', 'Determine the resources needed to carry out the plan.', 4),
 ('TEC-11.253-d-5',  'tec-11.253', 'Campus', '11.253(d)(5)',  'Staff needed', 'Identify the staff needed to carry out the plan.', 5),
 ('TEC-11.253-d-6',  'tec-11.253', 'Campus', '11.253(d)(6)',  'Timelines', 'Set timelines for reaching the goals.', 6),
 ('TEC-11.253-d-7',  'tec-11.253', 'Campus', '11.253(d)(7)',  'Measure progress periodically', 'Measure progress toward the performance objectives periodically, so the plan results in academic improvement.', 7),
 ('TEC-11.253-d-8',  'tec-11.253', 'Campus', '11.253(d)(8)',  'Violence prevention and intervention', 'Include goals and methods for violence prevention and intervention on campus.', 8),
 ('TEC-11.253-d-9',  'tec-11.253', 'Campus', '11.253(d)(9)',  'Parental involvement', 'Provide for a program to encourage parental involvement at the campus.', 9),
 ('TEC-11.253-d-10', 'tec-11.253', 'Campus', '11.253(d)(10)', 'Coordinated health program (elementary, middle, junior high)', 'For an elementary, middle or junior high school: set goals and objectives for the coordinated health program, based on student fitness assessment data, academic performance data, attendance rates, the percentage of educationally disadvantaged students, the use and success of methods to ensure required physical activity, and any other indicator the local school health advisory council recommends.', 10);

-- ------------------------------------------------------------------ the district's own records
create table pf_priorities (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 3), description text,
  sort int not null default 0, active boolean not null default true,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_plans (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('District', 'Campus', 'Department')),
  unit text,                                 -- the campus or department (an org unit id); null for the district plan
  school_year text not null check (school_year ~ '^[0-9]{4}-[0-9]{2}$'),   -- '2026-27'; text so the stack runs alone (decision D12)
  title text not null check (length(trim(title)) >= 3),
  version int not null default 1 check (version >= 1),
  status text not null default 'Draft' check (status in ('Draft', 'Submitted', 'Returned', 'Approved')),
  owner uuid references people(id),          -- who answers for the plan: the superintendent's designee, the principal, the department head
  drafted_by uuid references people(id), submitted_by uuid references people(id), submitted_at timestamptz,
  approved_by uuid references people(id), approved_at timestamptz, return_reason text,
  content_sha256 text,                       -- the seal, set once at approval
  board_action text, board_action_on date,   -- the board's action on the performance objectives, as recorded by a person
  sample boolean not null default false, created_at timestamptz not null default now(),
  check ((kind = 'District') = (unit is null))
);
create table pf_needs (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pf_plans(id),
  category text not null check (category in ('Demographics', 'Student achievement', 'Student growth', 'Attendance', 'Discipline', 'Graduation and dropout',
    'Special populations', 'Staffing', 'Stakeholder feedback', 'Campus processes', 'Program evaluation', 'Other')),
  kind text not null default 'Need' check (kind in ('Need', 'Strength')),
  statement text not null check (length(trim(statement)) >= 10),     -- about groups, never a named student
  data_source text not null check (length(trim(data_source)) >= 3),  -- where the finding comes from; a finding with no source is not kept
  root_cause text, priority boolean not null default false, addresses text[] not null default '{}',
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_goals (
  id uuid primary key default gen_random_uuid(), plan uuid not null references pf_plans(id),
  priority uuid references pf_priorities(id),
  supports uuid references pf_goals(id),     -- the district goal a campus or department goal supports
  title text not null check (length(trim(title)) >= 3), description text,
  required_for_campuses boolean not null default false,   -- a district goal every campus plan must carry a goal under
  seq int not null default 1, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_objectives (
  id uuid primary key default gen_random_uuid(), goal uuid not null references pf_goals(id),
  statement text not null check (length(trim(statement)) >= 10),
  measure text, population text, unit text,             -- how it is measured, for whom, and in what ('%', 'days', 'students')
  baseline numeric, target numeric, starts_on date, due_on date,
  owner uuid references people(id), addresses text[] not null default '{}',
  seq int not null default 1, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (due_on is null or starts_on is null or due_on >= starts_on)
);
create table pf_strategies (
  id uuid primary key default gen_random_uuid(), objective uuid not null references pf_objectives(id),
  description text not null check (length(trim(description)) >= 10),
  owner uuid references people(id), department text, starts_on date, ends_on date,
  status text not null default 'Not started' check (status in ('Not started', 'Under way', 'Done', 'Stopped')),
  monitoring text, formative text,           -- the monitoring timeline and the formative criteria, in words
  addresses text[] not null default '{}',
  seq int not null default 1, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (ends_on is null or starts_on is null or ends_on >= starts_on)
);
create table pf_actions (
  id uuid primary key default gen_random_uuid(), strategy uuid not null references pf_strategies(id),
  title text not null check (length(trim(title)) >= 3), owner uuid references people(id), due_on date,
  status text not null default 'Open' check (status in ('Open', 'Done')),
  done_at timestamptz, done_by uuid references people(id), note text,
  created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_funding (
  id uuid primary key default gen_random_uuid(), strategy uuid not null references pf_strategies(id),
  source text not null check (length(trim(source)) >= 2),            -- 'General Fund', 'Title I, Part A'
  account uuid references records(id),                               -- a Core account code, when it is known
  grant_ref text,                                                    -- the grant's id in Business and Finance, when there is one
  fiscal_year int not null check (fiscal_year between 2000 and 2100),
  planned numeric(14,2) not null check (planned > 0),
  note text, withdrawn boolean not null default false,
  entered_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_measurements (
  id uuid primary key default gen_random_uuid(), objective uuid not null references pf_objectives(id),
  on_date date not null, value numeric not null, note text,
  entered_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['pf_priorities', 'pf_plans', 'pf_needs', 'pf_goals', 'pf_objectives', 'pf_strategies', 'pf_actions', 'pf_funding', 'pf_measurements']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pf_priorities', 'pf_plans', 'pf_needs', 'pf_goals', 'pf_objectives', 'pf_strategies', 'pf_actions', 'pf_funding', 'pf_measurements']::regclass[]) t;
create unique index pf_plans_one on pf_plans (org_id, kind, coalesce(unit, ''), school_year, version);
create unique index pf_priorities_name on pf_priorities (org_id, lower(name));
create index on pf_needs (plan); create index on pf_goals (plan); create index on pf_objectives (goal); create index on pf_strategies (objective);
create index on pf_actions (strategy); create index on pf_actions (owner, status); create index on pf_funding (strategy); create index on pf_measurements (objective, on_date);
revoke select on pf_priorities, pf_plans, pf_needs, pf_goals, pf_objectives, pf_strategies, pf_actions, pf_funding, pf_measurements from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _pf_today() returns date language sql stable security definer set search_path = public as $$
  select (now() at time zone coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'))::date
$$;
create or replace function _pf_can(p_action text) returns boolean language sql stable security definer set search_path = public as $$
  select check_authority(current_person_id(), p_action, 'improvement_planning') is null
$$;
-- Leads the campus or department a plan belongs to: its head, or the chief over it.
create or replace function _pf_leads(p_unit text) returns boolean language sql stable security definer set search_path = public as $$
  select p_unit is not null and (exists (select 1 from org_units u where u.id = p_unit and u.head_person = current_person_id())
                                 or chief_over(current_person_id(), p_unit))
$$;
create or replace function _pf_plan_of(p_kind text, p_id uuid) returns uuid language sql stable security definer set search_path = public as $$
  select case p_kind
    when 'plan' then p_id
    when 'need' then (select plan from pf_needs where id = p_id)
    when 'goal' then (select plan from pf_goals where id = p_id)
    when 'objective' then (select g.plan from pf_objectives o join pf_goals g on g.id = o.goal where o.id = p_id)
    when 'strategy' then (select g.plan from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where s.id = p_id)
    when 'action' then (select g.plan from pf_actions a join pf_strategies s on s.id = a.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where a.id = p_id)
    when 'funding' then (select g.plan from pf_funding f join pf_strategies s on s.id = f.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where f.id = p_id)
  end
$$;
-- Who may read a plan: the office and chiefs; whoever leads or owns it; anyone with work assigned in it; and any
-- staff member once it is approved (a district's approved plan is not a secret from its own staff).
create or replace function _pf_can_see(p_plan uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from pf_plans p where p.id = p_plan and (
    _pf_can('planning.view') or p.owner = current_person_id() or _pf_leads(p.unit)
    or (p.status = 'Approved' and (select current_level()) between 1 and 5)
    or exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id left join pf_strategies s on s.objective = o.id left join pf_actions a on a.strategy = s.id
                where g.plan = p.id and current_person_id() in (o.owner, s.owner, a.owner))))
$$;
-- Who may change a plan's content: the office, or whoever leads or owns it; only while it is a draft or returned.
create or replace function _pf_edit_refusal(p_plan uuid) returns text language sql stable security definer set search_path = public as $$
  select case
    when p.id is null then 'No such plan.'
    when p.status = 'Approved' then 'This plan is approved and sealed. A change is a new version, which is not built yet.'
    when p.status = 'Submitted' then 'This plan is waiting for approval. It can be edited again if it is returned.'
    when not (_pf_can('planning.plan.manage') or p.owner = current_person_id() or _pf_leads(p.unit)) then 'You can edit only the plan of the campus or department you lead, or a plan you own.'
  end
  from (select 1) x left join pf_plans p on p.id = p_plan
$$;
create or replace function _pf_codes_ok(p_codes text[], p_kind text) returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from unnest(coalesce(p_codes, '{}')) c
                      where not exists (select 1 from pf_requirements r where r.code = c and r.applies_to = case when p_kind = 'District' then 'District' else 'Campus' end))
$$;
-- What an objective still needs before it can be measured. Plain rules; the list is shown to the person.
create or replace function _pf_objective_gaps(o pf_objectives) returns text[] language sql immutable set search_path = public as $$
  select array_remove(array[
    case when o.baseline is null then 'a baseline: where things stand today' end,
    case when o.target is null then 'a target: the number to reach' end,
    case when o.baseline is not null and o.target is not null and o.baseline = o.target then 'a target different from the baseline' end,
    case when nullif(trim(coalesce(o.measure, '')), '') is null then 'how it will be measured' end,
    case when nullif(trim(coalesce(o.population, '')), '') is null then 'which students or staff it is about' end,
    case when o.due_on is null then 'a date to reach it by' end,
    case when o.owner is null then 'a responsible person' end], null)
$$;
-- Where an objective stands. Arithmetic on its own numbers, returned with them so the screen can show its work.
create or replace function _pf_standing(o pf_objectives) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select value, on_date from pf_measurements where objective = o.id order by on_date desc, created_at desc limit 1),
       x as (select (select value from m) latest, (select on_date from m) latest_on,
                    case when o.starts_on is not null and o.due_on is not null and o.due_on > o.starts_on
                         then least(1, greatest(0, (_pf_today() - o.starts_on)::numeric / (o.due_on - o.starts_on))) end elapsed)
  select jsonb_build_object('latest', x.latest, 'latest_on', x.latest_on,
    'progress', case when x.latest is not null and o.baseline is not null and o.target is not null and o.target <> o.baseline
                     then round((x.latest - o.baseline) / (o.target - o.baseline), 3) end,
    'elapsed', round(x.elapsed, 3),
    'stale', x.latest_on is null or x.latest_on < _pf_today() - coalesce(setting_num('planning_progress_stale_days'), 60)::int,
    'label', case
      when cardinality(_pf_objective_gaps(o)) > 0 then 'Not measurable yet'
      when x.latest is null then 'Not measured'
      when (x.latest - o.baseline) / (o.target - o.baseline) >= 1 then 'Met'
      when x.elapsed is null or (x.latest - o.baseline) / (o.target - o.baseline) >= x.elapsed then 'On track'
      else 'Behind' end)
  from x
$$;
create or replace function _pf_unit_name(p_unit text) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select name from org_units where id = p_unit), 'District')
$$;
create or replace function _pf_person(p uuid) returns text language sql stable security definer set search_path = public as $$
  select full_name from people where id = p
$$;
revoke all on function _pf_today(), _pf_leads(text), _pf_plan_of(text, uuid), _pf_can_see(uuid), _pf_edit_refusal(uuid), _pf_codes_ok(text[], text),
  _pf_objective_gaps(pf_objectives), _pf_standing(pf_objectives), _pf_unit_name(text), _pf_person(uuid) from public, anon, authenticated;

-- The seal. Once a plan is approved its content does not change, whoever asks.
create or replace function _pf_sealed() returns trigger language plpgsql set search_path = public as $$
declare r jsonb; pid uuid; st text;
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied
  r := to_jsonb(coalesce(new, old));
  pid := case tg_table_name
    when 'pf_needs' then (r ->> 'plan')::uuid when 'pf_goals' then (r ->> 'plan')::uuid
    when 'pf_objectives' then (select plan from pf_goals where id = (r ->> 'goal')::uuid)
    when 'pf_strategies' then (select g.plan from pf_objectives o join pf_goals g on g.id = o.goal where o.id = (r ->> 'objective')::uuid)
    when 'pf_funding' then (select g.plan from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where s.id = (r ->> 'strategy')::uuid) end;
  select status into st from pf_plans where id = pid;
  if st = 'Approved' then
    -- doing the work is not editing the plan: a strategy's status moves after approval
    if tg_table_name = 'pf_strategies' and tg_op = 'UPDATE'
       and (to_jsonb(new) - 'status') = (to_jsonb(old) - 'status') then return new; end if;
    raise exception 'An approved plan is sealed. A change is a new version.' using errcode = 'check_violation';
  end if;
  return coalesce(new, old);
end $$;
create trigger pf_needs_sealed before insert or update or delete on pf_needs for each row execute function _pf_sealed();
create trigger pf_goals_sealed before insert or update or delete on pf_goals for each row execute function _pf_sealed();
create trigger pf_objectives_sealed before insert or update or delete on pf_objectives for each row execute function _pf_sealed();
create trigger pf_strategies_sealed before insert or update or delete on pf_strategies for each row execute function _pf_sealed();
create trigger pf_funding_sealed before insert or update or delete on pf_funding for each row execute function _pf_sealed();
create or replace function _pf_plan_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if old.status = 'Approved' and (new.status, new.kind, new.unit, new.school_year, new.title, new.version, new.content_sha256, new.approved_by, new.approved_at, new.submitted_by)
       is distinct from (old.status, old.kind, old.unit, old.school_year, old.title, old.version, old.content_sha256, old.approved_by, old.approved_at, old.submitted_by) then
    raise exception 'An approved plan is sealed. A change is a new version.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger pf_plan_keep before update on pf_plans for each row execute function _pf_plan_keep();

-- The plan's content as one value: what the seal fingerprints and what the screen draws.
create or replace function _pf_tree(p_plan uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'needs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'category', n.category, 'kind', n.kind, 'statement', n.statement, 'data_source', n.data_source,
                'root_cause', n.root_cause, 'priority', n.priority, 'addresses', n.addresses) order by n.priority desc, n.category, n.created_at), '[]') from pf_needs n where n.plan = p_plan),
    'goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'title', g.title, 'description', g.description, 'priority', g.priority, 'supports', g.supports,
                'required_for_campuses', g.required_for_campuses,
                'objectives', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'statement', o.statement, 'measure', o.measure, 'population', o.population, 'unit', o.unit,
                    'baseline', o.baseline, 'target', o.target, 'starts_on', o.starts_on, 'due_on', o.due_on, 'owner', o.owner, 'addresses', o.addresses,
                    'strategies', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'description', s.description, 'owner', s.owner, 'department', s.department,
                        'starts_on', s.starts_on, 'ends_on', s.ends_on, 'monitoring', s.monitoring, 'formative', s.formative, 'addresses', s.addresses,
                        'funding', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'source', f.source, 'account', f.account, 'grant_ref', f.grant_ref,
                            'fiscal_year', f.fiscal_year, 'planned', f.planned, 'note', f.note) order by f.created_at, f.planned desc, f.id), '[]') from pf_funding f where f.strategy = s.id and not f.withdrawn)
                      ) order by s.seq, s.created_at, s.id), '[]') from pf_strategies s where s.objective = o.id)
                  ) order by o.seq, o.created_at, o.id), '[]') from pf_objectives o where o.goal = g.id)
              ) order by g.seq, g.created_at, g.id), '[]') from pf_goals g where g.plan = p_plan))
$$;
-- What stands between a plan and submission. The screen shows this list; submission uses the same list.
create or replace function _pf_plan_gaps(p_plan uuid) returns text[] language sql stable security definer set search_path = public as $$
  select array_remove(array[
    case when not exists (select 1 from pf_needs where plan = p.id) then 'At least one finding in the needs assessment, with its data source' end,
    case when not exists (select 1 from pf_goals where plan = p.id) then 'At least one goal' end,
    case when exists (select 1 from pf_goals g where g.plan = p.id and not exists (select 1 from pf_objectives o where o.goal = g.id)) then 'A performance objective under every goal' end,
    case when exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id where g.plan = p.id and cardinality(_pf_objective_gaps(o)) > 0) then 'Every objective measurable: open the ones marked "Not measurable yet"' end,
    case when exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id where g.plan = p.id and not exists (select 1 from pf_strategies s where s.objective = o.id)) then 'A strategy under every objective' end,
    case when exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id where g.plan = p.id and s.owner is null) then 'A responsible person on every strategy' end,
    case when p.kind = 'Campus' and exists (
           select 1 from pf_plans d join pf_goals dg on dg.plan = d.id
            where d.kind = 'District' and d.school_year = p.school_year and d.status = 'Approved' and dg.required_for_campuses
              and not exists (select 1 from pf_goals cg where cg.plan = p.id and cg.supports = dg.id))
         then 'A campus goal under each district goal marked required for every campus' end], null)
  from pf_plans p where p.id = p_plan
$$;
revoke all on function _pf_tree(uuid), _pf_plan_gaps(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ writes
create or replace function pf_save_priority(p_id uuid, p_name text, p_description text default null, p_sort int default 0, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.priority.manage', 'improvement_planning'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 3 then return refuse('planning.priority.manage', 'Give the priority a name.'); end if;
  if exists (select 1 from pf_priorities where lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('planning.priority.manage', 'There is already a priority with that name.'); end if;
  if p_id is null then
    insert into pf_priorities (name, description, sort, active, created_by) values (trim(p_name), nullif(trim(p_description), ''), coalesce(p_sort, 0), coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update pf_priorities set name = trim(p_name), description = nullif(trim(p_description), ''), sort = coalesce(p_sort, 0), active = coalesce(p_active, true) where id = p_id returning id into id_;
    if id_ is null then return refuse('planning.priority.manage', 'No such priority.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_create_plan(p_kind text, p_unit text, p_school_year text, p_title text default null, p_owner uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); u org_units; id_ uuid; ver int; ttl text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind not in ('District', 'Campus', 'Department') then return refuse('planning.plan.contribute', 'Choose a district, campus or department plan.'); end if;
  if coalesce(p_school_year, '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('planning.plan.contribute', 'Write the school year like 2026-27.'); end if;
  if p_kind = 'District' then
    p_unit := null;
    if not _pf_can('planning.plan.manage') then return refuse('planning.plan.contribute', 'The district plan is started by Planning and Accountability.'); end if;
  else
    select * into u from org_units where id = p_unit and kind = case when p_kind = 'Campus' then 'campus' else 'department' end;
    if not found then return refuse('planning.plan.contribute', case when p_kind = 'Campus' then 'Choose a campus.' else 'Choose a department.' end); end if;
    if not (_pf_can('planning.plan.manage') or _pf_leads(p_unit)) then return refuse('planning.plan.contribute', 'You can start a plan only for the campus or department you lead.'); end if;
  end if;
  if exists (select 1 from pf_plans where kind = p_kind and unit is not distinct from p_unit and school_year = p_school_year and status <> 'Approved') then
    return refuse('planning.plan.contribute', 'There is already a plan for ' || _pf_unit_name(p_unit) || ' in ' || p_school_year || ' that is not approved yet. Open that one.'); end if;
  if exists (select 1 from pf_plans where kind = p_kind and unit is not distinct from p_unit and school_year = p_school_year) then
    return refuse('planning.plan.contribute', 'The ' || p_school_year || ' plan for ' || _pf_unit_name(p_unit) || ' is approved and sealed. A new version of an approved plan is not built yet.'); end if;
  ver := 1;
  ttl := coalesce(nullif(trim(p_title), ''), case p_kind when 'District' then 'District improvement plan' when 'Campus' then u.name || ' campus improvement plan' else u.name || ' improvement plan' end || ', ' || p_school_year);
  insert into pf_plans (kind, unit, school_year, title, version, owner, drafted_by)
    values (p_kind, p_unit, p_school_year, ttl, ver, coalesce(p_owner, case when p_kind = 'District' then current_person_id() else coalesce(u.head_person, current_person_id()) end), current_person_id())
    returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_save_need(p_plan uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); no text; id_ uuid; codes text[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then p_plan := _pf_plan_of('need', p_id); end if;
  no := _pf_edit_refusal(p_plan);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  if length(trim(coalesce(f ->> 'statement', ''))) < 10 then return refuse('planning.plan.contribute', 'Write the finding in a sentence. It is about groups of students or staff, never a named student.'); end if;
  if length(trim(coalesce(f ->> 'data_source', ''))) < 3 then return refuse('planning.plan.contribute', 'Name the data the finding comes from. A finding with no source is not kept.'); end if;
  codes := case when f ? 'addresses' or p_id is null then coalesce(array(select jsonb_array_elements_text(coalesce(f -> 'addresses', '[]'))), '{}')
                else (select addresses from pf_needs where id = p_id) end;
  if not _pf_codes_ok(codes, (select kind from pf_plans where id = p_plan)) then return refuse('planning.plan.contribute', 'One of the items chosen under "what the law asks" does not apply to this kind of plan.'); end if;
  if p_id is null then
    insert into pf_needs (plan, category, kind, statement, data_source, root_cause, priority, addresses, created_by)
      values (p_plan, coalesce(f ->> 'category', 'Other'), coalesce(f ->> 'kind', 'Need'), trim(f ->> 'statement'), trim(f ->> 'data_source'), nullif(trim(f ->> 'root_cause'), ''),
              coalesce((f ->> 'priority')::boolean, false), codes, current_person_id()) returning id into id_;
  else
    update pf_needs set category = coalesce(f ->> 'category', category), kind = coalesce(f ->> 'kind', kind), statement = trim(f ->> 'statement'), data_source = trim(f ->> 'data_source'),
           root_cause = nullif(trim(f ->> 'root_cause'), ''), priority = coalesce((f ->> 'priority')::boolean, priority), addresses = codes where id = p_id returning id into id_;
  end if;
  return a || jsonb_build_object('id', id_);
exception when check_violation then return refuse('planning.plan.contribute', 'Choose a category and a kind from the list.');
end $$;

create or replace function pf_save_goal(p_plan uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); no text; id_ uuid; pl pf_plans; sup uuid := nullif(f ->> 'supports', '')::uuid; pri uuid := nullif(f ->> 'priority', '')::uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then p_plan := _pf_plan_of('goal', p_id); end if;
  no := _pf_edit_refusal(p_plan);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  select * into pl from pf_plans where id = p_plan;
  if length(trim(coalesce(f ->> 'title', ''))) < 3 then return refuse('planning.plan.contribute', 'Give the goal a name.'); end if;
  if sup is not null and (pl.kind = 'District' or not exists (select 1 from pf_goals g join pf_plans d on d.id = g.plan where g.id = sup and d.kind = 'District' and d.school_year = pl.school_year)) then
    return refuse('planning.plan.contribute', 'A campus or department goal can support a goal of the district plan for the same school year.'); end if;
  if pri is not null and not exists (select 1 from pf_priorities where id = pri) then return refuse('planning.plan.contribute', 'No such priority.'); end if;
  if coalesce((f ->> 'required_for_campuses')::boolean, false) and pl.kind <> 'District' then return refuse('planning.plan.contribute', 'Only a district goal can be required for every campus.'); end if;
  if p_id is null then
    insert into pf_goals (plan, priority, supports, title, description, required_for_campuses, seq, created_by)
      values (p_plan, pri, sup, trim(f ->> 'title'), nullif(trim(f ->> 'description'), ''), coalesce((f ->> 'required_for_campuses')::boolean, false),
              coalesce((select max(seq) + 1 from pf_goals where plan = p_plan), 1), current_person_id()) returning id into id_;
  else
    update pf_goals set priority = pri, supports = sup, title = trim(f ->> 'title'), description = nullif(trim(f ->> 'description'), ''),
           required_for_campuses = coalesce((f ->> 'required_for_campuses')::boolean, required_for_campuses) where id = p_id returning id into id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_save_objective(p_goal uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); no text; id_ uuid; pid uuid; codes text[]; o pf_objectives; own uuid := nullif(f ->> 'owner', '')::uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  pid := case when p_id is not null then _pf_plan_of('objective', p_id) else _pf_plan_of('goal', p_goal) end;
  no := _pf_edit_refusal(pid);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  if length(trim(coalesce(f ->> 'statement', ''))) < 10 then return refuse('planning.plan.contribute', 'Write the objective in a sentence.'); end if;
  if own is not null and not exists (select 1 from people where id = own and active) then return refuse('planning.plan.contribute', 'Choose a current staff member as the responsible person.'); end if;
  if nullif(f ->> 'due_on', '')::date < nullif(f ->> 'starts_on', '')::date then return refuse('planning.plan.contribute', 'The date to reach it by comes after the start date.'); end if;
  codes := case when f ? 'addresses' or p_id is null then coalesce(array(select jsonb_array_elements_text(coalesce(f -> 'addresses', '[]'))), '{}')
                else (select addresses from pf_objectives where id = p_id) end;
  if not _pf_codes_ok(codes, (select kind from pf_plans where id = pid)) then return refuse('planning.plan.contribute', 'One of the items chosen under "what the law asks" does not apply to this kind of plan.'); end if;
  if p_id is null then
    insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by)
      values (p_goal, trim(f ->> 'statement'), nullif(trim(f ->> 'measure'), ''), nullif(trim(f ->> 'population'), ''), nullif(trim(f ->> 'unit'), ''),
              nullif(f ->> 'baseline', '')::numeric, nullif(f ->> 'target', '')::numeric, nullif(f ->> 'starts_on', '')::date, nullif(f ->> 'due_on', '')::date, own, codes,
              coalesce((select max(seq) + 1 from pf_objectives where goal = p_goal), 1), current_person_id()) returning * into o;
  else
    update pf_objectives set statement = trim(f ->> 'statement'), measure = nullif(trim(f ->> 'measure'), ''), population = nullif(trim(f ->> 'population'), ''), unit = nullif(trim(f ->> 'unit'), ''),
           baseline = nullif(f ->> 'baseline', '')::numeric, target = nullif(f ->> 'target', '')::numeric, starts_on = nullif(f ->> 'starts_on', '')::date, due_on = nullif(f ->> 'due_on', '')::date,
           owner = own, addresses = codes where id = p_id returning * into o;
  end if;
  return a || jsonb_build_object('id', o.id, 'still_needs', to_jsonb(_pf_objective_gaps(o)));
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
  return refuse('planning.plan.contribute', 'The baseline and target are numbers, and the dates are dates.');
end $$;

create or replace function pf_save_strategy(p_objective uuid, p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); f jsonb := coalesce(p_fields, '{}'); no text; id_ uuid; pid uuid; codes text[]; own uuid := nullif(f ->> 'owner', '')::uuid; was uuid; pl pf_plans; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  pid := case when p_id is not null then _pf_plan_of('strategy', p_id) else _pf_plan_of('objective', p_objective) end;
  no := _pf_edit_refusal(pid);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  select * into pl from pf_plans where id = pid;
  if length(trim(coalesce(f ->> 'description', ''))) < 10 then return refuse('planning.plan.contribute', 'Describe the strategy in a sentence.'); end if;
  if own is not null and not exists (select 1 from people where id = own and active) then return refuse('planning.plan.contribute', 'Choose a current staff member as the responsible person.'); end if;
  if nullif(f ->> 'ends_on', '')::date < nullif(f ->> 'starts_on', '')::date then return refuse('planning.plan.contribute', 'The end date comes after the start date.'); end if;
  codes := case when f ? 'addresses' or p_id is null then coalesce(array(select jsonb_array_elements_text(coalesce(f -> 'addresses', '[]'))), '{}')
                else (select addresses from pf_strategies where id = p_id) end;
  if not _pf_codes_ok(codes, pl.kind) then return refuse('planning.plan.contribute', 'One of the items chosen under "what the law asks" does not apply to this kind of plan.'); end if;
  if p_id is null then
    insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, monitoring, formative, addresses, seq, created_by)
      values (p_objective, trim(f ->> 'description'), own, nullif(trim(f ->> 'department'), ''), nullif(f ->> 'starts_on', '')::date, nullif(f ->> 'ends_on', '')::date,
              nullif(trim(f ->> 'monitoring'), ''), nullif(trim(f ->> 'formative'), ''), codes, coalesce((select max(seq) + 1 from pf_strategies where objective = p_objective), 1), current_person_id())
      returning id into id_;
  else
    select owner into was from pf_strategies where id = p_id;
    update pf_strategies set description = trim(f ->> 'description'), owner = own, department = nullif(trim(f ->> 'department'), ''), starts_on = nullif(f ->> 'starts_on', '')::date,
           ends_on = nullif(f ->> 'ends_on', '')::date, monitoring = nullif(trim(f ->> 'monitoring'), ''), formative = nullif(trim(f ->> 'formative'), ''), addresses = codes where id = p_id returning id into id_;
  end if;
  if own is not null and own is distinct from was then
    ev := _publish('planning.strategy.assigned', jsonb_build_object('strategy', id_, 'plan', pid, 'person', own), null);
    if own <> current_person_id() then perform notify(own, 'planning.assigned', jsonb_build_object('title', left(trim(f ->> 'description'), 80), 'plan', pl.title), ev); end if;
  end if;
  return a || jsonb_build_object('id', id_);
exception when invalid_datetime_format or datetime_field_overflow then return refuse('planning.plan.contribute', 'The dates are dates.');
end $$;

-- Point a need, an objective or a strategy at what the law asks. It records what a person pointed at, nothing more.
create or replace function pf_set_addresses(p_kind text, p_id uuid, p_codes text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); pid uuid; no text; codes text[] := coalesce(p_codes, '{}');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind not in ('need', 'objective', 'strategy') then return refuse('planning.plan.contribute', 'Choose a need, an objective or a strategy.'); end if;
  pid := _pf_plan_of(p_kind, p_id);
  no := _pf_edit_refusal(pid);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  if not _pf_codes_ok(codes, (select kind from pf_plans where id = pid)) then return refuse('planning.plan.contribute', 'One of the items chosen does not apply to this kind of plan.'); end if;
  if p_kind = 'need' then update pf_needs set addresses = codes where id = p_id;
  elsif p_kind = 'objective' then update pf_objectives set addresses = codes where id = p_id;
  else update pf_strategies set addresses = codes where id = p_id; end if;
  return a || jsonb_build_object('id', p_id);
end $$;


-- Doing the work. These run after approval too; they do not change what the plan says.
create or replace function pf_set_strategy_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); s pf_strategies; pl pf_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pf_strategies where id = p_id;
  if not found then return refuse('planning.plan.contribute', 'No such strategy.'); end if;
  select * into pl from pf_plans where id = _pf_plan_of('strategy', p_id);
  if not (s.owner = current_person_id() or pl.owner = current_person_id() or _pf_leads(pl.unit) or _pf_can('planning.plan.manage')) then
    return refuse('planning.plan.contribute', 'The responsible person, whoever leads the plan, or Planning and Accountability sets a strategy''s status.'); end if;
  if p_status not in ('Not started', 'Under way', 'Done', 'Stopped') then return refuse('planning.plan.contribute', 'Choose a status from the list.'); end if;
  update pf_strategies set status = p_status where id = p_id;
  return a || jsonb_build_object('id', p_id, 'status', p_status);
end $$;

create or replace function pf_save_action(p_strategy uuid, p_id uuid, p_title text, p_owner uuid default null, p_due_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); s pf_strategies; pl pf_plans; id_ uuid; was uuid; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then select strategy, owner into p_strategy, was from pf_actions where id = p_id; end if;
  select * into s from pf_strategies where id = p_strategy;
  if not found then return refuse('planning.plan.contribute', 'No such strategy.'); end if;
  select * into pl from pf_plans where id = _pf_plan_of('strategy', p_strategy);
  if not (s.owner = current_person_id() or pl.owner = current_person_id() or _pf_leads(pl.unit) or _pf_can('planning.plan.manage')) then
    return refuse('planning.plan.contribute', 'The strategy''s responsible person, whoever leads the plan, or Planning and Accountability adds action steps.'); end if;
  if length(trim(coalesce(p_title, ''))) < 3 then return refuse('planning.plan.contribute', 'Say what the step is.'); end if;
  if p_owner is not null and not exists (select 1 from people where id = p_owner and active) then return refuse('planning.plan.contribute', 'Choose a current staff member.'); end if;
  if p_id is null then
    insert into pf_actions (strategy, title, owner, due_on, created_by) values (p_strategy, trim(p_title), p_owner, p_due_on, current_person_id()) returning id into id_;
  else
    update pf_actions set title = trim(p_title), owner = p_owner, due_on = p_due_on where id = p_id and status = 'Open' returning id into id_;
    if id_ is null then return refuse('planning.plan.contribute', 'A finished step is not edited.'); end if;
  end if;
  if p_owner is not null and p_owner is distinct from was and p_owner <> current_person_id() then
    ev := _publish('planning.action.assigned', jsonb_build_object('action', id_, 'plan', pl.id, 'person', p_owner), null);
    perform notify(p_owner, 'planning.assigned', jsonb_build_object('title', trim(p_title), 'plan', pl.title), ev);
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_complete_action(p_id uuid, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); x pf_actions; s pf_strategies; pl pf_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into x from pf_actions where id = p_id;
  if not found then return refuse('planning.plan.contribute', 'No such step.'); end if;
  if x.status = 'Done' then return refuse('planning.plan.contribute', 'This step is already done.'); end if;
  select * into s from pf_strategies where id = x.strategy;
  select * into pl from pf_plans where id = _pf_plan_of('strategy', x.strategy);
  if not (current_person_id() in (x.owner, s.owner, pl.owner) or _pf_leads(pl.unit) or _pf_can('planning.plan.manage')) then
    return refuse('planning.plan.contribute', 'The person the step is assigned to marks it done.'); end if;
  update pf_actions set status = 'Done', done_at = now(), done_by = current_person_id(), note = nullif(trim(p_note), '') where id = p_id;
  if s.status = 'Not started' then update pf_strategies set status = 'Under way' where id = s.id; end if;
  return a || jsonb_build_object('id', p_id);
end $$;

create or replace function pf_save_funding(p_strategy uuid, p_source text, p_planned numeric, p_fiscal_year int, p_account_key text default null, p_grant_ref text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); no text; acct uuid; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  no := _pf_edit_refusal(_pf_plan_of('strategy', p_strategy));
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  if length(trim(coalesce(p_source, ''))) < 2 then return refuse('planning.plan.contribute', 'Name the funding source, for example General Fund.'); end if;
  if p_planned is null or p_planned <= 0 then return refuse('planning.plan.contribute', 'The planned amount is more than zero.'); end if;
  if p_fiscal_year is null or p_fiscal_year not between 2000 and 2100 then return refuse('planning.plan.contribute', 'Give the fiscal year as four digits.'); end if;
  if nullif(trim(p_account_key), '') is not null then
    select id into acct from records where kind = 'account_code' and key = trim(p_account_key);
    if acct is null then return refuse('planning.plan.contribute', 'That account code is not in the district''s chart of accounts. Leave it blank, or ask Business and Finance to add it.'); end if;
  end if;
  insert into pf_funding (strategy, source, account, grant_ref, fiscal_year, planned, note, entered_by)
    values (p_strategy, trim(p_source), acct, nullif(trim(p_grant_ref), ''), p_fiscal_year, round(p_planned, 2), nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function pf_withdraw_funding(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); no text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  no := _pf_edit_refusal(_pf_plan_of('funding', p_id));
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  update pf_funding set withdrawn = true where id = p_id;
  return a || jsonb_build_object('id', p_id);
end $$;

create or replace function pf_record_measurement(p_objective uuid, p_on_date date, p_value numeric, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); o pf_objectives; pl pf_plans; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from pf_objectives where id = p_objective;
  if not found then return refuse('planning.plan.contribute', 'No such objective.'); end if;
  select * into pl from pf_plans where id = _pf_plan_of('objective', p_objective);
  if not (o.owner = current_person_id() or pl.owner = current_person_id() or _pf_leads(pl.unit) or _pf_can('planning.plan.manage')) then
    return refuse('planning.plan.contribute', 'The objective''s responsible person, whoever leads the plan, or Planning and Accountability records a measurement.'); end if;
  if cardinality(_pf_objective_gaps(o)) > 0 then return refuse('planning.plan.contribute', 'This objective is not measurable yet. It still needs ' || array_to_string(_pf_objective_gaps(o), '; ') || '.'); end if;
  if p_value is null or p_on_date is null then return refuse('planning.plan.contribute', 'Give the value and the date it was measured.'); end if;
  if p_on_date > _pf_today() then return refuse('planning.plan.contribute', 'A measurement is dated today or earlier.'); end if;
  insert into pf_measurements (objective, on_date, value, note, entered_by) values (p_objective, p_on_date, p_value, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  perform _publish('planning.objective.measured', jsonb_build_object('objective', p_objective, 'plan', pl.id, 'on_date', p_on_date), null);
  return a || jsonb_build_object('id', id_, 'standing', _pf_standing(o));
end $$;

create or replace function pf_submit_plan(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); no text; gaps text[]; pl pf_plans;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  no := _pf_edit_refusal(p_id);
  if no is not null then return refuse('planning.plan.contribute', no); end if;
  gaps := _pf_plan_gaps(p_id);
  if cardinality(gaps) > 0 then return refuse('planning.plan.contribute', 'Not ready to submit. Still needed: ' || array_to_string(gaps, '; ') || '.'); end if;
  update pf_plans set status = 'Submitted', submitted_by = current_person_id(), submitted_at = now(), return_reason = null where id = p_id returning * into pl;
  perform _publish('planning.plan.submitted', jsonb_build_object('plan', p_id, 'kind', pl.kind, 'unit', pl.unit, 'school_year', pl.school_year), null);
  return a || jsonb_build_object('id', p_id, 'status', 'Submitted');
end $$;

create or replace function pf_decide_plan(p_id uuid, p_approve boolean, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare pl pf_plans; a jsonb; seal text; ev bigint;
begin
  select * into pl from pf_plans where id = p_id;
  if not found then return refuse('planning.plan.approve', 'No such plan.'); end if;
  a := authorize('planning.plan.approve', 'improvement_planning', null, array[pl.submitted_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if pl.status <> 'Submitted' then return refuse('planning.plan.approve', 'Only a submitted plan is approved or returned.'); end if;
  if not coalesce(p_approve, false) then
    if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('planning.plan.approve', 'Say what needs to change. The person who submitted it reads this.'); end if;
    update pf_plans set status = 'Returned', return_reason = trim(p_reason) where id = p_id;
    ev := _publish('planning.plan.returned', jsonb_build_object('plan', p_id), null);
    perform notify(pl.submitted_by, 'planning.plan_decided', jsonb_build_object('plan', pl.title, 'decision', 'returned', 'reason', trim(p_reason)), ev);
    return a || jsonb_build_object('id', p_id, 'status', 'Returned');
  end if;
  if cardinality(_pf_plan_gaps(p_id)) > 0 then return refuse('planning.plan.approve', 'This plan is no longer complete: ' || array_to_string(_pf_plan_gaps(p_id), '; ') || '. Return it.'); end if;
  seal := encode(sha256(convert_to(jsonb_build_object('kind', pl.kind, 'unit', pl.unit, 'school_year', pl.school_year, 'title', pl.title, 'version', pl.version, 'content', _pf_tree(p_id))::text, 'UTF8')), 'hex');
  update pf_plans set status = 'Approved', approved_by = current_person_id(), approved_at = now(), content_sha256 = seal where id = p_id;
  ev := _publish('planning.plan.approved', jsonb_build_object('plan', p_id, 'kind', pl.kind, 'unit', pl.unit, 'school_year', pl.school_year, 'version', pl.version, 'sha256', seal), null);
  perform notify(pl.submitted_by, 'planning.plan_decided', jsonb_build_object('plan', pl.title, 'decision', 'approved', 'reason', ''), ev);
  return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'sha256', seal);
end $$;

-- The board's action on the performance objectives, as a person records it. Not a gate (decision D9).
create or replace function pf_record_board_action(p_id uuid, p_action text, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.manage', 'improvement_planning');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_action, ''))) < 3 or p_on is null then return refuse('planning.plan.manage', 'Give the board''s action as it reads in the minutes, and the meeting date.'); end if;
  update pf_plans set board_action = trim(p_action), board_action_on = p_on where id = p_id;
  if not found then return refuse('planning.plan.manage', 'No such plan.'); end if;
  return a || jsonb_build_object('id', p_id);
end $$;

-- ------------------------------------------------------------------ reads (one per screen)
create or replace function _pf_plan_row(p pf_plans) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', p.id, 'kind', p.kind, 'unit', p.unit, 'unit_name', _pf_unit_name(p.unit), 'school_year', p.school_year, 'title', p.title, 'version', p.version,
    'status', p.status, 'owner', p.owner, 'owner_name', _pf_person(p.owner), 'sample', p.sample, 'approved_at', p.approved_at, 'submitted_at', p.submitted_at,
    'goals', (select count(*) from pf_goals g where g.plan = p.id),
    'objectives', (select count(*) from pf_goals g join pf_objectives o on o.goal = g.id where g.plan = p.id),
    'strategies', (select count(*) from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id where g.plan = p.id),
    'planned', (select coalesce(sum(f.planned), 0) from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id join pf_funding f on f.strategy = s.id where g.plan = p.id and not f.withdrawn))
$$;
revoke all on function _pf_plan_row(pf_plans) from public, anon, authenticated;

create or replace function pf_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id, _pf_today() today),
  plans as (select p.* from pf_plans p where _pf_can_see(p.id)),
  objs as (select o.*, g.plan, _pf_standing(o) st from pf_objectives o join pf_goals g on g.id = o.goal where g.plan in (select id from plans)),
  strs as (select s.*, o.plan from pf_strategies s join objs o on o.id = s.objective)
  select jsonb_build_object('allowed', true, 'office', _pf_can('planning.view'), 'can_start', _pf_can('planning.plan.manage') or exists (select 1 from org_units u, me where u.kind in ('campus', 'department') and u.head_person = me.id),
    'can_approve', check_authority((select id from me), 'planning.plan.approve', 'improvement_planning') is null,
    'sample', exists (select 1 from plans where sample),
    'plans', (select coalesce(jsonb_agg(_pf_plan_row(p) order by p.school_year desc, (p.kind = 'District') desc, _pf_unit_name(p.unit)), '[]') from plans p),
    'by_status', (select coalesce(jsonb_object_agg(status, n), '{}') from (select status, count(*) n from plans group by status) x),
    'objectives', (select count(*) from objs),
    'by_standing', (select coalesce(jsonb_object_agg(l, n), '{}') from (select st ->> 'label' l, count(*) n from objs group by 1) x),
    'stale', (select count(*) from objs where (st ->> 'stale')::boolean and st ->> 'label' not in ('Met', 'Not measurable yet')),
    'unfunded', (select count(*) from strs s where not exists (select 1 from pf_funding f where f.strategy = s.id and not f.withdrawn)),
    'strategies', (select count(*) from strs),
    'planned', (select coalesce(sum(f.planned), 0) from pf_funding f where f.strategy in (select id from strs) and not f.withdrawn),
    'overdue', (select count(*) from pf_actions a, me where a.strategy in (select id from strs) and a.status = 'Open' and a.due_on < me.today),
    'waiting', (select coalesce(jsonb_agg(_pf_plan_row(p) order by p.submitted_at), '[]') from plans p where p.status = 'Submitted'),
    'mine', (select coalesce(jsonb_agg(x order by x ->> 'due' nulls last), '[]') from (
       select jsonb_build_object('kind', 'Action step', 'id', a.id, 'title', a.title, 'due', a.due_on, 'late', a.due_on < me.today, 'plan', s.plan, 'plan_title', (select title from pf_plans where id = s.plan)) x
         from pf_actions a join strs s on s.id = a.strategy, me where a.owner = me.id and a.status = 'Open'
       union all
       select jsonb_build_object('kind', 'Measurement due', 'id', o.id, 'title', o.statement, 'due', o.due_on, 'late', false, 'plan', o.plan, 'plan_title', (select title from pf_plans where id = o.plan))
         from objs o, me where o.owner = me.id and (o.st ->> 'stale')::boolean and o.st ->> 'label' not in ('Met', 'Not measurable yet')
           and exists (select 1 from pf_plans p where p.id = o.plan and p.status = 'Approved')) y))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_plan_list() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'office', _pf_can('planning.plan.manage'),
    'plans', (select coalesce(jsonb_agg(_pf_plan_row(p) order by p.school_year desc, (p.kind = 'District') desc, _pf_unit_name(p.unit)), '[]') from pf_plans p where _pf_can_see(p.id)),
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name, 'kind', u.kind) order by u.kind, u.name), '[]') from org_units u
               where u.kind in ('campus', 'department') and (_pf_can('planning.plan.manage') or _pf_leads(u.id))),
    'this_year', to_char(_pf_today() - interval '7 months', 'YYYY') || '-' || to_char(_pf_today() + interval '5 months', 'YY'))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_plan(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select _pf_plan_row(p) || jsonb_build_object('allowed', true,
    'can_edit', _pf_edit_refusal(p.id) is null, 'edit_note', _pf_edit_refusal(p.id),
    'can_approve', p.status = 'Submitted' and check_authority(current_person_id(), 'planning.plan.approve', 'improvement_planning', null, array[p.submitted_by]) is null,
    'can_board', _pf_can('planning.plan.manage'), 'office', _pf_can('planning.plan.manage'),
    'leads', p.owner = current_person_id() or _pf_leads(p.unit) or _pf_can('planning.plan.manage'), 'me', current_person_id(),
    'gaps', to_jsonb(_pf_plan_gaps(p.id)), 'return_reason', p.return_reason, 'sha256', p.content_sha256,
    'submitted_by', _pf_person(p.submitted_by), 'approved_by', _pf_person(p.approved_by), 'board_action', p.board_action, 'board_action_on', p.board_action_on,
    'needs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'category', n.category, 'kind', n.kind, 'statement', n.statement, 'data_source', n.data_source, 'root_cause', n.root_cause,
               'priority', n.priority, 'addresses', n.addresses) order by n.priority desc, n.category, n.created_at), '[]') from pf_needs n where n.plan = p.id),
    'goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'title', g.title, 'description', g.description, 'required_for_campuses', g.required_for_campuses,
               'priority', g.priority, 'priority_name', (select name from pf_priorities where id = g.priority),
               'supports', g.supports, 'supports_title', (select title from pf_goals where id = g.supports),
               'objectives', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'statement', o.statement, 'measure', o.measure, 'population', o.population, 'unit', o.unit,
                  'baseline', o.baseline, 'target', o.target, 'starts_on', o.starts_on, 'due_on', o.due_on, 'owner', o.owner, 'owner_name', _pf_person(o.owner), 'addresses', o.addresses,
                  'still_needs', to_jsonb(_pf_objective_gaps(o)), 'standing', _pf_standing(o),
                  'measurements', (select coalesce(jsonb_agg(jsonb_build_object('on_date', m.on_date, 'value', m.value, 'note', m.note, 'by', _pf_person(m.entered_by)) order by m.on_date desc, m.created_at desc), '[]') from pf_measurements m where m.objective = o.id),
                  'strategies', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'description', s.description, 'owner', s.owner, 'owner_name', _pf_person(s.owner), 'department', s.department,
                     'starts_on', s.starts_on, 'ends_on', s.ends_on, 'status', s.status, 'monitoring', s.monitoring, 'formative', s.formative, 'addresses', s.addresses,
                     'planned', (select coalesce(sum(f.planned), 0) from pf_funding f where f.strategy = s.id and not f.withdrawn),
                     'funding', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'source', f.source, 'account_key', (select key from records where id = f.account), 'account_name', (select name from records where id = f.account),
                        'grant_ref', f.grant_ref, 'fiscal_year', f.fiscal_year, 'planned', f.planned, 'note', f.note) order by f.created_at, f.planned desc, f.id), '[]') from pf_funding f where f.strategy = s.id and not f.withdrawn),
                     'actions', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'owner', x.owner, 'owner_name', _pf_person(x.owner), 'due_on', x.due_on, 'status', x.status,
                        'late', x.status = 'Open' and x.due_on < _pf_today(), 'done_at', x.done_at, 'note', x.note) order by x.status desc, x.due_on nulls last, x.created_at), '[]') from pf_actions x where x.strategy = s.id)
                   ) order by s.seq, s.created_at, s.id), '[]') from pf_strategies s where s.objective = o.id)
                 ) order by o.seq, o.created_at, o.id), '[]') from pf_objectives o where o.goal = g.id)
             ) order by g.seq, g.created_at, g.id), '[]') from pf_goals g where g.plan = p.id),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('code', r.code, 'cite', r.cite, 'label', r.label, 'asks', r.asks,
               'addressed_by', (select count(*) from pf_needs n where n.plan = p.id and r.code = any (n.addresses))
                             + (select count(*) from pf_goals g join pf_objectives o on o.goal = g.id where g.plan = p.id and r.code = any (o.addresses))
                             + (select count(*) from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id where g.plan = p.id and r.code = any (s.addresses))) order by r.sort), '[]')
               from pf_requirements r where r.applies_to = case when p.kind = 'District' then 'District' else 'Campus' end and p.kind <> 'Department'),
    'district_goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'title', g.title, 'required', g.required_for_campuses) order by g.seq), '[]')
               from pf_goals g join pf_plans d on d.id = g.plan where p.kind <> 'District' and d.kind = 'District' and d.school_year = p.school_year),
    'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name) order by sort, name), '[]') from pf_priorities where active),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from people where active and level between 1 and 5))
  from pf_plans p where p.id = p_id and _pf_can_see(p.id)
$$;

create or replace function pf_funding_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with lines as (
    select f.*, s.description strategy_text, s.id sid, g.plan, p.title plan_title, p.unit, p.kind, p.school_year, p.sample,
           (select data -> 'fasrg' ->> 'fund' from records r where r.id = f.account) fund
      from pf_funding f join pf_strategies s on s.id = f.strategy join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
     where not f.withdrawn and _pf_can_see(p.id))
  select jsonb_build_object('allowed', true, 'sample', exists (select 1 from lines where sample),
    'planned', (select coalesce(sum(planned), 0) from lines),
    'by_source', (select coalesce(jsonb_agg(jsonb_build_object('source', source, 'planned', n, 'lines', c) order by n desc), '[]') from (select source, sum(planned) n, count(*) c from lines group by source) x),
    'by_plan', (select coalesce(jsonb_agg(jsonb_build_object('plan', plan, 'title', plan_title, 'unit_name', _pf_unit_name(unit), 'school_year', school_year, 'planned', n) order by n desc), '[]')
                  from (select plan, plan_title, unit, school_year, sum(planned) n from lines group by 1, 2, 3, 4) x),
    'lines', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'plan', plan, 'plan_title', plan_title, 'strategy', strategy_text, 'source', source, 'fund', fund,
                 'account_key', (select key from records where id = account), 'grant_ref', grant_ref, 'fiscal_year', fiscal_year, 'planned', planned) order by plan_title, source), '[]') from lines),
    'unfunded', (select coalesce(jsonb_agg(jsonb_build_object('plan', p.id, 'plan_title', p.title, 'strategy', s.description, 'owner_name', _pf_person(s.owner)) order by p.title), '[]')
                   from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
                  where _pf_can_see(p.id) and not exists (select 1 from pf_funding f where f.strategy = s.id and not f.withdrawn)))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_progress_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'stale_days', coalesce(setting_num('planning_progress_stale_days'), 60),
    'sample', exists (select 1 from pf_plans p where p.sample and _pf_can_see(p.id)),
    'objectives', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'plan', p.id, 'plan_title', p.title, 'unit_name', _pf_unit_name(p.unit), 'plan_status', p.status, 'goal', g.title,
        'statement', o.statement, 'measure', o.measure, 'unit', o.unit, 'baseline', o.baseline, 'target', o.target, 'due_on', o.due_on, 'owner_name', _pf_person(o.owner),
        'standing', _pf_standing(o),
        'can_measure', o.owner = current_person_id() or p.owner = current_person_id() or _pf_leads(p.unit) or _pf_can('planning.plan.manage'))
        order by p.title, g.seq, o.seq), '[]')
      from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan where _pf_can_see(p.id)))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_requirements_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'sources', (select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]') from pf_sources s),
    'requirements', (select coalesce(jsonb_agg(jsonb_build_object('code', r.code, 'applies_to', r.applies_to, 'cite', r.cite, 'label', r.label, 'asks', r.asks, 'source', r.source,
        'plans', (select count(*) from pf_plans p where _pf_can_see(p.id) and p.kind = r.applies_to),
        'plans_addressing', (select count(*) from pf_plans p where _pf_can_see(p.id) and p.kind = r.applies_to and (
            exists (select 1 from pf_needs n where n.plan = p.id and r.code = any (n.addresses))
            or exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id where g.plan = p.id and r.code = any (o.addresses))
            or exists (select 1 from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id where g.plan = p.id and r.code = any (s.addresses))))) order by r.applies_to desc, r.sort), '[]')
      from pf_requirements r))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

create or replace function pf_priorities_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _pf_can('planning.priority.manage'),
    'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', pr.id, 'name', pr.name, 'description', pr.description, 'sort', pr.sort, 'active', pr.active, 'sample', pr.sample,
        'goals', (select count(*) from pf_goals g where g.priority = pr.id and _pf_can_see(g.plan)),
        'planned', (select coalesce(sum(f.planned), 0) from pf_goals g join pf_objectives o on o.goal = g.id join pf_strategies s on s.objective = o.id join pf_funding f on f.strategy = s.id
                     where g.priority = pr.id and not f.withdrawn and _pf_can_see(g.plan))) order by pr.active desc, pr.sort, pr.name), '[]') from pf_priorities pr))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

-- ------------------------------------------------------------------ the App: a person's to-dos (Core providers, 0208)
create or replace function planning_action_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select a.id::text, 'Do: ' || a.title, (select p.title from pf_plans p where p.id = _pf_plan_of('strategy', a.strategy)), a.due_on,
         '#/planning_funding/plans?plan=' || _pf_plan_of('strategy', a.strategy)
    from pf_actions a where a.owner = current_person_id() and a.status = 'Open'
$$;
create or replace function planning_approve_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select p.id::text, 'Review ' || p.title, 'Submitted by ' || coalesce(_pf_person(p.submitted_by), 'someone') , null::date, '#/planning_funding/plans?plan=' || p.id
    from pf_plans p
   where p.status = 'Submitted' and check_authority(current_person_id(), 'planning.plan.approve', 'improvement_planning', null, array[p.submitted_by]) is null
$$;
revoke all on function planning_action_todo(jsonb), planning_approve_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'planning.action', 'planning', 'planning_action_todo(jsonb)', 'Action steps assigned to you in an improvement plan');
select _register_provider('todo', 'planning.approve', 'planning', 'planning_approve_todo(jsonb)', 'Improvement plans waiting for your approval');

select _hand_functions_to_app();
