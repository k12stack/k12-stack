-- 0833: a district's own short walkthrough form, and a walkthrough that is saved once however often it is sent (rivals audit, December 2026).
-- The form   Educator Effectiveness writes it on screen: questions with a scale, a list, yes or no, or words, and the dimensions each one looks
--            at. An observer fills it in on a visit, on the website or the phone, and the teacher reads it when the visit is shared.
-- Not a rating   An answer is kept beside the visit and is never evidence, a rating or a number: elevate_rate still asks for evidence, and
--            nothing adds, averages or ranks answers for a person. The words an observer writes under a question are evidence of what they saw, filed
--            under that question's dimensions. The office sees how often each answer was given, never whose, once enough teachers were visited.
-- One save   elevate_walk_save takes a whole walkthrough at once with a mark made on the device, and each note has its own, so a phone that had
--            no signal can send it again without making anything twice.
-- Space: three small tables; about 1 KB for a visit with ten answers. No timed job.
-- For counsel: whether a filled-in form on a formal appraisal visit is part of the evaluation record; it is kept as what the appraiser recorded
-- during visits is kept now (0195, 0201).
-- Checks: stacks/elevate/tests/walkthrough_forms.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0833: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table elv_walk_forms (
  id uuid primary key default gen_random_uuid(), name text not null check (length(name) between 3 and 120), purpose text,
  framework_short text,                                             -- whose dimensions the questions name; null for none
  status text not null default 'Draft' check (status in ('Draft', 'In use', 'Put away')), created_by uuid references people(id), created_at timestamptz not null default now()
);
create table elv_walk_questions (
  id uuid primary key default gen_random_uuid(), form uuid not null references elv_walk_forms(id), position int not null default 1, ask text not null check (length(ask) between 3 and 300),
  kind text not null check (kind in ('scale', 'choice', 'yesno', 'words')), answers text[] not null default '{}', codes text[] not null default '{}', required boolean not null default false,
  gone boolean not null default false                               -- taken off the form after someone answered it
);
create table elv_walk_answers (                                     -- the question's own words are kept with the answer, so changing a form changes no visit
  id uuid primary key default gen_random_uuid(), observation uuid not null references elv_observations(id), question uuid not null references elv_walk_questions(id), position int not null default 1,
  ask text not null, answer text, words text, codes text[] not null default '{}', at timestamptz not null default now()
);
select _org_table('elv_walk_forms'), _org_table('elv_walk_questions'), _org_table('elv_walk_answers');
select _legal_hold_guard_on('elv_walk_forms'), _legal_hold_guard_on('elv_walk_questions'), _legal_hold_guard_on('elv_walk_answers');
create unique index elv_walk_answers_one on elv_walk_answers (org_id, observation, question);
create index elv_walk_questions_form on elv_walk_questions (org_id, form, position);
create index elv_walk_answers_question on elv_walk_answers (org_id, question);
revoke all on elv_walk_forms, elv_walk_questions, elv_walk_answers from anon, authenticated;
alter table elv_observations add column walk_form uuid references elv_walk_forms(id), add column client_ref text;
alter table elv_evidence add column client_ref text;
create unique index elv_observations_client on elv_observations (org_id, observer, client_ref) where client_ref is not null;
create unique index elv_evidence_client on elv_evidence (org_id, observation, client_ref) where client_ref is not null;

insert into elv_retention_map (record, table_name, series_number, what, note, sort) values
  ('walk_answer', 'elv_walk_answers', 'SD3575-05c', 'A walkthrough form''s answers on a visit that is part of an appraisal', 'As a file on the same visit (0201). For counsel to confirm.', 15),
  ('walk_answer_coaching', 'elv_walk_answers', null, 'A walkthrough form''s answers on a coaching visit', 'As its visit: no series describes it, so the default rules for an unscheduled record apply (as for visit_file_coaching).', 16);
