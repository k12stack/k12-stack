-- 0370: checks nobody cashed (docs/work-orders/2026-12-23-downloads-and-assets.md).
--
-- What was wrong, checked on a copy of the demo before this file: outstanding_checks (0094) lists what hasn't cleared for one
-- bank statement. It has no age, says nothing of payroll checks, and nowhere keeps whether anyone called the payee. A check
-- could sit for years until someone noticed, and the list the State asks for each year was made by hand.
--
-- What is built, in Business and Finance:
--   old_checks()             vendor and payroll checks past the number of days the district sets and not seen on a bank
--                            statement, each with what was done about it: called, wrote, answered, voided, reissued
--   note_old_check()         records a call, a letter, an answer, or that the check turned out to be cashed
--   unclaimed_property_draft() a draft list of what may have to be reported, off until the district sets the months
--
-- No law is applied here. How long before property is presumed abandoned, whether a school district reports to the State or
-- holds small amounts itself, what letter goes out and by when: UNVERIFIED — LEGAL REVIEW REQUIRED. The Property Code's
-- unclaimed property chapters could not be read on the State's site when this was written, so both periods ship empty and
-- the draft stays empty until the district enters what its counsel confirms.
-- Voiding and reissuing stay where they are, on Payment runs and Pay runs on the website. Nothing here moves money.

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.key, 'null'::jsonb, x.basis, 'Finance', x.label, x.descr, 'number', 'cfo', 1, x.hi
  from organizations o, (values
  ('old_check_days', 'District practice.', 'A check is old after this many days', 'Vendor and payroll checks that have not been seen on a bank statement by then are listed under Old checks. Empty until the district sets it; nothing is listed until then.', 730),
  ('unclaimed_vendor_months', 'UNVERIFIED — LEGAL REVIEW REQUIRED. Counsel confirms the period in the Texas Property Code before the district enters it.', 'Vendor checks: months before they go on the unclaimed property draft', 'Empty until counsel confirms the period. While it is empty, no vendor check is on the draft.', 240),
  ('unclaimed_payroll_months', 'UNVERIFIED — LEGAL REVIEW REQUIRED. Counsel confirms the period for wages in the Texas Property Code before the district enters it.', 'Payroll checks: months before they go on the unclaimed property draft', 'Empty until counsel confirms the period. While it is empty, no payroll check is on the draft.', 240)
  ) x(key, basis, label, descr, hi)
on conflict do nothing;

-- A new district starts without them, whatever the demo has (0352)
do $$ declare def text := replace(pg_get_functiondef('_settings_start_unanswered()'::regprocedure), E'\r', ''); a text := $x$('public_bond_dashboard', 'false'),$x$; begin
  if position(a in def) = 0 then raise exception '0370: _settings_start_unanswered changed; update this migration'; end if;
  execute replace(def, a, a || $x$ ('old_check_days', 'null'), ('unclaimed_vendor_months', 'null'), ('unclaimed_payroll_months', 'null'),$x$);
end $$;

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('finance.check.follow_up', 'Specialist', 'Accounts Payable: record what was done about an old vendor check'),
  ('payroll.check.follow_up', 'Specialist', 'Payroll: record what was done about an old payroll check')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

create table old_check_steps (
  id        uuid primary key default gen_random_uuid(),
  kind      text generated always as (case when payment is not null then 'Vendor' else 'Payroll' end) stored,
  payment   text,
  paycheck  text references paychecks(id),
  step      text not null check (step in ('Called', 'Letter sent', 'Owner answered', 'Could not find the owner', 'It was cashed')),
  note      text,
  done_on   date not null,
  by_       uuid references people(id),
  at        timestamptz not null default now()
);
select _org_table('old_check_steps');
select _legal_hold_guard_on('old_check_steps');
alter table old_check_steps add foreign key (org_id, payment) references payments (org_id, id), add constraint old_check_steps_one check (num_nonnulls(payment, paycheck) = 1);
create index on old_check_steps (payment);
create index on old_check_steps (paycheck);
create policy old_check_steps_staff on old_check_steps for select to authenticated
  using ((kind = 'Vendor' and (select finance_staff())) or (kind = 'Payroll' and (select payroll_staff())));
