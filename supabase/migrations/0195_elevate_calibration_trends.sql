-- 0195 Elevate Stack, phase 9: calibration and trends over years (docs/work-orders/2026-12-09-elevate.md; design in
-- docs/design/elevate.md, "Phase 9").
--
--   * A calibration set is something every appraiser can look at (a recorded lesson, a written lesson), rated by an
--     authorized appraiser named as the expert, with a reason for each rating, and opened by someone else.
--   * An appraiser's attempt is compared with the expert's dimension by dimension: the same level, one level apart,
--     further apart. That comparison is the appraiser's own, a place to start a conversation. It is not a score of the
--     appraiser, it is never ranked, and the office sees only how the group did, for groups at or above the district's
--     smallest group.
--   * Trends over years count ratings by level for each dimension, cycle by cycle, for groups at or above the same size.
--     No total, average or ranking is computed.

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('elevate.calibration.manage', 'Specialist', 'Educator Effectiveness Specialist and above build calibration sets'),
  ('elevate.calibration.open',   'Director',   'The Director of Educator Effectiveness opens a calibration set someone else built and rated')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.calibration.%' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');

create table elv_calibration_sets (
  id uuid primary key default gen_random_uuid(), framework uuid not null references elv_frameworks(id),
  name text not null check (length(trim(name)) >= 3), description text not null check (length(trim(description)) >= 10), url text check (url is null or url ~* '^https?://'),
  codes text[] not null default '{}',                 -- the dimensions the set asks about
  expert uuid references people(id), expert_ratings jsonb not null default '{}', expert_reasons jsonb not null default '{}', expert_at timestamptz,
  status text not null default 'Draft' check (status in ('Draft', 'Open', 'Closed')),
  created_by uuid references people(id), opened_by uuid references people(id), opened_at timestamptz, sample boolean not null default false, created_at timestamptz not null default now()
);
create table elv_calibration_attempts (
  id uuid primary key default gen_random_uuid(), set uuid not null references elv_calibration_sets(id), person uuid not null references people(id),
  ratings jsonb not null, at timestamptz not null default now()
);
select _org_table(t) from unnest(array['elv_calibration_sets', 'elv_calibration_attempts']::regclass[]) t;
create index on elv_calibration_attempts (set, person);
revoke select on elv_calibration_sets, elv_calibration_attempts from authenticated;
create trigger elv_calibration_attempts_once before update or delete on elv_calibration_attempts for each row execute function _elv_written_once();

