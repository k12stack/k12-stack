-- 0861: withholding orders are taken from pay, within the legal limits, ranked, and ended.
-- Before this an order was only recorded, it blocked every later run that paid the person, and no function could end one.
-- Now each run takes what the law allows, says on the check how the amount was worked out, and lists what is owed to whom and by when.
-- Accounts Payable gets it as a bill to approve; nothing is paid by itself.
--
-- THE RULES USED, AND WHERE THEY WERE READ (Dec 29 and 30, 2026). Not confirmed by counsel. The figures that change are rows of
-- payroll_order_limits with their source; the order of steps is in _payroll_orders.
--   Support, the most: 50% of disposable earnings, all orders together.   Tex. Fam. Code 158.009, 158.207(b)
--     https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm ; the Attorney General's order form says the same 50% for Texas:
--     https://www.texasattorneygeneral.gov/sites/default/files/files/child-support/forms/TAC55-118b.pdf
--   Disposable earnings for support: pay less what the law requires withheld, union dues, retirement that is not a choice, and health and
--     disability cover for the employee and their children.   Tex. Fam. Code 101.010   https://tcss.legis.texas.gov/resources/FA/htm/FA.101.htm
--   Two or more support orders over the limit: equal amounts to the current support of each until each is met, then equal amounts to
--     the past-due support. Medical and dental support are current support.   Tex. Fam. Code 158.207(b), 158.302
--   Support comes before any other order on the same pay.   Tex. Fam. Code 158.008
--   Except a federal tax levy that came before the support judgment: 26 U.S.C. 6334(a)(8) exempts from levy only what is needed for a support
--     judgment "entered prior to the date of levy".   https://www.law.cornell.edu/uscode/text/26/6334
--   When support is sent: each pay date; a district of 50 or more sends it electronically by the second business day after.   158.203
--   A bonus or leave paid out of $500 or more: tell the Attorney General first, for an administrative writ.   158.215
--   Someone leaves: tell the court or the Attorney General, and the other parent, by the 7th day after.   158.211
--   Other debts, the most: the lesser of 25% of disposable earnings, or what is over 30 times the federal minimum wage; support already
--     taken counts against it; not for Chapter 13 orders or taxes.   15 U.S.C. 1673 https://www.law.cornell.edu/uscode/text/15/1673 ;
--     DOL Fact Sheet 30 https://www.dol.gov/agencies/whd/fact-sheets/30-cppa ; DOL Field Operations Handbook 16b02, 16b12, 16b14
--     https://www.dol.gov/whd/FOH/FOH_Ch16.pdf (which also counts a state retirement system's withholding as required by law)
--   Texas lets no court garnish current wages for other debts, only support and spousal maintenance.   Tex. Const. art. XVI, sec. 28
--     https://law.counselstack.com/constitution/tx/XVI/28 (a copy; the State's own page would not open). The form says so before one is entered.
--   Chapter 13: the court may order pay sent to the trustee, 11 U.S.C. 1325(c) https://www.law.cornell.edu/uscode/text/11/1325 ; no 25% cap
--     (above). While the case is open, collecting older debts is stayed, but not support: 11 U.S.C. 362(a)(6), (b)(2)(C)
--     https://www.law.cornell.edu/uscode/text/11/362 . So a levy, a student loan or another debt is not taken while one is in effect, and the run says to ask.
--   Tax levy: everything over the exempt amount, which is the standard deduction plus a set amount for each dependent, over the pay periods.
--     26 U.S.C. 6334(d); IRS Publication 1494 (2027) https://www.irs.gov/pub/irs-pdf/p1494.pdf . No statement within three days: married filing
--     separately with no dependents. A bonus in a pay period already paid is taken whole. Deductions started after the levy are not counted.
--     https://www.irs.gov/businesses/small-businesses-self-employed/information-about-wage-levies , IRM 5.11.5 https://www.irs.gov/irm/part5/irm_05-011-005
--   Defaulted federal student loan (the U.S. Department of Education or a guaranty agency): up to 15% of disposable pay, which is after health
--     premiums; never below 30 times the minimum wage; behind support and any earlier order it takes at most 25% less what those took.
--     34 CFR 34.3, 34.19, 34.20 https://www.ecfr.gov/current/title-34/subtitle-A/part-34 ; 20 U.S.C. 1095a https://uscode.house.gov/us/usc/t20/s1095a/
-- NOT BUILT: the $10 a month fee an employer may keep (158.204); spousal maintenance's own limits (Fam. Code ch. 8), which counsel should
-- read before one is entered as "other"; the extra levy exemption for age or blindness is typed in from the IRS's Table 2.
--
-- OFF IN A REAL DISTRICT until the lock on the bank and tax files opens (_payroll_area_stop('orders'), 0860). There an order is kept, not
-- taken, and every run that pays the person says so without stopping.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0861: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the figures, dated, each with its source
alter table payroll_rate_sources drop constraint payroll_rate_sources_kind_check;
alter table payroll_rate_sources add constraint payroll_rate_sources_kind_check
  check (kind in ('federal_withholding', 'fica', 'additional_medicare', 'medicare_coverage', 'trs', 'state_income_tax', 'order_limit', 'levy_exempt'));
