-- 0203 Elevate: nothing that identifies a person goes to an AI model (owner decision, 2026-12-10).
-- "The data can be sent as long as it's independently sent and not given with personal identifiable information. So as
-- long as the teacher's name and any other PII are intentionally withheld when interfacing with AI, then the process is
-- still confidential." Owner's reading of Educ. Code 21.355; not legal advice, and no attorney has reviewed it (P4, P11).
--
--   * _elv_redact() takes identifying details out of every piece of text before it leaves for a model, whichever key is
--     used (the district's or a person's own). The people of the visit become their part: "the teacher", "the
--     observer", "the appraiser", "the coach". Any other district staff member's full name becomes "[name]", a campus
--     "the campus". Titles with a name ("Ms. Ortiz"), email addresses, phone numbers and long numbers (IDs) are removed.
--     The model gets no name, employee ID, campus or date; only the visit's kind, its evidence and the rubric.
--   * Elevate stores no student, and observers are asked to write "a student", never a name. A student's name typed
--     into a note anyway is caught only when it comes with a title or matches a staff member's name, so the screen says
--     so before anyone asks for help.
--   * A voice recording is never sent to a model: a voice carries names that cannot be taken out first. A voice note's
--     transcript is typed by the observer, and drafting help reads it with names removed.

create or replace function _elv_redact(p_text text, p_observation uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare o elv_observations; t text := coalesce(p_text, ''); r record;
  esc constant text := '([.^$*+?()\[\]{}|\\-])';
begin
  if t = '' then return t; end if;
  select * into o from elv_observations where id = p_observation;
  -- Contact details and long numbers first, so a name inside an email address goes with the address.
  t := regexp_replace(t, '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '[email]', 'g');
  t := regexp_replace(t, '\(?\m\d{3}\)?[-. ]?\d{3}[-. ]?\d{4}\M', '[phone]', 'g');
  t := regexp_replace(t, '\m\d{5,}\M', '[number]', 'g');
  -- Names, longest first so a full name goes before its parts. The visit's own people become their part; their first
  -- and last names alone too. Every other staff member's full name becomes [name], and every campus "the campus".
  for r in
    with parts(person, label) as (
      select o.employee, 'the teacher' union all select o.observer, 'the observer'
      union all select e.appraiser, 'the appraiser' from elv_evaluations e where e.id = o.evaluation
      union all select c.coach, 'the coach' from elv_coaches c where c.employee = o.employee),
    words(w, label, k) as (
      select p.full_name, pa.label, 1 from parts pa join people p on p.id = pa.person
      union all select tok, pa.label, 2 from parts pa join people p on p.id = pa.person, regexp_split_to_table(p.full_name, '\s+') tok where length(tok) >= 3
      union all select p.employee_id, '[number]', 1 from parts pa join people p on p.id = pa.person where length(coalesce(p.employee_id, '')) >= 3
      union all select p.full_name, '[name]', 3 from people p where p.full_name ~ '\S\s+\S' and length(p.full_name) >= 5
      union all select u.name, 'the campus', 4 from org_units u where u.kind = 'campus' and length(u.name) >= 3),
    best as (select distinct on (lower(w)) w, label from words where w is not null order by lower(w), k)
    select w, label from best order by length(w) desc
  loop
    t := regexp_replace(t, '\m' || regexp_replace(r.w, esc, '\\\1', 'g') || '\M', r.label, 'gi');
  end loop;
  t := regexp_replace(t, '\m(Mr|Mrs|Ms|Miss|Mx|Dr|Coach|Principal)\.?\s+[A-Z][A-Za-z''’-]+', '[name]', 'g');
  return t;
end $$;
revoke all on function _elv_redact(text, uuid) from public, anon, authenticated;

create or replace function elevate_assist_input(p_observation uuid, p_kind text, p_vendor text, p_model text, p_personal boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.appraise'); o elv_observations := _elv_my_draft(p_observation); chk jsonb; fb elv_feedback; own boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.id is null then return refuse('elevate.appraise', 'Help is offered on your own visit while it is a draft.'); end if;
  if p_kind not in ('Dimensions', 'Organize notes', 'Feedback draft') then return refuse('elevate.appraise', 'Ask for dimensions, organized notes or a first draft of the feedback.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'No model is connected. You can add your own AI key.'); end if;
  own := coalesce(p_personal, false) and _ai_personal_on() and exists (select 1 from ai_personal_keys k where k.person = current_person_id() and k.model = p_model);
  if not own then
    if coalesce(_setting('elevate_ai_visits') #>> '{}', 'never') <> 'policy' then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'The district''s setting keeps visit notes from its own models. You can add your own AI key.'); end if;
    chk := ai_check(p_vendor, p_model, 'drafting', 'suggest', array['personnel_records', 'student_pii']);
    if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  end if;
  select * into fb from elv_feedback where observation = o.id;
  return jsonb_build_object('allowed', true, 'use', 'model', 'own_key', own, 'withheld', 'Names, IDs, campuses, emails and phone numbers were removed before sending.',
    'input', jsonb_build_object('kind', p_kind, 'visit_kind', o.kind, 'observed', _elv_redact(left(coalesce(fb.observed, ''), 4000), o.id),
    'evidence', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'body', _elv_redact(left(x.body, 600), o.id))), '[]') from elv_evidence x where x.observation = o.id and not x.superseded),
    'transcripts', (select coalesce(jsonb_agg(_elv_redact(left(f.transcript, 4000), o.id) order by f.added_at), '[]') from elv_visit_files f where f.observation = o.id and f.transcript is not null),
    'dimensions', (select coalesce(jsonb_agg(jsonb_build_object('code', i.code, 'name', i.name) order by i.sort, i.code), '[]') from elv_framework_items i where i.framework = o.framework and i.kind = 'dimension')));
end $$;

-- No recording leaves for a model.
create or replace function elevate_transcribe_input(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  return refuse('elevate.appraise', 'Recordings are not sent to an AI model: a voice carries names that cannot be taken out first. Type the transcript; drafting help reads it with names removed.');
end $$;

create or replace function ai_my_key_status() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'district_allows', _ai_personal_on(),
    'has_key', k.person is not null, 'provider', k.provider, 'model', k.model, 'base_url', k.base_url, 'last4', k.last4, 'set_at', k.set_at, 'used_at', k.used_at,
    'transcribes', false,
    'says', 'Your own key is stored encrypted and is never shown again. It is used only when you ask for drafting help; names, IDs, campuses, emails and phone numbers are removed before anything is sent, and each suggestion names the model that made it.')
    from (select 1) one left join ai_personal_keys k on k.person = current_person_id()
   where current_person_id() is not null
$$;

grant execute on function elevate_assist_input(uuid, text, text, text, boolean), elevate_transcribe_input(uuid), ai_my_key_status() to authenticated;
revoke execute on function elevate_assist_input(uuid, text, text, text, boolean), elevate_transcribe_input(uuid), ai_my_key_status() from public, anon;
select _hand_functions_to_app();
