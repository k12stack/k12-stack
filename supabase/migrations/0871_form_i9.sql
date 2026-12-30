-- 0871: the federal Form I-9, kept apart and locked (rivals audit, December 2026). New hire papers (0870) starts one for each hire.
-- The new hire  fills in and signs section 1 on My papers, by the first day. They read the three lists of papers the government takes, whole and
--               in the handbook's order, and are told the choice is theirs.
-- The district  names the people who may see these forms. One of them, with the person there, sees the papers and signs section 2 within three
--               business days of the first day. Supplement B is signed when permission to work runs out, when someone is hired again within
--               three years, or when a name changes. No one signs their own section 2.
-- Locked        everything written on a form is sealed (sis_encrypt). A document's number is shown by its last four only. Nobody but the people
--               named may open a form, the superintendent and the rest of Human Resources included, and each opening is on the form's own list.
--               Nothing about a person's status is in the checklist, a notice or a list others read.
-- Never edited  a part that was signed stays as it was signed. A correction is signed again beside it, with the reason.
-- Never judged  K12 Stack does not say whether anyone may work, does not call E-Verify, and does not suggest which paper to show or ask for.
-- Not asked     the form's box for a Social Security number is optional unless the district uses E-Verify (M-274 part 3). It is not collected here.
--
-- OFF IN REAL DISTRICTS (_newhire_mode, 0870). The form itself, i-9.pdf, and its instructions could not be opened from here: uscis.gov refused.
-- The fields, lists and dates come from the handbook. The government's own wording has to be compared word for word by counsel before any real
-- use, because an electronic form may not change the name, content or order of the form's parts (uscis.gov I-9 questions and answers).
--
-- Rules used. Read Dec 29, 2026. NOT CONFIRMED BY COUNSEL.
--   Rule                                                                   Where here                    Source
--   Section 1 is done and signed at the time of hire, by the first day     _hire_papers (0870)           8 CFR 274a.2(b)(1)(i), law.cornell.edu/cfr/text/8/274a.2; M-274 3.0
--   Not before the offer is accepted                                       i9_section1                   M-274 3.0, uscis.gov/book/export/html/59502
--   Section 2 within three business days (Monday start, by Thursday)       _weekdays_after (0870)        8 CFR 274a.2(b)(1)(ii); M-274 4.0, uscis.gov/i-9-central/form-i-9-resources/handbook-for-employers-m-274/40-completing-section-2-employer-review-and-verification
--   A job under three business days: section 2 by the first day, no receipt i9_section2                  8 CFR 274a.2(b)(1)(iii); M-274 4.0, 4.4
--   One paper from List A, or one from List B and one from List C          i9_section2, _i9_docs         M-274 4.0 and 13.0, uscis.gov, same handbook, 130-acceptable-documents-for-verifying-employment-authorization-and-identity
--   Never say which papers to show, or ask for more than needed            _paper_mine, i9_section2      M-274 4.0; 8 U.S.C. 1324b(a)(6), justice.gov/crt/form-i-9-and-e-verify
--   A receipt stands for a lost, stolen or damaged paper for 90 days       i9_section2                   8 CFR 274a.2(b)(1)(vi); M-274 4.4
--   Look again by the day permission to work ends, never for a citizen     _i9_again, i9_supplement_b    8 CFR 274a.2(b)(1)(vii); M-274 6.0
--     or noncitizen national, a U.S. passport, a Permanent Resident Card or a List B paper
--   Hired again within three years: Supplement B will do                   i9_supplement_b               M-274 6.0
--   Keep three years from the hire or one year after the last day,         _i9_keep_until                8 CFR 274a.2(b)(2)(i); M-274 10.0, same handbook, 100-retaining-form-i-9
--     whichever is later
--   Used only for the immigration law it is for                            i9_people, _i9_may            8 U.S.C. 1324a(b)(5), law.cornell.edu/uscode/text/8/1324a; 8 CFR 274a.2(b)(4)
--   Electronic forms: only authorized people, a record of each change,     hr_file_opens, i9_parts       8 CFR 274a.2(e) to (h)
--     and a signature with a step that says the words were read
-- Space: one row for each form and one for each part signed, about 2 KB a person. No timed job of its own (0872 has the reminders).
-- Checks: stacks/people/tests/form_i9.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0871: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------------------------------------------------------------- who may, and who opened what
create table i9_people (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id), named_by uuid references people(id) default current_person_id(), named_at timestamptz not null default now(),
  ended_by uuid references people(id), ended_at timestamptz
);
select _org_table('i9_people');
select _legal_hold_guard_on('i9_people');
create unique index i9_people_once on i9_people (org_id, person) where ended_at is null;
revoke all on i9_people from anon, authenticated;
insert into authority_rules (action, role_min, level_min, note, org_id) select 'people.i9.name', 'Director', null, 'Human Resources: name who may see the I-9 forms', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'people.i9.name');

create table i9_forms (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id), first_day date not null, short_job boolean not null default false,
  reopened text check (reopened in ('Section 1', 'Section 2')), reopen_why text, receipt_by date, look_again_by date, set_aside_at timestamptz, set_aside_why text, started_at timestamptz not null default now()
);
comment on table i9_forms is 'One federal Form I-9 for each hire (0871). Read only through the functions here, by the people in i9_people. look_again_by says when permission to work ends, so it is never shown to anyone else.';
select _org_table('i9_forms');
select _legal_hold_guard_on('i9_forms');
create unique index i9_forms_once on i9_forms (org_id, person, first_day) where set_aside_at is null;
create index i9_forms_dates on i9_forms (org_id, least(receipt_by, look_again_by)) where set_aside_at is null and (receipt_by is not null or look_again_by is not null);
revoke all on i9_forms from anon, authenticated;

create table i9_parts (
  id uuid primary key default gen_random_uuid(), seq bigint generated by default as identity, form uuid not null references i9_forms(id) on delete cascade,
  part text not null check (part in ('Section 1', 'Section 2', 'Supplement B')), said_enc bytea not null, statement text not null, signed_name text not null, signed_by uuid not null references people(id),
  signed_at timestamptz not null default now(), how text not null check (how in ('website', 'phone')), why text
);
comment on table i9_parts is 'Each part of a Form I-9 as it was signed (0871). Never edited: a correction is signed again beside it, with the reason in why.';
select _org_table('i9_parts');
select _legal_hold_guard_on('i9_parts');
create index i9_parts_form on i9_parts (form, part, seq desc);
create index i9_parts_signer on i9_parts (signed_by);
revoke all on i9_parts from anon, authenticated;
insert into sis_fields (tbl, col, class, label, mask) values ('i9_parts', 'said_enc', 'high', 'What was written on a Form I-9', 'hidden') on conflict do nothing;
select pg_temp.swap('_sis_encrypted_columns()', $x$('form_answers', 'answers_enc'),$x$, $x$('form_answers', 'answers_enc'), ('i9_parts', 'said_enc'),$x$);
create function _i9_sealed() returns trigger language plpgsql set search_path = public as $$
begin
  -- the key that seals it may be changed; nothing else is
  if (to_jsonb(new) - 'said_enc') is distinct from (to_jsonb(old) - 'said_enc') then raise exception 'A signed part of an I-9 is never changed. Sign a correction beside it.'; end if;
  return new;
end $$;
create trigger i9_parts_sealed before update on i9_parts for each row execute function _i9_sealed();

