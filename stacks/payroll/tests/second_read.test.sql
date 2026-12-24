-- What a second reader found in payroll's money (0612). Each block is one fault, by its number in
-- docs/work-orders/2026-12-23-erp-second-read.md, and is rolled back. People and pay are made up.
-- fixture: shared (accounts INST, fund 199, and T1, fund 211)
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set ANN  '00000000-0000-0000-0000-0000000000e4'
\set BOB  '00000000-0000-0000-0000-0000000000e5'
\set HAL  '00000000-0000-0000-0000-0000000000e6'
\set RAY  '00000000-0000-0000-0000-0000000000e7'
\set W1   '00000000-0000-0000-0000-0000000000f1'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'ANN'), (:'BOB'), (:'HAL'), (:'RAY');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values
  (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'),
  (:'ANN', :'ANN', 'Ann Hart', 'Teacher', 1, 'E-1'), (:'BOB', :'BOB', 'Bob Cruz', 'Teacher', 1, 'E-2'), (:'HAL', :'HAL', 'Hal Reed', 'Aide', 1, 'E-3'), (:'RAY', :'RAY', 'Ray Stone', 'Driver', 1, 'E-4');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
update settings set value = 'true' where key = 'payroll_release_enabled';
select t_rec('account_code', 'INST') as inst, t_rec('account_code', 'T1') as t1 \gset

create or replace function pg_temp.who(p uuid) returns void language plpgsql as $$ begin perform set_config('request.jwt.claim.sub', p::text, false); end $$;
-- drafted by Pat, approved by Pam; released apart, so two runs can wait at once
create or replace function pg_temp.run(d date, k text default 'regular') returns text language plpgsql as $$
declare r text; x jsonb;
begin
  perform pg_temp.who('00000000-0000-0000-0000-0000000000e2'); x := draft_pay_run('MONTHLY', d, k); r := x ->> 'id';
  if r is null then return x ->> 'reason'; end if;
  perform submit_pay_run(r); perform pg_temp.who('00000000-0000-0000-0000-0000000000e1'); x := approve_pay_run(r);
  if not (x ->> 'allowed')::boolean then raise exception 'not approved: %', x; end if;
  return r;
end $$;
create or replace function pg_temp.rel(r text) returns jsonb language plpgsql as $$ begin perform pg_temp.who('00000000-0000-0000-0000-0000000000e1'); return release_pay_run(r); end $$;
create or replace function pg_temp.pay(d date, k text default 'regular') returns text language plpgsql as $$
declare r text := pg_temp.run(d, k); x jsonb := pg_temp.rel(r);
begin if not coalesce((x ->> 'allowed')::boolean, false) then raise exception 'not released: % %', r, x; end if; return r; end $$;
create or replace function pg_temp.void(p text) returns jsonb language plpgsql as $$ begin perform pg_temp.who('00000000-0000-0000-0000-0000000000e3'); return void_paycheck(p, 'Made out to the wrong name'); end $$;
create or replace function pg_temp.rate(p uuid, amt numeric, fc date, eff date, n int default 12, total numeric default null, sy text default '2026-2027') returns void language sql security definer as $$
  select _publish('people.pay_rate.approved', jsonb_build_object('person', p, 'employee_id', (select employee_id from people where id = p), 'pay_type', 'Salaried', 'check_amount', amt, 'checks', n, 'last_check', amt, 'daily_rate', 270,
    'first_check', fc, 'effective', eff, 'contract_amount', coalesce(total, amt * n), 'calendar', '10MO', 'school_year', sy, 'account', t_rec('account_code', 'INST')), null) $$;
create or replace function pg_temp.gross(r text, p uuid) returns numeric language sql as $$ select sum(amount) from pay_run_lines where run = r and person = p and kind = 'earning' $$;
create or replace function pg_temp.week(ts uuid, p uuid, wk date, hrs numeric, rt numeric) returns void language sql security definer as $$
  select _publish('people.timesheet.approved', jsonb_build_object('timesheet', ts, 'person', p, 'week_start', wk, 'week_end', wk + 6, 'lines', jsonb_build_array(jsonb_build_object('account', t_rec('account_code', 'INST'), 'regular_hours', hrs, 'regular_rate', rt,
    'overtime_hours', 0, 'overtime_rate', rt * 1.5, 'title', 'Regular work', 'code', 'REG', 'premium', false, 'beyond_salary', false))), null) $$;
-- accounts payable left for a run, from the books themselves
create or replace function pg_temp.ap(fnd text) returns numeric language sql security definer as $$
  select coalesce(sum(l.credit - l.debit), 0) from journal_lines l join journal_entries e on e.id = l.entry where e.status in ('Posted', 'Reversed') and l.account = control_account('ap', fnd) $$;

select _publish('people.calendar.saved', jsonb_build_object('code', '10MO', 'school_year', y || '-' || y + 1, 'contract_days', 100,
  'workdays', (select jsonb_agg(d::date) from generate_series(make_date(y, 9, 1), make_date(y, 9, 1) + 99, interval '1 day') d)), null) from (values (2026), (2027)) v(y);
select _publish('people.employee.hired', jsonb_build_object('person', p, 'employee_id', e, 'starts', '2026-08-01', 'pay_type', t, 'account', :'inst'), null)
  from (values (:'ANN'::uuid, 'E-1', 'Salaried'), (:'BOB', 'E-2', 'Salaried'), (:'HAL', 'E-3', 'Hourly')) v(p, e, t);
select pg_temp.rate(p, 5000, '2026-09-30', '2026-09-01') from unnest(array[:'ANN', :'BOB']::uuid[]) p;
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HAL', 'employee_id', 'E-3', 'pay_type', 'Hourly', 'hourly_rate', 20, 'first_check', '2026-09-30', 'effective', '2026-09-01', 'account', :'inst'), null);
set role authenticated;
select pg_temp.who(:'PAT');
select save_pay_group('MONTHLY', 'Monthly', 'monthly', 'Salaried');
select assign_pay_group(p, 'MONTHLY') from unnest(array[:'ANN', :'BOB', :'HAL']::uuid[]) p;
select set_trs_membership(p, true) from unnest(array[:'ANN', :'BOB', :'HAL']::uuid[]) p;
select pg_temp.pay('2026-09-30') as r1 \gset
reset role;

-- ===== 1. The same payday twice =====
begin;
set local role authenticated;
select pg_temp.run('2026-10-31') as a \gset
select pg_temp.run('2026-10-31') as b \gset
select t_ok(:'b' like :'a' || ' already pays%' and (select count(*) = 1 from pay_runs where pay_date = '2026-10-31'), '1a. A payday with a run approved is not drafted again');
select t_ok(t_allowed(pg_temp.rel(:'a')) and pg_temp.run('2026-10-31') like :'a' || ' already pays%released%', '1b. Nor one already released');
rollback;
begin;
set local role authenticated;
select pg_temp.run('2026-10-15') as a \gset
select pg_temp.run('2026-10-31') as b \gset
select t_ok(t_allowed(pg_temp.rel(:'a')) and not t_allowed(pg_temp.rel(:'b')), '1c. Two runs that both hold a person''s next check: only the first is released');
select t_ok((pg_temp.rel(:'b') ->> 'reason') like '%3 people%' or (pg_temp.rel(:'b') ->> 'reason') like '%2 people%', '1d. And it says how many people changed');
rollback;
begin;
set local role authenticated;
select pg_temp.who(:'PAT');
select add_pay_adjustment(:'ANN', 700, 'Stipend') ->> 'id' as adj \gset
select pg_temp.who(:'PAM');
select approve_pay_adjustments(array[:'adj']::uuid[]);
select pg_temp.run('2026-10-15', 'off_cycle') as a \gset
select pg_temp.run('2026-10-31') as b \gset
select t_ok(pg_temp.gross(:'a', :'ANN') = 700 and pg_temp.gross(:'a', :'BOB') is null, '1e. An off-cycle run pays what was approved and is waiting, and hands out nobody''s next regular check');
select t_ok(t_allowed(pg_temp.rel(:'a')) and not t_allowed(pg_temp.rel(:'b')), '1f. One adjustment is not paid by two runs');
select pg_temp.who(:'PAM');
select return_pay_run(:'b', 'The adjustment was paid');
select pg_temp.run('2026-10-31') as c \gset
select t_ok(:'c' = :'b' and pg_temp.gross(:'b', :'ANN') = 5000 and t_allowed(pg_temp.rel(:'b')), '1g. Sent back and built again, it pays the regular check alone');
rollback;
begin;
set local role authenticated;
select pg_temp.run('2026-10-31') as a \gset
select id as ck from paychecks where run = :'r1' and person = :'ANN' \gset
select t_ok(t_allowed(pg_temp.void(:'ck')) and not t_allowed(pg_temp.rel(:'a')), '1h. A check voided since a run was built makes that run out of date');
rollback;

begin;
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 40, 20);
set local role authenticated;
select pg_temp.run('2026-10-31') as a \gset
reset role;
select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W1', 'person', :'HAL'), null);
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 30, 20);
set local role authenticated;
select t_ok(not t_allowed(pg_temp.rel(:'a')), '1i. A week approved again with fewer hours is not paid at the old number');
rollback;

