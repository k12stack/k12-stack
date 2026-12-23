-- 0376: a department makes its own form, and the answers stay here (docs/work-orders/2026-12-23-forms.md). Core, module `core`.
--
-- What was wrong, each checked on a copy of the demo before this file:
--   - no office could make a form: there was no table, function or screen for one, so a permission slip or an equipment
--     request went back to paper or to a form outside K12 Stack;
--   - a parent could sign a PDF one at a time (0204), and nobody could see who in a class had not answered;
--   - only five fixed kinds of request went to someone for approval (0211).
--
-- What is built. A form has versions. A version holds its questions, who may answer, its dates and who approves an answer. A second
-- person in the department approves a version; then it is sealed (SHA-256, and a trigger refuses edits) and every answer keeps
-- the version it answered. Staff answer in the Employee Stack, guardians in the family portal. An answer is never changed: a new one is
-- added beside it. What a family answers, and any answer to a form with a flagged question, is stored encrypted.
--
-- Who sees what. The department sees counts. A name of a student shows only to someone who may already see that student,
-- or to the teacher of the class the form went to. Opening one answer is logged. A small group's choices are not counted out loud.
-- Which adult may answer for a student is the parent-rights engine's answer (0070), the same rule transfers use (0374).
--
-- UNVERIFIED — LEGAL REVIEW REQUIRED: which consents a yes in the portal is enough for, whose yes counts when a student's adults
-- disagree, and any survey the law treats apart. So forms to families are off until the district turns them on, two adults who
-- disagree show as two answers and nothing decides between them, and students do not answer forms at all.
-- A yes here is a record of an answer, not a signature. Where a signature is needed, use Signatures (0204).

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0376: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.key, x.value::jsonb, x.basis, 'Parent portal', x.label, x.descr, x.vtype, 'department:student_services', x.lo, x.hi
  from organizations o, (values
  ('forms_to_families', 'false', 'District choice. Off until the district turns it on. UNVERIFIED — LEGAL REVIEW REQUIRED: which consents a yes in the portal is enough for.', 'Departments may send forms to families',
   'While this is on, a department or campus can send an approved form to guardians in the family portal. A yes there is a record of the answer, not a signature.', 'boolean', null::numeric, null::numeric),
  ('forms_small_group', '5', 'District choice.', 'Hide form results from groups smaller than',
   'Someone who may not see the students'' names sees how families chose only when at least this many have answered.', 'number', 2, 50)
  ) x(key, value, basis, label, descr, vtype, lo, hi)
on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.form_to_answer', 'core', 'A form is waiting for your answer', false, '{inapp,email}', 'A form to answer', '{unit} asks you to fill in "{title}".', '#/campus/forms?f={form}'),
  ('core.form_to_approve', 'core', 'A form is waiting for approval', false, '{inapp,email}', 'A form to approve', 'A form from {unit}, "{title}", needs a second person before it goes out.', '#/campus/forms?v={version}'),
  ('core.form_step', 'core', 'An answer is waiting for your approval', false, '{inapp,email}', 'An answer to approve', 'Someone filled in "{title}". It waits for your approval.', '#/campus/forms?a={answer}'),
  ('core.form_said', 'core', 'What happened to your form', false, '{inapp}', 'Your form: {said}', '"{title}": {said}.', '#/campus/forms')
on conflict (topic) do nothing;

-- ================================================================== the tables
create table forms (
  id uuid primary key default gen_random_uuid(), unit text not null, title text not null, live uuid,
  made_by uuid references people(id), made_at timestamptz not null default now(),
  closed_at timestamptz, closed_by uuid references people(id), told_at timestamptz
);
create table form_versions (
  id uuid primary key default gen_random_uuid(), form uuid not null references forms(id) on delete cascade, no int not null,
  status text not null default 'Draft' check (status in ('Draft', 'Waiting', 'Sent back', 'Approved', 'Replaced')),
  title text not null, intro text, audience text not null check (audience in ('staff', 'families', 'both')),
  consent text,                         -- the sentence a person says yes or no to, or null when the form asks for no yes
  many boolean not null default false,  -- false: one answer each (a change is a new answer); true: as many as they need
  opens_on date, closes_on date, staff_to jsonb not null default '{}', family_to jsonb not null default '{}',
  classes uuid[] not null default '{}',  -- real ids, so a private copy of the demo points at its own classes
 
  route text[] not null default '{}' check (cardinality(route) <= 2 and route <@ array['supervisor', 'principal', 'department_head']),
  asks int not null default 1,          -- the version these words and questions date from: an answer counts while they are the same
  sections jsonb not null default '[]', flags jsonb not null default '[]', sha256 text,
  made_by uuid references people(id), made_at timestamptz not null default now(),
  decided_by uuid references people(id), decided_at timestamptz, note text, unique (form, no), check (closes_on >= opens_on)
);
alter table forms add constraint forms_live_fkey foreign key (live) references form_versions(id) deferrable initially deferred;
create table form_answers (
  id uuid primary key default gen_random_uuid(), seq bigint generated by default as identity,
  form uuid not null references forms(id), version uuid not null references form_versions(id),
  person uuid references people(id), guardian uuid references guardians(id), student uuid references students(id),
  says boolean, answers jsonb, answers_enc bytea, replaces uuid references form_answers(id), how text, entered_by uuid references people(id),
  status text not null default 'Received' check (status in ('Received', 'Waiting', 'Approved', 'Sent back')),
  at timestamptz not null default now(), check ((person is null) = (guardian is not null and student is not null))
);
create table form_steps (
  id uuid primary key default gen_random_uuid(), answer uuid not null references form_answers(id) on delete cascade, step int not null,
  role text not null, person uuid not null references people(id),
  status text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Sent back')), note text, decided_by uuid references people(id), decided_at timestamptz,
  unique (answer, step)
);
select _org_table('forms'), _org_table('form_versions'), _org_table('form_answers'), _org_table('form_steps');
select _legal_hold_guard_on('forms'), _legal_hold_guard_on('form_versions'), _legal_hold_guard_on('form_answers'), _legal_hold_guard_on('form_steps');
create index on form_versions (form); create index on form_versions (status) where status = 'Waiting';
create index on form_answers (form, student); create index on form_answers (form, person); create index on form_answers (guardian);
create unique index form_answers_replaces on form_answers (org_id, replaces) where replaces is not null;
create index on form_steps (person) where status = 'Waiting';
revoke all on forms, form_versions, form_answers, form_steps from anon, authenticated;   -- read through the functions below
insert into sis_fields (tbl, col, class, label, mask) values ('form_answers', 'answers_enc', 'high', 'What a family answered on a form', 'hidden') on conflict do nothing;
do $$ begin
  perform pg_temp.swap('_sis_encrypted_columns()', $x$('ai_internal_servers', 'key_cipher')$x$, $x$('ai_internal_servers', 'key_cipher'), ('form_answers', 'answers_enc')$x$);
end $$;

