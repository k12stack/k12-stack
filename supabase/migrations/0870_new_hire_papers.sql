-- 0870: new hire paperwork as one list, for the person and for Human Resources (rivals audit, December 2026).
-- The person   opens My papers on the website or the phone, before the first day, and finds the steps in order: the W-4, their part of the I-9
--              (0871), the numbers Payroll needs, where their pay goes, and the district's own notices to sign. Each step closes itself
--              when the thing is done. Nothing here signs for anyone.
-- HR           opens New hires and sees who has done what, what is late, and who did it.
-- The notices  are the district's own documents: a signature template (0843) and which new hires sign it. Hiring someone sends each one as an
--              envelope of its own, and signing it closes the step. The signed copy stays with Signatures.
-- The numbers  the Social Security number, the legal name and the bank account go in only through save_my_number (0606). None is asked for here.
-- One list     a step is a row in onboarding_items (0016) with its kind of paper, so My HR, My day and Onboarding show the same one.
--
-- OFF IN REAL DISTRICTS. _newhire_mode() says 'off' for a real district until _real_newhire_open() is changed by a migration, after counsel, and
-- the district turns its own switch on. Then the district's plain checklist (0016) is all there is, as before. Demo and practice districts: on.
--
-- Rules read, none confirmed by counsel (docs/counsel/payroll-and-new-hires.md has them all):
--   A new employee is asked for a Form W-4. IRS Publication 15, irs.gov/publications/p15, read Dec 29, 2026.
--   Section 1 of the I-9 is due by the first day, section 2 within three business days of it. 8 CFR 274a.2(b)(1), law.cornell.edu/cfr/text/8/274a.2,
--   and USCIS handbook M-274 parts 3 and 4, uscis.gov, read Dec 29, 2026. Built in 0871; the due dates are _hire_papers here.
-- Space: a handful of small rows for each hire, one small row for each notice a district sets up. No timed job of its own.
-- Checks: stacks/people/tests/new_hire_papers.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0870: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------------------------------------------------------------- the switch
create function _real_newhire_open() returns boolean language sql immutable set search_path = public as $$ select false $$;
comment on function _real_newhire_open() is 'The lock on the I-9 and the new hire report for every real district at once. Change it only by a migration, after counsel has read docs/counsel/payroll-and-new-hires.md.';
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, 'false'::jsonb, 'A district choice, after its own counsel agrees. UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Human Resources', x.l, x.d, 'boolean', 'department:human_resources'
  from organizations o cross join (values
    ('hr_i9_here', 'Fill in the I-9 in K12 Stack', 'New hires fill in their part of the federal Form I-9 here, and the people you name record the documents they saw. K12 Stack keeps this off for every real district until counsel has checked it. Until then use the paper form.'),
    ('hr_newhire_report_here', 'List new hires to report to the State', 'Lists each new hire with the day the State must hear by. K12 Stack never sends the report. It keeps this off for every real district until counsel has checked it.')) x(k, l, d)
on conflict do nothing;
-- made-up: a demo or practice district. real: a district, once both locks are open. off: anyone else.
create function _newhire_mode(p_key text) returns text language sql stable security definer set search_path = public as $$
  select case when o.kind in ('demo', 'sandbox') then 'made-up' when _real_newhire_open() and hr_setting_bool(p_key, false) then 'real' else 'off' end from organizations o where o.id = current_org()
$$;
create function _newhire_off(p_what text) returns text language sql immutable set search_path = public as $$
  select format('%s is off for this district. K12 Stack keeps it off until counsel has checked it. Use the paper form until then.', p_what)
$$;

-- ---------------------------------------------------------------- the steps
alter table onboarding_items add column paper text check (paper in ('w4', 'numbers', 'deposit', 'i9_1', 'i9_2', 'notice')),
  add column notice uuid, add column envelope uuid references sig_envelopes(id) on delete set null, add column told jsonb not null default '{}';
comment on column onboarding_items.paper is 'The kind of paper this step is (0870). Null for a step of the district''s own checklist.';
create index onboarding_items_envelope on onboarding_items (envelope) where envelope is not null;
create index onboarding_items_open on onboarding_items (org_id, due) where done_at is null;

-- The district's own documents a new hire signs: a shared signature template, and which hires.
create table hire_notices (
  id uuid primary key default gen_random_uuid(), template uuid not null references sig_templates(id), title text not null check (length(trim(title)) between 1 and 160),
  who text not null check (who in ('Everyone', 'Teachers', 'Hourly staff', 'Salaried staff', 'Substitutes', 'One job title')), job text, days int not null default 0 check (days between -60 and 90),
  added_by uuid references people(id) default current_person_id(), added_at timestamptz not null default now(), ended_at timestamptz, ended_by uuid references people(id),
  check ((who = 'One job title') = (job is not null))
);
select _org_table('hire_notices');
select _legal_hold_guard_on('hire_notices');
create index hire_notices_template on hire_notices (template);
revoke all on hire_notices from anon, authenticated;
alter table onboarding_items add constraint onboarding_items_notice foreign key (notice) references hire_notices(id) on delete set null;
create index onboarding_items_notice_at on onboarding_items (notice) where notice is not null;