-- ===== 2. An hourly rate approved early =====
begin;
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HAL', 'employee_id', 'E-3', 'pay_type', 'Hourly', 'hourly_rate', 21, 'first_check', current_date + 200, 'effective', current_date + 180, 'account', :'inst'), null);
select t_ok((select hourly_rate = 20 from payroll_people where person = :'HAL') and (select count(*) = 1 from payroll_next_pay where person = :'HAL'), '2a. An hourly rate that starts later waits its turn');
select pg_temp.week(:'W1', :'HAL', current_date - 7, 40, 20);
set local role authenticated;
select pg_temp.who(:'PAT');
select draft_pay_run('MONTHLY', current_date + 20) ->> 'id' as a \gset
select t_ok(pg_temp.gross(:'a', :'HAL') = 800, '2b. And their approved hours are still paid');
rollback;
begin;
select _publish('people.employee.hired', jsonb_build_object('person', :'RAY', 'employee_id', 'E-4', 'starts', '2026-08-01', 'pay_type', 'Hourly', 'account', :'inst'), null);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'RAY', 'employee_id', 'E-4', 'pay_type', 'Hourly', 'hourly_rate', 18, 'first_check', current_date + 200, 'account', :'inst'), null);
select pg_temp.week(:'W1', :'RAY', current_date - 7, 10, 18);
set local role authenticated;
select pg_temp.who(:'PAT');
select assign_pay_group(:'RAY', 'MONTHLY');
select draft_pay_run('MONTHLY', current_date + 20) ->> 'id' as a \gset
select t_ok((select count(*) = 1 from pay_run_exceptions where run = :'a' and person = :'RAY' and kind = 'hours_waiting'), '2c. Hours a first check date would leave out are said, not passed over');
rollback;

-- ===== 3. A rate that was replaced =====
begin;
select pg_temp.rate(:'ANN', 5500, current_date + 90, current_date + 60);
select pg_temp.rate(:'ANN', 6000, current_date + 300, current_date + 280, 12, null, '2027-2028');
select pg_temp.rate(:'ANN', 5300, current_date + 60, current_date + 40);
select t_ok((select array_agg((pay ->> 'check_amount')::numeric order by first_check) = array[5300, 6000]::numeric[] from payroll_next_pay where person = :'ANN'), '3a. A newer rate for the same year takes the older one''s place; next year''s stays');
rollback;
begin;
select pg_temp.rate(:'ANN', 5500, current_date + 90, current_date + 60);
select pg_temp.rate(:'ANN', 5300, '2026-09-30', '2026-09-01');
select t_ok((select check_amount = 5300 from payroll_people where person = :'ANN') and not exists (select 1 from payroll_next_pay where person = :'ANN'), '3b. Also when the newer one is in effect at once');
rollback;