-- An approved version is sealed: only its status moves on. An answer is never edited: only its place in the approval moves.
create function _form_sealed() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_table_name = 'form_versions' then
    if old.status in ('Approved', 'Replaced') and (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status') then
      raise exception 'An approved form is sealed. Make a new version.'; end if;
  elsif (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status') then
    raise exception 'An answer is never changed. Add a new one.';
  end if;
  return new;
end $$;
create trigger form_versions_sealed before update on form_versions for each row execute function _form_sealed();
create trigger form_answers_sealed before update on form_answers for each row execute function _form_sealed();

-- ================================================================== the questions
-- What no form may ask for, and what the approver must look at. Words, not a judgement: the approver reads the question.
create function _form_refused(p text) returns text language sql immutable set search_path = public as $$
  select case
    when p ~* '(social security|\mssn\M|\msoc\.? sec|seguro social)' then 'a Social Security number'
    when p ~* '(bank account|routing number|account and routing|direct deposit (account|number)|checking account|savings account|cuenta bancaria)' then 'a bank account'
    when p ~* '((credit|debit|payment)[ -]?card|card number|\mcvv\M|\mcvc\M|n[uú]mero de tarjeta)' then 'a card number'
    when p ~* '(password|passcode|pass word|contrase[nñ]a|\mpin (number|code)\M|\myour pin\M)' then 'a password' end
$$;
create function _form_flag(p text) returns text language sql immutable set search_path = public as $$
  select case
    when p ~* '(medic|allerg|health|illness|diagnos|disabil|doctor|\minsulin|asthma|seizure|pregnan|mental|counsel|therap|injur|vaccin|immuniz|alergia|salud|enfermedad)' then 'Health'
    when p ~* '(immigra|citizen|\mvisa\M|country of (birth|origin)|born in|undocumented|\mgreen card|passport|inmigra|ciudadan)' then 'Immigration'
    when p ~* '(religio|church|faith|politic|\mvote|sexual|gender|\mrace\M|racial|ethnic|\mtribe|religi)' then 'Beliefs or identity'
    when p ~* '(income|salary|\mdebt|bankrupt|welfare|food stamps|\msnap\M|ingresos)' then 'Money'
    when p ~* '(arrest|convict|criminal|probation|custody|court order|divorce|abuse|homeless|foster)' then 'Legal or family matters'
    when p ~* '(home address|date of birth|birth ?date|driver.?s licen)' then 'Private details' end
$$;

-- What is wrong with a form's questions, or null
create function _form_problem(p_sections jsonb, p_audience text) returns text
language plpgsql immutable set search_path = public as $$
declare s jsonb; q jsonb; before jsonb := '{}'; n int := 0; t text; bad text; k text; x jsonb; ch jsonb;
begin
  if jsonb_typeof(p_sections) is distinct from 'array' or jsonb_array_length(p_sections) = 0 then return 'Add a section with at least one question.'; end if;
  if jsonb_array_length(p_sections) > 20 then return 'Use 20 sections or fewer.'; end if;
  for s in select e from jsonb_array_elements(p_sections) e loop
    if jsonb_typeof(s -> 'questions') is distinct from 'array' then return 'Each section needs its list of questions.'; end if;
    for q in select e from jsonb_array_elements(s -> 'questions') e loop
      n := n + 1; t := trim(coalesce(q ->> 'label', '')); k := q ->> 'id'; ch := coalesce(q -> 'choices', '[]');
      if n > 60 then return 'Use 60 questions or fewer.'; end if;
      if t = '' then return format('Question %s has no words.', n); end if;
      if length(t) > 300 or length(coalesce(q ->> 'help', '')) > 600 then return format('Shorten question %s or its help.', n); end if;
      if coalesce(k, '') !~ '^[a-z0-9_]{1,40}$' or before ? k then return format('Question %s needs its own id.', n); end if;
      if coalesce(q ->> 'kind', '') not in ('short', 'long', 'choice', 'date', 'number', 'yesno', 'file') then return format('Choose what kind of answer question %s takes.', n); end if;
      if q ->> 'kind' = 'file' and p_audience <> 'staff' then return 'A family can''t attach a file in the portal yet. Leave the file question out, or ask staff only.'; end if;
      if q ->> 'kind' = 'choice' and (jsonb_typeof(ch) <> 'array' or jsonb_array_length(ch) not between 2 and 30 or exists (select 1 from jsonb_array_elements_text(ch) c where trim(c) = '' or length(c) > 120)
           or (select count(distinct c) from jsonb_array_elements_text(ch) c) <> jsonb_array_length(ch)) then return format('Question %s needs 2 to 30 different choices.', n); end if;
      bad := _form_refused(concat_ws(' ', t, q ->> 'help', (select string_agg(c, ' ') from jsonb_array_elements_text(case when jsonb_typeof(ch) = 'array' then ch else '[]' end) c)));
      if bad is not null then return format('Question %s asks for %s. A form never collects that.', n, bad); end if;
      x := q -> 'show_if';
      if x is not null and x <> 'null'::jsonb then
        if not before ? coalesce(x ->> 'q', '') then return format('Question %s depends on a question that comes after it or isn''t there.', n); end if;
        if not (before -> (x ->> 'q')) ? coalesce(x ->> 'is', '') then return format('Question %s depends on an answer that isn''t one of the choices.', n); end if;
      end if;
      before := before || jsonb_build_object(k, case q ->> 'kind' when 'choice' then ch when 'yesno' then '["Yes", "No"]'::jsonb else '[]'::jsonb end);
    end loop;
  end loop;
  return case when n = 0 then 'Add at least one question.' end;
end $$;
create function _form_flags(p_sections jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', q ->> 'id', 'label', q ->> 'label', 'why', f)), '[]')
    from jsonb_array_elements(p_sections) s, jsonb_array_elements(s -> 'questions') q,
         _form_flag(concat_ws(' ', q ->> 'label', q ->> 'help', (select string_agg(c, ' ') from jsonb_array_elements_text(coalesce(q -> 'choices', '[]')) c))) f
   where f is not null
$$;
-- The answers that count: only questions that show, each in its own kind. {reason} or {answers}
create function _form_clean(p_sections jsonb, p_answers jsonb) returns jsonb
language plpgsql immutable set search_path = public as $$
declare q jsonb; out_ jsonb := '{}'; v text; k text; x jsonb;
begin
  for q in select e.q from jsonb_array_elements(p_sections) with ordinality s(s, o), jsonb_array_elements(s.s -> 'questions') with ordinality e(q, o) order by s.o, e.o loop
    k := q ->> 'id'; x := q -> 'show_if';
    if x is not null and x <> 'null'::jsonb and (out_ ->> (x ->> 'q')) is distinct from (x ->> 'is') then continue; end if;
    if q ->> 'kind' = 'file' then
      if jsonb_typeof(p_answers -> k) = 'object' then out_ := out_ || jsonb_build_object(k, p_answers -> k); continue; end if;
      v := null;
    else v := nullif(trim(coalesce(p_answers ->> k, '')), ''); end if;
    if v is null then
      if coalesce((q ->> 'required')::boolean, false) then return jsonb_build_object('reason', format('Answer "%s".', q ->> 'label')); end if;
      continue;
    end if;
    if q ->> 'kind' in ('short', 'long') then
      v := left(v, case when q ->> 'kind' = 'short' then 300 else 4000 end);
      if v ~ '\m\d{3}-\d{2}-\d{4}\M' or regexp_replace(v, '(\d)[ -](?=\d)', '\1', 'g') ~ '\m\d{13,19}\M' then
        return jsonb_build_object('reason', format('Take the Social Security or card number out of "%s". A form never collects that.', q ->> 'label')); end if;
    elsif q ->> 'kind' = 'choice' and not (q -> 'choices') ? v then return jsonb_build_object('reason', format('Choose one of the answers to "%s".', q ->> 'label'));
    elsif q ->> 'kind' = 'yesno' and v not in ('Yes', 'No') then return jsonb_build_object('reason', format('Answer yes or no to "%s".', q ->> 'label'));
    elsif q ->> 'kind' = 'number' and v !~ '^-?\d{1,12}(\.\d{1,4})?$' then return jsonb_build_object('reason', format('Enter a number for "%s".', q ->> 'label'));
    elsif q ->> 'kind' = 'date' then
      begin if v !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'no'; end if; v := v::date::text;
      exception when others then return jsonb_build_object('reason', format('Enter a date for "%s".', q ->> 'label')); end;
    end if;
    out_ := out_ || jsonb_build_object(k, v);
  end loop;
  return jsonb_build_object('answers', out_);
end $$;

-- ================================================================== who
-- Whoever works in a department makes its forms. Not a substitute or an aide, and a chief for the departments under them.
create function _form_builder(p_person uuid, p_unit text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and active and level between 1 and 4) and (chief_over(p_person, p_unit)
    or exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and a.department_id = p_unit and assignment_active(a) and r.base not in ('Substitute', 'Instructional Aide')))
$$;
-- A form that exists is changed, sent, closed and reminded by whoever wrote it, or by someone above a clerk or teacher there
create function _form_runs(p_person uuid, f forms) returns boolean
language sql stable security definer set search_path = public as $$
  select _form_builder(p_person, f.unit) and (f.made_by = p_person or person_rank(p_person, f.unit) >= 2 or chief_over(p_person, f.unit) or exists (select 1 from form_versions v where v.form = f.id and v.made_by = p_person))
$$;
-- A second person: a Manager or above there (at a campus the principal or an assistant principal), or the chief. Never who made it.
create function _form_second(p_person uuid, v form_versions) returns boolean
language sql stable security definer set search_path = public as $$
  select v.status = 'Waiting' and p_person is not null and p_person is distinct from v.made_by
    and p_person is distinct from (select made_by from forms where id = v.form)
    and exists (select 1 from forms f where f.id = v.form and (person_rank(p_person, f.unit) >= 3 or chief_over(p_person, f.unit)))
$$;
create function _form_campus(p_unit text) returns uuid language sql stable security definer set search_path = public as $$
  select location from org_units where id = p_unit and kind = 'campus'
$$;
create function _form_open_now(f forms, v form_versions) returns boolean language sql stable security definer set search_path = public as $$
  select v.status = 'Approved' and f.closed_at is null and _access_today() between coalesce(v.opens_on, '-infinity') and coalesce(v.closes_on, 'infinity')
$$;
create function _form_for_staff(v form_versions, p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select v.audience <> 'families' and exists (select 1 from people p where p.id = p_person and p.active and p.level between 1 and 5) and _access_state(p_person) is distinct from 'ended'
    and (coalesce((v.staff_to ->> 'everyone')::boolean, false) or (
      (jsonb_array_length(coalesce(v.staff_to -> 'units', '[]')) = 0 or exists (select 1 from role_assignments a where a.person_id = p_person and assignment_active(a) and v.staff_to -> 'units' ? a.department_id)
        or exists (select 1 from org_units u where u.kind = 'campus' and v.staff_to -> 'units' ? u.id and u.location = campus_of(p_person)))
      and (jsonb_array_length(coalesce(v.staff_to -> 'jobs', '[]')) = 0 or exists (select 1 from role_assignments a where a.person_id = p_person and assignment_active(a) and v.staff_to -> 'jobs' ? a.role
        and (jsonb_array_length(coalesce(v.staff_to -> 'units', '[]')) = 0 or v.staff_to -> 'units' ? a.department_id)))
      and jsonb_array_length(coalesce(v.staff_to -> 'units', '[]')) + jsonb_array_length(coalesce(v.staff_to -> 'jobs', '[]')) > 0))
$$;
create function _form_families(v form_versions) returns jsonb language sql immutable set search_path = public as $$ select v.family_to || jsonb_build_object('classes', to_jsonb(v.classes)) $$;
-- The students a family form is about: enrolled now, at the campuses, and in the grades or classes it names
create function _form_students(v form_versions) returns table (id uuid, first_name text, last_name text, grade text, campus uuid)
language sql stable security definer set search_path = public as $$
  select s.id, s.first_name, s.last_name, s.grade, s.campus from students s
   where v.audience <> 'staff' and s.status = 'enrolled'
     and exists (select 1 from org_units u where u.kind = 'campus' and u.location = s.campus and v.family_to -> 'campuses' ? u.id)
     and (jsonb_array_length(coalesce(v.family_to -> 'grades', '[]')) = 0 or v.family_to -> 'grades' ? s.grade)
     and (cardinality(v.classes) = 0 or exists (select 1 from class_enrollments e where e.student = s.id and e.class = any (v.classes)
            and current_date >= e.starts_on and (e.ends_on is null or e.ends_on >= current_date)))
$$;
-- May this person see this student's name on a form? Someone who may already see the student, or the teacher of a class it went to.
create function _form_sees(p_person uuid, v form_versions, p_student uuid, p_campus uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select has_capability(p_person, 'campus.students.view') and p_campus = any (student_campus_scope(p_person))
    or exists (select 1 from class_enrollments e where e.student = p_student and e.class = any (v.classes) and (e.ends_on is null or e.ends_on >= current_date) and _teaches(e.class, p_person))
$$;
-- The department's side: who may read staff answers, and who may read a flagged one
create function _form_reads(f forms) returns boolean language sql stable security definer set search_path = public as $$
  select f.made_by = current_person_id() or person_rank(current_person_id(), f.unit) >= 2 or chief_over(current_person_id(), f.unit) or coalesce(reads_all(), false)
$$;
create function _form_reads_flagged(f forms, p_answer uuid) returns boolean language sql stable security definer set search_path = public as $$
  select f.made_by = current_person_id() or person_rank(current_person_id(), f.unit) >= 3 or chief_over(current_person_id(), f.unit) or coalesce(reads_all('health'), false)
    or exists (select 1 from form_steps s where s.answer = p_answer and s.person = current_person_id())
$$;
create function _form_is_adult(p_person uuid, p_guardian uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from guardians g join people p on p.id = p_person where g.id = p_guardian and (g.auth_user_id = p.auth_user_id or lower(g.email) = lower(p.email)))
$$;
-- Who approves an answer in a role. If that is nobody, or the person who answered, it goes up the org chart.
create function _form_approver(p_role text, p_unit text, p_person uuid, p_guardian uuid, p_student uuid) returns uuid
language plpgsql stable security definer set search_path = public as $$
declare who uuid; u text; i int := 0;
begin
  u := case when p_role = 'department_head' then p_unit
            when p_student is not null then (select o.id from org_units o join students s on s.campus = o.location where s.id = p_student and o.kind = 'campus')
            else coalesce((select a.department_id from role_assignments a join org_units o on o.id = a.department_id where a.person_id = p_person and assignment_active(a) order by (o.kind = 'campus') = (p_role = 'principal') desc, a.starts limit 1),
                          (select id from org_units where kind = 'campus' and location = campus_of(p_person))) end;
  if p_role = 'supervisor' then
    who := coalesce((select a.supervisor from role_assignments a where a.person_id = p_person and a.supervisor is not null and assignment_active(a) order by a.starts limit 1), hr_supervisor(p_person));
  end if;
  loop
    if who is not null and who <> coalesce(p_person, '00000000-0000-0000-0000-000000000000') and _access_state(who) is null and exists (select 1 from people where id = who and active)
       and not _form_is_adult(who, p_guardian) then return who; end if;
    i := i + 1; if u is null or i > 6 then exit; end if;
    who := coalesce((select head_person from org_units where id = u),
      (select a.person_id from role_assignments a join roles r on r.name = a.role where a.department_id = u and assignment_active(a) and r.base in ('Director', 'Principal') order by a.starts, a.person_id limit 1));
    u := (select reports_to from org_units where id = u);
  end loop;
  return null;
end $$;
create function _form_unit_name(p_unit text) returns text language sql stable security definer set search_path = public as $$ select name from org_units where id = p_unit $$;

-- ================================================================== making a form
create function form_choices(p_unit text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); loc uuid := _form_campus(p_unit); own boolean;
begin
  if not coalesce(_form_builder(me, p_unit), false) then return jsonb_build_object('allowed', false, 'reason', 'Making forms for that department isn''t part of your role.'); end if;
  own := loc is not null and not (has_capability(me, 'campus.students.view') and loc = any (student_campus_scope(me)));   -- a teacher asks their own classes
  return jsonb_build_object('allowed', true, 'families_on', coalesce((_setting('forms_to_families') #>> '{}')::boolean, false), 'own_classes_only', own,
    'units', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'kind', kind) order by kind, name), '[]') from org_units where kind in ('department', 'campus')),
    'jobs', (select coalesce(jsonb_agg(distinct a.role), '[]') from role_assignments a where assignment_active(a)),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name) order by name), '[]') from org_units where kind = 'campus' and location is not null and (loc is null or id = p_unit)),
    'grades', (select coalesce(jsonb_agg(distinct s.grade), '[]') from students s where s.status = 'enrolled' and s.grade is not null and (loc is null or s.campus = loc)),
    'classes', case when loc is null then '[]'::jsonb else (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name) order by c.name), '[]') from classes c where c.campus = loc and (not own or _teaches(c.id, me))) end);