-- Every time someone opened, signed or sent back a private paper: an I-9 here, and a personnel file (0873)
create table hr_file_opens (
  id uuid primary key default gen_random_uuid(), what text not null check (what in ('I-9', 'Personnel file')), record_id text not null,
  -- named by its table and id, so a copy of the demo points at its own papers (0364)
  table_name text generated always as (case what when 'I-9' then 'i9_forms' else 'personnel_documents' end) stored, ref uuid generated always as (record_id::uuid) stored,
  about uuid not null references people(id),
  who uuid references people(id), did text not null, at timestamptz not null default now()
);
select _org_table('hr_file_opens');
select _legal_hold_guard_on('hr_file_opens');
create index hr_file_opens_ref on hr_file_opens (what, ref, at desc);
create index hr_file_opens_about on hr_file_opens (about); create index hr_file_opens_who on hr_file_opens (who, at desc);
revoke all on hr_file_opens from anon, authenticated;
create function _file_opened(p_what text, p_ref uuid, p_about uuid, p_did text default 'Opened') returns void language plpgsql security definer set search_path = public as $$
begin
  -- the same person looking again within ten minutes is one opening
  if p_did = 'Opened' and exists (select 1 from hr_file_opens where what = p_what and ref = p_ref and who = current_person_id() and did = p_did and at > now() - interval '10 minutes') then return; end if;
  insert into hr_file_opens (what, record_id, about, who, did) values (p_what, p_ref::text, p_about, current_person_id(), p_did);
  perform write_audit(case p_what when 'I-9' then 'people.i9.open' else 'people.file.open' end, 'Allowed', format('%s %s: %s', p_what, p_ref, p_did));
end $$;