insert into payroll_rate_sources (id, kind, covers, status, publisher, document, edition, url, where_in, effective_from, effective_to, confirmed_by, checked, next_check, note) values
  ('TX-FAM-158', 'order_limit', 'child support', 'published', 'State of Texas', 'Family Code, chapters 101 and 158', null, 'https://tcss.legis.texas.gov/resources/FA/htm/FA.158.htm',
   'Sections 101.010, 158.008, 158.009, 158.203 and 158.207', '2026-01-01', null, 'Texas Attorney General, Income Withholding for Support form (TAC55-118b): 50% of disposable income for all orders.', '2026-12-30', '2027-09-01',
   'Used for pay from 2026. The date is the first year loaded here, not the day the law began. Not confirmed by counsel.'),
  ('DOL-CCPA', 'order_limit', 'other debts', 'published', 'U.S. Department of Labor', 'Fact Sheet 30, Wage Garnishment Protections', null, 'https://www.dol.gov/agencies/whd/fact-sheets/30-cppa',
   'The table by pay period, at a federal minimum wage of $7.25', '2026-01-01', null, '15 U.S.C. 1673(a): the lesser of 25% or what is over 30 times the federal minimum wage.', '2026-12-30', '2027-07-01',
   'The floor changes when the federal minimum wage does. Not confirmed by counsel.'),
  ('ED-34CFR34', 'order_limit', 'student loan', 'published', 'U.S. Department of Education', '34 CFR part 34, Administrative Wage Garnishment', null, 'https://www.ecfr.gov/current/title-34/subtitle-A/part-34',
   'Sections 34.3, 34.19 and 34.20', '2026-01-01', null, '20 U.S.C. 1095a(a)(1): not more than 15 percent of disposable pay.', '2026-12-30', '2027-07-01', 'Not confirmed by counsel.'),
  ('IRS-1494-2026', 'levy_exempt', '2026', 'published', 'Internal Revenue Service', 'Publication 1494, Tables for Figuring Amount Exempt From Levy', 'Rev. 12-2025, for use in 2026', 'https://payroll.org/docs/default-source/2025-forms-and-pubs/25n08-26-pub-1494-120525.pdf',
   'Table 1', '2026-01-01', '2026-12-31', '26 U.S.C. 6334(d)(4) with the 2026 standard deductions of $16,100, $32,200 and $24,150: every row of the table works out from them and $5,300 for each dependent.', '2026-12-30', null,
   'Read in PayrollOrg''s copy, because the IRS keeps only the newest edition at its own address.'),
  ('IRS-1494-2027', 'levy_exempt', '2027', 'published', 'Internal Revenue Service', 'Publication 1494, Tables for Figuring Amount Exempt From Levy', 'Rev. 12-2026, for use in 2027', 'https://www.irs.gov/pub/irs-pdf/p1494.pdf',
   'Table 1 and its worked examples', '2027-01-01', '2027-12-31', '26 U.S.C. 6334(d)(4) with the 2027 standard deductions of $16,600, $33,200 and $24,925: every row of the table works out from them and $5,450 for each dependent.', '2026-12-30', '2027-12-15', null);

create table payroll_order_limits (
  kind           text not null check (kind in ('support', 'student_loan', 'other', 'levy')),
  effective_from date not null,
  effective_to   date,
  rows           jsonb not null,   -- support {share}; student_loan {share, joint_share}; other {share, floor: {frequency: dollars}}; levy {standard: {status: a year}, dependent: a year}
  source_id      text not null references payroll_rate_sources(id),
  source_ref     text not null,
  verified       date not null,
  primary key (kind, effective_from)
);
comment on table payroll_order_limits is 'Global. The figures a withholding order is limited by, each with its source. Written only by migrations (0861).';
alter table payroll_order_limits enable row level security;
create policy payroll_order_limits_read on payroll_order_limits for select to authenticated using (true);
grant select on payroll_order_limits to authenticated, k12_app;
insert into payroll_order_limits (kind, effective_from, effective_to, rows, source_id, source_ref, verified) values
  ('support', '2026-01-01', null, '{"share": 0.5}', 'TX-FAM-158', 'Tex. Fam. Code 158.009', '2026-12-30'),
  ('other', '2026-01-01', null, '{"share": 0.25, "floor": {"weekly": 217.50, "biweekly": 435, "semimonthly": 471.25, "monthly": 942.50}}', 'DOL-CCPA', '15 U.S.C. 1673(a), DOL Fact Sheet 30', '2026-12-30'),
  ('student_loan', '2026-01-01', null, '{"share": 0.15, "joint_share": 0.25}', 'ED-34CFR34', '34 CFR 34.19 and 34.20', '2026-12-30'),
  ('levy', '2026-01-01', '2026-12-31', '{"standard": {"single": 16100, "married_separately": 16100, "married_jointly": 32200, "head_of_household": 24150}, "dependent": 5300}', 'IRS-1494-2026', 'IRS Publication 1494 (2026), Table 1', '2026-12-30'),
  ('levy', '2027-01-01', '2027-12-31', '{"standard": {"single": 16600, "married_separately": 16600, "married_jointly": 33200, "head_of_household": 24925}, "dependent": 5450}', 'IRS-1494-2027', 'IRS Publication 1494 (2027), Table 1', '2026-12-30');

-- What a levy leaves someone each pay period, as the IRS prints it: each part rounded to the cent. Null when the year is not loaded.
create function _levy_exempt(p_date date, p_frequency text, p_status text, p_dependents int) returns numeric language sql stable security definer set search_path = public as $$
  select round((l.rows -> 'standard' ->> coalesce(p_status, 'married_separately'))::numeric / p.n, 2) + round((l.rows ->> 'dependent')::numeric / p.n, 2) * case when p_status is null then 0 else coalesce(p_dependents, 0) end
    from payroll_order_limits l, (values ('weekly', 52), ('biweekly', 26), ('semimonthly', 24), ('monthly', 12)) p(f, n)
   where l.kind = 'levy' and p.f = p_frequency and p_date between l.effective_from and coalesce(l.effective_to, p_date)