end $$;

create function _form_who_problem(p_unit text, p_audience text, p_staff jsonb, p_family jsonb, p_route text[], p_me uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare o jsonb;
begin
  if p_audience <> 'families' and not coalesce((p_staff ->> 'everyone')::boolean, false) and jsonb_array_length(coalesce(p_staff -> 'units', '[]')) + jsonb_array_length(coalesce(p_staff -> 'jobs', '[]')) = 0 then
    return 'Choose which staff may answer.'; end if;
  if exists (select 1 from jsonb_array_elements_text(coalesce(p_staff -> 'units', '[]')) x where not exists (select 1 from org_units where id = x and kind in ('department', 'campus')))
     or exists (select 1 from jsonb_array_elements_text(coalesce(p_staff -> 'jobs', '[]')) x where not exists (select 1 from roles where name = x)) then return 'Choose departments, campuses and jobs from the list.'; end if;
  if p_audience = 'staff' then return null; end if;
  o := form_choices(p_unit);
  if not (o ->> 'families_on')::boolean then return 'Your district hasn''t turned on forms to families. The Director of Student Services does that in Settings.'; end if;
  if jsonb_array_length(coalesce(p_family -> 'campuses', '[]')) = 0 then return 'Choose the campuses whose families you are asking.'; end if;
  if exists (select 1 from jsonb_array_elements_text(p_family -> 'campuses') x where not exists (select 1 from jsonb_array_elements(o -> 'campuses') c where c ->> 'id' = x)) then return 'A campus asks only its own families.'; end if;
  if exists (select 1 from jsonb_array_elements_text(coalesce(p_family -> 'classes', '[]')) x where not exists (select 1 from jsonb_array_elements(o -> 'classes') c where c ->> 'id' = x)) then return 'Choose classes from the list.'; end if;
  if (o ->> 'own_classes_only')::boolean and jsonb_array_length(coalesce(p_family -> 'classes', '[]')) = 0 then return 'Choose which of your classes to ask.'; end if;
  if 'supervisor' = any (p_route) then return 'A family has no supervisor here. Choose the principal or the department head.'; end if;
  return null;
end $$;

create function save_form(p_version uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); v form_versions; f forms; aud text := coalesce(p ->> 'audience', 'staff'); secs jsonb := coalesce(p -> 'sections', '[]'); why text; u text; o date; c date;
        rt text[] := coalesce((select array_agg(x) from jsonb_array_elements_text(coalesce(p -> 'route', '[]')) x), '{}');
begin
  if p_version is not null then
    select * into v from form_versions where id = p_version; select * into f from forms where id = v.form; u := f.unit;
  else u := p ->> 'unit'; end if;
  if not coalesce(_form_builder(me, u), false) or (p_version is not null and f.id is null) then return refuse('core.form.save', 'Making forms for that department isn''t part of your role.', u); end if;
  if f.id is not null and not coalesce(_form_runs(me, f), false) then return refuse('core.form.save', 'Someone else wrote this form. Ask them, or the office, to change it.', p_version::text); end if;
  if v.status = 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'This version is waiting for approval. Ask for it to be sent back to change it.'); end if;
  if v.status = 'Replaced' then return jsonb_build_object('allowed', false, 'reason', 'A newer version replaced this one. Change that one.'); end if;
  if coalesce(trim(p ->> 'title'), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the form a title.'); end if;
  if aud not in ('staff', 'families', 'both') then return jsonb_build_object('allowed', false, 'reason', 'Choose who may answer.'); end if;
  if cardinality(rt) > 2 or not rt <@ array['supervisor', 'principal', 'department_head'] or (cardinality(rt) = 2 and rt[1] = rt[2]) then return jsonb_build_object('allowed', false, 'reason', 'An answer goes to one or two people, each in a different role.'); end if;
  begin o := nullif(p ->> 'opens_on', '')::date; c := nullif(p ->> 'closes_on', '')::date; exception when others then return jsonb_build_object('allowed', false, 'reason', 'Check the dates.'); end;
  if c < o then return jsonb_build_object('allowed', false, 'reason', 'The form closes before it opens.'); end if;
  why := coalesce(case when _form_refused(concat_ws(' ', p ->> 'title', p ->> 'consent')) is not null then format('This asks for %s. A form never collects that.', _form_refused(concat_ws(' ', p ->> 'title', p ->> 'consent'))) end,
    case when not (coalesce(trim(p ->> 'consent'), '') <> '' and coalesce(jsonb_array_length(secs), 0) = 0) then _form_problem(secs, aud) end, _form_who_problem(u, aud, p -> 'staff_to', p -> 'family_to', rt, me));
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if f.id is null then insert into forms (unit, title, made_by) values (u, left(trim(p ->> 'title'), 160), me) returning * into f; end if;
  if v.id is null or v.status = 'Approved' then
    if exists (select 1 from form_versions where form = f.id and status in ('Draft', 'Waiting', 'Sent back')) then return jsonb_build_object('allowed', false, 'reason', 'A newer version is already being written. Change that one.'); end if;
    insert into form_versions (form, no, title, audience, made_by) values (f.id, coalesce((select max(no) from form_versions where form = f.id), 0) + 1, 'x', aud, me) returning * into v;
  end if;
  update form_versions set status = 'Draft', title = left(trim(p ->> 'title'), 160), intro = left(nullif(trim(p ->> 'intro'), ''), 4000), audience = aud, consent = left(nullif(trim(p ->> 'consent'), ''), 1000),
    many = coalesce((p ->> 'many')::boolean, false), opens_on = o, closes_on = c, staff_to = coalesce(p -> 'staff_to', '{}'), family_to = coalesce(p -> 'family_to', '{}') - 'classes',
    classes = case when aud = 'staff' then '{}' else coalesce((select array_agg(x::uuid) from jsonb_array_elements_text(coalesce(p -> 'family_to' -> 'classes', '[]')) x), '{}') end,
    route = rt, sections = secs, flags = _form_flags(secs), made_by = me, made_at = now() where id = v.id returning * into v;
  if f.live is null then update forms set title = v.title where id = f.id; end if;
  perform write_audit('core.form.save', 'Allowed', format('%s version %s', f.id, v.no));
  return jsonb_build_object('allowed', true, 'form', f.id, 'version', v.id, 'no', v.no, 'flags', v.flags);
end $$;

create function submit_form(p_version uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v form_versions; f forms; me uuid := current_person_id(); why text; n int;
begin
  select * into v from form_versions where id = p_version for update; select * into f from forms where id = v.form;
  if f.id is null or not coalesce(_form_runs(me, f), false) then return refuse('core.form.submit', 'That form isn''t yours to send.', p_version::text); end if;
  if v.status not in ('Draft', 'Sent back') then return jsonb_build_object('allowed', false, 'reason', 'That version has already been sent.'); end if;
  why := _form_who_problem(f.unit, v.audience, v.staff_to, _form_families(v), v.route, me);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if v.closes_on < _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The closing day has passed. Change the dates first.'); end if;
  update form_versions set status = 'Waiting', made_by = me, note = null where id = v.id returning * into v;
  perform notify(p.id, 'core.form_to_approve', jsonb_build_object('unit', _form_unit_name(f.unit), 'title', v.title, 'version', v.id), null)
    from (select distinct a.person_id id from role_assignments a where a.department_id = f.unit and assignment_active(a) union select chief_head_over(f.unit)) p where p.id is not null and _form_second(p.id, v)
      and (person_rank(p.id, f.unit) >= 3 or not exists (select 1 from role_assignments a where a.department_id = f.unit and assignment_active(a) and _form_second(a.person_id, v)));
  get diagnostics n = row_count;
  perform write_audit('core.form.submit', 'Allowed', p_version::text);
  return jsonb_build_object('allowed', true, 'told', n);
end $$;

-- Who is asked, told once when the form goes out and again when someone presses Remind
create function _form_tell(p_form uuid) returns int
language plpgsql security definer set search_path = public as $$
declare f forms; v form_versions; n int := 0; m int := 0;
begin
  select * into f from forms where id = p_form; select * into v from form_versions where id = f.live;
  if v.id is null or not _form_open_now(f, v) or v.many then return 0; end if;
  if v.audience <> 'families' then
    perform notify(p.id, 'core.form_to_answer', jsonb_build_object('unit', _form_unit_name(f.unit), 'title', v.title, 'form', f.id), null) from people p
      where p.active and p.id is distinct from f.made_by and _form_for_staff(v, p.id) and not exists (select 1 from form_answers a join form_versions av on av.id = a.version where a.form = f.id and a.person = p.id and av.asks = v.asks);
    get diagnostics n = row_count;
  end if;
  if v.audience <> 'staff' then
    -- No student, no title: anyone may open that mailbox
    perform _queue_email('family:form', null, x.hints ->> 'email', x.hints ->> 'name', 'A form from your school is waiting', E'Your school or district has a form for you to read and answer. Sign in to the family portal to open it.', _portal_link('family', null), 'Open the family portal')
      from (select distinct on (a.person) a.person, a.channel_hints hints from student_guardians_audience(jsonb_build_object('students',
              (select coalesce(jsonb_agg(s.id), '[]') from _form_students(v) s where not exists (select 1 from form_answers w join form_versions wv on wv.id = w.version where w.form = f.id and w.student = s.id and wv.asks = v.asks)))) a) x;
    get diagnostics m = row_count;
  end if;
  update forms set told_at = now() where id = f.id;
  return n + m;
end $$;

create function decide_form(p_version uuid, p_approve boolean, p_note text default null, p_read_flags boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v form_versions; f forms; me uuid := current_person_id(); n int := 0;
begin
  select * into v from form_versions where id = p_version for update; select * into f from forms where id = v.form;
  if v.id is null or not coalesce(_form_second(me, v), false) then
    return refuse('core.form.decide', case when v.made_by = me or f.made_by = me then 'You wrote this form. Someone else approves it.' else 'Approving that form isn''t part of your role.' end, p_version::text); end if;
  if not p_approve and coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what to change.'); end if;
  if p_approve and jsonb_array_length(v.flags) > 0 and not coalesce(p_read_flags, false) then
    return jsonb_build_object('allowed', false, 'reason', 'Some questions ask for private facts. Read them and say you did before you approve.'); end if;
  if p_approve then
    -- New words or questions ask everyone again: a yes to one sentence is not a yes to another. New dates or people don't.
    update form_versions x set asks = coalesce((select o.asks from form_versions o where o.id = f.live and (o.consent, o.intro, o.sections) is not distinct from (x.consent, x.intro, x.sections)), x.no) where x.id = v.id;
    update form_versions set status = 'Replaced' where form = f.id and status = 'Approved';
    update form_versions set status = 'Approved', decided_by = me, decided_at = now(), note = left(nullif(trim(p_note), ''), 1000),
      sha256 = encode(sha256(convert_to(jsonb_build_object('title', title, 'intro', intro, 'consent', consent, 'audience', audience, 'many', many, 'opens', opens_on, 'closes', closes_on, 'staff', staff_to, 'families', family_to, 'classes', classes, 'route', route, 'sections', sections)::text, 'UTF8')), 'hex')
      where id = v.id returning * into v;
    update forms set live = v.id, title = v.title, closed_at = null, closed_by = null where id = f.id;
    perform _publish('core.form.approved', jsonb_build_object('form', f.id, 'version', v.id, 'unit', f.unit, 'audience', v.audience), null);
    n := _form_tell(f.id);
  else update form_versions set status = 'Sent back', decided_by = me, decided_at = now(), note = left(trim(p_note), 1000) where id = v.id; end if;
  if v.made_by is not null then perform notify(v.made_by, 'core.form_said', jsonb_build_object('title', v.title, 'said', case when p_approve then 'approved' else 'sent back with a note' end), null); end if;
  perform write_audit('core.form.decide', 'Allowed', format('%s %s', p_version, case when p_approve then 'approved' else 'sent back' end));
  return jsonb_build_object('allowed', true, 'told', n);
end $$;

create function close_form(p_form uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f forms;
begin
  select * into f from forms where id = p_form;
  if f.id is null or not coalesce(_form_runs(current_person_id(), f), false) then return refuse('core.form.close', 'That form isn''t yours to close.', p_form::text); end if;
  update forms set closed_at = now(), closed_by = current_person_id() where id = p_form and closed_at is null;
  perform write_audit('core.form.close', 'Allowed', p_form::text);
  return jsonb_build_object('allowed', true);
end $$;
create function remind_form(p_form uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f forms; v form_versions; n int;
begin
  select * into f from forms where id = p_form for update; select * into v from form_versions where id = f.live;
  if f.id is null or not coalesce(_form_runs(current_person_id(), f), false) then return refuse('core.form.remind', 'That form isn''t yours to send again.', p_form::text); end if;
  if v.id is null or not _form_open_now(f, v) then return jsonb_build_object('allowed', false, 'reason', 'The form isn''t open.'); end if;
  if v.many then return jsonb_build_object('allowed', false, 'reason', 'People fill in this form when they need it, so nobody is late.'); end if;
  if f.told_at > now() - interval '20 hours' then return jsonb_build_object('allowed', false, 'reason', 'People were told less than a day ago. Try again tomorrow.'); end if;
  n := _form_tell(f.id);
  perform write_audit('core.form.remind', 'Allowed', format('%s: %s told', p_form, n));
  return jsonb_build_object('allowed', true, 'told', n);
end $$;

-- ================================================================== answering
-- The newest answer to the words the form has now
create function _form_last(p_form uuid, p_person uuid, p_guardian uuid, p_student uuid) returns form_answers
language sql stable security definer set search_path = public as $$
  select a.* from form_answers a join form_versions v on v.id = a.version join forms f on f.id = a.form join form_versions l on l.id = f.live
   where a.form = p_form and v.asks = l.asks and a.person is not distinct from p_person and a.guardian is not distinct from p_guardian and a.student is not distinct from p_student order by a.seq desc limit 1
$$;
create function _form_take(f forms, v form_versions, p_person uuid, p_guardian uuid, p_student uuid, p_answers jsonb, p_says boolean, p_replaces uuid, p_how text, p_by uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c jsonb; was form_answers; a form_answers; r text; who uuid; steps uuid[] := '{}'; roles_ text[] := '{}'; i int; private boolean := p_guardian is not null or jsonb_array_length(v.flags) > 0; k text; d jsonb;
begin
  if v.consent is not null and p_says is null then return jsonb_build_object('allowed', false, 'reason', 'Say yes or no first.'); end if;
  if v.many and p_replaces is not null then select * into was from form_answers where id = p_replaces;
    if was.id is null or was.form <> f.id or was.person is distinct from p_person or was.guardian is distinct from p_guardian or was.student is distinct from p_student or was.status <> 'Sent back'
       or exists (select 1 from form_answers x where x.replaces = was.id) then return jsonb_build_object('allowed', false, 'reason', 'That answer can''t be sent again. Start a new one.'); end if;
  elsif not v.many then was := _form_last(f.id, p_person, p_guardian, p_student); end if;
  if p_by is not null or (v.consent is not null and p_says is false) then c := jsonb_build_object('answers', '{}'::jsonb);   -- a no needs no more questions, and a paper is on file in the office
  else c := _form_clean(v.sections, coalesce(p_answers, '{}')); end if;
  if c ? 'reason' then return c || jsonb_build_object('allowed', false); end if;
  c := c -> 'answers';
  for k in select e.key from jsonb_each(c) e where jsonb_typeof(e.value) = 'object' loop   -- a file staff attached becomes a document
    d := _uploaded_doc(c -> k, format('%s: attached file', v.title), 'Form answer', jsonb_build_array(jsonb_build_object('kind', 'form', 'id', f.id)));
    if d is null or not (d ->> 'allowed')::boolean then return coalesce(d, jsonb_build_object('allowed', false, 'reason', 'Attach the file again.')); end if;
    c := c || jsonb_build_object(k, jsonb_build_object('document', d -> 'id', 'name', left(coalesce(c -> k ->> 'name', 'File'), 160)));
  end loop;
  if not (v.consent is not null and p_says is false) then
    foreach r in array v.route loop
      who := _form_approver(r, f.unit, p_person, p_guardian, p_student);
      if who is null then return jsonb_build_object('allowed', false, 'reason', 'Nobody is set up to approve this form. Tell ' || coalesce(_form_unit_name(f.unit), 'the department') || '.'); end if;
      if not who = any (steps) then steps := steps || who; roles_ := roles_ || r; end if;   -- one person in both roles decides once
    end loop;
  end if;
  insert into form_answers (form, version, person, guardian, student, says, answers, answers_enc, replaces, how, entered_by, status)
    values (f.id, v.id, p_person, p_guardian, p_student, p_says, case when not private then c end, case when private then sis_encrypt(c::text) end, was.id, p_how, p_by, case when cardinality(steps) > 0 then 'Waiting' else 'Received' end) returning * into a;
  for i in 1 .. cardinality(steps) loop insert into form_steps (answer, step, role, person) values (a.id, i, roles_[i], steps[i]); end loop;
  if cardinality(steps) > 0 then perform notify(steps[1], 'core.form_step', jsonb_build_object('title', v.title, 'answer', a.id), null); end if;
  perform write_audit('core.form.answer', 'Allowed', format('form %s version %s answer %s', f.id, v.no, a.id));
  perform _publish('core.form.answered', jsonb_build_object('form', f.id, 'version', v.id, 'answer', a.id, 'unit', f.unit), null);   -- no name, no answer
  return jsonb_build_object('allowed', true, 'id', a.id, 'status', a.status, 'goes_to', case when cardinality(steps) > 0 and p_person is not null then (select full_name from people where id = steps[1]) end);
exception when unique_violation then return jsonb_build_object('allowed', false, 'reason', 'That was already sent. Open the form again.');
end $$;

create function _form_body(f forms, v form_versions) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('form', f.id, 'version', v.id, 'no', v.no, 'title', v.title, 'unit', _form_unit_name(f.unit), 'intro', v.intro, 'consent', v.consent, 'many', v.many,
    'opens_on', v.opens_on, 'closes_on', v.closes_on, 'sections', v.sections, 'route', to_jsonb(v.route), 'private', jsonb_array_length(v.flags) > 0)
$$;
create function form_to_answer(p_form uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare f forms; v form_versions; me uuid := current_person_id(); a form_answers;
begin
  select * into f from forms where id = p_form; select * into v from form_versions where id = f.live;
  if me is null or v.id is null or not coalesce(_form_for_staff(v, me), false) then return jsonb_build_object('allowed', false, 'reason', 'That form isn''t for you.'); end if;
  a := _form_last(f.id, me, null, null);
  return _form_body(f, v) || jsonb_build_object('allowed', true, 'open', _form_open_now(f, v), 'last', case when a.id is not null then jsonb_build_object('id', a.id, 'at', a.at, 'says', a.says, 'status', a.status,
    'note', (select s.note from form_steps s where s.answer = a.id and s.status = 'Sent back')) end);
end $$;
create function send_form_answer(p_form uuid, p_answers jsonb, p_says boolean default null, p_replaces uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f forms; v form_versions; me uuid := current_person_id();
begin
  select * into f from forms where id = p_form for update; select * into v from form_versions where id = f.live;
  if me is null or v.id is null or not coalesce(_form_for_staff(v, me), false) then return refuse('core.form.answer', 'That form isn''t for you.', p_form::text); end if;
  if not _form_open_now(f, v) then return jsonb_build_object('allowed', false, 'reason', case when v.opens_on > _access_today() then 'The form isn''t open yet.' else 'The form is closed.' end); end if;
  return _form_take(f, v, me, null, null, p_answers, p_says, p_replaces, 'Signed in', null);
end $$;

-- ------------------------------------------------------------------ the family's side
create function my_family_forms() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', g.id is not null, 'forms', coalesce((select jsonb_agg(_form_body(f, v) || jsonb_build_object('open', _form_open_now(f, v), 'student', s.id, 'student_name', s.first_name,
        -- Only what this adult said. Another adult's answer is never shown here
        'last', (select jsonb_build_object('id', a.id, 'at', a.at, 'says', a.says, 'status', a.status, 'note', (select st.note from form_steps st where st.answer = a.id and st.status = 'Sent back')) from _form_last(f.id, null, g.id, s.id) a where a.id is not null))
        order by v.closes_on nulls last, v.title, s.first_name)
      from student_guardians sg join forms f on f.live is not null join form_versions v on v.id = f.live join lateral _form_students(v) s on s.id = sg.student
     where sg.guardian = g.id and sg.active and sg.identity_verified and coalesce((_setting('forms_to_families') #>> '{}')::boolean, false) and v.audience <> 'staff'
       and (_form_open_now(f, v) or exists (select 1 from form_answers a where a.form = f.id and a.guardian = g.id and a.student = s.id and a.at > now() - interval '1 year'))
       and _transfer_adult(s.id, g.id) is null), '[]'))
    from (select current_guardian_id() id) g
$$;
create function send_family_form(p_form uuid, p_student uuid, p_answers jsonb, p_says boolean default null, p_replaces uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f forms; v form_versions; g uuid := current_guardian_id(); why text; was form_answers;
begin
  select * into f from forms where id = p_form for update; select * into v from form_versions where id = f.live;
  why := _transfer_adult(p_student, g);
  if why is not null then return refuse('core.form.answer', why, coalesce(g::text, 'no guardian')); end if;
  if v.id is null or not coalesce((_setting('forms_to_families') #>> '{}')::boolean, false) or not exists (select 1 from _form_students(v) s where s.id = p_student) then return refuse('core.form.answer', 'That form isn''t for this student.', p_form::text); end if;
  if not _form_open_now(f, v) then
    was := _form_last(f.id, null, g, p_student);
    -- A yes can always be taken back, also after the form closes
    if not (v.consent is not null and was.says and p_says is false) is true then return jsonb_build_object('allowed', false, 'reason', case when v.opens_on > _access_today() then 'The form isn''t open yet.' else 'The form is closed. Contact the campus office.' end); end if;
  end if;
  return _form_take(f, v, null, g, p_student, p_answers, p_says, p_replaces, 'In the family portal', null);
end $$;
-- An answer that came in on paper, for a family that does not use the portal. Someone who may see the student, never one of the student's adults.
create function record_paper_answer(p_form uuid, p_student uuid, p_guardian uuid, p_says boolean, p_how text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f forms; v form_versions; me uuid := current_person_id(); why text; loc uuid := (select campus from students where id = p_student);
begin
  select * into f from forms where id = p_form for update; select * into v from form_versions where id = f.live;
  if me is null or v.id is null or not exists (select 1 from _form_students(v) s where s.id = p_student) or not coalesce(_form_sees(me, v, p_student, loc), false) or coalesce(reads_all('student'), false) then return refuse('core.form.paper', 'Entering a paper answer for that student isn''t part of your role.', p_form::text); end if;
  if v.consent is null then return jsonb_build_object('allowed', false, 'reason', 'Only a yes or no on paper is entered here.'); end if;
  if _form_is_adult(me, p_guardian) then return refuse('core.form.paper', 'You are this student''s adult. Someone else enters it.', p_form::text); end if;
  why := _transfer_adult(p_student, p_guardian);
  if why is not null then return refuse('core.form.paper', 'This adult can''t answer for this student. Check the student''s adults and orders.', p_form::text); end if;
  if coalesce(trim(p_how), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say how it came in, such as a signed slip and its date.'); end if;
  return _form_take(f, v, null, p_guardian, p_student, '{}', p_says, null, 'On paper: ' || left(trim(p_how), 200), me);
end $$;

-- The adults a paper slip may be from
create function form_adults(p_form uuid, p_student uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v form_versions; me uuid := current_person_id();
begin
  select x.* into v from form_versions x join forms f on f.live = x.id where f.id = p_form;
  if me is null or v.id is null or not exists (select 1 from _form_students(v) s where s.id = p_student and _form_sees(me, v, s.id, s.campus)) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t part of your work.'); end if;
  return jsonb_build_object('allowed', true, 'adults', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'name', g.full_name) order by sg.is_primary desc, g.full_name), '[]')
    from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = p_student and sg.active and sg.identity_verified and _transfer_adult(p_student, g.id) is null));
end $$;

-- ================================================================== approving an answer
create function _form_my_step(p_answer uuid, p_person uuid) returns form_steps
language sql stable security definer set search_path = public as $$
  select s from form_steps s join form_answers a on a.id = s.answer where s.answer = p_answer and s.person = p_person and s.status = 'Waiting' and a.status = 'Waiting' and a.person is distinct from p_person
     and not exists (select 1 from form_steps x where x.answer = s.answer and x.step < s.step and x.status <> 'Approved') and not exists (select 1 from form_answers n where n.replaces = a.id) limit 1
$$;
create function decide_form_answer(p_answer uuid, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s form_steps; a form_answers; me uuid := current_person_id(); nxt uuid; ttl text; g guardians;
begin
  select * into a from form_answers where id = p_answer for update; s := _form_my_step(p_answer, me);
  if s.id is null then return refuse('core.form.approve', case when a.person = me then 'Nobody approves their own answer.' else 'That answer isn''t waiting for you.' end, p_answer::text); end if;
  if not p_approve and coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say what to change.'); end if;
  update form_steps set status = case when p_approve then 'Approved' else 'Sent back' end, note = left(nullif(trim(p_note), ''), 1000), decided_by = me, decided_at = now() where id = s.id;
  select person into nxt from form_steps where answer = p_answer and status = 'Waiting' order by step limit 1;
  select title into ttl from form_versions where id = a.version;
  if p_approve and nxt is not null then perform notify(nxt, 'core.form_step', jsonb_build_object('title', ttl, 'answer', a.id), null);
  else
    update form_answers set status = case when p_approve then 'Approved' else 'Sent back' end where id = a.id;
    if a.person is not null then perform notify(a.person, 'core.form_said', jsonb_build_object('title', ttl, 'said', case when p_approve then 'approved' else 'sent back with a note' end), null);
    else select * into g from guardians where id = a.guardian;
      if g.auth_user_id is not null and coalesce(g.email, '') <> '' then perform _queue_email('family:form', null, g.email, g.full_name, 'Your form has an answer', E'The school looked at a form you sent. Sign in to the family portal to read what it said.', _portal_link('family', null), 'Open the family portal'); end if;
    end if;
    perform _publish('core.form.decided', jsonb_build_object('form', a.form, 'answer', a.id, 'approved', p_approve), null);
  end if;
  perform write_audit('core.form.approve', 'Allowed', format('%s step %s %s', p_answer, s.step, case when p_approve then 'approved' else 'sent back' end));
  return jsonb_build_object('allowed', true, 'next', case when p_approve then (select full_name from people where id = nxt) end);
end $$;

-- ================================================================== the lists
create function _form_row(f forms, v form_versions) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('form', f.id, 'version', v.id, 'no', v.no, 'title', v.title, 'unit', f.unit, 'unit_name', _form_unit_name(f.unit), 'audience', v.audience, 'consent', v.consent is not null, 'many', v.many,
    'opens_on', v.opens_on, 'closes_on', v.closes_on, 'by', (select full_name from people where id = v.made_by), 'note', v.note, 'answers', (select count(*) from form_answers a where a.form = f.id),
    'state', case when v.status = 'Waiting' then 'Waiting for approval' when v.status <> 'Approved' then v.status when f.closed_at is not null or v.closes_on < _access_today() then 'Closed' when v.opens_on > _access_today() then 'Approved, not open yet' else 'Open' end)
$$;
create function forms_home() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); units text[];
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Forms are for district staff. Families answer in the family portal.'); end if;
  select coalesce(array_agg(id), '{}') into units from org_units u where u.kind in ('department', 'campus') and (_form_builder(me, u.id) or coalesce(reads_all(), false));
  return jsonb_build_object('allowed', true,
    'build', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name, 'kind', u.kind) order by u.name), '[]') from org_units u where u.kind in ('department', 'campus') and _form_builder(me, u.id)),
    'fill', (select coalesce(jsonb_agg(_form_row(f, v) - 'answers' || jsonb_build_object('mine', (select a.status from _form_last(f.id, me, null, null) a), 'answered', (select a.at from _form_last(f.id, me, null, null) a)) order by v.closes_on nulls last, v.title), '[]')
       from forms f join form_versions v on v.id = f.live where _form_open_now(f, v) and _form_for_staff(v, me)),
    'sent', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'form', a.form, 'title', v.title, 'at', a.at, 'says', a.says, 'status', a.status, 'many', v.many, 'replaced', exists (select 1 from form_answers n where n.replaces = a.id),
         'with', (select p.full_name from form_steps s join people p on p.id = s.person where s.answer = a.id and s.status = 'Waiting' and a.status = 'Waiting' order by s.step limit 1),
         'note', (select s.note from form_steps s where s.answer = a.id and s.note is not null order by s.step desc limit 1)) order by a.seq desc), '[]')
       from (select * from form_answers where person = me order by seq desc limit 100) a join form_versions v on v.id = a.version),
    'decide', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'title', v.title, 'at', a.at, 'from', case when a.person is not null then (select full_name from people where id = a.person) else 'A family' end) order by a.seq), '[]')
       from form_steps s join form_answers a on a.id = s.answer join form_versions v on v.id = a.version where s.person = me and s.status = 'Waiting' and (_form_my_step(a.id, me)).id = s.id),
    'approve', (select coalesce(jsonb_agg(_form_row(f, v) || jsonb_build_object('flags', jsonb_array_length(v.flags)) order by v.made_at), '[]') from form_versions v join forms f on f.id = v.form where v.status = 'Waiting' and _form_second(me, v)),
    'forms', (select coalesce(jsonb_agg(_form_row(f, v) || jsonb_build_object('live', f.live is not null) order by f.title), '[]') from forms f
       join lateral (select * from form_versions x where x.form = f.id order by x.no desc limit 1) v on true where f.unit = any (units)));