-- ===== 4. Back pay after a second change =====
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
select pg_temp.rate(:'ANN', 5100, '2026-09-30', '2026-09-01');
set local role authenticated;
select pg_temp.who(:'PAT');
select t_ok((add_back_pay(array[:'ANN']::uuid[]) ->> 'total')::numeric = 200, '4a. Two checks at 5,000 that should have been 5,100 are $200.00 short');
select pg_temp.who(:'PAM');
select approve_pay_adjustments(array_agg(id)) from pay_adjustments where person = :'ANN' and status = 'Pending';
select pg_temp.pay('2026-11-30') as r3 \gset
reset role;
select pg_temp.rate(:'ANN', 5200, '2026-09-30', '2026-09-01');
set local role authenticated;
select pg_temp.who(:'PAT');
select back_pay_owed() as o \gset
-- should have paid 15,600; paid 5,000 + 5,000 + 5,100 and 200 back pay
select t_ok((:'o'::jsonb ->> 'owed')::numeric = 300 and (:'o'::jsonb -> 'people' -> 0 ->> 'already')::numeric = 200, '4b. A corrected raise owes only the rest: $300.00, not $500.00');
select t_ok((add_back_pay(array[:'ANN']::uuid[]) ->> 'total')::numeric = 300 and (add_back_pay(array[:'ANN']::uuid[]) ->> 'added')::int = 0, '4c. Added once');
reset role;
update payroll_people set trace = (select max(id) from events) where person = :'ANN';   -- what a notice given or taken back does
set local role authenticated;
select pg_temp.who(:'PAT');
select t_ok((back_pay_owed() ->> 'owed')::numeric = 0 and (add_back_pay(array[:'ANN']::uuid[]) ->> 'added')::int = 0, '4d. Other news about the person does not make it owed again');
rollback;

-- ===== 5. Withheld money over the board's purchasing limit =====
begin;
update settings set value = '500' where key = 'board_threshold';
set local role authenticated;
select pg_temp.who(:'PAM');
select record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1') as w \gset
select t_ok(t_allowed(:'w'::jsonb) and (:'w'::jsonb ->> 'amount')::numeric > 500, '5a. What was withheld is recorded as sent, whatever the board''s limit on purchases');
select t_ok(t_allowed(undo_payroll_owed(:'w'::jsonb ->> 'id', 'Typed in twice')), '5b. And undone');
rollback;

