-- 0198 Elevate Stack, phase 12: how appraisal records are kept (docs/work-orders/2026-12-09-elevate.md; design in
-- docs/design/elevate.md, "Phase 12"; decision P8). Source: TSLAC Schedule SD, item SD3575-05, Performance Appraisal
-- Records, as verified in docs/knowledge-base/texas-records-management (retention_series, 0068).
--
--   * Each kind of Elevate record is mapped to the SD3575-05 subseries that describes it, and classified through Core's
--     record classifications (0070) when its appraisal closes, or its growth plan closes. The map is code, written
--     only by migrations.
--   * No destruction date is computed here. 05a is PERMANENT; 05b is compound ("US + 2 years or date of separation
--     + 2 years, whichever sooner"); 05c runs from "the date the teacher signs for receipt of the form"; 05d is AV;
--     05f follows the appraisal record. Only 05e has a plain period (4 years), and it too is left to the disposition
--     engine, which needs a person's approval for any destruction (0071). A district may keep longer, never shorter
--     (Loc. Gov't Code §203.042).
--   * A coaching visit that was never part of an appraisal is not one of these records, and no series on a TSLAC
--     schedule was found for it. The default rules for an unscheduled record apply (Loc. Gov't Code §202.001(a)(3);
--     Gov't Code §441.169(3), VERIFIED in the records knowledge base): it is kept, it is destroyed only after the
--     district notifies TSLAC at least 10 days before, and Core's disposition check refuses any record not classified
--     to a series (0071) until an authorized person classifies it. Not legal advice; no attorney has reviewed this reading.
--   * Legal holds already block deletion of every Elevate table that holds district records.

create table elv_retention_map (
  record text primary key, table_name text not null, series_number text, what text not null, note text, sort int not null
);
insert into elv_retention_map (record, table_name, series_number, what, note, sort) values
  ('appraisal', 'elv_evaluations', 'SD3575-05a', 'The appraisal record: ratings, reasons, student performance or campus growth, the summative, the employee''s acknowledgment', 'Includes documentation the teacher submitted.', 1),
  ('evidence_teacher', 'elv_evidence', 'SD3575-05a', 'Evidence the employee provided to their appraisal', 'Part of the appraisal record ("including documentation submitted by the teacher").', 2),
  ('growth_result', 'elv_growth_results', 'SD3575-05a', 'Student growth results on an appraisal', 'Counts only; part of the appraisal record.', 3),
  ('visit_formal', 'elv_observations', 'SD3575-05b', 'A formal appraisal visit and its feedback (the observation or evaluation form)', 'Compound period: no date is computed.', 4),
  ('evidence_appraiser', 'elv_evidence', 'SD3575-05c', 'What an appraiser recorded during visits and other documentation used for the ratings', 'Runs from the date the teacher signs for receipt of the form: no date is computed.', 5),
  ('self_assessment', 'elv_self_assessments', 'SD3575-05d', 'The employee''s assessment of their goals and outcomes', 'AV: the district sets how long; no date is computed.', 6),
  ('goal', 'elv_goals', 'SD3575-05e', 'Goal-setting and professional development goals', '4 years.', 7),
  ('plan', 'elv_plans', 'SD3575-05e', 'A professional growth plan', '4 years.', 8),
  ('plan_item', 'elv_plan_items', 'SD3575-05e', 'A line in a professional growth plan', '4 years.', 9),
  ('response', 'elv_responses', 'SD3575-05f', 'The employee''s written response or rebuttal', 'For the same period as the appraisal record.', 10),
  ('second_appraisal', 'elv_second_appraisals', 'SD3575-05f', 'A request for a second appraisal and its result', 'For the same period as the appraisal record.', 11),
  ('visit_coaching', 'elv_observations', null, 'A coaching visit that was never part of an appraisal',
   'No TSLAC series describes it, so the default rules for an unscheduled record apply: kept; destroyed only after 10 days'' notice to TSLAC and an authorized person''s approval (Loc. Gov''t Code §202.001(a)(3); Gov''t Code §441.169(3)).', 12);
alter table elv_retention_map enable row level security;
create policy elv_retention_map_read on elv_retention_map for select to authenticated using (true);
revoke all on elv_retention_map from public, anon;
revoke insert, update, delete, truncate on elv_retention_map from k12_app, authenticated;
grant select on elv_retention_map to authenticated, k12_app;

-- Classify by the map. Each record is written once per series; trigger dates are the record's own.
create or replace function _elv_classify_one(p_table text, p_id uuid, p_series text, p_triggers jsonb) returns void language sql security definer set search_path = public as $$
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, classified_by)
  select p_table, p_id::text, p_series, coalesce(p_triggers, '{}'), 'default_map', current_person_id()
   where exists (select 1 from retention_series where series_number = p_series and record_type = 'series')
  on conflict (org_id, table_name, record_id, series_number) do update set trigger_dates = record_classifications.trigger_dates || excluded.trigger_dates
$$;
create or replace function _elv_classify(p_evaluation uuid) returns int language plpgsql security definer set search_path = public as $$
declare e elv_evaluations; n int := 0; r record;
begin
  select * into e from elv_evaluations where id = p_evaluation;
  if e.id is null then return 0; end if;
  perform _elv_classify_one('elv_evaluations', e.id, 'SD3575-05a', jsonb_build_object('created', e.created_at::date, 'closed', e.closed_at::date)); n := n + 1;
  for r in select v.id, v.created_at, (v.author = e.employee) teacher from elv_evidence v where v.evaluation = e.id loop
    perform _elv_classify_one('elv_evidence', r.id, case when r.teacher then 'SD3575-05a' else 'SD3575-05c' end, jsonb_build_object('created', r.created_at::date)); n := n + 1;
  end loop;
  for r in select id, entered_at from elv_growth_results where evaluation = e.id loop perform _elv_classify_one('elv_growth_results', r.id, 'SD3575-05a', jsonb_build_object('created', r.entered_at::date)); n := n + 1; end loop;
  for r in select id, created_at, shared_at from elv_observations where evaluation = e.id and in_appraisal and status = 'Shared' loop
    perform _elv_classify_one('elv_observations', r.id, 'SD3575-05b', jsonb_build_object('created', r.created_at::date, 'shared', r.shared_at::date)); n := n + 1;
  end loop;
  -- self-assessments and responses carry a bigint id
  insert into record_classifications (table_name, record_id, series_number, trigger_dates, source, classified_by)
  select 'elv_self_assessments', x.id::text, 'SD3575-05d', jsonb_build_object('created', x.at::date), 'default_map', current_person_id() from elv_self_assessments x where x.evaluation = e.id
  union all
  select 'elv_responses', x.id::text, 'SD3575-05f', jsonb_build_object('created', x.at::date), 'default_map', current_person_id() from elv_responses x where x.evaluation = e.id
  on conflict (org_id, table_name, record_id, series_number) do nothing;
  for r in select id, created_at from elv_goals where evaluation = e.id loop perform _elv_classify_one('elv_goals', r.id, 'SD3575-05e', jsonb_build_object('created', r.created_at::date)); n := n + 1; end loop;
  for r in select id, requested_at from elv_second_appraisals where evaluation = e.id loop perform _elv_classify_one('elv_second_appraisals', r.id, 'SD3575-05f', jsonb_build_object('created', r.requested_at::date)); n := n + 1; end loop;
  return n;
end $$;
create or replace function _elv_classify_plan(p_plan uuid) returns int language plpgsql security definer set search_path = public as $$
declare p elv_plans; n int := 0; r record;
begin
  select * into p from elv_plans where id = p_plan;
  if p.id is null then return 0; end if;
  perform _elv_classify_one('elv_plans', p.id, 'SD3575-05e', jsonb_build_object('created', p.opened_at::date, 'closed', p.closed_at::date)); n := 1;
  for r in select id, created_at from elv_plan_items where plan = p.id loop perform _elv_classify_one('elv_plan_items', r.id, 'SD3575-05e', jsonb_build_object('created', r.created_at::date)); n := n + 1; end loop;
  return n;
end $$;
revoke all on function _elv_classify_one(text, uuid, text, jsonb), _elv_classify(uuid), _elv_classify_plan(uuid) from public, anon, authenticated;

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;
-- Classify when an appraisal closes, and when a growth plan closes.
select pg_temp._elv_patch('elevate_close(uuid, text)'::regprocedure,
  $x$  update elv_evaluations set status = 'Closed', closed_at = now(), closed_by = current_person_id() where id = p_evaluation;$x$,
  $x$  update elv_evaluations set status = 'Closed', closed_at = now(), closed_by = current_person_id() where id = p_evaluation;
  perform _elv_classify(p_evaluation);$x$);
do $$
declare d text := pg_get_functiondef('elevate_plan_close(uuid, text)'::regprocedure);
begin
  if position('return a' in d) = 0 then raise exception 'elevate_plan_close: no return found'; end if;
  -- after the plan is closed, classify it: the closed plan is the one most recently closed for this employee
  d := regexp_replace(d, '\n(\s*)return a( \|\| [^;]*)?;\s*\nend', E'\n\\1perform _elv_classify_plan((select id from elv_plans where employee = p_employee and status = ''Closed'' order by closed_at desc limit 1));\n\\1return a\\2;\nend');
  if position('_elv_classify_plan' in d) = 0 then raise exception 'elevate_plan_close was not patched'; end if;
  execute d;
end $$;

-- Appraisals and plans already closed are classified once, district by district.
do $$
declare o uuid; x uuid;
begin
  for o in select id from organizations loop
    perform set_config('k12.org', o::text, true);
    for x in select id from elv_evaluations where org_id = o and status = 'Closed' loop perform _elv_classify(x); end loop;
    for x in select id from elv_plans where org_id = o and status = 'Closed' loop perform _elv_classify_plan(x); end loop;
  end loop;
  perform set_config('k12.org', '', true);
end $$;

-- What the office reads: how each kind of record is kept, from the verified series.
create or replace function elevate_retention() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'says', 'How Elevate''s records are kept, from TSLAC Schedule SD, item SD3575-05. No destruction date is computed here: most of these periods are permanent, compound or set by administrative value, and any destruction needs a person''s approval in Core. A district may keep records longer, never shorter (Loc. Gov''t Code §203.042). Not legal advice; no attorney has reviewed these readings.',
    'unscheduled', 'A record no TSLAC series describes follows the default rules for an unscheduled record: it is kept, and it may be destroyed only after the district notifies TSLAC at least 10 days before (Loc. Gov''t Code §202.001(a)(3); Gov''t Code §441.169(3)) and an authorized person approves. Core''s disposition check refuses any record not classified to a series.',
    'records', (select coalesce(jsonb_agg(jsonb_build_object('record', m.record, 'what', m.what, 'series', coalesce(m.series_number, 'Unscheduled'), 'title', coalesce(s.title, 'Unscheduled record'),
        'description', coalesce(s.data ->> 'record_description', 'No series on a TSLAC schedule describes it.'),
        'period', coalesce(s.retention_period, 'Default rules for an unscheduled record: kept until 10 days'' notice to TSLAC and an authorized person''s approval.'),
        'trigger', s.retention_trigger, 'verification', coalesce(s.verification_status, 'VERIFIED'), 'note', m.note,
        'classified', case when m.series_number is null then null else (select count(*) from record_classifications c where c.table_name = m.table_name and c.series_number = m.series_number) end) order by m.sort), '[]')
        from elv_retention_map m left join retention_series s on s.series_number = m.series_number))
   where _elv_can('elevate.office.view')
$$;

grant execute on function elevate_retention() to authenticated;
select _hand_functions_to_app();
