-- 0187 Elevate Stack, phase 3: visits, evidence, feedback, goals, conferences, ratings, the employee's answer, and
-- the district's instructional priorities (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md).
--
-- Rules of the stack, set here:
--   * Coaching and appraisal are two kinds of record. Every visit says which it is when it is made, and that never
--     changes. A coaching visit is appraisal evidence only if the district's setting allows it and the appraiser marks
--     that one visit, with a reason the employee sees. Nothing moves on its own.
--   * Evidence is written once. A correction is a new entry that points at the one it replaces. Each entry keeps its
--     source, its author and its time, and can sit under several dimensions without being copied.
--   * The employee sees a visit when it is shared, and sees every piece of evidence a rating rests on before the
--     rating is shared. The employee can add evidence and answer in their own words at any time.
--   * A rating is one person's judgment: the assigned appraiser's, on one dimension, with a written reason, resting
--     on evidence filed under that dimension. No total, average or overall score is computed, here or on any screen.
--   * A district's instructional priorities are context beside a dimension. They are never a rating criterion.
--   * Trends are shown for groups, never for a person, and never for a group smaller than the district's setting.
--   * No model is used in this phase. The feedback check is a fixed list of plain tests and blocks nothing.

create table elv_observations (
  id uuid primary key default gen_random_uuid(),
  employee uuid not null references people(id), observer uuid not null references people(id), evaluation uuid references elv_evaluations(id),
  purpose text not null check (purpose in ('Formative coaching', 'Formal appraisal')),
  kind text not null check (kind in ('Walkthrough', 'Informal visit', 'Coaching conversation', 'Formal observation')),
  started_at timestamptz not null, minutes int check (minutes between 1 and 600), setting text,
  status text not null default 'Draft' check (status in ('Draft', 'Shared', 'Discarded')),
  in_appraisal boolean not null default false, in_appraisal_reason text,
  shared_at timestamptz, discard_reason text,
  sample boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (employee <> observer), check (purpose <> 'Formal appraisal' or evaluation is not null)
);
create table elv_feedback (
  observation uuid primary key references elv_observations(id),
  observed text, shows text, matters text, working text, improve text, support text, review_plan text, review_on date,
  updated_at timestamptz not null default now()
);
create table elv_evidence (
  id uuid primary key default gen_random_uuid(),
  employee uuid not null references people(id), evaluation uuid references elv_evaluations(id), observation uuid references elv_observations(id),
  source text not null check (source in ('Direct observation', 'Teacher-provided evidence', 'Student work', 'Assessment data', 'Conference', 'Other documentation')),
  body text not null check (length(trim(body)) >= 10), noted_at timestamptz not null default now(), context text,
  author uuid not null references people(id), document uuid references documents(id),
  supersedes uuid references elv_evidence(id), superseded boolean not null default false,
  sample boolean not null default false, created_at timestamptz not null default now()
);
create table elv_evidence_tags (
  evidence uuid not null references elv_evidence(id), code text not null, tagged_by uuid references people(id), at timestamptz not null default now(),
  primary key (evidence, code)
);
create table elv_responses (
  id bigserial primary key, employee uuid not null references people(id), evaluation uuid references elv_evaluations(id), observation uuid references elv_observations(id),
  body text not null check (length(trim(body)) >= 2), at timestamptz not null default now(),
  check (evaluation is not null or observation is not null)
);
create table elv_goals (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id),
  kind text not null check (kind in ('Professional growth', 'Student growth')),
  statement text not null check (length(trim(statement)) >= 10), measure text,
  status text not null default 'Draft' check (status in ('Draft', 'Agreed', 'Met', 'Partly met', 'Not met')),
  reflection text, set_by uuid references people(id), agreed_by uuid references people(id), agreed_at timestamptz, created_at timestamptz not null default now()
);
create table elv_conferences (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id),
  kind text not null check (kind in ('Goal setting', 'Pre-conference', 'Post-conference', 'Mid-year', 'End of year', 'Other')),
  scheduled_at timestamptz, held_at timestamptz, notes text, by uuid references people(id), created_at timestamptz not null default now(),
  check (scheduled_at is not null or held_at is not null)
);
create table elv_ratings (
  evaluation uuid not null references elv_evaluations(id), code text not null,
  level_rank int, not_applicable boolean not null default false, rationale text not null check (length(trim(rationale)) >= 20),
  by uuid not null references people(id), at timestamptz not null default now(),
  primary key (evaluation, code), check ((level_rank is null) = not_applicable)
);
create table elv_priorities (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) >= 3), description text,
  kind text not null check (kind in ('Instructional model', 'Instructional priority', 'Curriculum expectation', 'Campus improvement priority', 'District strategic goal')),
  campus text, active boolean not null default true, sort int not null default 0,
  created_by uuid references people(id), sample boolean not null default false, created_at timestamptz not null default now()
);
create table elv_priority_links (
  priority uuid not null references elv_priorities(id), framework uuid not null references elv_frameworks(id), code text not null,
  primary key (priority, framework, code)
);
select _org_table(t) from unnest(array['elv_observations', 'elv_feedback', 'elv_evidence', 'elv_evidence_tags', 'elv_responses', 'elv_goals', 'elv_conferences', 'elv_ratings',
  'elv_priorities', 'elv_priority_links']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['elv_observations', 'elv_feedback', 'elv_evidence', 'elv_evidence_tags', 'elv_responses', 'elv_goals', 'elv_conferences', 'elv_ratings']::regclass[]) t;
create index on elv_observations (employee, status);
create index on elv_observations (observer, status);
create index on elv_observations (evaluation);
create index on elv_evidence (evaluation);
create index on elv_evidence (observation);
create index on elv_evidence_tags (code);
create index on elv_responses (evaluation);
create index on elv_goals (evaluation);
create index on elv_conferences (evaluation);
revoke select on elv_observations, elv_feedback, elv_evidence, elv_evidence_tags, elv_responses, elv_goals, elv_conferences, elv_ratings, elv_priorities, elv_priority_links from authenticated;

-- A visit's purpose, its employee and its observer never change. Evidence and answers are written once.
create or replace function _elv_observation_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  if (new.purpose, new.employee, new.observer) is distinct from (old.purpose, old.employee, old.observer) then
    raise exception 'A visit keeps its purpose, its employee and its observer.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger elv_observation_keep before update on elv_observations for each row execute function _elv_observation_keep();
create or replace function _elv_evidence_keep() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;   -- a demo sandbox being copied (0180)
  -- When a whole organization is deleted (only a sandbox can be) the rows go with it, as with the legal hold guard (0070, 0183).
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  if tg_op = 'DELETE' then raise exception 'Evidence is never removed. Replace it with a corrected entry.' using errcode = 'check_violation'; end if;
  if (to_jsonb(new) - 'superseded') is distinct from (to_jsonb(old) - 'superseded') or (old.superseded and not new.superseded) then
    raise exception 'Evidence is never edited. Replace it with a corrected entry.' using errcode = 'check_violation';
  end if;
  return new;
end $$;
create trigger elv_evidence_keep before update or delete on elv_evidence for each row execute function _elv_evidence_keep();
create or replace function _elv_written_once() returns trigger language plpgsql set search_path = public as $$
begin
  -- When a whole organization is deleted (only a sandbox can be) the rows go with it, as with the legal hold guard (0070, 0183).
  if tg_op = 'DELETE' and not exists (select 1 from organizations where id = old.org_id) then return old; end if;
  raise exception 'An answer is never edited or removed.' using errcode = 'check_violation';
end $$;
create trigger elv_responses_once before update or delete on elv_responses for each row execute function _elv_written_once();

-- ------------------------------------------------------------------ helpers
-- What the signed-in person is to an appraisal: its appraiser, its employee, a leader over the campus, or the office.
create or replace function _elv_role(p_evaluation uuid) returns text language sql stable security definer set search_path = public as $$
  select case when e.appraiser = current_person_id() then 'appraiser' when e.employee = current_person_id() then 'employee'
              when _elv_leads(e.campus) then 'lead'
              when _elv_can('elevate.office.view') and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra)) then 'office' end
    from elv_evaluations e where e.id = p_evaluation