-- ===== 6. A check voided after its withholding was sent =====
begin;
select pg_temp.ap('199') as before \gset
set local role authenticated;
select pg_temp.who(:'PAM');
select record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1') as w \gset
select id as ck from paychecks where run = :'r1' and person = :'ANN' \gset
select sum(amount) as mine from payroll_liabilities where paycheck = :'ck' and payee = 'TRS' \gset
select t_ok(t_allowed(pg_temp.void(:'ck')), '6a. The check is voided');
select pg_temp.who(:'PAM');
select t_ok((select (x ->> 'amount')::numeric = - :mine from jsonb_array_elements(payroll_owed() -> 'open') x where x ->> 'payee' = 'TRS'), '6b. What was already sent for it is a credit with that payee');
select t_ok(t_allowed(record_payroll_owed(array[:'r1'], 'Federal taxes', current_date, 'Electronic', 'FED-1')), '6c. Another payee''s amount can still be recorded');
select t_ok((record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-2') ->> 'reason') like '%already holds%', '6d. A credit alone is not a payment');
select pg_temp.who(:'PAT');
select reissue_paycheck(:'ck', '2026-10-05') ->> 'id' as re \gset
select submit_pay_run(:'re'); select pg_temp.who(:'PAM'); select approve_pay_run(:'re'); select t_ok(t_allowed(pg_temp.rel(:'re')), '6e. It is paid again');
select pg_temp.pay('2026-10-31') as r2 \gset
select sum(amount) as due from payroll_liabilities where run in (:'r1', :'re', :'r2') and payee = 'TRS' and status = 'Open' \gset
select record_payroll_owed(array[:'r1', :'re', :'r2'], 'TRS', current_date, 'Electronic', 'TRS-3') as w3 \gset
select t_ok(t_allowed(:'w3'::jsonb) and (:'w3'::jsonb ->> 'amount')::numeric = :due and :due = (select sum(amount) from payroll_liabilities where run = :'r2' and payee = 'TRS'), '6f. The credit comes off the next payment, so nothing is sent twice');
select record_payroll_owed(array[:'re', :'r2'], 'Federal taxes', current_date, 'Electronic', 'FED-2') as w4 \gset
reset role;
select t_ok(pg_temp.ap('199') = 0 and :before > 0, '6g. With all of it recorded, accounts payable is back to nothing');
set local role authenticated;
select pg_temp.who(:'PAM');
select t_ok((select bool_and((x ->> 'difference')::numeric = 0) from jsonb_array_elements(payroll_check_figures('2026-09-01', '2026-10-31') -> 'ties') x), '6h. And the figures tie');
rollback;
begin;
set local role authenticated;
select pg_temp.who(:'PAM');
select record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1') as w \gset
select id as ck from paychecks where run = :'r1' and person = :'ANN' \gset
select sum(amount) as rest from payroll_liabilities where run = :'r1' and paycheck <> :'ck' and payee = 'TRS' \gset
select pg_temp.void(:'ck');
select pg_temp.who(:'PAM');
select undo_payroll_owed(:'w'::jsonb ->> 'id', 'It never left the bank');
select t_ok((select sum(amount) = :rest from payroll_liabilities where run = :'r1' and payee = 'TRS' and status = 'Open'), '6i. A payment undone after a void owes only the checks still good');
select record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1');
select record_payroll_owed(array[:'r1'], 'Federal taxes', current_date, 'Electronic', 'FED-1');
reset role;
select t_ok(pg_temp.ap('199') = 0, '6j. And accounts payable still clears');
rollback;

-- ===== 7. The same payment recorded twice =====
begin;
set local role authenticated;
select pg_temp.who(:'PAM');
select record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1');
select t_ok(not t_allowed(record_payroll_owed(array[:'r1'], 'TRS', current_date, 'Electronic', 'TRS-1')) and (select count(*) = 1 from payroll_remittances), '7a. The second record of a payment is refused');
reset role;
select t_ok((select prosrc from pg_proc where proname = 'record_payroll_owed') ~ 'for update;[^;]*\n\s*select sum\(l\.amount\) into total', '7b. The runs are locked before the amount is read, so two people at once can''t both record it');
rollback;

-- ===== 8 to 10, 13. Pay earned and not yet paid =====
begin;
update payroll_people set splits = '[{"starts": "2026-09-01", "splits": [{"account": "INST", "percent": 40}, {"account": "T1", "percent": 60}]}]' where person = :'ANN';
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
select pg_temp.who(:'CORA');
select summer_pay_owed('2026-10-31') as s \gset
-- 61 of 100 days of 60,000 is 36,600 each; two checks paid 10,000
select t_ok((:'s'::jsonb ->> 'pay')::numeric = 53200 and (select sum((x ->> 'pay')::numeric) filter (where x ->> 'key' = 'T1') = 15960 from jsonb_array_elements(:'s'::jsonb -> 'accounts') x) and (:'s'::jsonb ->> 'people')::int = 2, '8a. A person charged 60% to a grant has 60% of what they are owed charged to it');
select draft_summer_pay('2026-10-31') as e \gset
select t_ok((:'e'::jsonb ->> 'balanced')::boolean and (select sum(debit) > 15960 from journal_lines where entry = :'e'::jsonb ->> 'id' and account = :'t1'), '8b. The entry charges the grant too, and balances');
-- 13. Someone else posts both, and then one is reversed
reset role;
update journal_entries set created_by = :'PAT' where id in (:'e'::jsonb ->> 'id', :'e'::jsonb ->> 'back');
update journal_entries set status = 'Posted', posted_at = now() where id in (:'e'::jsonb ->> 'id', :'e'::jsonb ->> 'back');
set local role authenticated;
select pg_temp.who(:'CORA');
select t_ok(t_allowed(reverse_journal_entry(:'e'::jsonb ->> 'id', 'Wrong day')), '13a. The entry is reversed');
select t_ok((select count(*) = 0 from (select l.account from journal_lines l join journal_entries j on j.id = l.entry where j.source in ('summer_pay:2026-10-31', 'summer_pay_back:2026-10-31') and j.status in ('Posted', 'Reversed') group by 1 having sum(l.debit - l.credit) <> 0) x)
        and (select status = 'Reversed' from journal_entries where id = :'e'::jsonb ->> 'back'), '13b. The entry that takes it back goes with it, so nothing is left in the books');
select t_ok(t_allowed(draft_summer_pay('2026-10-31')), '13c. And the day can be drafted again');
rollback;
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
select pg_temp.rate(:'ANN', 5100, '2026-09-30', '2026-09-01');
set local role authenticated;
select pg_temp.who(:'PAT'); select add_back_pay(array[:'ANN']::uuid[]);
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array_agg(id)) from pay_adjustments where person = :'ANN' and status = 'Pending';
select pg_temp.pay('2026-11-10', 'off_cycle') as r3 \gset
select summer_pay_owed('2026-11-10', 'ann') as s \gset
-- 71 of 100 days of 61,200 is 43,452; paid 10,000 and 200 back pay
select t_ok((:'s'::jsonb -> 'staff' -> 0 ->> 'paid')::numeric = 10200 and (:'s'::jsonb -> 'staff' -> 0 ->> 'owed')::numeric = 33252, '9. Back pay already paid is not owed again');
rollback;
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
select summer_pay_owed('2026-10-31') -> 'pay' as was \gset
reset role;
select pg_temp.rate(p, 6000, '2027-09-30', '2027-09-01', 12, 72000, '2027-2028') from unnest(array[:'ANN', :'BOB']::uuid[]) p;
select _payroll_set_pay(person, pay) from payroll_next_pay;   -- the first run of the new contract
delete from payroll_next_pay;
set local role authenticated;
select pg_temp.who(:'PAT');
select t_ok((select check_amount = 6000 from payroll_people where person = :'ANN') and summer_pay_owed('2026-10-31') -> 'pay' = :'was'::jsonb and (summer_pay_owed('2026-10-31') ->> 'people')::int = 2, '10a. Last year''s contract still counts for a day in it, after this year''s checks have begun');
rollback;

-- ===== 11. Only a contribution the district pays =====
begin;
insert into deduction_codes (code, name, side, reduces_federal, reduces_trs) values ('INS_ER', 'Insurance, district share', 'employer', false, false);
insert into person_deductions (person, code, amount, starts) values (:'HAL', 'INS_ER', 400, '2026-09-01');
set local role authenticated;
select pg_temp.run('2026-10-31') as a \gset
select t_ok(t_allowed(pg_temp.rel(:'a')), '11a. A month with no hours and a contribution the district pays does not stop the release');
reset role;
select t_ok((select sum(l.debit) = 400 + (select sum(amount) from pay_run_lines where run = :'a' and person <> :'HAL' and kind in ('earning', 'employer')) and sum(l.debit) = sum(l.credit) from journal_lines l where l.entry = (select entry from pay_runs where id = :'a')), '11b. And the contribution is in the books');
rollback;

-- ===== 12. A retiree's surcharge, voided and paid again =====
begin;
set local role authenticated;
select pg_temp.who(:'PAT');
select set_trs_membership(:'BOB', false);
select save_trs_people(jsonb_build_array(jsonb_build_object('person', :'BOB', 'retired_on', '2020-06-01', 'care_enrolled', true, 'over_limit', true)));
select pg_temp.pay('2026-10-31') as r2 \gset
select t_ok((select count(*) = 1 from pay_run_lines where run = :'r2' and code = 'TRS_CARE_SUR'), '12a. The surcharge is on the month''s check');
select id as ck from paychecks where run = :'r2' and person = :'BOB' \gset
select pg_temp.void(:'ck');
select pg_temp.who(:'PAT');
select reissue_paycheck(:'ck', '2026-10-31') ->> 'id' as re \gset
select t_ok((select count(*) = 1 from pay_run_lines where run = :'re' and code = 'TRS_CARE_SUR'), '12b. And on the one that takes its place');
rollback;

-- ===== 14. A check of an earlier contract, paid again =====
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
select pg_temp.rate(:'ANN', 5300, '2026-11-30', '2026-11-15', 10, null);
select _payroll_set_pay(person, pay) from payroll_next_pay;
delete from payroll_next_pay;
set local role authenticated;
select id as ck from paychecks where run = :'r2' and person = :'ANN' \gset
select pg_temp.void(:'ck');
select pg_temp.who(:'PAT');
select reissue_paycheck(:'ck', '2026-12-05') as re \gset
select t_ok((:'re'::jsonb ->> 'gross')::numeric = 5000, '14a. It pays the amount of the contract it belongs to');
select submit_pay_run(:'re'::jsonb ->> 'id'); select pg_temp.who(:'PAM'); select approve_pay_run(:'re'::jsonb ->> 'id');
select t_ok(t_allowed(pg_temp.rel(:'re'::jsonb ->> 'id')), '14b. It is released');
select pg_temp.who(:'PAT');
select draft_pay_run('MONTHLY', '2026-12-31') ->> 'id' as d \gset
select t_ok((select amount = 5300 and (inputs ->> 'check_no')::int = 1 from pay_run_lines where run = :'d' and person = :'ANN' and code = 'REG'), '14c. And uses up none of the new contract''s checks');
select t_ok((reissue_paycheck(:'ck') ->> 'reason') like 'It was already reissued%', '14d. Once');
rollback;
begin;
set local role authenticated;
select pg_temp.who(:'PAT');
select add_pay_adjustment(:'ANN', 700, 'Stipend') ->> 'id' as adj \gset
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array[:'adj']::uuid[]);
select pg_temp.pay('2026-10-15', 'off_cycle') as a \gset
select id as ck from paychecks where run = :'a' and person = :'ANN' \gset
select pg_temp.void(:'ck');
select pg_temp.who(:'PAT');
select t_ok((reissue_paycheck(:'ck', '2026-10-16') ->> 'gross')::numeric = 700, '14e. A stipend''s check paid again is the stipend, not the next regular check with it');
rollback;

