-- 0194 Elevate Stack, phase 8: notices, the printable report, the service center summary, and release under the
-- statute (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md, "Phase 8").
--
--   * Notices say that something is waiting and where; they never carry what an appraisal says. A visit or summative
--     shared, a second appraisal asked for, and once a week a short digest of the steps due.
--   * The report is the summative as it stands: the framework version and its fingerprint, each rating with its reason,
--     student performance or campus growth, goals, the employee's answers and every changed rating. It carries a
--     fingerprint of its own, so a printed copy can be checked against the record.
--   * An evaluation is confidential and not subject to the Public Information Act (Educ. Code 21.355(a)). It is released
--     only to a school where the person applied, at that school's request (c), or to TEA for an investigation (d), by the
--     Director of Educator Effectiveness, and each release is logged and shown to the employee.
--   * The summary of campus-level results for the service center (19 TAC 150.1008(b)) is prepared as counts of ratings
--     by level for each campus. The manner the commissioner prescribes was not read: a person checks it before it goes.

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

insert into authority_rules (action, role_min, level_min, note, org_id)
select 'elevate.records.release', 'Director', null, 'The Director of Educator Effectiveness releases an evaluation as Educ. Code 21.355(c) and (d) allow', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'elevate.records.release');
update authority_rules set department = 'educator_effectiveness' where action = 'elevate.records.release' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'educator_effectiveness');

-- ------------------------------------------------------------------ notices
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('elevate.visit_shared', 'elevate', 'Elevate: a visit was shared with you', false, '{inapp,email}', 'Feedback from a visit is ready',
   '{observer} shared feedback from a {kind} on {date}. Open it to read it and, if you want, answer in your own words.', '#/elevate/visits?o={observation}'),
  ('elevate.summative_shared', 'elevate', 'Elevate: your summative was shared', true, '{inapp,email}', 'Your summative appraisal is ready',
   'Your appraiser shared your summative appraisal{again}. Open it to read each rating and its reason. You may answer in writing or ask for a second appraisal within the window shown.', '#/elevate/my-appraisal?e={evaluation}'),
  ('elevate.second_requested', 'elevate', 'Elevate: a second appraisal was asked for', false, '{inapp,email}', 'A second appraisal was asked for',
   'An employee asked for a second appraisal of the {scope}. Assign a different appraiser on Calendar.', '#/elevate/calendar'),
  ('elevate.digest', 'elevate', 'Elevate: steps due this week', false, '{inapp,email}', '{count} appraisal steps are due or past due',
   'In the appraisals you are part of, {count} steps are due within a week or past due. Open the calendar to see each one and the rule behind it.', '#/elevate/calendar')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.module = 'elevate' on conflict do nothing;

