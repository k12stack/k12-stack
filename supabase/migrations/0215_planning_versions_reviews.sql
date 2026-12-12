-- 0215 Planning and Funding Stack, phase 3: versions, copy-forward, review cycles, overdue work, bulk loading
-- (docs/work-orders/2026-12-11-planning-funding.md; design in docs/design/planning-funding.md).
--
-- Rules set here:
--   * A change to an approved plan is a new version. The new version is a draft copy; the approved one stays in force
--     and sealed until the new one is approved by a second person. Then the old one is marked superseded, and the
--     work under it (action steps, measurements, reviews, each strategy's status) moves to the new version, so nothing
--     done is lost and nothing is counted twice.
--   * A plan is copied forward to the next school year as a new draft. Dates and fiscal years move a year. Last
--     year's plan is not touched and its measurements stay with it.
--   * A goal keeps its identity across versions (its line), so a campus goal that supports a district goal still
--     supports it after the district plan is revised.
--   * A review is one objective looked at in one review window. The district sets the windows (Educ. Code
--     11.252(a)(8) asks for formative evaluation criteria and 11.253(d)(7) for periodic measurement; neither sets
--     dates, so the dates are the district's). The review records the latest measurement on file as its actual value;
--     a person writes the rest. A filed review is not edited.
--   * Overdue work is shown to whoever leads the plan after the district's number of days. Nothing is reassigned by
--     the system.

-- ------------------------------------------------------------------ schema
alter table pf_plans add column revises uuid references pf_plans(id), add column copied_from uuid references pf_plans(id);
alter table pf_plans drop constraint pf_plans_status_check;
alter table pf_plans add constraint pf_plans_status_check check (status in ('Draft', 'Submitted', 'Returned', 'Approved', 'Superseded'));
alter table pf_goals add column line uuid, add column copied_from uuid references pf_goals(id);          -- line: the goal's identity across versions (null means its own id)
alter table pf_objectives add column copied_from uuid references pf_objectives(id);
alter table pf_strategies add column copied_from uuid references pf_strategies(id);

create table pf_review_windows (
  id uuid primary key default gen_random_uuid(),
  school_year text not null check (school_year ~ '^[0-9]{4}-[0-9]{2}$'),
  name text not null check (length(trim(name)) >= 3),
  kind text not null check (kind in ('Formative', 'Summative')),
  opens_on date not null, due_on date not null check (due_on >= opens_on),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table pf_reviews (
  id uuid primary key default gen_random_uuid(),
  objective uuid not null references pf_objectives(id), review_window uuid not null references pf_review_windows(id),
  status text not null default 'Draft' check (status in ('Draft', 'Filed')),
  expected numeric, actual numeric, actual_on date,        -- expected: where the objective would be by the window's due date on a straight line; actual: the latest measurement on file
  implementation text check (implementation in ('Not started', 'Under way', 'Done', 'Stopped')),
  evidence text, obstacles text, corrective text, changes text, next_review_on date,
  reviewer uuid references people(id), filed_at timestamptz, created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['pf_review_windows', 'pf_reviews']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pf_review_windows', 'pf_reviews']::regclass[]) t;
create unique index pf_review_windows_one on pf_review_windows (org_id, school_year, lower(name));
create unique index pf_reviews_one on pf_reviews (org_id, objective, review_window);
create index on pf_plans (revises);
revoke select on pf_review_windows, pf_reviews from authenticated;

insert into authority_rules (action, role_min, level_min, note, org_id, department)
select 'planning.review.manage', 'Manager', null, 'Planning and Accountability Manager and above set the review windows', o.id,
       (select u.id from org_units u where u.org_id = o.id and u.id = 'improvement_planning')
  from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'planning.review.manage');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'planning_escalate_days', '7'::jsonb, 'A district choice. No law sets the number. An action step this many days past its due date is shown to whoever leads the plan. Nothing is reassigned by the system.',
       'Planning and Funding', 'Days overdue before an action step is shown to the plan''s lead', 'number', 'department:improvement_planning'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'planning_escalate_days');

-- ------------------------------------------------------------------ the seal knows a superseded plan
create or replace function _pf_plan_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if old.status = 'Superseded' and to_jsonb(new) is distinct from to_jsonb(old) then
    raise exception 'A superseded plan does not change.' using errcode = 'check_violation'; end if;
  if old.status = 'Approved' and (to_jsonb(new) - 'status' - 'board_action' - 'board_action_on') is distinct from (to_jsonb(old) - 'status' - 'board_action' - 'board_action_on') then
    raise exception 'An approved plan is sealed. A change is a new version.' using errcode = 'check_violation'; end if;
  if old.status = 'Approved' and new.status not in ('Approved', 'Superseded') then
    raise exception 'An approved plan is sealed. A change is a new version.' using errcode = 'check_violation'; end if;
  return new;
end $$;

do $$
declare d text;
begin
  d := pg_get_functiondef('_pf_sealed'::regproc);
  if position('if st = ''Approved'' then' in d) = 0 then raise exception '_pf_sealed is not the function 0214 wrote'; end if;
  execute replace(d, 'if st = ''Approved'' then', 'if st in (''Approved'', ''Superseded'') then');
  d := pg_get_functiondef('_pf_can_see'::regproc);
  if position('p.status = ''Approved'' and' in d) = 0 then raise exception '_pf_can_see is not the function 0214 wrote'; end if;
  execute replace(d, 'p.status = ''Approved'' and', 'p.status in (''Approved'', ''Superseded'') and');
end $$;

create or replace function _pf_edit_refusal(p_plan uuid) returns text language sql stable security definer set search_path = public as $$
  select case
    when p.id is null then 'No such plan.'
    when p.status = 'Superseded' then 'This version was replaced by a newer one and does not change.'
    when p.status = 'Approved' then 'This plan is approved and sealed. To change it, start a new version.'
    when p.status = 'Submitted' then 'This plan is waiting for approval. It can be edited again if it is returned.'
    when not (_pf_can('planning.plan.manage') or p.owner = current_person_id() or _pf_leads(p.unit)) then 'You can edit only the plan of the campus or department you lead, or a plan you own.'
  end
  from (select 1) x left join pf_plans p on p.id = p_plan
$$;

-- A plan that counts: one a person may see and that has not been replaced. Totals use this, so a superseded version
-- is never added to its successor.
create or replace function _pf_can_count(p_plan uuid) returns boolean language sql stable security definer set search_path = public as $$
  select _pf_can_see(p_plan) and exists (select 1 from pf_plans p where p.id = p_plan and p.status <> 'Superseded')
$$;
revoke all on function _pf_can_count(uuid) from public, anon, authenticated;
do $$
declare f text; d text;
begin
  foreach f in array array['pf_overview', 'pf_funding_overview', 'pf_progress_overview', 'pf_requirements_overview', 'pf_priorities_overview'] loop
    d := pg_get_functiondef(f::regproc);
    if position('_pf_can_see(' in d) = 0 then raise exception '% does not ask _pf_can_see', f; end if;
    execute replace(d, '_pf_can_see(', '_pf_can_count(');
  end loop;
  -- the district goals a campus may support: those of the district plan in force (or its first draft, before any approval)
  d := pg_get_functiondef('pf_plan'::regproc);
  if position('where p.kind <> ''District'' and d.kind = ''District'' and d.school_year = p.school_year)' in d) = 0 then raise exception 'pf_plan is not the function 0214 wrote'; end if;
  execute replace(d, 'where p.kind <> ''District'' and d.kind = ''District'' and d.school_year = p.school_year)',
    'where p.kind <> ''District'' and d.id = (select x.id from pf_plans x where x.kind = ''District'' and x.school_year = p.school_year and x.status <> ''Superseded'' order by (x.status = ''Approved'') desc, x.version desc limit 1))');
end $$;

-- The campus rule follows a goal's line, so it survives a new version of the district plan.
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
              and not exists (select 1 from pf_goals cg join pf_goals sg on sg.id = cg.supports
                               where cg.plan = p.id and coalesce(sg.line, sg.id) = coalesce(dg.line, dg.id)))
         then 'A campus goal under each district goal marked required for every campus' end], null)
  from pf_plans p where p.id = p_plan