$$;
-- The employee's appraisal in a cycle that is open today, if there is one.
create or replace function _elv_open_evaluation(p_employee uuid) returns uuid language sql stable security definer set search_path = public as $$
  select e.id from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.employee = p_employee and e.status <> 'Closed' and c.status = 'Open' order by c.starts desc, e.created_at limit 1
$$;
-- Evidence a rating may rest on: the employee's own, a conference's, or what was seen on a shared visit that counts
-- toward the appraisal. A draft visit and a coaching visit that was not marked are not among it.
create or replace function _elv_counts(v elv_evidence) returns boolean language sql stable security definer set search_path = public as $$
  select not v.superseded and (v.observation is null or exists (select 1 from elv_observations o where o.id = v.observation and o.status = 'Shared' and o.in_appraisal))
$$;
-- The feedback check: plain tests, no model. It advises; it blocks nothing.
create or replace function _elv_feedback_notes(p_observation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select to_jsonb(array_remove(array[
    case when length(coalesce(trim(f.observed), '')) < 20 then 'Say what was observed: what the teacher and the students said and did.' end,
    case when not exists (select 1 from elv_evidence v where v.observation = p_observation and not v.superseded) then 'No evidence is recorded for this visit, so the feedback points at nothing.' end,
    case when exists (select 1 from elv_evidence v where v.observation = p_observation and not v.superseded and not exists (select 1 from elv_evidence_tags t where t.evidence = v.id)) then 'Some evidence is not filed under any dimension.' end,
    case when concat_ws(' ', f.observed, f.shows, f.working, f.improve) ~* '\m(good job|great job|great lesson|nice work|well done|keep up the good work|keep it up|awesome)\M' then 'Some wording is general praise. Name what was done and what it did for students.' end,
    case when length(coalesce(trim(f.improve), '')) >= 10 and length(coalesce(trim(f.support), '')) < 10 then 'Something to improve is named with no action or support beside it.' end,
    case when length(coalesce(trim(f.improve), '')) >= 10 and f.review_on is null and length(coalesce(trim(f.review_plan), '')) < 5 then 'There is no plan for when progress will be looked at.' end,
    case when length(coalesce(trim(f.working), '')) < 10 then 'Nothing is named as working well.' end,
    case when length(coalesce(trim(f.matters), '')) < 10 then 'Why it matters for students is not said.' end], null))
    from (select 1) one left join elv_feedback f on f.observation = p_observation
$$;
revoke all on function _elv_role(uuid), _elv_open_evaluation(uuid), _elv_counts(elv_evidence), _elv_feedback_notes(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ visits and feedback
-- Start a visit or keep working on a draft. Saving is the autosave: a draft is on the server, not in the browser.
create or replace function elevate_observation_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); o elv_observations; oid uuid := p_id; emp uuid; ev uuid; e elv_evaluations; fb jsonb := coalesce(f -> 'feedback', '{}');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is null then
    emp := nullif(f ->> 'employee', '')::uuid;
    if emp is null or not exists (select 1 from people where id = emp and active) then return refuse('elevate.appraise', 'No such employee.'); end if;
    if emp = me then return refuse('elevate.appraise', 'No one observes themselves.'); end if;
    if coalesce(f ->> 'purpose', '') not in ('Formative coaching', 'Formal appraisal') then return refuse('elevate.appraise', 'Say what the visit is for: formative coaching or formal appraisal. It cannot be changed afterwards.'); end if;
    if nullif(f ->> 'started_at', '') is null or (f ->> 'started_at')::timestamptz > now() + interval '5 minutes' then return refuse('elevate.appraise', 'Give when the visit began. It cannot be in the future.'); end if;
    ev := _elv_open_evaluation(emp);
    select * into e from elv_evaluations where id = ev;
    if f ->> 'purpose' = 'Formal appraisal' then
      if e.id is null or e.appraiser <> me then return refuse('elevate.appraise', 'Only the assigned appraiser records a formal appraisal visit.'); end if;
      if e.status in ('Summative shared', 'Acknowledged') then return refuse('elevate.appraise', 'The summative has been shared. A new formal visit belongs to the next cycle.'); end if;
      if coalesce(f ->> 'kind', '') not in ('Formal observation', 'Walkthrough') then return refuse('elevate.appraise', 'A formal appraisal visit is a formal observation or a walkthrough.'); end if;
    else
      if not (e.appraiser is not distinct from me or _elv_leads(_elv_campus_of(emp))) then return refuse('elevate.appraise', 'You visit the people you appraise, and the people at a campus you lead.'); end if;
      if coalesce(f ->> 'kind', '') not in ('Walkthrough', 'Informal visit', 'Coaching conversation') then return refuse('elevate.appraise', 'A coaching visit is a walkthrough, an informal visit or a coaching conversation.'); end if;
    end if;
    insert into elv_observations (employee, observer, evaluation, purpose, kind, started_at, minutes, setting, in_appraisal)
      values (emp, me, ev, f ->> 'purpose', f ->> 'kind', (f ->> 'started_at')::timestamptz, nullif(f ->> 'minutes', '')::int, nullif(trim(f ->> 'setting'), ''), f ->> 'purpose' = 'Formal appraisal') returning id into oid;
    insert into elv_feedback (observation) values (oid);
  else
    select * into o from elv_observations where id = p_id;
    if not found or o.observer <> me then return refuse('elevate.appraise', 'No such visit of yours.'); end if;
    if o.status <> 'Draft' then return refuse('elevate.appraise', 'This visit has been shared. Add evidence to it, or record a new visit.'); end if;
    if f ?| array['purpose', 'employee'] then return refuse('elevate.appraise', 'A visit keeps its purpose and its employee.'); end if;
    update elv_observations set minutes = case when f ? 'minutes' then nullif(f ->> 'minutes', '')::int else minutes end,
        setting = case when f ? 'setting' then nullif(trim(f ->> 'setting'), '') else setting end, updated_at = now() where id = p_id;
  end if;
  if fb <> '{}' then
    update elv_feedback set observed = case when fb ? 'observed' then nullif(trim(fb ->> 'observed'), '') else observed end, shows = case when fb ? 'shows' then nullif(trim(fb ->> 'shows'), '') else shows end,
        matters = case when fb ? 'matters' then nullif(trim(fb ->> 'matters'), '') else matters end, working = case when fb ? 'working' then nullif(trim(fb ->> 'working'), '') else working end,
        improve = case when fb ? 'improve' then nullif(trim(fb ->> 'improve'), '') else improve end, support = case when fb ? 'support' then nullif(trim(fb ->> 'support'), '') else support end,
        review_plan = case when fb ? 'review_plan' then nullif(trim(fb ->> 'review_plan'), '') else review_plan end, review_on = case when fb ? 'review_on' then nullif(fb ->> 'review_on', '')::date else review_on end,
        updated_at = now() where observation = oid;
  end if;
  return a || jsonb_build_object('id', oid);
end $$;

-- One piece of evidence: on a visit (by the observer), or on the appraisal itself (by the appraiser, or by the
-- employee as their own). p_fields.supersedes replaces an earlier entry of the same author; the earlier one is kept.
create or replace function elevate_evidence_add(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); a jsonb; o elv_observations; e elv_evaluations; old elv_evidence; src text := f ->> 'source'; vid uuid; codes text[]; fw uuid; act text;
begin
  if nullif(f ->> 'observation', '') is not null then
    select * into o from elv_observations where id = (f ->> 'observation')::uuid;
    select * into e from elv_evaluations where id = o.evaluation;
    act := 'elevate.appraise';
  else
    select * into e from elv_evaluations where id = nullif(f ->> 'evaluation', '')::uuid;
    act := case when e.employee = me then 'elevate.self' else 'elevate.appraise' end;
  end if;
  a := authorize(act);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is not null then
    if o.observer <> me or o.status = 'Discarded' then return refuse(act, 'No such visit of yours.'); end if;
    src := coalesce(src, 'Direct observation');
  elsif e.id is null then return refuse(act, 'No such appraisal.');
  elsif e.employee = me then src := 'Teacher-provided evidence';
  elsif e.appraiser = me then
    if coalesce(src, '') = 'Direct observation' then return refuse(act, 'What you saw in a classroom is recorded on a visit, so the employee can see when and where.'); end if;
  else return refuse(act, 'Evidence is added by the appraiser or by the employee.');
  end if;
  if e.id is not null and e.status = 'Closed' then return refuse(act, 'This appraisal is closed.'); end if;
  if coalesce(src, '') not in ('Direct observation', 'Teacher-provided evidence', 'Student work', 'Assessment data', 'Conference', 'Other documentation') then return refuse(act, 'Say where the evidence comes from.'); end if;
  if length(coalesce(trim(f ->> 'body'), '')) < 10 then return refuse(act, 'Write what was seen, heard or provided.'); end if;
  if nullif(f ->> 'supersedes', '') is not null then
    select * into old from elv_evidence where id = (f ->> 'supersedes')::uuid;
    if not found or old.author <> me or old.superseded or old.observation is distinct from o.id or old.evaluation is distinct from e.id then return refuse(act, 'You replace only your own current entry, in the same place.'); end if;
  end if;
  codes := array(select jsonb_array_elements_text(coalesce(f -> 'codes', '[]')));
  if old.id is not null and not f ? 'codes' then codes := array(select code from elv_evidence_tags where evidence = old.id); end if;
  fw := e.framework;
  if cardinality(codes) > 0 and (fw is null or exists (select 1 from unnest(codes) c where not exists (select 1 from elv_framework_items i where i.framework = fw and i.code = c and i.kind = 'dimension'))) then
    return refuse(act, 'Evidence is filed under dimensions of the framework this appraisal uses.'); end if;
  insert into elv_evidence (employee, evaluation, observation, source, body, noted_at, context, author, document, supersedes)
    values (coalesce(o.employee, e.employee), e.id, o.id, src, trim(f ->> 'body'), coalesce(nullif(f ->> 'noted_at', '')::timestamptz, now()), nullif(trim(f ->> 'context'), ''), me, nullif(f ->> 'document', '')::uuid, old.id) returning id into vid;
  if old.id is not null then update elv_evidence set superseded = true where id = old.id; end if;
  insert into elv_evidence_tags (evidence, code, tagged_by) select vid, c, me from unnest(codes) c on conflict do nothing;
  if o.id is null then perform _elv_log(e.id, 'Evidence added', format('%s added by %s.', src, case when e.employee = me then 'the employee' else 'the appraiser' end), jsonb_build_object('evidence', vid)); end if;
  return a || jsonb_build_object('id', vid);
end $$;

-- File one piece of evidence under a dimension, or take it out from under one. The evidence itself is not copied.
create or replace function elevate_evidence_tag(p_evidence uuid, p_code text, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); v elv_evidence; e elv_evaluations; a jsonb; act text;
begin
  select * into v from elv_evidence where id = p_evidence;
  select * into e from elv_evaluations where id = v.evaluation;
  act := case when v.author = me and e.employee = me then 'elevate.self' else 'elevate.appraise' end;
  a := authorize(act);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if v.id is null or e.id is null or not (v.author = me or e.appraiser = me) then return refuse(act, 'Evidence is filed by its author or by the appraiser.'); end if;
  if v.superseded or e.status in ('Summative shared', 'Acknowledged', 'Closed') then return refuse(act, 'This evidence is no longer being filed.'); end if;
  if not exists (select 1 from elv_framework_items i where i.framework = e.framework and i.code = p_code and i.kind = 'dimension') then return refuse(act, 'That is not a dimension of the framework this appraisal uses.'); end if;
  if coalesce(p_on, true) then insert into elv_evidence_tags (evidence, code, tagged_by) values (p_evidence, p_code, me) on conflict do nothing;
  else
    if exists (select 1 from elv_ratings r where r.evaluation = e.id and r.code = p_code) and (select count(*) from elv_evidence x join elv_evidence_tags t on t.evidence = x.id where x.evaluation = e.id and t.code = p_code and _elv_counts(x)) <= 1 then
      return refuse(act, 'A rating rests on this. Change the rating first.'); end if;
    delete from elv_evidence_tags where evidence = p_evidence and code = p_code;
  end if;
  return a;
end $$;

-- Share a visit with the employee. From here the feedback is theirs to read and answer.
create or replace function elevate_observation_share(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations; f elv_feedback;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from elv_observations where id = p_id;
  if not found or o.observer <> current_person_id() then return refuse('elevate.appraise', 'No such visit of yours.'); end if;
  if o.status <> 'Draft' then return refuse('elevate.appraise', 'Only a draft is shared.'); end if;
  select * into f from elv_feedback where observation = p_id;
  if length(coalesce(trim(f.observed), '')) < 20 and not exists (select 1 from elv_evidence where observation = p_id and not superseded) then
    return refuse('elevate.appraise', 'There is nothing to share yet. Record what was observed.'); end if;
  update elv_observations set status = 'Shared', shared_at = now(), updated_at = now() where id = p_id;
  if o.evaluation is not null then
    update elv_evaluations set status = 'In progress' where id = o.evaluation and status = 'Assigned';
    perform _elv_log(o.evaluation, 'Visit shared', format('%s (%s) shared with the employee.', o.kind, lower(o.purpose)), jsonb_build_object('observation', p_id, 'purpose', o.purpose));
  end if;
  perform _publish('elevate.observation.shared', jsonb_build_object('observation', p_id, 'employee', o.employee, 'purpose', o.purpose, 'kind', o.kind), null);
  return a;
end $$;

create or replace function elevate_observation_discard(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from elv_observations where id = p_id;
  if not found or o.observer <> current_person_id() or o.status <> 'Draft' then return refuse('elevate.appraise', 'Only your own draft is set aside.'); end if;
  if length(coalesce(trim(p_reason), '')) < 5 then return refuse('elevate.appraise', 'Say why the draft is set aside.'); end if;
  update elv_observations set status = 'Discarded', discard_reason = trim(p_reason), updated_at = now() where id = p_id;
  return a;
end $$;

-- Mark one shared coaching visit as appraisal evidence. Only where the district's setting allows it, only by the
-- assigned appraiser, and always with a reason the employee sees.
create or replace function elevate_observation_use(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations; e elv_evaluations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from elv_observations where id = p_id;
  select * into e from elv_evaluations where id = o.evaluation;
  if o.id is null or e.id is null or e.appraiser <> current_person_id() then return refuse('elevate.appraise', 'Only the assigned appraiser decides what is appraisal evidence.'); end if;
  if coalesce(_setting('elevate_formative_in_appraisal') #>> '{}', 'no') <> 'appraiser_marks_each' then
    return refuse('elevate.appraise', 'The district''s setting keeps coaching visits out of appraisal. A coaching visit is not appraisal evidence.'); end if;
  if o.purpose <> 'Formative coaching' or o.status <> 'Shared' or o.in_appraisal then return refuse('elevate.appraise', 'Only a shared coaching visit that is not already appraisal evidence is marked.'); end if;
  if e.status in ('Summative shared', 'Acknowledged', 'Closed') then return refuse('elevate.appraise', 'The summative has been shared.'); end if;
  if length(coalesce(trim(p_reason), '')) < 10 then return refuse('elevate.appraise', 'Say why this visit is appraisal evidence. The employee sees the reason.'); end if;
  update elv_observations set in_appraisal = true, in_appraisal_reason = trim(p_reason), updated_at = now() where id = p_id;
  perform _elv_log(e.id, 'Coaching visit marked as appraisal evidence', trim(p_reason), jsonb_build_object('observation', p_id));
  return a;
end $$;

-- The employee's own words, on a visit or on the appraisal. Kept as written.
create or replace function elevate_respond(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.self'); f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); o elv_observations; e elv_evaluations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(f ->> 'body'), '')) < 2 then return refuse('elevate.self', 'Write your answer.'); end if;
  if nullif(f ->> 'observation', '') is not null then
    select * into o from elv_observations where id = (f ->> 'observation')::uuid;
    if not found or o.employee <> me or o.status <> 'Shared' then return refuse('elevate.self', 'No such visit shared with you.'); end if;
    insert into elv_responses (employee, evaluation, observation, body) values (me, o.evaluation, o.id, trim(f ->> 'body'));
    if o.evaluation is not null then perform _elv_log(o.evaluation, 'Employee answered', 'The employee answered a visit.', jsonb_build_object('observation', o.id)); end if;
  else
    select * into e from elv_evaluations where id = nullif(f ->> 'evaluation', '')::uuid;
    if not found or e.employee <> me then return refuse('elevate.self', 'No such appraisal of yours.'); end if;
    if e.status = 'Closed' then return refuse('elevate.self', 'This appraisal is closed. Ask the Educator Effectiveness office how to add to a closed record.'); end if;
    insert into elv_responses (employee, evaluation, body) values (me, e.id, trim(f ->> 'body'));
    perform _elv_log(e.id, 'Employee answered', 'The employee answered the appraisal.');
  end if;
  return a;
end $$;

-- ------------------------------------------------------------------ goals and conferences
create or replace function elevate_goal_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); g elv_goals; e elv_evaluations; a jsonb; act text; gid uuid := p_id;
begin
  if p_id is not null then select * into g from elv_goals where id = p_id; end if;
  select * into e from elv_evaluations where id = coalesce(g.evaluation, nullif(f ->> 'evaluation', '')::uuid);
  act := case when e.employee = me then 'elevate.self' else 'elevate.appraise' end;
  a := authorize(act);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null or me not in (e.employee, e.appraiser) then return refuse(act, 'Goals are written by the employee and the appraiser.'); end if;
  if e.status in ('Summative shared', 'Acknowledged', 'Closed') then return refuse(act, 'The summative has been shared. Goals for next year belong to the next cycle.'); end if;
  if p_id is null then
    if coalesce(f ->> 'kind', '') not in ('Professional growth', 'Student growth') then return refuse(act, 'A goal is a professional growth goal or a student growth goal. They are not the same thing.'); end if;
    if length(coalesce(trim(f ->> 'statement'), '')) < 10 then return refuse(act, 'Write the goal.'); end if;
    insert into elv_goals (evaluation, kind, statement, measure, set_by) values (e.id, f ->> 'kind', trim(f ->> 'statement'), nullif(trim(f ->> 'measure'), ''), me) returning id into gid;
    perform _elv_log(e.id, 'Goal written', format('A %s goal was written.', lower(f ->> 'kind')), jsonb_build_object('goal', gid));
  elsif f ? 'reflection' or f ? 'status' then
    if f ? 'status' and (e.appraiser <> me or f ->> 'status' not in ('Agreed', 'Met', 'Partly met', 'Not met') or (g.status = 'Draft' and f ->> 'status' <> 'Agreed')) then
      return refuse(act, 'The appraiser agrees a goal first, and later records whether it was met.'); end if;
    update elv_goals set reflection = case when f ? 'reflection' then nullif(trim(f ->> 'reflection'), '') else reflection end, status = coalesce(f ->> 'status', status),
        agreed_by = case when f ->> 'status' = 'Agreed' then me else agreed_by end, agreed_at = case when f ->> 'status' = 'Agreed' then now() else agreed_at end where id = p_id;
    if f ? 'status' then
      update elv_evaluations set status = 'In progress' where id = e.id and status = 'Assigned';
      perform _elv_log(e.id, 'Goal ' || lower(f ->> 'status'), left(g.statement, 120), jsonb_build_object('goal', p_id));
    end if;
  else
    if g.status <> 'Draft' then return refuse(act, 'An agreed goal is not reworded. Write a new goal, or add a reflection.'); end if;
    if length(coalesce(trim(f ->> 'statement'), g.statement)) < 10 then return refuse(act, 'Write the goal.'); end if;
    update elv_goals set statement = coalesce(nullif(trim(f ->> 'statement'), ''), statement), measure = case when f ? 'measure' then nullif(trim(f ->> 'measure'), '') else measure end where id = p_id;
  end if;
  return a || jsonb_build_object('id', gid);
end $$;

create or replace function elevate_conference_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); c elv_conferences; e elv_evaluations; cid uuid := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then select * into c from elv_conferences where id = p_id; end if;
  select * into e from elv_evaluations where id = coalesce(c.evaluation, nullif(f ->> 'evaluation', '')::uuid);
  if e.id is null or e.appraiser <> me then return refuse('elevate.appraise', 'The assigned appraiser records conferences.'); end if;
  if e.status = 'Closed' then return refuse('elevate.appraise', 'This appraisal is closed.'); end if;
  if nullif(f ->> 'held_at', '') is not null and (f ->> 'held_at')::timestamptz > now() + interval '5 minutes' then return refuse('elevate.appraise', 'A conference cannot be recorded as held in the future. Schedule it instead.'); end if;
  if p_id is null then
    if coalesce(f ->> 'kind', '') not in ('Goal setting', 'Pre-conference', 'Post-conference', 'Mid-year', 'End of year', 'Other') then return refuse('elevate.appraise', 'Say which conference it is.'); end if;
    if nullif(f ->> 'scheduled_at', '') is null and nullif(f ->> 'held_at', '') is null then return refuse('elevate.appraise', 'Give when it is scheduled or when it was held.'); end if;
    insert into elv_conferences (evaluation, kind, scheduled_at, held_at, notes, by) values (e.id, f ->> 'kind', nullif(f ->> 'scheduled_at', '')::timestamptz, nullif(f ->> 'held_at', '')::timestamptz, nullif(trim(f ->> 'notes'), ''), me) returning id into cid;
  else
    update elv_conferences set scheduled_at = case when f ? 'scheduled_at' then nullif(f ->> 'scheduled_at', '')::timestamptz else scheduled_at end,
        held_at = case when f ? 'held_at' then nullif(f ->> 'held_at', '')::timestamptz else held_at end, notes = case when f ? 'notes' then nullif(trim(f ->> 'notes'), '') else notes end where id = p_id;
  end if;
  if nullif(f ->> 'held_at', '') is not null then perform _elv_log(e.id, 'Conference held', coalesce(f ->> 'kind', c.kind), jsonb_build_object('conference', cid)); end if;
  return a || jsonb_build_object('id', cid);
end $$;

-- ------------------------------------------------------------------ ratings, the summative, the close
-- One dimension, one level, one written reason, by the assigned appraiser, resting on evidence filed under it.
create or replace function elevate_rate(p_evaluation uuid, p_code text, p_rank int, p_rationale text, p_not_applicable boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); e elv_evaluations; i elv_framework_items; na boolean := coalesce(p_not_applicable, false);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if not found or e.appraiser <> current_person_id() then return refuse('elevate.appraise', 'Only the assigned appraiser rates.'); end if;
  if e.status in ('Summative shared', 'Acknowledged', 'Closed') then return refuse('elevate.appraise', 'The summative has been shared. A rating is not changed afterwards from this screen.'); end if;
  select * into i from elv_framework_items where framework = e.framework and code = p_code and kind = 'dimension';
  if not found then return refuse('elevate.appraise', 'That is not a dimension of the framework this appraisal uses. Only the approved framework''s own criteria are rated.'); end if;
  if length(coalesce(trim(p_rationale), '')) < 20 then return refuse('elevate.appraise', 'Write the reason for the rating, pointing at the evidence.'); end if;
  if na then
    if i.applies_note is null then return refuse('elevate.appraise', 'The framework does not make this dimension optional.'); end if;
  else
    if not exists (select 1 from elv_framework_levels l where l.framework = e.framework and l.rank = p_rank) then return refuse('elevate.appraise', 'That is not a performance level of this framework.'); end if;
    if not exists (select 1 from elv_evidence v join elv_evidence_tags t on t.evidence = v.id where v.evaluation = e.id and t.code = p_code and _elv_counts(v)) then
      return refuse('elevate.appraise', 'No appraisal evidence is filed under this dimension. A rating rests on evidence the employee can see: a shared appraisal visit, a conference, or what the employee provided.'); end if;
  end if;
  insert into elv_ratings (evaluation, code, level_rank, not_applicable, rationale, by) values (p_evaluation, p_code, case when na then null else p_rank end, na, trim(p_rationale), current_person_id())
  on conflict (evaluation, code) do update set level_rank = excluded.level_rank, not_applicable = excluded.not_applicable, rationale = excluded.rationale, by = excluded.by, at = now();
  return a;
end $$;

create or replace function elevate_summative_share(p_evaluation uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); e elv_evaluations; missing text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if not found or e.appraiser <> current_person_id() then return refuse('elevate.appraise', 'Only the assigned appraiser shares the summative.'); end if;
  if e.status not in ('Assigned', 'In progress') then return refuse('elevate.appraise', 'The summative has already been shared.'); end if;
  select string_agg(i.code, ', ' order by i.code) into missing from elv_framework_items i where i.framework = e.framework and i.kind = 'dimension' and not exists (select 1 from elv_ratings r where r.evaluation = e.id and r.code = i.code);
  if missing is not null then return refuse('elevate.appraise', 'Not every dimension is rated yet: ' || missing || '.'); end if;
  update elv_evaluations set status = 'Summative shared', summative_shared_at = now() where id = p_evaluation;
  perform _elv_log(p_evaluation, 'Summative shared', 'The ratings and their reasons were shared with the employee.');
  perform _publish('elevate.summative.shared', jsonb_build_object('evaluation', p_evaluation, 'employee', e.employee), null);
  return a;
end $$;

-- Acknowledging says the employee received it. It does not say they agree.
create or replace function elevate_acknowledge(p_evaluation uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.self'); e elv_evaluations;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if not found or e.employee <> current_person_id() then return refuse('elevate.self', 'No such appraisal of yours.'); end if;
  if e.status <> 'Summative shared' then return refuse('elevate.self', 'There is no shared summative waiting for you.'); end if;
  update elv_evaluations set status = 'Acknowledged', acknowledged_at = now() where id = p_evaluation;
  perform _elv_log(p_evaluation, 'Acknowledged', 'The employee acknowledged receiving the summative. Acknowledging is not agreeing.');
  return a;
end $$;

-- Close: by the appraiser or the office. Without the employee's acknowledgment a reason is required. What is
-- announced to other stacks carries who and which framework version, never a rating.
create or replace function elevate_close(p_evaluation uuid, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare e elv_evaluations; a jsonb; act text; fw elv_frameworks;
begin
  select * into e from elv_evaluations where id = p_evaluation;
  act := case when e.appraiser = current_person_id() then 'elevate.appraise' else 'elevate.office.manage' end;
  a := authorize(act, case when act = 'elevate.office.manage' then 'educator_effectiveness' end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if e.id is null then return refuse(act, 'No such appraisal.'); end if;
  if e.status not in ('Summative shared', 'Acknowledged') then return refuse(act, 'An appraisal is closed after its summative is shared.'); end if;
  if e.status = 'Summative shared' and length(coalesce(trim(p_reason), '')) < 5 then return refuse(act, 'The employee has not acknowledged the summative. Say why it is being closed without that.'); end if;
  select * into fw from elv_frameworks where id = e.framework;
  perform _elv_log(p_evaluation, 'Closed', coalesce('Closed. ' || nullif(trim(p_reason), ''), 'Closed.'), jsonb_build_object('framework', fw.short, 'version', fw.version, 'fingerprint', fw.structure_sha256));
  update elv_evaluations set status = 'Closed', closed_at = now(), closed_by = current_person_id() where id = p_evaluation;
  perform _publish('elevate.evaluation.completed', jsonb_build_object('evaluation', p_evaluation, 'employee', e.employee, 'framework', fw.short, 'version', fw.version), null);
  return a;
end $$;

-- ------------------------------------------------------------------ instructional priorities
create or replace function elevate_priority_save(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); pid uuid := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is null then
    if length(coalesce(trim(f ->> 'name'), '')) < 3 then return refuse('elevate.office.manage', 'Name the priority.'); end if;
    if coalesce(f ->> 'kind', '') not in ('Instructional model', 'Instructional priority', 'Curriculum expectation', 'Campus improvement priority', 'District strategic goal') then return refuse('elevate.office.manage', 'Say what kind of priority it is.'); end if;
    if nullif(f ->> 'campus', '') is not null and not exists (select 1 from org_units where id = f ->> 'campus' and kind = 'campus') then return refuse('elevate.office.manage', 'No such campus.'); end if;
    insert into elv_priorities (name, description, kind, campus, created_by) values (trim(f ->> 'name'), nullif(trim(f ->> 'description'), ''), f ->> 'kind', nullif(f ->> 'campus', ''), current_person_id()) returning id into pid;
  else
    update elv_priorities set name = coalesce(nullif(trim(f ->> 'name'), ''), name), description = case when f ? 'description' then nullif(trim(f ->> 'description'), '') else description end,
        active = coalesce((f ->> 'active')::boolean, active) where id = p_id;
    if not found then return refuse('elevate.office.manage', 'No such priority.'); end if;
  end if;
  return a || jsonb_build_object('id', pid);
end $$;

-- Put a priority beside a dimension, as context. It adds nothing to what is rated.
create or replace function elevate_priority_link(p_priority uuid, p_framework uuid, p_code text, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.office.manage', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from elv_priorities where id = p_priority) or not exists (select 1 from elv_framework_items where framework = p_framework and code = p_code and kind = 'dimension') then
    return refuse('elevate.office.manage', 'Name a priority and a dimension of one of the district''s frameworks.'); end if;
  if coalesce(p_on, true) then insert into elv_priority_links (priority, framework, code) values (p_priority, p_framework, p_code) on conflict do nothing;
  else delete from elv_priority_links where priority = p_priority and framework = p_framework and code = p_code; end if;
  return a;
end $$;

-- ------------------------------------------------------------------ the screens
-- One visit, as its observer or its employee sees it.
create or replace function _elv_observation_json(o elv_observations, p_mine boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', o.id, 'employee', ep.full_name, 'employee_id', o.employee, 'observer', op.full_name, 'purpose', o.purpose, 'kind', o.kind, 'started_at', o.started_at, 'minutes', o.minutes,
      'setting', o.setting, 'status', o.status, 'shared_at', o.shared_at, 'in_appraisal', o.in_appraisal, 'in_appraisal_reason', o.in_appraisal_reason, 'evaluation', o.evaluation, 'sample', o.sample, 'mine', p_mine,
      'feedback', (select to_jsonb(f) - 'observation' - 'org_id' from elv_feedback f where f.observation = o.id),
      'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'source', v.source, 'body', v.body, 'noted_at', v.noted_at, 'context', v.context, 'replaces', v.supersedes is not null,
          'codes', (select coalesce(jsonb_agg(t.code order by t.code), '[]') from elv_evidence_tags t where t.evidence = v.id)) order by v.noted_at, v.created_at), '[]') from elv_evidence v where v.observation = o.id and not v.superseded),
      'responses', (select coalesce(jsonb_agg(jsonb_build_object('body', r.body, 'at', r.at) order by r.at), '[]') from elv_responses r where r.observation = o.id))
    from people ep, people op where ep.id = o.employee and op.id = o.observer
$$;
revoke all on function _elv_observation_json(elv_observations, boolean) from public, anon, authenticated;

create or replace function elevate_observation(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select _elv_observation_json(o, o.observer = current_person_id()) || jsonb_build_object('allowed', true,
      'role', case when o.observer = current_person_id() then 'observer' when o.employee = current_person_id() then 'employee' else 'reader' end,
      'notes', case when o.observer = current_person_id() and o.status = 'Draft' then _elv_feedback_notes(o.id) else '[]'::jsonb end,
      'may_mark', coalesce(_setting('elevate_formative_in_appraisal') #>> '{}', 'no') = 'appraiser_marks_each',
      'target_days', (_setting('elevate_feedback_target_days') #>> '{}')::int,
      'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name, 'domain', d.name) order by d.sort, i.sort, i.code), '[]')
                       from elv_evaluations e join elv_framework_items i on i.framework = e.framework and i.kind = 'dimension' join elv_framework_items d on d.framework = e.framework and d.code = i.parent where e.id = o.evaluation),
      'framework', (select f.short || ', version ' || f.version from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.id = o.evaluation))
    from elv_observations o
   where o.id = p_id and (o.observer = current_person_id() or (o.status = 'Shared' and (o.employee = current_person_id() or _elv_role(o.evaluation) in ('appraiser', 'lead'))))),
    jsonb_build_object('allowed', false, 'reason', 'That visit is not available to you.'))
   where current_person_id() is not null
$$;

-- The visits I recorded, and the visits shared with me.
create or replace function elevate_observations() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'today', _elv_today(), 'target_days', (_setting('elevate_feedback_target_days') #>> '{}')::int,
    'may_visit', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title, 'appraise', x.appraise) order by p.full_name), '[]')
        from (select e.employee id, true appraise from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.appraiser = current_person_id() and e.status in ('Assigned', 'In progress') and c.status = 'Open'
              union select ra.person_id, false from role_assignments ra where assignment_active(ra) and _elv_leads(ra.department_id) and ra.person_id <> current_person_id()
                and not exists (select 1 from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.appraiser = current_person_id() and e.employee = ra.person_id and e.status in ('Assigned', 'In progress') and c.status = 'Open')) x
        join people p on p.id = x.id and p.active),
    'recorded', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'employee', p.full_name, 'purpose', o.purpose, 'kind', o.kind, 'started_at', o.started_at, 'status', o.status, 'shared_at', o.shared_at, 'in_appraisal', o.in_appraisal, 'sample', o.sample,
        'days', _elv_today() - (o.started_at at time zone 'America/Chicago')::date, 'evidence', (select count(*) from elv_evidence v where v.observation = o.id and not v.superseded)) order by (o.status <> 'Draft'), o.started_at desc), '[]')
        from elv_observations o join people p on p.id = o.employee where o.observer = current_person_id() and o.status <> 'Discarded'),
    'shared_with_me', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'observer', p.full_name, 'purpose', o.purpose, 'kind', o.kind, 'started_at', o.started_at, 'shared_at', o.shared_at, 'in_appraisal', o.in_appraisal, 'sample', o.sample,
        'answered', exists (select 1 from elv_responses r where r.observation = o.id)) order by o.started_at desc), '[]')
        from elv_observations o join people p on p.id = o.observer where o.employee = current_person_id() and o.status = 'Shared'))
   where current_person_id() is not null
