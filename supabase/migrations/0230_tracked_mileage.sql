-- 0230 Mileage the iPhone app tracked (docs/work-orders/2026-12-15-app-mileage.md). MONEY.
--
-- A person may let the iPhone app track the miles they drive for work. It is their own choice, off until they turn
-- it on, and their home and base are kept on their phone. The server never receives a location: at the end of a day
-- the phone asks the person to approve that day's miles, and only then sends the date, the miles and a short
-- description. The day becomes a Mileage line on the person's own monthly mileage report, an ordinary expense report
-- (0133): the district's rate turns miles into dollars, the person sends the report when they choose, and their
-- supervisor or Accounts Payable approves it as any other report. Who reads it is unchanged: the person, whoever they
-- report to, and finance staff (expense_reports_staff, 0133).
--
-- Source: the district's DEE(LOCAL) is not supplied, so which account pays and whether driving between home and the
-- person's base counts are settings the district enters, empty until it does. No screen cites a policy.
--
--   travel_mileage_account          setting: the account a tracked-mileage report charges (CFO; empty until set)
--   travel_mileage_counts_commute   setting: whether driving between home and base counts (CFO; empty: it doesn't)
--   a new district never inherits the demo's made-up rate or account when its settings are copied from the demo
--   expense_reports.mileage_month   the month a report gathers the phone's tracked days for
--   expense_lines.tracked           the line is a day the phone tracked and the person approved
--   my_mileage()                    what the phone needs: whether mileage can be claimed, the rate, the days sent
--   log_tracked_mileage(...)        the person approves a day: its line is added, or put in place of that day's line

alter table expense_reports add column if not exists mileage_month date
  check (mileage_month is null or mileage_month = date_trunc('month', mileage_month)::date);
alter table expense_lines add column if not exists tracked boolean not null default false;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, 'null'::jsonb, 'A district choice from its own travel policy (DEE(LOCAL)). This stack supplies none.',
       'Finance', x.l, x.d, x.t, 'cfo'
  from organizations o, (values
    ('travel_mileage_account', 'Account for tracked mileage', 'text',
     'The account code (its key) that mileage tracked on the iPhone app is charged to. Empty until the district sets it; tracked mileage cannot be sent until then.'),
    ('travel_mileage_counts_commute', 'Tracked mileage counts the commute', 'boolean',
     'Whether driving between a person''s home and their base counts as work mileage. Empty or off: the phone leaves those trips out, and the person sees them left out before they approve a day.')) x(k, l, t, d)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- A new district starts with a copy of the demo district's settings (create_organization, 0014). The demo's made-up
-- mileage rate and account must not come with it: a real district enters its own. A sandbox copy of the demo
-- (k12.cloning, 0013) keeps them, because it is still the demo. Changing a setting later is an update and is untouched.
create or replace function _settings_no_demo_mileage() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.key in ('travel_mileage_rate', 'travel_mileage_account') and coalesce(current_setting('k12.cloning', true), '') <> 'on' then
    new.value := 'null'::jsonb;
    if new.basis like 'Demo value%' then
      new.basis := 'A district choice from its own travel policy (DEE(LOCAL)). This stack supplies none.';
    end if;
  end if;
  return new;
end $$;
revoke all on function _settings_no_demo_mileage() from public, anon, authenticated;
drop trigger if exists settings_no_demo_mileage on settings;
create trigger settings_no_demo_mileage before insert on settings
  for each row execute function _settings_no_demo_mileage();

-- The district's day, not the server's: a day that ends at midnight in Texas.
create or replace function _mileage_today() returns date
language sql stable security definer set search_path = public as $$
  select (now() at time zone _tz())::date
$$;

create or replace function my_mileage() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := current_person_id();
  rate numeric := _setting_num('travel_mileage_rate');
  acct_key text := _setting('travel_mileage_account') #>> '{}';
  commute jsonb := _setting('travel_mileage_counts_commute');
  acct records;
  month_report jsonb;
  days jsonb;
  missing text[] := '{}';
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff claim mileage. Sign in with your staff account.');
  end if;
  select * into acct from records where kind = 'account_code' and key = acct_key;
  if rate is null then missing := array_append(missing, 'its mileage rate'); end if;
  if acct.id is null then missing := array_append(missing, 'the account that pays tracked mileage'); end if;

  -- The days already sent from the phone in the last two months, so the phone knows which it has sent.
  select coalesce(jsonb_agg(jsonb_build_object('on', l.on_date, 'miles', l.quantity, 'amount', l.amount,
                                               'report', r.id, 'status', r.status) order by l.on_date desc), '[]')
    into days
    from expense_lines l join expense_reports r on r.id = l.report
   where r.traveler = me and l.tracked and l.on_date >= _mileage_today() - 62;

  -- This month's report, while it can still take days.
  select jsonb_build_object('id', r.id, 'status', r.status, 'month', r.mileage_month,
                            'days', count(l.line), 'miles', coalesce(sum(l.quantity), 0), 'amount', coalesce(sum(l.amount), 0),
                            'note', r.note)
    into month_report
    from expense_reports r left join expense_lines l on l.report = r.id
   where r.traveler = me and r.mileage_month is not null and r.status in ('Draft', 'Returned')
   group by r.id, r.status, r.mileage_month, r.note, r.created_at
   order by r.mileage_month desc, r.created_at desc
   limit 1;

  return jsonb_build_object(
    'allowed', true,
    'ready', cardinality(missing) = 0,
    'reason', case when cardinality(missing) > 0 then
      format('The district has not set %s yet. Finance sets it in Settings; until then the phone keeps your days and sends nothing.',
             array_to_string(missing, ' or '))
    end,
    'rate', rate,
    'account', case when acct.id is not null then acct.name end,
    'counts_commute', case when jsonb_typeof(commute) = 'boolean' then commute else 'false'::jsonb end,
    'commute_set', jsonb_typeof(commute) = 'boolean',
    'today', _mileage_today(),
    'open_report', month_report,
    'days', days);
end $$;

create or replace function log_tracked_mileage(p_on date, p_miles numeric, p_description text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := current_person_id();
  v_rate numeric;
  acct uuid;
  m date;
  r expense_reports;
  n int;
  amt numeric;
  miles numeric := round(p_miles, 1);
  replaced boolean := false;
  what text := left(trim(coalesce(p_description, '')), 200);
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return refuse('finance.travel.request', 'Only district staff claim mileage. Sign in with your staff account.', p_on::text);
  end if;
  if p_on is null or p_on > _mileage_today() then
    return jsonb_build_object('allowed', false, 'reason', 'That day has not happened yet. Approve a day once it is over.');
  end if;
  if miles is null or miles < 0.1 then
    return jsonb_build_object('allowed', false, 'reason', 'There are no miles to claim for that day. Decline the day, or check its trips on the phone.');
  end if;
  if miles > 1000 then
    return jsonb_build_object('allowed', false, 'reason', 'That is more than 1,000 miles in one day. Check the trips, and enter a long trip on an expense report for that travel.');
  end if;
  if what = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The claim needs a description. Say what the driving was for, for example campus visits.');
  end if;
  v_rate := _setting_num('travel_mileage_rate');
  if v_rate is null then
    return jsonb_build_object('allowed', false, 'reason', 'The district has not set its mileage rate. Finance sets it in Settings before it can be claimed.');
  end if;
  select id into acct from records where kind = 'account_code' and key = _setting('travel_mileage_account') #>> '{}';
  if acct is null then
    return jsonb_build_object('allowed', false, 'reason', 'The district has not chosen the account that pays tracked mileage. Finance sets it in Settings before it can be claimed.');
  end if;
  -- A day on a report that has gone for approval stays as it was sent.
  if exists (select 1 from expense_lines l join expense_reports x on x.id = l.report
              where x.traveler = me and l.tracked and l.on_date = p_on and x.status in ('Submitted', 'Approved')) then
    return jsonb_build_object('allowed', false, 'reason',
      format('Your miles for %s are on a report already sent for approval. Ask for it back to change them.', to_char(p_on, 'FMMon FMDD')));
  end if;

  m := date_trunc('month', p_on)::date;
  select * into r from expense_reports
   where traveler = me and mileage_month = m and status in ('Draft', 'Returned')
   order by created_at desc limit 1 for update;
  if not found then
    insert into expense_reports (traveler, account, mileage_month) values (me, acct, m) returning * into r;
  end if;

  amt := round(miles * v_rate, 2);
  update expense_lines set quantity = miles, rate = v_rate, amount = amt, description = what
   where report = r.id and tracked and on_date = p_on
  returning line into n;
  replaced := n is not null;
  if n is null then
    select coalesce(max(line), 0) + 1 into n from expense_lines where report = r.id;
    insert into expense_lines (report, line, kind, on_date, quantity, rate, amount, description, tracked)
      values (r.id, n, 'Mileage', p_on, miles, v_rate, amt, what, true);
  end if;
  perform write_audit('finance.travel.request', 'Allowed',
    format('%s line %s: %s miles on %s, tracked on the phone and approved by the traveler', r.id, n, miles, p_on));
  return jsonb_build_object('allowed', true, 'report', r.id, 'line', n, 'on', p_on, 'miles', miles, 'rate', v_rate,
                            'amount', amt, 'replaced', replaced,
                            'month_total', (select sum(amount) from expense_lines where report = r.id));
end $$;

revoke all on function _mileage_today() from public, anon, authenticated;
revoke all on function my_mileage() from public, anon;
revoke all on function log_tracked_mileage(date, numeric, text) from public, anon;
grant execute on function my_mileage() to authenticated;
grant execute on function log_tracked_mileage(date, numeric, text) to authenticated;

select _hand_functions_to_app();