$$;

-- ------------------------------------------------------------------ copying a plan's content
-- Copies needs, goals, objectives, strategies and planned funding from one plan into another (an empty draft).
-- p_years moves dates and fiscal years; p_same_line keeps each goal's identity (a new version) or starts a new one (a new year).
create or replace function _pf_copy_tree(p_from uuid, p_to uuid, p_years int, p_same_line boolean) returns void language plpgsql security definer set search_path = public as $$
declare g record; o record; s record; ng uuid; no_ uuid; ns uuid; me uuid := current_person_id(); yr text := (select school_year from pf_plans where id = p_to);
        iv interval := make_interval(years => p_years);
begin
  insert into pf_needs (plan, category, kind, statement, data_source, root_cause, priority, addresses, created_by)
    select p_to, category, kind, statement, data_source, root_cause, priority, addresses, me from pf_needs where plan = p_from order by created_at, id;
  for g in select * from pf_goals where plan = p_from order by seq, created_at, id loop
    insert into pf_goals (plan, priority, supports, title, description, required_for_campuses, seq, created_by, copied_from, line)
      values (p_to, g.priority,
              case when p_years = 0 then g.supports
                   else (select x.id from pf_goals x join pf_plans d on d.id = x.plan
                          where x.copied_from = g.supports and d.kind = 'District' and d.school_year = yr and d.status <> 'Superseded' order by d.version desc limit 1) end,
              g.title, g.description, g.required_for_campuses, g.seq, me, g.id, case when p_same_line then coalesce(g.line, g.id) end)
      returning id into ng;
    for o in select * from pf_objectives where goal = g.id order by seq, created_at, id loop
      insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by, copied_from)
        values (ng, o.statement, o.measure, o.population, o.unit, o.baseline, o.target, (o.starts_on + iv)::date, (o.due_on + iv)::date, o.owner, o.addresses, o.seq, me, o.id)
        returning id into no_;
      for s in select * from pf_strategies where objective = o.id order by seq, created_at, id loop
        insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by, copied_from)
          values (no_, s.description, s.owner, s.department, (s.starts_on + iv)::date, (s.ends_on + iv)::date, case when p_years = 0 then s.status else 'Not started' end,
                  s.monitoring, s.formative, s.addresses, s.seq, me, s.id)
          returning id into ns;
        insert into pf_funding (strategy, source, account, grant_ref, fiscal_year, planned, note, entered_by)
          select ns, source, account, grant_ref, fiscal_year + p_years, planned, note, me from pf_funding where strategy = s.id and not withdrawn order by created_at, planned desc, id;
      end loop;
    end loop;
  end loop;