$$;

-- One appraisal, as the signed-in person may see it. The employee sees shared visits, their own evidence and the
-- evidence a rating may rest on, and sees ratings only once the summative is shared.
create or replace function elevate_evaluation(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with e as (select e.*, _elv_role(e.id) role from elv_evaluations e where e.id = p_id),
       dims as (select i.code, i.name, i.applies_note, i.guiding, i.descriptors, i.sort, d.name domain, d.sort dsort, d.code dcode from e join elv_framework_items i on i.framework = e.framework and i.kind = 'dimension' join elv_framework_items d on d.framework = e.framework and d.code = i.parent),
       ev as (select v.*, _elv_counts(v) counts, o.status ostatus, o.kind okind, o.purpose opurpose from e join elv_evidence v on v.evaluation = e.id and not v.superseded left join elv_observations o on o.id = v.observation
               where e.role in ('appraiser') and (v.observation is null or o.observer = current_person_id() or o.status = 'Shared')
                  or e.role in ('employee', 'lead', 'office') and (v.observation is null or o.status = 'Shared')),
       show_ratings as (select (role = 'appraiser' or status in ('Summative shared', 'Acknowledged', 'Closed')) ok from e)
  select coalesce((select jsonb_build_object('allowed', true, 'role', e.role, 'id', e.id, 'status', e.status, 'sample', e.sample,
      'employee', ep.full_name, 'role_label', e.role_label, 'appraiser', ap.full_name, 'campus', u.name, 'cycle', c.name, 'cycle_ends', c.ends,
      'framework', jsonb_build_object('id', f.id, 'short', f.short, 'name', f.name, 'version', f.version, 'fingerprint', f.structure_sha256, 'levels', _elv_levels(f.id),
          'rubric_url', (select s.url from elv_library l join elv_sources s on s.id = l.source where l.key = f.library_key)),
      'summative_shared_at', e.summative_shared_at, 'acknowledged_at', e.acknowledged_at, 'closed_at', e.closed_at,
      'may_mark', coalesce(_setting('elevate_formative_in_appraisal') #>> '{}', 'no') = 'appraiser_marks_each',
      'steps', jsonb_build_array(
        jsonb_build_object('step', 'Goals written and agreed', 'done', exists (select 1 from elv_goals g where g.evaluation = e.id and g.status <> 'Draft'), 'who', 'Employee and appraiser',
            'detail', format('%s agreed, %s in draft', (select count(*) from elv_goals g where g.evaluation = e.id and g.status <> 'Draft'), (select count(*) from elv_goals g where g.evaluation = e.id and g.status = 'Draft'))),
        jsonb_build_object('step', 'Appraisal visits shared', 'done', exists (select 1 from elv_observations o where o.evaluation = e.id and o.status = 'Shared' and o.in_appraisal), 'who', 'Appraiser',
            'detail', format('%s shared', (select count(*) from elv_observations o where o.evaluation = e.id and o.status = 'Shared' and o.in_appraisal))),
        jsonb_build_object('step', 'Conferences held', 'done', exists (select 1 from elv_conferences k where k.evaluation = e.id and k.held_at is not null), 'who', 'Appraiser and employee',
            'detail', format('%s held, %s scheduled', (select count(*) from elv_conferences k where k.evaluation = e.id and k.held_at is not null), (select count(*) from elv_conferences k where k.evaluation = e.id and k.held_at is null))),
        jsonb_build_object('step', 'Every dimension rated, with its reason', 'done', (select count(*) from elv_ratings r where r.evaluation = e.id) = (select count(*) from dims), 'who', 'Appraiser',
            'detail', case when (select ok from show_ratings) then format('%s of %s', (select count(*) from elv_ratings r where r.evaluation = e.id), (select count(*) from dims)) else 'Shown when the summative is shared' end),
        jsonb_build_object('step', 'Summative shared with the employee', 'done', e.summative_shared_at is not null, 'who', 'Appraiser', 'detail', ''),
        jsonb_build_object('step', 'Acknowledged by the employee', 'done', e.acknowledged_at is not null, 'who', 'Employee', 'detail', 'Acknowledging is not agreeing')),
      'note', 'The steps are the ones this system records. How many visits and which conferences your district requires, and by when, come from the adopted rule and district policy: pause and confirm.',
      'goals', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'kind', g.kind, 'statement', g.statement, 'measure', g.measure, 'status', g.status, 'reflection', g.reflection, 'by', sp.full_name, 'agreed_at', g.agreed_at) order by g.kind, g.created_at), '[]')
                  from elv_goals g left join people sp on sp.id = g.set_by where g.evaluation = e.id),
      'conferences', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'kind', k.kind, 'scheduled_at', k.scheduled_at, 'held_at', k.held_at, 'notes', k.notes) order by coalesce(k.held_at, k.scheduled_at)), '[]') from elv_conferences k where k.evaluation = e.id),
      'visits', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'observer', op.full_name, 'purpose', o.purpose, 'kind', o.kind, 'started_at', o.started_at, 'status', o.status, 'shared_at', o.shared_at, 'in_appraisal', o.in_appraisal,
                    'in_appraisal_reason', o.in_appraisal_reason, 'mine', o.observer = current_person_id()) order by o.started_at desc), '[]')
                  from elv_observations o join people op on op.id = o.observer where o.evaluation = e.id and o.status <> 'Discarded' and (o.status = 'Shared' or o.observer = current_person_id())),
      'domains', (select coalesce(jsonb_agg(jsonb_build_object('name', x.domain, 'code', x.dcode, 'dimensions', x.dimensions) order by x.dsort, x.dcode), '[]') from (
          select d.domain, d.dcode, d.dsort, jsonb_agg(jsonb_build_object('code', d.code, 'name', d.name, 'applies_note', d.applies_note, 'guiding', d.guiding, 'descriptors', d.descriptors,
              'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', ev.id, 'source', ev.source, 'body', ev.body, 'noted_at', ev.noted_at, 'counts', ev.counts, 'visit', ev.observation, 'visit_kind', ev.okind, 'draft', ev.ostatus = 'Draft',
                    'mine', ev.author = current_person_id(), 'also', (select coalesce(jsonb_agg(t2.code order by t2.code), '[]') from elv_evidence_tags t2 where t2.evidence = ev.id and t2.code <> d.code)) order by ev.noted_at), '[]')
                    from ev join elv_evidence_tags t on t.evidence = ev.id and t.code = d.code),
              'priorities', (select coalesce(jsonb_agg(p.name order by p.sort, p.name), '[]') from elv_priority_links pl join elv_priorities p on p.id = pl.priority and p.active where pl.framework = e.framework and pl.code = d.code and (p.campus is null or p.campus = e.campus)),
              'rating', (select jsonb_build_object('rank', r.level_rank, 'level', l.name, 'not_applicable', r.not_applicable, 'rationale', r.rationale, 'at', r.at) from elv_ratings r left join elv_framework_levels l on l.framework = e.framework and l.rank = r.level_rank
                          where r.evaluation = e.id and r.code = d.code and (select ok from show_ratings))) order by d.sort, d.code) dimensions
            from dims d group by d.domain, d.dcode, d.dsort) x),
      'unfiled', (select coalesce(jsonb_agg(jsonb_build_object('id', ev.id, 'source', ev.source, 'body', ev.body, 'noted_at', ev.noted_at, 'counts', ev.counts, 'visit', ev.observation, 'mine', ev.author = current_person_id()) order by ev.noted_at), '[]')
                    from ev where not exists (select 1 from elv_evidence_tags t where t.evidence = ev.id)),
      'responses', (select coalesce(jsonb_agg(jsonb_build_object('body', r.body, 'at', r.at, 'visit', r.observation) order by r.at), '[]') from elv_responses r where r.evaluation = e.id),
      'history', (select coalesce(jsonb_agg(jsonb_build_object('at', h.at, 'kind', h.kind, 'detail', h.detail, 'by', hp.full_name) order by h.at desc, h.id desc), '[]') from elv_events h left join people hp on hp.id = h.by where h.evaluation = e.id))
    from e join people ep on ep.id = e.employee join people ap on ap.id = e.appraiser join elv_cycles c on c.id = e.cycle join elv_frameworks f on f.id = e.framework left join org_units u on u.id = e.campus
   where e.role is not null), jsonb_build_object('allowed', false, 'reason', 'That appraisal is not available to you.'))
   where current_person_id() is not null
