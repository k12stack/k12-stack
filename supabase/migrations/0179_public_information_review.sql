-- Public Information Stack, phase 6: drafting help and the review queue.
-- Work order docs/work-orders/2026-12-06-public-information.md (row 6); design docs/design/public-information.md.
--
--   * A suggestion is a draft. It says who made it (keyword rules, or a model and which one), why, how sure, and what
--     a person must still decide. It changes nothing by itself: no search runs, no item is marked, nothing is withheld
--     or released because of one. A person's decision is a separate, signed entry.
--   * Everything works with no model. Keyword rules stand in and say they are rules.
--   * A model is reached only through ai_check (0072): the district's approved vendors, models, uses and data. An item
--     that looks like student, personnel, legal or security material is not sent to a model at all unless the
--     district has chosen to let its AI policy decide (setting pir_ai_flagged_items); the default is never.
--   * What a model returns is checked field by field here. Anything outside the short lists below is dropped, so a
--     confused or manipulated model can mislabel a draft and nothing more. No model reads or changes a legal rule.
--   * A flag ("may hold student information") is a word match or a model's guess that sends the item to a person. It
--     is not a finding, names no exception, and withholds nothing. Exceptions and approvals come with redaction.
--   * A request is not closed as released, or as having nothing responsive, while a found item has no decision.
-- Retention of suggestions and review decisions: UNVERIFIED — LEGAL REVIEW REQUIRED. They are kept with the request
-- file and fall under its hold. Prompts are not stored; ai_use_log (0072) records each use.

-- ------------------------------------------------------------------ what the software knows (code: global)
-- The kinds of material that go to a person with particular care. Not legal categories and not exceptions.
create table pir_review_categories (
  key text primary key, label text not null, ai_category text not null,   -- the data category ai_check is asked about
  says text not null, sort int not null
);
-- Words that raise a flag. A starter list; a match is a reason to look, never a conclusion.
create table pir_review_cues (category text not null references pir_review_categories(key), cue text not null, primary key (category, cue));
alter table pir_review_categories enable row level security;
alter table pir_review_cues enable row level security;
create policy read_all on pir_review_categories for select to authenticated using (true);
create policy read_all on pir_review_cues for select to authenticated using (true);
grant select on pir_review_categories, pir_review_cues to authenticated;
insert into pir_review_categories (key, label, ai_category, says, sort) values
  ('student', 'May hold student information', 'student_pii', 'It may name or describe a student. A person looks before anything goes out.', 1),
  ('personnel', 'May hold personnel information', 'personnel_records', 'It may be about an employee''s own file. A person looks before anything goes out.', 2),
  ('legal', 'May hold legal advice or a legal matter', 'legal_privileged', 'It may be to or from the district''s lawyers, or about a claim or a suit. A person looks before anything goes out.', 3),
  ('security', 'May hold security information', 'security_information', 'It may describe how a building, a system or a person is protected. A person looks before anything goes out.', 4);
insert into pir_review_cues (category, cue) values
  ('student', 'student'), ('student', 'pupil'), ('student', 'iep'), ('student', 'ard'), ('student', '504'), ('student', 'discipline'), ('student', 'transcript'), ('student', 'report card'),
  ('student', 'attendance'), ('student', 'parent'), ('student', 'guardian'), ('student', 'special education'), ('student', 'enrollment'),
  ('personnel', 'personnel'), ('personnel', 'evaluation'), ('personnel', 'appraisal'), ('personnel', 'grievance'), ('personnel', 'termination'), ('personnel', 'nonrenewal'), ('personnel', 'reprimand'),
  ('personnel', 'leave request'), ('personnel', 'payroll'), ('personnel', 'background check'), ('personnel', 'investigation'),
  ('legal', 'attorney'), ('legal', 'counsel'), ('legal', 'privileged'), ('legal', 'litigation'), ('legal', 'lawsuit'), ('legal', 'subpoena'), ('legal', 'settlement'), ('legal', 'legal advice'), ('legal', 'claim'),
  ('security', 'security'), ('security', 'password'), ('security', 'camera'), ('security', 'alarm'), ('security', 'vulnerability'), ('security', 'emergency plan'), ('security', 'floor plan'), ('security', 'threat'), ('security', 'safety audit');