end $$;
revoke all on function _pf_copy_tree(uuid, uuid, int, boolean) from public, anon, authenticated;

create or replace function pf_revise_plan(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); pl pf_plans; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pf_plans where id = p_id;
  if not found then return refuse('planning.plan.contribute', 'No such plan.'); end if;
  if not (_pf_can('planning.plan.manage') or pl.owner = current_person_id() or _pf_leads(pl.unit)) then
    return refuse('planning.plan.contribute', 'You can start a new version only of the plan of the campus or department you lead, or a plan you own.'); end if;
  if pl.status <> 'Approved' then return refuse('planning.plan.contribute', case when pl.status = 'Superseded' then 'This version was already replaced. Open the plan in force.' else 'Only an approved plan gets a new version. This one can still be edited.' end); end if;
  if exists (select 1 from pf_plans where revises = p_id) then return refuse('planning.plan.contribute', 'A new version of this plan is already being drafted. Open that one.'); end if;
  insert into pf_plans (kind, unit, school_year, title, version, owner, drafted_by, revises, sample)
    values (pl.kind, pl.unit, pl.school_year, pl.title, pl.version + 1, pl.owner, current_person_id(), pl.id, pl.sample) returning id into id_;
  perform _pf_copy_tree(p_id, id_, 0, true);
  perform _publish('planning.plan.revision_started', jsonb_build_object('plan', id_, 'revises', p_id, 'version', pl.version + 1), null);
  return a || jsonb_build_object('id', id_, 'version', pl.version + 1);