-- A number of weekdays after a day. Holidays count as weekdays here, so a due date is never later than the law's, only earlier.
create function _weekdays_after(p_day date, p_n int) returns date language sql immutable set search_path = public as $$
  select case when p_n <= 0 then p_day else (select d::date from generate_series(p_day + 1, p_day + p_n * 2 + 7, interval '1 day') d where extract(isodow from d) < 6 order by d offset p_n - 1 limit 1) end
$$;

create function _hire_notice_fits(n hire_notices, p_person uuid) returns boolean language sql stable security definer set search_path = public as $$
  select case n.who when 'Everyone' then true
    when 'Hourly staff' then coalesce((select pay_type = 'Hourly' from hr_employees where person = p_person), false)
    when 'Salaried staff' then coalesce((select pay_type = 'Salaried' from hr_employees where person = p_person), false)
    when 'Substitutes' then exists (select 1 from sub_profiles where person = p_person and status = 'Active')
    when 'Teachers' then exists (select 1 from position_assignments x join positions q on q.id = x.position where x.person = p_person and (x.ends is null or x.ends >= current_date) and q.title ~* 'teacher')
    else exists (select 1 from people p where p.id = p_person and lower(trim(p.title)) = lower(n.job))
      or exists (select 1 from position_assignments x join positions q on q.id = x.position where x.person = p_person and (x.ends is null or x.ends >= current_date) and lower(trim(q.title)) = lower(n.job)) end
$$;

-- Sends one step's notice to the person, from the template. Null when it went, or why it did not. Nothing half made is left behind.
create function _hire_notice_send(p_item uuid) returns text language plpgsql security definer set search_path = public as $$
declare i onboarding_items; n hire_notices; t sig_templates; f jsonb; e sig_envelopes; bad text; mine text; by_ uuid;
begin
  select * into i from onboarding_items where id = p_item and paper = 'notice' and done_at is null for update;
  select * into n from hire_notices where id = i.notice;
  select * into t from sig_templates where id = n.template and taken_out_at is null;
  if t.id is null then return 'The document is no longer among the signature templates.'; end if;
  select r ->> 'key' into mine from jsonb_array_elements(t.roles) with ordinality x(r, o) where r ->> 'role' = 'Signer' and nullif(r ->> 'person', '') is null order by (r ->> 'step')::int, o limit 1;
  if mine is null then return 'The template has no empty place for the new hire to sign.'; end if;
  f := _sig_fill(t, jsonb_build_array(jsonb_build_object('role', mine, 'person', i.person)));
  if f ? 'bad' then return f ->> 'bad'; end if;
  by_ := coalesce(case when current_level() between 1 and 5 then current_person_id() end, n.added_by);
  begin
    e := _sig_make(t, null, n.title, t.message, f -> 'people', by_, null);
    bad := _sig_send(e);
    if bad is not null then raise exception using errcode = 'K1870', message = bad; end if;
  exception when sqlstate 'K1870' then return bad; end;
  update onboarding_items set envelope = e.id, note = null where id = i.id;
  return null;
end $$;

-- The W-4 is Payroll's (file_w4 and my_w4, 0860). Where it isn't taken here, the person uses the paper form and there is no step for it.
create function _w4_mine() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r jsonb;
begin
  if to_regprocedure('public.my_w4()') is null then return null; end if;
  execute 'select my_w4()' into r; return r;
end $$;
create function _w4_here() returns boolean language plpgsql stable security definer set search_path = public as $$
declare why text;
begin
  if to_regprocedure('public.file_w4(uuid,jsonb,text,text)') is null or to_regprocedure('public._payroll_area_stop(text)') is null or not _stack_on('payroll') then return false; end if;
  execute 'select _payroll_area_stop(''w4'')' into why; return why is null;
end $$;

