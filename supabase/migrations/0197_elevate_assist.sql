-- 0197 Elevate Stack, phase 11: drafting help for the person making a visit (docs/work-orders/2026-12-09-elevate.md;
-- design in docs/design/elevate.md, "Phase 11"; decision D11).
--
--   * Help is offered only to the observer, only on their own draft, and only as a suggestion: which dimensions a piece
--     of evidence may speak to, notes split into separate pieces of evidence, or a first draft of the feedback fields.
--     The observer accepts or declines each one. Nothing is rated, shared or filed until a person does it.
--   * Keyword rules in the database make every suggestion when no model is connected or when policy says no. A model is
--     used only when the district's setting allows visit notes to go to one and Core's ai_check approves the vendor,
--     the model, the use ("drafting") and the data (personnel records; anything about a student only to a
--     district-hosted model). The service runs as the signed-in person and holds no key (supabase/functions/elevate-assist).
--   * A suggestion says who made it: "rules", or the named model.

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'elevate_ai_visits', '"never"'::jsonb,
  'A district choice. Visit notes are personnel records. "never": suggestions are made by keyword rules only. "policy": notes may go to a model the district''s AI policy approves (Core, Legal and compliance: ai.approved_vendors, ai.approved_use_cases, ai.prohibited_data).',
  'Elevate', 'May visit notes go to an approved AI model for drafting help (never, or policy)', 'text', 'department:educator_effectiveness' from organizations o
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'elevate_ai_visits');

create table elv_suggestions (
  id uuid primary key default gen_random_uuid(), observation uuid not null references elv_observations(id),
  kind text not null check (kind in ('Dimensions', 'Organize notes', 'Feedback draft')),
  made_by text not null check (made_by in ('rules', 'model')), vendor text, model text,
  content jsonb not null, status text not null default 'Pending' check (status in ('Pending', 'Accepted', 'Declined')),
  asked_by uuid not null references people(id), decided_by uuid references people(id), decided_at timestamptz, created_at timestamptz not null default now(),
  check ((made_by = 'model') = (model is not null))
);
select _org_table('elv_suggestions');
select _legal_hold_guard_on('elv_suggestions');
create index on elv_suggestions (observation, status);
revoke select on elv_suggestions from authenticated;

-- The observer's own draft, or why not.
create or replace function _elv_my_draft(p_observation uuid) returns elv_observations language sql stable security definer set search_path = public as $$
  select * from elv_observations where id = p_observation and observer = current_person_id() and status = 'Draft'
$$;
-- Words of a dimension worth matching: its name and guiding question, less short words.
create or replace function _elv_words(p_text text) returns text[] language sql immutable set search_path = public as $$
  select coalesce(array_agg(distinct w), '{}') from regexp_split_to_table(lower(coalesce(p_text, '')), '[^a-z]+') w
   where length(w) >= 5 and w not in ('which', 'their', 'there', 'about', 'these', 'those', 'where', 'while', 'other', 'every', 'within', 'student', 'students', 'teacher', 'teachers')
$$;
-- Dimensions whose words a piece of text shares, best first, at most p_n.
create or replace function _elv_match(p_framework uuid, p_text text, p_n int default 2) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('code', code, 'name', name, 'because', words) order by hits desc, code), '[]') from (
    select i.code, i.name, cardinality(m) hits, to_jsonb(m) words
      from elv_framework_items i, lateral (select array(select unnest(_elv_words(i.name || ' ' || coalesce(i.guiding, ''))) intersect select unnest(_elv_words(p_text))) m) x
     where i.framework = p_framework and i.kind = 'dimension' and cardinality(m) > 0 order by cardinality(m) desc, i.code limit p_n) q
$$;
revoke all on function _elv_my_draft(uuid), _elv_words(text), _elv_match(uuid, text, int) from public, anon, authenticated;