end $$;

create or replace function pf_copy_plan_forward(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); pl pf_plans; id_ uuid; yr text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into pl from pf_plans where id = p_id;
  if not found then return refuse('planning.plan.contribute', 'No such plan.'); end if;
  if not (_pf_can('planning.plan.manage') or pl.owner = current_person_id() or _pf_leads(pl.unit)) then
    return refuse('planning.plan.contribute', 'You can copy forward only the plan of the campus or department you lead, or a plan you own.'); end if;
  if pl.kind = 'District' and not _pf_can('planning.plan.manage') then return refuse('planning.plan.contribute', 'The district plan is started by Planning and Accountability.'); end if;
  if pl.status <> 'Approved' then return refuse('planning.plan.contribute', 'Copy forward the approved plan that is in force.'); end if;
  yr := (left(pl.school_year, 4)::int + 1)::text || '-' || lpad(((right(pl.school_year, 2)::int + 1) % 100)::text, 2, '0');
  if exists (select 1 from pf_plans where kind = pl.kind and unit is not distinct from pl.unit and school_year = yr) then
    return refuse('planning.plan.contribute', 'There is already a ' || yr || ' plan for ' || _pf_unit_name(pl.unit) || '. Open that one.'); end if;
  insert into pf_plans (kind, unit, school_year, title, version, owner, drafted_by, copied_from, sample)
    values (pl.kind, pl.unit, yr, replace(pl.title, pl.school_year, yr), 1, pl.owner, current_person_id(), pl.id, pl.sample) returning id into id_;
  perform _pf_copy_tree(p_id, id_, 1, false);
  return a || jsonb_build_object('id', id_, 'school_year', yr);
end $$;

-- Starting a plan: where an approved plan exists, the way forward is a new version of it.
do $$
declare d text := pg_get_functiondef('pf_create_plan'::regproc);
begin
  if position('is approved and sealed. A new version of an approved plan is not built yet.' in d) = 0 then raise exception 'pf_create_plan is not the function 0214 wrote'; end if;
  d := replace(d, 'is approved and sealed. A new version of an approved plan is not built yet.', 'already exists. Open it and start a new version.');
  if position('school_year = p_school_year and status <> ''Approved'')' in d) = 0 then raise exception 'pf_create_plan is not the function 0214 wrote (2)'; end if;
  execute replace(d, 'school_year = p_school_year and status <> ''Approved'')', 'school_year = p_school_year and status not in (''Approved'', ''Superseded''))');
end $$;

-- Approval. For a new version: the old one is superseded and the work under it moves across.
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
  if pl.revises is not null then
    -- the work follows the plan: steps, measurements, reviews and each strategy's status move to the new version
    update pf_strategies n set status = o.status from pf_strategies o
     where o.id = n.copied_from and n.objective in (select ob.id from pf_objectives ob join pf_goals g on g.id = ob.goal where g.plan = p_id) and n.status is distinct from o.status;
    update pf_actions x set strategy = n.id from pf_strategies n
     where n.copied_from = x.strategy and n.objective in (select ob.id from pf_objectives ob join pf_goals g on g.id = ob.goal where g.plan = p_id);
    update pf_measurements m set objective = n.id from pf_objectives n
     where n.copied_from = m.objective and n.goal in (select g.id from pf_goals g where g.plan = p_id);
    update pf_reviews r set objective = n.id from pf_objectives n
     where n.copied_from = r.objective and n.goal in (select g.id from pf_goals g where g.plan = p_id);
    update pf_plans set status = 'Superseded' where id = pl.revises and status = 'Approved';
  end if;
  seal := encode(sha256(convert_to(jsonb_build_object('kind', pl.kind, 'unit', pl.unit, 'school_year', pl.school_year, 'title', pl.title, 'version', pl.version, 'content', _pf_tree(p_id))::text, 'UTF8')), 'hex');
  update pf_plans set status = 'Approved', approved_by = current_person_id(), approved_at = now(), content_sha256 = seal where id = p_id;
  ev := _publish('planning.plan.approved', jsonb_build_object('plan', p_id, 'kind', pl.kind, 'unit', pl.unit, 'school_year', pl.school_year, 'version', pl.version, 'sha256', seal, 'supersedes', pl.revises), null);
  perform notify(pl.submitted_by, 'planning.plan_decided', jsonb_build_object('plan', pl.title, 'decision', 'approved', 'reason', ''), ev);
  return a || jsonb_build_object('id', p_id, 'status', 'Approved', 'sha256', seal, 'supersedes', pl.revises);