create policy superintendent_reads on old_check_steps for select to authenticated using ((select reads_all()));

-- Every check that isn't known to be cashed. A vendor check is cashed when its entry is matched to a bank line. A payroll
-- run posts as one entry, so a payroll check is cashed when a bank line carries its number and amount. A person may also say so.
create function _open_checks() returns table (kind text, id text, number bigint, payee text, vendor uuid, person uuid, amount numeric, written_on date, status text, why text, reissued_in text, released_by uuid, voided_on date)
language sql stable security definer set search_path = public as $$
  select 'Vendor', p.id, p.number, v.name, p.vendor, null::uuid, p.amount, p.paid_on, p.status, p.void_reason, p.reissued_in, r.released_by, p.voided_at::date
    from payments p join records v on v.id = p.vendor left join payment_runs r on r.id = p.run
   where p.method = 'check' and not exists (select 1 from bank_lines b where b.matched_entry = p.entry)
     and not exists (select 1 from old_check_steps s where s.payment = p.id and s.step = 'It was cashed')
  union all
  select 'Payroll', c.id, c.number, w.full_name, null, c.person, c.net, c.pay_date, c.status, c.void_reason, c.reissued_as, r.released_by, null
    from paychecks c join people w on w.id = c.person join pay_runs r on r.id = c.run
   where c.method = 'check' and r.status = 'Released' and c.net > 0
     and not exists (select 1 from bank_lines b where b.amount = -c.net and regexp_replace(coalesce(b.reference, ''), '^\D*0*', '') = c.number::text)
     and not exists (select 1 from old_check_steps s where s.paycheck = c.id and s.step = 'It was cashed')
$$;

create function old_checks() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare fin boolean := coalesce(finance_staff(), false) or coalesce(reads_all(), false); pay boolean := coalesce(payroll_staff(), false); days int := _setting_num('old_check_days')::int;
        me uuid := current_person_id(); today date := _access_today(); through_ date := (select max(statement_date) from bank_statements);
begin
  if not fin and not pay then return jsonb_build_object('allowed', false, 'reason', 'Old checks are for Accounts Payable and Payroll.'); end if;
  return (with o as (
      select c.*, today - c.written_on as age, (select max(s.done_on) from old_check_steps s where c.id = case c.kind when 'Vendor' then s.payment else s.paycheck end) as last_step
        from _open_checks() c where days is not null and c.written_on <= today - days and (c.kind = 'Vendor' and fin or c.kind = 'Payroll' and pay)
          and (c.status = 'Issued' or c.voided_on >= c.written_on + days or exists (select 1 from old_check_steps s where c.id = case c.kind when 'Vendor' then s.payment else s.paycheck end))),
    r as (select o.*, jsonb_build_object('kind', o.kind, 'id', o.id, 'number', o.number, 'payee', o.payee, 'amount', o.amount, 'written_on', o.written_on, 'age', o.age, 'why', o.why, 'reissued_in', o.reissued_in,
        'state', case when o.status = 'Voided' and o.reissued_in is not null then 'Reissued' when o.status = 'Voided' then 'Voided' when o.last_step is null then 'Nothing done yet' else 'Being followed up' end,
        'steps', (select coalesce(jsonb_agg(jsonb_build_object('step', s.step, 'on', s.done_on, 'note', s.note, 'by', (select full_name from people where id = s.by_)) order by s.done_on, s.at), '[]') from old_check_steps s where o.id = case o.kind when 'Vendor' then s.payment else s.paycheck end)) as j from o)
    select jsonb_build_object('allowed', true, 'days', days, 'statements_through', through_, 'sees', jsonb_build_object('vendor', fin, 'payroll', pay),
      'can_vendor', check_authority(me, 'finance.check.follow_up', dept_for('accounts_payable')) is null, 'can_payroll', check_authority(me, 'payroll.check.follow_up', 'payroll') is null,
      'can_days', setting_problem('old_check_days') is null,
      'open', (select coalesce(jsonb_agg(r.j order by r.written_on, r.number), '[]') from r where r.status = 'Issued'),
      'done', (select coalesce(jsonb_agg(r.j order by r.written_on desc, r.number), '[]') from r where r.status = 'Voided'),
      'open_total', (select coalesce(sum(r.amount), 0) from r where r.status = 'Issued')));