create function _i9_may() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from i9_people x join people p on p.id = x.person and p.active where x.person = current_person_id() and x.ended_at is null) and coalesce(hr_staff(), false)
$$;
create function i9_name_person(p_person uuid, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.i9.name', 'human_resources'); nm text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select _hire_strip(full_name) into nm from people where id = p_person and active;
  if nm is null then return refuse('people.i9.name', 'Choose someone who works here now.', p_person::text); end if;
  if p_on then
    if not hr_staff(p_person) or (select level from people where id = p_person) >= 5 then return refuse('people.i9.name', 'Name someone who works in Human Resources.', p_person::text); end if;
    if exists (select 1 from i9_people where person = p_person and ended_at is null) then return refuse('people.i9.name', nm || ' is named already.', p_person::text); end if;
    insert into i9_people (person) values (p_person);
  else
    update i9_people set ended_at = now(), ended_by = current_person_id() where person = p_person and ended_at is null;
    if not found then return refuse('people.i9.name', nm || ' isn''t on the list.', p_person::text); end if;
  end if;
  return a || jsonb_build_object('say', nm || case when p_on then ' may see the I-9 forms now.' else ' may no longer see the I-9 forms.' end);
end $$;

-- ---------------------------------------------------------------- the government's lists, in the handbook's order (M-274 13.0)
-- again: the paper can carry an end to permission to work, so the form is looked at again by then
create function _i9_docs() returns table (id text, list text, title text, again boolean) language sql immutable set search_path = public as $$ values
  ('A1', 'A', 'U.S. passport or U.S. passport card', false),
  ('A2', 'A', 'Permanent Resident Card or Alien Registration Receipt Card (Form I-551)', false),
  ('A3', 'A', 'Foreign passport with a temporary I-551 stamp, or a temporary I-551 printed notation on a machine-readable immigrant visa', true),
  ('A4', 'A', 'Employment Authorization Document with a photograph (Form I-766)', true),
  ('A5', 'A', 'For a nonimmigrant authorized to work for a specific employer because of their status: the papers that show it', true),
  ('A6', 'A', 'Passport from the Federated States of Micronesia or the Republic of the Marshall Islands, with Form I-94', true),
  ('B1', 'B', 'Driver''s license or ID card issued by a state or outlying possession of the United States', false),
  ('B2', 'B', 'ID card issued by a federal, state or local government agency', false),
  ('B3', 'B', 'School ID card with a photograph', false),
  ('B4', 'B', 'Voter''s registration card', false),
  ('B5', 'B', 'U.S. military card or draft record', false),
  ('B6', 'B', 'Military dependent''s ID card', false),
  ('B7', 'B', 'U.S. Coast Guard Merchant Mariner Card', false),
  ('B8', 'B', 'Native American tribal document', false),
  ('B9', 'B', 'Driver''s license issued by a Canadian government authority', false),
  ('B10', 'B', 'Under age 18 only: school record or report card', false),
  ('B11', 'B', 'Under age 18 only: clinic, doctor or hospital record', false),
  ('B12', 'B', 'Under age 18 only: day care or nursery school record', false),
  ('C1', 'C', 'Social Security card, unless it has a restriction such as "NOT VALID FOR EMPLOYMENT"', false),
  ('C2', 'C', 'Certification of report of birth issued by the U.S. Department of State (Form DS-1350, FS-545 or FS-240)', false),
  ('C3', 'C', 'Original or certified copy of a birth certificate issued by a state, county, municipal authority or outlying territory of the United States, with an official seal', false),
  ('C4', 'C', 'Native American tribal document', false),
  ('C5', 'C', 'U.S. Citizen Identification Card (Form I-197)', false),
  ('C6', 'C', 'Identification Card for Use of Resident Citizen in the United States (Form I-179)', false),
  ('C7', 'C', 'Employment authorization document issued by the Department of Homeland Security', true)
$$;
create function _i9_pick(p_lists text[]) returns jsonb language sql stable set search_path = public as $$
  select jsonb_agg(jsonb_build_object('value', d.id, 'label', case when cardinality(p_lists) > 1 then 'List ' || d.list || ': ' else '' end || d.title) order by d.o) from (select x.*, row_number() over () o from _i9_docs() x) d where d.list = any (p_lists)
$$;
-- What section 1 lets a person say about themselves, in the handbook's words
create function _i9_status(p text) returns text language sql immutable set search_path = public as $$
  select case p when 'citizen' then 'A citizen of the United States' when 'national' then 'A noncitizen national of the United States' when 'resident' then 'A lawful permanent resident' when 'authorized' then 'A noncitizen authorized to work (other than the two above)' end
$$;
-- The words over each signature. Ours, after 8 U.S.C. 1324a(b)(1) and (2): counsel puts the form's own in before real use.
create function _i9_words(p_part text) returns text language sql immutable set search_path = public as $$
  select case p_part when 'Section 1' then 'I attest, under penalty of perjury, that what I marked about my citizenship or permission to work is true, and that I read everything in this part before I signed it.'
    when 'Section 2' then 'I attest, under penalty of perjury, that I examined the papers listed here, that they appear to be genuine and to relate to this person, and that to the best of my knowledge this person is authorized to work in the United States.'
    else 'I attest, under penalty of perjury, that to the best of my knowledge this person is authorized to work in the United States, and that any paper listed here appears to be genuine and to relate to this person.' end
$$;

-- ---------------------------------------------------------------- inside the forms
create function _i9_said(p_form uuid, p_part text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c bytea;
begin
  select said_enc into c from i9_parts where form = p_form and part = p_part order by seq desc limit 1;
  return case when c is not null then extensions.pgp_sym_decrypt(c, _sis_key())::jsonb end;
end $$;
create function _i9_last4(p text) returns text language sql immutable set search_path = public as $$ select case when coalesce(trim(p), '') = '' then null when length(regexp_replace(p, '\W', '', 'g')) <= 4 then 'on file' else 'ending ' || right(regexp_replace(p, '\W', '', 'g'), 4) end $$;
create function _i9_keep(p_form i9_forms, p_part text, p_said jsonb, p_name text, p_how text) returns void language plpgsql security definer set search_path = public as $$
begin
  insert into i9_parts (form, part, said_enc, statement, signed_name, signed_by, how, why)
    values (p_form.id, p_part, sis_encrypt(jsonb_strip_nulls(p_said)::text), _i9_words(p_part), trim(p_name), current_person_id(), case when p_how = 'phone' then 'phone' else 'website' end, case when p_form.reopened = p_part then p_form.reopen_why end);
  perform _file_opened('I-9', p_form.id, p_form.person, 'Signed ' || lower(left(p_part, 1)) || substr(p_part, 2));
end $$;
create function _i9_key() returns boolean language plpgsql stable security definer set search_path = public as $$ begin perform _sis_key(); return true; exception when others then return false; end $$;
-- Why nothing can be kept just now, or null
create function _i9_stop() returns text language plpgsql stable security definer set search_path = public as $$
begin
  if _newhire_mode('hr_i9_here') = 'off' then return _newhire_off('The I-9 in K12 Stack'); end if;
  if not _i9_key() then return 'The key that locks these forms is not set up. Whoever runs the server sets it. Nothing was saved.'; end if;
  return null;
end $$;
-- No whole Social Security number goes on a form here, in any box
create function _i9_ssn(p jsonb) returns boolean language sql immutable set search_path = public as $$
  select exists (select 1 from jsonb_each_text(coalesce(p, '{}')) e(k, v) where v ~ '(^|\D)\d{3}[- ]\d{2}[- ]\d{4}(\D|$)')
$$;
create function _i9_date(p text) returns date language plpgsql immutable set search_path = public as $$ begin return nullif(trim(p), '')::date; exception when others then return '0001-01-01'; end $$;
-- The day the form is looked at again, or null. Never for a citizen or noncitizen national, and never because a card or a List B paper ran out.
create function _i9_again(p_one jsonb, p_two jsonb) returns date language sql stable set search_path = public as $$
  select case when p_one ->> 'status' in ('citizen', 'national') then null else
    least(case when p_one ->> 'status' = 'authorized' then _i9_date(p_one ->> 'expires') end,
          (select min(_i9_date(x ->> 'expires')) from jsonb_array_elements(coalesce(p_two -> 'papers', '[]')) x join _i9_docs() d on d.id = x ->> 'doc' and d.again)) end
$$;
create function _i9_keep_until(f i9_forms) returns date language sql stable security definer set search_path = public as $$
  select case when h.status = 'Terminated' then greatest((f.first_day + interval '3 years')::date, (h.last_day + interval '1 year')::date) end from hr_employees h where h.person = f.person
$$;

create or replace function _i9_start(p_person uuid, p_starts date) returns void language sql security definer set search_path = public as $$
  insert into i9_forms (person, first_day) values (p_person, p_starts) on conflict do nothing
$$;

create function i9_section1(p_form uuid, p jsonb, p_signed_name text, p_how text default 'website') returns jsonb language plpgsql security definer set search_path = public as $$
declare f i9_forms; me uuid := current_person_id(); why text; st text := p ->> 'status'; num text := nullif(regexp_replace(coalesce(p ->> 'number', ''), '[\s-]', '', 'g'), ''); born date := _i9_date(p ->> 'born'); ends date := _i9_date(p ->> 'expires'); today date := (now() at time zone _tz())::date;
begin
  select * into f from i9_forms where id = p_form and person = me and set_aside_at is null for update;
  if me is null or f.id is null then return jsonb_build_object('allowed', false, 'reason', 'That form is not yours, or it is no longer open.'); end if;
  why := coalesce(_i9_stop(), case
    when exists (select 1 from i9_parts where form = f.id and part = 'Section 1') and f.reopened is distinct from 'Section 1' then 'You signed this part already. If something on it is wrong, tell Human Resources and they open it for you.'
    when _i9_ssn(p) then 'Take the Social Security number out. This page doesn''t collect it. You may write it on the paper form if you want to.'
    when coalesce(trim(p ->> 'last'), '') = '' or coalesce(trim(p ->> 'first'), '') = '' then 'Type your legal first and last name.'
    when coalesce(trim(p ->> 'street'), '') = '' or coalesce(trim(p ->> 'city'), '') = '' or coalesce(p ->> 'state', '') !~ '^[A-Za-z]{2}$' or coalesce(p ->> 'zip', '') !~ '^\d{5}(-?\d{4})?$' then 'The address needs a street, a city, a two-letter state and a ZIP code.'
    when born is null or born < date '1900-01-01' or born > today - interval '14 years' then 'Check your birth date.'
    when _i9_status(st) is null then 'Mark the one that is true for you.'
    when st in ('resident', 'authorized') and num is null then 'Type the number that goes with what you marked.'
    when (st = 'resident' or (st = 'authorized' and p ->> 'number_kind' = 'USCIS or A-Number')) and num !~* '^A?\d{7,9}$' then 'A USCIS or A-Number has seven to nine digits.'
    when st = 'authorized' and coalesce(p ->> 'number_kind', '') not in ('USCIS or A-Number', 'Form I-94 admission number', 'Foreign passport number') then 'Say which number it is.'
    when st = 'authorized' and p ->> 'number_kind' = 'Foreign passport number' and coalesce(trim(p ->> 'country'), '') = '' then 'Type the country that issued the passport.'
    when st in ('resident', 'authorized') and num !~* '^[a-z0-9]{5,20}$' then 'That number has a character that doesn''t belong in it. Type only letters and digits.'
    when st = 'authorized' and p ->> 'ends' = 'Yes' and ends is null then 'Type the day your permission to work ends.'
    when st = 'authorized' and coalesce(p ->> 'ends', '') not in ('Yes', 'No') then 'Say whether your permission to work has an end date.'
    when ends = date '0001-01-01' then 'That end date is not a date.'
    when p ->> 'read' is distinct from 'Yes' then 'Read the statement and answer Yes before you sign.'
    when not _my_name(p_signed_name) then 'Sign with your full name, the way your account has it.' end);
  if why is not null then return refuse('people.i9.sign', why); end if;
  perform _i9_keep(f, 'Section 1', jsonb_build_object('last', trim(p ->> 'last'), 'first', trim(p ->> 'first'), 'middle', nullif(trim(p ->> 'middle'), ''), 'other', nullif(trim(p ->> 'other'), ''), 'street', trim(p ->> 'street'), 'apt', nullif(trim(p ->> 'apt'), ''),
    'city', trim(p ->> 'city'), 'state', upper(p ->> 'state'), 'zip', p ->> 'zip', 'born', born, 'email', nullif(trim(p ->> 'email'), ''), 'phone', nullif(trim(p ->> 'phone'), ''), 'status', st, 'helped', p ->> 'helped')
    || case when st in ('resident', 'authorized') then jsonb_build_object('number', upper(num), 'number_kind', case when st = 'resident' then 'USCIS or A-Number' else p ->> 'number_kind' end, 'country', case when p ->> 'number_kind' = 'Foreign passport number' and st = 'authorized' then trim(p ->> 'country') end, 'expires', case when st = 'authorized' and p ->> 'ends' = 'Yes' then ends end) else '{}'::jsonb end, p_signed_name, p_how);
  update i9_forms set reopened = null, reopen_why = null where id = f.id and reopened = 'Section 1';
  if exists (select 1 from i9_parts where form = f.id and part = 'Section 2') then update i9_forms set look_again_by = _i9_again(_i9_said(f.id, 'Section 1'), _i9_said(f.id, 'Section 2')) where id = f.id; end if;
  perform _paper_done(me, 'i9_1');
  return jsonb_build_object('allowed', true, 'say', 'Signed. Next, Human Resources sees your documents. You choose which ones to bring.');
end $$;

-- One paper as it was written down, checked: {paper} or {bad}
create function _i9_paper(p jsonb, p_key text, p_lists text[]) returns jsonb language plpgsql stable set search_path = public as $$
declare d record; ends date := _i9_date(p ->> (p_key || '_expires')); num text := nullif(trim(p ->> (p_key || '_number')), '');
begin
  select * into d from _i9_docs() x where x.id = p ->> (p_key || '_doc') and x.list = any (p_lists);
  if d.id is null then return jsonb_build_object('bad', format('Choose the paper they showed from List %s.', array_to_string(p_lists, ' or '))); end if;
  if ends = date '0001-01-01' then return jsonb_build_object('bad', 'One of the end dates is not a date.'); end if;
  if num is not null and num !~* '^[a-z0-9 ./#-]{2,40}$' then return jsonb_build_object('bad', 'A paper''s number has a character that doesn''t belong in it.'); end if;
  return jsonb_build_object('paper', jsonb_strip_nulls(jsonb_build_object('doc', d.id, 'issuer', nullif(trim(p ->> (p_key || '_issuer')), ''), 'number', num, 'expires', ends)));
end $$;

create function i9_section2(p_form uuid, p jsonb, p_signed_name text, p_how text default 'website') returns jsonb language plpgsql security definer set search_path = public as $$
declare f i9_forms; me uuid := current_person_id(); why text; short_ boolean := p ->> 'short' = 'Yes'; first_ date; papers jsonb := '[]'; r jsonb; k text; rec text := nullif(p ->> 'receipt', ''); rby date; two jsonb;
begin
  select * into f from i9_forms where id = p_form and set_aside_at is null for update;
  if not _i9_may() then return refuse('people.i9.sign', 'Only the people your district named may fill in this part.', p_form::text); end if;
  if f.id is null then return refuse('people.i9.sign', 'That form is no longer open.', p_form::text); end if;
  if f.person = me then return refuse('people.i9.sign', 'Someone else signs section 2 of your own form.', p_form::text); end if;
  first_ := coalesce(_i9_date(p ->> 'first_day'), f.first_day);
  why := coalesce(_i9_stop(), case
    when not exists (select 1 from i9_parts where form = f.id and part = 'Section 1') or f.reopened = 'Section 1' then 'They sign section 1 first.'
    when exists (select 1 from i9_parts where form = f.id and part = 'Section 2') and f.reopened is distinct from 'Section 2' and f.receipt_by is null then 'Section 2 is signed. Open it again with a reason if something on it is wrong.'
    when _i9_ssn(p) then 'Take the Social Security number out. Write only the last four digits of it here.'
    when first_ < current_date - 3650 or first_ > current_date + 365 then 'Check the first day of work.'
    when coalesce(p ->> 'set', '') not in ('a', 'bc') then 'Say whether they showed a paper from List A, or one from List B and one from List C.'
    when rec is not null and rec not in ('lost', 'stamp', 'refugee') then 'Choose the kind of receipt.'
    when rec is not null and short_ then 'A receipt can''t be taken for a job of less than three business days.'
    when rec = 'stamp' and _i9_date(p ->> 'receipt_until') is null then 'Type the day the I-551 stamp ends, or a year after they were admitted if it has none.'
    when p ->> 'saw' is distinct from 'Yes' then 'Section 2 is signed by the person who saw the papers themselves, with the new hire there.'
    when coalesce(trim(p ->> 'title'), '') = '' then 'Type your own job title.'
    when p ->> 'read' is distinct from 'Yes' then 'Read the statement and answer Yes before you sign.'
    when not _my_name(p_signed_name) then 'Sign with your full name, the way your account has it.' end);
  if why is null then
    foreach k in array case when p ->> 'set' = 'a' then array['a'] else array['b', 'c'] end loop
      r := _i9_paper(p, k, array[upper(k)]); if r ? 'bad' then why := r ->> 'bad'; exit; end if; papers := papers || (r -> 'paper');
    end loop;
    if why is null and p ->> 'set' = 'a' and nullif(trim(p ->> 'a2_title'), '') is not null then
      papers := papers || jsonb_strip_nulls(jsonb_build_object('with', trim(p ->> 'a2_title'), 'number', nullif(trim(p ->> 'a2_number'), ''), 'expires', nullif(p ->> 'a2_expires', ''))); end if;
  end if;
  if why is not null then return refuse('people.i9.sign', why, p_form::text); end if;
  rby := case rec when 'stamp' then _i9_date(p ->> 'receipt_until') when 'lost' then first_ + 90 when 'refugee' then first_ + 90 end;
  two := jsonb_build_object('papers', papers, 'receipt', rec, 'receipt_until', rby, 'first_day', first_, 'short', case when short_ then 'Yes' end, 'title', trim(p ->> 'title'), 'note', nullif(left(trim(p ->> 'note'), 1000), ''));
  perform _i9_keep(f, 'Section 2', two, p_signed_name, p_how);
  update i9_forms set first_day = first_, short_job = short_, receipt_by = rby, look_again_by = _i9_again(_i9_said(f.id, 'Section 1'), two), reopened = null, reopen_why = null where id = f.id;
  perform _paper_done(f.person, 'i9_2');
  return jsonb_build_object('allowed', true, 'say', case when rby is not null then format('Signed. The paper itself is due by %s.', _gc_day(rby)) else 'Signed. This form is complete.' end);
end $$;

create function i9_supplement_b(p_form uuid, p jsonb, p_signed_name text, p_how text default 'website') returns jsonb language plpgsql security definer set search_path = public as $$
declare f i9_forms; me uuid := current_person_id(); why text; kind text := p ->> 'kind'; r jsonb; again date; back_ date := _i9_date(p ->> 'rehired'); one jsonb; has_doc boolean := nullif(p ->> 'n_doc', '') is not null;
begin
  select * into f from i9_forms where id = p_form and set_aside_at is null for update;
  if not _i9_may() then return refuse('people.i9.sign', 'Only the people your district named may fill in this part.', p_form::text); end if;
  if f.id is null or not exists (select 1 from i9_parts where form = f.id and part = 'Section 2') then return refuse('people.i9.sign', 'Supplement B follows a form that is complete.', p_form::text); end if;
  if f.person = me then return refuse('people.i9.sign', 'Someone else signs this for your own form.', p_form::text); end if;
  one := _i9_said(f.id, 'Section 1'); again := f.look_again_by;
  why := coalesce(_i9_stop(), case
    when coalesce(kind, '') not in ('Permission to work', 'Hired again', 'Name change') then 'Say why you are filling this in.'
    when kind = 'Permission to work' and one ->> 'status' in ('citizen', 'national') then 'This is never done for someone who marked citizen or noncitizen national.'
    when kind = 'Permission to work' and f.look_again_by is null then 'Nothing on this form has an end date to look at again. Asking for papers again without one is not allowed.'
    when kind = 'Permission to work' and not has_doc then 'Choose the paper they showed. They choose which one, from List A or List C.'
    when _i9_ssn(p) then 'Take the Social Security number out. Write only the last four digits of it here.'
    when kind = 'Hired again' and (back_ is null or back_ > current_date + 365 or back_ <= f.first_day) then 'Type the day they start again.'
    when kind = 'Hired again' and back_ > f.first_day + interval '3 years' then 'It is more than three years since the first form. They fill in a new one.'
    when kind = 'Hired again' and f.look_again_by <= back_ and not has_doc then 'Their permission to work on this form has ended. Choose the paper they showed.'
    when kind = 'Name change' and coalesce(trim(p ->> 'new_last'), trim(p ->> 'new_first'), '') = '' then 'Type the part of the name that changed.'
    when p ->> 'read' is distinct from 'Yes' then 'Read the statement and answer Yes before you sign.'
    when not _my_name(p_signed_name) then 'Sign with your full name, the way your account has it.' end);
  if why is null and has_doc then
    r := _i9_paper(p, 'n', array['A', 'C']); why := r ->> 'bad';
    if why is null then again := (select _i9_date(r -> 'paper' ->> 'expires') from _i9_docs() d where d.id = p ->> 'n_doc' and d.again); end if;
  end if;
  if why is not null then return refuse('people.i9.sign', why, p_form::text); end if;
  perform _i9_keep(f, 'Supplement B', jsonb_build_object('kind', kind, 'paper', r -> 'paper', 'rehired', case when kind = 'Hired again' then back_ end, 'new_last', nullif(trim(p ->> 'new_last'), ''), 'new_first', nullif(trim(p ->> 'new_first'), ''), 'note', nullif(left(trim(p ->> 'note'), 1000), '')), p_signed_name, p_how);
  update i9_forms set look_again_by = again where id = f.id;
  if kind = 'Hired again' then   -- the new form started for this hire isn't needed
    update i9_forms set set_aside_at = now(), set_aside_why = 'Supplement B of the earlier form was used' where person = f.person and id <> f.id and set_aside_at is null and first_day = back_ and not exists (select 1 from i9_parts x where x.form = i9_forms.id);
    if found then perform _paper_done(f.person, 'i9_1', 'The earlier form was used'); perform _paper_done(f.person, 'i9_2', 'The earlier form was used'); end if;
  end if;
  return jsonb_build_object('allowed', true, 'say', case when again is not null then 'Signed. Look again by ' || _gc_day(again) || '.' else 'Signed.' end);
end $$;

create function i9_reopen(p_form uuid, p_part text, p_why text) returns jsonb language plpgsql security definer set search_path = public as $$
declare f i9_forms;
begin
  select * into f from i9_forms where id = p_form and set_aside_at is null for update;
  if not _i9_may() then return refuse('people.i9.sign', 'Only the people your district named may do this.', p_form::text); end if;
  if f.id is null or f.person = current_person_id() then return refuse('people.i9.sign', 'Someone else looks after your own form.', p_form::text); end if;
  if coalesce(p_part, '') not in ('Section 1', 'Section 2') or not exists (select 1 from i9_parts where form = f.id and part = p_part) then return refuse('people.i9.sign', 'That part isn''t signed yet.', p_form::text); end if;
  if length(trim(coalesce(p_why, ''))) < 5 then return refuse('people.i9.sign', 'Say what is wrong. It is kept with the form.', p_form::text); end if;
  update i9_forms set reopened = p_part, reopen_why = left(trim(p_why), 500) where id = f.id;
  update onboarding_items set done_at = null, done_by = null, note = 'Opened again to correct' where id = (select id from onboarding_items where person = f.person and paper = case p_part when 'Section 1' then 'i9_1' else 'i9_2' end order by due desc limit 1);
  perform _file_opened('I-9', f.id, f.person, 'Opened ' || lower(left(p_part, 1)) || substr(p_part, 2) || ' again');
  return jsonb_build_object('allowed', true, 'say', case p_part when 'Section 1' then 'They see it on My papers, to correct and sign again. What they signed before is kept.' else 'Fill in section 2 again. What was signed before is kept.' end);
end $$;

-- ---------------------------------------------------------------- what a part says, with numbers by their last four
create function _i9_facts(p_part text, s jsonb) returns jsonb language sql stable set search_path = public as $$
  select case p_part when 'Section 1' then jsonb_build_array(
      jsonb_build_array('Last name', s ->> 'last'), jsonb_build_array('First name', s ->> 'first'), jsonb_build_array('Middle initial', s ->> 'middle'), jsonb_build_array('Other last names used', s ->> 'other'),
      jsonb_build_array('Address', concat_ws(', ', s ->> 'street', s ->> 'apt', s ->> 'city', concat_ws(' ', s ->> 'state', s ->> 'zip'))), jsonb_build_array('Birth date', _gc_day((s ->> 'born')::date)), jsonb_build_array('Email', s ->> 'email'), jsonb_build_array('Phone', s ->> 'phone'),
      jsonb_build_array('Marked', _i9_status(s ->> 'status')), jsonb_build_array(coalesce(s ->> 'number_kind', 'Number'), _i9_last4(s ->> 'number')), jsonb_build_array('Issued by', s ->> 'country'), jsonb_build_array('Permission to work ends', case when s ->> 'status' = 'authorized' then coalesce(_gc_day((s ->> 'expires')::date), 'No end date') end),
      jsonb_build_array('Had help or a translator', case when s ->> 'helped' = 'Yes' then 'Yes. The helper signs Supplement A on paper' end))
    when 'Section 2' then (select coalesce(jsonb_agg(z.f order by z.o, z.i), '[]') from (
        select o, i, f from jsonb_array_elements(s -> 'papers') with ordinality x(x, o) left join _i9_docs() d on d.id = x ->> 'doc' cross join lateral (values
          (1, jsonb_build_array(case when d.id is null then 'And with it' else 'List ' || d.list end, coalesce(d.title, x ->> 'with'))), (2, jsonb_build_array('Issued by', x ->> 'issuer')), (3, jsonb_build_array('Its number', _i9_last4(x ->> 'number'))), (4, jsonb_build_array('It ends', _gc_day(_i9_date(x ->> 'expires'))))) v(i, f)) z)
      || jsonb_build_array(jsonb_build_array('Receipt', case s ->> 'receipt' when 'lost' then 'For a paper that was lost, stolen or damaged' when 'stamp' then 'Form I-94 with an I-551 stamp and a photograph' when 'refugee' then 'Form I-94 for a refugee' end), jsonb_build_array('The paper itself is due', _gc_day((s ->> 'receipt_until')::date)),
        jsonb_build_array('First day of work', _gc_day((s ->> 'first_day')::date)), jsonb_build_array('Less than three business days', s ->> 'short'), jsonb_build_array('More information', s ->> 'note'), jsonb_build_array('Signed as', s ->> 'title'))
    else jsonb_build_array(jsonb_build_array('For', s ->> 'kind'), jsonb_build_array('Day they started again', _gc_day((s ->> 'rehired')::date)), jsonb_build_array('New last name', s ->> 'new_last'), jsonb_build_array('New first name', s ->> 'new_first'),
      jsonb_build_array('Paper', (select 'List ' || d.list || ': ' || d.title from _i9_docs() d where d.id = s -> 'paper' ->> 'doc')), jsonb_build_array('Its number', _i9_last4(s -> 'paper' ->> 'number')), jsonb_build_array('It ends', _gc_day(_i9_date(s -> 'paper' ->> 'expires'))), jsonb_build_array('More information', s ->> 'note')) end
$$;

create function _i9f(p_name text, p_label text, p_kind text default 'text', p_required boolean default false, p_value text default null, p_extra jsonb default '{}') returns jsonb language sql immutable set search_path = public as $$
  select _gc_f(p_name, p_label, p_kind, p_required, p_value, jsonb_build_object('arg', 'p.' || p_name) || coalesce(p_extra, '{}'))
$$;
create function _i9_paper_fields(p_key text, p_lists text[], p_label text, p_when jsonb) returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_array(_i9f(p_key || '_doc', p_label, 'choice', true, null, jsonb_strip_nulls(jsonb_build_object('options', _i9_pick(p_lists), 'when', p_when))), _i9f(p_key || '_issuer', 'Who issued it', 'text', false, null, jsonb_strip_nulls(jsonb_build_object('when', p_when))),
    _i9f(p_key || '_number', 'Its number, if it has one', 'text', false, null, jsonb_strip_nulls(jsonb_build_object('when', p_when, 'help', 'Locked when you save. For a Social Security card, type only the last four digits.'))),
    _i9f(p_key || '_expires', 'The day it ends, if it does', 'date', false, null, jsonb_strip_nulls(jsonb_build_object('when', p_when))))
$$;
-- The steps on section 1, for the new hire
create function _i9_one_step(p_form uuid, p_how text) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_a('i9', 'Fill in and sign', 'i9_section1', jsonb_build_object('p_form', p_form, 'p', '{}'::jsonb, 'p_how', p_how), jsonb_build_array(
    _i9f('last', 'Legal last name', 'text', true), _i9f('first', 'Legal first name', 'text', true), _i9f('middle', 'Middle initial'), _i9f('other', 'Other last names you have used'),
    _i9f('street', 'Street address', 'text', true), _i9f('apt', 'Apartment'), _i9f('city', 'City', 'text', true), _i9f('state', 'State, two letters', 'text', true, 'TX'), _i9f('zip', 'ZIP code', 'text', true), _i9f('born', 'Birth date', 'date', true, null, '{"value":""}'),
    _i9f('email', 'Email', 'email'), _i9f('phone', 'Phone'),
    _i9f('status', 'I am', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', v, 'label', _i9_status(v)) order by o) from unnest(array['citizen', 'national', 'resident', 'authorized']) with ordinality x(v, o)), 'help', 'Mark what is true. Nobody at the district picks this for you.')),
    _i9f('r_number', 'USCIS or A-Number', 'text', true, null, '{"arg":"p.number","blank":"omit","when":{"field":"status","is":"resident"},"help":"Locked when you save."}'),
    _i9f('ends', 'Does your permission to work have an end date?', 'yesno', true, null, '{"when":{"field":"status","is":"authorized"}}'),
    _i9f('expires', 'The day it ends', 'date', false, null, '{"when":{"field":"ends","is":"Yes"}}'),
    _i9f('number_kind', 'Which number you will give', 'choice', true, null, '{"when":{"field":"status","is":"authorized"},"options":["USCIS or A-Number","Form I-94 admission number","Foreign passport number"]}'),
    _i9f('a_number', 'The number', 'text', true, null, '{"arg":"p.number","blank":"omit","when":{"field":"status","is":"authorized"},"help":"Locked when you save."}'),
    _i9f('country', 'Country that issued the passport', 'text', false, null, '{"when":{"field":"number_kind","is":"Foreign passport number"}}'),
    _i9f('helped', 'Did someone help you fill this in, or translate it?', 'yesno', true, null, '{"help":"If so, they sign a page of their own, on paper. Ask Human Resources for Supplement A."}'),
    _i9f('read', _i9_words('Section 1'), 'yesno', true, null, '{"help":"Read it, then answer Yes."}'),
    _gc_f('p_signed_name', 'Sign with your full name', 'text', true)),
    '{"title":"Form I-9, section 1","submit":"Sign it","done":"{say}","style":"primary","intro":"Federal law asks every new hire for this. Only the people your district named may read it. The form also has a box for your Social Security number. It is not collected here. You may write it on the paper form, or leave it blank."}')
$$;

-- My papers: section 1 to sign, what I signed, and the lists to choose from
select pg_temp.swap('_paper_mine(onboarding_items,text)', $x$  end if;
  return '{}';$x$, $x$  elsif i.paper = 'i9_1' then
    declare f i9_forms; s jsonb; begin
      select * into f from i9_forms where person = i.person and set_aside_at is null order by abs(first_day - i.due), first_day desc limit 1;
      if f.id is null or _i9_stop() is not null then return jsonb_build_object('detail', coalesce(_i9_stop(), 'Ask Human Resources about this one.')); end if;
      if i.done_at is null then return jsonb_build_object('detail', case when f.reopened = 'Section 1' then 'Human Resources asked you to correct it: ' || f.reopen_why else 'Due by your first day.' end, 'actions', jsonb_build_array(_i9_one_step(f.id, p_how))); end if;
      s := _i9_said(f.id, 'Section 1');
      return jsonb_strip_nulls(jsonb_build_object('detail', 'Signed. Open it to read what you signed.', 'facts', case when s is not null then _i9_facts('Section 1', s) end));
    end;
  elsif i.paper = 'i9_2' then
    return case when i.done_at is null then jsonb_build_object('detail', 'Bring your documents on or soon after your first day. You choose which ones, from the lists below.') else '{}'::jsonb end;
  end if;
  return '{}';$x$);
create function _i9_lists_to_read() returns jsonb language sql stable set search_path = public as $$
  select _gc_sec('Papers you may show for the I-9', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', l.title, 'body', (select string_agg('• ' || d.title, E'\n' order by d.o) from (select x.*, row_number() over () o from _i9_docs() x) d where d.list = l.id))) order by l.id)
      from (values ('A', 'List A: one of these is enough by itself'), ('B', 'List B: one of these, with one from List C'), ('C', 'List C: one of these, with one from List B')) l(id, title)), null,
    '{"read":true,"text":"Show one paper from List A, or one from List B and one from List C. You choose. Nobody may tell you which to bring or ask for more.","footer":"A receipt for replacing a lost, stolen or damaged paper is accepted for 90 days, unless the job is for less than three business days. The lists come from the government''s I-9 handbook, read December 29, 2026."}')
$$;
create or replace function _my_papers_more() returns jsonb language sql stable security definer set search_path = public as $$
  select case when exists (select 1 from onboarding_items where person = current_person_id() and paper = 'i9_2' and done_at is null) and _i9_stop() is null then jsonb_build_array(_i9_lists_to_read()) else '[]'::jsonb end
$$;

-- ---------------------------------------------------------------- I-9 forms: the people named
create function people_i9_forms_screen(p_args jsonb) returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare ref text := p_args ->> 'ref'; how text := case when coalesce((p_args ->> 'web')::boolean, false) then 'website' else 'phone' end; may boolean := _i9_may(); names boolean := check_authority(current_person_id(), 'people.i9.name', 'human_resources') is null; q text := nullif(lower(trim(coalesce(p_args ->> 'q', ''))), '');
  f i9_forms; p people; secs jsonb := '[]'; acts jsonb := '[]'; rows_ jsonb; who_ jsonb; pick jsonb; today date := (now() at time zone _tz())::date; c record; one jsonb; has1 boolean; has2 boolean; pr record; ku date;
begin
  if not _hr_sees() then return null; end if;
  if _newhire_mode('hr_i9_here') = 'off' then return jsonb_build_object('intro', 'The federal Form I-9 for each new hire.', 'private', true, 'empty', _newhire_off('The I-9 in K12 Stack'), 'sections', '[]'::jsonb); end if;
  if ref is not null and may and ref ~ '^[0-9a-f-]{36}$' then
    select * into f from i9_forms where id = ref::uuid; select * into p from people where id = f.person;
    if f.id is null or f.person = current_person_id() then return null; end if;
    if _i9_stop() is not null then return jsonb_build_object('title', _hire_strip(p.full_name), 'private', true, 'empty', _i9_stop(), 'sections', '[]'::jsonb); end if;
    perform _file_opened('I-9', f.id, f.person);
    has1 := exists (select 1 from i9_parts where form = f.id and part = 'Section 1') and f.reopened is distinct from 'Section 1';
    has2 := exists (select 1 from i9_parts where form = f.id and part = 'Section 2') and f.reopened is distinct from 'Section 2';
    for pr in select x.*, row_number() over (partition by part order by seq desc) n, _hire_strip(pp.full_name) nm from i9_parts x join people pp on pp.id = x.signed_by where x.form = f.id order by case x.part when 'Section 1' then 1 when 'Section 2' then 2 else 3 end, x.seq desc loop
      one := extensions.pgp_sym_decrypt(pr.said_enc, _sis_key())::jsonb;
      secs := secs || jsonb_build_array(_gc_sec(pr.part || case when pr.n > 1 and pr.part <> 'Supplement B' then ', as signed before' else '' end, jsonb_build_array(_gc_row(jsonb_build_object('id', pr.id, 'title', 'Signed by ' || pr.signed_name, 'detail', to_char(pr.signed_at at time zone _tz(), 'FMMon FMDD, YYYY, FMHH12:MI am') || case pr.how when 'phone' then ', on the phone' else ', on the website' end || coalesce('. Corrected: ' || pr.why, ''),
        'status', case when pr.n > 1 and pr.part <> 'Supplement B' then 'Replaced' end, 'facts', _i9_facts(pr.part, one), 'body', pr.statement)))));
    end loop;
    if f.set_aside_at is null then
      if not has1 then secs := jsonb_build_array(_gc_sec('Section 1', '[]', 'They haven''t signed their part yet. They find it on My papers.')) || secs;
      elsif not has2 or f.receipt_by is not null then
        acts := acts || jsonb_build_array(_gc_a('two', case when f.receipt_by is not null and has2 then 'Record the paper itself' else 'Fill in section 2' end, 'i9_section2', jsonb_build_object('p_form', f.id, 'p', '{}'::jsonb, 'p_how', how), jsonb_build_array(
            _i9f('set', 'What they chose to show', 'choice', true, null, '{"options":[{"value":"a","label":"One paper from List A"},{"value":"bc","label":"One from List B and one from List C"}]}'))
          || _i9_paper_fields('a', array['A'], 'The List A paper', '{"field":"set","is":"a"}')
          || jsonb_build_array(_i9f('a2_title', 'A paper that goes with it, such as Form I-94', 'text', false, null, '{"when":{"field":"set","is":"a"}}'), _i9f('a2_number', 'Its number', 'text', false, null, '{"when":{"field":"set","is":"a"}}'), _i9f('a2_expires', 'The day it ends', 'date', false, null, '{"when":{"field":"set","is":"a"}}'))
          || _i9_paper_fields('b', array['B'], 'The List B paper', '{"field":"set","is":"bc"}') || _i9_paper_fields('c', array['C'], 'The List C paper', '{"field":"set","is":"bc"}')
          || jsonb_build_array(_i9f('receipt', 'Was one of them a receipt?', 'choice', false, null, '{"none":"No, the paper itself","options":[{"value":"lost","label":"Yes, for a paper that was lost, stolen or damaged"},{"value":"stamp","label":"Yes, a Form I-94 with an I-551 stamp and a photograph"},{"value":"refugee","label":"Yes, a Form I-94 for a refugee"}]}'),
            _i9f('receipt_until', 'The day the stamp ends', 'date', false, null, '{"when":{"field":"receipt","is":"stamp"},"help":"A year after they were admitted if it has no date."}'),
            _i9f('first_day', 'First day of work', 'date', true, f.first_day::text), _i9f('short', 'Is the job for less than three business days?', 'yesno', true, case when f.short_job then 'Yes' else 'No' end), _i9f('note', 'More information', 'long'),
            _i9f('saw', 'I saw the papers myself, with the person there', 'yesno', true), _i9f('title', 'Your job title', 'text', true, (select title from people where id = current_person_id())), _i9f('read', _i9_words('Section 2'), 'yesno', true, null, '{"help":"Read it, then answer Yes."}'), _gc_f('p_signed_name', 'Sign with your full name', 'text', true)),
          '{"title":"Form I-9, section 2","submit":"Sign it","done":"{say}","style":"primary","intro":"Write down what they chose to show. Don''t ask for a certain paper, or for more than one List A paper or one each from B and C."}')); end if;
      if has2 then acts := acts || jsonb_build_array(_gc_a('supp', 'Fill in Supplement B', 'i9_supplement_b', jsonb_build_object('p_form', f.id, 'p', '{}'::jsonb, 'p_how', how), jsonb_build_array(
            _i9f('kind', 'Why', 'choice', true, null, '{"options":[{"value":"Permission to work","label":"Permission to work is ending"},{"value":"Hired again","label":"Hired again within three years"},{"value":"Name change","label":"Their name changed"}]}'),
            _i9f('rehired', 'The day they start again', 'date', false, null, '{"when":{"field":"kind","is":"Hired again"}}'), _i9f('new_last', 'New last name, if it changed'), _i9f('new_first', 'New first name, if it changed'))
          || jsonb_build_array(_i9f('n_doc', 'The paper they chose to show, if one is needed', 'choice', false, null, jsonb_build_object('options', _i9_pick(array['A', 'C']), 'none', 'None needed')), _i9f('n_number', 'Its number'), _i9f('n_expires', 'The day it ends', 'date'), _i9f('note', 'More information', 'long'),
            _i9f('read', _i9_words('Supplement B'), 'yesno', true, null, '{"help":"Read it, then answer Yes."}'), _gc_f('p_signed_name', 'Sign with your full name', 'text', true)),
          '{"title":"Form I-9, Supplement B","submit":"Sign it","done":"{say}"}')); end if;
      if has1 then acts := acts || jsonb_build_array(_gc_a('again', 'Open a part to correct it', 'i9_reopen', jsonb_build_object('p_form', f.id), jsonb_build_array(_gc_f('p_part', 'Which part', 'choice', true, null, jsonb_build_object('options', case when has2 then '["Section 1","Section 2"]'::jsonb else '["Section 1"]'::jsonb end)), _gc_f('p_why', 'What is wrong', 'text', true)),
          '{"done":"{say}","intro":"What was signed stays. The correction is signed beside it."}')); end if;
    end if;
    ku := _i9_keep_until(f);
    return _gc_strip(jsonb_build_object('title', 'I-9: ' || _hire_strip(p.full_name), 'private', true, 'back', '{"screen":"I-9 forms","label":"All I-9 forms"}'::jsonb, 'actions', acts,
      'note', case when f.set_aside_at is not null then 'Not needed: ' || f.set_aside_why end,
      'tiles', jsonb_build_array(_gc_tile('First day', _gc_day(f.first_day))) || case when not has2 then jsonb_build_array(_gc_tile('Section 2 is due', _gc_day(case when f.short_job then f.first_day else _weekdays_after(f.first_day, 3) end), case when today > case when f.short_job then f.first_day else _weekdays_after(f.first_day, 3) end then 'bad' end)) else '[]'::jsonb end
        || case when f.receipt_by is not null then jsonb_build_array(_gc_tile('The paper itself is due', _gc_day(f.receipt_by), case when f.receipt_by < today then 'bad' else 'warn' end)) else '[]'::jsonb end || case when f.look_again_by is not null then jsonb_build_array(_gc_tile('Look again by', _gc_day(f.look_again_by), case when f.look_again_by <= today + 30 then 'bad' when f.look_again_by <= today + 90 then 'warn' end)) else '[]'::jsonb end
        || case when ku is not null then jsonb_build_array(_gc_tile('Keep until', _gc_day(ku), null, 'Three years from the hire or one from the last day, whichever is later')) else '[]'::jsonb end,
      'sections', secs || jsonb_build_array(_gc_sec('Who opened this form', (select jsonb_agg(_gc_row(jsonb_build_object('id', o.id::text, 'title', _hire_strip(w.full_name), 'detail', o.did, 'value', to_char(o.at at time zone _tz(), 'FMMon FMDD, YYYY, FMHH12:MI am'))) order by o.at desc, o.id desc) from (select h.* from hr_file_opens h where h.what = 'I-9' and h.ref = f.id order by h.at desc, id desc limit 40) o join people w on w.id = o.who), 'Nobody yet.'))));
  end if;
  select null::jsonb as list_, 0::bigint as w1, 0::bigint as w2, 0::bigint as late, 0::bigint as again into c;
  if may then
    with y as (select x.*, pp.full_name, pp.title job, s1.hit is not null and x.reopened is distinct from 'Section 1' as did1, s2.hit is not null and x.reopened is distinct from 'Section 2' as did2, case when x.short_job then x.first_day else _weekdays_after(x.first_day, 3) end as due2, _i9_keep_until(x) as ku
                 from i9_forms x join people pp on pp.id = x.person left join lateral (select 1 hit from i9_parts where form = x.id and part = 'Section 1' limit 1) s1 on true left join lateral (select 1 hit from i9_parts where form = x.id and part = 'Section 2' limit 1) s2 on true
                where x.set_aside_at is null and x.person <> current_person_id()),
    z as (select y.*, case when not did1 and first_day < today then 'Section 1 is late' when not did1 then 'Waiting for their part' when not did2 and due2 < today then 'Section 2 is late' when not did2 then 'Ready for section 2' when receipt_by < today then 'The paper itself is late' when receipt_by is not null then 'On a receipt'
                   when look_again_by < today then 'Look again now' when look_again_by <= today + 90 then 'Look again soon' else 'Complete' end st from y)
    select (select jsonb_agg(_gc_row(jsonb_build_object('id', a.id, 'title', _hire_strip(a.full_name), 'detail', concat_ws(' · ', a.job, 'First day ' || _gc_day(a.first_day), 'Keep until ' || _gc_day(a.ku)), 'status', a.st, 'tone', case when a.st ~ 'late|now' then 'bad' when a.st = 'Complete' then 'ok' when a.st ~ 'soon|receipt' then 'warn' end,
        'value', case when a.st ~ 'ection 2' then 'Due ' || _gc_day(a.due2) when a.st ~ 'paper|receipt' then 'By ' || _gc_day(a.receipt_by) when a.st ~ 'Look' then 'By ' || _gc_day(a.look_again_by) when not a.did1 then 'Due ' || _gc_day(a.first_day) end, 'open', jsonb_build_object('screen', 'I-9 forms', 'ref', a.id))) order by a.n)
              from (select z.*, row_number() over (order by z.st = 'Complete', least(case when not z.did1 then z.first_day end, case when not z.did2 then z.due2 end, z.receipt_by, z.look_again_by), z.full_name) n from z where case when q is null then z.st <> 'Complete' or z.started_at > now() - interval '30 days' else lower(z.full_name) like '%' || replace(replace(q, '%', ''), '_', '') || '%' end) a where a.n <= 100) list_,
      (select count(*) from z where not did1) w1, (select count(*) from z where did1 and not did2) w2, (select count(*) from z where st ~ 'late|now') late, (select count(*) from z where receipt_by is not null or look_again_by <= today + 90) again into c;
    secs := jsonb_build_array(_gc_sec(case when q is null then 'To do, and new' else 'People who match' end, c.list_, 'Nothing is waiting.', '{"footer":"Opening a form is written on its own list. Search a name to see a finished one."}'));
  end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', _hire_strip(pp.full_name), 'detail', concat_ws(' · ', pp.title, 'Named by ' || _hire_strip(nb.full_name) || ' on ' || _gc_day((x.named_at at time zone _tz())::date)),
      'actions', case when names then jsonb_build_array(_gc_a('off', 'Take off', 'i9_name_person', jsonb_build_object('p_person', x.person, 'p_on', false), '[]', '{"style":"destructive","confirm":"They can no longer open these forms.","done":"{say}"}')) end)) order by pp.full_name) into who_
    from i9_people x join people pp on pp.id = x.person left join people nb on nb.id = x.named_by where x.ended_at is null;
  if names then select jsonb_agg(jsonb_build_object('value', a.person_id, 'label', _hire_strip(a.full_name) || ', ' || coalesce(a.title, '')) order by a.full_name) into pick
      from (select distinct r.person_id, pp.full_name, pp.title from role_assignments r join people pp on pp.id = r.person_id and pp.active and pp.level < 5 where r.department_id = 'human_resources' and assignment_active(r) and not exists (select 1 from i9_people x where x.person = r.person_id and x.ended_at is null)
            union select pp.id, pp.full_name, pp.title from people pp where pp.active and pp.level = 4 and chief_over(pp.id, 'human_resources') and not exists (select 1 from i9_people x where x.person = pp.id and x.ended_at is null)) a; end if;
  return _gc_strip(jsonb_build_object('intro', 'The federal Form I-9 for each new hire. Kept apart from everything else in Human Resources.', 'private', true,
    'note', case when not may then 'Only the people named below may open these forms.' end, 'search', case when may then jsonb_build_object('prompt', 'Find a person', 'q', p_args ->> 'q') end,
    'tiles', case when may then jsonb_build_array(_gc_tile('Waiting for the new hire', _sc_int(c.w1)), _gc_tile('Ready for section 2', _sc_int(c.w2)), _gc_tile('Late', _sc_int(c.late), case when c.late > 0 then 'bad' end), _gc_tile('Receipts and end dates in 90 days', _sc_int(c.again), case when c.again > 0 then 'warn' end)) end,
    'sections', secs || jsonb_build_array(_gc_sec('Who may see these forms', who_, 'Nobody yet. The head of Human Resources names them.', jsonb_strip_nulls(jsonb_build_object('actions', case when names and pick is not null then jsonb_build_array(_gc_a('name', 'Name someone', 'i9_name_person', '{"p_on":true}', jsonb_build_array(_gc_f('p_person', 'Who', 'choice', true, null, jsonb_build_object('options', pick))), '{"done":"{say}"}')) end,
      'footer', 'Name as few people as the work needs.'))))));