end $$;

-- ------------------------------------------------------------------ review windows and reviews
create or replace function pf_save_review_window(p_id uuid, p_school_year text, p_name text, p_kind text, p_opens_on date, p_due_on date) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.review.manage', 'improvement_planning'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_school_year, '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('planning.review.manage', 'Write the school year like 2026-27.'); end if;
  if length(trim(coalesce(p_name, ''))) < 3 then return refuse('planning.review.manage', 'Give the review a name, for example Fall formative review.'); end if;
  if p_kind not in ('Formative', 'Summative') then return refuse('planning.review.manage', 'A review is formative or summative.'); end if;
  if p_opens_on is null or p_due_on is null or p_due_on < p_opens_on then return refuse('planning.review.manage', 'Give the day the review opens and the day it is due, in that order.'); end if;
  if exists (select 1 from pf_review_windows where school_year = p_school_year and lower(name) = lower(trim(p_name)) and id is distinct from p_id) then
    return refuse('planning.review.manage', 'There is already a review with that name in ' || p_school_year || '.'); end if;
  if p_id is null then
    insert into pf_review_windows (school_year, name, kind, opens_on, due_on, created_by) values (p_school_year, trim(p_name), p_kind, p_opens_on, p_due_on, current_person_id()) returning id into id_;
  else
    if exists (select 1 from pf_reviews where review_window = p_id and status = 'Filed') and
       exists (select 1 from pf_review_windows where id = p_id and (school_year, kind) is distinct from (p_school_year, p_kind)) then
      return refuse('planning.review.manage', 'Reviews have been filed in this window. Its year and kind no longer change; its name and dates can.'); end if;
    update pf_review_windows set school_year = p_school_year, name = trim(p_name), kind = p_kind, opens_on = p_opens_on, due_on = p_due_on where id = p_id returning id into id_;
    if id_ is null then return refuse('planning.review.manage', 'No such review window.'); end if;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

-- Where an objective would stand on a given day if it moved in a straight line from baseline to target.
create or replace function _pf_expected(p_baseline numeric, p_target numeric, p_starts date, p_due date, p_on date) returns numeric language sql immutable set search_path = public as $$
  select case when p_baseline is null or p_target is null or p_starts is null or p_due is null or p_due <= p_starts then null
              else round(p_baseline + (p_target - p_baseline) * least(1, greatest(0, (p_on - p_starts)::numeric / (p_due - p_starts))), 2) end
$$;
revoke all on function _pf_expected(numeric, numeric, date, date, date) from public, anon, authenticated;

