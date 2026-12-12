-- 0188 Elevate Stack, phase 5: professional growth (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md).
--
-- The third of the four connections: practice to professional learning. A need named in feedback or a goal becomes a
-- line in the educator's growth plan, and the plan suggests resources filed under the same dimension or the same
-- district priority. Learning that took place is recorded. Instructional coaches are assigned to the people they coach.
--
-- Rules of the stack, set here:
--   * Recording learning is not evidence of better practice. A learning record never becomes evidence, never files under
--     a dimension, never changes a plan line, a goal or a rating. Whether practice changed shows up in visits and evidence.
--   * A growth plan is the educator's. They, their appraiser, their coach and the leader of their campus may add to it.
--     Only the educator writes their reflection. Nothing in a plan is a rating, and no plan is ever required to close an
--     appraisal.
--   * A coach makes coaching visits, never appraisal visits. By default what a coach sees stays between the coach and the
--     teacher: the visit is not attached to the appraisal and the appraiser and campus leader do not see it. A district
--     may choose otherwise with a setting (decision P6). Either way it is never appraisal evidence unless the appraiser
--     marks it, where the district allows that (0187).
--   * Resources are linked to dimensions by the framework's short name and the dimension's code, so a link survives a new
--     version of the same framework. A resource names its source and licence; the library holds no copy of anyone's work.
--   * Trends of needs and learning are for the district as a whole and hide any count under the district's smallest group.
--   * Nothing here is deleted. A resource is retired; a plan line is set aside; a plan is closed.