end $$;

create function note_old_check(p_kind text, p_check text, p_step text, p_on date default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; c record;
begin
  if p_kind = 'Payroll' then a := authorize('payroll.check.follow_up', 'payroll'); else a := authorize('finance.check.follow_up', dept_for('accounts_payable')); end if;
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from _open_checks() x where x.kind = p_kind and x.id = p_check;
  if c.id is null or c.status <> 'Issued' then return jsonb_build_object('allowed', false, 'reason', 'That check is no longer open. It cleared, or it was voided.'); end if;
  if p_step is null or p_step not in ('Called', 'Letter sent', 'Owner answered', 'Could not find the owner', 'It was cashed') then return jsonb_build_object('allowed', false, 'reason', 'Choose what was done. Pick one from the list.'); end if;
  if coalesce(p_on, _access_today()) not between c.written_on and _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The date is after the check was written and not in the future. Correct the date.'); end if;
  if p_step in ('Owner answered', 'It was cashed') and length(trim(coalesce(p_note, ''))) < 5 then
    return jsonb_build_object('allowed', false, 'reason', case when p_step = 'It was cashed' then 'Say which bank statement shows it. The check comes off this list.' else 'Say what they answered.' end);
  end if;
  -- taking a check off the list hides it, so not the person who released it, and not the person it pays
  if p_step = 'It was cashed' and (_same_person(c.released_by, current_person_id()) or _same_person(c.person, current_person_id())) then
    return refuse(case when p_kind = 'Payroll' then 'payroll.check.follow_up' else 'finance.check.follow_up' end, 'Someone else says a check was cashed: not whoever released it, and not whoever it pays.', p_check);
  end if;
  insert into old_check_steps (payment, paycheck, step, note, done_on, by_) values (case when p_kind <> 'Payroll' then p_check end, case when p_kind = 'Payroll' then p_check end, p_step, nullif(left(trim(p_note), 500), ''), coalesce(p_on, _access_today()), current_person_id());
  perform write_audit(case when p_kind = 'Payroll' then 'payroll.check.follow_up' else 'finance.check.follow_up' end, 'Allowed', format('%s check %s: %s', p_kind, c.number, lower(p_step)));
  return a;
end $$;

-- A draft, never a filing. It holds names, so a person sees only the kind of check that is their work.
create function unclaimed_property_draft(p_as_of date default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare fin boolean := coalesce(finance_staff(), false) or coalesce(reads_all(), false); pay boolean := coalesce(payroll_staff(), false);
        vm int := _setting_num('unclaimed_vendor_months')::int; pm int := _setting_num('unclaimed_payroll_months')::int; d date := coalesce(p_as_of, _access_today());
begin
  if not fin and not pay then return jsonb_build_object('allowed', false, 'reason', 'The unclaimed property draft is for Accounts Payable and Payroll.'); end if;
  return jsonb_build_object('allowed', true, 'as_of', d, 'vendor_months', vm, 'payroll_months', pm, 'can_set', setting_problem('unclaimed_vendor_months') is null,
    'note', 'UNVERIFIED — LEGAL REVIEW REQUIRED. A draft for counsel and the Business Office, not a report to the State. Counsel confirms the periods, whether small amounts stay with the district, the letters to owners and the due date, all in the Texas Property Code.',
    'rows', (select coalesce(jsonb_agg(jsonb_build_object('kind', c.kind, 'id', c.id, 'number', c.number, 'owner', c.payee, 'amount', c.amount, 'written_on', c.written_on,
        'last_letter', (select max(s.done_on) from old_check_steps s where c.id = case c.kind when 'Vendor' then s.payment else s.paycheck end and s.step = 'Letter sent'),
        'answered', exists (select 1 from old_check_steps s where c.id = case c.kind when 'Vendor' then s.payment else s.paycheck end and s.step = 'Owner answered')) order by c.kind desc, c.payee, c.written_on), '[]')
      from _open_checks() c where c.status = 'Issued'
       and (c.kind = 'Vendor' and fin and c.written_on <= d - make_interval(months => vm) or c.kind = 'Payroll' and pay and c.written_on <= d - make_interval(months => pm))));
end $$;

-- ================================================================== on the website's menu, and on the phone to read (0297)
insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Old checks', array['part:work:accounts_payable', 'part:work:purchasing', 'part:work:payroll']::text[]);
select _register_app_screen('business_office', 'Old checks', 'Business and Finance', 'Old checks', 'clock.arrow.circlepath', '_app_menu_may(text,text)', 275);
do $do$
declare def text; was text;
begin
  def := pg_get_functiondef('business_app_gate(text)'::regprocedure); was := $s$'Bank reconciliation', 'Switching over')$s$;
  if position(was in def) = 0 then raise exception '0370: business_app_gate is not the function this migration expects'; end if;
  execute replace(def, was, $s$'Bank reconciliation', 'Old checks', 'Switching over')$s$);

  def := pg_get_functiondef('business_app_screen(text)'::regprocedure);
  was := $s$  elsif p_screen = 'Leases' then$s$;
  if (length(def) - length(replace(def, was, ''))) / length(was) <> 1 then raise exception '0370: business_app_screen is not the function this migration expects'; end if;
  -- Capital assets: the depreciation schedule of the last finished year, and what the three lists disagree on (0369)
  def := replace(def, was, $s$    j := depreciation_schedule();
    if (j ->> 'allowed')::boolean then
      tiles := jsonb_build_array(jsonb_build_object('label', 'Depreciation, fiscal year ' || (j ->> 'fiscal_year'), 'value', business_app_money((select coalesce(sum((y ->> 'this_year')::numeric), 0) from jsonb_array_elements(j -> 'rows') y)),
          'detail', coalesce('Entry ' || (j #>> '{run,entry}') || ', ' || lower(j #>> '{run,status}'), 'No entry proposed yet')),
        jsonb_build_object('label', 'No class yet', 'value', jsonb_array_length(j -> 'no_class')::text, 'tone', case when jsonb_array_length(j -> 'no_class') > 0 then 'warn' else 'ok' end));
      sections := sections || jsonb_build_array(jsonb_build_object('title', 'Depreciation, fiscal year ' || (j ->> 'fiscal_year'), 'empty', 'The district has not set its asset classes yet.',
        'footer', 'Straight line, from the lives the district set. The district''s accountant confirms them.',
        'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'class-' || (k ->> 'code'), 'title', k ->> 'name', 'detail', coalesce((k ->> 'life_years') || ' years', 'Not depreciated') || ' · ' || (k ->> 'assets') || ' assets',
            'value', business_app_money((k ->> 'this_year')::numeric), 'next', case when j -> 'run' = 'null'::jsonb then 'Next step: the Business Office proposes the year''s entry on the K12 Stack website, and someone else posts it.' else 'In entry ' || (j #>> '{run,entry}') || ', ' || lower(j #>> '{run,status}') || '.' end,
            'facts', jsonb_build_array(jsonb_build_array('Salvage value', (k ->> 'salvage_percent') || ' percent'), jsonb_build_array('Where the life comes from', k ->> 'basis')),
            'lines', (select jsonb_agg(jsonb_build_object('title', concat_ws(' · ', y ->> 'tag', y ->> 'name'), 'detail', business_app_money((y ->> 'after')::numeric) || ' so far, ' || business_app_money((y ->> 'book')::numeric) || ' left', 'value', business_app_money((y ->> 'this_year')::numeric)) order by y ->> 'tag')
                        from jsonb_array_elements(j -> 'rows') y where y ->> 'class' = k ->> 'code'))) order by ord) from jsonb_array_elements(j -> 'classes') with ordinality q(k, ord)), '[]')));
    end if;
    j := asset_mismatches();
    if (j ->> 'allowed')::boolean then
      sections := sections || jsonb_build_array(jsonb_build_object('title', 'The lists don''t agree', 'empty', 'Finance, Technology and Maintenance agree.',
        'rows', coalesce((select jsonb_agg(jsonb_build_object('id', y ->> 'key', 'title', y ->> 'kind', 'detail', y ->> 'says', 'status', 'To settle', 'tone', 'warn',
            'next', 'Next step: the Business Office settles it on the K12 Stack website.') order by ord) from jsonb_array_elements(j -> 'open') with ordinality q(y, ord)), '[]')));
    end if;