-- Elevate listens to its own events to tell the people they concern. The handler reads only the event.
create or replace function elevate_on_shared(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; o elv_observations;
begin
  select * into e from events where id = p_event;
  if e.name = 'elevate.observation.shared' then
    select * into o from elv_observations where id = (e.payload ->> 'observation')::uuid;
    perform notify(o.employee, 'elevate.visit_shared', jsonb_build_object('observer', (select full_name from people where id = o.observer), 'kind', lower(o.kind),
      'date', to_char(o.started_at, 'FMMonth FMDD'), 'observation', o.id), p_event);
  elsif e.name = 'elevate.summative.shared' then
    perform notify((e.payload ->> 'employee')::uuid, 'elevate.summative_shared', jsonb_build_object('evaluation', e.payload ->> 'evaluation',
      'again', case when (e.payload ->> 'again')::boolean then ' again, with a changed rating' else '' end), p_event);
  elsif e.name = 'elevate.second_appraisal.requested' then
    perform notify(ra.person_id, 'elevate.second_requested', jsonb_build_object('scope', lower(e.payload ->> 'scope')), p_event)
       from role_assignments ra where ra.department_id = 'educator_effectiveness' and ra.role in ('Director', 'Assistant Director', 'Manager') and assignment_active(ra);
  end if;
end $$;
revoke all on function elevate_on_shared(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('elevate', 'elevate.observation.shared', 'Tell the employee a visit was shared with them', 'elevate_on_shared'),
  ('elevate', 'elevate.summative.shared', 'Tell the employee their summative was shared', 'elevate_on_shared'),
  ('elevate', 'elevate.second_appraisal.requested', 'Tell the office a second appraisal was asked for', 'elevate_on_shared')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- Once a week: each person with steps due within a week or past due hears how many, once.
create table elv_digests (person uuid not null references people(id), week date not null, items int not null, sent_at timestamptz not null default now(), primary key (person, week));
select _org_table('elv_digests');
revoke select on elv_digests from authenticated;
create or replace function _elv_digest() returns int language plpgsql security definer set search_path = public as $$
declare x record; wk date := date_trunc('week', _elv_today())::date; n int := 0;
begin
  for x in
    select who, count(*) items from (
      select case when i ->> 'who' = 'Employee' then e.employee else e.appraiser end who
        from elv_evaluations e join elv_cycles c on c.id = e.cycle and c.status = 'Open', jsonb_array_elements(_elv_deadlines(e.id) -> 'items') i
       where e.status <> 'Closed' and i ->> 'status' in ('Due soon', 'Overdue', 'Open') and (i ->> 'due')::date <= _elv_today() + 7
         and not (coalesce((i ->> 'window')::boolean, false) and i ->> 'status' <> 'Open')) q
     where who is not null group by who loop
    if not exists (select 1 from elv_digests where person = x.who and week = wk) then
      perform notify(x.who, 'elevate.digest', jsonb_build_object('count', x.items));
      insert into elv_digests (person, week, items) values (x.who, wk, x.items);
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;
create or replace function elevate_digest_all() returns int language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- A visitor's sandbox sends no notices.
  for o in select s.org_id from org_stacks s join organizations g on g.id = s.org_id where s.stack_id = 'elevate' and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o.org_id::text, true);
    n := n + _elv_digest();
  end loop;
  return n;
end $$;
revoke all on function _elv_digest(), elevate_digest_all() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'elevate-digest';
    perform cron.schedule('elevate-digest', '15 13 * * 1', 'select elevate_digest_all()');   -- 7:15 am Central (8:15 in summer), Mondays
  end if;
end $$;

-- ------------------------------------------------------------------ the report
create or replace function _elv_report(p_evaluation uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare body jsonb;
begin
  select jsonb_build_object('employee', ep.full_name, 'role', e.role_label, 'campus', u.name, 'appraiser', ap.full_name, 'cycle', c.name, 'scope', e.scope,
      'framework', jsonb_build_object('short', f.short, 'name', f.name, 'version', f.version, 'fingerprint', f.structure_sha256),
      'summative_shared_at', e.summative_shared_at, 'acknowledged_at', e.acknowledged_at, 'closed_at', e.closed_at,
      'ratings', (select coalesce(jsonb_agg(jsonb_build_object('domain', d.name, 'code', i.code, 'name', i.name, 'level', l.name, 'not_applicable', r.not_applicable, 'rationale', r.rationale)
                   order by d.sort, i.sort, i.code), '[]')
                  from elv_framework_items i join elv_framework_items d on d.framework = i.framework and d.code = i.parent left join elv_ratings r on r.evaluation = e.id and r.code = i.code
                  left join elv_framework_levels l on l.framework = e.framework and l.rank = r.level_rank where i.framework = e.framework and i.kind = 'dimension'),
      'growth', (select jsonb_build_object('code', r.code, 'level', l.name, 'expectation', (select t.expectation from elv_sp_terms t where t.rank = r.level_rank and r.code = 'SP'), 'rationale', r.rationale)
                  from elv_ratings r left join elv_framework_levels l on l.framework = e.framework and l.rank = r.level_rank where r.evaluation = e.id and r.code in ('SP', 'CG')),
      'results', (select coalesce(jsonb_agg(jsonb_build_object('measure', m.name, 'students', g.students, 'met', g.met, 'period', g.period) order by g.entered_at), '[]')
                  from elv_growth_results g join elv_growth_measures m on m.id = g.measure where g.evaluation = e.id and not g.superseded),
      'goals', (select coalesce(jsonb_agg(jsonb_build_object('kind', g.kind, 'statement', g.statement, 'status', g.status, 'level', l.name, 'rationale', gr.rationale) order by g.kind, g.created_at), '[]')
                  from elv_goals g left join elv_goal_ratings gr on gr.goal = g.id left join elv_framework_levels l on l.framework = e.framework and l.rank = gr.level_rank where g.evaluation = e.id and g.status <> 'Draft'),
      'changed', (select coalesce(jsonb_agg(jsonb_build_object('code', h.code, 'level', l.name, 'replaced_at', h.replaced_at, 'basis', h.basis) order by h.replaced_at), '[]')
                  from elv_rating_history h left join elv_framework_levels l on l.framework = e.framework and l.rank = h.level_rank where h.evaluation = e.id),
      'responses', (select coalesce(jsonb_agg(jsonb_build_object('body', r.body, 'at', r.at) order by r.at), '[]') from elv_responses r where r.evaluation = e.id and r.observation is null))
    into body
    from elv_evaluations e join people ep on ep.id = e.employee join people ap on ap.id = e.appraiser join elv_cycles c on c.id = e.cycle join elv_frameworks f on f.id = e.framework
    left join org_units u on u.id = e.campus where e.id = p_evaluation;
  return body || jsonb_build_object('fingerprint', encode(sha256(convert_to(body::text, 'UTF8')), 'hex'),
    'confidential', 'Confidential. A document evaluating the performance of a teacher or administrator is not subject to disclosure under the Public Information Act (Educ. Code 21.355(a)).');
end $$;
revoke all on function _elv_report(uuid) from public, anon, authenticated;

create or replace function elevate_report(p_evaluation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select case when _elv_role(e.id) is null then jsonb_build_object('allowed', false, 'reason', 'That appraisal is not available to you.')
              when e.summative_shared_at is null then jsonb_build_object('allowed', false, 'reason', 'The report is ready when the summative is shared.')
              else jsonb_build_object('allowed', true) || _elv_report(e.id) end
    from elv_evaluations e where e.id = p_evaluation and current_person_id() is not null
$$;

-- ------------------------------------------------------------------ release under the statute
create table elv_releases (
  id uuid primary key default gen_random_uuid(), evaluation uuid not null references elv_evaluations(id),
  basis text not null check (basis in ('A school where the person applied (Educ. Code 21.355(c))', 'Texas Education Agency investigation (Educ. Code 21.355(d))')),
  to_name text not null check (length(trim(to_name)) >= 3), requested_on date not null, request_note text not null check (length(trim(request_note)) >= 10),
  request_document uuid references documents(id), report_sha256 text not null, released_by uuid not null references people(id), released_at timestamptz not null default now()
);
select _org_table('elv_releases');
select _legal_hold_guard_on('elv_releases');
create index on elv_releases (evaluation);
revoke select on elv_releases from authenticated;
create trigger elv_releases_once before update or delete on elv_releases for each row execute function _elv_history_only_grows();

create or replace function elevate_release(p_evaluation uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.records.release', 'educator_effectiveness'); f jsonb := coalesce(p_fields, '{}'); e elv_evaluations; rep jsonb; b text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from elv_evaluations where id = p_evaluation;
  if e.id is null or e.summative_shared_at is null then return refuse('elevate.records.release', 'Only a summative that has been shared is released.'); end if;
  b := case f ->> 'basis' when 'hiring' then 'A school where the person applied (Educ. Code 21.355(c))' when 'agency' then 'Texas Education Agency investigation (Educ. Code 21.355(d))' end;
  if b is null then return refuse('elevate.records.release', 'An evaluation is confidential (Educ. Code 21.355(a)). It is released only to a school where the person applied, at its request, or to TEA for an investigation.'); end if;
  if length(coalesce(trim(f ->> 'to_name'), '')) < 3 then return refuse('elevate.records.release', 'Name who asked for it.'); end if;
  if nullif(f ->> 'requested_on', '') is null or (f ->> 'requested_on')::date > _elv_today() then return refuse('elevate.records.release', 'Give the day the request was made.'); end if;
  if length(coalesce(trim(f ->> 'request_note'), '')) < 10 then return refuse('elevate.records.release', 'Say what was asked and how it reached the district.'); end if;
  if nullif(f ->> 'request_document', '') is not null and not exists (select 1 from documents where id = (f ->> 'request_document')::uuid) then return refuse('elevate.records.release', 'No such document.'); end if;
  rep := _elv_report(p_evaluation);
  insert into elv_releases (evaluation, basis, to_name, requested_on, request_note, request_document, report_sha256, released_by)
    values (p_evaluation, b, trim(f ->> 'to_name'), (f ->> 'requested_on')::date, trim(f ->> 'request_note'), nullif(f ->> 'request_document', '')::uuid, rep ->> 'fingerprint', current_person_id());
  perform _elv_log(p_evaluation, 'Released', format('Released to %s. %s.', trim(f ->> 'to_name'), b), jsonb_build_object('fingerprint', rep ->> 'fingerprint'));
  perform write_audit('elevate.records.release', 'Allowed', format('%s: %s', b, trim(f ->> 'to_name')));
  return a || jsonb_build_object('report', rep);
end $$;

-- ------------------------------------------------------------------ the service center summary (150.1008(b))
create or replace function elevate_esc_summary(p_cycle uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with ap as (select e.* from elv_evaluations e where e.cycle = p_cycle and e.summative_shared_at is not null and e.scope = 'Full'),
       r as (select coalesce(u.name, 'No campus recorded') campus, f.kind, l.name level, l.rank, count(*) n
               from ap join elv_ratings x on x.evaluation = ap.id join elv_frameworks f on f.id = ap.framework join elv_framework_levels l on l.framework = ap.framework and l.rank = x.level_rank
               left join org_units u on u.id = ap.campus
              where exists (select 1 from elv_framework_items i where i.framework = ap.framework and i.code = x.code and i.kind = 'dimension')
              group by 1, 2, 3, 4)
  select jsonb_build_object('allowed', true, 'cycle', (select name from elv_cycles where id = p_cycle), 'rule', _elv_rule('tx.apr.esc_summary'),
    'says', 'A draft for a person to check: for each campus, how many dimension ratings were given at each level in summatives shared this cycle. The manner the commissioner prescribes was not read. Pause and confirm the format before it is submitted.',
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('campus', c.campus, 'kind', c.kind, 'appraisals', (select count(*) from ap join elv_frameworks f on f.id = ap.framework left join org_units u on u.id = ap.campus where coalesce(u.name, 'No campus recorded') = c.campus and f.kind = c.kind),
        'levels', (select jsonb_agg(jsonb_build_object('level', r.level, 'ratings', r.n) order by r.rank desc) from r where r.campus = c.campus and r.kind = c.kind)) order by c.campus, c.kind), '[]')
        from (select distinct campus, kind from r) c))
   where _elv_can('elevate.office.view') and exists (select 1 from role_assignments ra where ra.person_id = current_person_id() and ra.department_id = 'educator_effectiveness' and assignment_active(ra))
$$;

-- The appraisal screen shows every release to the employee and the office.
select pg_temp._elv_patch('elevate_evaluation(uuid)'::regprocedure,
  $x$'rulebook', _elv_rulebook(e.framework),$x$,
  $x$'rulebook', _elv_rulebook(e.framework), 'can_release', _elv_can('elevate.records.release') and e.summative_shared_at is not null,
      'releases', (select coalesce(jsonb_agg(jsonb_build_object('basis', r.basis, 'to_name', r.to_name, 'requested_on', r.requested_on, 'released_at', r.released_at, 'fingerprint', r.report_sha256) order by r.released_at), '[]')
          from elv_releases r where r.evaluation = e.id),$x$);

grant execute on function elevate_report(uuid), elevate_release(uuid, jsonb), elevate_esc_summary(uuid) to authenticated;
select _hand_functions_to_app();