end $$;
-- One version as it was written: for the department, for the second person who approves, and for whoever may read everything
create function form_version(p_version uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v form_versions; f forms; me uuid := current_person_id();
begin
  select * into v from form_versions where id = p_version; select * into f from forms where id = v.form;
  if f.id is null or not (coalesce(_form_builder(me, f.unit), false) or coalesce(_form_second(me, v), false) or coalesce(reads_all(), false)) then return jsonb_build_object('allowed', false, 'reason', 'That form belongs to another department.'); end if;
  return _form_row(f, v) || jsonb_build_object('allowed', true, 'intro', v.intro, 'consent_text', v.consent, 'sections', v.sections, 'staff_to', v.staff_to, 'family_to', _form_families(v), 'route', to_jsonb(v.route), 'flags', v.flags, 'status', v.status,
    'may_decide', coalesce(_form_second(me, v), false), 'may_change', _form_runs(me, f) and v.status in ('Draft', 'Sent back', 'Approved') and not exists (select 1 from form_versions x where x.form = f.id and x.no > v.no),
    'approved_by', case when v.status in ('Approved', 'Replaced') then (select full_name from people where id = v.decided_by) end, 'approved_at', case when v.status in ('Approved', 'Replaced') then v.decided_at end, 'sha256', v.sha256,
    'to_words', (select string_agg(w, '. ') from (values
      (case when v.audience <> 'families' then 'Staff: ' || case when coalesce((v.staff_to ->> 'everyone')::boolean, false) then 'everyone' else concat_ws('; ', (select string_agg(u.name, ', ' order by u.name) from org_units u where v.staff_to -> 'units' ? u.id),
          (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(v.staff_to -> 'jobs', '[]')) x)) end end),
      (case when v.audience <> 'staff' then 'Families: ' || concat_ws('; ', (select string_agg(u.name, ', ' order by u.name) from org_units u where v.family_to -> 'campuses' ? u.id),
          'grades ' || (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(v.family_to -> 'grades', '[]')) x), (select string_agg(c.name, ', ' order by c.name) from classes c where c.id = any (v.classes))) end)) z(w) where w is not null));