-- The steps for one hire, once for each first day. A step that is already true starts done.
create function _hire_papers(p_person uuid, p_starts date) returns int language plpgsql security definer set search_path = public as $$
declare k text := ':' || p_starts; n int := 0; m int; x record; has_ boolean; bad text;
begin
  if p_person is null or p_starts is null then return 0; end if;
  if (select kind = 'district' from organizations where id = current_org()) and not exists (select 1 from hire_notices where ended_at is null) and _newhire_mode('hr_i9_here') = 'off' then return 0; end if;
  if _w4_here() then
    insert into onboarding_items (person, template, item_key, label, owner, due, paper) values (p_person, 'new_hire', 'w4' || k, 'Fill in and sign your federal Form W-4', 'employee', p_starts, 'w4') on conflict (person, template, item_key) do nothing;
    get diagnostics m = row_count; n := n + m;
  end if;
  if _newhire_mode('hr_i9_here') <> 'off' then
    insert into onboarding_items (person, template, item_key, label, owner, due, paper) values
      (p_person, 'new_hire', 'i9_1' || k, 'Form I-9: your part (section 1)', 'employee', p_starts, 'i9_1'),
      (p_person, 'new_hire', 'i9_2' || k, 'Form I-9: Human Resources sees your documents (section 2)', 'hr', _weekdays_after(p_starts, 3), 'i9_2') on conflict (person, template, item_key) do nothing;
    get diagnostics m = row_count; n := n + m;
    perform _i9_start(p_person, p_starts);
  end if;
  if _numbers_mode() <> 'off' then
    has_ := (select count(distinct kind) = 2 from locked_numbers where person = p_person and kind in ('tax', 'facts') and status in ('Entered', 'Verified'));
    insert into onboarding_items (person, template, item_key, label, owner, due, paper, done_at, note) values
      (p_person, 'new_hire', 'numbers' || k, 'Your Social Security number and legal name and address, for Payroll', 'employee', p_starts, 'numbers', case when has_ then now() end, case when has_ then 'Already on file' end),
      (p_person, 'new_hire', 'deposit' || k, 'Say where your pay goes', 'employee', p_starts + 5, 'deposit', case when exists (select 1 from locked_numbers where person = p_person and kind = 'bank' and status in ('Entered', 'Verified')) then now() end, null)
      on conflict (person, template, item_key) do nothing;
    get diagnostics m = row_count; n := n + m;
  end if;
  for x in select h.* from hire_notices h where h.ended_at is null and _hire_notice_fits(h, p_person) order by h.title loop
    declare it uuid; begin
      insert into onboarding_items (person, template, item_key, label, owner, due, paper, notice) values (p_person, 'new_hire', 'notice-' || x.id || k, 'Read and sign: ' || x.title, 'employee', p_starts + x.days, 'notice', x.id)
        on conflict (person, template, item_key) do nothing returning id into it;
      if it is not null then
        n := n + 1; bad := _hire_notice_send(it);
        if bad is not null then update onboarding_items set note = 'Not sent: ' || bad where id = it; end if;
      end if; end;
  end loop;
  return n;
end $$;
-- Filled in by 0871, which holds the I-9
create function _i9_start(p_person uuid, p_starts date) returns void language sql security definer set search_path = public as $$ select $$;

-- One step is done: once, by the person who did it.
create function _paper_done(p_person uuid, p_paper text, p_note text default null) returns void language sql security definer set search_path = public as $$
  update onboarding_items set done_at = now(), done_by = current_person_id(), note = p_note where person = p_person and paper = p_paper and done_at is null
$$;
create function _paper_numbers() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' or new.person is null then return new; end if;
  if new.kind = 'bank' then perform _paper_done(new.person, 'deposit');
  elsif (select count(distinct kind) = 2 from locked_numbers where person = new.person and kind in ('tax', 'facts') and status in ('Entered', 'Verified')) then perform _paper_done(new.person, 'numbers'); end if;
  return new;
end $$;
create trigger paper_numbers after insert on locked_numbers for each row execute function _paper_numbers();
create function _paper_w4() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') <> 'on' then perform _paper_done(new.person, 'w4'); end if;
  return new;
end $$;
create trigger paper_w4 after insert on tax_elections for each row execute function _paper_w4();
create function _paper_signed() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'Completed' then update onboarding_items set done_at = coalesce(new.completed_at, now()), done_by = person, note = null where envelope = new.id and done_at is null;
  else update onboarding_items set note = case new.status when 'Declined' then 'They turned it down. Talk with them.' when 'Voided' then 'It was taken back before they signed.' else 'It ran out before they signed.' end where envelope = new.id and done_at is null; end if;
  return new;
end $$;
create trigger paper_signed after update of status on sig_envelopes for each row when (new.status is distinct from old.status and new.status in ('Completed', 'Declined', 'Voided', 'Expired') and new.template is not null) execute function _paper_signed();

-- ---------------------------------------------------------------- where the steps start
do $do$ begin
  perform pg_temp.swap('hire_employee(uuid,text,date,text,text,text)', $x$then perform _hr_onboard(p_person, 'new_hire', p_starts); end if;$x$, $x$then perform _hr_onboard(p_person, 'new_hire', p_starts); end if;
  -- someone long at work, being put in from another system, has done theirs: Human Resources can still start them by hand
  if p_starts > current_date - 90 then perform _hire_papers(p_person, p_starts); end if;$x$);
  -- a substitute is an employee too: the same federal papers, and no checklist of the district's
  perform pg_temp.swap('hire_applicant(uuid,date,text,text,text,text,text[],boolean)', $x$    perform write_audit('people.sub.save', 'Allowed', ap.app_no || ' hired into the substitute pool');$x$,
    $x$    perform write_audit('people.sub.save', 'Allowed', ap.app_no || ' hired into the substitute pool');
    if p_starts > current_date - 90 then perform _hire_papers(pid, p_starts); end if;$x$);
  -- where the I-9 is filled in here, the checklist's own tick box for it is not added beside it
  perform pg_temp.swap('_hr_onboard(uuid,text,date)', $x$from jsonb_array_elements(t.items) i
$x$, $x$from jsonb_array_elements(t.items) i where not (i ->> 'key' = 'i9' and _newhire_mode('hr_i9_here') <> 'off')
$x$);
  perform pg_temp.swap('complete_onboarding_item(uuid,text)', $x$  if i.owner = 'employee' then
$x$, $x$  if i.paper is not null and i.paper <> 'deposit' then
    return refuse('people.onboarding.complete', case i.paper when 'notice' then 'This closes itself when it is signed.' when 'i9_2' then 'This closes itself when section 2 of the I-9 is signed.' else 'This closes itself when it is filled in on My papers.' end, p_id::text);
  end if;
  if i.owner = 'employee' then
$x$);
  perform pg_temp.swap('my_hr()', $x$'due', due, 'done', done_at is not null)$x$, $x$'due', due, 'done', done_at is not null, 'paper', paper)$x$);
  perform pg_temp.swap('hr_app_onboarding()', $x$'closes_itself', o.item_key in ('clearance', 'credential', 'registry'))$x$, $x$'closes_itself', o.item_key in ('clearance', 'credential', 'registry') or o.paper is not null, 'paper', o.paper)$x$);
