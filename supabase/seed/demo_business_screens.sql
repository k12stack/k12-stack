-- Demo district: records for the Business and Finance screens on the phone (0297). Synthetic only; never run in a real
-- district. Run after demo.sql. The demo had nothing to show on Procurements, Cards and travel, Activity funds, Grants,
-- Capital assets, Leases and Debt, so this adds a few made-up records, each marked (demo):
--   * a procurement for custodial supplies, open, with two responses;
--   * the AP Clerk's expense report for last month's bank runs, sent in and waiting on their supervisor, the AP Manager
--     (who approves it in Waiting on you with Face ID), and the Purchasing Manager's request to travel to a conference;
--   * a library sub-account at Riverbend Elementary with two receipts, a cash count waiting for its second counter and a
--     purchase waiting for approval;
--   * a Title I award for this fiscal year with its budget by object and one drawdown;
--   * two capital assets (the chiller on the register, the generator proposed from an order);
--   * a copier lease and a software subscription;
--   * a bond series with its debt service schedule, the first payment made.
-- Dates count from the district's own day. Safe to run again: it does nothing once the procurement is there.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  today date;
  fy int;
  clerk uuid := 'd0000000-0000-0000-0000-00000000000a';    -- Demo AP Clerk
  apmgr uuid := 'd0000000-0000-0000-0000-000000000004';    -- Demo AP Manager
  chief uuid := 'd0000000-0000-0000-0000-000000000002';    -- Demo Finance Chief
  buyer uuid := 'd0000000-0000-0000-0000-00000000000b';    -- Demo Buyer
  purmgr uuid := 'd0000000-0000-0000-0000-000000000005';   -- Demo Purchasing Manager
  maint uuid := 'd0000000-0000-0000-0000-000000000006';    -- Demo Maintenance Director
  teacher uuid := 'd0000000-0000-0000-0000-000000000012';  -- Demo Teacher, Grade 3 (Riverbend)
  rbe uuid; travel uuid; gifts uuid; instr uuid; util uuid; sup uuid; cleanco uuid; lonestar uuid; power uuid;
  chiller uuid; generator uuid; month1 date;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from solicitations where org_id = t and id = 'SOL-DEMO-1') then
    perform set_config('k12.org', '', true);
    return;
  end if;
  today := (now() at time zone _tz())::date;
  fy := case when extract(month from today) >= 7 then extract(year from today)::int + 1 else extract(year from today)::int end;
  month1 := (date_trunc('month', today) - interval '1 month')::date;
  select id into rbe from records where org_id = t and kind = 'location' and key = 'RBE';
  select id into travel from records where org_id = t and kind = 'account_code' and key = 'TRAVEL';
  select id into gifts from records where org_id = t and kind = 'account_code' and key = 'GIFTS';
  select id into instr from records where org_id = t and kind = 'account_code' and key = 'INSTR';
  select id into util from records where org_id = t and kind = 'account_code' and key = 'UTIL';
  select id into sup from records where org_id = t and kind = 'account_code' and key = 'SUP';
  select id into cleanco from records where org_id = t and kind = 'vendor' and key = 'V-CLEANCO';
  select id into lonestar from records where org_id = t and kind = 'vendor' and key = 'V-LONESTAR';
  select id into power from records where org_id = t and kind = 'vendor' and key = 'V-POWER';
  select id into chiller from records where org_id = t and kind = 'asset' and key = 'CH-1';
  select id into generator from records where org_id = t and kind = 'asset' and key = 'GEN-1';
  if rbe is null or travel is null or cleanco is null or lonestar is null or chiller is null or generator is null then
    perform set_config('k12.org', '', true);
    return;
  end if;

  -- Procurements: open, two responses in
  insert into solicitations (org_id, id, title, method, estimate, federal, status, first_notice_on, second_notice_on, due_at, created_by, created_at, note)
  values (t, 'SOL-DEMO-1', 'Custodial supplies for every campus, one year (demo)', 'Competitive sealed proposals', 140000, false, 'Open',
          today - 20, today - 13, ((today + 9)::timestamp + time '14:00') at time zone _tz(), buyer, now() - interval '21 days',
          'Made up for the demo.');
  insert into solicitation_responses (org_id, solicitation, vendor, amount, received_at, note, entered_by) values
    (t, 'SOL-DEMO-1', cleanco, 131480, now() - interval '3 days', 'Made up for the demo.', buyer),
    (t, 'SOL-DEMO-1', lonestar, 138900, now() - interval '2 days', 'Made up for the demo.', buyer);

  -- Cards and travel: an expense report waiting on the AP Manager; a conference trip waiting on its approver
  -- An expense report rather than a monthly mileage report: a sandbox moves every date to its own day, and a mileage
  -- report's month must stay the first of a month.
  insert into expense_reports (org_id, id, traveler, account, status, submitted_at, created_at, note)
  values (t, 'ER-DEMO-1', clerk, travel, 'Submitted', now() - interval '2 days', now() - interval '3 days',
          'Bank deposit runs and campus pickups (demo).');
  insert into expense_lines (org_id, report, line, kind, on_date, quantity, rate, amount, description, tracked) values
    (t, 'ER-DEMO-1', 1, 'Mileage', month1 + 3, 18.4, 0.75, 13.80, 'Central office to the bank and back (demo)', true),
    (t, 'ER-DEMO-1', 2, 'Mileage', month1 + 10, 26.0, 0.75, 19.50, 'Picked up deposits at three campuses (demo)', true),
    (t, 'ER-DEMO-1', 3, 'Mileage', month1 + 17, 18.4, 0.75, 13.80, 'Central office to the bank and back (demo)', true);
  insert into travel_requests (org_id, id, traveler, purpose, destination, starts, ends, estimate, account, status, created_at, note)
  values (t, 'TR-DEMO-1', purmgr, 'State purchasing conference (demo)', 'Austin, Texas (demo)', today + 40, today + 42, 1240, travel, 'Requested',
          now() - interval '1 day', 'Registration, two nights and mileage (demo).');

  -- Activity funds: a campus library sub-account
  insert into activity_accounts (org_id, id, campus, name, sponsor, gl_account, active, created_by)
  values (t, 'ACT-RBE-LIB', rbe, 'Riverbend library fund (demo)', teacher, gifts, true, chief);
  insert into activity_receipts (org_id, account, received_on, amount, description, method, recorded_by) values
    (t, 'ACT-RBE-LIB', today - 30, 640, 'Book fair (demo)', 'Cash', clerk),
    (t, 'ACT-RBE-LIB', today - 12, 150, 'Family donation (demo)', 'Check', clerk);
  insert into activity_cash_counts (org_id, account, collected_for, first_count, counted_by, counted_at)
  values (t, 'ACT-RBE-LIB', 'Read-a-thon pledges (demo)', 212.50, teacher, now() - interval '1 day');
  insert into activity_disbursements (org_id, account, vendor, amount, purpose, status, requested_by, requested_at)
  values (t, 'ACT-RBE-LIB', lonestar, 185, 'Reading corner cushions (demo)', 'Requested', teacher, now() - interval '2 days');

  -- Grants: Title I for this fiscal year
  insert into grants (org_id, id, name, fund, funding_source, agency, listing_number, award_number, award_date, period_start, period_end,
                      award_amount, indirect_rate, status, saved_by)
  values (t, 'TITLE-I-DEMO', 'Title I, Part A (demo)', '211', 'Federal through the state', 'Texas Education Agency (demo)', '84.010A',
          'DEMO-' || fy || '-TITLE-I', make_date(fy - 1, 7, 1), make_date(fy - 1, 7, 1), make_date(fy, 9, 30), 450000, 0.0325, 'Active', chief);
  insert into grant_budget_lines (org_id, grant_id, object, amount) values
    (t, 'TITLE-I-DEMO', '6100', 300000), (t, 'TITLE-I-DEMO', '6300', 100000), (t, 'TITLE-I-DEMO', '6400', 50000);
  insert into grant_draws (org_id, grant_id, through, amount, requested_by, requested_at)
  values (t, 'TITLE-I-DEMO', month1 - 1, 62500, chief, now() - interval '20 days');

  -- Capital assets: the chiller on the register, the generator proposed from a received order
  insert into capital_assets (org_id, asset, tag, cost, gl_account, custodian, acquired_on, status, confirmed_by, confirmed_at, note)
  values (t, chiller, 'FA-DEMO-0001', 185000, sup, maint, make_date(fy - 4, 8, 12), 'Active', chief, now() - interval '3 years', 'Made up for the demo.');
  insert into capital_assets (org_id, asset, tag, cost, gl_account, custodian, acquired_on, status, note)
  values (t, generator, 'FA-DEMO-0002', 92000, sup, maint, today - 9, 'Proposed', 'Made up for the demo.');

  -- Leases and subscriptions
  insert into leases (org_id, id, kind, what, vendor, account, starts, ends, payment, frequency, saved_by) values
    (t, 'LEASE-DEMO-1', 'Lease', 'Copiers, every campus (demo)', lonestar, instr, make_date(fy - 2, 7, 1), make_date(fy + 1, 6, 30), 2150, 'Monthly', chief),
    (t, 'SUB-DEMO-1', 'Subscription', 'Energy dashboard software (demo)', power, util, make_date(fy - 1, 7, 1), today + 60, 4800, 'Annually', chief);

  -- Debt: a bond series with its schedule
  insert into debt_issues (org_id, id, description, par, sale_date, fund, saved_by)
  values (t, 'BOND-DEMO-2023', '2023 school building bonds (demo)', 12000000, make_date(fy - 4, 8, 15), '511', chief);
  insert into debt_schedule (org_id, issue, due_on, principal, interest, paid_on, paid_by) values
    (t, 'BOND-DEMO-2023', today - 310, 0, 240000, today - 311, chief),
    (t, 'BOND-DEMO-2023', today - 128, 400000, 240000, today - 129, chief),
    (t, 'BOND-DEMO-2023', today + 55, 0, 232000, null, null),
    (t, 'BOND-DEMO-2023', today + 237, 420000, 232000, null, null);

  perform set_config('k12.org', '', true);
end $seed$;