create or replace function pf_save_review(p_objective uuid, p_window uuid, p_fields jsonb, p_file boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('planning.plan.contribute'); o pf_objectives; pl pf_plans; w pf_review_windows; r pf_reviews; f jsonb := coalesce(p_fields, '{}'); m record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from pf_objectives where id = p_objective;
  if not found then return refuse('planning.plan.contribute', 'No such objective.'); end if;
  select * into pl from pf_plans where id = _pf_plan_of('objective', p_objective);
  select * into w from pf_review_windows where id = p_window;
  if not found then return refuse('planning.plan.contribute', 'No such review window.'); end if;
  if not (o.owner = current_person_id() or pl.owner = current_person_id() or _pf_leads(pl.unit) or _pf_can('planning.plan.manage')) then
    return refuse('planning.plan.contribute', 'The objective''s responsible person, whoever leads the plan, or Planning and Accountability writes its review.'); end if;
  if pl.status <> 'Approved' then return refuse('planning.plan.contribute', 'A review is written against the approved plan in force.'); end if;
  if w.school_year <> pl.school_year then return refuse('planning.plan.contribute', 'That review window belongs to another school year.'); end if;
  if w.opens_on > _pf_today() then return refuse('planning.plan.contribute', 'This review opens on ' || to_char(w.opens_on, 'FMMonth FMDD, YYYY') || '.'); end if;
  select * into r from pf_reviews where objective = p_objective and review_window = p_window;
  if r.status = 'Filed' then return refuse('planning.plan.contribute', 'This review was filed and is not edited.'); end if;
  if f ->> 'implementation' is not null and f ->> 'implementation' not in ('Not started', 'Under way', 'Done', 'Stopped') then return refuse('planning.plan.contribute', 'Choose the implementation status from the list.'); end if;
  if coalesce(p_file, false) then
    if nullif(f ->> 'implementation', '') is null then return refuse('planning.plan.contribute', 'Say where implementation stands before filing.'); end if;
    if length(trim(coalesce(f ->> 'evidence', ''))) < 5 then return refuse('planning.plan.contribute', 'Name the evidence the review rests on before filing.'); end if;
  end if;
  select value, on_date into m from pf_measurements where objective = p_objective order by on_date desc, created_at desc limit 1;
  if r.id is null then
    insert into pf_reviews (objective, review_window, reviewer) values (p_objective, p_window, current_person_id()) returning * into r;
  end if;
  update pf_reviews set implementation = nullif(f ->> 'implementation', ''), evidence = nullif(trim(f ->> 'evidence'), ''), obstacles = nullif(trim(f ->> 'obstacles'), ''),
         corrective = nullif(trim(f ->> 'corrective'), ''), changes = nullif(trim(f ->> 'changes'), ''), next_review_on = nullif(f ->> 'next_review_on', '')::date,
         reviewer = current_person_id(), expected = _pf_expected(o.baseline, o.target, o.starts_on, o.due_on, least(w.due_on, _pf_today())), actual = m.value, actual_on = m.on_date,
         status = case when coalesce(p_file, false) then 'Filed' else 'Draft' end, filed_at = case when coalesce(p_file, false) then now() end
   where id = r.id;
  if coalesce(p_file, false) then
    perform _publish('planning.review.filed', jsonb_build_object('review', r.id, 'objective', p_objective, 'plan', pl.id, 'kind', w.kind), null);
  end if;
  return a || jsonb_build_object('id', r.id, 'status', case when coalesce(p_file, false) then 'Filed' else 'Draft' end);
exception when invalid_datetime_format or datetime_field_overflow then return refuse('planning.plan.contribute', 'The next review date is a date.');
end $$;

create or replace function pf_reviews_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id, _pf_today() today),
  objs as (select o.*, p.id plan_id, p.title plan_title, p.unit plan_unit, p.owner plan_owner, p.school_year, p.sample
             from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan where p.status = 'Approved' and _pf_can_see(p.id))
  select jsonb_build_object('allowed', true, 'can_manage', _pf_can('planning.review.manage'), 'escalate_days', coalesce(setting_num('planning_escalate_days'), 7),
    'this_year', to_char((select today from me) - interval '7 months', 'YYYY') || '-' || to_char((select today from me) + interval '5 months', 'YY'),
    'sample', exists (select 1 from objs where sample),
    'windows', (select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'school_year', w.school_year, 'name', w.name, 'kind', w.kind, 'opens_on', w.opens_on, 'due_on', w.due_on, 'sample', w.sample,
        'open', w.opens_on <= me.today, 'past_due', w.due_on < me.today,
        'objectives', (select count(*) from objs o where o.school_year = w.school_year),
        'filed', (select count(*) from objs o join pf_reviews r on r.objective = o.id and r.review_window = w.id and r.status = 'Filed' where o.school_year = w.school_year)) order by w.school_year desc, w.opens_on), '[]')
      from pf_review_windows w, me),
    'reviews', (select coalesce(jsonb_agg(jsonb_build_object('objective', o.id, 'window', w.id, 'window_name', w.name, 'kind', w.kind, 'due_on', w.due_on, 'late', w.due_on < me.today,
        'plan', o.plan_id, 'plan_title', o.plan_title, 'unit_name', _pf_unit_name(o.plan_unit), 'statement', o.statement, 'unit', o.unit, 'baseline', o.baseline, 'target', o.target,
        'owner_name', _pf_person(o.owner), 'status', coalesce(r.status, 'Not started'), 'filed_at', r.filed_at, 'reviewer', _pf_person(r.reviewer),
        'expected', coalesce(r.expected, _pf_expected(o.baseline, o.target, o.starts_on, o.due_on, least(w.due_on, me.today))),
        'actual', case when r.status = 'Filed' then r.actual else (select value from pf_measurements m where m.objective = o.id order by on_date desc, created_at desc limit 1) end,
        'actual_on', case when r.status = 'Filed' then r.actual_on else (select on_date from pf_measurements m where m.objective = o.id order by on_date desc, created_at desc limit 1) end,
        'implementation', r.implementation, 'evidence', r.evidence, 'obstacles', r.obstacles, 'corrective', r.corrective, 'changes', r.changes, 'next_review_on', r.next_review_on,
        'can_write', o.owner = me.id or o.plan_owner = me.id or _pf_leads(o.plan_unit) or _pf_can('planning.plan.manage'),
        'mine', o.owner = me.id) order by (coalesce(r.status, '') = 'Filed'), w.due_on, o.plan_title, o.seq), '[]')
      from objs o cross join me join pf_review_windows w on w.school_year = o.school_year and w.opens_on <= me.today
      left join pf_reviews r on r.objective = o.id and r.review_window = w.id),
    'overdue', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'owner_name', _pf_person(x.owner), 'due_on', x.due_on, 'days', me.today - x.due_on,
        'plan', p.id, 'plan_title', p.title, 'strategy', s.description) order by x.due_on), '[]')
      from pf_actions x join pf_strategies s on s.id = x.strategy join pf_objectives ob on ob.id = s.objective join pf_goals g on g.id = ob.goal join pf_plans p on p.id = g.plan, me
     where x.status = 'Open' and p.status = 'Approved' and x.due_on <= me.today - coalesce(setting_num('planning_escalate_days'), 7)::int
       and (p.owner = me.id or _pf_leads(p.unit) or _pf_can('planning.view'))))
   where current_person_id() is not null and (select current_level()) between 1 and 5