-- ===== 15 and 16 =====
begin;
set local role authenticated;
select pg_temp.who(:'PAM');
select t_ok(not t_allowed(record_payroll_owed(array[:'r1'], 'TRS', '2016-10-04', 'Electronic', 'TRS-1')), '15. A payment dated years before the run is a slip of the keyboard');
select pg_temp.who(:'PAT');
select save_trs_people(jsonb_build_array(jsonb_build_object('person', :'BOB', 'position_code', '02', 'starts', '2026-08-01', 'retired_on', '2020-06-01', 'over_limit', true, 'full_time_hours', 40)));
select save_trs_people(jsonb_build_array(jsonb_build_object('person', :'BOB', 'position_code', '03')));
select t_ok((select position_code = '03' and starts = '2026-08-01' and retired_on = '2020-06-01' and over_limit and full_time_hours = 40 from trs_people where person = :'BOB'), '16a. Saving one TRS detail leaves the others');
select save_trs_people(jsonb_build_array(jsonb_build_object('person', :'BOB', 'retired_on', '')));
select t_ok((select retired_on is null and position_code = '03' from trs_people where person = :'BOB'), '16b. And one sent empty is cleared');
rollback;

-- ===== 17. A rate that changes during the year =====
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
-- 100 days at 600 a day. From November 10, day 71, 30 days are left at 700: 21,000 over 10 checks. The first 70 days earned 42,000 and 10,000 of it was paid.
select pg_temp.rate(:'ANN', 2100, '2026-11-30', '2026-11-10', 10, 21000);
select _payroll_set_pay(person, pay) from payroll_next_pay;
delete from payroll_next_pay;
set local role authenticated;
select pg_temp.who(:'PAT');
select back_pay_owed() as o \gset
select t_ok((:'o'::jsonb ->> 'owed')::numeric = 32000 and :'o'::jsonb -> 'people' -> 0 ->> 'words' like 'the pay before it earned%', '17a. What was earned before the change and never paid is on Back pay: $32,000.00');
select t_ok((summer_pay_owed('2026-12-09', 'ann') -> 'staff' -> 0 ->> 'owed')::numeric = 53000, '17b. And in what is earned and not yet paid: 42,000 and 21,000, less 10,000');
select add_back_pay(array[:'ANN']::uuid[]);
select t_ok((back_pay_owed() ->> 'owed')::numeric = 0, '17c. Added once');
rollback;

-- ===== 18. The last check, after back pay =====
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
select pg_temp.rate(:'ANN', 5100, '2026-09-30', '2026-09-01');
set local role authenticated;
select pg_temp.who(:'PAT'); select add_back_pay(array[:'ANN']::uuid[]);
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array_agg(id)) from pay_adjustments where person = :'ANN' and status = 'Pending';
reset role;
update payroll_people set ends = '2026-11-10', final_pay = '{"days": 71, "earned": 43452, "first_check": "2026-09-30", "pay_dates": ["2026-09-30", "2026-10-31"]}' where person = :'ANN';
set local role authenticated;
select pg_temp.run('2026-11-30') as f \gset
select t_ok(pg_temp.gross(:'f', :'ANN') = 43452 - 10000, '18a. The last check counts back pay as pay: the two together settle what was earned');
select t_ok(t_allowed(pg_temp.rel(:'f')), '18b. And it is released');
rollback;

-- ===== What the check of the fixed version found =====
-- 19. A payday voided whole and run again
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r1 \gset
select pg_temp.void(id) from paychecks where run = :'r1';
select pg_temp.pay('2026-10-31') as r2 \gset
select pg_temp.who(:'PAT');
select reissue_paycheck((select id from paychecks where run = :'r1' and person = :'ANN'), '2026-11-01') as x \gset
select t_ok(not t_allowed(:'x') and (select count(*) = 2 from paychecks where person = :'ANN' and status = 'Issued'), '19. A check whose payday was run again is not reissued as well');
rollback;