$s$ || was);
  was := $s$  elsif p_screen = 'Switching over' then$s$;
  if (length(def) - length(replace(def, was, ''))) / length(was) <> 1 then raise exception '0370: business_app_screen has changed'; end if;
  execute replace(def, was, $s$  elsif p_screen = 'Old checks' then
    intro := 'Checks nobody has cashed after the number of days the district sets, with what was done about each.';
    nxt := 'Recording a call or a letter, voiding a check and paying it again happen on the K12 Stack website, by Accounts Payable or Payroll.';
    j := old_checks();
    if not coalesce((j ->> 'allowed')::boolean, false) then return j; end if;
    tiles := jsonb_build_array(
      jsonb_build_object('label', 'Old checks', 'value', jsonb_array_length(j -> 'open')::text, 'detail', case when j ->> 'days' is null then 'The district has not set the number of days' else 'older than ' || (j ->> 'days') || ' days' end),
      jsonb_build_object('label', 'Together', 'value', business_app_money((j ->> 'open_total')::numeric)));
    sections := (select jsonb_agg(jsonb_build_object('title', t.title, 'empty', t.empty, 'rows', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', y ->> 'kind' || '-' || (y ->> 'id'), 'title', y ->> 'payee',
          'detail', format('%s check %s · %s', y ->> 'kind', y ->> 'number', business_app_day((y ->> 'written_on')::date)), 'value', business_app_money((y ->> 'amount')::numeric), 'status', y ->> 'state',
          'tone', case y ->> 'state' when 'Nothing done yet' then 'warn' when 'Reissued' then 'ok' else '' end,
          'next', case when t.k = 'open' then format('Next step: %s follows it up on the K12 Stack website.', case y ->> 'kind' when 'Payroll' then 'Payroll' else 'Accounts Payable' end) else coalesce(y ->> 'why', 'Voided.') end,
          'facts', jsonb_build_array(jsonb_build_array('Days old', y ->> 'age'), jsonb_build_array('Paid again in', y ->> 'reissued_in')),
          'lines', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('title', s ->> 'step', 'detail', concat_ws(' · ', business_app_day((s ->> 'on')::date), s ->> 'by', s ->> 'note'))) order by o2) from jsonb_array_elements(y -> 'steps') with ordinality z(s, o2)))) order by ord)
        from jsonb_array_elements(j -> t.k) with ordinality q(y, ord)), '[]')) order by t.o)
      from (values (1, 'open', 'Not cashed', case when j ->> 'days' is null then 'The finance chief sets how many days make a check old.' else 'No old checks.' end), (2, 'done', 'Voided', 'None voided.')) t(o, k, title, empty));

$s$ || was);
end $do$;

revoke all on function _open_checks() from public, anon, authenticated;
select _hand_functions_to_app();