-- ------------------------------------------------------------------ authority and settings
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('elevate.resources.manage', 'Specialist', null::int, 'Educator Effectiveness Specialist and above: add, change and retire resources in the library'),
  ('elevate.coach.assign',     'Specialist', null::int, 'Educator Effectiveness Specialist and above: assign an instructional coach to the people they coach')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'educator_effectiveness' where action in ('elevate.resources.manage', 'elevate.coach.assign') and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Elevate', v.label, v.value_type, 'department:educator_effectiveness'
  from organizations o, (values
  ('elevate_coach_visits_to_appraiser', '"no"'::jsonb, 'A district choice about its coaching model. No law sets it. "no": what a coach sees stays between the coach and the teacher. "yes": a coach''s visit is attached to the teacher''s open appraisal, so the appraiser and the campus leader can read it. It is never appraisal evidence unless the appraiser marks it, where the district allows that.', 'May the appraiser read a coach''s visits (no or yes)', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- ------------------------------------------------------------------ tables
create table elv_resources (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) >= 3), description text,
  kind text not null check (kind in ('Course', 'Workshop', 'Conference', 'Online learning', 'Video', 'Article or guide', 'Coaching cycle', 'PLC protocol', 'Observation of a colleague', 'Other')),
  owner uuid references people(id),           -- who keeps it current
  source text not null check (length(trim(source)) >= 2),   -- where it comes from: the district, an ESC, a publisher
  url text, document uuid references documents(id),
  roles text[] not null default '{}',          -- who it is for, in the district's words; empty means anyone
  published_on date, review_on date,
  accessibility text,                          -- captions, transcripts, formats
  licence text,                                -- licensing or usage restrictions
  status text not null default 'Active' check (status in ('Active', 'Retired')),
  created_by uuid references people(id), sample boolean not null default false, created_at timestamptz not null default now(),
  check (url is null or url ~* '^https?://')
);
create table elv_resource_links (
  resource uuid not null references elv_resources(id), framework_short text not null, code text not null,
  primary key (resource, framework_short, code)
);
create table elv_resource_priorities (
  resource uuid not null references elv_resources(id), priority uuid not null references elv_priorities(id),
  primary key (resource, priority)
);
create table elv_coaches (
  id uuid primary key default gen_random_uuid(),
  coach uuid not null references people(id), employee uuid not null references people(id),
  starts date not null, ends date, focus text,
  assigned_by uuid references people(id), created_at timestamptz not null default now(),
  check (coach <> employee), check (ends is null or ends >= starts)
);
create table elv_plans (
  id uuid primary key default gen_random_uuid(), employee uuid not null references people(id),
  status text not null default 'Active' check (status in ('Active', 'Closed')),
  opened_at timestamptz not null default now(), closed_at timestamptz, closed_by uuid references people(id), close_note text,
  sample boolean not null default false
);
create table elv_plan_items (
  id uuid primary key default gen_random_uuid(), plan uuid not null references elv_plans(id),
  need text not null check (length(trim(need)) >= 5),
  came_from text not null check (came_from in ('Feedback on a visit', 'A goal', 'The educator', 'The appraiser', 'A coach', 'The campus leader')),
  observation uuid references elv_observations(id), goal uuid references elv_goals(id),
  framework uuid references elv_frameworks(id), code text,
  action text, resource uuid references elv_resources(id), due_on date,
  status text not null default 'Planned' check (status in ('Planned', 'In progress', 'Done', 'Set aside')),
  status_note text, reflection text,
  added_by uuid references people(id), updated_by uuid references people(id), sample boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check ((framework is null) = (code is null))
);
create table elv_learning (
  id uuid primary key default gen_random_uuid(), employee uuid not null references people(id),
  resource uuid references elv_resources(id), title text not null check (length(trim(title)) >= 3),
  kind text not null check (kind in ('Attended', 'Completed')),
  on_date date not null, hours numeric(6,2) check (hours is null or hours > 0),
  plan_item uuid references elv_plan_items(id), note text,
  recorded_by uuid references people(id), sample boolean not null default false, created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['elv_resources', 'elv_resource_links', 'elv_resource_priorities', 'elv_coaches', 'elv_plans', 'elv_plan_items', 'elv_learning']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_coaches', 'elv_plans', 'elv_plan_items', 'elv_learning']::regclass[]) t;
create unique index elv_plans_one_active on elv_plans (org_id, employee) where status = 'Active';
create index on elv_plan_items (plan, status);
create index on elv_plan_items (framework, code);
create index on elv_learning (employee, on_date);
create index on elv_coaches (coach);
create index on elv_coaches (employee);
create index on elv_resource_links (framework_short, code);
revoke select on elv_resources, elv_resource_links, elv_resource_priorities, elv_coaches, elv_plans, elv_plan_items, elv_learning from authenticated;

-- A learning record is written once. It is a record that learning took place, and stays exactly that.
create or replace function _elv_learning_once() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'A learning record is never edited or removed.' using errcode = 'check_violation';
end $$;
create trigger elv_learning_once before update or delete on elv_learning for each row execute function _elv_learning_once();

-- Where each visit's dimensions come from, so a coach's visit that is not attached to an appraisal can still be filed.
alter table elv_observations add column framework uuid references elv_frameworks(id);
update elv_observations o set framework = e.framework from elv_evaluations e where e.id = o.evaluation and o.framework is null;

-- ------------------------------------------------------------------ helpers
create or replace function _elv_coaches(p_employee uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from elv_coaches c where c.coach = current_person_id() and c.employee = p_employee and c.starts <= _elv_today() and (c.ends is null or c.ends >= _elv_today()))
$$;
-- Who supports an educator's growth: their appraiser this cycle, their coach, the leader of their campus.
create or replace function _elv_supports(p_employee uuid) returns text language sql stable security definer set search_path = public as $$
  select case when p_employee = current_person_id() then 'self'
              when exists (select 1 from elv_evaluations e where e.id = _elv_open_evaluation(p_employee) and e.appraiser = current_person_id()) then 'appraiser'
              when _elv_coaches(p_employee) then 'coach'
              when _elv_leads(_elv_campus_of(p_employee)) then 'lead' end
$$;
create or replace function _elv_plan_for(p_employee uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  select id into pid from elv_plans where employee = p_employee and status = 'Active';
  if pid is null then insert into elv_plans (employee) values (p_employee) returning id into pid; end if;
  return pid;
end $$;
create or replace function _elv_min_group() returns int language sql stable security definer set search_path = public as $$
  select greatest(coalesce((_setting('elevate_min_group') #>> '{}')::int, 5), 3)
$$;
-- Resources that speak to a dimension: filed under it directly, or under a district priority that sits beside it.
create or replace function _elv_suggest(p_framework uuid, p_code text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'kind', r.kind, 'source', r.source, 'url', r.url,
      'why', case when exists (select 1 from elv_resource_links l join elv_frameworks f on f.short = l.framework_short where l.resource = r.id and f.id = p_framework and l.code = p_code)
                  then 'Filed under ' || p_code else 'Filed under a district priority beside ' || p_code end) order by r.title), '[]')
    from elv_resources r
   where r.status = 'Active' and p_framework is not null
     and (exists (select 1 from elv_resource_links l join elv_frameworks f on f.short = l.framework_short where l.resource = r.id and f.id = p_framework and l.code = p_code)
       or exists (select 1 from elv_resource_priorities rp join elv_priority_links pl on pl.priority = rp.priority join elv_priorities p on p.id = rp.priority and p.active
                   where rp.resource = r.id and pl.framework = p_framework and pl.code = p_code))
$$;
revoke all on function _elv_coaches(uuid), _elv_supports(uuid), _elv_plan_for(uuid), _elv_min_group(), _elv_suggest(uuid, text) from public, anon, authenticated;

-- ------------------------------------------------------------------ coaches
create or replace function elevate_coach_assign(p_coach uuid, p_employee uuid, p_starts date, p_ends date default null, p_focus text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.coach.assign', 'educator_effectiveness'); cn text; en text; cid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select full_name into cn from people where id = p_coach and active and level between 1 and 5;
  select full_name into en from people where id = p_employee and active and level between 1 and 5;
  if cn is null or en is null then return refuse('elevate.coach.assign', 'Name a coach and an educator who are active staff.'); end if;
  if p_coach = p_employee then return refuse('elevate.coach.assign', 'No one coaches themselves.'); end if;
  if p_starts is null then return refuse('elevate.coach.assign', 'Give the first day of the coaching.'); end if;
  if p_ends is not null and p_ends < p_starts then return refuse('elevate.coach.assign', 'The coaching ends before it starts.'); end if;
  if exists (select 1 from elv_coaches c where c.coach = p_coach and c.employee = p_employee and (c.ends is null or c.ends >= p_starts)) then
    return refuse('elevate.coach.assign', format('%s already coaches %s.', cn, en)); end if;
  insert into elv_coaches (coach, employee, starts, ends, focus, assigned_by) values (p_coach, p_employee, p_starts, p_ends, nullif(trim(p_focus), ''), current_person_id()) returning id into cid;
  perform _publish('elevate.coach.assigned', jsonb_build_object('coach', p_coach, 'employee', p_employee, 'starts', p_starts), null);
  return a || jsonb_build_object('id', cid);
end $$;

create or replace function elevate_coach_end(p_id uuid, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.coach.assign', 'educator_effectiveness'); c elv_coaches;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from elv_coaches where id = p_id;
  if not found then return refuse('elevate.coach.assign', 'No such coaching assignment.'); end if;
  if p_on is null or p_on < c.starts then return refuse('elevate.coach.assign', 'Give a last day on or after the first.'); end if;
  update elv_coaches set ends = p_on where id = p_id;
  return a;
end $$;

-- A coach may record coaching visits for the people they coach. Formal appraisal visits stay the appraiser's (0187).
do $$
declare d text := pg_get_functiondef('elevate_observation_save(uuid, jsonb)'::regprocedure);
begin
  d := replace(d, $x$      if not (e.appraiser is not distinct from me or _elv_leads(_elv_campus_of(emp))) then return refuse('elevate.appraise', 'You visit the people you appraise, and the people at a campus you lead.'); end if;$x$,
    $x$      if not (e.appraiser is not distinct from me or _elv_leads(_elv_campus_of(emp)) or _elv_coaches(emp)) then
        return refuse('elevate.appraise', 'You visit the people you appraise, the people at a campus you lead, and the people you are assigned to coach.'); end if;
      -- a coach's visit stays between the coach and the teacher unless the district chooses otherwise (0188)
      if not (e.appraiser is not distinct from me or _elv_leads(_elv_campus_of(emp))) and coalesce(_setting('elevate_coach_visits_to_appraiser') #>> '{}', 'no') <> 'yes' then ev := null; end if;$x$);
  d := replace(d, $x$insert into elv_observations (employee, observer, evaluation, purpose, kind, started_at, minutes, setting, in_appraisal)
      values (emp, me, ev, f ->> 'purpose',$x$, $x$insert into elv_observations (employee, observer, evaluation, framework, purpose, kind, started_at, minutes, setting, in_appraisal)
      values (emp, me, ev, e.framework, f ->> 'purpose',$x$);
  if position('_elv_coaches(emp)' in d) = 0 or position('e.framework, f ->> ''purpose''' in d) = 0 then raise exception 'elevate_observation_save did not take the coach'; end if;
  execute d;

  d := pg_get_functiondef('elevate_evidence_add(jsonb)'::regprocedure);
  d := replace(d, $x$  fw := e.framework;$x$, $x$  fw := coalesce(e.framework, o.framework);$x$);
  if position('coalesce(e.framework, o.framework)' in d) = 0 then raise exception 'elevate_evidence_add did not take the visit''s framework'; end if;
  execute d;

  d := pg_get_functiondef('elevate_observation(uuid)'::regprocedure);
  d := replace(d, $x$from elv_evaluations e join elv_framework_items i on i.framework = e.framework and i.kind = 'dimension' join elv_framework_items d on d.framework = e.framework and d.code = i.parent where e.id = o.evaluation)$x$,
                  $x$from elv_framework_items i join elv_framework_items d on d.framework = i.framework and d.code = i.parent where i.framework = o.framework and i.kind = 'dimension')$x$);
  d := replace(d, $x$(select f.short || ', version ' || f.version from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.id = o.evaluation)$x$,
                  $x$(select f.short || ', version ' || f.version from elv_frameworks f where f.id = o.framework)$x$);
  d := replace(d, $x$'role', case when o.observer = current_person_id() then 'observer'$x$,
                  $x$'coach_visit', o.purpose = 'Formative coaching' and o.evaluation is null, 'can_plan', o.status = 'Shared' and (o.observer = current_person_id() or o.employee = current_person_id()),
      'role', case when o.observer = current_person_id() then 'observer'$x$);
  if position('i.framework = o.framework' in d) = 0 or position('f.id = o.framework' in d) = 0 or position('can_plan' in d) = 0 then raise exception 'elevate_observation did not take the visit''s framework'; end if;
  execute d;

  d := pg_get_functiondef('elevate_observations()'::regprocedure);
  d := replace(d, $x$and c.status = 'Open')) x
        join people p on p.id = x.id and p.active)$x$, $x$and c.status = 'Open')
              union select k.employee, false from elv_coaches k where k.coach = current_person_id() and k.starts <= _elv_today() and (k.ends is null or k.ends >= _elv_today())
                and not exists (select 1 from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.appraiser = current_person_id() and e.employee = k.employee and e.status in ('Assigned', 'In progress') and c.status = 'Open')
                and not _elv_leads(_elv_campus_of(k.employee))) x
        join people p on p.id = x.id and p.active)$x$);
  if position('from elv_coaches k' in d) = 0 then raise exception 'elevate_observations did not take the coach'; end if;
  execute d;

  -- the appraisal screen needs the employee's id to add a goal to their growth plan
  d := pg_get_functiondef('elevate_evaluation(uuid)'::regprocedure);
  d := replace(d, $x$'employee', ep.full_name, 'role_label', e.role_label,$x$, $x$'employee', ep.full_name, 'employee_id', e.employee, 'role_label', e.role_label,$x$);
  if position('employee_id' in d) = 0 then raise exception 'elevate_evaluation did not take the employee id'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ resources
create or replace function elevate_resource_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.resources.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); rid uuid := p_id; r elv_resources;
        kinds text[] := array['Course', 'Workshop', 'Conference', 'Online learning', 'Video', 'Article or guide', 'Coaching cycle', 'PLC protocol', 'Observation of a colleague', 'Other'];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into r from elv_resources where id = p_id;
    if not found then return refuse('elevate.resources.manage', 'No such resource.'); end if;
  end if;
  if length(coalesce(trim(coalesce(f ->> 'title', r.title)), '')) < 3 then return refuse('elevate.resources.manage', 'Give the resource a title.'); end if;
  if coalesce(f ->> 'kind', r.kind, '') <> all(kinds) then return refuse('elevate.resources.manage', 'Say what kind of resource it is: ' || array_to_string(kinds, ', ') || '.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'source', r.source)), '')) < 2 then return refuse('elevate.resources.manage', 'Say where it comes from: the district, an education service center, a publisher.'); end if;
  if nullif(trim(f ->> 'url'), '') is not null and trim(f ->> 'url') !~* '^https?://' then return refuse('elevate.resources.manage', 'A link starts with http:// or https://.'); end if;
  if nullif(f ->> 'owner', '') is not null and not exists (select 1 from people where id = (f ->> 'owner')::uuid and active) then return refuse('elevate.resources.manage', 'No such owner.'); end if;
  if nullif(f ->> 'document', '') is not null and not exists (select 1 from documents where id = (f ->> 'document')::uuid) then return refuse('elevate.resources.manage', 'No such document.'); end if;
  if nullif(f ->> 'published_on', '') is not null and nullif(f ->> 'review_on', '') is not null and (f ->> 'review_on')::date < (f ->> 'published_on')::date then
    return refuse('elevate.resources.manage', 'The review date is before the publication date.'); end if;
  if coalesce(f ->> 'status', r.status, 'Active') not in ('Active', 'Retired') then return refuse('elevate.resources.manage', 'A resource is active or retired.'); end if;
  if p_id is null then
    insert into elv_resources (title, description, kind, owner, source, url, document, roles, published_on, review_on, accessibility, licence, created_by)
      values (trim(f ->> 'title'), nullif(trim(f ->> 'description'), ''), f ->> 'kind', coalesce(nullif(f ->> 'owner', '')::uuid, current_person_id()), trim(f ->> 'source'),
              nullif(trim(f ->> 'url'), ''), nullif(f ->> 'document', '')::uuid,
              coalesce(array(select trim(x) from jsonb_array_elements_text(case jsonb_typeof(f -> 'roles') when 'array' then f -> 'roles' else '[]' end) x where trim(x) <> ''), '{}'),
              nullif(f ->> 'published_on', '')::date, nullif(f ->> 'review_on', '')::date, nullif(trim(f ->> 'accessibility'), ''), nullif(trim(f ->> 'licence'), ''), current_person_id())
      returning id into rid;
  else
    update elv_resources set title = coalesce(nullif(trim(f ->> 'title'), ''), title), description = case when f ? 'description' then nullif(trim(f ->> 'description'), '') else description end,
        kind = coalesce(f ->> 'kind', kind), owner = case when f ? 'owner' then nullif(f ->> 'owner', '')::uuid else owner end, source = coalesce(nullif(trim(f ->> 'source'), ''), source),
        url = case when f ? 'url' then nullif(trim(f ->> 'url'), '') else url end, document = case when f ? 'document' then nullif(f ->> 'document', '')::uuid else document end,
        roles = case when jsonb_typeof(f -> 'roles') = 'array' then array(select trim(x) from jsonb_array_elements_text(f -> 'roles') x where trim(x) <> '') else roles end,
        published_on = case when f ? 'published_on' then nullif(f ->> 'published_on', '')::date else published_on end, review_on = case when f ? 'review_on' then nullif(f ->> 'review_on', '')::date else review_on end,
        accessibility = case when f ? 'accessibility' then nullif(trim(f ->> 'accessibility'), '') else accessibility end, licence = case when f ? 'licence' then nullif(trim(f ->> 'licence'), '') else licence end,
        status = coalesce(f ->> 'status', status) where id = p_id;
  end if;
  return a || jsonb_build_object('id', rid);
end $$;

-- File a resource under a dimension (by framework short name and code) or beside a district priority.
create or replace function elevate_resource_link(p_resource uuid, p_framework_short text, p_code text, p_priority uuid default null, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.resources.manage', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from elv_resources where id = p_resource) then return refuse('elevate.resources.manage', 'No such resource.'); end if;
  if p_priority is not null then
    if not exists (select 1 from elv_priorities where id = p_priority) then return refuse('elevate.resources.manage', 'No such priority.'); end if;
    if coalesce(p_on, true) then insert into elv_resource_priorities (resource, priority) values (p_resource, p_priority) on conflict do nothing;
    else delete from elv_resource_priorities where resource = p_resource and priority = p_priority; end if;
    return a;
  end if;
  if not exists (select 1 from elv_frameworks f join elv_framework_items i on i.framework = f.id and i.kind = 'dimension' where f.short = p_framework_short and i.code = p_code) then
    return refuse('elevate.resources.manage', 'Name a dimension of one of the district''s frameworks, by its short name and code (for example T-TESS and 2.5).'); end if;
  if coalesce(p_on, true) then insert into elv_resource_links (resource, framework_short, code) values (p_resource, p_framework_short, p_code) on conflict do nothing;
  else delete from elv_resource_links where resource = p_resource and framework_short = p_framework_short and code = p_code; end if;
  return a;
end $$;

-- ------------------------------------------------------------------ the growth plan
-- One line in an educator's plan: a need, where it came from, the dimension it speaks to, and what will be done.
create or replace function elevate_plan_item_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); it elv_plan_items; pl elv_plans; emp uuid; rel text; a jsonb; act text;
        o elv_observations; g elv_goals; fw uuid; src text; iid uuid := p_id; st text;
begin
  if p_id is not null then
    select * into it from elv_plan_items where id = p_id;
    select * into pl from elv_plans where id = it.plan;
    emp := pl.employee;
  else
    emp := coalesce(nullif(f ->> 'employee', '')::uuid, me);
  end if;
  rel := _elv_supports(emp);
  act := case when rel = 'self' then 'elevate.self' else 'elevate.appraise' end;
  a := authorize(act);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if rel is null then return refuse(act, 'A growth plan is written by the educator, their appraiser, their coach and the leader of their campus.'); end if;
  if p_id is not null and it.id is null then return refuse(act, 'No such line in a growth plan.'); end if;
  if p_id is not null and pl.status <> 'Active' then return refuse(act, 'This plan is closed.'); end if;

  if p_id is null then
    if length(coalesce(trim(f ->> 'need'), '')) < 5 then return refuse(act, 'Say what the need is, in plain words.'); end if;
    -- where it came from, checked against the record it points at
    if nullif(f ->> 'observation', '') is not null then
      select * into o from elv_observations where id = (f ->> 'observation')::uuid;
      if o.id is null or o.employee <> emp or o.status <> 'Shared' or me not in (o.employee, o.observer) then
        return refuse(act, 'A need is taken from a visit that was shared with the educator, by the educator or the person who made the visit.'); end if;
      src := 'Feedback on a visit'; fw := o.framework;
    elsif nullif(f ->> 'goal', '') is not null then
      select g2.* into g from elv_goals g2 join elv_evaluations e on e.id = g2.evaluation where g2.id = (f ->> 'goal')::uuid and e.employee = emp;
      if g.id is null then return refuse(act, 'No such goal of this educator.'); end if;
      src := 'A goal'; fw := (select framework from elv_evaluations where id = g.evaluation);
    else
      src := case rel when 'self' then 'The educator' when 'appraiser' then 'The appraiser' when 'coach' then 'A coach' else 'The campus leader' end;
      fw := (select framework from elv_evaluations where id = _elv_open_evaluation(emp));
    end if;
    if nullif(f ->> 'code', '') is not null and (fw is null or not exists (select 1 from elv_framework_items i where i.framework = fw and i.code = f ->> 'code' and i.kind = 'dimension')) then
      return refuse(act, 'A need is filed under a dimension of the framework the educator is appraised under.'); end if;
    if nullif(f ->> 'resource', '') is not null and not exists (select 1 from elv_resources where id = (f ->> 'resource')::uuid and status = 'Active') then return refuse(act, 'No such resource in the library.'); end if;
    if nullif(f ->> 'due_on', '') is not null and (f ->> 'due_on')::date < _elv_today() - 1 then return refuse(act, 'The date it is due is in the past.'); end if;
    insert into elv_plan_items (plan, need, came_from, observation, goal, framework, code, action, resource, due_on, added_by, updated_by)
      values (_elv_plan_for(emp), trim(f ->> 'need'), src, o.id, g.id, case when nullif(f ->> 'code', '') is not null then fw end, nullif(f ->> 'code', ''),
              nullif(trim(f ->> 'action'), ''), nullif(f ->> 'resource', '')::uuid, nullif(f ->> 'due_on', '')::date, me, me)
      returning id into iid;
    perform _publish('elevate.growth.need_named', jsonb_build_object('employee', emp, 'came_from', src, 'code', nullif(f ->> 'code', '')), null);
    return a || jsonb_build_object('id', iid);
  end if;

  -- a change to a line: only the educator writes the reflection; anyone on the plan may move it along
  if f ? 'reflection' and rel <> 'self' then return refuse(act, 'Only the educator writes their reflection.'); end if;
  if f ?| array['need', 'observation', 'goal', 'came_from'] then return refuse(act, 'Where a need came from is kept as it was written. Add a new line instead.'); end if;
  st := coalesce(f ->> 'status', it.status);
  if st not in ('Planned', 'In progress', 'Done', 'Set aside') then return refuse(act, 'A line is planned, in progress, done or set aside.'); end if;
  if st = 'Set aside' and it.status <> 'Set aside' and length(coalesce(trim(f ->> 'status_note'), '')) < 5 then return refuse(act, 'Say why it is set aside.'); end if;
  if nullif(f ->> 'resource', '') is not null and not exists (select 1 from elv_resources where id = (f ->> 'resource')::uuid and status = 'Active') then return refuse(act, 'No such resource in the library.'); end if;
  if nullif(f ->> 'code', '') is not null and not exists (select 1 from elv_framework_items i where i.framework = coalesce(it.framework, (select framework from elv_evaluations where id = _elv_open_evaluation(emp))) and i.code = f ->> 'code' and i.kind = 'dimension') then
    return refuse(act, 'A need is filed under a dimension of the framework the educator is appraised under.'); end if;
  update elv_plan_items set status = st, status_note = case when f ? 'status_note' then nullif(trim(f ->> 'status_note'), '') else status_note end,
      action = case when f ? 'action' then nullif(trim(f ->> 'action'), '') else action end, resource = case when f ? 'resource' then nullif(f ->> 'resource', '')::uuid else resource end,
      due_on = case when f ? 'due_on' then nullif(f ->> 'due_on', '')::date else due_on end, reflection = case when f ? 'reflection' then nullif(trim(f ->> 'reflection'), '') else reflection end,
      framework = case when nullif(f ->> 'code', '') is not null then coalesce(framework, (select framework from elv_evaluations where id = _elv_open_evaluation(emp))) else framework end,
      code = coalesce(nullif(f ->> 'code', ''), code), updated_by = me, updated_at = now() where id = p_id;
  return a;
end $$;

-- Learning that took place. A record of attendance or completion, and nothing more.
create or replace function elevate_learning_record(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); emp uuid := coalesce(nullif(f ->> 'employee', '')::uuid, me); a jsonb; act text; res elv_resources; lid uuid;
begin
  act := case when emp = me then 'elevate.self' else 'elevate.office.manage' end;
  a := authorize(act, case when act = 'elevate.office.manage' then 'educator_effectiveness' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from people where id = emp and active) then return refuse(act, 'No such educator.'); end if;
  if nullif(f ->> 'resource', '') is not null then
    select * into res from elv_resources where id = (f ->> 'resource')::uuid;
    if res.id is null then return refuse(act, 'No such resource in the library.'); end if;
  end if;
  if length(coalesce(trim(coalesce(f ->> 'title', res.title)), '')) < 3 then return refuse(act, 'Name the learning, or choose it from the library.'); end if;
  if coalesce(f ->> 'kind', '') not in ('Attended', 'Completed') then return refuse(act, 'Say whether it was attended or completed.'); end if;
  if nullif(f ->> 'on_date', '') is null or (f ->> 'on_date')::date > _elv_today() then return refuse(act, 'Give the day it took place. It cannot be in the future.'); end if;
  if nullif(f ->> 'hours', '') is not null and (f ->> 'hours')::numeric <= 0 then return refuse(act, 'Hours are more than zero.'); end if;
  if nullif(f ->> 'plan_item', '') is not null and not exists (select 1 from elv_plan_items i join elv_plans p on p.id = i.plan where i.id = (f ->> 'plan_item')::uuid and p.employee = emp) then
    return refuse(act, 'That line is not in this educator''s plan.'); end if;
  insert into elv_learning (employee, resource, title, kind, on_date, hours, plan_item, note, recorded_by)
    values (emp, res.id, coalesce(nullif(trim(f ->> 'title'), ''), res.title), f ->> 'kind', (f ->> 'on_date')::date, nullif(f ->> 'hours', '')::numeric,
            nullif(f ->> 'plan_item', '')::uuid, nullif(trim(f ->> 'note'), ''), me) returning id into lid;
  return a || jsonb_build_object('id', lid);
end $$;

create or replace function elevate_plan_close(p_employee uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare rel text := _elv_supports(p_employee); a jsonb := authorize(case when rel = 'self' then 'elevate.self' else 'elevate.appraise' end); pid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if rel is null or rel not in ('self', 'appraiser') then return refuse('elevate.appraise', 'The educator or their appraiser closes a growth plan.'); end if;
  select id into pid from elv_plans where employee = p_employee and status = 'Active';
  if pid is null then return refuse('elevate.appraise', 'There is no open plan.'); end if;
  if length(coalesce(trim(p_note), '')) < 5 then return refuse('elevate.appraise', 'Say why the plan is closed. A new one starts with the next need.'); end if;
  update elv_plans set status = 'Closed', closed_at = now(), closed_by = current_person_id(), close_note = trim(p_note) where id = pid;
  return a;
end $$;

-- ------------------------------------------------------------------ import
-- Descriptor text, one performance level per row, merged into a draft framework's dimension.
create or replace function _elv_import_descriptor(p_short text, p_version text, p_code text, p_rank int, p_text text) returns jsonb language plpgsql security definer set search_path = public as $$
declare fid uuid; cur jsonb;
begin
  select id into fid from elv_frameworks where short = p_short and version = p_version;
  if fid is null then return jsonb_build_object('allowed', false, 'reason', format('No framework %s, version %s.', p_short, p_version)); end if;
  select descriptors into cur from elv_framework_items where framework = fid and code = p_code and kind = 'dimension';
  if cur is null then return jsonb_build_object('allowed', false, 'reason', format('%s has no dimension %s.', p_short, p_code)); end if;
  if length(coalesce(trim(p_text), '')) < 5 then return jsonb_build_object('allowed', false, 'reason', 'The descriptor text is empty.'); end if;
  return elevate_framework_item(fid, jsonb_build_object('code', p_code, 'descriptors', cur || jsonb_build_object(p_rank::text, trim(p_text))));
end $$;
create or replace function _elv_import_assignment(p_cycle text, p_employee text, p_appraiser text, p_short text, p_version text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid := (select id from elv_cycles where name = trim(p_cycle)); e uuid := (select id from people where lower(email) = lower(trim(p_employee)));
        ap uuid := (select id from people where lower(email) = lower(trim(p_appraiser))); f uuid := (select id from elv_frameworks where short = trim(p_short) and version = trim(p_version));
begin
  if c is null then return jsonb_build_object('allowed', false, 'reason', 'No cycle named ' || coalesce(p_cycle, '') || '. Load cycles first.'); end if;
  if e is null or ap is null then return jsonb_build_object('allowed', false, 'reason', 'The employee and the appraiser must both be loaded as staff, by email.'); end if;
  if f is null then return jsonb_build_object('allowed', false, 'reason', format('No framework %s, version %s.', p_short, p_version)); end if;
  return elevate_assign(c, e, ap, f);
end $$;
create or replace function _elv_import_resource(r jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare res jsonb; rid uuid; x text; parts text[];
begin
  res := elevate_resource_save(null, jsonb_build_object('title', _cell(r, 'title'), 'description', _cell(r, 'description'), 'kind', _cell(r, 'kind'), 'source', _cell(r, 'source'),
           'url', _cell(r, 'url'), 'roles', to_jsonb(coalesce(string_to_array(_cell(r, 'roles'), ';'), '{}')), 'published_on', _cell(r, 'published_on'), 'review_on', _cell(r, 'review_on'),
           'accessibility', _cell(r, 'accessibility'), 'licence', _cell(r, 'licence'),
           'owner', (select id::text from people where lower(email) = lower(_cell(r, 'owner_email')))));
  if not (res ->> 'allowed')::boolean then return res; end if;
  rid := (res ->> 'id')::uuid;
  -- dimensions as SHORT:CODE pairs separated by semicolons, for example "T-TESS:2.5; T-TESS:1.2"
  foreach x in array coalesce(string_to_array(_cell(r, 'dimensions'), ';'), '{}') loop
    if trim(x) = '' then continue; end if;
    parts := regexp_match(trim(x), '^(.+):([^:]+)$');
    if parts is null then return jsonb_build_object('allowed', false, 'reason', 'Write each dimension as SHORT NAME:CODE, for example T-TESS:2.5.'); end if;
    res := elevate_resource_link(rid, trim(parts[1]), trim(parts[2]));
    if not (res ->> 'allowed')::boolean then return res; end if;
  end loop;
  return jsonb_build_object('allowed', true, 'id', rid);
end $$;
revoke all on function _elv_import_descriptor(text, text, text, int, text), _elv_import_assignment(text, text, text, text, text), _elv_import_resource(jsonb) from public, anon, authenticated;

do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''elevate_resources''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'elevate_resources' then
      perform _ok(_elv_import_resource(r));
      return 'Resource ' || _cell(r,'title');
    when 'elevate_descriptors' then
      perform _ok(_elv_import_descriptor(_cell(r,'framework'), _cell(r,'version'), _cell(r,'code'), _cell(r,'level')::int, _cell(r,'text')));
      return format('%s %s, level %s', _cell(r,'framework'), _cell(r,'code'), _cell(r,'level'));
    when 'elevate_cycles' then
      perform _ok(elevate_cycle_save(null, jsonb_build_object('name', _cell(r,'name'), 'starts', _cell(r,'starts'), 'ends', _cell(r,'ends'), 'status', coalesce(_cell(r,'status'), 'Open'))));
      return 'Cycle ' || _cell(r,'name');
    when 'elevate_assignments' then
      perform _ok(_elv_import_assignment(_cell(r,'cycle'), _cell(r,'employee_email'), _cell(r,'appraiser_email'), _cell(r,'framework'), _cell(r,'version')));
      return 'Appraisal of ' || _cell(r,'employee_email');
    when 'student_families' then$x$);
    if position('when ''elevate_resources''' in d) = 0 then raise exception '_import_row did not take the Elevate kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('elevate_resources', 'Professional learning resources', 'The library of professional learning: what each resource is, where it comes from, who it is for, and the dimensions it speaks to. A resource with the same title is loaded again as a second resource, so load each once.', 'Educator Effectiveness (Specialist and above)', '[{"name": "title", "required": true, "type": "text", "help": "", "example": "Checks for understanding that reach every student"}, {"name": "kind", "required": true, "type": "Course | Workshop | Conference | Online learning | Video | Article or guide | Coaching cycle | PLC protocol | Observation of a colleague | Other", "help": "", "example": "Workshop"}, {"name": "source", "required": true, "type": "text", "help": "Who made it: the district, an education service center, a publisher.", "example": "District curriculum office"}, {"name": "description", "required": false, "type": "text", "help": "", "example": ""}, {"name": "url", "required": false, "type": "https link", "help": "", "example": ""}, {"name": "roles", "required": false, "type": "list separated by ;", "help": "Who it is for. Blank means anyone.", "example": "Teacher; Instructional Coach"}, {"name": "dimensions", "required": false, "type": "SHORT NAME:CODE separated by ;", "help": "The dimensions it speaks to, from the district''s frameworks.", "example": "T-TESS:2.5"}, {"name": "owner_email", "required": false, "type": "email", "help": "Who keeps it current. Blank means whoever loads it.", "example": ""}, {"name": "published_on", "required": false, "type": "date", "help": "", "example": ""}, {"name": "review_on", "required": false, "type": "date", "help": "When to look at it again.", "example": ""}, {"name": "accessibility", "required": false, "type": "text", "help": "Captions, transcripts, formats.", "example": "Captioned video; slides as PDF"}, {"name": "licence", "required": false, "type": "text", "help": "Any licensing or usage restriction.", "example": "District staff only"}]'::jsonb, 74),
  ('elevate_descriptors', 'Framework descriptors', 'The descriptor text for one performance level of one dimension, entered from the published rubric into a framework that is still a draft. An approved framework is sealed and does not take them.', 'Educator Effectiveness (Specialist and above)', '[{"name": "framework", "required": true, "type": "framework short name", "help": "", "example": "T-TESS"}, {"name": "version", "required": true, "type": "text", "help": "", "example": "2016"}, {"name": "code", "required": true, "type": "dimension code", "help": "", "example": "2.5"}, {"name": "level", "required": true, "type": "number", "help": "The rank of the level, highest is the highest level.", "example": "3"}, {"name": "text", "required": true, "type": "text", "help": "Paste it from the published rubric.", "example": "Paste the descriptor for this level from the published rubric."}]'::jsonb, 75),
  ('elevate_cycles', 'Appraisal cycles', 'The appraisal years or periods. Appraisals are assigned within a cycle.', 'Educator Effectiveness (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "2027-28"}, {"name": "starts", "required": true, "type": "date", "help": "", "example": "2027-08-01"}, {"name": "ends", "required": true, "type": "date", "help": "", "example": "2028-06-15"}, {"name": "status", "required": false, "type": "Planned | Open", "help": "Default Open.", "example": "Planned"}]'::jsonb, 76),
  ('elevate_assignments', 'Who appraises whom', 'One row per appraisal: the employee, the appraiser and the approved framework version, in a cycle. Each row passes the same checks as one entered by hand: no one appraises themselves, and the appraiser needs an authorization on file where the district asks for one.', 'Educator Effectiveness (Specialist and above)', '[{"name": "cycle", "required": true, "type": "cycle name", "help": "", "example": "2027-28"}, {"name": "employee_email", "required": true, "type": "email", "help": "", "example": "ana.teacher@district.example"}, {"name": "appraiser_email", "required": true, "type": "email", "help": "", "example": "paz.principal@district.example"}, {"name": "framework", "required": true, "type": "framework short name", "help": "", "example": "T-TESS"}, {"name": "version", "required": true, "type": "text", "help": "", "example": "2016"}]'::jsonb, 77)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

-- ------------------------------------------------------------------ the screens
-- An educator's growth plan: mine, or one I support. Learning is listed beside it and is described as what it is.
create or replace function elevate_plan(p_employee uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with who as (select coalesce(p_employee, current_person_id()) emp),
       rel as (select _elv_supports((select emp from who)) r),
       pl as (select * from elv_plans where employee = (select emp from who) and status = 'Active')
  select case when (select r from rel) is null then jsonb_build_object('allowed', false, 'reason', 'That growth plan is not available to you.') else
    jsonb_build_object('allowed', true, 'role', (select r from rel), 'today', _elv_today(),
      'employee', (select jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title) from people p where p.id = (select emp from who)),
      'appraisal', (select jsonb_build_object('id', e.id, 'framework', f.short || ', version ' || f.version, 'framework_id', f.id, 'appraiser', ap.full_name) from elv_evaluations e join elv_frameworks f on f.id = e.framework join people ap on ap.id = e.appraiser
                     where e.id = _elv_open_evaluation((select emp from who))),
      'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by d.sort, i.sort, i.code), '[]') from elv_evaluations e join elv_framework_items i on i.framework = e.framework and i.kind = 'dimension'
                       join elv_framework_items d on d.framework = e.framework and d.code = i.parent where e.id = _elv_open_evaluation((select emp from who))),
      'coaches', (select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'focus', c.focus, 'starts', c.starts, 'ends', c.ends) order by p.full_name), '[]') from elv_coaches c join people p on p.id = c.coach
                    where c.employee = (select emp from who) and c.starts <= _elv_today() and (c.ends is null or c.ends >= _elv_today())),
      'plan', (select jsonb_build_object('id', pl.id, 'opened_at', pl.opened_at) from pl),
      'items', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'need', i.need, 'came_from', i.came_from, 'observation', i.observation, 'goal', i.goal, 'code', i.code,
          'dimension', (select x.name from elv_framework_items x where x.framework = i.framework and x.code = i.code), 'action', i.action, 'due_on', i.due_on, 'status', i.status, 'status_note', i.status_note,
          'reflection', i.reflection, 'added_by', ab.full_name, 'sample', i.sample, 'resource', (select jsonb_build_object('id', r.id, 'title', r.title, 'url', r.url, 'kind', r.kind) from elv_resources r where r.id = i.resource),
          'suggested', _elv_suggest(i.framework, i.code),
          'learning', (select coalesce(jsonb_agg(jsonb_build_object('title', l.title, 'kind', l.kind, 'on_date', l.on_date) order by l.on_date), '[]') from elv_learning l where l.plan_item = i.id))
          order by (i.status in ('Done', 'Set aside')), i.due_on nulls last, i.created_at), '[]')
          from elv_plan_items i join pl on pl.id = i.plan left join people ab on ab.id = i.added_by),
      'learning', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'kind', l.kind, 'on_date', l.on_date, 'hours', l.hours, 'note', l.note, 'resource', l.resource, 'plan_item', l.plan_item, 'sample', l.sample)
          order by l.on_date desc), '[]') from elv_learning l where l.employee = (select emp from who)),
      'hours_this_year', (select coalesce(sum(l.hours), 0) from elv_learning l where l.employee = (select emp from who) and l.on_date > _elv_today() - 365),
      'closed', (select coalesce(jsonb_agg(jsonb_build_object('opened_at', p.opened_at, 'closed_at', p.closed_at, 'note', p.close_note,
          'items', (select count(*) from elv_plan_items i where i.plan = p.id), 'done', (select count(*) from elv_plan_items i where i.plan = p.id and i.status = 'Done')) order by p.closed_at desc), '[]')
          from elv_plans p where p.employee = (select emp from who) and p.status = 'Closed'),
      'goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'kind', g.kind, 'statement', g.statement) order by g.created_at), '[]') from elv_goals g
                  where g.evaluation = _elv_open_evaluation((select emp from who)) and g.status <> 'Draft' and not exists (select 1 from elv_plan_items i join pl on pl.id = i.plan where i.goal = g.id)),
      'says', 'A record of learning says the learning took place. It is not evidence that practice changed: that shows up in visits and evidence, and only the appraiser judges it.',
      -- for an appraiser, coach or campus leader: the people whose plans they can open
      'people', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', p.full_name, 'title', p.title, 'as', x.r,
          'open', (select count(*) from elv_plan_items i join elv_plans pp on pp.id = i.plan and pp.status = 'Active' where pp.employee = x.id and i.status in ('Planned', 'In progress'))) order by p.full_name), '[]')
          from (select e.employee id, 'appraiser' r from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.appraiser = current_person_id() and e.status <> 'Closed' and c.status = 'Open'
                union select k.employee, 'coach' from elv_coaches k where k.coach = current_person_id() and k.starts <= _elv_today() and (k.ends is null or k.ends >= _elv_today())) x
          join people p on p.id = x.id and p.active))
  end
   where current_person_id() is not null