do $do$ begin
  perform pg_temp.swap('_elv_classify(uuid)', $x$  for r in select id, created_at from elv_goals where evaluation = e.id loop$x$, $x$  for r in select w.id, w.at from elv_walk_answers w join elv_observations o on o.id = w.observation where o.evaluation = e.id and o.in_appraisal and o.status = 'Shared' loop
    perform _elv_classify_one('elv_walk_answers', r.id, 'SD3575-05c', jsonb_build_object('created', r.at::date)); n := n + 1;
  end loop;
  for r in select id, created_at from elv_goals where evaluation = e.id loop$x$);
  -- a note sent twice is one note
  perform pg_temp.swap('elevate_evidence_add(jsonb)', $x$  if e.id is not null and e.status = 'Closed' then$x$, $x$  if o.id is not null and nullif(f ->> 'mark', '') is not null then
    select id into vid from elv_evidence where observation = o.id and client_ref = left(f ->> 'mark', 100);
    if vid is not null then return a || jsonb_build_object('id', vid, 'already', true); end if;
  end if;
  if e.id is not null and e.status = 'Closed' then$x$);
  perform pg_temp.swap('elevate_evidence_add(jsonb)', $x$document, supersedes, learned_on)$x$, $x$document, supersedes, client_ref, learned_on)$x$);
  perform pg_temp.swap('elevate_evidence_add(jsonb)', $x$nullif(f ->> 'document', '')::uuid, old.id, case$x$, $x$nullif(f ->> 'document', '')::uuid, old.id, case when o.id is not null then left(nullif(f ->> 'mark', ''), 100) end, case$x$);
  perform pg_temp.swap('elevate_evidence_add(jsonb)', $x$coalesce(nullif(f ->> 'noted_at', '')::timestamptz, now())$x$, $x$least(coalesce(nullif(f ->> 'noted_at', '')::timestamptz, now()), now())$x$);
end $do$;

-- ---------------------------------------------------------------- reading a form
create function _elv_walk_questions(p_form uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'ask', q.ask, 'kind', q.kind, 'answers', case when q.kind = 'yesno' then '["Yes", "No"]'::jsonb else to_jsonb(q.answers) end, 'codes', to_jsonb(q.codes), 'required', q.required) order by q.position, q.ask), '[]')
    from elv_walk_questions q where q.form = p_form and not q.gone $$;
create function _elv_walk_forms_now() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'purpose', f.purpose, 'framework_short', f.framework_short, 'questions', _elv_walk_questions(f.id)) order by f.name), '[]') from elv_walk_forms f where f.status = 'In use' $$;
-- The form on one visit. A draft shows the form's questions with what is filled in; a shared visit shows what was answered, as it was asked.
create function _elv_visit_form(o elv_observations) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', f.id, 'name', f.name, 'purpose', f.purpose, 'questions', case when o.status = 'Draft'
      then (select coalesce(jsonb_agg(q || jsonb_strip_nulls(jsonb_build_object('answer', w.answer, 'words', w.words)) order by n), '[]') from jsonb_array_elements(_elv_walk_questions(f.id)) with ordinality z(q, n)
              left join elv_walk_answers w on w.observation = o.id and w.question = (q ->> 'id')::uuid)
      else (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', w.question, 'ask', w.ask, 'answer', w.answer, 'words', w.words, 'codes', to_jsonb(w.codes))) order by w.position, w.ask), '[]') from elv_walk_answers w where w.observation = o.id) end)
    from elv_walk_forms f where f.id = o.walk_form $$;
do $do$ begin
  perform pg_temp.swap('_elv_observation_json(elv_observations,boolean)', $x$'files', _elv_visit_files_json(o.id),$x$, $x$'files', _elv_visit_files_json(o.id), 'form', _elv_visit_form(o),$x$);
  perform pg_temp.swap('elevate_observation(uuid)', $x$      'may_mark',$x$, $x$      'forms', case when o.observer = current_person_id() and o.status = 'Draft' then _elv_walk_forms_now() end,
      'may_mark',$x$);
  perform pg_temp.swap('elevate_observation_share(uuid)', $x$  select * into f from elv_feedback where observation = p_id;$x$, $x$  select * into f from elv_feedback where observation = p_id;
  if o.walk_form is not null and exists (select 1 from elv_walk_questions q left join elv_walk_answers w on w.observation = o.id and w.question = q.id where q.form = o.walk_form and q.required and not q.gone and w.answer is null and w.words is null) then
    return refuse('elevate.appraise', format('Answer this on the form first: %s', (select string_agg(q.ask, '; ' order by q.position) from elv_walk_questions q left join elv_walk_answers w on w.observation = o.id and w.question = q.id
      where q.form = o.walk_form and q.required and not q.gone and w.answer is null and w.words is null))); end if;$x$);
  -- a filled-in form is something to share
  perform pg_temp.swap('elevate_observation_share(uuid)', $x$and not exists (select 1 from elv_evidence where observation = p_id and not superseded) then$x$,
    $x$and not exists (select 1 from elv_evidence where observation = p_id and not superseded) and not exists (select 1 from elv_walk_answers where observation = p_id) then$x$);
end $do$;

-- What a phone keeps so a walkthrough can be written without a signal: who, the dimensions of each one's framework, and the forms in use.
create function elevate_walk_kit() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb := elevate_observations(); who jsonb;
begin
  if v is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  select coalesce(jsonb_agg(p || jsonb_build_object('framework', e.framework) order by n), '[]') into who
    from jsonb_array_elements(v -> 'may_visit') with ordinality z(p, n) left join elv_evaluations e on e.id = _elv_open_evaluation((p ->> 'id')::uuid);
  return jsonb_build_object('allowed', true, 'offline', true, 'people', who, 'forms', _elv_walk_forms_now(),
    'frameworks', (select coalesce(jsonb_object_agg(f.id, jsonb_build_object('short', f.short, 'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by d.sort, i.sort, i.code), '[]')
        from elv_framework_items i join elv_framework_items d on d.framework = i.framework and d.code = i.parent where i.framework = f.id and i.kind = 'dimension'))), '{}')
      from elv_frameworks f where f.id in (select (x ->> 'framework')::uuid from jsonb_array_elements(who) x)));