$$;

-- ------------------------------------------------------------------ the order
alter table withholding_orders
  add column case_no text, add column issued_on date, add column received_on date,
  add column medical numeric(12,2) check (medical >= 0), add column arrears numeric(12,2) check (arrears >= 0),
  add column balance numeric(12,2) check (balance > 0), add column taken_before numeric(12,2) not null default 0 check (taken_before >= 0),
  add column levy_status text check (levy_status in ('single', 'married_separately', 'married_jointly', 'head_of_household')),
  add column levy_dependents int check (levy_dependents between 0 and 20), add column levy_extra numeric(12,2) check (levy_extra >= 0),
  add column vendor uuid references records(id), add column note text, add column entered_at timestamptz not null default now(),
  add column ended_at timestamptz, add column ended_by uuid references people(id) deferrable, add column end_reason text;
create function _order_kind(p text) returns text language sql immutable set search_path = public as $$
  select case when p in ('support', 'bankruptcy', 'levy', 'student_loan', 'other') then p when p ~* 'bankrupt|chapter.?13' then 'bankruptcy' when p ~* 'levy|irs|tax' then 'levy'
              when p ~* 'student|loan|education' then 'student_loan' when p ~* 'child|medical|support' and p !~* 'spous|alimony' then 'support' else 'other' end $$;
update withholding_orders set note = concat_ws(' ', note, 'Entered as: ' || kind || '.'), kind = _order_kind(kind) where kind <> _order_kind(kind);
alter table withholding_orders add constraint withholding_orders_kind_check check (kind in ('support', 'bankruptcy', 'levy', 'student_loan', 'other'));
comment on column withholding_orders.amount is 'Dollars each check. Support: the current child support; medical and arrears are beside it.';
comment on column withholding_orders.issued_on is 'The date on the order, or the day the judgment was entered.';
comment on column withholding_orders.received_on is 'The day the district got it. Orders of the same rank are taken in this order.';

-- What a deduction does to the pay an order is measured on (Tex. Fam. Code 101.010; 34 CFR 34.3)
alter table deduction_codes add column order_counts text check (order_counts in ('health', 'required', 'no'));
comment on column deduction_codes.order_counts is 'For a withholding order. health: health or hospital cover, taken off before support and student loans are measured. required: union dues, disability cover, or retirement that is not a choice, taken off before support only. no: never taken off. null: nobody has said.';