-- ------------------------------------------------------------------ the district's own
create table pir_suggestions (
  id uuid primary key default gen_random_uuid(), request uuid not null references pir_requests(id),
  kind text not null check (kind in ('reading', 'item')), found uuid references pir_found(id),
  made_by text not null check (made_by in ('rules', 'model')), vendor text, model text,
  content jsonb not null, reason text not null check (length(trim(reason)) >= 5),
  confidence text not null check (confidence in ('low', 'medium', 'high')),
  needs text not null,                                        -- what a person must still decide
  status text not null default 'Offered' check (status in ('Offered', 'Accepted', 'Changed', 'Dismissed')),
  decided_by uuid references people(id), decided_at timestamptz, decided_note text,
  asked_by uuid not null references people(id), at timestamptz not null default clock_timestamp(), sample boolean not null default false,
  check ((kind = 'item') = (found is not null)), check ((made_by = 'model') = (model is not null))
);
-- A person's decision on a found item. Each entry is kept; the newest stands.
create table pir_reviews (
  id bigserial primary key, request uuid not null references pir_requests(id), found uuid not null references pir_found(id),
  responsive text not null check (responsive in ('Responsive', 'Not responsive', 'Unsure')),
  categories text[] not null default '{}', note text,
  suggestion uuid references pir_suggestions(id), agreed boolean,
  by uuid not null references people(id), at timestamptz not null default clock_timestamp()
);
select _org_table(t) from unnest(array['pir_suggestions', 'pir_reviews']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_suggestions', 'pir_reviews']::regclass[]) t;
create index on pir_suggestions (request, kind, at);
create index on pir_suggestions (found, at) where found is not null;
create index on pir_reviews (found, id);
create index on pir_reviews (request);
revoke select on pir_suggestions, pir_reviews from authenticated;
create trigger pir_reviews_only_grow before update or delete on pir_reviews for each row execute function _pir_history_only_grows();

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'pir_ai_flagged_items', '"never"'::jsonb,
       'A district choice. "never": an item that looks like student, personnel, legal or security material is not sent to a model; keyword rules suggest instead. "policy": the district''s AI policy decides (ai.prohibited_data, ai.student_data and the vendor''s terms).',
       'Public Information', 'Send flagged items to a model', 'text', 'department:public_information_office'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'pir_ai_flagged_items');

do $$ declare d text; begin
  select pg_get_constraintdef(oid) into d from pg_constraint where conname = 'pir_events_kind_check';
  execute 'alter table pir_events drop constraint pir_events_kind_check';
  execute 'alter table pir_events add constraint pir_events_kind_check ' || replace(d, '''Source explained''::text', '''Source explained''::text, ''Search plan decided''::text, ''Items reviewed''::text');
  if position('Items reviewed' in pg_get_constraintdef((select oid from pg_constraint where conname = 'pir_events_kind_check'))) = 0 then raise exception 'pir_events did not take the review kinds'; end if;
end $$;

-- ------------------------------------------------------------------ keyword rules
-- The words of a text that are worth searching for: four letters or more, or a number, less the common ones.
create or replace function _pir_words(p_text text, p_most int default 8) returns text[] language sql immutable set search_path = public as $$
  select coalesce(array_agg(w order by n), '{}') from (
    select w, min(n) n from regexp_split_to_table(lower(coalesce(p_text, '')), '[^a-z0-9]+') with ordinality t(w, n)
     where (length(w) >= 4 or w ~ '^[0-9]{2,}$') and w <> all (array['about', 'above', 'after', 'again', 'also', 'among', 'anything', 'around', 'been', 'before', 'being', 'between', 'both', 'copies', 'copy', 'could',
       'district', 'does', 'each', 'email', 'emails', 'every', 'from', 'have', 'including', 'information', 'into', 'like', 'made', 'more', 'other', 'please', 'provide', 'public', 'record', 'records',
       'regarding', 'related', 'relating', 'request', 'requesting', 'sample', 'school', 'sent', 'shall', 'should', 'since', 'such', 'than', 'that', 'their', 'them', 'then', 'there', 'these', 'they', 'this',
       'those', 'through', 'today', 'under', 'until', 'were', 'what', 'when', 'where', 'which', 'while', 'will', 'with', 'within', 'would', 'year', 'years', 'your', 'documents', 'document', 'correspondence',
       'january', 'february', 'march', 'april', 'june', 'july', 'august', 'september', 'october', 'november', 'december', 'present', 'date', 'dates', 'between', 'any', 'all', 'and', 'the', 'for'])
     group by w order by min(n) limit greatest(p_most, 1)) x
$$;
-- The flags a text raises, each with the word that raised it: [{category, cue}].
create or replace function _pir_cues(p_text text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('category', category, 'cue', cue) order by sort, cue), '[]')
    from (select distinct on (c.category) c.category, c.cue, k.sort from pir_review_cues c join pir_review_categories k on k.key = c.category
           where lower(coalesce(p_text, '')) ~ ('(^|[^a-z0-9])' || regexp_replace(c.cue, '\s+', '[^a-z0-9]+', 'g') || '(s|es)?($|[^a-z0-9])')
           order by c.category, length(c.cue) desc) x