create or replace function elevate_calibration_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.calibration.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); s elv_calibration_sets; sid uuid := p_id; fw uuid; cs text[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into s from elv_calibration_sets where id = p_id;
    if not found then return refuse('elevate.calibration.manage', 'No such set.'); end if;
    if s.status <> 'Draft' then
      if f ->> 'status' = 'Closed' and s.status = 'Open' then update elv_calibration_sets set status = 'Closed' where id = p_id; return a; end if;
      return refuse('elevate.calibration.manage', 'An open set is not changed. Close it and build a new one.'); end if;
  end if;
  fw := coalesce(nullif(f ->> 'framework', '')::uuid, s.framework);
  if not exists (select 1 from elv_frameworks where id = fw and status = 'Active') then return refuse('elevate.calibration.manage', 'A set is built on an approved framework.'); end if;
  cs := coalesce(array(select jsonb_array_elements_text(f -> 'codes')), s.codes);
  if cardinality(cs) = 0 or exists (select 1 from unnest(cs) c where not exists (select 1 from elv_framework_items i where i.framework = fw and i.code = c and i.kind = 'dimension')) then
    return refuse('elevate.calibration.manage', 'Name the dimensions of that framework the set asks about.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'name', s.name)), '')) < 3 or length(coalesce(trim(coalesce(f ->> 'description', s.description)), '')) < 10 then
    return refuse('elevate.calibration.manage', 'Name the set and say what appraisers look at.'); end if;
  if nullif(f ->> 'url', '') is not null and f ->> 'url' !~* '^https?://' then return refuse('elevate.calibration.manage', 'A link starts with https://.'); end if;
  if nullif(f ->> 'expert', '') is not null and not _elv_authorized((f ->> 'expert')::uuid, (select short from elv_frameworks where id = fw)) then
    return refuse('elevate.calibration.manage', 'The expert holds a current authorization to appraise under this framework.'); end if;
  if p_id is null then
    insert into elv_calibration_sets (framework, name, description, url, codes, expert, created_by)
      values (fw, trim(f ->> 'name'), trim(f ->> 'description'), nullif(trim(f ->> 'url'), ''), cs, nullif(f ->> 'expert', '')::uuid, current_person_id()) returning id into sid;
  else
    update elv_calibration_sets set name = trim(coalesce(f ->> 'name', name)), description = trim(coalesce(f ->> 'description', description)),
        url = case when f ? 'url' then nullif(trim(f ->> 'url'), '') else url end, codes = cs,
        expert = coalesce(nullif(f ->> 'expert', '')::uuid, expert), expert_ratings = case when cs <> s.codes then '{}' else expert_ratings end where id = p_id;
  end if;
  return a || jsonb_build_object('id', sid);
end $$;

-- The expert's ratings: one level and one reason for each dimension the set asks about.
create or replace function elevate_calibration_expert(p_set uuid, p_ratings jsonb, p_reasons jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); s elv_calibration_sets;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from elv_calibration_sets where id = p_set;
  if s.id is null or s.expert is distinct from current_person_id() then return refuse('elevate.appraise', 'Only the expert named for the set rates it.'); end if;
  if s.status <> 'Draft' then return refuse('elevate.appraise', 'The set is open; its expert ratings are kept as they were.'); end if;
  if exists (select 1 from unnest(s.codes) c where not exists (select 1 from elv_framework_levels l where l.framework = s.framework and l.rank::text = p_ratings ->> c)
                                                 or length(coalesce(trim(p_reasons ->> c), '')) < 20) then
    return refuse('elevate.appraise', 'Give a level of the framework and a reason for every dimension the set asks about.'); end if;
  update elv_calibration_sets set expert_ratings = (select jsonb_object_agg(c, (p_ratings ->> c)::int) from unnest(s.codes) c),
      expert_reasons = (select jsonb_object_agg(c, trim(p_reasons ->> c)) from unnest(s.codes) c), expert_at = now() where id = p_set;
  return a;
end $$;

create or replace function elevate_calibration_open(p_set uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s elv_calibration_sets; a jsonb;
begin
  select * into s from elv_calibration_sets where id = p_set;
  a := authorize('elevate.calibration.open', 'educator_effectiveness', null, array[s.created_by, s.expert]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if s.id is null or s.status <> 'Draft' then return refuse('elevate.calibration.open', 'Only a draft set is opened.'); end if;
  if current_person_id() in (s.created_by, s.expert) then return refuse('elevate.calibration.open', 'Someone other than the person who built or rated the set opens it.'); end if;
  if s.expert_at is null then return refuse('elevate.calibration.open', 'The expert has not rated it yet.'); end if;
  update elv_calibration_sets set status = 'Open', opened_by = current_person_id(), opened_at = now() where id = p_set;
  return a;
end $$;

-- An appraiser's attempt. Anyone who appraises may try a set, as often as they like; each attempt is kept.
create or replace function elevate_calibration_attempt(p_set uuid, p_ratings jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); s elv_calibration_sets;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from elv_calibration_sets where id = p_set;
  if s.id is null or s.status <> 'Open' then return refuse('elevate.appraise', 'No such open set.'); end if;
  if s.expert = current_person_id() then return refuse('elevate.appraise', 'The expert does not take their own set.'); end if;
  if exists (select 1 from unnest(s.codes) c where not exists (select 1 from elv_framework_levels l where l.framework = s.framework and l.rank::text = p_ratings ->> c)) then
    return refuse('elevate.appraise', 'Give a level of the framework for every dimension the set asks about.'); end if;
  insert into elv_calibration_attempts (set, person, ratings) values (p_set, current_person_id(), (select jsonb_object_agg(c, (p_ratings ->> c)::int) from unnest(s.codes) c));
  return a;
end $$;

-- One attempt beside the expert: same level, one apart, further apart. For the person who made it.
create or replace function _elv_compare(p_set uuid, p_ratings jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('code', c, 'name', (select i.name from elv_framework_items i where i.framework = s.framework and i.code = c),
      'mine', (select name from elv_framework_levels where framework = s.framework and rank = (p_ratings ->> c)::int),
      'expert', (select name from elv_framework_levels where framework = s.framework and rank = (s.expert_ratings ->> c)::int), 'why', s.expert_reasons ->> c,
      'apart', case abs((p_ratings ->> c)::int - (s.expert_ratings ->> c)::int) when 0 then 'Same level' when 1 then 'One level apart' else 'Further apart' end) order by c), '[]')
    from elv_calibration_sets s, unnest(s.codes) c where s.id = p_set
$$;
revoke all on function _elv_compare(uuid, jsonb) from public, anon, authenticated;

create or replace function elevate_calibration() returns jsonb language sql stable security definer set search_path = public as $$
  with mg as (select _elv_min_group() n),
       office as (select _elv_can('elevate.calibration.manage') ok)
  select jsonb_build_object('allowed', true, 'can_manage', (select ok from office), 'can_open', _elv_can('elevate.calibration.open'), 'min_group', (select n from mg),
    'says', 'A set is a lesson everyone can look at, rated by an expert who gives a reason for each rating. Your attempt is set beside the expert''s, dimension by dimension, as a place to start a conversation. It is not a score of you, and no one is ranked.',
    'sets', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'description', s.description, 'url', s.url, 'status', s.status, 'sample', s.sample,
        'framework', f.short || ', version ' || f.version, 'framework_id', f.id, 'expert', ep.full_name, 'rated', s.expert_at is not null, 'is_expert', s.expert = current_person_id(),
        'built_by_me', s.created_by = current_person_id(),
        'dimensions', (select jsonb_agg(jsonb_build_object('code', c, 'name', (select i.name from elv_framework_items i where i.framework = s.framework and i.code = c)) order by c) from unnest(s.codes) c),
        'levels', _elv_levels(s.framework),
        'my_attempts', (select count(*) from elv_calibration_attempts t where t.set = s.id and t.person = current_person_id()),
        'my_last', (select _elv_compare(s.id, t.ratings) from elv_calibration_attempts t where t.set = s.id and t.person = current_person_id() order by t.at desc limit 1),
        'expert_view', case when s.expert = current_person_id() or ((select ok from office) and s.status <> 'Draft') then
            (select jsonb_object_agg(c, jsonb_build_object('level', (select name from elv_framework_levels where framework = s.framework and rank = (s.expert_ratings ->> c)::int), 'why', s.expert_reasons ->> c)) from unnest(s.codes) c) end,
        -- for the office: how the group did, dimension by dimension, only when enough people tried
        'group', case when (select ok from office) then (select case when count(distinct t.person) >= (select n from mg) then
              (select jsonb_agg(jsonb_build_object('code', c, 'same', (select count(*) from elv_calibration_attempts x where x.set = s.id and (x.ratings ->> c)::int = (s.expert_ratings ->> c)::int),
                  'one_apart', (select count(*) from elv_calibration_attempts x where x.set = s.id and abs((x.ratings ->> c)::int - (s.expert_ratings ->> c)::int) = 1),
                  'further', (select count(*) from elv_calibration_attempts x where x.set = s.id and abs((x.ratings ->> c)::int - (s.expert_ratings ->> c)::int) > 1)) order by c) from unnest(s.codes) c)
            end from elv_calibration_attempts t where t.set = s.id) end,
        'people_tried', case when (select ok from office) then (select count(distinct t.person) from elv_calibration_attempts t where t.set = s.id) end)
        order by (s.status = 'Closed'), s.created_at desc), '[]')
        from elv_calibration_sets s join elv_frameworks f on f.id = s.framework left join people ep on ep.id = s.expert
       where s.status = 'Open' or (select ok from office) or s.expert = current_person_id() or _elv_can('elevate.calibration.open')),
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'label', f.short || ', version ' || f.version,
        'dimensions', (select jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.sort, i.code) from elv_framework_items i where i.framework = f.id and i.kind = 'dimension')) order by f.short), '[]')
        from elv_frameworks f where f.status = 'Active' and (select ok from office)))
   where current_person_id() is not null and (_elv_can('elevate.office.view') or exists (select 1 from elv_appraisers x where x.person = current_person_id())
     or exists (select 1 from elv_evaluations e where e.appraiser = current_person_id()))
