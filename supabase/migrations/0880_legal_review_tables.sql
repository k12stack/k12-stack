-- 0880: a legal review for each district's own counsel, first part: the tables and the gates (docs/design/legal-review.md).
-- Owner, Dec 29, 2026: K12 Stack's build waits for no lawyer. What a lawyer has to decide is decided in each district, by that district's own counsel.
--
-- law_sources        the laws somebody opened at their official page: the page, the day, and what it says. A copy of core/tests/law_sources.json
--                    (core/tests/legal_review_law.test.mjs compares them). Law is in effect by itself. Counsel may raise a concern about one.
-- counsel_gates      what stays shut in a real district until its questions are answered, and the district's own switch that has to be on too.
-- counsel_questions  what counsel answers, one question at a time. The questions themselves are loaded by 0885.
-- counsel_answers    a district's answers. The one with no ended_at counts; the older ones stay as the record. No policy lets anybody read this table:
--                    counsel_advice (0881) shows the words to that district's counsel and superintendent, and writes down each opening.
--                    A question that starts with "law:" is a concern about that law, and one that starts with "setting:" is an answer about a setting (0074).
-- Space: the first three hold about 100 small rows for everybody. A district adds one row for each answer: about 1 KB each, so under 200 KB a district.
-- Checks: core/tests/legal_review.test.sql, core/tests/legal_review_gates.test.sql.
create table law_sources (citation text primary key, source text not null check (source ~ '^https://'), read_on date not null, says text not null);
comment on table law_sources is 'Universal. Each law K12 Stack rests on, its official page, the day it was read and what it says. Written only by migrations; the same as core/tests/law_sources.json.';
create table counsel_gates (
  key text primary key check (key ~ '^[a-z0-9_]+$'), label text not null, stack text, opens text not null, setting text, office text not null, sort int not null default 100);
comment on table counsel_gates is 'Universal. What stays shut in a real district until its own counsel has approved every question of the gate (_counsel_ok). setting: the district''s own switch, which must be on too. office: who turns it on.';
create table counsel_questions (
  key text primary key check (key !~ '^(law|setting|rule|conflict|court_order|age18):'), step text not null, step_sort int not null default 100, sort int not null default 100, title text not null check (length(title) between 1 and 60),
  question text not null, built text not null, why text not null, choices jsonb check (choices is null or jsonb_typeof(choices) = 'array'), gate text references counsel_gates(key), stacks text[] not null default '{}',
  citations text[] not null default '{}', setting text, version int not null default 1 check (version > 0), retired boolean not null default false);