$$;

-- The employee's own page: every appraisal of theirs, newest first.
create or replace function elevate_my() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'name', (select full_name from people where id = current_person_id()),
    'appraisals', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'cycle', c.name, 'status', e.status, 'appraiser', ap.full_name, 'framework', f.short, 'version', f.version, 'sample', e.sample,
        'current', e.status <> 'Closed' and c.status = 'Open',
        'waiting_on_me', (e.status = 'Summative shared')::int + (select count(*) from elv_observations o where o.evaluation = e.id and o.status = 'Shared' and not exists (select 1 from elv_responses r where r.observation = o.id) and o.shared_at > now() - interval '14 days')::int
            + (not exists (select 1 from elv_goals g where g.evaluation = e.id))::int) order by c.starts desc), '[]')
       from elv_evaluations e join elv_cycles c on c.id = e.cycle join people ap on ap.id = e.appraiser join elv_frameworks f on f.id = e.framework where e.employee = current_person_id()))
   where current_person_id() is not null
$$;

-- The appraiser's working list: everyone they appraise in an open cycle, what stage each is at, and what is waiting.
create or replace function elevate_command_center() returns jsonb language sql stable security definer set search_path = public as $$
  with mine as (select e.*, c.name cycle_name, c.ends from elv_evaluations e join elv_cycles c on c.id = e.cycle where e.appraiser = current_person_id() and e.status <> 'Closed'),
       t as (select (_setting('elevate_feedback_target_days') #>> '{}')::int days, _elv_today() today),
       rows as (select m.id, p.full_name employee, m.role_label, u.name campus, m.status, m.cycle_name, m.ends, m.sample,
           (select count(*) from elv_goals g where g.evaluation = m.id and g.status = 'Draft') goals_to_agree,
           (select count(*) from elv_goals g where g.evaluation = m.id) goals,
           (select count(*) from elv_observations o where o.evaluation = m.id and o.observer = current_person_id() and o.status = 'Draft') drafts,
           (select count(*) from elv_observations o, t where o.evaluation = m.id and o.observer = current_person_id() and o.status = 'Draft' and t.today - (o.started_at at time zone 'America/Chicago')::date > t.days) late_drafts,
           (select count(*) from elv_observations o where o.evaluation = m.id and o.status = 'Shared' and o.in_appraisal) appraisal_visits,
           (select count(*) from elv_observations o where o.evaluation = m.id and o.status = 'Shared' and not o.in_appraisal) coaching_visits,
           (select max(o.started_at) from elv_observations o where o.evaluation = m.id and o.status <> 'Discarded') last_visit,
           (select count(*) from elv_ratings r where r.evaluation = m.id) rated,
           (select count(*) from elv_framework_items i where i.framework = m.framework and i.kind = 'dimension') dimensions,
           (select min(k.scheduled_at) from elv_conferences k where k.evaluation = m.id and k.held_at is null) next_conference
         from mine m join people p on p.id = m.employee left join org_units u on u.id = m.campus)
  select jsonb_build_object('allowed', true, 'today', (select today from t), 'target_days', (select days from t),
    'counts', jsonb_build_object('people', (select count(*) from rows), 'feedback_waiting', (select coalesce(sum(drafts), 0) from rows), 'feedback_late', (select coalesce(sum(late_drafts), 0) from rows),
        'goals_to_agree', (select coalesce(sum(goals_to_agree), 0) from rows), 'no_goals', (select count(*) from rows where goals = 0), 'no_visit', (select count(*) from rows where last_visit is null),
        'awaiting_acknowledgment', (select count(*) from rows where status = 'Summative shared'), 'ready_to_close', (select count(*) from rows where status = 'Acknowledged')),
    'people', (select coalesce(jsonb_agg(to_jsonb(r) || jsonb_build_object('next', case
          when r.late_drafts > 0 then 'Share feedback: a visit is past the district''s target' when r.status = 'Acknowledged' then 'Close the appraisal' when r.status = 'Summative shared' then 'Waiting for the employee to acknowledge'
          when r.goals = 0 then 'No goals yet: hold the goal-setting conference' when r.goals_to_agree > 0 then 'Agree the goals' when r.drafts > 0 then 'Finish and share a visit'
          when r.last_visit is null then 'No visit yet' when r.rated < r.dimensions then 'Visit, gather evidence, rate' else 'Share the summative' end)
        order by (r.late_drafts = 0), (r.status <> 'Acknowledged'), (r.goals_to_agree = 0), (r.drafts = 0), r.employee), '[]') from rows r),
    'upcoming', (select coalesce(jsonb_agg(jsonb_build_object('evaluation', m.id, 'employee', p.full_name, 'kind', k.kind, 'at', k.scheduled_at) order by k.scheduled_at), '[]')
                   from elv_conferences k join mine m on m.id = k.evaluation join people p on p.id = m.employee where k.held_at is null and k.scheduled_at is not null),
    -- for a campus leader: how the work is spread across the appraisers at the campuses they lead
    'workload', (select coalesce(jsonb_agg(jsonb_build_object('appraiser', x.name, 'people', x.n, 'summative_shared', x.done) order by x.name), '[]')
                   from (select ap.full_name name, count(*) n, count(*) filter (where e.status in ('Summative shared', 'Acknowledged')) done from elv_evaluations e join people ap on ap.id = e.appraiser
                          where e.status <> 'Closed' and _elv_leads(e.campus) group by ap.full_name) x))
   where current_person_id() is not null and (exists (select 1 from elv_evaluations e where e.appraiser = current_person_id()) or exists (select 1 from org_units u where u.kind = 'campus' and _elv_leads(u.id)))
$$;

-- District and campus trends for the people who direct instruction and professional learning. Groups only. It
-- counts where evidence is being gathered and how the process is moving; ratings appear only for groups at or above
-- the district's smallest group. Campuses are listed by name, never ranked.
create or replace function elevate_instruction() returns jsonb language sql stable security definer set search_path = public as $$
  with scope as (select _elv_can('elevate.office.view') office),
       mg as (select greatest(coalesce((_setting('elevate_min_group') #>> '{}')::int, 5), 3) n, (_setting('elevate_feedback_target_days') #>> '{}')::int days),
       ev as (select e.* from elv_evaluations e, scope s join elv_cycles c on c.status = 'Open' where e.cycle = c.id and (s.office or _elv_leads(e.campus))),
       ob as (select o.*, e.campus, e.framework from elv_observations o join ev e on e.id = o.evaluation where o.status = 'Shared'),
       tg as (select t.code, v.employee, e.framework, e.campus from elv_evidence_tags t join elv_evidence v on v.id = t.evidence and not v.superseded join ev e on e.id = v.evaluation
               where v.observation is null or exists (select 1 from elv_observations o where o.id = v.observation and o.status = 'Shared'))
  select jsonb_build_object('allowed', true, 'office', (select office from scope), 'can_manage', _elv_can('elevate.office.manage'), 'min_group', (select n from mg), 'target_days', (select days from mg),
    'says', 'These are trends for groups, for deciding where to put coaching and professional learning. They are not a measure of any one person, and a campus is more than its numbers. Evidence counts show where appraisers have been looking, which is not the same as where teaching is strong or weak.',
    'counts', jsonb_build_object('appraisals', (select count(*) from ev), 'not_started', (select count(*) from ev where status = 'Assigned'), 'summative_shared', (select count(*) from ev where status in ('Summative shared', 'Acknowledged')),
        'visits', (select count(*) from ob), 'coaching_visits', (select count(*) from ob where purpose = 'Formative coaching'),
        'shared_in_target', (select count(*) from ob, mg where (ob.shared_at at time zone 'America/Chicago')::date - (ob.started_at at time zone 'America/Chicago')::date <= mg.days)),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('campus', x.name, 'appraisals', x.n, 'not_started', x.not_started, 'in_progress', x.in_progress, 'summative_shared', x.shared,
          'coaching_visits', (select count(*) from ob where ob.campus is not distinct from x.id and ob.purpose = 'Formative coaching'), 'appraisal_visits', (select count(*) from ob where ob.campus is not distinct from x.id and ob.in_appraisal),
          'shared_in_target', (select count(*) from ob, mg where ob.campus is not distinct from x.id and (ob.shared_at at time zone 'America/Chicago')::date - (ob.started_at at time zone 'America/Chicago')::date <= mg.days),
          'visits', (select count(*) from ob where ob.campus is not distinct from x.id)) order by x.name), '[]')
        from (select e.campus id, coalesce(u.name, 'No campus') name, count(*) n, count(*) filter (where e.status = 'Assigned') not_started, count(*) filter (where e.status = 'In progress') in_progress,
                     count(*) filter (where e.status in ('Summative shared', 'Acknowledged')) shared from ev e left join org_units u on u.id = e.campus group by e.campus, u.name) x),
    'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('framework', f.short || ', version ' || f.version, 'code', i.code, 'name', i.name, 'domain', d.name,
          'evidence', (select count(*) from tg where tg.framework = f.id and tg.code = i.code), 'people', (select count(distinct tg.employee) from tg where tg.framework = f.id and tg.code = i.code),
          'of', (select count(*) from ev where ev.framework = f.id),
          'priorities', (select coalesce(jsonb_agg(p.name order by p.name), '[]') from elv_priority_links pl join elv_priorities p on p.id = pl.priority and p.active where pl.framework = f.id and pl.code = i.code),
          'ratings', (select case when count(*) >= (select n from mg) then jsonb_build_object('n', count(*), 'levels', (select jsonb_agg(jsonb_build_object('level', l.name, 'n', (select count(*) from elv_ratings r2 join ev e2 on e2.id = r2.evaluation
                                where e2.framework = f.id and e2.status in ('Summative shared', 'Acknowledged') and r2.code = i.code and r2.level_rank = l.rank)) order by l.rank desc) from elv_framework_levels l where l.framework = f.id))
                             else jsonb_build_object('hidden', true, 'n', null) end
                        from elv_ratings r join ev e on e.id = r.evaluation where e.framework = f.id and e.status in ('Summative shared', 'Acknowledged') and r.code = i.code and not r.not_applicable))
          order by f.short, f.version, d.sort, i.sort, i.code), '[]')
        from elv_frameworks f join elv_framework_items i on i.framework = f.id and i.kind = 'dimension' join elv_framework_items d on d.framework = f.id and d.code = i.parent
       where exists (select 1 from ev where ev.framework = f.id)),
    'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'kind', p.kind, 'description', p.description, 'campus', u.name, 'active', p.active, 'sample', p.sample,
          'links', (select coalesce(jsonb_agg(jsonb_build_object('framework', pl.framework, 'label', f.short || ' ' || pl.code, 'code', pl.code) order by f.short, pl.code), '[]') from elv_priority_links pl join elv_frameworks f on f.id = pl.framework where pl.priority = p.id),
          'evidence', (select count(*) from tg join elv_priority_links pl on pl.framework = tg.framework and pl.code = tg.code where pl.priority = p.id and (p.campus is null or p.campus = tg.campus))) order by p.sort, p.name), '[]')
        from elv_priorities p left join org_units u on u.id = p.campus where p.active or _elv_can('elevate.office.manage')),
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'label', f.short || ', version ' || f.version, 'dimensions', (select jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.code) from elv_framework_items i where i.framework = f.id and i.kind = 'dimension')) order by f.short), '[]')
        from elv_frameworks f where f.status = 'Active'),
    'campus_list', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus'))
    from scope s
   where current_person_id() is not null and (s.office or exists (select 1 from org_units u where u.kind = 'campus' and _elv_leads(u.id)))