end $$;

-- Who answered and who hasn't. Counts for the department; names only for people who may see them.
create function form_answers_list(p_form uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare f forms; v form_versions; me uuid := current_person_id(); mine boolean; full_ boolean; small int := coalesce((_setting('forms_small_group') #>> '{}')::int, 5); seen int; fam jsonb := '[]'; stf jsonb := '[]'; tally jsonb; n_asked int := 0; n_done int := 0; n_yes int; n_no int; n_mixed int; s_asked int := 0; s_done int := 0;
begin
  select * into f from forms where id = p_form; select * into v from form_versions where id = f.live;
  mine := f.id is not null and me is not null and (_form_builder(me, f.unit) or _form_reads(f));
  if v.id is null or (mine or v.audience <> 'staff' and exists (select 1 from _form_students(v) s where _form_sees(me, v, s.id, s.campus))) is not true then
    return jsonb_build_object('allowed', false, 'reason', 'Those answers belong to another department.'); end if;
  full_ := coalesce(_form_reads(f), false);
  if v.audience <> 'staff' then
    with last_ as (select distinct on (a.student, a.guardian) a.* from form_answers a join form_versions av on av.id = a.version where a.form = f.id and a.student is not null and (not v.many) and av.asks = v.asks order by a.student, a.guardian, a.seq desc),
    st as (select s.*, l.n, l.yes, l.no, coalesce(_form_sees(me, v, s.id, s.campus), false) sees from _form_students(v) s left join lateral (select count(*) n, bool_or(says) yes, bool_or(not says) no from last_ where student = s.id) l on true)
    select count(*), count(*) filter (where n > 0), count(*) filter (where yes and not no), count(*) filter (where no and not yes), count(*) filter (where yes and no), count(*) filter (where sees),
      coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', last_name || ', ' || first_name, 'grade', grade, 'check_orders', exists (select 1 from court_orders o where o.student = st.id and o.review_status <> 'superseded'), 'campus', (select name from org_units where kind = 'campus' and location = st.campus),
         'state', case when n = 0 then 'No answer' when v.consent is null then 'Answered' when yes and no then 'Two answers' when yes then 'Yes' else 'No' end,
         'said', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'by', (select full_name from guardians where id = a.guardian), 'says', a.says, 'at', a.at, 'how', a.how, 'status', a.status, 'no', (select no from form_versions where id = a.version),
             'replaced', exists (select 1 from form_answers x where x.replaces = a.id)) order by a.seq desc), '[]') from form_answers a where a.form = f.id and a.student = st.id)) order by last_name, first_name) filter (where sees), '[]')
      into n_asked, n_done, n_yes, n_no, n_mixed, seen, fam from st;
    if v.many then n_done := (select count(distinct student) from form_answers where form = f.id and student is not null); end if;
  end if;
  if v.audience <> 'families' then
    select count(*), count(*) filter (where a.id is not null) into s_asked, s_done from people p left join lateral (select x.id from form_answers x join form_versions xv on xv.id = x.version where x.form = f.id and x.person = p.id and (v.many or xv.asks = v.asks) limit 1) a on true where _form_for_staff(v, p.id);
    if full_ then
      select coalesce(jsonb_agg(x order by (x ->> 'at') desc nulls last, x ->> 'name'), '[]') into stf from (
        select jsonb_build_object('id', a.id, 'name', p.full_name, 'title', p.title, 'at', a.at, 'says', a.says, 'status', a.status, 'no', (select no from form_versions where id = a.version), 'replaced', exists (select 1 from form_answers x where x.replaces = a.id),
           'with', (select q.full_name from form_steps s join people q on q.id = s.person where s.answer = a.id and s.status = 'Waiting' and a.status = 'Waiting' order by s.step limit 1)) x
          from form_answers a join people p on p.id = a.person where a.form = f.id
        union all (select jsonb_build_object('name', p.full_name, 'title', p.title, 'status', 'No answer') from people p where not v.many and _form_for_staff(v, p.id) and not exists (select 1 from form_answers a join form_versions av on av.id = a.version where a.form = f.id and a.person = p.id and av.asks = v.asks) order by p.full_name limit 500)) z;
    end if;
  end if;
  return _form_row(f, v) || jsonb_build_object('allowed', true, 'asked', n_asked, 'answered', n_done, 'staff_asked', s_asked, 'staff_answered', s_done, 'may_run', coalesce(_form_runs(me, f), false), 'told_at', f.told_at,
    'yes', case when v.consent is not null and (n_done >= small or seen = n_asked) then n_yes end, 'no_', case when v.consent is not null and (n_done >= small or seen = n_asked) then n_no end, 'mixed', case when v.consent is not null and (n_done >= small or seen = n_asked) then n_mixed end,
    'small_group', small, 'counts_hidden', v.consent is not null and v.audience <> 'staff' and not (n_done >= small or seen = n_asked), 'hidden_names', n_asked - coalesce(seen, 0), 'students', fam, 'staff', stf);