-- Suggestions by rules. p_note says why rules stood in, when a model was asked for and could not be used.
create or replace function elevate_suggest(p_observation uuid, p_kind text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations := _elv_my_draft(p_observation); fb elv_feedback; v record; made int := 0; c jsonb; s text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is null then return refuse('elevate.appraise', 'Help is offered on your own visit while it is a draft.'); end if;
  if o.framework is null then return refuse('elevate.appraise', 'This visit has no framework to file under.'); end if;
  select * into fb from elv_feedback where observation = o.id;
  if p_kind = 'Dimensions' then
    for v in select * from elv_evidence x where x.observation = o.id and not x.superseded and not exists (select 1 from elv_evidence_tags t where t.evidence = x.id)
              and not exists (select 1 from elv_suggestions g where g.observation = o.id and g.kind = 'Dimensions' and g.status = 'Pending' and g.content ->> 'evidence' = x.id::text) loop
      c := _elv_match(o.framework, v.body);
      if jsonb_array_length(c) > 0 then
        insert into elv_suggestions (observation, kind, made_by, content, asked_by) values (o.id, 'Dimensions', 'rules', jsonb_build_object('evidence', v.id, 'body', v.body, 'codes', c, 'note', p_note), current_person_id());
        made := made + 1;
      end if;
    end loop;
  elsif p_kind = 'Organize notes' then
    if length(coalesce(trim(fb.observed), '')) < 20 then return refuse('elevate.appraise', 'Write what was observed first.'); end if;
    c := (select coalesce(jsonb_agg(jsonb_build_object('body', trim(x), 'codes', _elv_match(o.framework, x, 2))), '[]') from regexp_split_to_table(fb.observed, '(?<=[.!?])\s+|\n+') x where length(trim(x)) >= 10);
    insert into elv_suggestions (observation, kind, made_by, content, asked_by) values (o.id, 'Organize notes', 'rules', jsonb_build_object('pieces', c, 'note', p_note), current_person_id());
    made := 1;
  elsif p_kind = 'Feedback draft' then
    if not exists (select 1 from elv_evidence x where x.observation = o.id and not x.superseded) then return refuse('elevate.appraise', 'Record some evidence first. A draft of the feedback points at it.'); end if;
    select string_agg(format('%s (%s)', left(x.body, 160), (select string_agg(t.code, ', ' order by t.code) from elv_evidence_tags t where t.evidence = x.id)), ' ' order by x.noted_at) into s
      from elv_evidence x where x.observation = o.id and not x.superseded;
    insert into elv_suggestions (observation, kind, made_by, content, asked_by) values (o.id, 'Feedback draft', 'rules',
      jsonb_build_object('observed', s, 'working', null, 'improve', null, 'matters', null,
        'note', coalesce(p_note, 'Rules can gather what you recorded. What is working, what to improve and why it matters are yours to write.')), current_person_id());
    made := 1;
  else
    return refuse('elevate.appraise', 'Ask for dimensions, organized notes or a first draft of the feedback.');
  end if;
  return a || jsonb_build_object('made', made, 'made_by', 'rules');
end $$;

-- May a model help with this visit, and with what text? The service asks this as the signed-in person.
create or replace function elevate_assist_input(p_observation uuid, p_kind text, p_vendor text, p_model text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations := _elv_my_draft(p_observation); chk jsonb; fb elv_feedback;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is null then return refuse('elevate.appraise', 'Help is offered on your own visit while it is a draft.'); end if;
  if p_kind not in ('Dimensions', 'Organize notes', 'Feedback draft') then return refuse('elevate.appraise', 'Ask for dimensions, organized notes or a first draft of the feedback.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'No model is connected.'); end if;
  if coalesce(_setting('elevate_ai_visits') #>> '{}', 'never') <> 'policy' then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'The district''s setting keeps visit notes from any model.'); end if;
  chk := ai_check(p_vendor, p_model, 'drafting', 'suggest', array['personnel_records', 'student_pii']);
  if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  select * into fb from elv_feedback where observation = o.id;
  return jsonb_build_object('allowed', true, 'use', 'model', 'input', jsonb_build_object('kind', p_kind, 'visit_kind', o.kind, 'observed', left(coalesce(fb.observed, ''), 4000),
    'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'body', left(x.body, 600))), '[]') from elv_evidence x where x.observation = o.id and not x.superseded),
    'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.sort, i.code), '[]') from elv_framework_items i where i.framework = o.framework and i.kind = 'dimension')));
end $$;

-- Keep what a model suggested, after checking every field. What does not fit is dropped.
create or replace function elevate_assist_save(p_observation uuid, p_kind text, p_content jsonb, p_vendor text, p_model text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations := _elv_my_draft(p_observation); c jsonb; x jsonb; kept int := 0; codes jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is null then return refuse('elevate.appraise', 'Help is offered on your own visit while it is a draft.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then return refuse('elevate.appraise', 'Say which model made the suggestion.'); end if;
  if p_kind = 'Dimensions' and jsonb_typeof(p_content) = 'array' then
    for x in select * from jsonb_array_elements(p_content) loop
      codes := (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name)), '[]') from jsonb_array_elements_text(coalesce(x -> 'codes', '[]')) k join elv_framework_items i on i.framework = o.framework and i.kind = 'dimension' and i.code = k);
      if exists (select 1 from elv_evidence v where v.id::text = x ->> 'evidence' and v.observation = o.id and not v.superseded) and jsonb_array_length(codes) between 1 and 3 then
        insert into elv_suggestions (observation, kind, made_by, vendor, model, content, asked_by)
          values (o.id, 'Dimensions', 'model', left(p_vendor, 80), left(p_model, 120), jsonb_build_object('evidence', x ->> 'evidence', 'body', (select body from elv_evidence where id::text = x ->> 'evidence'), 'codes', codes, 'reason', left(x ->> 'reason', 300)), current_person_id());
        kept := kept + 1;
      end if;
    end loop;
  elsif p_kind = 'Organize notes' and jsonb_typeof(p_content) = 'array' then
    c := (select coalesce(jsonb_agg(jsonb_build_object('body', left(trim(y ->> 'body'), 1000), 'codes', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name)), '[]')
            from jsonb_array_elements_text(coalesce(y -> 'codes', '[]')) k join elv_framework_items i on i.framework = o.framework and i.kind = 'dimension' and i.code = k))), '[]')
          from jsonb_array_elements(p_content) y where length(trim(coalesce(y ->> 'body', ''))) >= 10);
    if jsonb_array_length(c) > 0 then
      insert into elv_suggestions (observation, kind, made_by, vendor, model, content, asked_by) values (o.id, 'Organize notes', 'model', left(p_vendor, 80), left(p_model, 120), jsonb_build_object('pieces', c), current_person_id());
      kept := 1;
    end if;
  elsif p_kind = 'Feedback draft' and jsonb_typeof(p_content) = 'object' then
    c := (select coalesce(jsonb_object_agg(k, left(trim(p_content ->> k), 2000)), '{}') from unnest(array['observed', 'shows', 'matters', 'working', 'improve', 'support']) k where length(trim(coalesce(p_content ->> k, ''))) >= 10);
    if c <> '{}' then
      insert into elv_suggestions (observation, kind, made_by, vendor, model, content, asked_by) values (o.id, 'Feedback draft', 'model', left(p_vendor, 80), left(p_model, 120), c, current_person_id());
      kept := 1;
    end if;
  end if;
  return a || jsonb_build_object('kept', kept);
end $$;

-- The observer decides. Accepting files the evidence, adds the pieces or fills the empty feedback fields; it never
-- overwrites what the observer wrote, and never shares or rates anything.
create or replace function elevate_suggestion_decide(p_id uuid, p_accept boolean, p_codes text[] default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); g elv_suggestions; o elv_observations; x jsonb; codes text[]; r jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into g from elv_suggestions where id = p_id;
  o := _elv_my_draft(g.observation);
  if g.id is null or o.id is null then return refuse('elevate.appraise', 'Only the observer decides, while the visit is a draft.'); end if;
  if g.status <> 'Pending' then return refuse('elevate.appraise', 'This suggestion has been decided.'); end if;
  if coalesce(p_accept, false) then
    if g.kind = 'Dimensions' then
      codes := coalesce(p_codes, array(select q ->> 'code' from jsonb_array_elements(g.content -> 'codes') q));
      if exists (select 1 from unnest(codes) c where not exists (select 1 from jsonb_array_elements(g.content -> 'codes') q where q ->> 'code' = c)) then
        return refuse('elevate.appraise', 'Accept some or all of the dimensions suggested.'); end if;
      r := elevate_evidence_tag_many((g.content ->> 'evidence')::uuid, codes);
      if not (r ->> 'allowed')::boolean then return r; end if;
    elsif g.kind = 'Organize notes' then
      for x in select * from jsonb_array_elements(g.content -> 'pieces') loop
        r := elevate_evidence_add(jsonb_build_object('observation', o.id, 'body', x ->> 'body', 'codes', (select coalesce(jsonb_agg(c ->> 'code'), '[]') from jsonb_array_elements(x -> 'codes') c)));
        if not (r ->> 'allowed')::boolean then return r; end if;
      end loop;
    else
      update elv_feedback set observed = coalesce(observed, g.content ->> 'observed'), shows = coalesce(shows, g.content ->> 'shows'), matters = coalesce(matters, g.content ->> 'matters'),
          working = coalesce(working, g.content ->> 'working'), improve = coalesce(improve, g.content ->> 'improve'), support = coalesce(support, g.content ->> 'support'), updated_at = now() where observation = o.id;
    end if;
  end if;
  update elv_suggestions set status = case when coalesce(p_accept, false) then 'Accepted' else 'Declined' end, decided_by = current_person_id(), decided_at = now() where id = p_id;
  return a;
end $$;
-- File one piece of evidence under several dimensions at once (the observer's own, on their draft).
create or replace function elevate_evidence_tag_many(p_evidence uuid, p_codes text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare c text; r jsonb := jsonb_build_object('allowed', true);
begin
  foreach c in array coalesce(p_codes, '{}') loop
    r := elevate_evidence_tag(p_evidence, c, true);
    if not (r ->> 'allowed')::boolean then return r; end if;
  end loop;
  return r;
end $$;
revoke all on function elevate_evidence_tag_many(uuid, text[]) from public, anon, authenticated;

-- What the visit screen shows its observer.
create or replace function elevate_suggestions(p_observation uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select case when (_elv_my_draft(p_observation)).id is null then jsonb_build_object('allowed', false, 'reason', 'Help is offered on your own visit while it is a draft.') else
    jsonb_build_object('allowed', true, 'ai', coalesce(_setting('elevate_ai_visits') #>> '{}', 'never'),
      'says', 'Suggestions only. Nothing is filed, rated or shared until you accept it, and accepting never overwrites what you wrote. Each says whether rules or a named model made it.',
      'pending', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'kind', g.kind, 'made_by', g.made_by, 'model', g.model, 'content', g.content, 'at', g.created_at) order by g.created_at), '[]')
                    from elv_suggestions g where g.observation = p_observation and g.status = 'Pending'),
      'decided', (select count(*) from elv_suggestions g where g.observation = p_observation and g.status <> 'Pending')) end
   where current_person_id() is not null
$$;

grant execute on function elevate_suggest(uuid, text, text), elevate_assist_input(uuid, text, text, text), elevate_assist_save(uuid, text, jsonb, text, text),
  elevate_suggestion_decide(uuid, boolean, text[]), elevate_suggestions(uuid) to authenticated;
select _hand_functions_to_app();