$$;

-- The landing page: what Elevate is to the person who opened it.
create or replace function elevate_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'name', (select full_name from people where id = current_person_id()), 'today', _elv_today(),
    'mine', (select count(*) from elv_evaluations e where e.employee = current_person_id()),
    'mine_open', (select jsonb_build_object('id', e.id, 'status', e.status, 'appraiser', ap.full_name, 'framework', f.short || ', version ' || f.version, 'cycle', c.name)
                    from elv_evaluations e join elv_cycles c on c.id = e.cycle join people ap on ap.id = e.appraiser join elv_frameworks f on f.id = e.framework where e.id = _elv_open_evaluation(current_person_id())),
    'shared_with_me', (select count(*) from elv_observations o where o.employee = current_person_id() and o.status = 'Shared'),
    'appraising', (select count(*) from elv_evaluations e where e.appraiser = current_person_id() and e.status <> 'Closed'),
    'my_drafts', (select count(*) from elv_observations o where o.observer = current_person_id() and o.status = 'Draft'),
    'leads', exists (select 1 from org_units u where u.kind = 'campus' and _elv_leads(u.id)),
    'office', _elv_can('elevate.office.view'),
    'frameworks', (select coalesce(jsonb_agg(jsonb_build_object('label', f.short || ', version ' || f.version, 'kind', f.kind, 'effective_from', f.effective_from) order by f.short, f.version), '[]') from elv_frameworks f where f.status = 'Active'),
    'cycle', (select jsonb_build_object('name', c.name, 'starts', c.starts, 'ends', c.ends) from elv_cycles c where c.status = 'Open' order by c.starts desc limit 1))
   where current_person_id() is not null
$$;

grant execute on function elevate_observation_save(uuid, jsonb), elevate_evidence_add(jsonb), elevate_evidence_tag(uuid, text, boolean), elevate_observation_share(uuid), elevate_observation_discard(uuid, text),
  elevate_observation_use(uuid, text), elevate_respond(jsonb), elevate_goal_save(uuid, jsonb), elevate_conference_save(uuid, jsonb), elevate_rate(uuid, text, int, text, boolean), elevate_summative_share(uuid),
  elevate_acknowledge(uuid), elevate_close(uuid, text), elevate_priority_save(uuid, jsonb), elevate_priority_link(uuid, uuid, text, boolean), elevate_observation(uuid), elevate_observations(), elevate_evaluation(uuid),
  elevate_my(), elevate_command_center(), elevate_instruction(), elevate_overview() to authenticated;
select _hand_functions_to_app();