end $$;
-- One answer, opened by someone who may read it, or by who gave it. Every opening by someone else is logged.
create function form_answer(p_answer uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a form_answers; f forms; v form_versions; me uuid := current_person_id(); own boolean; step boolean; flagged boolean; c jsonb; loc uuid;
begin
  select * into a from form_answers where id = p_answer; select * into f from forms where id = a.form; select * into v from form_versions where id = a.version;
  select campus into loc from students where id = a.student;
  own := coalesce(a.person = me, false); step := exists (select 1 from form_steps s where s.answer = a.id and s.person = me);
  if a.id is null or me is null or (own or step or (a.person is not null and _form_reads(f)) or (a.student is not null and _form_sees(me, v, a.student, loc))) is not true then
    return refuse('core.form.open', 'That answer isn''t yours to read.', p_answer::text); end if;
  flagged := own or coalesce(_form_reads_flagged(f, a.id), false) or (a.student is not null and person_rank(me, (select id from org_units where kind = 'campus' and location = loc)) >= 3);
  if a.answers_enc is not null then
    c := extensions.pgp_sym_decrypt(a.answers_enc, _sis_key())::jsonb;
    if a.student is not null then insert into sensitive_access_log (person, student, action, field) values (me, a.student, 'decrypt', 'form_answers.answers_enc'); end if;
  else c := a.answers; end if;
  if not own then perform write_audit('core.form.open', 'Allowed', p_answer::text); end if;
  return jsonb_build_object('allowed', true, 'id', a.id, 'form', a.form, 'title', v.title, 'no', v.no, 'at', a.at, 'how', a.how, 'says', a.says, 'consent', v.consent, 'status', a.status,
    'from', coalesce((select full_name from people where id = a.person), (select full_name from guardians where id = a.guardian)), 'student', (select first_name || ' ' || last_name from students where id = a.student),
    'entered_by', (select full_name from people where id = a.entered_by), 'may_decide', (_form_my_step(a.id, me)).id is not null,
    'answers', (select coalesce(jsonb_agg(jsonb_build_object('section', s.s ->> 'title', 'label', q.q ->> 'label', 'kind', q.q ->> 'kind', 'private', fl,
          'value', case when fl and flagged is not true then 'Kept private' when q.q ->> 'kind' = 'file' then c -> (q.q ->> 'id') ->> 'name' else c ->> (q.q ->> 'id') end,
          'path', case when q.q ->> 'kind' = 'file' and not (fl and flagged is not true) then (select storage_path from documents where id = (c -> (q.q ->> 'id') ->> 'document')::uuid) end) order by s.o, q.o), '[]')
        from jsonb_array_elements(v.sections) with ordinality s(s, o), jsonb_array_elements(s.s -> 'questions') with ordinality q(q, o), lateral (select exists (select 1 from jsonb_array_elements(v.flags) x where x ->> 'id' = q.q ->> 'id') fl) y
       where c ? (q.q ->> 'id')),
    'steps', (select coalesce(jsonb_agg(jsonb_build_object('step', s.step, 'role', s.role, 'person', (select full_name from people where id = s.person), 'status', s.status, 'note', s.note, 'at', s.decided_at) order by s.step), '[]') from form_steps s where s.answer = a.id),
    'before', (with recursive b as (select x.* from form_answers x where x.id = a.replaces union all select x.* from form_answers x join b on x.id = b.replaces) select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'at', b.at, 'says', b.says, 'status', b.status) order by b.seq desc), '[]') from b));