comment on table counsel_questions is 'Universal. The questions each district''s counsel answers in Legal review. choices null: approve, ask for a change, not here, still looking. version goes up when a new answer is needed.';
create index counsel_questions_gate on counsel_questions (gate) where gate is not null;
do $$ declare t text; begin
  foreach t in array array['law_sources', 'counsel_gates', 'counsel_questions'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('create policy app_read on %I for select to k12_app using (true)', t);
    execute format('revoke all on %I from anon, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

create table counsel_answers (
  id uuid primary key default gen_random_uuid(), question text not null, version int not null, decision text not null check (decision in ('approve', 'change', 'not_here', 'later')), choice text,
  advice text check (length(advice) <= 20000), reference text check (length(reference) <= 500), answered_by uuid not null references people(id) deferrable, answered_at timestamptz not null default now(), ended_at timestamptz,
  on_word boolean not null default false, word_of text, check (not on_word or (word_of is not null and reference is not null)));
comment on table counsel_answers is 'Legal advice to one district. advice and reference are read only through counsel_advice (0881), by that district''s counsel and superintendent, and each opening is logged. Never in the API, search, AI, notices or a full copy.';
comment on column counsel_answers.on_word is 'Entered by somebody the superintendent named, on the word of a lawyer outside the district (word_of), with where that lawyer wrote it (reference).';
select _org_table('counsel_answers');
select _legal_hold_guard_on('counsel_answers');
create unique index counsel_answers_now on counsel_answers (org_id, question) where ended_at is null;
create index counsel_answers_by on counsel_answers (answered_by);
revoke all on counsel_answers from anon, authenticated;

-- Does this question apply here? With no stack named it always does. A name is a stack (business_office) or one of its modules (payroll).
create function _counsel_applies(p_stacks text[]) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(cardinality(p_stacks), 0) = 0
    or exists (select 1 from org_stacks s where s.org_id = current_org() and (s.stack_id = any (p_stacks) or exists (select 1 from catalog_departments d where d.stack_id = s.stack_id and d.app_id = any (p_stacks))))
$$;
-- How many questions of a gate this district's counsel has not approved. Null: no question of it applies here, so nothing says it may open.
create function _counsel_left(p_gate text) returns int language sql stable security definer set search_path = public as $$
  select case when count(*) > 0 then (count(*) filter (where a.id is null))::int end
    from counsel_questions q left join counsel_answers a on a.question = q.key and a.version = q.version and a.ended_at is null and a.decision = 'approve'
   where q.gate = p_gate and not q.retired and _counsel_applies(q.stacks)
$$;
-- May this open here? Made-up people (a demo, a sandbox, a practice district) need no lawyer. A real district needs its own counsel's yes to every question.
create function _counsel_ok(p_gate text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from counsel_gates where key = p_gate)
     and coalesce((select o.kind in ('demo', 'sandbox') from organizations o where o.id = current_org()) or _counsel_left(p_gate) = 0, false)
$$;
-- Why it is off, in a sentence for the screen of the thing itself, or null. Never what counsel wrote.
create function _counsel_wait(p_gate text) returns text language sql stable security definer set search_path = public as $$
  select case when _counsel_ok(p_gate) then null when g.key is null then 'This is off for this district.'
      when _counsel_left(p_gate) is null then format('%s is off. There is no question about it in Legal review yet for the district''s counsel to answer.', g.label)
      when x.no > 0 then format('%s is off. The district''s counsel answered in Legal review that this district won''t use it.', g.label)
      when x.change > 0 and x.change = _counsel_left(p_gate) then format('%s is off until a change the district''s counsel asked for in Legal review is made.', g.label)
      else format('%s is off until the district''s counsel finishes %s in Legal review.', g.label, _n_words(_counsel_left(p_gate), 'question', 'questions')) end
    from (select 1) one left join counsel_gates g on g.key = p_gate
    cross join lateral (select count(*) filter (where a.decision = 'not_here') as no, count(*) filter (where a.decision = 'change') as change
      from counsel_questions q join counsel_answers a on a.question = q.key and a.version = q.version and a.ended_at is null where q.gate = p_gate and not q.retired and _counsel_applies(q.stacks)) x
$$;

insert into counsel_gates (key, label, stack, opens, setting, office, sort) values
  ('w4', 'Using W-4s from K12 Stack', 'payroll', 'Employees sign their Form W-4 here, and Payroll figures federal income tax from it.', 'payroll_w4_rules', 'The chief over Payroll', 10),
  ('orders', 'Taking orders from pay', 'payroll', 'Child support, levies and other orders are taken from pay, within the legal limits.', 'payroll_order_rules', 'The chief over Payroll', 20),
  ('w2_copies', 'Giving employees their W-2 figures', 'payroll', 'Each employee sees and prints their own W-2 figures.', 'full_numbers', 'The chief over Payroll', 30),
  ('i9', 'The I-9 in K12 Stack', 'people', 'New hires fill in their part of the federal Form I-9 here, and Human Resources records the documents it saw.', 'hr_i9_here', 'The head of Human Resources', 40),
  ('newhire_list', 'The list of new hires for the State', 'people', 'Each new hire is listed with the day the State must hear by. K12 Stack never sends the report.', 'hr_newhire_report_here', 'The head of Human Resources', 50)
on conflict (key) do update set label = excluded.label, stack = excluded.stack, opens = excluded.opens, setting = excluded.setting, office = excluded.office, sort = excluded.sort;
insert into law_sources (citation, source, read_on, says) values
  ('8 CFR § 274', 'https://www.ecfr.gov/current/title-8/chapter-I/subchapter-B/part-274a/subpart-A/section-274a.2', '2026-12-29', 'Section 274a.2: the person fills in section 1 at hire, the employer section 2 within three business days, and the form is kept three years from hire or one year after leaving, whichever is later.'),
  ('8 U.S.C. § 1324a', 'https://uscode.house.gov/us/usc/t8/chapter12-subchapterII-partVIII.html', '2026-12-29', 'Subsection (b): the employer attests that it examined the documents, and keeps the form for inspection. Only the first part of the page was read.'),
  ('8 U.S.C. § 1324b', 'https://uscode.house.gov/us/usc/119-120/t8/s1324b/', '2026-12-29', 'Subsection (a)(6): asking for more or different documents than are required, or refusing ones that look genuine, is an unfair practice when done to discriminate.'),
  ('11 U.S.C. § 362', 'https://uscode.house.gov/us/usc/t11/s362/', '2026-12-29', 'A filing stops the collection of earlier claims (a)(6). It does not stop withholding for a domestic support obligation (b)(2)(C).'),
  ('11 U.S.C. § 1325', 'https://uscode.house.gov/us/usc/t11/s1325/', '2026-12-29', 'Subsection (c): after a plan is confirmed the court may order an employer to pay part or all of the income to the trustee.'),
  ('15 U.S.C. § 1673', 'https://uscode.house.gov/us/usc/t15/s1673/', '2026-12-29', 'At most 25 percent of disposable earnings, or what is over 30 times the minimum hourly wage if that is less. Support orders have higher limits of 50 to 65 percent.'),
  ('20 U.S.C. § 1095a', 'https://uscode.house.gov/us/usc/t20/s1095a/', '2026-12-29', 'At most 15 percent of disposable pay for a defaulted student loan, unless the person agrees in writing to more. The employer is liable for what it fails to withhold.'),
  ('26 U.S.C. § 6334', 'https://uscode.house.gov/us/usc/t26/s6334/', '2026-12-29', 'What a levy leaves: earnings needed for a child support judgment (a)(8), and an exempt amount for each pay period (a)(9), (d).'),
  ('34 CFR § 34', 'https://www.ecfr.gov/current/title-34/subtitle-A/part-34', '2026-12-29', 'Garnishment by the Department of Education for a debt: the part as a whole.'),
  ('34 CFR § 34.3', 'https://www.ecfr.gov/current/title-34/subtitle-A/part-34', '2026-12-29', 'Disposable pay is what is left after health insurance premiums and amounts the law requires to be withheld.'),
  ('34 CFR § 34.19', 'https://www.ecfr.gov/current/title-34/subtitle-A/part-34', '2026-12-29', 'The employer withholds the lesser of the order''s amount and what is over 30 times the minimum wage.'),
  ('34 CFR § 34.20', 'https://www.ecfr.gov/current/title-34/subtitle-A/part-34', '2026-12-29', 'Which order comes first when there are several. Family support orders come ahead.'),
  ('Fam. Code § 101.010', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.101.htm', '2026-12-29', 'Disposable earnings: what is left after amounts the law requires, union dues, required retirement and health cover for the person and the children.'),
  ('Fam. Code § 158.008', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm', '2026-12-29', 'A support withholding order comes ahead of any other garnishment or assignment of earnings.'),
  ('Fam. Code § 158.009', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm', '2026-12-29', 'Support withholding may not pass 50 percent of disposable earnings.'),
  ('Fam. Code § 158.207', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm', '2026-12-29', 'With several support orders the employer meets each as far as it can, and shares what the 50 percent limit allows, current support first.'),
  ('Fam. Code § 158.211', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm', '2026-12-29', 'When the person leaves, the employer tells the court or agency and the person owed within seven days.'),
  ('Fam. Code § 158.215', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm', '2026-12-29', 'A lump sum of 500 dollars or more is reported to the agency before it is paid, and held for up to 10 days.'),
  ('Fam. Code § 234.101', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.234.htm', '2026-12-29', 'Who is an employee, an employer and a newly hired employee for the State''s directory of new hires.'),
  ('Fam. Code § 234.105', 'https://tcss.legis.texas.gov/resources/FA/htm/FA.234.htm', '2026-12-29', 'A penalty of up to 25 dollars for each new hire knowingly not reported, and up to 500 where the two agree not to.')
on conflict (citation) do update set source = excluded.source, read_on = excluded.read_on, says = excluded.says;

revoke all on function _counsel_applies(text[]), _counsel_left(text), _counsel_ok(text), _counsel_wait(text) from public, anon, authenticated;
select _hand_functions_to_app();
