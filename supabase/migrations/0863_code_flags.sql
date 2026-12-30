-- 0863: Payroll says on screen what each pay and deduction code does to taxes, TRS and withholding orders.
-- Before this, only a demo file set it. Every code in a real district stayed unset, and an unset code stops every run that uses it.
--
-- THE FAULT PUT RIGHT. One flag, reduces_federal, lowered income tax wages and Social Security and Medicare wages together. A 403(b) or a
-- 457(b) lowers income tax wages only. On the database as it was: $5,000 of pay and $500 to a 403(b) took Medicare on $4,500 ($65.25) where the
-- law asks $5,000 ($72.50), and boxes 3 and 5 of the W-2 came out $500 low. reduces_medicare is now its own flag, for Social Security and
-- Medicare both, because the same rules decide both.
--
-- THE RULES USED, AND WHERE THEY WERE READ (Dec 29 and 30, 2026). Not confirmed by counsel or a CPA.
--   Before-tax 403(b), 457(b) and 401(k) pay: no income tax withheld, but Social Security and Medicare are; Roth pay: all three.   IRS, Retirement plan FAQs regarding
--     contributions, https://www.irs.gov/retirement-plans/retirement-plan-faqs-regarding-contributions-are-retirement-plan-contributions-subject-to-withholding-for-fica-medicare-or-federal-income-tax
--   Box 1 leaves out elective deferrals; boxes 3 and 5 hold them; box 12 D, E, G, AA and BB name them; box 10 is dependent care.   IRS General Instructions
--     for Forms W-2 and W-3 (2026), https://www.irs.gov/instructions/iw2w3 and https://www.irs.gov/pub/irs-pdf/iw2w3.pdf
--   Health cover, flexible spending, dependent care and a health savings account, paid through a cafeteria plan: none of the three.   IRS, FAQs for government
--     entities regarding cafeteria plans, https://www.irs.gov/government-entities/federal-state-local-governments/faqs-for-government-entities-regarding-cafeteria-plans
--   None of those lowers TRS pay; overtime paid as it is worked counts; comp time paid out never does.   TRS of Texas, Creditable compensation,
--     https://trs.texas.gov/employers/compensation/creditable-compensation . That page does not say what substitute pay or a one-time adjustment is, so those are left for a person to answer.
--   What a deduction does to a withholding order (order_counts): Tex. Fam. Code 101.010 and 34 CFR 34.3 (0861).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0863: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

alter table deduction_codes add column reduces_medicare boolean,
  add column flags_by uuid references people(id) on delete set null deferrable, add column flags_at timestamptz, add column flags_checked text;
alter table earning_codes add column flags_by uuid references people(id) on delete set null deferrable, add column flags_at timestamptz, add column flags_checked text;
comment on column deduction_codes.reduces_federal is 'Lowers the pay federal income tax is withheld on (W-2 box 1).';
comment on column deduction_codes.reduces_medicare is 'Lowers the pay Social Security and Medicare are figured on (W-2 boxes 3 and 5). A 403(b) does not.';
comment on column deduction_codes.flags_checked is 'The CPA or counsel who confirmed the answers, as the person who set them wrote it.';
-- a code set before today keeps what it did, except a retirement deferral, which was wrong
update deduction_codes set reduces_medicare = case when w2_box in ('D', 'E', 'F', 'G') then false else reduces_federal end where reduces_federal is not null;
-- A deduction that does not lower income tax wages never lowers Medicare wages, so only a before-tax one has to say.
create function _medicare_said() returns trigger language plpgsql set search_path = public as $$
begin if new.reduces_federal = false then new.reduces_medicare := false; end if; return new; end $$;
create trigger medicare_said before insert or update of reduces_federal, reduces_medicare on deduction_codes for each row execute function _medicare_said();