$$;

-- The library, and for the office the district-wide picture of needs and learning by dimension.
create or replace function elevate_resources(p_search text default null, p_code text default null) returns jsonb language sql stable security definer set search_path = public as $$
  with mg as (select _elv_min_group() n),
       needs as (select f.short, i.code, count(*) n, count(distinct p.employee) people from elv_plan_items i join elv_plans p on p.id = i.plan join elv_frameworks f on f.id = i.framework
                  where i.code is not null and i.status <> 'Set aside' and i.created_at > now() - interval '365 days' group by f.short, i.code)
  select jsonb_build_object('allowed', true, 'can_manage', _elv_can('elevate.resources.manage'), 'office', _elv_can('elevate.office.view'), 'min_group', (select n from mg),
    'says', 'Each resource names where it comes from and any limit on its use. The library links to the work; it holds no copy of anyone''s material.',
    'resources', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'description', r.description, 'kind', r.kind, 'source', r.source, 'url', r.url, 'roles', r.roles,
        'owner', op.full_name, 'published_on', r.published_on, 'review_on', r.review_on, 'review_due', r.review_on is not null and r.review_on < _elv_today(), 'accessibility', r.accessibility, 'licence', r.licence,
        'status', r.status, 'sample', r.sample,
        'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('framework', l.framework_short, 'code', l.code,
            'name', (select i.name from elv_framework_items i join elv_frameworks f on f.id = i.framework where f.short = l.framework_short and i.code = l.code and i.kind = 'dimension' order by f.created_at desc limit 1)) order by l.framework_short, l.code), '[]')
            from elv_resource_links l where l.resource = r.id),
        'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name) order by p.name), '[]') from elv_resource_priorities rp join elv_priorities p on p.id = rp.priority where rp.resource = r.id),
        'in_plans', (select count(*) from elv_plan_items i where i.resource = r.id)) order by (r.status = 'Retired'), r.title), '[]')
        from elv_resources r left join people op on op.id = r.owner
       where (r.status = 'Active' or _elv_can('elevate.resources.manage'))
         and (nullif(trim(coalesce(p_search, '')), '') is null or r.title ilike '%' || trim(p_search) || '%' or coalesce(r.description, '') ilike '%' || trim(p_search) || '%' or r.source ilike '%' || trim(p_search) || '%')
         and (nullif(p_code, '') is null or exists (select 1 from elv_resource_links l where l.resource = r.id and l.code = p_code))),
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('short', f.short, 'label', f.short || ', version ' || f.version,
        'dimensions', (select jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.code) from elv_framework_items i where i.framework = f.id and i.kind = 'dimension')) order by f.short), '[]')
        from (select distinct on (short) * from elv_frameworks where status = 'Active' order by short, approved_at desc) f),
    'priority_list', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name) order by p.sort, p.name), '[]') from elv_priorities p where p.active),
    -- the district-wide picture, for the office: needs named this year and what the library offers, by dimension
    'alignment', case when _elv_can('elevate.office.view') then (select coalesce(jsonb_agg(jsonb_build_object('framework', x.short, 'code', x.code,
          'name', (select i.name from elv_framework_items i join elv_frameworks f on f.id = i.framework where f.short = x.short and i.code = x.code and i.kind = 'dimension' order by f.created_at desc limit 1),
          'needs', case when x.people >= (select n from mg) then x.n end, 'people', case when x.people >= (select n from mg) then x.people end, 'hidden', x.people < (select n from mg),
          'resources', (select count(*) from elv_resource_links l join elv_resources r on r.id = l.resource and r.status = 'Active' where l.framework_short = x.short and l.code = x.code))
          order by x.short, x.code), '[]')
        from (select f.short, i.code, coalesce(nd.n, 0) n, coalesce(nd.people, 0) people from (select distinct on (short) * from elv_frameworks where status = 'Active' order by short, approved_at desc) f
                join elv_framework_items i on i.framework = f.id and i.kind = 'dimension' left join needs nd on nd.short = f.short and nd.code = i.code) x) end)
   where current_person_id() is not null