-- 20. One person a released payday left out
begin;
update payroll_people set pay_group = null where person = :'BOB';
set local role authenticated;
select pg_temp.pay('2026-10-31') as r1 \gset
reset role; update payroll_people set pay_group = 'MONTHLY' where person = :'BOB'; set local role authenticated;
select pg_temp.who(:'PAT');
select t_ok(draft_pay_run('MONTHLY', '2026-10-31') ->> 'reason' like '%draft the regular check for that one person%', '20a. The payday is not run twice, and the reason says what to do');
select draft_pay_run('MONTHLY', '2026-10-31', 'regular', :'BOB') ->> 'id' as r2 \gset
select t_ok(pg_temp.gross(:'r2', :'BOB') = 5000 and (select count(distinct person) = 1 from pay_run_lines where run = :'r2'), '20b. The one person left out gets their regular check');
select t_ok(not t_allowed(draft_pay_run('MONTHLY', '2026-10-31', 'regular', :'ANN')), '20c. Someone who was paid does not get another');
rollback;

-- 21. This year's raise waits while next year's rate is approved; a later correction keeps the months before it
begin;
select pg_temp.rate(:'ANN', 5500, current_date + 20, current_date + 10, 8);
select pg_temp.rate(:'ANN', 6000, current_date + 300, current_date + 290, 12, null, '2027-2028');
select t_ok((select count(*) = 2 from payroll_next_pay where person = :'ANN'), '21a. Next year''s rate leaves this year''s raise in its place');
select pg_temp.rate(:'ANN', 5600, current_date + 80, current_date + 70, 6);
select t_ok((select array_agg((pay ->> 'check_amount')::numeric order by first_check) from payroll_next_pay where person = :'ANN') = array[5500, 5600, 6000]::numeric[], '21b. A second raise later in the year does not take away the first');
select pg_temp.rate(:'ANN', 5450, current_date + 20, current_date + 10, 8);
select t_ok((select array_agg((pay ->> 'check_amount')::numeric order by first_check) from payroll_next_pay where person = :'ANN') = array[5450, 6000]::numeric[], '21c. A corrected one takes the place of what it replaces');
rollback;

-- 22. The last check of a contract that was replaced, voided
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
reset role;
select pg_temp.rate(:'ANN', 5500, '2026-11-30', '2026-11-16', 10);
set local role authenticated;
select pg_temp.who(:'PAT');
select (back_pay_owed() ->> 'owed')::numeric as before \gset
select pg_temp.void((select id from paychecks where run = :'r2' and person = :'ANN'));
select pg_temp.who(:'PAT');
select t_ok((back_pay_owed() ->> 'owed')::numeric = 0, '22a. A voided check waits to be reissued; it is not offered as back pay too');
select reissue_paycheck((select id from paychecks where run = :'r2' and person = :'ANN'), '2026-11-05') ->> 'id' as r3 \gset
select submit_pay_run(:'r3'); select pg_temp.who(:'PAM'); select approve_pay_run(:'r3'), release_pay_run(:'r3');
select pg_temp.who(:'PAT');
select t_ok((select sum(gross) = 10000 from paychecks where person = :'ANN' and status = 'Issued') and (back_pay_owed() ->> 'owed')::numeric = :before, '22b. Reissued, it is paid once, and what was owed before is owed again');
rollback;

-- 23. Hours worked before going on a salary
begin;
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 40, 20);
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'HAL', 'employee_id', 'E-3', 'pay_type', 'Salaried', 'check_amount', 3000, 'checks', 8, 'last_check', 3000, 'first_check', '2026-10-31', 'effective', '2026-10-12', 'contract_amount', 24000, 'calendar', '10MO', 'school_year', '2026-2027', 'account', :'inst'), null);
set local role authenticated;
select pg_temp.pay('2026-10-31') as r1 \gset
select t_ok(pg_temp.gross(:'r1', :'HAL') = 3800, '23. The first salaried check also pays the hours worked before it: $3,000 and $800');
rollback;

-- 24. What the old system paid, after a corrected rate and a raise
begin;
delete from payroll_past_pay;
insert into payroll_ytd_opening (employee_id, tax_year, code, amount) values ('E-1', 2026, 'CONTRACT_PAID', 10000), ('E-2', 2026, 'CONTRACT_PAID', 10000);
select pg_temp.rate(p, 5000, '2026-11-30', '2026-09-01', 10, 60000) from unnest(array[:'ANN', :'BOB']::uuid[]) p;
delete from payroll_past_pay;
set local role authenticated; select pg_temp.pay('2026-11-30') as r1 \gset
reset role;
select pg_temp.rate(:'ANN', 5000, '2026-11-30', '2026-09-01', 10, 60001);
select pg_temp.rate(p, 5500, '2026-12-15', '2026-12-01', 5) from unnest(array[:'ANN', :'BOB']::uuid[]) p;
select t_ok((select paid from _back_pay(:'ANN')) = 15000 and (select paid from _back_pay(:'BOB')) = 15000, '24. The old system''s $10,000 counts once for each, with a correction or without');
rollback;

-- 25. A week changed after it was paid, then the check voided
begin;
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 40, 20);
set local role authenticated; select pg_temp.pay('2026-10-31') as r1 \gset
reset role; select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W1', 'person', :'HAL'), null); select pg_temp.week(:'W1', :'HAL', '2026-10-05', 30, 20);
set local role authenticated;
select pg_temp.void((select id from paychecks where run = :'r1' and person = :'HAL'));
select pg_temp.who(:'PAT');
select reissue_paycheck((select id from paychecks where run = :'r1' and person = :'HAL'), '2026-11-02') as x \gset
select t_ok((:'x'::jsonb ->> 'gross')::numeric = 600, '25. The reissue pays the 30 hours HR last approved, not the 40 it paid first');
rollback;

-- 26. A payday moved by a day, and someone moved between two groups
begin;
insert into pay_groups (id, name, frequency) values ('OTHER', 'Other', 'monthly');
set local role authenticated;
select pg_temp.pay('2026-10-30') as r1 \gset
select pg_temp.run('2026-10-31') as r2 \gset
select t_ok(pg_temp.gross(:'r2', :'ANN') is null and exists (select 1 from pay_run_exceptions where run = :'r2' and person = :'ANN' and kind = 'paid_already'), '26a. A day later is not a second payday: the run leaves them out and says why');
select t_ok(pg_temp.rel(:'r2') ->> 'reason' like 'This run pays no one%', '26b. A run with no one in it is not released');
select pg_temp.who(:'PAT'); select assign_pay_group(:'ANN', 'OTHER');
select draft_pay_run('OTHER', '2026-10-31') ->> 'id' as r3 \gset
select t_ok(pg_temp.gross(:'r3', :'ANN') is null, '26c. Nor is a move to another group');
select draft_pay_run('OTHER', '2026-10-31', 'regular', :'ANN') ->> 'id' as r4 \gset
select t_ok(pg_temp.gross(:'r4', :'ANN') = 5000, '26d. When both really are owed, it is drafted for that one person');
rollback;

