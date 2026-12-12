-- 0193 Elevate Stack, phase 7: principals and other campus administrators (docs/work-orders/2026-12-09-elevate.md;
-- design in docs/design/elevate.md, "Phase 7"). Rules: 19 TAC 150.1021-150.1028 and Education Code 21.354, 21.3541,
-- read 2026-12-09 (baseline TX-2026.12.1).
--
--   * T-PESS can now be adopted: its five performance levels are named in 150.1022(e). Its standards and indicators
--     are the names already in the library; the descriptor text is still the district's to load from the rubric.
--   * The principal's year (150.1023): a pre-evaluation conference, at least one goal about the principal's own
--     practice (150.1022(c)), a mid-year conference, an end-of-year conference, each goal rated, campus growth rated
--     (150.1022(f)), and the written summative. A self-assessment is recorded if the principal writes one.
--   * A framework for principals is never assigned to anyone but a principal. For an assistant principal or another
--     campus administrator the district adapts it as its own framework, with the job description it fits, as 150.1028
--     allows; that copy goes through the district's own approval like any local framework (Educ. Code 21.354(c)(2)).

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the library
insert into elv_library (key, name, short, kind, version, status, source, adoptable, gate, levels, structure, read_on, note)
select 'tpess-150', name, short, kind, '2016 (19 TAC 150.1022)', 'In effect', 'tac-150-bb', true, null,
       '[{"rank":5,"name":"Distinguished"},{"rank":4,"name":"Accomplished"},{"rank":3,"name":"Proficient"},{"rank":2,"name":"Developing"},{"rank":1,"name":"Improvement Needed"}]'::jsonb,
       structure, date '2026-12-09',
       'The five standards and 21 indicators as named on tpess.org, rated on the five levels 19 TAC 150.1022(e) names. Descriptor text is not copied; load it from the published rubric before approving. Counted by the rules of 150.1022 to 150.1025.'
  from elv_library where key = 'tpess'
on conflict (key) do nothing;
update elv_library set note = 'Kept as first loaded. T-PESS is adopted from the entry "tpess-150", whose levels were read in 19 TAC 150.1022(e).' where key = 'tpess';

-- ------------------------------------------------------------------ the principal's year
alter table elv_conferences drop constraint elv_conferences_kind_check;
alter table elv_conferences add constraint elv_conferences_kind_check check (kind in ('Goal setting', 'Pre-conference', 'Pre-evaluation', 'Post-conference', 'Mid-year', 'End of year', 'Other'));
alter table elv_goals drop constraint elv_goals_kind_check;
alter table elv_goals add constraint elv_goals_kind_check check (kind in ('Professional growth', 'Student growth', 'Principal practice', 'Campus goal'));