$$;

-- What the plan page needs beyond the plan itself: its versions and what a person may do next.
create or replace function pf_plan_more(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'revises', p.revises, 'copied_from', p.copied_from,
    'copied_from_title', (select title from pf_plans where id = p.copied_from),
    'can_revise', p.status = 'Approved' and (_pf_can('planning.plan.manage') or p.owner = current_person_id() or _pf_leads(p.unit)) and not exists (select 1 from pf_plans n where n.revises = p.id),
    'can_copy_forward', p.status = 'Approved' and (_pf_can('planning.plan.manage') or (p.kind <> 'District' and (p.owner = current_person_id() or _pf_leads(p.unit)))),
    'draft_version', (select jsonb_build_object('id', n.id, 'version', n.version, 'status', n.status) from pf_plans n where n.revises = p.id and _pf_can_see(n.id)),
    'versions', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'version', v.version, 'status', v.status, 'approved_at', v.approved_at, 'approved_by', _pf_person(v.approved_by),
                   'sha256', v.content_sha256) order by v.version desc), '[]')
                   from pf_plans v where v.kind = p.kind and v.unit is not distinct from p.unit and v.school_year = p.school_year and _pf_can_see(v.id)),
    'reviews', (select coalesce(jsonb_agg(jsonb_build_object('objective', r.objective, 'window_name', w.name, 'kind', w.kind, 'status', r.status, 'filed_at', r.filed_at, 'reviewer', _pf_person(r.reviewer),
                   'expected', r.expected, 'actual', r.actual, 'actual_on', r.actual_on, 'implementation', r.implementation, 'evidence', r.evidence, 'obstacles', r.obstacles,
                   'corrective', r.corrective, 'changes', r.changes, 'next_review_on', r.next_review_on) order by w.opens_on), '[]')
                   from pf_reviews r join pf_review_windows w on w.id = r.review_window
                  where r.status = 'Filed' and r.objective in (select o.id from pf_objectives o join pf_goals g on g.id = o.goal where g.plan = p.id)))
  from pf_plans p where p.id = p_id and _pf_can_see(p.id)