-- 27. An off-cycle stipend and a day docked
begin;
insert into pay_docks (source, person, kind, amount, status, trace) select 'abs-27', :'ANN', 'absence', 270, 'Open', max(id) from events;
set local role authenticated;
select pg_temp.who(:'PAT'); select add_pay_adjustment(:'ANN', 100, 'Stipend') ->> 'id' as j \gset
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array[:'j']::uuid[]);
select pg_temp.run('2026-10-10', 'off_cycle') as r1 \gset
select t_ok(pg_temp.gross(:'r1', :'ANN') = 100, '27a. The stipend is paid whole');
select pg_temp.rel(:'r1');
select pg_temp.run('2026-10-31') as r2 \gset
select t_ok(pg_temp.gross(:'r2', :'ANN') = 4730, '27b. The dock comes out of the next regular check');
rollback;

-- 28. An early check reissued after the contract's last one
begin;
select _publish('people.pay_rate.approved', jsonb_build_object('person', :'ANN', 'employee_id', 'E-1', 'pay_type', 'Salaried', 'check_amount', 5000, 'checks', 2, 'last_check', 4000, 'first_check', '2026-09-30', 'effective', '2026-09-01', 'contract_amount', 9000, 'calendar', '10MO', 'school_year', '2026-2027', 'account', :'inst'), null);
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
select pg_temp.void((select id from paychecks where pay_date = '2026-09-30' and person = :'ANN'));
select pg_temp.who(:'PAT');
select reissue_paycheck((select id from paychecks where pay_date = '2026-09-30' and person = :'ANN'), '2026-11-05') as x \gset
select t_ok((:'x'::jsonb ->> 'gross')::numeric = 5000, '28. It pays its own $5,000, not the last check''s $4,000 again');
rollback;

-- 29. A last check in an off-cycle run takes what was docked
begin;
insert into pay_docks (source, person, kind, amount, status, trace) select 'abs-29', :'ANN', 'absence', 270, 'Open', max(id) from events;
update payroll_people set ends = '2026-10-09', final_pay = '{"days": 29, "earned": 7830, "first_check": "2026-09-30", "pay_dates": ["2026-09-30"]}' where person = :'ANN';
set local role authenticated;
select pg_temp.run('2026-10-15', 'off_cycle') as r1 \gset
select t_ok(pg_temp.gross(:'r1', :'ANN') = 2560, '29. $7,830 earned, $5,000 paid and $270 docked leave $2,560');
rollback;

-- 30. A reissued check is that payday's check
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r2 \gset
select pg_temp.void(id) from paychecks where run = :'r2';
select pg_temp.who(:'PAT');
select reissue_paycheck((select id from paychecks where run = :'r2' and person = :'ANN'), '2026-11-02') ->> 'id' as r3 \gset
select submit_pay_run(:'r3'); select pg_temp.who(:'PAM'); select approve_pay_run(:'r3'), release_pay_run(:'r3');
select pg_temp.who(:'PAT');
select t_ok(not t_allowed(draft_pay_run('MONTHLY', '2026-10-31', 'regular', :'ANN')), '30a. She holds October''s check, reissued on November 2, so it is not drafted for her again');
select pg_temp.run('2026-10-31') as r4 \gset
select t_ok(pg_temp.gross(:'r4', :'ANN') is null and pg_temp.gross(:'r4', :'BOB') = 5000, '30b. The payday run again pays Bob, whose check was voided, and leaves her out');
select t_ok(pg_temp.gross(pg_temp.run('2026-11-30'), :'ANN') = 5000, '30c. November is paid as always');
rollback;
begin;
set local role authenticated;
select pg_temp.pay('2026-10-30') as r2 \gset
select pg_temp.void(id) from paychecks where run = :'r2';
select pg_temp.pay('2026-10-31') as r3 \gset
select pg_temp.who(:'PAT');
select t_ok(not t_allowed(reissue_paycheck((select id from paychecks where run = :'r2' and person = :'ANN'), '2026-11-02')), '30d. Nor is the voided check reissued when the payday was run again a day later');
reset role;
select pg_temp.rate(:'ANN', 5500, '2026-11-30', '2026-11-16', 10);
select t_ok((select sum(should - paid - already) > 0 from _back_pay(:'ANN')), '30e. And what the replaced contract still owes is shown');
rollback;

-- 31. A week whose change was already settled by an adjustment
begin;
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 40, 20);
set local role authenticated; select pg_temp.pay('2026-10-31') as r1 \gset
reset role; select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W1', 'person', :'HAL'), null); select pg_temp.week(:'W1', :'HAL', '2026-10-05', 45, 20);
set local role authenticated;
select pg_temp.who(:'PAT'); select add_pay_adjustment(:'HAL', 100, 'Five hours more') ->> 'id' as j \gset
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array[:'j']::uuid[]);
select pg_temp.pay('2026-11-05', 'off_cycle') as r2 \gset
select pg_temp.void((select id from paychecks where run = :'r1' and person = :'HAL'));
select pg_temp.who(:'PAT');
select t_ok((reissue_paycheck((select id from paychecks where run = :'r1' and person = :'HAL'), '2026-11-06') ->> 'gross')::numeric = 800, '31. The reissue pays the 40 hours; the other five were paid by the adjustment');
rollback;