create table elv_goal_ratings (
  goal uuid primary key references elv_goals(id), level_rank int not null, rationale text not null check (length(trim(rationale)) >= 20),
  by uuid not null references people(id), at timestamptz not null default now()
);
create table elv_self_assessments (
  id bigserial primary key, evaluation uuid not null references elv_evaluations(id), body text not null check (length(trim(body)) >= 20),
  by uuid not null references people(id), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['elv_goal_ratings', 'elv_self_assessments']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_goal_ratings', 'elv_self_assessments']::regclass[]) t;
create index on elv_self_assessments (evaluation);
revoke select on elv_goal_ratings, elv_self_assessments from authenticated;
create trigger elv_self_assessments_once before update or delete on elv_self_assessments for each row execute function _elv_written_once();

-- Goals: a principal's are about their practice or their campus; a teacher's are professional growth or student growth.
select pg_temp._elv_patch('elevate_goal_save(uuid, jsonb)'::regprocedure,
  $x$    if coalesce(f ->> 'kind', '') not in ('Professional growth', 'Student growth') then return refuse(act, 'A goal is a professional growth goal or a student growth goal. They are not the same thing.'); end if;$x$,
  $x$    if (select kind from elv_frameworks where id = e.framework) = 'Principal' then
      if coalesce(f ->> 'kind', '') not in ('Principal practice', 'Campus goal') then return refuse(act, 'A principal''s goal is about the principal''s own practice or about the campus. At least one is about practice (19 TAC 150.1022(c)).'); end if;
    elsif coalesce(f ->> 'kind', '') not in ('Professional growth', 'Student growth') then return refuse(act, 'A goal is a professional growth goal or a student growth goal. They are not the same thing.'); end if;$x$);

select pg_temp._elv_patch('elevate_conference_save(uuid, jsonb)'::regprocedure,
  $x$not in ('Goal setting', 'Pre-conference', 'Post-conference', 'Mid-year', 'End of year', 'Other')$x$,
  $x$not in ('Goal setting', 'Pre-conference', 'Pre-evaluation', 'Post-conference', 'Mid-year', 'End of year', 'Other')$x$);

-- Each agreed goal of a principal is rated on the framework's levels, with a reason (150.1022(e)).
create or replace function elevate_goal_rate(p_goal uuid, p_rank int, p_rationale text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); g elv_goals; e elv_evaluations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into g from elv_goals where id = p_goal;
  select * into e from elv_evaluations where id = g.evaluation;
  if g.id is null or e.appraiser <> current_person_id() then return refuse('elevate.appraise', 'Only the assigned appraiser rates a goal.'); end if;
  if e.status not in ('Assigned', 'In progress') then return refuse('elevate.appraise', 'The summative has been shared.'); end if;
  if (select kind from elv_frameworks where id = e.framework) <> 'Principal' then return refuse('elevate.appraise', 'Goals are rated in a principal''s appraisal (19 TAC 150.1022(e)).'); end if;
  if g.status = 'Draft' then return refuse('elevate.appraise', 'Agree the goal first.'); end if;
  if not exists (select 1 from elv_framework_levels where framework = e.framework and rank = p_rank) then return refuse('elevate.appraise', 'That is not a performance level of this framework.'); end if;
  if length(coalesce(trim(p_rationale), '')) < 20 then return refuse('elevate.appraise', 'Write the reason for the rating.'); end if;
  insert into elv_goal_ratings (goal, level_rank, rationale, by) values (p_goal, p_rank, trim(p_rationale), current_person_id())
  on conflict (goal) do update set level_rank = excluded.level_rank, rationale = excluded.rationale, by = excluded.by, at = now();
  return a;
end $$;

-- The principal's own reflection, kept as written.
create or replace function elevate_self_assess(p_evaluation uuid, p_body text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.self'); e elv_evaluations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if e.id is null or e.employee <> current_person_id() then return refuse('elevate.self', 'No such appraisal of yours.'); end if;
  if e.status = 'Closed' then return refuse('elevate.self', 'This appraisal is closed.'); end if;
  if length(coalesce(trim(p_body), '')) < 20 then return refuse('elevate.self', 'Write your self-assessment.'); end if;
  insert into elv_self_assessments (evaluation, body, by) values (p_evaluation, trim(p_body), current_person_id());
  perform _elv_log(p_evaluation, 'Self-assessment written', 'The employee wrote a self-assessment.');
  return a;
end $$;

-- The T-PESS summative: the three conferences held, a practice goal agreed, every agreed goal rated (150.1022(c), (e); 150.1023).
select pg_temp._elv_patch('elevate_summative_share(uuid)'::regprocedure,
  $x$  if _elv_rulebook(e.framework) = 'T-PESS' and not exists (select 1 from elv_ratings where evaluation = e.id and code = 'CG') then$x$,
  $x$  if _elv_rulebook(e.framework) = 'T-PESS' then
    select string_agg(k, ', ' order by k) into missing from unnest(array['Pre-evaluation', 'Mid-year', 'End of year']) k
     where not exists (select 1 from elv_conferences c where c.evaluation = e.id and c.kind = k and c.held_at is not null);
    if missing is not null then return refuse('elevate.appraise', format('A T-PESS year has a pre-evaluation, a mid-year and an end-of-year conference (19 TAC 150.1023). Not yet held: %s.', missing)); end if;
    if not exists (select 1 from elv_goals g where g.evaluation = e.id and g.kind = 'Principal practice' and g.status <> 'Draft') then
      return refuse('elevate.appraise', 'At least one agreed goal is about the principal''s own practice (19 TAC 150.1022(c)).'); end if;
    if exists (select 1 from elv_goals g where g.evaluation = e.id and g.status <> 'Draft' and not exists (select 1 from elv_goal_ratings r where r.goal = g.id)) then
      return refuse('elevate.appraise', 'Every agreed goal is rated (19 TAC 150.1022(e)).'); end if;
  end if;
  if _elv_rulebook(e.framework) = 'T-PESS' and not exists (select 1 from elv_ratings where evaluation = e.id and code = 'CG') then$x$);

-- ------------------------------------------------------------------ who a principal framework is for
-- A framework for principals goes to a person who leads a campus. Anyone else is appraised under a framework the
-- district adapted for their job (150.1028(b)).
select pg_temp._elv_patch('elevate_assign(uuid, uuid, uuid, uuid, uuid, text)'::regprocedure,
  $x$  if exists (select 1 from elv_evaluations where cycle = p_cycle and employee = p_employee and framework = p_framework) then$x$,
  $x$  if fw.kind = 'Principal' and not exists (select 1 from org_units u where u.head_person = p_employee and u.kind = 'campus') then
    return refuse('elevate.office.manage', format('%s does not lead a campus. A framework for principals is used for another campus administrator only as the district adapts it to their job description (19 TAC 150.1028(b)).', pn)); end if;
  if exists (select 1 from elv_evaluations where cycle = p_cycle and employee = p_employee and framework = p_framework) then$x$);

-- The governance record of a campus administrator framework names the job description it fits.
select pg_temp._elv_patch('elevate_framework_save(uuid, jsonb)'::regprocedure,
  $x$'superintendent_recommendation', 'criteria_statement', 'esc_submission', 'pilot_participant']$x$,
  $x$'superintendent_recommendation', 'criteria_statement', 'esc_submission', 'pilot_participant', 'job_description', 'adapted_from']$x$);
