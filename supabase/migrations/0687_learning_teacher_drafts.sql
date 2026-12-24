-- Help with a first draft, for teachers only (2026-12-24): questions for a quiz, rows for a rubric, words for feedback.
-- Work order: docs/work-orders/2026-12-24-class-work-without-a-signal.md
--
-- The database decides who may ask, whether a model may be used, and exactly what it may see. The service that asks the model
-- (supabase/functions/teacher-draft) runs as the signed-in teacher and is handed nothing else. A student can't call it, a parent
-- can't call it, and a student's own words and photos are never part of what is sent. A draft opens in the ordinary editor and is
-- kept nowhere until the teacher saves it. No draft gives a score.
--
-- Off until the district turns it on and has its own key or its own model server.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'teacher drafts: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'lms_teacher_drafts', 'false', 'District choice, within the district''s AI policy (Legal and compliance: ai.approved_vendors, ai.approved_use_cases, ai.student_data). UNVERIFIED — LEGAL REVIEW REQUIRED: what a district must say about AI help with teaching.',
       'Teaching and Learning', 'Help teachers draft with AI', 'A teacher can ask for a first draft of quiz questions, a rubric or feedback. It uses the district''s own AI key or model server, and nothing is saved until the teacher reads and saves it. A student''s words and photos are never sent, and no student can use it.', 'boolean', 'department:curriculum_instruction'
  from organizations o on conflict do nothing;
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_teacher_drafts', 'false'),$x$);