-- 32. Going from a salary to hourly, approved early, with hours waiting
begin;
select pg_temp.week(:'W1', :'ANN', '2026-10-05', 10, 25);
update pay_hours set beyond_salary = true where timesheet = :'W1';
insert into payroll_next_pay (person, first_check, event, pay) select :'ANN', '2026-10-31', max(id), jsonb_build_object('employee_id', 'E-1', 'pay_type', 'Hourly', 'hourly_rate', 25, 'first_check', '2026-10-31', 'pay_from', '2026-10-12', 'account', :'inst') from events;
select pg_temp.week('00000000-0000-0000-0000-0000000000f2', :'ANN', '2026-10-12', 40, 25);
set local role authenticated;
select pg_temp.run('2026-10-31') as r1 \gset
select t_ok(pg_temp.gross(:'r1', :'ANN') = 1250 and t_allowed(pg_temp.rel(:'r1')), '32. The run is built and released, and does not say that something changed');
rollback;

-- 33. Approved hours a salary covers are never left out quietly
begin;
select pg_temp.week(:'W1', :'ANN', '2026-10-05', 40, 20);
set local role authenticated;
select pg_temp.run('2026-10-31') as r1 \gset
select t_ok(pg_temp.gross(:'r1', :'ANN') = 5000 and exists (select 1 from pay_run_exceptions where run = :'r1' and person = :'ANN' and kind = 'hours_left_out' and not blocking), '33. The run says that week''s hours are not in it');
rollback;

-- 34. Two paydays close together, and checks drafted for one person beside them
begin;
set local role authenticated;
select pg_temp.pay('2026-12-10') as r1 \gset
select pg_temp.run('2026-12-18') as r2 \gset
select t_ok(pg_temp.gross(:'r2', :'ANN') = 5000 and exists (select 1 from pay_run_exceptions where run = :'r2' and person is null and kind = 'close_payday' and message like :'r1' || ' paid this group on Dec 10, 8 days away%'), '34a. An early payday before a holiday is paid, and the run says how near the last one was');
rollback;
begin;
insert into pay_groups (id, name, frequency) values ('BIW', 'Every two weeks', 'biweekly');
update payroll_people set pay_group = 'BIW', checks = 26, pay_schedule = null where person = :'ANN';
set local role authenticated; select pg_temp.who(:'PAT');
select draft_pay_run('BIW', '2026-10-30') ->> 'id' as r1 \gset
select submit_pay_run(:'r1'); select pg_temp.who(:'PAM'); select approve_pay_run(:'r1'), release_pay_run(:'r1');
select pg_temp.who(:'PAT');
select draft_pay_run('BIW', '2026-11-02') ->> 'id' as r2 \gset
select t_ok((select status = 'Released' from pay_runs where id = :'r1') and pg_temp.gross(:'r2', :'ANN') is null, '34b. For a group paid every two weeks, Friday and the Monday after are one payday');
rollback;
begin;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r1 \gset
select pg_temp.void((select id from paychecks where run = :'r1' and person = :'ANN'));
select pg_temp.who(:'PAT');
select draft_pay_run('MONTHLY', '2026-11-02', 'regular', :'ANN') ->> 'id' as r2 \gset
select submit_pay_run(:'r2'); select pg_temp.who(:'PAM'); select approve_pay_run(:'r2'), release_pay_run(:'r2');
select pg_temp.who(:'PAT');
select t_ok(not t_allowed(reissue_paycheck((select id from paychecks where run = :'r1' and person = :'ANN'), '2026-11-04')), '34c. A voided check is not reissued beside the one drafted for her two days later');
select pg_temp.run('2026-11-15') as r3 \gset
select t_ok(exists (select 1 from pay_run_exceptions where run = :'r3' and person = :'ANN' and kind = 'close_payday'), '34d. And a payday near a check of her own says so');
rollback;

-- 35. A paid week changed, its adjustment on its way, and the check voided
begin;
select pg_temp.week(:'W1', :'HAL', '2026-10-05', 40, 20);
set local role authenticated; select pg_temp.pay('2026-10-31') as r1 \gset
reset role; select _publish('people.timesheet.reopened', jsonb_build_object('timesheet', :'W1', 'person', :'HAL'), null); select pg_temp.week(:'W1', :'HAL', '2026-10-05', 45, 20);
set local role authenticated;
select pg_temp.who(:'PAT'); select add_pay_adjustment(:'HAL', 100, 'Five hours more') ->> 'id' as j \gset
select pg_temp.who(:'PAM'); select approve_pay_adjustments(array[:'j']::uuid[]);
select pg_temp.void((select id from paychecks where run = :'r1' and person = :'HAL'));
select pg_temp.who(:'PAT');
select reissue_paycheck((select id from paychecks where run = :'r1' and person = :'HAL'), '2026-11-06') as x \gset
select t_ok((:'x'::jsonb ->> 'gross')::numeric = 900 and exists (select 1 from pay_run_exceptions where run = :'x'::jsonb ->> 'id' and kind = 'changed_after_paid'), '35. The reissue pays 40 hours and the adjustment, $900, and says the week was changed');
rollback;

-- 36. Days docked that take more than one account's share of the pay
begin;
select _publish('people.pay_split.saved', jsonb_build_object('person', :'ANN', 'starts', '2026-09-01', 'splits', '[{"account":"INST","percent":30},{"account":"T1","percent":70}]'::jsonb), null);
insert into pay_docks (source, person, kind, amount, status, trace) select 'abs-36', :'ANN', 'absence', 2160, 'Open', max(id) from events;
set local role authenticated;
select pg_temp.pay('2026-10-31') as r1 \gset
reset role;
select entry as je from pay_runs where id = :'r1' \gset
select t_ok(:'je' <> '' and (select sum(debit) = sum(credit) and min(debit) >= 0 and min(credit) >= 0 from journal_lines where entry = :'je')
            and not exists (select 1 from (select sum(debit - credit) d from journal_lines where entry = :'je' group by fund) f where d <> 0), '36a. The run posts, and balances in each fund');
set local role authenticated;
select t_ok(t_allowed(pg_temp.void((select id from paychecks where run = :'r1' and person = :'ANN'))), '36b. Her check is voided');
reset role;
select t_ok(not exists (select 1 from event_inbox where status = 'Failed') and (select sum(l.debit) = sum(l.credit) from journal_lines l), '36c. and that posts too');
rollback;

select t_ok((select count(*) = 0 from pg_policies p where p.tablename = 'payroll_past_pay' and p.policyname = 'superintendent_reads') is false, 'The superintendent reads the pay that was replaced');