end $$;

-- ---------------------------------------------------------------- one walkthrough, saved at once
-- p_fields: observation (a draft of theirs) or employee, purpose, kind and started_at; minutes, setting, feedback; form and answers
-- [{question, answer, words}]; notes [{mark, body, source, codes, noted_at}]. What can't be kept is said in problems, and the rest is kept.
create function elevate_walk_save(p_client text, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); o elv_observations; r jsonb; x jsonb; q elv_walk_questions; problems jsonb := '[]'; form_ elv_walk_forms; fw uuid; codes_ jsonb;
        w elv_walk_answers; said text; told text; mark_ text; old uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(p_client, '') !~ '^[0-9A-Za-z-]{8,64}$' then return jsonb_build_object('allowed', false, 'reason', 'This walkthrough has no mark of its own. Start it again.'); end if;
  if nullif(f ->> 'observation', '') is not null then select * into o from elv_observations where id = (f ->> 'observation')::uuid and observer = me;
    if o.id is null then return refuse('elevate.appraise', 'No such visit of yours.'); end if;
  else
    select * into o from elv_observations where observer = me and client_ref = p_client;
    if o.id is null then
      r := elevate_observation_save(null, f - array['observation', 'form', 'answers', 'notes', 'feedback']);
      if not (r ->> 'allowed')::boolean then return r; end if;
      update elv_observations set client_ref = p_client where id = (r ->> 'id')::uuid returning * into o;
    end if;
  end if;
  if o.status = 'Discarded' then return refuse('elevate.appraise', 'That visit was set aside.'); end if;
  fw := coalesce((select framework from elv_evaluations where id = o.evaluation), o.framework);
  for x in select * from jsonb_array_elements(case when jsonb_typeof(f -> 'notes') = 'array' then f -> 'notes' else '[]' end) limit 60 loop
    -- a dimension of another framework is left off, not the note
    select coalesce(jsonb_agg(c), '[]') into codes_ from jsonb_array_elements_text(case when jsonb_typeof(x -> 'codes') = 'array' then x -> 'codes' else '[]' end) c where exists (select 1 from elv_framework_items i where i.framework = fw and i.code = c and i.kind = 'dimension');
    r := elevate_evidence_add(jsonb_build_object('observation', o.id, 'source', coalesce(x ->> 'source', 'Direct observation'), 'body', x ->> 'body', 'codes', codes_, 'noted_at', x ->> 'noted_at', 'mark', coalesce(x ->> 'mark', md5(x::text))));
    if not (r ->> 'allowed')::boolean then problems := problems || jsonb_build_array(format('"%s": %s', left(coalesce(x ->> 'body', ''), 60), r ->> 'reason')); end if;
  end loop;
  if o.status = 'Draft' then
    if f ? 'form' and nullif(f ->> 'form', '')::uuid is distinct from o.walk_form then
      if exists (select 1 from elv_walk_answers where observation = o.id) then problems := problems || '["This visit already has answers on another form."]';
      else
        select * into form_ from elv_walk_forms where id = nullif(f ->> 'form', '')::uuid and status <> 'Draft';
        if nullif(f ->> 'form', '') is not null and form_.id is null then problems := problems || '["That form isn''t in use any more."]';
        else update elv_observations set walk_form = form_.id, updated_at = now() where id = o.id returning * into o; end if;
      end if;
    end if;
    for x in select * from jsonb_array_elements(case when jsonb_typeof(f -> 'answers') = 'array' then f -> 'answers' else '[]' end) limit 60 loop
      select * into q from elv_walk_questions where id = nullif(x ->> 'question', '')::uuid and form = o.walk_form;
      continue when q.id is null;
      said := nullif(trim(x ->> 'answer'), ''); told := left(nullif(trim(x ->> 'words'), ''), 2000);
      if q.kind = 'words' then said := null; elsif said is not null and not said = any (case when q.kind = 'yesno' then '{Yes,No}'::text[] else q.answers end) then problems := problems || jsonb_build_array(format('%s: choose one of the answers.', q.ask)); said := null; end if;
      select * into w from elv_walk_answers where observation = o.id and question = q.id;
      if said is null and told is null then delete from elv_walk_answers where id = w.id;
      else insert into elv_walk_answers (observation, question, position, ask, answer, words, codes) values (o.id, q.id, q.position, q.ask, said, told, q.codes)
        on conflict (org_id, observation, question) do update set position = excluded.position, ask = excluded.ask, answer = excluded.answer, words = excluded.words, codes = excluded.codes, at = now(); end if;
      -- The words are what was seen: evidence, filed under the question's dimensions. Changing them replaces the entry, as any correction does.
      if told is distinct from w.words then
        select id into old from elv_evidence where observation = o.id and not superseded and client_ref like 'q-' || q.id || '-%';
        if length(coalesce(told, '')) >= 10 then
          mark_ := 'q-' || q.id || '-' || left(md5(told || now()::text), 12);
          select coalesce(jsonb_agg(c), '[]') into codes_ from unnest(q.codes) c where exists (select 1 from elv_framework_items i where i.framework = fw and i.code = c and i.kind = 'dimension');
          r := elevate_evidence_add(jsonb_build_object('observation', o.id, 'source', 'Direct observation', 'body', told, 'codes', codes_, 'context', left(q.ask, 300), 'mark', mark_, 'supersedes', old));
          if not (r ->> 'allowed')::boolean then problems := problems || jsonb_build_array(format('%s: %s', q.ask, r ->> 'reason')); end if;
        elsif old is not null then update elv_evidence set superseded = true where id = old; end if;
      end if;
    end loop;
    if f ? 'feedback' or f ? 'minutes' or f ? 'setting' then
      r := elevate_observation_save(o.id, jsonb_strip_nulls(jsonb_build_object('feedback', f -> 'feedback', 'minutes', f -> 'minutes', 'setting', f -> 'setting')));
      if not (r ->> 'allowed')::boolean then problems := problems || jsonb_build_array(r ->> 'reason'); end if;
    end if;
  elsif jsonb_array_length(coalesce(nullif(f -> 'answers', 'null'), '[]')) > 0 or f ? 'feedback' then problems := problems || '["This visit was shared, so its form and feedback stay as they are."]';
  end if;
  return a || jsonb_build_object('id', o.id, 'status', o.status, 'problems', problems);