-- Whether the help is there, and in plain words why it isn't. The screens ask this before they ask for anything else.
create function teacher_draft_ready() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); k text := (select kind from organizations where id = current_org());
begin
  if me is null or not has_capability(me, 'learning.class.teach') then return jsonb_build_object('allowed', false, 'on', false, 'reason', 'This help is for teachers.'); end if;
  if k is distinct from 'district' then return jsonb_build_object('allowed', true, 'on', false, 'why', 'Not connected in this demo.'); end if;
  if not coalesce((_setting('lms_teacher_drafts') #>> '{}')::boolean, false) then return jsonb_build_object('allowed', true, 'on', false, 'why', 'Your district has not turned on help with drafts. Curriculum and Instruction can turn it on in Settings.'); end if;
  if not exists (select 1 from ai_internal_servers where org_id = current_org()) and not exists (select 1 from ai_district_keys where org_id = current_org()) then
    return jsonb_build_object('allowed', true, 'on', false, 'why', 'Your district turned this on, but it has not saved its own AI key or connected its own model server yet, so there is nothing to ask.'); end if;
  return jsonb_build_object('allowed', true, 'on', true);
end $$;

-- The names of everyone in a class taken out of a teacher's words, before the shared filter looks for the rest. A first name alone is
-- matched as it is spelled, since "will" and "grace" are words too; a full name, and the name of the student the feedback is for, any way.
-- Feedback is about children, so there every first name goes any way but those that are everyday words.
create function _draft_no_names(p_text text, p_class uuid, p_student uuid default null) returns text
language plpgsql stable security definer set search_path = public as $$
declare r record; out_ text := p_text;
begin
  for r in select w.n, w.loose from (select trim(x.n) n, bool_or(s.id = p_student or x.n ~ ' ' or p_student is not null and not lower(trim(x.n)) = any ('{will,may,grace,hope,faith,joy,mark,art,rose,drew,sky,april,june,august,summer,autumn,dawn,eve,pat,sue,bill,frank,jack,chase,hunter,miles,page,paige,king,young,brown,green,white,black,long,short,cook,baker,price,day,bell,wood,stone,hill,fields,rice,love,best,good,wise,rich,little,small}'::text[])) loose from class_enrollments e join students s on s.id = e.student, lateral (select unnest(array[s.first_name || ' ' || s.last_name, s.last_name || ', ' || s.first_name, s.first_name, s.last_name]) n) x where e.class = p_class group by trim(x.n)) w
            where length(w.n) > 1 order by length(w.n) desc loop
    out_ := regexp_replace(out_, '\m' || regexp_replace(r.n, '([^[:alnum:][:space:]])', '\\\1', 'g') || '\M', 'the student', case when r.loose then 'gi' else 'g' end);
  end loop;
  return out_;
end $$;

-- What the model may see for one ask, or why not. p_ask is what the teacher chose and typed; nothing of a student's is ever added.
create function teacher_draft_input(p_kind text, p_ask jsonb, p_vendor text, p_model text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ready jsonb := teacher_draft_ready(); c classes; a assignments; co courses; out_ jsonb; chk jsonb; cats text[] := '{}'; n int; rows_ jsonb; typed text; page_ text;
begin
  if not (ready ->> 'allowed')::boolean then return refuse('learning.draft.ask', ready ->> 'reason', p_kind); end if;
  if not (ready ->> 'on')::boolean then return jsonb_build_object('allowed', false, 'reason', ready ->> 'why'); end if;
  if coalesce(p_kind, '') not in ('quiz', 'rubric', 'feedback') or jsonb_typeof(p_ask) is distinct from 'object' then return jsonb_build_object('allowed', false, 'reason', 'Ask for a quiz, a rubric or feedback.'); end if;
  if p_kind = 'quiz' then
    select * into c from classes where id::text = p_ask ->> 'class';
  else
    select * into a from assignments where id::text = p_ask ->> 'assignment';
    select * into c from classes where id = a.class;
  end if;
  if c.id is null or not _teaches(c.id) then return refuse('learning.draft.ask', 'Only the class''s teachers ask for a draft.', p_kind); end if;
  if nullif(trim(coalesce(p_vendor, '')), '') is null or nullif(trim(coalesce(p_model, '')), '') is null then return jsonb_build_object('allowed', false, 'reason', 'There is no model to ask.'); end if;
  if (select count(*) from ai_use_log where person_id = me and action like 'teacher.%' and at > now() - interval '1 day') >= 60 then return jsonb_build_object('allowed', false, 'reason', 'That is 60 drafts in a day, which is the most. Try again tomorrow.'); end if;
  select * into co from courses where id = c.course;
  if p_kind = 'quiz' then
    n := least(greatest(case when p_ask ->> 'count' ~ '^[0-9]{1,3}$' then (p_ask ->> 'count')::int else 5 end, 1), 15);
    -- A page of this class by its id, or words the teacher pasted
    if p_ask ->> 'item' is not null then
      select i.title || E'\n' || coalesce(i.body, '') into page_ from class_items i where i.id::text = p_ask ->> 'item' and i.class = c.id and i.kind = 'page';
      if page_ is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a page of this class.'); end if;
    end if;
    page_ := left(concat_ws(E'\n\n', page_, nullif(trim(p_ask ->> 'text'), '')), 12000);
    out_ := jsonb_build_object('kind', 'quiz', 'count', n, 'grade', array_to_string(co.grade_levels, ', '), 'course', co.title, 'topic', _draft_no_names(left(trim(coalesce(p_ask ->> 'topic', '')), 300), c.id), 'text', _draft_no_names(page_, c.id),
      'kinds', coalesce((select jsonb_agg(k) from jsonb_array_elements_text(case when jsonb_typeof(p_ask -> 'kinds') = 'array' then p_ask -> 'kinds' else '[]' end) k where k in ('choice', 'multi', 'true_false', 'number', 'essay')), '["choice"]'),
      'teks', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'code', s.code, 'statement', s.statement) order by s.code), '[]') from (select * from standards where active and id::text in (select jsonb_array_elements_text(case when jsonb_typeof(p_ask -> 'teks') = 'array' then p_ask -> 'teks' else '[]' end)) order by code limit 6) s));
    if out_ ->> 'topic' = '' and out_ ->> 'text' = '' and out_ -> 'teks' = '[]' then return jsonb_build_object('allowed', false, 'reason', 'Write a topic, choose a TEKS, or give the words of your page.'); end if;
  elsif p_kind = 'rubric' then
    out_ := jsonb_build_object('kind', 'rubric', 'rows', least(greatest(case when p_ask ->> 'rows' ~ '^[0-9]$' then (p_ask ->> 'rows')::int else 4 end, 2), 6), 'grade', array_to_string(co.grade_levels, ', '), 'course', co.title,
      'title', _draft_no_names(a.title, c.id), 'instructions', _draft_no_names(left(coalesce(a.instructions, ''), 6000), c.id),
      'teks', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'code', s.code, 'statement', s.statement) order by s.code), '[]') from standards s where s.id = any (a.standards)));
  else
    if not exists (select 1 from class_enrollments where class = c.id and student::text = p_ask ->> 'student') then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t in this class.'); end if;
    -- The rows the teacher marked and the words they typed. Never the work, a file, a comment on it, a score or a name.
    select coalesce(jsonb_agg(jsonb_build_object('row', r ->> 'title', 'level', l ->> 'label', 'means', l ->> 'about') order by o), '[]') into rows_
      from jsonb_array_elements(coalesce(a.rubric, '[]')) with ordinality z(r, o), jsonb_array_elements(r -> 'levels') l where l ->> 'points' is not null and p_ask -> 'marks' ->> (r ->> 'id') ~ '^[0-9]{1,4}(\.[0-9]{1,2})?$' and (l ->> 'points')::numeric = (p_ask -> 'marks' ->> (r ->> 'id'))::numeric;
    typed := left(trim(coalesce(p_ask ->> 'words', '')), 2000);
    if rows_ = '[]' and typed = '' then return jsonb_build_object('allowed', false, 'reason', 'Mark the rubric or type a few words first. The draft is made from those, not from the student''s work.'); end if;
    out_ := jsonb_build_object('kind', 'feedback', 'grade', array_to_string(co.grade_levels, ', '), 'course', co.title, 'title', _draft_no_names(a.title, c.id), 'marks', rows_, 'words', _draft_no_names(typed, c.id, (p_ask ->> 'student')::uuid));
    cats := '{student_pii}';                                      -- about one student, though it names nobody: the district's rule on student information decides
  end if;
  chk := ai_check(p_vendor, p_model, 'drafting', 'teacher.' || p_kind, cats);
  if not (chk ->> 'allowed')::boolean then return jsonb_build_object('allowed', false, 'reason', 'Your district''s AI rules don''t allow this. ' || (select string_agg(x, ' ') from jsonb_array_elements_text(chk -> 'reasons') x)); end if;
  return jsonb_build_object('allowed', true, 'input', out_);
end $$;

-- A quiz that began as a draft by a model says so in its record, once its teacher has read and saved it
select pg_temp.swap('save_quiz(uuid,text,jsonb,jsonb,text,text,numeric,date,boolean,uuid)', $x$update assignments set kind = 'quiz' where id = aid;$x$, $x$update assignments set kind = 'quiz', ai_drafted = ai_drafted or coalesce((p_settings ->> 'ai_drafted')::boolean, false) where id = aid;$x$);

revoke all on function _draft_no_names(text, uuid, uuid) from public, anon, authenticated;
revoke all on function teacher_draft_ready(), teacher_draft_input(text, jsonb, text, text) from public, anon;
grant execute on function teacher_draft_ready(), teacher_draft_input(text, jsonb, text, text) to authenticated;
select _hand_functions_to_app();