create function _order_name(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'support' then 'Child support' when 'SUPPORT' then 'Child support' when 'bankruptcy' then 'Bankruptcy, chapter 13' when 'BANKRUPT' then 'Bankruptcy, chapter 13' when 'levy' then 'Tax levy' when 'LEVY' then 'Tax levy'
              when 'student_loan' then 'Student loan' when 'STULOAN' then 'Student loan' when 'other' then 'Other order' when 'ORDER' then 'Other order' end $$;
create function _order_code(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'support' then 'SUPPORT' when 'bankruptcy' then 'BANKRUPT' when 'levy' then 'LEVY' when 'student_loan' then 'STULOAN' else 'ORDER' end $$;
-- When it must be sent: support by the second business day after the pay date (158.203(b)); the rest with the pay.
create function _order_due(p_code text, p_pay_date date) returns date language sql immutable set search_path = public as $$
  select case when p_code = 'SUPPORT' then (select d::date from generate_series(p_pay_date + 1, p_pay_date + 6, interval '1 day') d where extract(isodow from d) < 6 order by d offset 1 limit 1)
              when p_code in ('BANKRUPT', 'LEVY', 'STULOAN', 'ORDER') then p_pay_date end $$;
-- What released checks have taken for one order, with what the old system took
create function _order_taken(p_order uuid) returns numeric language sql stable security definer set search_path = public as $$
  select o.taken_before + coalesce((select sum(l.amount) from pay_run_lines l join pay_runs r on r.id = l.run where l.person = o.person and l.inputs ->> 'order' = o.id::text and r.status = 'Released'
           and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')), 0) from withholding_orders o where o.id = p_order $$;
-- Shares an amount evenly over several needs, to the cent, until each is met (158.207(b))
create function _even_split(p_total numeric, p_needs numeric[]) returns numeric[] language plpgsql immutable set search_path = public as $$
declare got numeric[] := array_fill(0::numeric, array[coalesce(cardinality(p_needs), 0)]); left_ numeric := greatest(coalesce(p_total, 0), 0); n int; each_ numeric; i int; x numeric;
begin
  loop
    select count(*) into n from generate_subscripts(p_needs, 1) k where got[k] < p_needs[k];
    exit when n = 0 or left_ < 0.01;
    each_ := greatest(trunc(left_ / n, 2), 0.01);
    for i in 1 .. cardinality(p_needs) loop
      x := least(each_, p_needs[i] - got[i], left_);
      if x > 0 then got[i] := got[i] + x; left_ := left_ - x; end if;
    end loop;
  end loop;
  return got;
end $$;

-- ------------------------------------------------------------------ one person's orders on one check
create function _payroll_orders(p_run text, p_person uuid, p_date date, p_frequency text, p_regular boolean) returns void
language plpgsql security definer set search_path = public as $$
declare ords withholding_orders[]; o record; stop_ text := _payroll_area_stop('orders'); gross numeric; law numeric; health numeric; req numeric; unsaid text; unsaid_amt numeric; volun numeric; dis numeric; dsup numeric; dloan numeric; lim jsonb; loan jsonb; oth jsonb;
        taken numeric := 0; loans numeric := 0; cap numeric; ask numeric; amt numeric; floor_ numeric; ex numeric; left_ numeric; ids uuid[]; cur numeric[]; arr numeric[]; g1 numeric[]; g2 numeric[]; total numeric; i int; how text; led uuid; bk boolean; lump numeric;
begin
  select array_agg(w) into ords from withholding_orders w where w.person = p_person and w.ended_at is null and w.starts <= p_date and (w.ends is null or w.ends >= p_date);
  if ords is null then return; end if;
  if stop_ is not null then
    insert into pay_run_exceptions (run, person, kind, blocking, message) select p_run, p_person, 'order_not_taken', false, format('%s order on file is NOT taken from this check. %s Until then, take it as an adjustment or a deduction someone has worked out by hand.',
      string_agg(_order_name(kind), ' and ' order by kind), stop_) from unnest(ords);
    return;
  end if;

  -- pay for work, less what the law requires withheld: federal tax, Social Security, Medicare, TRS and TRS-Care
  select coalesce(sum(l.amount) filter (where l.kind = 'earning' and e.federal_taxable is distinct from false), 0), coalesce(sum(l.amount) filter (where l.kind = 'tax'), 0),
         coalesce(sum(l.amount) filter (where l.kind = 'deduction' and d.order_counts = 'health'), 0), coalesce(sum(l.amount) filter (where l.kind = 'deduction' and d.order_counts = 'required'), 0),
         string_agg(distinct l.code, ', ') filter (where l.kind = 'deduction' and d.order_counts is null), coalesce(sum(l.amount) filter (where l.kind = 'deduction' and d.order_counts is null), 0)
    into gross, law, health, req, unsaid, unsaid_amt
    from pay_run_lines l left join earning_codes e on e.code = l.code and l.kind = 'earning' left join deduction_codes d on d.code = l.code and l.kind = 'deduction' where l.run = p_run and l.person = p_person;
  dis := greatest(gross - law, 0); dsup := greatest(dis - health - req, 0); dloan := greatest(dis - health, 0);
  if dis <= 0 then return; end if;
  bk := exists (select 1 from unnest(ords) where kind = 'bankruptcy');

  -- a rank that turns on dates needs them
  if exists (select 1 from unnest(ords) where kind = 'support') and exists (select 1 from unnest(ords) where kind = 'levy') and exists (select 1 from unnest(ords) where (kind = 'support' and issued_on is null) or (kind = 'levy' and received_on is null)) then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true,
      'There is a support order and a tax levy. Which comes first depends on their dates: add the date on the support order and the day the levy came, then build the run again (26 U.S.C. 6334(a)(8)).');
    return;
  end if;
  if (select count(*) from unnest(ords) where kind in ('levy', 'student_loan', 'other')) > 1 and exists (select 1 from unnest(ords) where kind in ('levy', 'student_loan', 'other') and received_on is null) then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true, 'There is more than one order, and they are taken in the order they came. Add the day each one was received, then build the run again (34 CFR 34.20).');
    return;
  end if;
  if exists (select 1 from unnest(ords) where kind = 'levy') and not bk and _levy_exempt(p_date, p_frequency, null, 0) is null then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true, format('The IRS''s table of what a levy leaves someone (Publication 1494) is not loaded for %s, so the levy can''t be figured.', extract(year from p_date)));
    return;
  end if;
  if exists (select 1 from unnest(ords) where kind = 'support' and coalesce(amount, 0) + coalesce(medical, 0) + coalesce(arrears, 0) <= 0) or exists (select 1 from unnest(ords) where kind in ('bankruptcy', 'other') and amount is null and percent is null) then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true, 'An order on file has no amount. Add the amount for each check from the order, or end it, then build the run again.');
    return;
  end if;

  select rows into lim from payroll_order_limits where kind = 'support' and p_date between effective_from and coalesce(effective_to, p_date);
  select rows into loan from payroll_order_limits where kind = 'student_loan' and p_date between effective_from and coalesce(effective_to, p_date);
  select rows into oth from payroll_order_limits where kind = 'other' and p_date between effective_from and coalesce(effective_to, p_date);
  if lim is null or loan is null or oth is null then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true, format('The limits on withholding orders are not loaded for %s.', to_char(p_date, 'FMMon FMDD, YYYY')));
    return;
  end if;
  floor_ := (oth -> 'floor' ->> p_frequency)::numeric;

  if not p_regular and exists (select 1 from unnest(ords) where kind <> 'levy' and percent is null and not (kind = 'student_loan' and amount is null)) then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_extra_check', false, 'An order with a set amount is taken on the regular check, not on this extra one.');
  end if;

  for o in select x.*, row_number() over () as n from (
      select w.*, case when kind = 'levy' and exists (select 1 from unnest(ords) s where s.kind = 'support') and w.received_on <= (select min(issued_on) from unnest(ords) s where s.kind = 'support') then 0
                       when kind = 'support' then 1 when kind = 'bankruptcy' then 2 else 3 end as rank from unnest(ords) w) x order by rank, received_on nulls last, entered_at, id loop
    amt := 0; how := null;
    if o.kind = 'support' then
      if led is not null then continue; end if;             -- all support orders are worked out together, at the first one
      led := o.id;
      if not p_regular then continue; end if;
      select array_agg(id order by received_on nulls last, entered_at, id), array_agg(least(coalesce(amount, 0) + coalesce(medical, 0), case when balance is null then 1e9 else greatest(balance - _order_taken(id), 0) end) order by received_on nulls last, entered_at, id),
             array_agg(least(coalesce(arrears, 0), case when balance is null then 1e9 else greatest(balance - _order_taken(id), 0) end) order by received_on nulls last, entered_at, id)
        into ids, cur, arr from unnest(ords) where kind = 'support';
      select sum(v) into total from (select unnest(cur) v union all select unnest(arr)) z;
      cap := round(dsup * (lim ->> 'share')::numeric, 2);
      if unsaid is not null and total > round((dsup - unsaid_amt) * (lim ->> 'share')::numeric, 2) then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_gap', true,
          format('The limit on their support order depends on %s. In Payroll setup, say whether it is health cover, dues or neither, then build the run again (Tex. Fam. Code 101.010).', unsaid));
        return;
      end if;
      cap := greatest(least(cap, dis - taken), 0);
      g1 := _even_split(least(cap, (select sum(v) from unnest(cur) v)), cur);
      g2 := _even_split(greatest(cap - (select sum(v) from unnest(g1) v), 0), arr);
      for i in 1 .. cardinality(ids) loop
        amt := g1[i] + g2[i];
        if amt <= 0 then continue; end if;
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          select p_run, p_person, 'deduction', 'SUPPORT', amt, jsonb_build_object('order', w.id, 'payee', w.payee, 'case', w.case_no, 'asked', cur[i] + arr[i], 'current', g1[i], 'arrears', g2[i], 'disposable', dsup, 'limit', cap, 'due', _order_due('SUPPORT', p_date), 'law', 'TX-FAM-158'),
                 format('Child support to %s: the order asks for %s%s. Pay that counts is %s (%s, less tax, Social Security, Medicare and TRS%s). At most half of it, %s, can go to support (Tex. Fam. Code 158.009)%s. Taken: %s.', w.payee, money_text(cur[i] + arr[i]),
                        case when arr[i] > 0 then format(', %s of it past due', money_text(arr[i])) else '' end, money_text(dsup), money_text(gross), case when health + req > 0 then format(' and %s of health cover, dues or required retirement', money_text(health + req)) else '' end, money_text(round(dsup * (lim ->> 'share')::numeric, 2)),
                        case when cardinality(ids) > 1 then ', shared evenly among their support orders, current support first (158.207)' else '' end, money_text(amt))
            from withholding_orders w where w.id = ids[i];
        taken := taken + amt;
      end loop;
      if total > cap then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_short', false, format('Their support %s %s a check, and the legal limit is %s. %s is not taken.', case when cardinality(ids) > 1 then 'orders ask for' else 'order asks for' end, money_text(total), money_text(cap), money_text(total - cap)));
      end if;
      continue;
    end if;

    left_ := case when o.balance is not null then greatest(o.balance - _order_taken(o.id), 0) end;
    if o.kind = 'bankruptcy' then
      if not p_regular and o.percent is null then continue; end if;
      ask := round(coalesce(o.amount, dis * o.percent), 2);
      amt := least(ask, greatest(dis - taken, 0), coalesce(left_, ask));
      how := format('The court ordered %s. The 25%% limit on other debts does not apply to a chapter 13 order (15 U.S.C. 1673(b)(1)).', money_text(ask));
    elsif bk then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_stayed', false,
        format('%s to %s is not taken, because a chapter 13 order is in effect and collecting older debts is stopped while the case is open (11 U.S.C. 362). Ask the trustee or counsel whether to end it.', _order_name(o.kind), o.payee));
      continue;
    elsif o.kind = 'levy' then
      -- take-home pay as it was when the levy came: later deductions are not counted
      select coalesce(sum(l.amount), 0) into volun from pay_run_lines l where l.run = p_run and l.person = p_person and l.kind = 'deduction' and not l.inputs ? 'order'
        and exists (select 1 from person_deductions d where d.person = p_person and d.code = l.code and d.starts <= coalesce(o.received_on, o.starts));
      ex := _levy_exempt(p_date, p_frequency, o.levy_status, o.levy_dependents) + coalesce(o.levy_extra, 0);
      if not p_regular and exists (select 1 from paychecks c join pay_runs r on r.id = c.run where c.person = p_person and c.status = 'Issued' and r.kind = 'regular' and c.pay_date <= p_date
                                     and c.pay_date > p_date - case p_frequency when 'weekly' then 7 when 'biweekly' then 14 when 'semimonthly' then 15 else 28 end) then ex := 0; end if;
      ask := greatest(round(dis - volun - taken - ex, 2), 0);
      amt := least(ask, coalesce(left_, ask));
      how := format('Take-home pay is %s%s. %s (IRS Publication 1494%s), and the levy takes the rest.', money_text(dis - volun - taken), case when taken > 0 then ' after the orders ahead of it' else '' end,
        case when ex = 0 then 'What a levy leaves them was already left on this pay period''s regular check' else format('%s is theirs to keep', money_text(ex)) end, case when o.levy_status is null then ', married filing separately with no dependents, because no statement came' else format(', %s, %s dependents', replace(o.levy_status, '_', ' '), coalesce(o.levy_dependents, 0)) end);
    else
      if o.kind = 'student_loan' then
        if not p_regular and o.amount is not null then continue; end if;
        ask := round(least(coalesce(o.amount, 1e9), dloan * least(coalesce(o.percent, (loan ->> 'share')::numeric), (loan ->> 'share')::numeric)), 2);
        cap := least(round(dloan * (loan ->> 'share')::numeric, 2) - loans, greatest(dloan - floor_, 0) - taken, case when taken > 0 then round(dloan * (loan ->> 'joint_share')::numeric, 2) - taken else 1e9 end);
        how := format('Up to 15%% of %s, which is pay less tax, Social Security, Medicare, TRS and health cover, and never leaving less than %s%s (34 CFR 34.19 and 34.20).', money_text(dloan), money_text(floor_), case when taken > 0 then format('; %s went to orders ahead of it, and together they stay within 25%%', money_text(taken)) else '' end);
      else
        if not p_regular and o.percent is null then continue; end if;
        ask := round(coalesce(o.amount, dis * o.percent), 2);
        cap := least(round(dis * (oth ->> 'share')::numeric, 2) - taken, greatest(dis - floor_, 0) - taken);
        how := format('The order asks for %s. At most 25%% of %s can go to orders like this, and never leaving less than %s%s (15 U.S.C. 1673).', money_text(ask), money_text(dis), money_text(floor_), case when taken > 0 then format('; %s went to orders ahead of it', money_text(taken)) else '' end);
      end if;
      amt := greatest(least(ask, cap, coalesce(left_, ask)), 0);
    end if;
    if o.kind <> 'levy' and amt < least(ask, coalesce(left_, ask)) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_short', false, format('%s to %s asks for %s, and the legal limit leaves %s this time.', _order_name(o.kind), o.payee, money_text(least(ask, coalesce(left_, ask))), money_text(amt)));
    end if;
    if left_ is not null and amt >= left_ then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_last', false, case when left_ = 0 then format('%s to %s is paid in full. End it.', _order_name(o.kind), o.payee) else format('This check pays off %s to %s. It ends by itself when the run is released.', lower(_order_name(o.kind)), o.payee) end);
    end if;
    if amt > 0 then
      insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
        values (p_run, p_person, 'deduction', _order_code(o.kind), amt, jsonb_build_object('order', o.id, 'payee', o.payee, 'case', o.case_no, 'asked', ask, 'disposable', case o.kind when 'student_loan' then dloan else dis end, 'before', taken, 'due', _order_due(_order_code(o.kind), p_date)),
                format('%s to %s. %s Taken: %s.', _order_name(o.kind), o.payee, how, money_text(amt)));
      taken := taken + amt;
      if o.kind = 'student_loan' then loans := loans + amt; end if;
    end if;
  end loop;

  select coalesce(sum(amount), 0) into lump from pay_run_lines where run = p_run and person = p_person and kind = 'earning' and code in ('ADJ', 'COMP') and amount > 0;
  if led is not null and lump >= 500 then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_lump_sum', false, format('%s of this is one-time pay. If it is a bonus or leave paid out, and their support order is an administrative writ, tell the Attorney General first and wait for the answer or 10 days (Tex. Fam. Code 158.215).', money_text(lump)));
  end if;
  if led is not null and exists (select 1 from payroll_people where person = p_person and status = 'Ended') then
    insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, p_person, 'order_left', false, 'They have a support order and are leaving. Tell the court or the Attorney General, and the other parent, within 7 days of their last day (Tex. Fam. Code 158.211).');
  end if;