end $$;
select _mark_reading('form_answer(uuid)');

-- ================================================================== the to-do list
create function forms_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  with me as (select current_person_id() id)
  select 'answer:' || f.id, 'Fill in: ' || v.title, 'From ' || _form_unit_name(f.unit) || case when a.status = 'Sent back' then ' · Sent back to you' else '' end, v.closes_on, '#/campus/forms?f=' || f.id
    from me, forms f join form_versions v on v.id = f.live, lateral (select (l).id, (l).status from _form_last(f.id, (select id from me), null, null) l) a
   where me.id is not null and v.audience <> 'families' and _form_open_now(f, v) and (not v.many and a.id is null or a.status = 'Sent back') and _form_for_staff(v, me.id)
  union all
  select 'step:' || a.id, 'Approve: ' || v.title, 'From ' || case when a.person is not null then (select full_name from people where id = a.person) else 'a family' end, null::date, '#/campus/forms?a=' || a.id
    from me, form_steps s join form_answers a on a.id = s.answer join form_versions v on v.id = a.version where s.person = me.id and s.status = 'Waiting' and (_form_my_step(a.id, me.id)).id = s.id
  union all
  select 'version:' || v.id, 'Approve a form: ' || v.title, 'From ' || _form_unit_name(f.unit) || case when jsonb_array_length(v.flags) > 0 then ' · Asks for private facts' else '' end, v.opens_on, '#/campus/forms?v=' || v.id
    from me, form_versions v join forms f on f.id = v.form where v.status = 'Waiting' and _form_second(me.id, v)