select pg_temp._elv_patch('_elv_framework_gaps(uuid)'::regprocedure,
  $x$  if r.effective_from is null then$x$,
  $x$  if r.kind = 'Campus administrator' and g ->> 'job_description' is null then
    out := out || 'The job description this framework fits is not recorded (19 TAC 150.1028(b): the rubric and its parts are changed to fit it).'::text; end if;
  if r.effective_from is null then$x$);

-- Adapt an approved principal framework for other campus administrators: a local draft with its parts and levels,
-- which the district then changes to fit the job and approves like any local framework.
create or replace function elevate_framework_adapt(p_from uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.framework.draft', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); src elv_frameworks; fid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into src from elv_frameworks where id = p_from;
  if src.id is null or src.kind <> 'Principal' or src.status <> 'Active' then return refuse('elevate.framework.draft', 'Adapt an approved framework for principals.'); end if;
  if length(coalesce(trim(f ->> 'name'), '')) < 3 or length(coalesce(trim(f ->> 'short'), '')) < 2 then return refuse('elevate.framework.draft', 'Give the adapted framework a name and a short name of its own.'); end if;
  if trim(f ->> 'short') ~* '^t-?[tp]ess' then return refuse('elevate.framework.draft', 'An adapted framework is the district''s own, so it is not named T-TESS or T-PESS.'); end if;
  if exists (select 1 from elv_frameworks where short = trim(f ->> 'short') and version = '1') then return refuse('elevate.framework.draft', 'That short name is already used.'); end if;
  insert into elv_frameworks (name, short, kind, origin, version, drafted_by, governance)
    values (trim(f ->> 'name'), trim(f ->> 'short'), 'Campus administrator', 'Local', '1', current_person_id(), jsonb_build_object('adapted_from', src.short || ', version ' || src.version)) returning id into fid;
  insert into elv_framework_levels (framework, rank, name) select fid, rank, name from elv_framework_levels where framework = p_from;
  insert into elv_framework_items (framework, kind, code, parent, name, guiding, applies_note, sort) select fid, kind, code, parent, name, guiding, applies_note, sort from elv_framework_items where framework = p_from;
  return a || jsonb_build_object('id', fid);
end $$;

-- ------------------------------------------------------------------ what the appraisal screen shows
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$'rulebook', _elv_rulebook(e.framework),$x$,
  $x$'rulebook', _elv_rulebook(e.framework), 'kind', f.kind,
      'self_assessments', (select coalesce(jsonb_agg(jsonb_build_object('body', s.body, 'at', s.at) order by s.at), '[]') from elv_self_assessments s where s.evaluation = e.id),
      'goal_ratings', case when (select ok from show_ratings) then (select coalesce(jsonb_agg(jsonb_build_object('goal', r.goal, 'level', l.name, 'rank', r.level_rank, 'rationale', r.rationale) order by r.at), '[]')
          from elv_goal_ratings r join elv_goals g on g.id = r.goal left join elv_framework_levels l on l.framework = e.framework and l.rank = r.level_rank where g.evaluation = e.id) else '[]'::jsonb end,
      'principal_steps', case when f.kind = 'Principal' then (select jsonb_agg(jsonb_build_object('step', k, 'done', exists (select 1 from elv_conferences c where c.evaluation = e.id and c.kind = k and c.held_at is not null)) order by o)
          from unnest(array['Pre-evaluation', 'Mid-year', 'End of year']) with ordinality x(k, o)) end,$x$);

grant execute on function elevate_goal_rate(uuid, int, text), elevate_self_assess(uuid, text), elevate_framework_adapt(uuid, jsonb) to authenticated;
select _hand_functions_to_app();