end $$;

-- ---------------------------------------------------------------- writing a form
create function _elv_walk_gate() returns jsonb language sql security definer set search_path = public as $$ select authorize('elevate.framework.draft', 'educator_effectiveness') $$;
create function elevate_walk_form_save(p_id uuid, p_name text, p_purpose text default null, p_framework text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _elv_walk_gate(); id_ uuid := p_id;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_name), '')) not between 3 and 120 then return jsonb_build_object('allowed', false, 'reason', 'Name the form.'); end if;
  if nullif(p_framework, '') is not null and not exists (select 1 from elv_frameworks where short = p_framework and status = 'Active') then return jsonb_build_object('allowed', false, 'reason', 'Choose a framework your district has approved.'); end if;
  if p_id is null then insert into elv_walk_forms (name, purpose, framework_short, created_by) values (trim(p_name), nullif(trim(p_purpose), ''), nullif(p_framework, ''), current_person_id()) returning id into id_;
  else
    if exists (select 1 from elv_walk_forms where id = p_id and framework_short is distinct from nullif(p_framework, '')) then update elv_walk_questions set codes = '{}' where form = p_id; end if;
    update elv_walk_forms set name = trim(p_name), purpose = nullif(trim(p_purpose), ''), framework_short = nullif(p_framework, '') where id = p_id;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That form is no longer here.'); end if;
  end if;
  perform write_audit('elevate.walk.form', 'Allowed', format('%s "%s"', case when p_id is null then 'new form' else 'changed form' end, trim(p_name)));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function elevate_walk_question_save(p_id uuid, p_form uuid, p_ask text, p_kind text, p_answers text[] default '{}', p_code1 text default null, p_code2 text default null, p_required boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := _elv_walk_gate(); fm elv_walk_forms; ans text[]; cs text[] := array_remove(array[nullif(p_code1, ''), nullif(nullif(p_code2, ''), p_code1)], null);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into fm from elv_walk_forms where id = p_form for update;
  if fm.id is null then return jsonb_build_object('allowed', false, 'reason', 'That form is no longer here.'); end if;
  if length(coalesce(trim(p_ask), '')) not between 3 and 300 then return jsonb_build_object('allowed', false, 'reason', 'Write the question.'); end if;
  if coalesce(p_kind, '') not in ('scale', 'choice', 'yesno', 'words') then return jsonb_build_object('allowed', false, 'reason', 'Choose how it is answered.'); end if;
  select coalesce(array_agg(left(trim(x), 60) order by n), '{}') into ans from unnest(p_answers) with ordinality z(x, n) where nullif(trim(x), '') is not null;
  if p_kind in ('scale', 'choice') and (cardinality(ans) not between 2 and 8 or cardinality(ans) <> (select count(distinct lower(x)) from unnest(ans) x)) then return jsonb_build_object('allowed', false, 'reason', 'Write 2 to 8 different answers, with a comma between them.'); end if;
  if p_kind in ('yesno', 'words') then ans := '{}'; end if;
  if cardinality(cs) > 0 and exists (select 1 from unnest(cs) c where not exists (select 1 from elv_frameworks w join elv_framework_items i on i.framework = w.id and i.kind = 'dimension' where w.short = fm.framework_short and w.status = 'Active' and i.code = c)) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose dimensions of the framework this form is for.'); end if;
  if p_id is null then
    if (select count(*) from elv_walk_questions where form = p_form and not gone) >= 25 then return jsonb_build_object('allowed', false, 'reason', 'A short form has 25 questions at most.'); end if;
    insert into elv_walk_questions (form, position, ask, kind, answers, codes, required) values (p_form, coalesce((select max(position) + 1 from elv_walk_questions where form = p_form), 1), trim(p_ask), p_kind, ans, cs, coalesce(p_required, false));
  else
    update elv_walk_questions set ask = trim(p_ask), kind = p_kind, answers = ans, codes = cs, required = coalesce(p_required, false) where id = p_id and form = p_form and not gone;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That question is no longer on the form.'); end if;
  end if;
  perform write_audit('elevate.walk.question', 'Allowed', format('"%s" on "%s"', left(trim(p_ask), 80), fm.name));
  return jsonb_build_object('allowed', true);
end $$;
create function elevate_walk_question_move(p_id uuid, p_up boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _elv_walk_gate(); q elv_walk_questions; z elv_walk_questions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from elv_walk_questions where id = p_id and not gone;
  if q.id is null then return jsonb_build_object('allowed', false, 'reason', 'That question is no longer on the form.'); end if;
  if p_up then select * into z from elv_walk_questions where form = q.form and not gone and position < q.position order by position desc limit 1;
  else select * into z from elv_walk_questions where form = q.form and not gone and position > q.position order by position limit 1; end if;
  if z.id is not null then update elv_walk_questions set position = case id when q.id then z.position else q.position end where id in (q.id, z.id); end if;
  return jsonb_build_object('allowed', true);
end $$;
create function elevate_walk_question_remove(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _elv_walk_gate(); q elv_walk_questions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into q from elv_walk_questions where id = p_id and not gone;
  if q.id is null then return jsonb_build_object('allowed', false, 'reason', 'That question is no longer on the form.'); end if;
  if exists (select 1 from elv_walk_answers where question = p_id) then update elv_walk_questions set gone = true where id = p_id; else delete from elv_walk_questions where id = p_id; end if;
  perform write_audit('elevate.walk.question', 'Allowed', format('took off "%s"', left(q.ask, 80)));
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('elevate.framework.draft', sqlerrm, p_id::text);
end $$;
create function elevate_walk_form_status(p_id uuid, p_status text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := _elv_walk_gate(); fm elv_walk_forms;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into fm from elv_walk_forms where id = p_id for update;
  if fm.id is null then return jsonb_build_object('allowed', false, 'reason', 'That form is no longer here.'); end if;
  if coalesce(p_status, '') not in ('In use', 'Put away') then return jsonb_build_object('allowed', false, 'reason', 'A form is in use or put away.'); end if;
  if p_status = 'In use' and not exists (select 1 from elv_walk_questions where form = p_id and not gone) then return jsonb_build_object('allowed', false, 'reason', 'Add a question first.'); end if;
  update elv_walk_forms set status = p_status where id = p_id;
  perform write_audit('elevate.walk.form', 'Allowed', format('"%s" %s', fm.name, lower(p_status)));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- the screen: the forms, or one form (ref: its id). Drawn by the website and the phone alike.
create function elevate_walk_forms_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ref uuid; fm elv_walk_forms; may boolean := _elv_can('elevate.framework.draft'); fws jsonb; dims jsonb; formf jsonb; qf jsonb; rows_ jsonb; seen jsonb; teachers int; least_ int := _elv_min_group(); n int;
begin
  if not (may or elevate_roles() ?| array['office', 'instruction'] or _app_menu_may('elevate', 'Walkthrough forms')) then return null; end if;
  if p_args ->> 'ref' ~ '^[0-9a-f-]{36}$' then ref := (p_args ->> 'ref')::uuid; select * into fm from elv_walk_forms where id = ref; if fm.id is null then return null; end if; elsif p_args ->> 'ref' is not null then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', short, 'label', short) order by short), '[]') into fws from (select distinct short from elv_frameworks where status = 'Active') x;
  formf := jsonb_build_array(_gc_f('p_name', 'Name of the form', 'text', true, fm.name), _gc_f('p_purpose', 'What it is for', 'long', false, fm.purpose),
    _gc_f('p_framework', 'Framework its questions look at', 'choice', false, fm.framework_short, jsonb_build_object('options', fws, 'none', 'None', 'help', 'Changing it clears the dimensions on the questions.')));
  if ref is null then
    select jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', f.name, 'detail', concat_ws(' · ', f.framework_short, _n_words(k.n, 'question', 'questions')), 'value', case when v.n > 0 then _n_words(v.n, 'visit', 'visits') end,
        'status', f.status, 'tone', case f.status when 'In use' then 'ok' when 'Draft' then 'warn' end, 'open', jsonb_build_object('screen', 'Walkthrough forms', 'ref', f.id))) order by f.status = 'Put away', f.name) into rows_
      from elv_walk_forms f cross join lateral (select count(*)::int n from elv_walk_questions where form = f.id and not gone) k cross join lateral (select count(*)::int n from elv_observations where walk_form = f.id and status <> 'Discarded') v;
    return _gc_strip(jsonb_build_object('title', 'Walkthrough forms', 'intro', 'Short forms your district writes for a walkthrough: what to look for, in your own words. An answer is never a rating and never counts toward one.', 'private', true,
      'actions', case when may then jsonb_build_array(_gc_a('new', 'Write a form', 'elevate_walk_form_save', '{"p_id": null}', formf, '{"done": "Saved as a draft. Open it to add questions.", "style": "primary"}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Forms', rows_, 'No form yet. Write one, add a few questions, then start using it.'))));
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', i.code, 'label', i.code || ' ' || i.name) order by d.sort, i.sort, i.code), '[]') into dims from elv_frameworks w join elv_framework_items i on i.framework = w.id and i.kind = 'dimension' join elv_framework_items d on d.framework = w.id and d.code = i.parent
    where w.id = (select id from elv_frameworks where short = fm.framework_short and status = 'Active' order by effective_from desc nulls last, version desc limit 1);
  qf := jsonb_build_array(_gc_f('p_ask', 'Question or look-for', 'text', true), _gc_f('p_kind', 'How it is answered', 'choice', true, 'scale', '{"options": [{"value": "scale", "label": "A scale, low to high"}, {"value": "choice", "label": "One of a list"}, {"value": "yesno", "label": "Yes or no"}, {"value": "words", "label": "In words"}]}'),
    _gc_f('p_answers', 'The answers, with commas', 'text', false, 'Not yet, Some, Most, All', '{"as": "list", "blank": "omit", "help": "For a scale or a list. Leave it as it is for yes or no, or words."}'))
    || case when jsonb_array_length(dims) > 0 then jsonb_build_array(_gc_f('p_code1', 'Dimension it looks at', 'choice', false, null, jsonb_build_object('options', dims, 'none', 'None')), _gc_f('p_code2', 'Another dimension', 'choice', false, null, jsonb_build_object('options', dims, 'none', 'None'))) else '[]'::jsonb end
    || jsonb_build_array(_gc_f('p_required', 'Must be answered before the visit is shared', 'yesno', true, 'No', '{"as": "bool"}'));
  select count(*) into n from elv_walk_questions where form = ref and not gone;
  select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.ask, 'detail', concat_ws(' · ', case q.kind when 'scale' then 'Scale: ' || array_to_string(q.answers, ', ') when 'choice' then 'List: ' || array_to_string(q.answers, ', ') when 'yesno' then 'Yes or no' else 'In words' end,
        nullif(array_to_string(q.codes, ', '), ''), case when q.required then 'must be answered' end),
      'actions', case when may then jsonb_build_array(_gc_a('edit', 'Change', 'elevate_walk_question_save', jsonb_build_object('p_id', q.id, 'p_form', ref),
          (select jsonb_agg(case x ->> 'name' when 'p_ask' then x || jsonb_build_object('value', q.ask) when 'p_kind' then x || jsonb_build_object('value', q.kind) when 'p_answers' then x || jsonb_build_object('value', array_to_string(q.answers, ', '))
              when 'p_code1' then jsonb_strip_nulls(x || jsonb_build_object('value', q.codes[1])) when 'p_code2' then jsonb_strip_nulls(x || jsonb_build_object('value', q.codes[2])) else x || jsonb_build_object('value', case when q.required then 'Yes' else 'No' end) end order by o) from jsonb_array_elements(qf) with ordinality z(x, o)), '{"done": "Saved."}'),
        _gc_a('up', 'Move up', 'elevate_walk_question_move', jsonb_build_object('p_id', q.id, 'p_up', true), '[]', case when q.o = 1 then '{"disabled": "It is first."}' else '{"done": "Moved."}' end::jsonb),
        _gc_a('off', 'Take it off', 'elevate_walk_question_remove', jsonb_build_object('p_id', q.id), '[]', '{"confirm": "Take this question off the form? Answers already given stay on their visits.", "done": "Taken off.", "style": "destructive"}')) end)) order by q.o) into rows_
    from (select *, row_number() over (order by position, ask) o from elv_walk_questions where form = ref and not gone) q;
  -- How often each answer was given on shared visits, once enough teachers were visited. Never whose, and never a score.
  select count(distinct o.employee) into teachers from elv_observations o where o.walk_form = ref and o.status = 'Shared' and o.started_at > now() - interval '1 year';
  if teachers >= least_ then
    select jsonb_agg(_gc_row(jsonb_build_object('id', 's' || q.id, 'title', q.ask, 'detail', (select string_agg(x.answer || ' ' || x.n, ' · ' order by array_position(case when q.kind = 'yesno' then '{Yes,No}'::text[] else q.answers end, x.answer) nulls last, x.answer)
        from (select w.answer, count(*) n from elv_walk_answers w join elv_observations o on o.id = w.observation where w.question = q.id and w.answer is not null and o.status = 'Shared' and o.started_at > now() - interval '1 year' group by w.answer) x))) order by q.position) into seen
      from elv_walk_questions q where q.form = ref and not q.gone and q.kind <> 'words';
  end if;
  return _gc_strip(jsonb_build_object('title', fm.name, 'intro', concat_ws(' ', fm.purpose, 'An answer is never a rating and never counts toward one. The words an observer writes are kept as evidence of what they saw.'), 'private', true,
    'back', jsonb_build_object('screen', 'Walkthrough forms', 'label', 'All walkthrough forms'),
    'tiles', jsonb_build_array(_gc_tile('Status', fm.status, case fm.status when 'In use' then 'ok' when 'Draft' then 'warn' end), _gc_tile('Questions', _sc_int(n)), _gc_tile('Framework', coalesce(fm.framework_short, 'None'))),
    'actions', case when may then jsonb_build_array(case when fm.status = 'In use' then _gc_a('stop', 'Stop using it', 'elevate_walk_form_status', jsonb_build_object('p_id', ref, 'p_status', 'Put away'), '[]', '{"confirm": "Stop using this form? Visits that have it keep it.", "done": "Put away."}')
        else _gc_a('use', 'Start using it', 'elevate_walk_form_status', jsonb_build_object('p_id', ref, 'p_status', 'In use'), '[]', '{"done": "In use. Observers can choose it on a visit.", "style": "primary"}') end,
        _gc_a('add', 'Add a question', 'elevate_walk_question_save', jsonb_build_object('p_id', null, 'p_form', ref), qf, '{"done": "Added."}'), _gc_a('name', 'Name and framework', 'elevate_walk_form_save', jsonb_build_object('p_id', ref), formf, '{"done": "Saved."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Questions', rows_, 'No questions yet. Add the first one.'), case when teachers >= least_ then _gc_sec('What observers saw this year', seen, 'Nothing answered yet.', '{"footer": "Shared visits in the last 12 months, for the whole district. No teacher or campus is named, and nothing is averaged."}')
        else _gc_sec('What observers saw this year', null, format('Shown once at least %s teachers have been visited with this form.', least_)) end)));
