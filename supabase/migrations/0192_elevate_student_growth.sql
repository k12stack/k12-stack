-- 0192 Elevate Stack, phase 6: student growth (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md,
-- "Phase 6"). Rules: 19 TAC 150.1001(f)(2), 150.1002(d), (f), (g) for teachers; 150.1022(f) for principals.
--
--   * A district's growth measures are a catalog: what kind of measure, how growth is determined, where the data come
--     from, what "met expected growth" means. A measure is used only after someone other than its author approves it,
--     and is sealed once approved.
--   * A result is two counts on one appraisal: how many students, how many met expected growth. No student is named or
--     stored in Elevate. Teaching and Learning does not announce results yet (learning.growth.measured is documented,
--     not built), so a person enters them from the measure's source.
--   * Student performance (teachers) and campus growth (principals) are rated by the appraiser, with a written reason,
--     beside the results. Nothing calculates the rating, and no result is turned into a score or a weight
--     (150.1002(f) applies only "if calculating a single overall summative score"; Elevate calculates none).
--   * Each teacher is rated "using one of the terms" of 150.1002(g): the district chooses whether its screens say
--     "proficient" or "at expectations".

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('elevate.growth.manage',  'Specialist', 'Educator Effectiveness Specialist and above draft student growth measures'),
  ('elevate.growth.approve', 'Director',   'The Director of Educator Effectiveness approves a growth measure someone else drafted')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'educator_effectiveness' where action in ('elevate.growth.manage', 'elevate.growth.approve') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Elevate', v.label, v.value_type, 'department:educator_effectiveness'
  from organizations o, (values
  ('elevate_growth_small_n', '10'::jsonb, 'A district choice. No law sets the number. A result for fewer students than this is shown with a note that a few students can move it a long way.', 'Results for fewer students than this carry a caution (students)', 'number'),
  ('elevate_sp_terms', '"levels"'::jsonb, '19 TAC 150.1002(g): each teacher is evaluated on the performance of their students "using one of the terms" of five categories, such as "proficient or at expectations". "levels" shows the first term; "expectations" the second.', 'Words for student performance (levels, or expectations)', 'text')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- The paired terms, as 150.1002(g) gives them (universal: global, written by migrations).
create table elv_sp_terms (rank int primary key, level text not null, expectation text not null, citation text not null, read_on date not null);
insert into elv_sp_terms values
  (5, 'Distinguished', 'Well above expectations', '19 TAC §150.1002(g)(1)', date '2026-12-09'),
  (4, 'Accomplished', 'Above expectations', '19 TAC §150.1002(g)(2)', date '2026-12-09'),
  (3, 'Proficient', 'At expectations', '19 TAC §150.1002(g)(3)', date '2026-12-09'),
  (2, 'Developing', 'Below expectations', '19 TAC §150.1002(g)(4)', date '2026-12-09'),
  (1, 'Improvement needed', 'Well below expectations', '19 TAC §150.1002(g)(5)', date '2026-12-09');
alter table elv_sp_terms enable row level security;
create policy elv_sp_terms_read on elv_sp_terms for select to authenticated using (true);
revoke all on elv_sp_terms from public, anon;
revoke insert, update, delete, truncate on elv_sp_terms from k12_app, authenticated;
grant select on elv_sp_terms to authenticated, k12_app;

create table elv_growth_measures (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) >= 3),
  kind text not null check (kind in ('Student learning objective', 'Portfolio', 'District assessment', 'Teacher-created assessment',
                                     'Third-party assessment, third-party targets', 'Third-party assessment, district targets', 'Other')),
  method text not null check (length(trim(method)) >= 20),        -- how growth is determined, in the district's words
  expected text not null check (length(trim(expected)) >= 10),     -- what "met expected growth" means for this measure
  source text not null check (length(trim(source)) >= 3),          -- where the data come from
  applies_to text, for_kind text not null default 'Teacher' check (for_kind in ('Teacher', 'Principal')),
  status text not null default 'Draft' check (status in ('Draft', 'Active', 'Retired')),
  drafted_by uuid references people(id), approved_by uuid references people(id), approved_at timestamptz, retired_at timestamptz,
  sample boolean not null default false, created_at timestamptz not null default now()
);
create table elv_growth_results (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id), measure uuid not null references elv_growth_measures(id),
  students int not null check (students > 0), met int not null check (met >= 0), period text not null check (length(trim(period)) >= 3),
  note text, document uuid references documents(id), entered_by uuid not null references people(id), entered_at timestamptz not null default now(),
  supersedes uuid references elv_growth_results(id), superseded boolean not null default false, sample boolean not null default false,
  check (met <= students)
);
select _org_table(t) from unnest(array['elv_growth_measures', 'elv_growth_results']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_growth_measures', 'elv_growth_results']::regclass[]) t;
create unique index elv_growth_measures_name on elv_growth_measures (org_id, name) where status <> 'Retired';
create index on elv_growth_results (evaluation);
revoke select on elv_growth_measures, elv_growth_results from authenticated;

create or replace function _elv_measure_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if old.status <> 'Draft' and (new.name, new.kind, new.method, new.expected, new.source, new.for_kind, new.drafted_by, new.approved_by) is distinct from (old.name, old.kind, old.method, old.expected, old.source, old.for_kind, old.drafted_by, old.approved_by) then
    raise exception 'An approved growth measure is not edited. Retire it and draft a new one.' using errcode = 'check_violation'; end if;
  if old.status = 'Retired' and new.status <> 'Retired' then raise exception 'A retired measure stays retired.' using errcode = 'check_violation'; end if;
  return new;
end $$;
create trigger elv_measure_keep before update on elv_growth_measures for each row execute function _elv_measure_keep();
-- A result is entered once; a correction is a new result that replaces it.
create or replace function _elv_result_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  if tg_op = 'UPDATE' and (new.superseded and not old.superseded) and (new.evaluation, new.measure, new.students, new.met, new.period, new.entered_by) is not distinct from (old.evaluation, old.measure, old.students, old.met, old.period, old.entered_by) then return new; end if;
  raise exception 'A growth result is never edited. Enter a correction that replaces it.' using errcode = 'check_violation';
end $$;
create trigger elv_result_keep before update or delete on elv_growth_results for each row execute function _elv_result_keep();

-- ------------------------------------------------------------------ the catalog
create or replace function elevate_measure_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.growth.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); m elv_growth_measures; mid uuid := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into m from elv_growth_measures where id = p_id;
    if not found then return refuse('elevate.growth.manage', 'No such measure.'); end if;
    if m.status <> 'Draft' then return refuse('elevate.growth.manage', 'An approved measure is not edited. Retire it and draft a new one.'); end if;
  end if;
  if length(coalesce(trim(coalesce(f ->> 'name', m.name)), '')) < 3 then return refuse('elevate.growth.manage', 'Name the measure.'); end if;
  if coalesce(f ->> 'kind', m.kind) not in ('Student learning objective', 'Portfolio', 'District assessment', 'Teacher-created assessment', 'Third-party assessment, third-party targets', 'Third-party assessment, district targets', 'Other') then
    return refuse('elevate.growth.manage', 'Say what kind of measure it is.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'method', m.method)), '')) < 20 then return refuse('elevate.growth.manage', 'Say how growth is determined, so anyone can see how a result came about.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'expected', m.expected)), '')) < 10 then return refuse('elevate.growth.manage', 'Say what "met expected growth" means for this measure.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'source', m.source)), '')) < 3 then return refuse('elevate.growth.manage', 'Say where the data come from.'); end if;
  if coalesce(f ->> 'for_kind', m.for_kind, 'Teacher') not in ('Teacher', 'Principal') then return refuse('elevate.growth.manage', 'A measure is for teachers or for principals (campus growth).'); end if;
  if p_id is null then
    insert into elv_growth_measures (name, kind, method, expected, source, applies_to, for_kind, drafted_by)
      values (trim(f ->> 'name'), f ->> 'kind', trim(f ->> 'method'), trim(f ->> 'expected'), trim(f ->> 'source'), nullif(trim(f ->> 'applies_to'), ''), coalesce(f ->> 'for_kind', 'Teacher'), current_person_id()) returning id into mid;
  else
    update elv_growth_measures set name = trim(coalesce(f ->> 'name', name)), kind = coalesce(f ->> 'kind', kind), method = trim(coalesce(f ->> 'method', method)), expected = trim(coalesce(f ->> 'expected', expected)),
        source = trim(coalesce(f ->> 'source', source)), applies_to = case when f ? 'applies_to' then nullif(trim(f ->> 'applies_to'), '') else applies_to end, for_kind = coalesce(f ->> 'for_kind', for_kind) where id = p_id;
  end if;
  return a || jsonb_build_object('id', mid);
end $$;

create or replace function elevate_measure_approve(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.growth.approve', 'educator_effectiveness'); m elv_growth_measures;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into m from elv_growth_measures where id = p_id;
  if not found or m.status <> 'Draft' then return refuse('elevate.growth.approve', 'Only a draft measure is approved.'); end if;
  if m.drafted_by = current_person_id() then return refuse('elevate.growth.approve', 'Someone other than the person who drafted a measure approves it.'); end if;
  update elv_growth_measures set status = 'Active', approved_by = current_person_id(), approved_at = now() where id = p_id;
  return a;
end $$;

create or replace function elevate_measure_retire(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.growth.approve', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update elv_growth_measures set status = 'Retired', retired_at = now() where id = p_id and status = 'Active';
  if not found then return refuse('elevate.growth.approve', 'Only an approved measure is retired.'); end if;
  return a;
end $$;

-- ------------------------------------------------------------------ results
-- Two counts on one appraisal, from an approved measure, by the appraiser or the office. p_fields.supersedes corrects one.
create or replace function elevate_growth_result(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); e elv_evaluations; m elv_growth_measures; old elv_growth_results; act text; a jsonb; rid uuid; fw elv_frameworks;
begin
  if nullif(f ->> 'supersedes', '') is not null then select * into old from elv_growth_results where id = (f ->> 'supersedes')::uuid; end if;
  select * into e from elv_evaluations where id = coalesce(old.evaluation, nullif(f ->> 'evaluation', '')::uuid);
  act := case when e.appraiser = current_person_id() then 'elevate.appraise' else 'elevate.office.manage' end;
  a := authorize(act, case when act = 'elevate.office.manage' then 'educator_effectiveness' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse(act, 'No such appraisal.'); end if;
  if e.status = 'Closed' then return refuse(act, 'This appraisal is closed.'); end if;
  if old.id is not null and old.superseded then return refuse(act, 'That result has already been corrected.'); end if;
  select * into m from elv_growth_measures where id = coalesce(nullif(f ->> 'measure', '')::uuid, old.measure);
  select * into fw from elv_frameworks where id = e.framework;
  if m.id is null or m.status <> 'Active' then return refuse(act, 'Use an approved measure from the district''s catalog.'); end if;
  if m.for_kind <> (case when fw.kind = 'Principal' then 'Principal' else 'Teacher' end) then return refuse(act, format('That measure is for %s.', lower(m.for_kind) || 's')); end if;
  if nullif(f ->> 'students', '') is null or (f ->> 'students')::int < 1 or nullif(f ->> 'met', '') is null or (f ->> 'met')::int < 0 or (f ->> 'met')::int > (f ->> 'students')::int then
    return refuse(act, 'Give how many students the result covers and how many met expected growth. No student is named here.'); end if;
  if length(coalesce(trim(coalesce(f ->> 'period', old.period)), '')) < 3 then return refuse(act, 'Say what period the result covers.'); end if;
  insert into elv_growth_results (evaluation, measure, students, met, period, note, document, entered_by, supersedes)
    values (e.id, m.id, (f ->> 'students')::int, (f ->> 'met')::int, trim(coalesce(f ->> 'period', old.period)), nullif(trim(f ->> 'note'), ''), nullif(f ->> 'document', '')::uuid, current_person_id(), old.id) returning id into rid;
  if old.id is not null then update elv_growth_results set superseded = true where id = old.id; end if;
  perform _elv_log(e.id, case when old.id is null then 'Growth result entered' else 'Growth result corrected' end, format('%s: %s of %s students met expected growth (%s).', m.name, f ->> 'met', f ->> 'students', trim(coalesce(f ->> 'period', old.period))));
  return a || jsonb_build_object('id', rid);
end $$;

-- ------------------------------------------------------------------ the rating
-- Student performance (SP) for a teacher, campus growth (CG) for a principal: the appraiser's judgment, with a reason,
-- beside at least one result. elevate_rate takes them as two more codes.
select pg_temp._elv_patch('elevate_rate(uuid, text, integer, text, boolean)'::regprocedure,
  $x$  select * into i from elv_framework_items where framework = e.framework and code = p_code and kind = 'dimension';
  if not found then return refuse$x$,
  $x$  if p_code in ('SP', 'CG') then
    if p_code <> (case when (select kind from elv_frameworks where id = e.framework) = 'Principal' then 'CG' else 'SP' end) then
      return refuse('elevate.appraise', 'A teacher''s appraisal rates student performance (SP); a principal''s rates campus growth (CG).'); end if;
    if na then return refuse('elevate.appraise', 'Student performance is part of every appraisal (19 TAC 150.1002(d); 150.1022(f)).'); end if;
    if not exists (select 1 from elv_framework_levels l where l.framework = e.framework and l.rank = p_rank) then return refuse('elevate.appraise', 'That is not a performance level of this framework.'); end if;
    if length(coalesce(trim(p_rationale), '')) < 20 then return refuse('elevate.appraise', 'Write the reason for the rating, pointing at the results.'); end if;
    if not exists (select 1 from elv_growth_results r where r.evaluation = e.id and not r.superseded) then
      return refuse('elevate.appraise', 'Enter the student growth results first. The rating rests on them; nothing calculates it.'); end if;
    insert into elv_ratings (evaluation, code, level_rank, not_applicable, rationale, by) values (p_evaluation, p_code, p_rank, false, trim(p_rationale), current_person_id())
    on conflict (evaluation, code) do update set level_rank = excluded.level_rank, not_applicable = false, rationale = excluded.rationale, by = excluded.by, at = now();
    return a;
  end if;
  select * into i from elv_framework_items where framework = e.framework and code = p_code and kind = 'dimension';
  if not found then return refuse$x$);

-- The summative of a T-TESS appraisal rates student performance; of a T-PESS appraisal, campus growth.
select pg_temp._elv_patch('elevate_summative_share(uuid)'::regprocedure,
  $x$  if missing is not null then return refuse('elevate.appraise', 'Not every dimension is rated yet: ' || missing || '.'); end if;$x$,
  $x$  if missing is not null then return refuse('elevate.appraise', 'Not every dimension is rated yet: ' || missing || '.'); end if;
  if _elv_rulebook(e.framework) = 'T-TESS' and not exists (select 1 from elv_ratings where evaluation = e.id and code = 'SP') then
    return refuse('elevate.appraise', 'Student performance is not rated yet. Each teacher appraisal includes the performance of the teacher''s students (19 TAC 150.1002(d)).'); end if;
  if _elv_rulebook(e.framework) = 'T-PESS' and not exists (select 1 from elv_ratings where evaluation = e.id and code = 'CG') then
    return refuse('elevate.appraise', 'Campus growth is not rated yet. Each principal appraisal includes the academic growth or progress of the campus''s students (19 TAC 150.1022(f)).'); end if;$x$);

-- What the appraisal screen shows: the measures, the results, and the rating beside them.
create or replace function _elv_growth_json(p_evaluation uuid, p_show_rating boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'code', case when f.kind = 'Principal' then 'CG' else 'SP' end,
    'label', case when f.kind = 'Principal' then 'Campus growth' else 'Student performance' end,
    'rule', _elv_rule(case when f.kind = 'Principal' then 'tx.apr.tpess_growth' else 'tx.apr.student_performance_rating' end),
    'small_n', coalesce((_setting('elevate_growth_small_n') #>> '{}')::int, 10),
    'terms', case when f.kind <> 'Principal' then (select jsonb_agg(jsonb_build_object('rank', t.rank, 'level', t.level, 'expectation', t.expectation) order by t.rank desc) from elv_sp_terms t) end,
    'term_kind', coalesce(_setting('elevate_sp_terms') #>> '{}', 'levels'),
    'results', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'measure', m.name, 'kind', m.kind, 'method', m.method, 'expected', m.expected, 'source', m.source,
        'students', r.students, 'met', r.met, 'period', r.period, 'note', r.note, 'entered_by', p.full_name, 'entered_at', r.entered_at, 'sample', r.sample,
        'small', r.students < coalesce((_setting('elevate_growth_small_n') #>> '{}')::int, 10)) order by r.entered_at), '[]')
        from elv_growth_results r join elv_growth_measures m on m.id = r.measure join people p on p.id = r.entered_by where r.evaluation = p_evaluation and not r.superseded),
    'measures', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name, 'kind', m.kind) order by m.name), '[]') from elv_growth_measures m
                  where m.status = 'Active' and m.for_kind = case when f.kind = 'Principal' then 'Principal' else 'Teacher' end),
    'rating', case when p_show_rating then (select jsonb_build_object('rank', r.level_rank, 'level', l.name,
        'expectation', case when f.kind <> 'Principal' then (select t.expectation from elv_sp_terms t where t.rank = r.level_rank) end, 'rationale', r.rationale, 'at', r.at)
        from elv_ratings r left join elv_framework_levels l on l.framework = f.id and l.rank = r.level_rank where r.evaluation = p_evaluation and r.code = case when f.kind = 'Principal' then 'CG' else 'SP' end) end)
    from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.id = p_evaluation
$$;
revoke all on function _elv_growth_json(uuid, boolean) from public, anon, authenticated;
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$'rulebook', _elv_rulebook(e.framework),$x$,
  $x$'rulebook', _elv_rulebook(e.framework), 'growth', _elv_growth_json(e.id, (select ok from show_ratings)),$x$);
-- The steps list says student growth is part of the year.
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$        jsonb_build_object('step', 'Summative shared with the employee',$x$,
  $x$        jsonb_build_object('step', case when f.kind = 'Principal' then 'Campus growth rated beside its results' else 'Student performance rated beside its results' end,
            'done', exists (select 1 from elv_ratings r where r.evaluation = e.id and r.code in ('SP', 'CG')), 'who', 'Appraiser',
            'detail', format('%s result(s) entered', (select count(*) from elv_growth_results g where g.evaluation = e.id and not g.superseded))),
        jsonb_build_object('step', 'Summative shared with the employee',$x$);

-- The catalog screen.
create or replace function elevate_growth() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _elv_can('elevate.growth.manage'), 'can_approve', _elv_can('elevate.growth.approve'), 'me', current_person_id(),
    'says', 'A measure says how growth is determined, what "met expected growth" means, and where the data come from. Results are counts on an appraisal; no student is named in Elevate. The appraiser rates student performance beside them; nothing calculates the rating.',
    'rules', (select coalesce(jsonb_agg(_elv_rule(k) order by k), '[]') from unnest(array['tx.apr.student_performance', 'tx.apr.student_performance_rating', 'tx.apr.overall_score', 'tx.apr.tpess_growth']) k where _elv_rule(k) is not null),
    'terms', (select jsonb_agg(to_jsonb(t) order by t.rank desc) from elv_sp_terms t),
    'measures', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'name', m.name, 'kind', m.kind, 'method', m.method, 'expected', m.expected, 'source', m.source, 'applies_to', m.applies_to, 'for_kind', m.for_kind,
        'status', m.status, 'drafted_by', dp.full_name, 'mine', m.drafted_by = current_person_id(), 'approved_by', ap.full_name, 'approved_at', m.approved_at, 'sample', m.sample,
        'results', (select count(*) from elv_growth_results r where r.measure = m.id and not r.superseded)) order by (m.status = 'Retired'), m.for_kind desc, m.name), '[]')
        from elv_growth_measures m left join people dp on dp.id = m.drafted_by left join people ap on ap.id = m.approved_by))
   where _elv_can('elevate.office.view')
$$;

grant execute on function elevate_measure_save(uuid, jsonb), elevate_measure_approve(uuid), elevate_measure_retire(uuid), elevate_growth_result(jsonb), elevate_growth() to authenticated;
select _hand_functions_to_app();
