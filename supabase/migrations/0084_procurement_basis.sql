-- Finance: say which rule a purchase tripped, and cite the right source for it (customer review, 2026-11-29).
--
-- Before: one setting, board_threshold ($50,000), was described as "CH(LOCAL); TEC 44.031" and the hold message
-- called it "the $50,000 threshold (TEC 44.031)". That mixed two different rules:
--   * State law: a competitive procurement method is required for purchases valued at $100,000 or more in the
--     aggregate for each 12-month period. Tex. Educ. Code § 44.031(a), as amended by S.B. 1173 (89th Leg., R.S.),
--     effective Sept. 1, 2025. (Was $50,000 before that date.)   VERIFIED against the enrolled bill and its analysis.
--   * District policy: the amount at which the board must approve, and at which this district asks for a
--     procurement, is the district's own choice in CH(LOCAL). A district may be stricter than state law.
-- Nothing about who may approve what changes here. The district threshold still drives the hold and the limits.
-- The state figure is recorded beside it, and each message names the rule that applied.
-- Also: the prompt-payment basis now names both deadlines in Gov't Code § 2251.021 (31st day; 46th day for a
-- political subdivision whose governing body meets once a month or less).   VERIFIED against the statute text.

insert into settings (key, value, basis, category, label, description, value_type, owner, min_value, max_value, org_id)
select 'competitive_threshold', '100000'::jsonb,
       'Tex. Educ. Code § 44.031(a), as amended by S.B. 1173 (89th Leg., R.S.), effective Sept. 1, 2025.',
       'Finance', 'State competitive procurement threshold',
       'State law requires a competitive procurement method for purchases valued at this amount or more in the aggregate for each 12-month period. Set by statute, not by the district. The district''s own threshold in CH(LOCAL) may be lower.',
       'number', 'board', 100000, 100000, o.id
from organizations o
where not exists (select 1 from settings x where x.org_id = o.id and x.key = 'competitive_threshold');

update settings
   set basis = 'CH(LOCAL), the district''s purchasing policy. Purchases and contracts at or above this amount need board approval, and a purchase that would reach it without a contract is held for a procurement. A district may set this below the state competitive threshold (Tex. Educ. Code § 44.031(a)), never above it.',
       description = coalesce(description, 'The district''s own threshold. State law sets the competitive procurement threshold separately.')
 where key = 'board_threshold' and basis like 'CH(LOCAL); TEC 44.031.%';

update settings
   set basis = 'Tex. Gov''t Code § 2251.021: a payment is overdue on the 31st day after the later of delivery, completion or the invoice; on the 46th day for a political subdivision whose governing body meets once a month or less often. The district chooses which applies to it.'
 where key = 'prompt_pay_days' and basis like 'Days to pay after the later of delivery, completion or invoice (Gov''t Code 2251.021%';

create or replace function competitive_threshold() returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce((select (value #>> '{}')::numeric from settings where key = 'competitive_threshold'), 100000)
$$;

-- Same checks, same order, same outcomes as 0003. Only the wording of the procurement hold changes.
create or replace function requisition_checks(p_vendor uuid, p_account uuid, p_amount numeric,
  out status text, out note text, out contract uuid)
language plpgsql stable security definer set search_path = public as $$
declare k contract_terms; left_amt numeric; avail numeric; grant_acct boolean; exempt boolean; thr numeric := board_threshold();
        state_thr numeric := competitive_threshold(); total numeric;
begin
  select * into k from contract_terms t where t.vendor = p_vendor and t.starts <= current_date order by t.ends desc limit 1;
  if found then
    left_amt := contract_left(k.contract);
    if k.ends < current_date then
      status := 'Stopped: contract expired';
      note := format('The contract ended %s. A new procurement or board renewal is needed.', to_char(k.ends, 'Mon DD, YYYY'));
      return;
    end if;
    if p_amount > left_amt then
      status := 'Stopped: over contract limit';
      note := format('$%s left of the $%s board-approved limit (%s). The board must raise the limit or the district must rebid.',
                     to_char(left_amt, 'FM999,999,990.00'), to_char(k.nte, 'FM999,999,990'), k.board_action);
      return;
    end if;
    contract := k.contract;
    note := format('Under contract (%s), board-approved %s. $%s left after this purchase.', k.method, k.board_action,
                   to_char(left_amt - p_amount, 'FM999,999,990.00'));
  else
    select vp.exempt into exempt from vendor_profiles vp where vp.vendor = p_vendor;
    total := vendor_12mo(p_vendor) + p_amount;
    if not coalesce(exempt, false) and total >= thr then
      status := 'Held: procurement needed';
      if total >= state_thr then
        note := format('No contract on file, and spending with this vendor would reach $%s in 12 months. State law requires a competitive procurement method at $%s (Tex. Educ. Code § 44.031(a)). Purchasing must run one first.',
                       to_char(total, 'FM999,999,990.00'), to_char(state_thr, 'FM999,999,990'));
      else
        note := format('No contract on file, and spending with this vendor would reach $%s in 12 months, at or over the district''s $%s threshold (CH(LOCAL)). State law requires a competitive method at $%s (Tex. Educ. Code § 44.031(a)); the district''s policy is stricter. Purchasing must run a procurement first.',
                       to_char(total, 'FM999,999,990.00'), to_char(thr, 'FM999,999,990'), to_char(state_thr, 'FM999,999,990'));
      end if;
      return;
    end if;
  end if;

  avail := budget_available(p_account);
  select b.is_grant into grant_acct from budget_lines b where b.account = p_account and b.fiscal_year = fiscal_year();
  if p_amount > avail then
    if coalesce(grant_acct, false) then
      note := concat_ws(' ', note, format('Over the grant budget by $%s. Routed to Federal Programs for review.', to_char(p_amount - avail, 'FM999,999,990.00')));
    else
      status := 'Stopped: over budget';
      note := format('$%s available in this account. Request a budget transfer.', to_char(avail, 'FM999,999,990.00'));
      return;
    end if;
  end if;
  status := 'Pending approval';
end $$;

revoke all on function competitive_threshold() from public, anon, authenticated;
select _hand_functions_to_app();