$$;
create or replace function _pir_item_text(f pir_found) returns text language sql immutable set search_path = public as $$
  select concat_ws(' ', f.title, f.kind, f.meta ->> 'from')
$$;
-- What the keyword rules say about one found item.
create or replace function _pir_item_by_rules(f pir_found, p_words text[]) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare hits text[]; cues jsonb := _pir_cues(_pir_item_text(f)); why text; verdict text; sure text;
begin
  hits := array(select w from unnest(p_words) w where position(w in lower(f.title)) > 0);
  if cardinality(hits) >= 2 then verdict := 'Likely responsive'; sure := 'medium'; why := format('The title has %s, words from the request.', (select string_agg('"' || h || '"', ' and ') from unnest(hits[1:3]) h));
  elsif cardinality(hits) = 1 then verdict := 'Likely responsive'; sure := 'low'; why := format('The title has "%s", a word from the request.', hits[1]);
  else verdict := 'Unsure'; sure := 'low'; why := 'No word from the request is in the title. The search matched something else about it.'; end if;
  if jsonb_array_length(cues) > 0 then
    why := why || ' ' || (select string_agg(format('It has the word "%s".', c ->> 'cue'), ' ') from jsonb_array_elements(cues) c);
  end if;
  return jsonb_build_object('responsive', verdict, 'categories', (select coalesce(jsonb_agg(c ->> 'category'), '[]') from jsonb_array_elements(cues) c), 'reason', why, 'confidence', sure);
end $$;

