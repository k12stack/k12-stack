-- 0860: federal withholding from a person's own Form W-4.
-- Before this, a paper W-4 was refused and nothing let an employee give one, so everyone was withheld as Single with no
-- entries. Now a W-4 is kept with its year, answers, signing date and first day of use; the newest one in effect is used and the
-- older ones stay on file.
--
-- ONE DOOR IN. file_w4(p_person, p_form, p_signed_name, p_how) is the only way a W-4 gets on file. my_w4() is what an employee sees.
--   p_how  'self'        the employee, signed in, for themselves (p_person null or their own id; p_signed_name = their name)
--          'paper'       Payroll or Human Resources typing in a signed paper form (needs signed_on)
--          'irs_letter'  Payroll following an IRS lock-in letter (needs signed_on = the letter's date)
--   p_form, exactly these fields and no others:
--     form_year           "2027". From 2020 on. A paper form from before 2020 may be typed in if it is still the one in use.
--     filing_status       single | married_separately | married_jointly | qualifying_surviving_spouse | head_of_household   (Step 1(c))
--                         before 2020: single | married | married_single_rate
--     step2_checkbox      true | false                                                       (Step 2(c), two jobs in all)
--     step3_children      dollars, line 3(a)      step3_other  dollars, line 3(b)
--     step3_amount        dollars, the total of Step 3. Left out, it is 3(a) + 3(b)
--     step4a_other_income dollars a year          step4b_deductions  dollars a year          step4c_extra  dollars each pay period
--     exempt              true | false. With it, leave every other step empty
--     allowances, extra_withholding    a form from before 2020 only
--     signed_on           YYYY-MM-DD, paper and irs_letter only (an employee signs today)
--     effective           YYYY-MM-DD, paper and irs_letter only: the first pay date it is used for. Left out: today
--   Money may be a number or text such as "2,300". A Social Security number is never asked for and never accepted here.
--   Answers {allowed, reason} or {allowed, id, effective, exempt_until, note}.
--   my_w4() answers {allowed, name, may_file, why_not, current, coming, earlier, statement, form_years, locked_by_irs, exempt_statement
--   by year, exempt_conditions}. statement goes right above the signature.
--
-- THE RULES USED, AND WHERE THEY WERE READ (Dec 29 and 30, 2026). Not confirmed by counsel.
--   No W-4 on file: withhold as Single or Married filing separately with no other entries. IRS Pub. 15-T (2027), Introduction,
--     https://www.irs.gov/pub/irs-pdf/p15t.pdf
--   The fields and the exempt box: IRS Form W-4 (2027), https://www.irs.gov/pub/irs-pdf/fw4.pdf
--   A replacement is put in use no later than the start of the first payroll period ending on or after the 30th day after it is
--     received; an exempt claim lasts one calendar year and ends February 15 of the next, moved to the next business day; a changed
--     form is invalid; after a lock-in letter an employee's own form that lowers the tax is disregarded. IRS Topic no. 753,
--     https://www.irs.gov/taxtopics/tc753
--   After an exempt claim ends with no new form: Single with no entries. IRS Pub. 15 (2027), Calendar, https://www.irs.gov/pub/irs-pdf/p15.pdf
--   Keep W-4s at least 4 years: IRS Pub. 15 (2027), Recordkeeping. No function deletes one.
--
-- OFF IN A REAL DISTRICT. _payroll_area_stop('w4') uses the same lock as the bank and tax files, _real_numbers_open() (0606), which only a
-- migration opens after counsel and an outside security review, and then the district's own setting. A demo or practice district uses it now.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0860: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the switch each area of payroll law sits behind
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, v.key, 'false'::jsonb, 'A district choice, after its own counsel agrees. UNVERIFIED — LEGAL REVIEW REQUIRED.', 'Payroll', v.label, v.what, 'boolean', 'cfo'
  from organizations o, (values
    ('payroll_w4_rules', 'Withhold from the W-4s on file', 'Uses each person''s own W-4 to figure federal income tax. K12 Stack keeps this off for every real district until counsel and an outside security review are done.'),
    ('payroll_order_rules', 'Take withholding orders from pay', 'Takes child support, levies and other orders from pay, within the legal limits. K12 Stack keeps this off for every real district until counsel and an outside security review are done.')) v(key, label, what)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

create function _payroll_area_stop(p_area text) returns text language sql stable security definer set search_path = public as $$
  select case when o.kind is distinct from 'district' then null
              when not _real_numbers_open() then case p_area
                when 'w4' then 'W-4s are not taken here yet. K12 Stack keeps this off in every real district until counsel has confirmed the tax rules and an outside security review is done. Until then, keep the paper form.'
                when 'orders' then 'Orders are kept here but not taken from pay. K12 Stack keeps this off in every real district until counsel has confirmed the limits and an outside security review is done.'
                else 'K12 Stack keeps this off in every real district until counsel has confirmed the rules and an outside security review is done.' end
              when not coalesce((_setting(case p_area when 'w4' then 'payroll_w4_rules' else 'payroll_order_rules' end) #>> '{}')::boolean, false)
                then 'This is off for the district. The chief over Finance turns it on in Payroll settings, after the district''s own counsel agrees.' end
    from organizations o where o.id = current_org()
$$;

-- ------------------------------------------------------------------ the record
alter table tax_elections
  add column id uuid not null default gen_random_uuid(),
  add column how text not null default 'event' check (how in ('event', 'self', 'paper', 'irs_letter')),
  add column signed_on date, add column signed_name text, add column exempt_until date;
alter table tax_elections add primary key (id);
comment on column tax_elections.form is 'The answers on the form, checked by file_w4 (0860). Never a Social Security number.';
comment on column tax_elections.exempt_until is 'The last pay date an exempt claim covers. After it, with no new form, the person is withheld as Single with no entries.';

-- February 15 of the year after, or the next business day (Presidents' Day is the third Monday of February).
create function _w4_exempt_until(p_year int) returns date language sql immutable set search_path = public as $$
  select min(d)::date from generate_series(make_date(p_year + 1, 2, 15)::timestamp, make_date(p_year + 1, 2, 19), interval '1 day') d
   where extract(isodow from d) < 6 and not (extract(isodow from d) = 1 and extract(day from d) between 15 and 21)
$$;

-- What a check on a day is withheld from: {form, note, kind}. form is null when there is none, or when an exempt claim has run out.
create function _w4_for(p_person uuid, p_date date) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select case
      when t.exempt_until < p_date then jsonb_build_object('kind', 'w4_exempt_ended', 'note', format('The claim to be exempt from federal income tax ended %s and no new W-4 came, so tax is withheld as Single with no other entries.', to_char(t.exempt_until, 'FMMon FMDD, YYYY')))
      when t.exempt_until is not null then jsonb_build_object('form', t.form, 'kind', 'w4_exempt', 'note', format('Exempt from federal income tax on their W-4, through %s.', to_char(t.exempt_until, 'FMMon FMDD, YYYY')))
      else jsonb_build_object('form', t.form) end
    from tax_elections t where t.person = p_person and t.effective <= p_date order by t.effective desc, t.entered_at desc limit 1), '{}')
$$;

-- ------------------------------------------------------------------ the one door in
create function file_w4(p_person uuid, p_form jsonb, p_signed_name text, p_how text default 'self') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); who uuid := coalesce(p_person, me); a jsonb := '{"allowed": true}'; f jsonb := '{}'; k text; v text; y int; pre boolean; why text; full_ text; st text; ex boolean;
        signed_ date; eff date; until_ date; id_ uuid; act_ text := 'payroll.w4.file';
        money_ text[] := array['step3_children', 'step3_other', 'step3_amount', 'step4a_other_income', 'step4b_deductions', 'step4c_extra', 'allowances', 'extra_withholding'];
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if coalesce(p_how, '') not in ('self', 'paper', 'irs_letter') then return refuse(act_, 'Say how the form came in: signed here, on paper, or a letter from the IRS.'); end if;
  if p_how = 'self' then
    if who <> me then return refuse(act_, 'You can sign only your own W-4. Payroll types in a paper one.'); end if;
  elsif p_how = 'paper' and person_rank(me, dept_for('human_resources')) >= 2 then
    if who = me then return refuse(act_, 'You can''t type in your own. Sign it on your own pay page.'); end if;
  else
    a := authorize('payroll.setup', 'payroll', null, array[who]);   -- Payroll staff never enter their own
    if not (a ->> 'allowed')::boolean then return a; end if;
  end if;
  if not _stack_on('payroll') then return refuse(act_, 'Payroll is not turned on here, so there is nothing to withhold from.'); end if;
  why := _payroll_area_stop('w4');
  if why is not null then return refuse(act_, why); end if;
  select full_name into full_ from people where id = who and active;
  if full_ is null then return refuse(act_, 'There is no such person here.'); end if;
  if jsonb_typeof(p_form) is distinct from 'object' then return refuse(act_, 'The form is empty.'); end if;

  -- only the form's own fields, and nothing that looks like a Social Security or account number
  select string_agg(x, ', ') into why from jsonb_object_keys(p_form) x
   where x <> all (money_ || array['form_year', 'filing_status', 'step2_checkbox', 'exempt', 'signed_on', 'effective']);
  if why is not null then return refuse(act_, 'The W-4 kept here holds only the form''s own answers. It never holds a Social Security number.'); end if;
  for k, v in select key, trim(value) from jsonb_each_text(p_form) loop
    if coalesce(v, '') <> '' then f := f || jsonb_build_object(k, v); end if;
  end loop;
  if coalesce(f ->> 'form_year', '') !~ '^(19|20)\d\d$' then return refuse(act_, 'Give the year printed on the form.'); end if;
  y := (f ->> 'form_year')::int; pre := y < 2020;
  if y > extract(year from current_date)::int + 1 or (pre and p_how <> 'paper') or (p_how = 'self' and y < extract(year from current_date)::int) then
    return refuse(act_, format('Use the %s form.', extract(year from current_date)::int)); end if;
  ex := lower(coalesce(f ->> 'exempt', 'false')) in ('true', 'yes', '1');
  select string_agg(m, ', ') into why from unnest(money_) m where f ? m and (_w4_amount(f, m) is null or _w4_amount(f, m) > 999999.99);
  if why is not null then return refuse(act_, 'An amount on the form can''t be read. Use dollars, like 2,300 or 45.50.'); end if;
  if not pre and (f ? 'allowances' or f ? 'extra_withholding') then return refuse(act_, 'Allowances are on forms from before 2020 only.'); end if;
  if pre and exists (select 1 from unnest(money_[1:6]) m where f ? m) then return refuse(act_, 'A form from before 2020 has allowances and an extra amount, not steps.'); end if;
  if f ? 'allowances' and (f ->> 'allowances') !~ '^\d{1,2}$' then return refuse(act_, 'Allowances is a whole number.'); end if;
  st := lower(coalesce(f ->> 'filing_status', ''));
  if ex then
    if exists (select 1 from unnest(money_) m where coalesce(_w4_amount(f, m), 0) <> 0) or lower(coalesce(f ->> 'step2_checkbox', 'false')) in ('true', 'yes', '1') then
      return refuse(act_, 'Someone who claims to be exempt leaves Steps 2, 3 and 4 empty.'); end if;
    if pre then return refuse(act_, 'An exempt claim lasts one year. Ask for a new form.'); end if;
    f := jsonb_build_object('form_year', y, 'exempt', true, 'signed_on', f -> 'signed_on', 'effective', f -> 'effective');
  else
    if st <> all (case when pre then array['single', 'married', 'married_single_rate'] else array['single', 'married_separately', 'married_jointly', 'qualifying_surviving_spouse', 'head_of_household'] end) then
      return refuse(act_, 'Choose the filing status in Step 1(c).'); end if;
    if not pre then
      if f ? 'step3_amount' and (f ? 'step3_children' or f ? 'step3_other') and _w4_amount(f, 'step3_amount') < _w4_amount(f, 'step3_children') + _w4_amount(f, 'step3_other') then
        return refuse(act_, 'The total in Step 3 is less than its two lines added up. Look at the form again.'); end if;
      f := f || jsonb_build_object('step2_checkbox', lower(coalesce(f ->> 'step2_checkbox', 'false')) in ('true', 'yes', '1'),
                                   'step3_amount', case when f ? 'step3_amount' then _w4_amount(f, 'step3_amount') else _w4_amount(f, 'step3_children') + _w4_amount(f, 'step3_other') end);
    end if;
    f := f || jsonb_build_object('form_year', y, 'filing_status', st) || coalesce((select jsonb_object_agg(m, _w4_amount(f, m)) from unnest(money_) m where f ? m), '{}');
    f := f - 'exempt';
  end if;

  if p_how = 'self' then
    if lower(regexp_replace(trim(coalesce(p_signed_name, '')), '\s+', ' ', 'g')) <> lower(regexp_replace(trim(full_), '\s+', ' ', 'g')) then
      return refuse(act_, format('To sign, type your name as it is on your employee file: %s.', full_)); end if;
    if (select how from tax_elections where person = who and effective <= current_date order by effective desc, entered_at desc limit 1) = 'irs_letter' then
      return refuse(act_, 'The IRS told the district how much to withhold for you. To have less withheld, write to the IRS at the address on its letter. To have more withheld, give Payroll a paper W-4.'); end if;
    signed_ := current_date; eff := greatest(current_date, make_date(y, 1, 1));
  else
    begin signed_ := (f ->> 'signed_on')::date; eff := (f ->> 'effective')::date;
    exception when others then return refuse(act_, 'A date can''t be read. Use the date picker.'); end;
    if signed_ is null or signed_ > current_date or signed_ < date '1990-01-01' then
      return refuse(act_, case p_how when 'paper' then 'Give the date the employee signed it. An unsigned W-4 can''t be used.' else 'Give the date on the letter.' end); end if;
    eff := greatest(coalesce(eff, current_date), make_date(least(y, extract(year from current_date)::int + 1), 1, 1));
    if eff < signed_ then return refuse(act_, 'It can''t be used before the day it was signed.'); end if;
    if eff > greatest(current_date, make_date(y, 1, 1)) + 30 then return refuse(act_, 'A new W-4 has to be in use within about 30 days. Choose an earlier first pay date.'); end if;
  end if;
  if ex then
    if y < extract(year from eff)::int then return refuse(act_, 'An exempt claim lasts one calendar year. Ask for a form for this year.'); end if;
    until_ := _w4_exempt_until(y);
  end if;
  f := f - 'signed_on' - 'effective';
  perform _payroll_person(who);
  insert into tax_elections (person, effective, form, entered_by, how, signed_on, signed_name, exempt_until)
    values (who, eff, f, me, p_how, signed_, left(coalesce(nullif(trim(p_signed_name), ''), full_), 120), until_) returning id into id_;
  perform write_audit(act_, 'Allowed', format('W-4 (%s, %s) for %s, used from %s', y, p_how, who, eff));
  return a || jsonb_build_object('id', id_, 'effective', eff, 'exempt_until', until_,
    'note', case when until_ is not null then format('Kept. No federal income tax is withheld on checks from %s through %s.', to_char(eff, 'FMMon FMDD, YYYY'), to_char(until_, 'FMMon FMDD, YYYY'))
                 else format('Kept. It is used for checks dated %s or later. A pay run already built uses it once it is built again.', to_char(eff, 'FMMon FMDD, YYYY')) end);
end $$;

create function _w4_card(t tax_elections) returns jsonb language sql stable set search_path = public as $$
  select t.form || jsonb_build_object('id', t.id, 'effective', t.effective, 'signed_on', t.signed_on, 'signed_name', t.signed_name, 'how', t.how, 'exempt', t.exempt_until is not null, 'exempt_until', t.exempt_until, 'entered_at', t.entered_at)
$$;
create function _w4_list(p_person uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with x as (select t, t.effective > current_date as later, row_number() over (partition by t.effective > current_date order by t.effective desc, t.entered_at desc) as n from tax_elections t where t.person = p_person)
  select jsonb_build_object('current', (select _w4_card(t) from x where not later and n = 1), 'coming', (select _w4_card(t) from x where later and n = 1),
    'earlier', (select coalesce(jsonb_agg(_w4_card(t) order by n), '[]') from x where not later and n between 2 and 21), 'now', _w4_for(p_person, current_date))
$$;

create function my_w4() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); why text := case when not _stack_on('payroll') then 'Payroll is not turned on here. Ask Human Resources for a paper form.' else _payroll_area_stop('w4') end; x jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see your own W-4.'); end if;
  x := _w4_list(me);
  if why is null and x #>> '{current,how}' = 'irs_letter' then why := 'The IRS told the district how much to withhold for you. To have less withheld, write to the IRS at the address on its letter.'; end if;
  return jsonb_build_object('allowed', true, 'name', (select full_name from people where id = me), 'may_file', why is null, 'why_not', why, 'locked_by_irs', coalesce(x #>> '{current,how}' = 'irs_letter', false),
    'form_years', case when extract(month from current_date) = 12 then jsonb_build_array(extract(year from current_date)::int, extract(year from current_date)::int + 1) else jsonb_build_array(extract(year from current_date)::int) end,
    -- the words above the signature on the IRS's own form
    'statement', 'Under penalties of perjury, I declare that this certificate, to the best of my knowledge and belief, is true, correct, and complete.',
    'exempt_statement', (select jsonb_object_agg(y::text, format('I claim exemption from withholding for %s, and I certify that I meet both of the conditions for exemption for %s.', y, y)) from generate_series(extract(year from current_date)::int, extract(year from current_date)::int + 1) y),
    'exempt_conditions', 'You had no federal income tax liability last year, and you expect none this year.',
    'none', 'With no W-4 on file, federal income tax is withheld as Single with no other entries.') || x;
end $$;

-- Payroll and Human Resources: one person's W-4s. Managers see the answers; other payroll staff see that one is there.
create function person_w4(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare x jsonb; hr boolean := person_rank(current_person_id(), dept_for('human_resources')) >= 2;
begin
  if not (payroll_staff() or hr) then return jsonb_build_object('allowed', false, 'reason', 'Payroll and Human Resources see this.'); end if;
  x := _w4_list(p_person);
  if not payroll_manager() then
    x := jsonb_build_object('current', case when x -> 'current' <> 'null' then jsonb_build_object('form_year', x #> '{current,form_year}', 'effective', x #> '{current,effective}', 'signed_on', x #> '{current,signed_on}', 'how', x #> '{current,how}') end,
      'coming', case when x -> 'coming' <> 'null' then jsonb_build_object('form_year', x #> '{coming,form_year}', 'effective', x #> '{coming,effective}') end, 'earlier', '[]'::jsonb, 'answers_hidden', true);
  end if;
  return jsonb_build_object('allowed', true, 'name', _payroll_name(p_person), 'stop', _payroll_area_stop('w4'), 'mine', p_person = current_person_id()) || x;
end $$;

-- The old way in now goes through the same door
do $do$ begin
  perform pg_temp.swap('enter_election_for(uuid,text,date,jsonb,uuid)', $x$    return refuse('payroll.setup', 'A W-4 from a paper form: Pause and confirm. What its fields mean for withholding comes only from IRS Publication 15-T. Nothing was saved.');$x$,
    $x$    return file_w4(p_person, coalesce(p_data, '{}') || jsonb_build_object('effective', p_effective), p_data ->> 'signed_name', 'paper');$x$);
  -- the check
  perform pg_temp.swap('calc_federal_withholding(numeric,int,text,jsonb)', $x$  if p_form is null or p_form = '{}'::jsonb then$x$,
    $x$  if lower(coalesce(p_form ->> 'exempt', '')) = 'true' then
    return jsonb_build_object('amount', 0, 'w4', 'exempt', 'filing_status', 'exempt', 'schedule', 'exempt', 'periods', per, 'source', ws.source_id, 'source_ref', ws.source_ref); end if;
  if p_form is null or p_form = '{}'::jsonb then$x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$ w4 jsonb; $x$, $x$ w4 jsonb; wf jsonb; $x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$    w4 := (select form from tax_elections where person = pp.person and effective <= r.pay_date order by effective desc, entered_at desc limit 1);$x$,
    $x$    wf := _w4_for(pp.person, r.pay_date); w4 := wf -> 'form';$x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$      if w4 is null then$x$, $x$      if wf ? 'note' then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, wf ->> 'kind', false, wf ->> 'note');
      elsif w4 is null then$x$);
  perform pg_temp.swap('pay_run_review(text,text,text,integer,integer)', $x$bool_and(e.kind = 'no_w4') as only_w4$x$, $x$bool_and(e.kind in ('no_w4', 'w4_exempt')) as only_w4$x$);
end $do$;

revoke all on function _payroll_area_stop(text), _w4_exempt_until(int), _w4_for(uuid, date), _w4_card(tax_elections), _w4_list(uuid), file_w4(uuid, jsonb, text, text), my_w4(), person_w4(uuid) from public, anon, authenticated;
grant execute on function file_w4(uuid, jsonb, text, text), my_w4(), person_w4(uuid) to authenticated;
select _hand_functions_to_app();