end $$;

-- An order whose balance is paid ends by itself; a check voided since opens it again. A levy stays open until the IRS releases it.
create function _orders_settle(p_run text) returns void language plpgsql security definer set search_path = public as $$
begin
  update withholding_orders o set ended_at = now(), end_reason = 'Paid in full' where o.ended_at is null and o.balance is not null and o.kind <> 'levy'
     and o.id in (select (l.inputs ->> 'order')::uuid from pay_run_lines l where l.run = p_run and l.inputs ? 'order') and _order_taken(o.id) >= o.balance;
  update withholding_orders o set ended_at = null, end_reason = null where o.ended_at is not null and o.end_reason = 'Paid in full' and o.ended_by is null
     and o.id in (select (l.inputs ->> 'order')::uuid from pay_run_lines l where l.run = p_run and l.inputs ? 'order') and _order_taken(o.id) < o.balance;
end $$;

-- ------------------------------------------------------------------ entering, seeing and ending one
create function save_withholding_order(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; who uuid := (p ->> 'person')::uuid; k text := _order_kind(p ->> 'kind'); id_ uuid; v uuid; n numeric; pc numeric; bal numeric; f text;
begin
  a := authorize('payroll.setup', 'payroll', null, array[who]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is null or not exists (select 1 from people where id = who) then return refuse('payroll.setup', 'Choose the person.'); end if;
  if length(trim(coalesce(p ->> 'payee', ''))) < 3 then return refuse('payroll.setup', 'Say who it is paid to, as the order names them.'); end if;
  if _long_number(p ->> 'payee') or _long_number(p ->> 'note') then return refuse('payroll.setup', 'That holds a long number. Put the case or order number in its own box, and never a Social Security or account number.'); end if;
  if regexp_replace(coalesce(p ->> 'case_no', ''), '[ -]', '', 'g') ~ '^\d{9}$' then return refuse('payroll.setup', 'That looks like a Social Security number. Use the case or order number on the order.'); end if;
  begin
    n := nullif(p ->> 'amount', '')::numeric; pc := nullif(p ->> 'percent', '')::numeric; bal := nullif(p ->> 'balance', '')::numeric;
    perform (nullif(p ->> x, ''))::numeric from unnest(array['medical', 'arrears', 'taken_before', 'levy_extra']) x; perform (nullif(p ->> x, ''))::date from unnest(array['starts', 'ends', 'issued_on', 'received_on']) x;
  exception when others then return refuse('payroll.setup', 'An amount or a date can''t be read.'); end;
  select x into f from unnest(array['amount', 'medical', 'arrears', 'balance', 'taken_before', 'levy_extra']) x where nullif(p ->> x, '')::numeric < 0 limit 1;
  if f is not null then return refuse('payroll.setup', 'An amount can''t be below zero.'); end if;
  if nullif(p ->> 'starts', '') is null then return refuse('payroll.setup', 'Give the first pay date it applies to.'); end if;
  if k = 'support' then
    if pc is not null then return refuse('payroll.setup', 'A support order names dollars for each check. Use the line on the order for how often this person is paid.'); end if;
    if coalesce(n, 0) + coalesce(nullif(p ->> 'medical', '')::numeric, 0) + coalesce(nullif(p ->> 'arrears', '')::numeric, 0) <= 0 then return refuse('payroll.setup', 'Give the amount for each check: current support, medical support, past-due support, or more than one.'); end if;
  elsif k = 'levy' then
    if n is not null or pc is not null then return refuse('payroll.setup', 'A levy takes everything over what the IRS says to leave, so it has no amount. Give the filing status and dependents from the employee''s statement.'); end if;
  elsif k = 'student_loan' then
    if n is not null and pc is not null then return refuse('payroll.setup', 'Give the amount or the percent, one of them.'); end if;
    if pc > 0.15 then return refuse('payroll.setup', 'A student loan order takes at most 15% of disposable pay (34 CFR 34.19).'); end if;
  elsif num_nonnulls(n, pc) <> 1 or coalesce(n, pc) <= 0 then return refuse('payroll.setup', 'Give the amount for each check, or the percent, one of them.'); end if;
  if pc is not null and (pc <= 0 or pc > 1) then return refuse('payroll.setup', 'A percent is more than 0 and at most 100.'); end if;
  if nullif(p ->> 'vendor', '') is not null then
    v := (select id from records where kind = 'vendor' and key = p ->> 'vendor');
    if v is null then return refuse('payroll.setup', format('There is no vendor %s. Purchasing adds it first, or leave it empty.', p ->> 'vendor')); end if;
  end if;
  insert into withholding_orders (person, kind, amount, percent, payee, starts, ends, document, entered_by, case_no, issued_on, received_on, medical, arrears, balance, taken_before, levy_status, levy_dependents, levy_extra, vendor, note)
    values (who, k, n, pc, trim(p ->> 'payee'), (p ->> 'starts')::date, nullif(p ->> 'ends', '')::date, nullif(p ->> 'document', '')::uuid, current_person_id(), nullif(left(trim(p ->> 'case_no'), 60), ''), nullif(p ->> 'issued_on', '')::date, nullif(p ->> 'received_on', '')::date,
            case when k = 'support' then nullif(p ->> 'medical', '')::numeric end, case when k = 'support' then nullif(p ->> 'arrears', '')::numeric end, nullif(bal, 0), coalesce(nullif(p ->> 'taken_before', '')::numeric, 0),
            case when k = 'levy' then nullif(p ->> 'levy_status', '') end, case when k = 'levy' then nullif(p ->> 'levy_dependents', '')::int end, case when k = 'levy' then nullif(p ->> 'levy_extra', '')::numeric end, v, nullif(left(trim(p ->> 'note'), 400), '')) returning id into id_;
  perform write_audit('payroll.order.record', 'Allowed', format('Order %s recorded for %s', id_, who));
  return a || jsonb_build_object('id', id_, 'note', coalesce(_payroll_area_stop('orders'), 'Recorded. It is taken from the next run built, within the legal limit. A run already built takes it once it is built again.'));
end $$;

create or replace function record_withholding_order(p_person uuid, p_kind text, p_amount numeric, p_percent numeric, p_payee text, p_starts date, p_ends date default null, p_document uuid default null) returns jsonb
language sql security definer set search_path = public as $$
  select save_withholding_order(jsonb_strip_nulls(jsonb_build_object('person', p_person, 'kind', p_kind, 'amount', p_amount, 'percent', p_percent, 'payee', p_payee, 'starts', p_starts, 'ends', p_ends, 'document', p_document)))
$$;

create function end_withholding_order(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; o withholding_orders;
begin
  select * into o from withholding_orders where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such order.'); end if;
  a := authorize('payroll.setup', 'payroll', null, array[o.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if o.ended_at is not null then return refuse('payroll.setup', 'It has already ended.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('payroll.setup', 'Say why it ends, like the letter that released it. It stays on the record.'); end if;
  update withholding_orders set ended_at = now(), ended_by = current_person_id(), end_reason = left(trim(p_reason), 400) where id = p_id;
  perform write_audit('payroll.order.end', 'Allowed', format('Order %s ended for %s: %s', p_id, o.person, left(trim(p_reason), 200)));
  return a || jsonb_build_object('id', p_id, 'note', 'Ended. No run built from now on takes it. The order stays on file.');
end $$;

-- One person's orders. Payroll Managers and the chief over Payroll, as before (0149).
create function person_orders(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'stop', _payroll_area_stop('orders'), 'may_see', payroll_manager(), 'mine', p_person = current_person_id(),
    'open', (select count(*) from withholding_orders where person = p_person and ended_at is null and (ends is null or ends >= current_date)),
    'orders', case when payroll_manager() then (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'kind', o.kind, 'name', _order_name(o.kind), 'payee', o.payee, 'case_no', o.case_no, 'amount', o.amount, 'percent', o.percent, 'medical', o.medical, 'arrears', o.arrears,
        'balance', o.balance, 'taken', _order_taken(o.id), 'issued_on', o.issued_on, 'received_on', o.received_on, 'starts', o.starts, 'ends', o.ends, 'levy_status', o.levy_status, 'levy_dependents', o.levy_dependents, 'note', o.note,
        'ended_on', o.ended_at::date, 'end_reason', o.end_reason, 'vendor', (select key from records where id = o.vendor)) order by o.ended_at is not null, o.starts desc, o.id), '[]') from withholding_orders o where o.person = p_person) end);
end $$;

-- ------------------------------------------------------------------ into the check, the release and the void
do $do$ begin
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$    if exists (select 1 from withholding_orders where person = pp.person and starts <= r.pay_date and (ends is null or ends >= r.pay_date)) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'order_on_file', true,
        'Order on file. Pause and confirm. Its limits and priority come only from the law, which has not been read into the system yet. UNVERIFIED — LEGAL REVIEW REQUIRED.');
    end if;
$x$, '');
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$    select v_gross - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) into v_net$x$,
    $x$    -- withholding orders last: what they may take is measured after tax, TRS and health cover (0861)
    perform _payroll_orders(p_run, pp.person, r.pay_date, g.frequency, regular_ and not coalesce(pp.person = any (soon_), false));

    select v_gross - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) into v_net$x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$format('Net pay would be %s. Fix the deductions or the adjustment first.', to_char(v_net, 'FM$999,990.00'))$x$,
    $x$format('Net pay would be %s. Fix the deductions or the adjustment first.%s', to_char(v_net, 'FM$999,990.00'), case when exists (select 1 from pay_run_lines where run = p_run and person = pp.person and inputs ? 'order') then ' An order from a court or an agency comes before the deductions they chose, so lower or end one of those.' else '' end)$x$);
  perform pg_temp.swap('release_pay_run(text)', $x$released_at = clock_timestamp() where id = p_run;$x$, $x$released_at = clock_timestamp() where id = p_run;
  perform _orders_settle(p_run);$x$);
  perform pg_temp.swap('void_paycheck(text,text,text)', $x$  perform _publish('payroll.check.voided'$x$, $x$  perform _orders_settle(c.run);
  perform _publish('payroll.check.voided'$x$);
  perform pg_temp.swap('_payroll_owed_lines(text)', $x$l.code, coalesce((select name from records where id = d.payee),$x$, $x$l.code, coalesce(case when l.inputs ? 'order' then l.inputs ->> 'payee' end, (select name from records where id = d.payee),$x$);
  -- a name in place of a code, on the stub and on the review
  perform pg_temp.swap('release_pay_run(text)', $x$'deductions', (select jsonb_agg(jsonb_build_object('code', code, 'name', code,$x$, $x$'deductions', (select jsonb_agg(jsonb_build_object('code', code, 'name', coalesce(_order_name(code), code),$x$);
  perform pg_temp.swap('_pay_moves(text,text,uuid)', $x$when 'TRS_CARE_ER' then 'TRS-Care, district share' end, x.code)$x$, $x$when 'TRS_CARE_ER' then 'TRS-Care, district share' end, _order_name(x.code), x.code)$x$);
  -- the phone lists open orders only
  perform pg_temp.swap('payroll_person_app(uuid)', $x$jsonb_build_object('kind', w.kind, 'payee', w.payee, 'amount', money_text(w.amount),$x$, $x$jsonb_build_object('kind', _order_name(w.kind), 'payee', w.payee, 'amount', money_text(nullif(coalesce(w.amount, 0) + coalesce(w.medical, 0) + coalesce(w.arrears, 0), 0)),$x$);
  perform pg_temp.swap('payroll_person_app(uuid)', $x$from withholding_orders w where w.person = p_person)$x$, $x$from withholding_orders w where w.person = p_person and w.ended_at is null)$x$);
end $do$;

-- The phone's view of a person: the W-4 in use, and why orders are not taken where they are not
do $do$ begin
  perform pg_temp.swap('payroll_person_app(uuid)', $x$    'orders', case when payroll_manager()$x$, $x$    'w4', (select jsonb_build_object('form_year', t.form ->> 'form_year', 'effective', t.effective) from tax_elections t where t.person = p_person and t.effective <= current_date order by t.effective desc, t.entered_at desc limit 1),
    'orders_stop', _payroll_area_stop('orders'), 'orders', case when payroll_manager()$x$);
end $do$;

-- A demo district's copy gives every order a new id, so the lines that took it follow (as _clone_learning_ids does, 0403)
create function _clone_order_ids() returns trigger language plpgsql set search_path = public as $$
begin
  if current_setting('k12.cloning', true) is distinct from 'on' or to_regclass('pg_temp._clone_map') is null then return new; end if;
  new.inputs := new.inputs || jsonb_build_object('order', coalesce((select c.new from pg_temp._clone_map c where c.tbl = 'withholding_orders'::regclass and c.old = new.inputs ->> 'order'), new.inputs ->> 'order'));
  return new;
end $$;
create trigger clone_order_ids before insert on pay_run_lines for each row when (new.inputs ? 'order') execute function _clone_order_ids();
alter table pay_run_lines enable always trigger clone_order_ids;   -- a demo copy is made with triggers off (0730)
revoke all on function _clone_order_ids() from public, anon, authenticated;

revoke all on function _levy_exempt(date, text, text, int), _order_kind(text), _order_name(text), _order_code(text), _order_due(text, date), _order_taken(uuid), _even_split(numeric, numeric[]), _payroll_orders(text, uuid, date, text, boolean),
  _orders_settle(text), save_withholding_order(jsonb), end_withholding_order(uuid, text), person_orders(uuid) from public, anon, authenticated;
grant execute on function save_withholding_order(jsonb), end_withholding_order(uuid, text), person_orders(uuid) to authenticated;
select _hand_functions_to_app();