-- ------------------------------------------------------------------ setting them
create function set_code_flags(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.setup', 'payroll'); c text := upper(trim(p ->> 'code')); fed boolean; med boolean; trs boolean; box text := nullif(p ->> 'w2_box', ''); ord text := nullif(p ->> 'orders', ''); by_ text := nullif(left(trim(p ->> 'checked_by'), 160), '');
        real_ boolean := (select kind = 'district' from organizations where id = current_org()); used boolean;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin fed := nullif(p ->> 'federal', '')::boolean; med := nullif(p ->> 'medicare', '')::boolean; trs := nullif(p ->> 'trs', '')::boolean;
  exception when others then return refuse('payroll.setup', 'Each answer is yes or no.'); end;
  if real_ and by_ is null then return refuse('payroll.setup', 'Name the CPA or counsel who confirmed this code. What it does to taxes is a legal answer, and the district is the one that owes it.'); end if;
  if p ->> 'type' = 'earning' then
    update earning_codes set federal_taxable = fed, trs_creditable = trs, flags_by = current_person_id(), flags_at = now(), flags_checked = by_ where code = c;
  else
    if fed is false then med := false; end if;
    if box is not null and box not in ('D', 'E', 'F', 'G', 'H', 'W', 'AA', 'BB', 'DD', '10') then return refuse('payroll.setup', 'That is not a W-2 box this file can fill.'); end if;
    if box in ('D', 'E', 'F', 'G') and (fed is false or med) then return refuse('payroll.setup', 'A before-tax 401(k), 403(b) or 457(b) lowers the pay income tax is on, and not the pay Social Security and Medicare are on (IRS General Instructions for Forms W-2 and W-3).'); end if;
    if box in ('AA', 'BB') and fed then return refuse('payroll.setup', 'Roth pay is taxed now, so it lowers nothing (IRS General Instructions for Forms W-2 and W-3).'); end if;
    if ord is not null and ord not in ('health', 'required', 'no') then return refuse('payroll.setup', 'For withholding orders, say health cover, dues or required retirement, or neither.'); end if;
    update deduction_codes set reduces_federal = fed, reduces_medicare = med, reduces_trs = trs, order_counts = ord, w2_box = box, flags_by = current_person_id(), flags_at = now(), flags_checked = by_ where code = c;
  end if;
  if not found then return refuse('payroll.setup', 'There is no such code. Look at the list again.'); end if;
  used := exists (select 1 from pay_run_lines l join pay_runs r on r.id = l.run where l.code = c and r.status = 'Released' and extract(year from r.pay_date) = extract(year from current_date));
  perform write_audit('payroll.setup', 'Allowed', format('Code %s: income tax %s, Social Security and Medicare %s, TRS %s, orders %s, W-2 box %s; confirmed by %s', c, coalesce(fed::text, 'unset'), coalesce(med::text, 'unset'), coalesce(trs::text, 'unset'), coalesce(ord, 'unset'), coalesce(box, 'none'), coalesce(by_, 'nobody named')));
  return a || jsonb_build_object('code', c, 'note', case when used then 'Saved. This code was already used in pay released this year. Those checks keep the tax they took, and the W-2 figures for the year now read this way, so check them.' else 'Saved. It is used from the next run built.' end);
end $$;

-- ------------------------------------------------------------------ a starter list, offered as a draft
create function _code_starters() returns table (type text, code text, name text, side text, federal boolean, medicare boolean, trs boolean, orders text, w2_box text, about text) language sql immutable set search_path = public as $$
  values ('earning', 'REG', 'Regular pay', null::text, true, null::boolean, true, null::text, null::text, 'Taxed, and counts for TRS.'),
    ('earning', 'OT', 'Overtime', null, true, null, true, null, null, 'Taxed. Counts for TRS when it is paid as it is worked.'),
    ('earning', 'DOCK', 'Unpaid absence', null, true, null, true, null, null, 'Takes back regular pay, so it is treated the same way.'),
    ('earning', 'LEAVE', 'Paid leave, hourly staff', null, true, null, true, null, null, 'Taxed. Leave counts for TRS when it is taken.'),
    ('earning', 'COMP', 'Comp time paid out', null, true, null, false, null, null, 'Taxed. Comp time turned into money never counts for TRS.'),
    ('earning', 'XDUTY', 'Extra duty', null, true, null, null, null, null, 'Taxed. Whether it counts for TRS depends on the duty: ask.'),
    ('earning', 'SUB', 'Substitute pay', null, true, null, null, null, null, 'Taxed. TRS''s page on pay does not settle it: ask.'),
    ('earning', 'ADJ', 'One-time adjustment', null, true, null, null, null, null, 'Taxed. Whether it counts for TRS depends on what it is for: ask. A bonus does not.'),
    ('deduction', '403B', '403(b), before tax', 'employee', true, false, false, 'no', 'E', 'Lowers income tax now. Social Security and Medicare are still owed on it.'),
    ('deduction', '403BR', '403(b), Roth', 'employee', false, false, false, 'no', 'BB', 'Taxed now, so it lowers nothing.'),
    ('deduction', '457B', '457(b), before tax', 'employee', true, false, false, 'no', 'G', 'Lowers income tax now. Social Security and Medicare are still owed on it.'),
    ('deduction', 'HEALTH', 'Health plan, before tax', 'employee', true, true, false, 'health', null, 'Only when the district has a cafeteria plan (section 125).'),
    ('deduction', 'DENTAL', 'Dental plan, before tax', 'employee', true, true, false, 'health', null, 'Only when it is in the district''s cafeteria plan. If it is paid after tax, answer No to all three.'),
    ('deduction', 'VISION', 'Vision plan, before tax', 'employee', true, true, false, 'health', null, 'Only when it is in the district''s cafeteria plan. If it is paid after tax, answer No to all three.'),
    ('deduction', 'FSA', 'Flexible spending, health', 'employee', true, true, false, 'no', null, 'Through the cafeteria plan.'),
    ('deduction', 'DCARE', 'Flexible spending, dependent care', 'employee', true, true, false, 'no', '10', 'Through the cafeteria plan, up to the IRS''s yearly limit.'),
    ('deduction', 'HSA', 'Health savings account', 'employee', true, true, false, 'no', 'W', 'Through the cafeteria plan, for someone in a high deductible plan.'),
    ('deduction', 'DUES', 'Association dues', 'employee', false, false, false, 'required', null, 'After tax. Union dues come off before a child support limit is figured.'),
    ('deduction', 'LIFE', 'Extra life insurance', 'employee', false, false, false, 'no', null, 'After tax.'),
    ('deduction', 'DISAB', 'Disability cover, after tax', 'employee', false, false, false, 'required', null, 'After tax. It comes off before a child support limit is figured.'),
    ('deduction', 'SAVE', 'Savings or credit union', 'employee', false, false, false, 'no', null, 'After tax.')
$$;
comment on function _code_starters() is 'A draft for a person to accept, from the sources at the top of 0863. Not checked by counsel or a CPA.';

create function payroll_codes() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'may_set', check_authority(current_person_id(), 'payroll.setup', 'payroll') is null, 'real', (select kind = 'district' from organizations where id = current_org()),
    'earnings', (select coalesce(jsonb_agg(jsonb_build_object('type', 'earning', 'code', code, 'name', name, 'federal', federal_taxable, 'trs', trs_creditable, 'checked', flags_checked, 'by', _payroll_name(flags_by), 'at', flags_at, 'unset', federal_taxable is null or trs_creditable is null) order by code), '[]') from earning_codes),
    'deductions', (select coalesce(jsonb_agg(jsonb_build_object('type', 'deduction', 'code', d.code, 'name', d.name, 'side', d.side, 'limit', d.annual_limit, 'payee', (select name from records where id = d.payee), 'federal', reduces_federal, 'medicare', reduces_medicare, 'trs', reduces_trs, 'orders', order_counts, 'w2_box', w2_box,
         'checked', flags_checked, 'by', _payroll_name(flags_by), 'at', flags_at, 'unset', reduces_federal is null or reduces_trs is null or reduces_medicare is null) order by d.code), '[]') from deduction_codes d),
    -- offered: a code the district does not have, or has and has not answered
    'starters', (select coalesce(jsonb_agg(to_jsonb(s) || jsonb_build_object('here', coalesce(e.code, d.code) is not null) order by s.type desc, s.code), '[]') from _code_starters() s
         left join earning_codes e on s.type = 'earning' and e.code = s.code left join deduction_codes d on s.type = 'deduction' and d.code = s.code
        where (s.type = 'earning' and e.code is not null and (e.federal_taxable is null or (e.trs_creditable is null and s.trs is not null))) or (s.type = 'deduction' and (d.code is null or d.reduces_federal is null and d.reduces_medicare is null and d.reduces_trs is null))));