end $$;
select _register_provider('screen', 'elevate.walk_forms', 'elevate', 'elevate_walk_forms_screen(jsonb)', 'elevate/Walkthrough forms');
insert into app_menu_screens (stack, screen, needs) values
  ('elevate', 'Walkthrough forms', array['role:office', 'role:instruction']::text[]);
select _register_app_screen('elevate', 'Walkthrough forms', 'Elevate', 'Walkthrough forms', 'checklist', '_el_app_may(text,text)', 115);

revoke all on function _elv_walk_questions(uuid), _elv_walk_forms_now(), _elv_visit_form(elv_observations), _elv_walk_gate(), elevate_walk_forms_screen(jsonb), elevate_walk_kit(), elevate_walk_save(text, jsonb), elevate_walk_form_save(uuid, text, text, text),
  elevate_walk_question_save(uuid, uuid, text, text, text[], text, text, boolean), elevate_walk_question_move(uuid, boolean), elevate_walk_question_remove(uuid), elevate_walk_form_status(uuid, text) from public, anon, authenticated;
grant execute on function elevate_walk_kit(), elevate_walk_save(text, jsonb), elevate_walk_form_save(uuid, text, text, text), elevate_walk_question_save(uuid, uuid, text, text, text[], text, text, boolean), elevate_walk_question_move(uuid, boolean),
  elevate_walk_question_remove(uuid), elevate_walk_form_status(uuid, text) to authenticated;
select _hand_functions_to_app();