end $do$;

create function start_hire_papers(p_person uuid, p_starts date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.onboarding.start', 'human_resources', null, array[p_person]); n int; d date;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  d := coalesce(p_starts, (select hire_date from hr_employees where person = p_person and status <> 'Terminated'), (select current_date from sub_profiles where person = p_person and status = 'Active'));
  if d is null then return refuse('people.onboarding.start', 'Hire them first. The papers follow the first day of work.', p_person::text); end if;
  n := _hire_papers(p_person, d);
  if n = 0 then return refuse('people.onboarding.start', 'They already have these steps, or none are turned on here.', p_person::text); end if;
  return a || jsonb_build_object('say', _n_words(n, 'step', 'steps') || ' started. They see them on My papers.');
end $$;

create function hire_notice_add(p_template uuid, p_who text, p_job text default null, p_title text default null, p_days int default 0) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.catalog.save', 'human_resources'); t sig_templates; j text := nullif(trim(p_job), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into t from sig_templates where id = p_template and taken_out_at is null and shared;
  if t.id is null then return refuse('people.catalog.save', 'Choose one of the shared signature templates. Make it under Signatures first, and share it.', p_template::text); end if;
  if (select count(*) from jsonb_array_elements(t.roles) r where r ->> 'role' = 'Signer' and nullif(r ->> 'person', '') is null) <> 1 then
    return refuse('people.catalog.save', 'The template needs exactly one open signer, the new hire. Name anyone else who signs in the template itself.', t.name); end if;
  if coalesce(p_who, '') not in ('Everyone', 'Teachers', 'Hourly staff', 'Salaried staff', 'Substitutes', 'One job title') then return refuse('people.catalog.save', 'Choose which new hires sign it.', p_who); end if;
  if p_who = 'One job title' and j is null then return refuse('people.catalog.save', 'Type the job title.', p_who); end if;
  if coalesce(p_days, 0) not between -60 and 90 then return refuse('people.catalog.save', 'The days run from 60 before the first day to 90 after it.', p_who); end if;
  if p_who <> 'One job title' then j := null; end if;
  if exists (select 1 from hire_notices where template = t.id and ended_at is null and who = p_who and lower(coalesce(job, '')) = lower(coalesce(j, ''))) then return refuse('people.catalog.save', 'Those new hires sign that one already.', t.name); end if;
  insert into hire_notices (template, title, who, job, days) values (t.id, coalesce(nullif(trim(p_title), ''), t.title), p_who, j, coalesce(p_days, 0));
  return a || jsonb_build_object('say', 'Added. Everyone hired from now on who fits gets it to sign.');
end $$;
create function hire_notice_end(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.catalog.save', 'human_resources');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update hire_notices set ended_at = now(), ended_by = current_person_id() where id = p_id and ended_at is null;
  if not found then return refuse('people.catalog.save', 'That one is off the list already.', p_id::text); end if;
  return a;
end $$;
create function hire_notice_send(p_item uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i onboarding_items; a jsonb; bad text;
begin
  select * into i from onboarding_items where id = p_item and paper = 'notice';
  a := authorize('people.onboarding.start', 'human_resources', null, array_remove(array[i.person], null));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.id is null or i.done_at is not null then return refuse('people.onboarding.start', 'That one is signed, or no longer there.', p_item::text); end if;
  if exists (select 1 from sig_envelopes where id = i.envelope and status = 'Sent') then return refuse('people.onboarding.start', 'It is with them to sign now. Signatures reminds them.', p_item::text); end if;
  bad := _hire_notice_send(p_item);
  if bad is not null then return refuse('people.onboarding.start', bad, p_item::text); end if;
  return a;
end $$;

-- ---------------------------------------------------------------- My papers: the person's own list, on the website and the phone
create function _paper_status(i onboarding_items) returns text language sql stable set search_path = public as $$
  select case when i.done_at is not null then 'Done' when i.due < (now() at time zone _tz())::date then 'Late' when i.due <= (now() at time zone _tz())::date + 3 then 'Due soon' else 'To do' end
$$;
create function _paper_tone(p text) returns text language sql immutable set search_path = public as $$ select case p when 'Done' then 'ok' when 'Late' then 'bad' when 'Due soon' then 'warn' end $$;
create function _my_name(p_typed text) returns boolean language sql stable security definer set search_path = public as $$
  select lower(regexp_replace(trim(coalesce(p_typed, '')), '\s+', ' ', 'g')) = lower(trim(regexp_replace((select full_name from people where id = current_person_id()), '\s*\((synthetic|demo)\)', '', 'g')))
$$;

-- Filling in and signing one's own Form W-4: for a new hire's step, and for anyone else any time (the screen below)
create function _w4_step(w jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare no jsonb := '{"when":{"field":"exempt","is":"No"},"blank":"omit"}';
begin
  if not coalesce((w ->> 'may_file')::boolean, false) then return jsonb_build_object('detail', coalesce(w ->> 'why_not', 'Ask Payroll for a paper form.')); end if;
  return jsonb_build_object('detail', 'It tells Payroll how much federal income tax to hold back.', 'actions', jsonb_build_array(_gc_a('w4', 'Fill in and sign', 'file_w4', '{"p_person":null,"p_how":"self","p_form":{}}', jsonb_build_array(
        _gc_f('year', 'Form year', 'choice', true, w -> 'form_years' ->> 0, jsonb_build_object('arg', 'p_form.form_year', 'options', (select jsonb_agg(y) from jsonb_array_elements_text(w -> 'form_years') y))),
        _gc_f('exempt', 'Do you claim to be exempt from withholding?', 'yesno', true, 'No', jsonb_build_object('arg', 'p_form.exempt', 'help', 'Most people answer No. Yes is only for someone who meets both of these: ' || coalesce(w ->> 'exempt_conditions', 'ask Payroll.') || coalesce(' Answering Yes and signing says: ' || (w -> 'exempt_statement' ->> (w -> 'form_years' ->> 0)), ''))),
        _gc_f('status', 'Step 1(c). Filing status', 'choice', true, null, no || '{"arg":"p_form.filing_status","options":[{"value":"single","label":"Single"},{"value":"married_separately","label":"Married filing separately"},{"value":"married_jointly","label":"Married filing jointly"},{"value":"qualifying_surviving_spouse","label":"Qualifying surviving spouse"},{"value":"head_of_household","label":"Head of household"}]}'),
        _gc_f('two', 'Step 2(c). Are there only two jobs in all, and you check that box?', 'yesno', false, 'No', no || '{"arg":"p_form.step2_checkbox"}'),
        _gc_f('children', 'Step 3(a). For children, in dollars', 'text', false, null, no || '{"arg":"p_form.step3_children"}'), _gc_f('others', 'Step 3(b). For other dependents, in dollars', 'text', false, null, no || '{"arg":"p_form.step3_other"}'),
        _gc_f('income', 'Step 4(a). Other income, in dollars a year', 'text', false, null, no || '{"arg":"p_form.step4a_other_income"}'), _gc_f('deductions', 'Step 4(b). Deductions, in dollars a year', 'text', false, null, no || '{"arg":"p_form.step4b_deductions"}'),
        _gc_f('extra', 'Step 4(c). Extra to hold back each pay period', 'text', false, null, no || '{"arg":"p_form.step4c_extra"}'),
        _gc_f('p_signed_name', 'Sign with your full name', 'text', true, null, jsonb_build_object('help', w ->> 'statement'))),
        jsonb_build_object('title', 'Form W-4', 'submit', 'Sign it', 'done', '{note}', 'style', 'primary', 'link', 'https://www.irs.gov/forms-pubs/about-form-w-4', 'link_label', 'Read the federal form and its worksheets', 'intro', 'These are the answers on the federal form, without your Social Security number, which goes in its own locked place. If you are not sure, read the form''s own directions first. Nobody here may tell you what to claim.'))));
end $$;

-- Each paper's own steps for the person: 0871 and Payroll add theirs. {actions, detail, body}
create function _paper_mine(i onboarding_items, p_how text) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if i.paper = 'notice' then
    return case when i.done_at is not null then jsonb_build_object('detail', 'Signed. The signed copy is under Signatures.')
      when exists (select 1 from sig_envelopes where id = i.envelope and status = 'Sent') then jsonb_build_object('detail', 'Open it to read and sign.', 'open', jsonb_build_object('screen', 'Sign', 'ref', i.envelope))
      else jsonb_build_object('detail', 'Human Resources is getting this ready for you.') end;
  elsif i.paper = 'w4' then
    return case when i.done_at is not null then '{"detail":"Signed. You can sign a new one below, any time something changes."}'::jsonb else _w4_step(_w4_mine()) end;
  elsif i.paper = 'numbers' then
    return case when i.done_at is null then jsonb_build_object('detail', case when exists (select 1 from payroll_people where person = i.person and status = 'Active') then 'Typed on My HR, under Where my pay goes. It is sealed when you save.' else 'Payroll adds you to its list first. This opens then, on My HR.' end, 'open', jsonb_build_object('screen', 'My HR')) else '{}'::jsonb end;
  elsif i.paper = 'deposit' then
    return case when i.done_at is null then jsonb_build_object('detail', 'Add a bank account on My HR, under Where my pay goes, or choose a paycheck.',
      'actions', jsonb_build_array(_gc_a('check', 'I want a paycheck instead', 'complete_onboarding_item', jsonb_build_object('p_id', i.id, 'p_note', 'Asked for a paycheck'), '[]', '{"confirm":"You can add a bank account later on My HR.","done":"Noted. You are paid by check."}')),
      'link_to', 'My HR') else jsonb_build_object('detail', i.note) end;
  end if;
  return '{}';
end $$;

create function people_my_papers_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); how text := case when coalesce((p_args ->> 'web')::boolean, false) then 'website' else 'phone' end; rows_ jsonb; open_ int; late_ int; done_ int; first_ date; secs jsonb := '[]'; w jsonb; one jsonb;
begin
  if me is null then return null; end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.label, 'status', x.st, 'tone', _paper_tone(x.st),
      'value', case when x.done_at is null then 'Due ' || _gc_day(x.due) else _gc_day((x.done_at at time zone _tz())::date) end) || (x.m - 'link_to')) order by x.done_at is not null, x.due, x.label),
    count(*) filter (where x.done_at is null and x.owner = 'employee'), count(*) filter (where x.st = 'Late' and x.owner = 'employee'), count(*) filter (where x.done_at is not null)
    into rows_, open_, late_, done_
    from (select i.*, _paper_status(i) as st, case when i.paper is null then case when i.owner = 'employee' and i.done_at is null then jsonb_build_object('actions', jsonb_build_array(_gc_a('done', 'Done', 'complete_onboarding_item', jsonb_build_object('p_id', i.id), '[]', '{"done":"Checked off."}')))
              when i.owner = 'hr' and i.done_at is null then '{"detail":"Human Resources does this one."}'::jsonb else '{}'::jsonb end else _paper_mine(i, how) end as m
            from onboarding_items i where i.person = me and (i.done_at is null or i.created_at > now() - interval '1 year')) x;
  select hire_date into first_ from hr_employees where person = me and hire_date >= current_date;
  if rows_ is not null then secs := secs || jsonb_build_array(_gc_sec('Your new hire papers', rows_, null, jsonb_strip_nulls(jsonb_build_object('footer', 'Human Resources sees which steps are done. Only the people it names see your I-9.')))); end if;
  -- the W-4 is not only for a new hire: anyone paid here may sign a new one
  if _w4_here() and not exists (select 1 from onboarding_items where person = me and paper = 'w4' and done_at is null) then
    w := _w4_mine(); one := _w4_step(w);
    secs := secs || jsonb_build_array(_gc_sec('Your federal Form W-4', jsonb_build_array(_gc_row(jsonb_build_object('id', 'w4', 'title', case when w ? 'current' and w -> 'current' <> 'null' then format('Form W-4 for %s, on file', w #>> '{current,form_year}') else 'No Form W-4 on file' end,
      'value', _gc_day((w #>> '{current,effective}')::date), 'detail', concat_ws(' ', case when w -> 'coming' <> 'null' then format('A new one is used from %s.', _gc_day((w #>> '{coming,effective}')::date)) end,
        case when w ? 'current' and w -> 'current' <> 'null' then 'Sign a new one when something changes: a second job, a marriage, a child.' else coalesce(w ->> 'none', 'Sign one so the right amount is held back.') end, case when one ? 'actions' then null else one ->> 'detail' end), 'actions', one -> 'actions'))),
      null, '{"footer":"The newest one in effect is used. Nobody here may tell you what to claim."}'));
  end if;
  secs := secs || coalesce(_my_papers_more(), '[]');
  return _gc_strip(jsonb_build_object('intro', 'Papers you fill in, sign and keep with your district.', 'private', true,
    'empty', case when secs = '[]' then 'Nothing is waiting for you here.' end,
    'tiles', case when rows_ is not null then jsonb_build_array(_gc_tile('Left for you', _sc_int(open_), case when late_ > 0 then 'bad' when open_ > 0 then 'warn' else 'ok' end, case when late_ > 0 then _n_words(late_, 'is late', 'are late') end),
      _gc_tile('Done', _sc_int(done_))) || case when first_ is not null then jsonb_build_array(_gc_tile('First day', _gc_day(first_))) else '[]'::jsonb end end,
    'sections', secs));
end $$;
-- What a later migration adds under the list: the person's own file (0873)
create function _my_papers_more() returns jsonb language sql stable security definer set search_path = public as $$ select '[]'::jsonb $$;

-- ---------------------------------------------------------------- New hires: HR's page
create function _new_hires_more(p_person uuid) returns jsonb language sql stable security definer set search_path = public as $$ select '[]'::jsonb $$;
create function people_new_hires_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ref text := p_args ->> 'ref'; pid uuid; sets boolean := _hr_at_least(3); starts_ boolean := _hr_at_least(2); worker boolean := _hr_at_least(1); q text := nullif(lower(trim(coalesce(p_args ->> 'q', ''))), '');
  p people; h hr_employees; rows_ jsonb; people_ jsonb; notes_ jsonb; tpl jsonb; c record; today date := (now() at time zone _tz())::date; off_ text;
begin
  if not _hr_sees() then return null; end if;
  if ref is not null then
    if ref !~ '^[0-9a-f-]{36}$' then return null; end if;
    pid := ref::uuid; select * into p from people where id = pid; select * into h from hr_employees where person = pid;
    if p.id is null or not (exists (select 1 from onboarding_items where person = pid) or h.person is not null) then return null; end if;
    select jsonb_agg(_gc_row(jsonb_build_object('id', i.id, 'title', i.label, 'detail', concat_ws(' · ', case when i.owner = 'hr' then 'Human Resources' else 'The new hire' end, i.note),
        'value', case when i.done_at is null then 'Due ' || _gc_day(i.due) else 'Done ' || _gc_day((i.done_at at time zone _tz())::date) end, 'status', _paper_status(i), 'tone', _paper_tone(_paper_status(i)),
        'facts', jsonb_build_array(jsonb_build_array('Done by', (select _hire_strip(full_name) from people where id = i.done_by)), jsonb_build_array('Signing', case e.status when 'Sent' then 'With them to sign' else e.status end)),
        'actions', case when i.done_at is null and starts_ and i.paper = 'notice' and coalesce(e.status, '') <> 'Sent' then jsonb_build_array(_gc_a('send', 'Send it to them', 'hire_notice_send', jsonb_build_object('p_item', i.id), '[]', '{"done":"Sent."}'))
          when i.done_at is null and worker and i.owner = 'hr' and i.paper is null and i.item_key not in ('clearance', 'credential', 'registry') then jsonb_build_array(_gc_a('done', 'Mark done', 'complete_onboarding_item', jsonb_build_object('p_id', i.id), '[]', '{"done":"Done."}')) end))
        order by i.done_at is not null, i.due, i.label) into rows_
      from onboarding_items i left join sig_envelopes e on e.id = i.envelope where i.person = pid;
    return _gc_strip(jsonb_build_object('title', _hire_strip(p.full_name), 'intro', concat_ws(' · ', p.title, 'First day ' || _gc_day(h.hire_date), case when h.status = 'Terminated' then 'Left' end), 'private', true,
      'back', '{"screen":"New hires","label":"All new hires"}'::jsonb,
      'actions', case when starts_ and pid <> current_person_id() and not exists (select 1 from onboarding_items where person = pid and paper is not null) then jsonb_build_array(_gc_a('start', 'Start their papers', 'start_hire_papers', jsonb_build_object('p_person', pid), '[]', '{"done":"{say}"}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Their steps', rows_, 'No steps yet.', '{"footer":"What someone wrote on the W-4 or the I-9 is not shown here."}')) || _new_hires_more(pid)));
  end if;
  with g as (select i.person, count(*) n, count(*) filter (where i.done_at is not null) done, count(*) filter (where i.done_at is null and i.due < today) late, count(*) filter (where i.done_at is null and i.due < today and i.owner = 'hr') late_hr, min(i.due) filter (where i.done_at is null) next_, max(i.created_at) made
               from onboarding_items i group by i.person),
  y as (select g.*, pp.full_name, pp.title, hh.hire_date, row_number() over (order by g.done = g.n, g.late = 0, g.next_, pp.full_name) o from g join people pp on pp.id = g.person left join hr_employees hh on hh.person = g.person
         where coalesce(hh.status, 'Active') <> 'Terminated' and (q is null and (g.done < g.n or g.made > now() - interval '60 days') or lower(pp.full_name) like '%' || replace(replace(q, '%', ''), '_', '') || '%'))
  select (select jsonb_agg(_gc_row(jsonb_build_object('id', y.person, 'title', _hire_strip(y.full_name), 'detail', concat_ws(' · ', y.title, 'First day ' || _gc_day(y.hire_date)), 'value', format('%s of %s done', y.done, y.n),
      'status', case when y.late > 0 then format('%s late%s', y.late, case when y.late_hr = y.late then ', all ours' when y.late_hr > 0 then format(', %s ours', y.late_hr) else '' end) when y.done = y.n then 'Finished' else 'Next: ' || _gc_day(y.next_) end,
      'tone', case when y.late > 0 then 'bad' when y.done = y.n then 'ok' end, 'open', jsonb_build_object('screen', 'New hires', 'ref', y.person))) order by y.o) from y where y.o <= 100) list_,
    (select count(*) from y where done < n) busy, (select count(*) from y where late > 0) late, (select coalesce(sum(late_hr), 0) from y) ours into c;
  people_ := c.list_;
  select jsonb_agg(_gc_row(jsonb_build_object('id', n.id, 'title', n.title, 'detail', concat_ws(' · ', case when n.who = 'One job title' then n.job else n.who end, case when n.days = 0 then 'Due the first day' else format('Due %s days %s the first day', abs(n.days), case when n.days < 0 then 'before' else 'after' end) end),
      'status', case when t.taken_out_at is not null or not t.shared then 'Template is gone' end, 'tone', 'bad',
      'actions', case when sets then jsonb_build_array(_gc_a('end', 'Take it off', 'hire_notice_end', jsonb_build_object('p_id', n.id), '[]', '{"style":"destructive","confirm":"New hires from now on don''t get it. Those who have it keep it.","done":"Taken off."}')) end)) order by n.title, n.who) into notes_
    from hire_notices n join sig_templates t on t.id = n.template where n.ended_at is null;
  select jsonb_agg(jsonb_build_object('value', t.id, 'label', t.name) order by lower(t.name)) into tpl from sig_templates t where t.shared and t.taken_out_at is null;
  off_ := case when _newhire_mode('hr_i9_here') = 'off' then _newhire_off('The I-9 in K12 Stack') end;
  return _gc_strip(jsonb_build_object('intro', 'Each new hire''s papers: what is done, what is late, and whose turn it is.', 'private', true, 'note', off_,
    'search', jsonb_build_object('prompt', 'Find a person', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('Still working on papers', _sc_int(c.busy)), _gc_tile('People with something late', _sc_int(c.late), case when c.late > 0 then 'bad' end), _gc_tile('Late steps that are ours', _sc_int(c.ours), case when c.ours > 0 then 'bad' end)),
    'sections', jsonb_build_array(_gc_sec(case when q is null then 'New hires' else 'People who match' end, people_, case when q is null then 'Nobody is working through new hire papers. Hiring someone starts them.' else 'Nobody by that name has any.' end))
      || _new_hires_more(null)
      || jsonb_build_array(_gc_sec('Documents new hires sign', notes_, 'None yet. Add one of your own, such as the handbook receipt.', jsonb_strip_nulls(jsonb_build_object('footer', 'These are your district''s own documents, from Signatures. Each goes out by itself when someone who fits is hired.',
        'actions', case when sets and tpl is not null then jsonb_build_array(_gc_a('add', 'Add a document', 'hire_notice_add', '{}', jsonb_build_array(_gc_f('p_template', 'Signature template', 'choice', true, null, jsonb_build_object('options', tpl)), _gc_f('p_title', 'What to call it', 'text', false),
            _gc_f('p_who', 'Which new hires sign it', 'choice', true, 'Everyone', jsonb_build_object('options', _gc_words(array['Everyone', 'Teachers', 'Hourly staff', 'Salaried staff', 'Substitutes', 'One job title']))),
            _gc_f('p_job', 'Job title', 'text', true, null, '{"when":{"field":"p_who","is":"One job title"}}'), _gc_f('p_days', 'Days after the first day it is due', 'number', true, '0', '{"as":"int","help":"Less than 0 means before it."}')), '{"done":"{say}"}')) end,
        'text', case when sets and tpl is null then 'Make a signature template under Signatures and share it. Then add it here.' end))))));
end $$;

-- ---------------------------------------------------------------- where they show
select _register_provider('screen', 'people.my_papers', 'people', 'people_my_papers_screen(jsonb)', 'campus/My papers');
select _register_provider('screen', 'people.new_hires', 'people', 'people_new_hires_screen(jsonb)', 'hr/New hires');
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'My papers', array[]::text[]),
  ('hr', 'New hires', array[]::text[]);
do $do$ begin
  perform pg_temp.swap('_campus_app_may(text,text)', $x$if p_screen in ('My courses', 'Training') then return true; end if;$x$, $x$if p_screen in ('My courses', 'Training', 'My papers') then return true; end if;$x$);
end $do$;
select _register_app_screen('campus', 'My papers', 'Employee', 'My papers', 'doc.text', '_campus_app_may(text,text)', 21);
update app_screens set sort = case screen when 'Hiring' then 35 when 'Hiring desk' then 36 else 37 end where stack = 'hr' and screen in ('Hiring', 'Hiring desk', 'Job descriptions');   -- room for New hires, I-9 forms and Personnel files
select _register_app_screen('hr', 'New hires', 'Human Resources', 'New hires', 'person.badge.clock', '_app_menu_may(text,text)', 38);

revoke all on function _w4_step(jsonb), _real_newhire_open(), _newhire_mode(text), _newhire_off(text), _weekdays_after(date, int), _hire_notice_fits(hire_notices, uuid), _hire_notice_send(uuid), _w4_mine(), _w4_here(), _paper_w4(), _hire_papers(uuid, date), _i9_start(uuid, date), _paper_done(uuid, text, text),
  _paper_numbers(), _paper_signed(), start_hire_papers(uuid, date), hire_notice_add(uuid, text, text, text, int), hire_notice_end(uuid), hire_notice_send(uuid), _paper_status(onboarding_items), _paper_tone(text), _my_name(text), _paper_mine(onboarding_items, text),
  people_my_papers_screen(jsonb), _my_papers_more(), _new_hires_more(uuid), people_new_hires_screen(jsonb) from public, anon, authenticated;
grant execute on function start_hire_papers(uuid, date), hire_notice_add(uuid, text, text, text, int), hire_notice_end(uuid), hire_notice_send(uuid) to authenticated;
select _hand_functions_to_app();