end $$;

-- Accepting some of it. It fills only what nobody has answered, and it never changes an answer.
create function accept_code_starters(p_codes text[], p_checked_by text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.setup', 'payroll'); s record; n int := 0; by_ text := nullif(left(trim(p_checked_by), 160), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if by_ is null and (select kind = 'district' from organizations where id = current_org()) then return refuse('payroll.setup', 'This list has not been checked by counsel or a CPA. Name who confirmed it for the district first.'); end if;
  for s in select * from _code_starters() x where x.code = any (p_codes) loop
    if s.type = 'earning' then
      update earning_codes set federal_taxable = coalesce(federal_taxable, s.federal), trs_creditable = coalesce(trs_creditable, s.trs), flags_by = current_person_id(), flags_at = now(), flags_checked = by_
       where code = s.code and (federal_taxable is null or trs_creditable is null);
    else
      insert into deduction_codes (code, name, side, reduces_federal, reduces_medicare, reduces_trs, order_counts, w2_box, flags_by, flags_at, flags_checked) values (s.code, s.name, s.side, s.federal, s.medicare, s.trs, s.orders, s.w2_box, current_person_id(), now(), by_)
        on conflict (org_id, code) do update set reduces_federal = excluded.reduces_federal, reduces_medicare = excluded.reduces_medicare, reduces_trs = excluded.reduces_trs, order_counts = coalesce(deduction_codes.order_counts, excluded.order_counts), w2_box = coalesce(deduction_codes.w2_box, excluded.w2_box),
          flags_by = excluded.flags_by, flags_at = excluded.flags_at, flags_checked = excluded.flags_checked
        where deduction_codes.reduces_federal is null and deduction_codes.reduces_medicare is null and deduction_codes.reduces_trs is null;
    end if;
    if found then n := n + 1; end if;
  end loop;
  if n = 0 then return refuse('payroll.setup', 'None of those needed an answer. Look at the list again.'); end if;
  perform write_audit('payroll.setup', 'Allowed', format('%s starter codes accepted: %s; confirmed by %s', n, array_to_string(p_codes, ', '), coalesce(by_, 'nobody named')));
  return a || jsonb_build_object('accepted', n);
end $$;

-- ------------------------------------------------------------------ the check
do $do$ begin
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$    ficaw := fw;
$x$, $x$    -- Social Security and Medicare have their own flag: a 403(b) lowers income tax wages and not these (0863)
    ficaw := (select coalesce(sum(l.amount), 0) from pay_run_lines l left join earning_codes e on e.code = l.code
               where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.federal_taxable is distinct from false)
           - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                       where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_medicare), 0);