$$;

create or replace function elevate_coaches() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_assign', _elv_can('elevate.coach.assign'), 'today', _elv_today(),
    'visits_to_appraiser', coalesce(_setting('elevate_coach_visits_to_appraiser') #>> '{}', 'no'),
    'coaching', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'coach', cp.full_name, 'employee', ep.full_name, 'focus', c.focus, 'starts', c.starts, 'ends', c.ends,
        'current', c.starts <= _elv_today() and (c.ends is null or c.ends >= _elv_today()),
        'visits', (select count(*) from elv_observations o where o.observer = c.coach and o.employee = c.employee and o.status = 'Shared')) order by (c.ends is not null and c.ends < _elv_today()), cp.full_name, ep.full_name), '[]')
        from elv_coaches c join people cp on cp.id = c.coach join people ep on ep.id = c.employee))
   where _elv_can('elevate.office.view') and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra))
$$;

grant execute on function elevate_coach_assign(uuid, uuid, date, date, text), elevate_coach_end(uuid, date), elevate_resource_save(uuid, jsonb), elevate_resource_link(uuid, text, text, uuid, boolean),
  elevate_plan_item_save(uuid, jsonb), elevate_learning_record(jsonb), elevate_plan_close(uuid, text), elevate_plan(uuid), elevate_resources(text, text), elevate_coaches() to authenticated;
select _hand_functions_to_app();