-- ------------------------------------------------------------------ checking what was suggested
-- A reading of the request: only these fields, only real units, only real dates. Anything else is dropped.
create or replace function _pir_clean_reading(p jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare terms jsonb; units jsonb; qs jsonb; d1 date; d2 date;
begin
  if jsonb_typeof(p) <> 'object' or length(trim(coalesce(p ->> 'reason', ''))) < 5 or coalesce(p ->> 'confidence', '') not in ('low', 'medium', 'high') then return null; end if;
  select coalesce(jsonb_agg(left(t, 64) order by n), '[]') into terms from (
    select t, n from (select trim(t) t, n, row_number() over (partition by lower(trim(t)) order by n) rn
                        from jsonb_array_elements_text(case when jsonb_typeof(p -> 'terms') = 'array' then p -> 'terms' else '[]' end) with ordinality x(t, n)
                       where length(trim(t)) between 2 and 64) y where rn = 1 order by n limit 12) z;
  select coalesce(jsonb_agg(jsonb_build_object('unit', u.id, 'name', u.name, 'why', left(coalesce(nullif(trim(x ->> 'why'), ''), 'Suggested without a reason.'), 200))), '[]') into units
    from jsonb_array_elements(case when jsonb_typeof(p -> 'departments') = 'array' then p -> 'departments' else '[]' end) x join org_units u on u.id = x ->> 'unit' and u.kind in ('department', 'campus');
  select coalesce(jsonb_agg(left(trim(t), 240)), '[]') into qs from (select t from jsonb_array_elements_text(case when jsonb_typeof(p -> 'questions') = 'array' then p -> 'questions' else '[]' end) t where length(trim(t)) >= 12 limit 3) y;
  begin d1 := (p ->> 'date_from')::date; d2 := (p ->> 'date_to')::date; exception when others then d1 := null; d2 := null; end;
  if d1 is not null and d2 is not null and d2 < d1 then d1 := null; d2 := null; end if;
  return jsonb_build_object('summary', left(nullif(trim(p ->> 'summary'), ''), 300), 'terms', terms, 'date_from', d1, 'date_to', d2, 'departments', units, 'questions', qs,
                            'reason', left(trim(p ->> 'reason'), 500), 'confidence', p ->> 'confidence');
end $$;
create or replace function _pir_clean_item(p jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select case when jsonb_typeof(p) = 'object' and p ->> 'responsive' in ('Likely responsive', 'Likely not responsive', 'Unsure') and length(trim(coalesce(p ->> 'reason', ''))) >= 5
               and p ->> 'confidence' in ('low', 'medium', 'high') then
    jsonb_build_object('responsive', p ->> 'responsive', 'reason', left(trim(p ->> 'reason'), 500), 'confidence', p ->> 'confidence',
      'categories', (select coalesce(jsonb_agg(k.key order by k.sort), '[]') from pir_review_categories k
                      where jsonb_typeof(p -> 'categories') = 'array' and p -> 'categories' ? k.key)) end
$$;
create or replace function _pir_needs(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'reading' then 'A person chooses the words, the dates and who to ask, and runs each search. Nothing here has been searched.'
    else 'A person decides whether it is responsive. A flag sends it to a person; it withholds nothing and names no exception.' end
$$;
-- An item's newest decision and newest suggestion.
create or replace function _pir_item_state(p_found uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'review', (select jsonb_build_object('responsive', v.responsive, 'categories', to_jsonb(v.categories), 'note', v.note, 'by', p.full_name, 'at', v.at, 'agreed', v.agreed)
                 from pir_reviews v left join people p on p.id = v.by where v.found = p_found order by v.id desc limit 1),
    'suggestion', (select jsonb_build_object('id', s.id, 'made_by', s.made_by, 'model', s.model, 'vendor', s.vendor, 'responsive', s.content ->> 'responsive', 'categories', s.content -> 'categories',
                     'reason', s.reason, 'confidence', s.confidence, 'needs', s.needs, 'status', s.status, 'at', s.at)
                     from pir_suggestions s where s.found = p_found order by s.at desc, s.id limit 1))
$$;
revoke all on function _pir_words(text, int), _pir_cues(text), _pir_item_text(pir_found), _pir_item_by_rules(pir_found, text[]), _pir_clean_reading(jsonb), _pir_clean_item(jsonb), _pir_needs(text), _pir_item_state(uuid)
  from public, anon, authenticated;

-- ------------------------------------------------------------------ suggesting, with no model
create or replace function _pir_open_request(p_request uuid, out r pir_requests, out why text) language plpgsql stable security definer set search_path = public as $$
begin
  select * into r from pir_requests where id = p_request;
  why := case when r.id is null then 'No such request.' when r.status in ('Closed', 'Withdrawn') then format('%s is %s.', r.tracking_no, lower(r.status)) end;
end $$;
revoke all on function _pir_open_request(uuid) from public, anon, authenticated;

-- Keyword rules read the request, or look at each found item that has neither a suggestion nor a decision.
-- p_note says why rules are standing in, when a model was asked for and could not be used.
create or replace function pir_suggest(p_request uuid, p_kind text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; r pir_requests; words text[]; f pir_found; c jsonb; n int := 0; txt text; cues jsonb; units jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_open_request(p_request); r := o.r;
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  txt := concat_ws(' ', r.summary, r.request_text);
  if p_kind = 'reading' then
    words := _pir_words(txt, 8); cues := _pir_cues(txt);
    select coalesce(jsonb_agg(jsonb_build_object('unit', u.id, 'name', u.name, 'why', format('The request uses the word "%s".', u.hit)) order by u.name), '[]') into units
      from (select u.id, u.name, (select w from regexp_split_to_table(lower(u.name), '[^a-z]+') w where length(w) >= 5 and w not in ('office', 'services', 'department', 'school', 'district')
                                    and position(w in lower(txt)) > 0 limit 1) hit
              from org_units u where u.kind = 'department' and u.id <> 'public_information_office') u where u.hit is not null;
    c := _pir_clean_reading(jsonb_build_object('terms', to_jsonb(words), 'date_from', r.date_from, 'date_to', r.date_to, 'departments', units,
      'questions', case when r.date_from is null and r.date_to is null then jsonb_build_array('No dates were entered for this request. If it gives none, the requestor could be asked for a range.') else '[]'::jsonb end,
      'reason', format('Keyword rules, not a model. The words are the less common ones in the request, in the order they appear.%s%s', case when jsonb_array_length(units) > 0 then ' A department is listed when its name is in the request.' else '' end,
        case when jsonb_array_length(cues) > 0 then format(' The request itself has %s: what it finds may need particular care.', (select string_agg('"' || (x ->> 'cue') || '"', ', ') from jsonb_array_elements(cues) x)) else '' end || coalesce(' ' || p_note, '')),
      'confidence', 'low'));
    insert into pir_suggestions (request, kind, made_by, content, reason, confidence, needs, asked_by, sample)
    values (p_request, 'reading', 'rules', c, c ->> 'reason', c ->> 'confidence', _pir_needs('reading'), current_person_id(), r.sample);
    return a || jsonb_build_object('made', 1, 'made_by', 'rules');
  elsif p_kind = 'item' then
    words := _pir_words(txt, 12);
    for f in select x.* from pir_found x where x.request = p_request and not exists (select 1 from pir_suggestions s where s.found = x.id) and not exists (select 1 from pir_reviews v where v.found = x.id) order by x.found_at, x.id loop
      c := _pir_item_by_rules(f, words);
      insert into pir_suggestions (request, kind, found, made_by, content, reason, confidence, needs, asked_by, sample)
      values (p_request, 'item', f.id, 'rules', c - 'reason' - 'confidence', 'Keyword rules, not a model. ' || (c ->> 'reason') || coalesce(' ' || p_note, ''), c ->> 'confidence', _pir_needs('item'), current_person_id(), r.sample);
      n := n + 1;
    end loop;
    return a || jsonb_build_object('made', n, 'made_by', 'rules');
  end if;
  return refuse('pir.manage', 'Suggest a reading of the request, or a first look at the found items.');
end $$;

-- ------------------------------------------------------------------ suggesting, with a model (the service asks, as the person)
-- May a model be used for this, and with what? The answer either hands over the least text that does the job, or says
-- why rules must stand in. Requestor identity never leaves: only the request's words and an item's title, kind, sender and date.
create or replace function pir_assist_input(p_request uuid, p_kind text, p_vendor text, p_model text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; r pir_requests; chk jsonb; cats text[]; txt text; flagged text := coalesce(_setting('pir_ai_flagged_items') #>> '{}', 'never');
        items jsonb := '[]'; held int := 0; f pir_found; fc text[]; ok boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_open_request(p_request); r := o.r;
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if p_kind not in ('reading', 'item') then return refuse('pir.manage', 'Suggest a reading of the request, or a first look at the found items.'); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then
    return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'No model is connected.'); end if;
  txt := concat_ws(' ', r.summary, r.request_text);
  if p_kind = 'reading' then
    cats := array(select k.ai_category from jsonb_array_elements(_pir_cues(txt)) c join pir_review_categories k on k.key = c ->> 'category');
    if cardinality(cats) > 0 and flagged <> 'policy' then
      return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'The request itself looks like it concerns student, personnel, legal or security material, and the district does not send that to a model.'); end if;
    chk := ai_check(p_vendor, p_model, 'drafting', 'suggest', cats);
    if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
    return jsonb_build_object('allowed', true, 'use', 'model', 'input', jsonb_build_object('request_text', left(r.request_text, 4000), 'summary', r.summary, 'date_from', r.date_from, 'date_to', r.date_to, 'today', _pir_today(),
      'departments', (select coalesce(jsonb_agg(jsonb_build_object('unit', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'department' and u.id <> 'public_information_office')));
  end if;
  for f in select x.* from pir_found x where x.request = p_request and not exists (select 1 from pir_suggestions s where s.found = x.id) and not exists (select 1 from pir_reviews v where v.found = x.id) order by x.found_at, x.id limit 40 loop
    fc := array(select k.ai_category from jsonb_array_elements(_pir_cues(_pir_item_text(f))) c join pir_review_categories k on k.key = c ->> 'category');
    ok := cardinality(fc) = 0 or (flagged = 'policy' and (ai_check(p_vendor, p_model, 'classification_suggestions', 'suggest', fc) ->> 'allowed')::boolean);
    if ok then items := items || jsonb_build_object('id', f.id, 'title', left(f.title, 300), 'kind', f.kind, 'from', f.meta ->> 'from', 'dated', (f.at at time zone _pir_tz())::date, 'held_by', f.held_by);
    else held := held + 1; end if;
  end loop;
  if jsonb_array_length(items) = 0 then
    return jsonb_build_object('allowed', true, 'use', 'rules', 'why', case when held > 0 then 'Every item waiting looks like student, personnel, legal or security material, and is not sent to a model.' else 'No found item is waiting for a first look.' end); end if;
  chk := ai_check(p_vendor, p_model, 'classification_suggestions', 'suggest', '{}');
  if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', true, 'use', 'rules', 'why', 'District AI policy does not allow it: ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  return jsonb_build_object('allowed', true, 'use', 'model', 'held_back', held,
    'input', jsonb_build_object('request_text', left(r.request_text, 4000), 'summary', r.summary, 'items', items,
      'categories', (select jsonb_agg(jsonb_build_object('key', key, 'label', label) order by sort) from pir_review_categories)));
end $$;

-- Keep what a model suggested, after checking every field. What does not pass is dropped, and counted.
-- p_content: for a reading, one object; for items, [{id, responsive, categories, reason, confidence}].
create or replace function pir_save_suggestions(p_request uuid, p_kind text, p_content jsonb, p_vendor text, p_model text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; r pir_requests; c jsonb; x jsonb; f pir_found; kept int := 0; dropped int := 0; rules jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into o from _pir_open_request(p_request); r := o.r;
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if nullif(trim(coalesce(p_model, '')), '') is null or nullif(trim(coalesce(p_vendor, '')), '') is null then return refuse('pir.manage', 'Say which model made the suggestion.'); end if;
  if p_kind = 'reading' then
    c := _pir_clean_reading(p_content);
    if c is null then return a || jsonb_build_object('kept', 0, 'dropped', 1); end if;
    insert into pir_suggestions (request, kind, made_by, vendor, model, content, reason, confidence, needs, asked_by, sample)
    values (p_request, 'reading', 'model', left(p_vendor, 80), left(p_model, 120), c, c ->> 'reason', c ->> 'confidence', _pir_needs('reading'), current_person_id(), r.sample);
    return a || jsonb_build_object('kept', 1, 'dropped', 0);
  elsif p_kind = 'item' then
    for x in select y from jsonb_array_elements(case when jsonb_typeof(p_content) = 'array' then p_content else '[]' end) y limit 200 loop
      c := _pir_clean_item(x);
      begin select * into f from pir_found where id = (x ->> 'id')::uuid and request = p_request; exception when others then f := null; end;
      if c is null or f.id is null or exists (select 1 from pir_reviews v where v.found = f.id) or exists (select 1 from pir_suggestions s where s.found = f.id) then dropped := dropped + 1; continue; end if;
      -- a flag the keyword rules raise is kept whatever the model said: a model can add a flag, never remove one
      rules := _pir_item_by_rules(f, '{}');
      c := jsonb_set(c, '{categories}', (select coalesce(jsonb_agg(k.key order by k.sort), '[]') from pir_review_categories k where c -> 'categories' ? k.key or rules -> 'categories' ? k.key));
      insert into pir_suggestions (request, kind, found, made_by, vendor, model, content, reason, confidence, needs, asked_by, sample)
      values (p_request, 'item', f.id, 'model', left(p_vendor, 80), left(p_model, 120), c - 'reason' - 'confidence', c ->> 'reason', c ->> 'confidence', _pir_needs('item'), current_person_id(), r.sample);
      kept := kept + 1;
    end loop;
    return a || jsonb_build_object('kept', kept, 'dropped', dropped);
  end if;
  return refuse('pir.manage', 'Suggest a reading of the request, or a first look at the found items.');
end $$;

-- ------------------------------------------------------------------ a person decides
-- On a reading of the request: it was useful, or it was not. Either way nothing is searched by this.
create or replace function pir_decide_suggestion(p_id uuid, p_decision text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); s pir_suggestions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from pir_suggestions where id = p_id;
  if s.id is null or s.kind <> 'reading' then return refuse('pir.manage', 'No such reading of a request.'); end if;
  if s.status <> 'Offered' then return refuse('pir.manage', format('This suggestion was already %s.', lower(s.status))); end if;
  if coalesce(p_decision, '') not in ('Accepted', 'Changed', 'Dismissed') then return refuse('pir.manage', 'Say whether it was used as it stood, used with changes, or set aside.'); end if;
  update pir_suggestions set status = p_decision, decided_by = current_person_id(), decided_at = now(), decided_note = nullif(trim(coalesce(p_note, '')), '') where id = p_id;
  perform _pir_log(s.request, 'Search plan decided', format('A suggested reading of the request (%s) was %s.%s', case s.made_by when 'rules' then 'keyword rules' else 'a model, ' || s.model end,
    case p_decision when 'Accepted' then 'used as it stood' when 'Changed' then 'used with changes' else 'set aside' end, coalesce(' ' || nullif(trim(coalesce(p_note, '')), ''), '')), jsonb_build_object('suggestion', s.id));
  return a;
end $$;

-- On found items: responsive, not responsive, or not yet sure, with the flags the person confirms.
create or replace function pir_review_items(p_founds uuid[], p_responsive text, p_categories text[] default '{}', p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); o record; r pir_requests; req uuid; n int; cnt int; cats text[]; fid uuid; s pir_suggestions; same boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if cardinality(coalesce(p_founds, '{}')) = 0 then return refuse('pir.manage', 'Choose at least one item.'); end if;
  select count(distinct request), min(request::text)::uuid, count(*) into n, req, cnt from pir_found where id = any (p_founds);
  if n <> 1 or cnt <> (select count(distinct x) from unnest(p_founds) x) then return refuse('pir.manage', 'Those are not items found on one request.'); end if;
  select * into o from _pir_open_request(req); r := o.r;
  if o.why is not null then return refuse('pir.manage', o.why); end if;
  if coalesce(p_responsive, '') not in ('Responsive', 'Not responsive', 'Unsure') then return refuse('pir.manage', 'Say whether it is responsive, not responsive, or not yet sure.'); end if;
  if p_responsive = 'Not responsive' and length(trim(coalesce(p_note, ''))) < 5 then return refuse('pir.manage', 'Say why it is not responsive. An item set aside is not released, so the reason is kept.'); end if;
  if exists (select 1 from unnest(coalesce(p_categories, '{}')) c where c not in (select key from pir_review_categories)) then return refuse('pir.manage', 'That is not a flag this system knows.'); end if;
  cats := array(select k.key from pir_review_categories k where k.key = any (coalesce(p_categories, '{}')) order by k.sort);
  for fid in select distinct x from unnest(p_founds) x loop
    select z.* into s from pir_suggestions z where z.found = fid order by z.at desc, z.id limit 1;
    same := case when s.id is null then null else
      (case s.content ->> 'responsive' when 'Likely responsive' then 'Responsive' when 'Likely not responsive' then 'Not responsive' else 'Unsure' end) = p_responsive
      and to_jsonb(cats) = coalesce(s.content -> 'categories', '[]') end;
    insert into pir_reviews (request, found, responsive, categories, note, suggestion, agreed, by) values (req, fid, p_responsive, cats, nullif(trim(coalesce(p_note, '')), ''), s.id, same, current_person_id());
    if s.id is not null and p_responsive <> 'Unsure' then
      update pir_suggestions set status = case when same then 'Accepted' else 'Changed' end, decided_by = current_person_id(), decided_at = now() where id = s.id; end if;
  end loop;
  perform _pir_log(req, 'Items reviewed', format('%s marked %s%s.%s', case when cardinality(p_founds) = 1 then (select '"' || left(title, 80) || '"' from pir_found where id = p_founds[1]) else cardinality(p_founds) || ' found items' end,
    lower(p_responsive), case when cardinality(cats) > 0 then format(', flagged: %s', (select string_agg(lower(k.label), '; ' order by k.sort) from pir_review_categories k where k.key = any (cats))) else '' end,
    coalesce(' ' || nullif(trim(coalesce(p_note, '')), ''), '')), jsonb_build_object('founds', to_jsonb(p_founds), 'responsive', p_responsive, 'categories', to_jsonb(cats)));
  perform write_audit('pir.manage', 'Allowed', format('%s: %s item(s) %s', r.tracking_no, cardinality(p_founds), lower(p_responsive)));
  return a || jsonb_build_object('reviewed', cardinality(p_founds));
end $$;

-- How review stands on a request.
create or replace function _pir_review_counts(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with i as (select f.id, f.duplicate_of, (select v.responsive from pir_reviews v where v.found = f.id order by v.id desc limit 1) verdict,
                    (select v.categories from pir_reviews v where v.found = f.id order by v.id desc limit 1) cats,
                    exists (select 1 from pir_suggestions s where s.found = f.id) suggested
               from pir_found f where f.request = p_request)
  select jsonb_build_object('items', count(*), 'to_review', count(*) filter (where verdict is null or verdict = 'Unsure'), 'unsure', count(*) filter (where verdict = 'Unsure'),
    'responsive', count(*) filter (where verdict = 'Responsive'), 'not_responsive', count(*) filter (where verdict = 'Not responsive'),
    'flagged', count(*) filter (where verdict = 'Responsive' and cardinality(cats) > 0), 'no_first_look', count(*) filter (where verdict is null and not suggested)) from i
$$;
revoke all on function _pir_review_counts(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ closing rests on review too
do $$ declare d text; begin
  d := pg_get_functiondef('pir_set_status(uuid, text, text, text)'::regprocedure);
  d := replace(d, $x$    update pir_requests set status = 'Closed', close_reason = p_reason$x$,
$x$    if p_reason in ('Released in full', 'Released in part', 'No responsive information') then
      n := (_pir_review_counts(p_id) ->> 'to_review')::int;
      if n > 0 then return refuse(act, format('%s not been decided: responsive or not. Decide each on the Review screen.', case when n = 1 then '1 found item has' else n || ' found items have' end)); end if;
      if p_reason = 'No responsive information' and (_pir_review_counts(p_id) ->> 'responsive')::int > 0 then
        return refuse(act, 'Found items on this request are marked responsive. It cannot be closed as having no responsive information.'); end if;
    end if;
    update pir_requests set status = 'Closed', close_reason = p_reason$x$);
  if position('Decide each on the Review screen' in d) = 0 then raise exception 'pir_set_status did not take the review check'; end if;
  execute d;
  d := pg_get_functiondef('pir_overview()'::regprocedure);
  d := replace(d, $x$'sources_open',$x$, $x$'to_review', (select count(*) from o where (_pir_review_counts(o.id) ->> 'to_review')::int > 0),
        'sources_open',$x$);
  if position('to_review' in d) = 0 then raise exception 'pir_overview did not take the review count'; end if;
  execute d;
end $$;

-- ------------------------------------------------------------------ reads
-- The newest reading of a request, for the Discovery screen.
create or replace function pir_reading(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'),
    'suggestion', (select jsonb_build_object('id', s.id, 'made_by', s.made_by, 'vendor', s.vendor, 'model', s.model, 'content', s.content, 'reason', s.reason, 'confidence', s.confidence, 'needs', s.needs, 'status', s.status,
                     'at', s.at, 'asked_by', (select full_name from people where id = s.asked_by), 'decided_by', (select full_name from people where id = s.decided_by), 'decided_note', s.decided_note)
                     from pir_suggestions s where s.request = p_request and s.kind = 'reading' order by s.at desc, s.id limit 1))
   where _pir_can_view()
$$;

-- The Review screen for one request.
create or replace function pir_review(p_request uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'), 'today', _pir_today(),
      'request', jsonb_build_object('id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'summary', coalesce(r.summary, left(regexp_replace(r.request_text, '\s+', ' ', 'g'), 200)), 'request_text', r.request_text, 'sample', r.sample),
      'says', 'A suggestion is a draft from keyword rules or a model. A person decides each item. A flag sends an item to a person; it withholds nothing. This is not legal advice.',
      'flagged_setting', coalesce(_setting('pir_ai_flagged_items') #>> '{}', 'never'),
      'counts', _pir_review_counts(r.id),
      'categories', (select jsonb_agg(jsonb_build_object('key', key, 'label', label, 'says', says) order by sort) from pir_review_categories),
      'items', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'source', f.source_key, 'title', f.title, 'kind', f.kind, 'at', f.at, 'held_by', f.held_by, 'from', f.meta ->> 'from',
            'duplicate_of', f.duplicate_of, 'duplicate_title', (select g.held_by from pir_found g where g.id = f.duplicate_of), 'sample', f.sample) || _pir_item_state(f.id) order by f.at desc nulls last, f.found_at, f.id), '[]')
          from (select * from pir_found f where f.request = r.id order by f.at desc nulls last, f.found_at, f.id limit 500) f))
    from pir_requests r where r.id = p_request),
    jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can_view()
$$;

-- The Review screen: the queue.
create or replace function pir_review_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with o as (select r.*, _pir_review_counts(r.id) c, _pir_next_date(r) nxt from pir_requests r where r.status in ('Received', 'In progress', 'Awaiting requestor') and exists (select 1 from pir_found f where f.request = r.id)),
       d as (select s.made_by, count(*) filter (where s.status = 'Accepted') kept, count(*) filter (where s.status = 'Changed') changed, count(*) filter (where s.status = 'Dismissed') set_aside, count(*) filter (where s.status = 'Offered') waiting
               from pir_suggestions s group by 1)
  select jsonb_build_object('allowed', true, 'can_manage', _pir_can('pir.manage'), 'today', _pir_today(),
    'says', 'Review is where a person decides what is responsive. Suggestions are drafts; none decides anything.',
    'counts', jsonb_build_object('requests', (select count(*) from o), 'waiting', (select count(*) from o where (c ->> 'to_review')::int > 0),
        'to_review', (select coalesce(sum((c ->> 'to_review')::int), 0) from o), 'flagged', (select coalesce(sum((c ->> 'flagged')::int), 0) from o),
        'no_first_look', (select coalesce(sum((c ->> 'no_first_look')::int), 0) from o), 'done', (select count(*) from o where (c ->> 'to_review')::int = 0)),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'tracking_no', o.tracking_no, 'summary', coalesce(o.summary, left(regexp_replace(o.request_text, '\s+', ' ', 'g'), 110)), 'sample', o.sample, 'next_date', o.nxt) || o.c
          order by ((o.c ->> 'to_review')::int = 0), o.nxt nulls last, o.tracking_no), '[]') from o),
    'suggestions', (select coalesce(jsonb_agg(jsonb_build_object('made_by', made_by, 'kept', kept, 'changed', changed, 'set_aside', set_aside, 'waiting', waiting) order by made_by), '[]') from d))
   where _pir_can_view()
$$;

grant execute on function pir_suggest(uuid, text, text), pir_assist_input(uuid, text, text, text), pir_save_suggestions(uuid, text, jsonb, text, text), pir_decide_suggestion(uuid, text, text),
  pir_review_items(uuid[], text, text[], text), pir_reading(uuid), pir_review(uuid), pir_review_overview() to authenticated;
select _hand_functions_to_app();