$x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$             format('Code %s: whether it counts toward taxable or TRS wages is not set. Pause and confirm: it comes only from the IRS and TRS rules.', l.code)$x$,
    $x$             format('Code %s: nobody has said what it does to taxes and TRS. Set it in Payroll setup, then build the run again.', l.code)$x$);
  perform pg_temp.swap('_payroll_build(text,uuid)', $x$(d.reduces_federal is null or d.reduces_trs is null)));$x$, $x$(d.reduces_federal is null or d.reduces_trs is null or (l.kind = 'deduction' and d.reduces_medicare is null))));$x$);
  perform pg_temp.swap('save_deduction_code(text,text,text,numeric,text)', $x$'Unset: whether it reduces taxable or TRS wages comes only from the IRS and TRS rules. Pause and confirm.')$x$, $x$'Saved. Say next what it does to taxes and TRS. A run that uses it waits until you do.')$x$);
  perform pg_temp.swap('set_trs_membership(uuid,boolean)', $x$'Recorded. Who must be a TRS member comes only from the TRS rules. Pause and confirm.'$x$, $x$'Recorded. TRS''s own rules say who must be a member; check them when a job or its hours change.'$x$);
  -- picking a retirement box says the rest of the answer
  perform pg_temp.swap('set_deduction_w2(text,text)', $x$  update deduction_codes set w2_box = nullif(p_box, '') where code = p_code;$x$,
    $x$  if p_box in ('D', 'E', 'F', 'G') and exists (select 1 from deduction_codes where code = p_code and (reduces_medicare or reduces_federal = false)) then return refuse('payroll.setup', 'This code does not work like a before-tax 401(k), 403(b) or 457(b), which lowers the pay income tax is on and not the pay Social Security and Medicare are on. Change what it does in Payroll setup first.'); end if;
  update deduction_codes set w2_box = nullif(p_box, ''), reduces_medicare = case when p_box in ('D', 'E', 'F', 'G') and reduces_federal then false else reduces_medicare end where code = p_code;$x$);
  perform pg_temp.swap('payroll_setup_app(text)', $x$'federal', reduces_federal, 'trs', reduces_trs)$x$, $x$'federal', reduces_federal, 'medicare', reduces_medicare, 'trs', reduces_trs)$x$);
end $do$;

revoke all on function _medicare_said(), set_code_flags(jsonb), _code_starters(), payroll_codes(), accept_code_starters(text[], text) from public, anon, authenticated;
grant execute on function set_code_flags(jsonb), payroll_codes(), accept_code_starters(text[], text) to authenticated;
select _hand_functions_to_app();