$$;

-- ------------------------------------------------------------------ trends over years
-- For each cycle and each dimension, how many ratings were given at each level, among summatives shared. A group
-- smaller than the district's setting is not shown. No total, average or ranking.
create or replace function elevate_trends(p_framework_short text default null) returns jsonb language sql stable security definer set search_path = public as $$
  with mg as (select _elv_min_group() n),
       ap as (select e.id, e.framework, e.cycle, f.short from elv_evaluations e join elv_frameworks f on f.id = e.framework
               where e.summative_shared_at is not null and e.scope = 'Full' and (p_framework_short is null or f.short = p_framework_short)),
       groups as (select cycle, short, count(*) n from ap group by cycle, short)
  select jsonb_build_object('allowed', true, 'min_group', (select n from mg),
    'says', 'Counts of ratings by level, for each dimension, cycle by cycle. A group smaller than the district''s setting is not shown, so no one''s rating can be read from it. No total, average or ranking is computed.',
    'series', (select coalesce(jsonb_agg(jsonb_build_object('cycle', c.name, 'starts', c.starts, 'framework', g.short, 'appraisals', case when g.n >= (select n from mg) then g.n end, 'hidden', g.n < (select n from mg),
        'dimensions', case when g.n >= (select n from mg) then (select jsonb_agg(jsonb_build_object('code', d.code, 'name', d.name,
            'levels', (select jsonb_agg(jsonb_build_object('level', l.name, 'ratings', (select count(*) from ap x join elv_ratings r on r.evaluation = x.id and r.code = d.code and r.level_rank = l.rank
                                                                                         where x.cycle = g.cycle and x.short = g.short)) order by l.rank desc)
                        from elv_framework_levels l where l.framework = (select framework from ap x where x.cycle = g.cycle and x.short = g.short limit 1))) order by d.sort, d.code)
            from elv_framework_items d where d.framework = (select framework from ap x where x.cycle = g.cycle and x.short = g.short limit 1) and d.kind = 'dimension') end)
        order by c.starts, g.short), '[]')
        from groups g join elv_cycles c on c.id = g.cycle))
   where _elv_can('elevate.office.view')
$$;

grant execute on function elevate_calibration_save(uuid, jsonb), elevate_calibration_expert(uuid, jsonb, jsonb), elevate_calibration_open(uuid), elevate_calibration_attempt(uuid, jsonb),
  elevate_calibration(), elevate_trends(text) to authenticated;
select _hand_functions_to_app();