$$;
select _register_provider('todo', 'core.forms', 'core', 'forms_todo(jsonb)', 'Forms to fill in or approve');

-- A district that signs up beside the demo starts with none of the demo's answers (0352)
do $$ begin
  perform pg_temp.swap('_settings_start_unanswered()', $x$('transfer_requests_open', 'false')$x$, $x$('transfer_requests_open', 'false'), ('forms_to_families', 'false')$x$);
end $$;

-- ================================================================== the screen: every employee has it, on the website and the phone
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'Forms', array[]::text[]);
do $$ begin
  perform pg_temp.swap('_campus_app_may(text,text)', $x$  sub := _campus_app_is_sub();$x$, $x$  if p_screen = 'Forms' then return true; end if;   -- a substitute is asked too
  sub := _campus_app_is_sub();$x$);
end $$;
select _register_app_screen('campus', 'Forms', 'Employee', 'Forms', 'list.clipboard', '_campus_app_may(text,text)', 39);

revoke all on function _form_sealed(), _form_refused(text), _form_flag(text), _form_problem(jsonb, text), _form_flags(jsonb), _form_clean(jsonb, jsonb), _form_builder(uuid, text), _form_runs(uuid, forms), _form_second(uuid, form_versions), _form_campus(text),
  _form_open_now(forms, form_versions), _form_for_staff(form_versions, uuid), _form_students(form_versions), _form_families(form_versions), _form_sees(uuid, form_versions, uuid, uuid), _form_reads(forms), _form_reads_flagged(forms, uuid), _form_is_adult(uuid, uuid),
  _form_approver(text, text, uuid, uuid, uuid), _form_unit_name(text), _form_who_problem(text, text, jsonb, jsonb, text[], uuid), _form_tell(uuid), _form_last(uuid, uuid, uuid, uuid),
  _form_take(forms, form_versions, uuid, uuid, uuid, jsonb, boolean, uuid, text, uuid), _form_body(forms, form_versions), _form_my_step(uuid, uuid), _form_row(forms, form_versions), forms_todo(jsonb) from public, anon, authenticated;
revoke all on function form_choices(text), save_form(uuid, jsonb), submit_form(uuid), decide_form(uuid, boolean, text, boolean), close_form(uuid), remind_form(uuid), form_to_answer(uuid), send_form_answer(uuid, jsonb, boolean, uuid), my_family_forms(),
  send_family_form(uuid, uuid, jsonb, boolean, uuid), record_paper_answer(uuid, uuid, uuid, boolean, text), form_adults(uuid, uuid), decide_form_answer(uuid, boolean, text), forms_home(), form_version(uuid), form_answers_list(uuid), form_answer(uuid) from public, anon;
grant execute on function form_choices(text), save_form(uuid, jsonb), submit_form(uuid), decide_form(uuid, boolean, text, boolean), close_form(uuid), remind_form(uuid), form_to_answer(uuid), send_form_answer(uuid, jsonb, boolean, uuid), my_family_forms(),
  send_family_form(uuid, uuid, jsonb, boolean, uuid), record_paper_answer(uuid, uuid, uuid, boolean, text), form_adults(uuid, uuid), decide_form_answer(uuid, boolean, text), forms_home(), form_version(uuid), form_answers_list(uuid), form_answer(uuid) to authenticated;

select _hand_functions_to_app();