end $$;
select _register_provider('screen', 'people.i9_forms', 'people', 'people_i9_forms_screen(jsonb)', 'hr/I-9 forms');
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'I-9 forms', array[]::text[]);
select _register_app_screen('hr', 'I-9 forms', 'Human Resources', 'I-9 forms', 'checkmark.rectangle', '_app_menu_may(text,text)', 39);

revoke all on function _i9_sealed(), _file_opened(text, uuid, uuid, text), _i9_may(), i9_name_person(uuid, boolean), _i9_docs(), _i9_pick(text[]), _i9_status(text), _i9_words(text), _i9_said(uuid, text), _i9_last4(text), _i9_keep(i9_forms, text, jsonb, text, text), _i9_key(), _i9_stop(), _i9_ssn(jsonb), _i9_date(text),
  _i9_again(jsonb, jsonb), _i9_keep_until(i9_forms), _i9_start(uuid, date), i9_section1(uuid, jsonb, text, text), _i9_paper(jsonb, text, text[]), i9_section2(uuid, jsonb, text, text), i9_supplement_b(uuid, jsonb, text, text), i9_reopen(uuid, text, text), _i9_facts(text, jsonb),
  _i9f(text, text, text, boolean, text, jsonb), _i9_paper_fields(text, text[], text, jsonb), _i9_one_step(uuid, text), _i9_lists_to_read(), people_i9_forms_screen(jsonb) from public, anon, authenticated;
grant execute on function i9_name_person(uuid, boolean), i9_section1(uuid, jsonb, text, text), i9_section2(uuid, jsonb, text, text), i9_supplement_b(uuid, jsonb, text, text), i9_reopen(uuid, text, text) to authenticated;
select _hand_functions_to_app();