$$;

-- The App: a review that is open and not filed is a to-do for the objective's responsible person.
create or replace function planning_review_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select o.id::text || ':' || w.id::text, w.name || ': ' || left(o.statement, 80), p.title, w.due_on, '#/planning_funding/reviews'
    from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
    join pf_review_windows w on w.school_year = p.school_year and w.opens_on <= _pf_today()
   where p.status = 'Approved' and o.owner = current_person_id()
     and not exists (select 1 from pf_reviews r where r.objective = o.id and r.review_window = w.id and r.status = 'Filed')
$$;
revoke all on function planning_review_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'planning.review', 'planning', 'planning_review_todo(jsonb)', 'Objective reviews that are open and not filed');

-- ------------------------------------------------------------------ bulk loading (scripts/import_spec.py)
do $$
declare d text;
begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''planning_priorities''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'planning_priorities' then
      perform _ok(pf_save_priority((select id from pf_priorities where lower(name) = lower(_cell(r,'name'))), _cell(r,'name'), _cell(r,'description'), coalesce(nullif(_cell(r,'order'), '')::int, 0), true));
      return 'Priority ' || _cell(r,'name');
    when 'planning_review_windows' then
      perform _ok(pf_save_review_window((select id from pf_review_windows where school_year = _cell(r,'school_year') and lower(name) = lower(_cell(r,'name'))),
        _cell(r,'school_year'), _cell(r,'name'), _cell(r,'kind'), _cell(r,'opens_on')::date, _cell(r,'due_on')::date));
      return 'Review window ' || _cell(r,'name');
    when 'student_families' then$x$);
    if position('when ''planning_priorities''' in d) = 0 then raise exception '_import_row did not take the planning kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('planning_priorities', 'Strategic priorities', 'The district''s strategic priorities. A goal in any improvement plan can serve one, so the money planned and the results under a priority add up. A row whose name is already on file updates it.', 'Planning and Accountability (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "Early literacy"}, {"name": "description", "required": false, "type": "text", "help": "What the priority means, in a sentence.", "example": "Every child reads on grade level by the end of grade 3."}, {"name": "order", "required": false, "type": "number", "help": "Where it sits in the list.", "example": "1"}]'::jsonb, 62),
  ('planning_review_windows', 'Plan review windows', 'The dates the district reviews progress on its improvement plans: formative reviews during the year and a summative review at the end. The dates are the district''s own; no law sets them. A row whose year and name are already on file updates it.', 'Planning and Accountability (Manager and above)', '[{"name": "school_year", "required": true, "type": "text", "help": "Written like 2026-27.", "example": "2026-27"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Fall formative review"}, {"name": "kind", "required": true, "type": "Formative | Summative", "help": "", "example": "Formative"}, {"name": "opens_on", "required": true, "type": "date", "help": "", "example": "2026-11-02"}, {"name": "due_on", "required": true, "type": "date", "help": "On or after the day it opens.", "example": "2026-11-20"}]'::jsonb, 63)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
