-- What payroll withheld for others becomes a bill in Accounts Payable (0862). Run: core/tests/run.sh stacks/payroll/tests/owed_to_payables.test.sql
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TESS '00000000-0000-0000-0000-000000000013'
\set CORA '00000000-0000-0000-0000-000000000003'
\set PAM  '00000000-0000-0000-0000-0000000000e1'
\set PAT  '00000000-0000-0000-0000-0000000000e2'
\set PAD  '00000000-0000-0000-0000-0000000000e3'
\set E1   '00000000-0000-0000-0000-0000000000e4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update organizations set kind = 'demo' where id = current_org();
insert into auth.users (id) values (:'PAM'), (:'PAT'), (:'PAD'), (:'E1');
insert into people (id, auth_user_id, full_name, title, level, employee_id) values (:'PAM', :'PAM', 'Pam Lee', 'Payroll Manager', 2, 'P-1'), (:'PAT', :'PAT', 'Pat Moss', 'Payroll Specialist', 2, 'P-2'), (:'PAD', :'PAD', 'Pia Dunn', 'Director of Payroll', 3, 'P-3'), (:'E1', :'E1', 'Eva Salas', 'Teacher', 1, 'E-1');
insert into org_units (id, name, kind, reports_to) values ('payroll', 'Payroll', 'department', 'cfo') on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PAM', 'payroll', 'Manager'), (:'PAT', 'payroll', 'Specialist'), (:'PAD', 'payroll', 'Director');
update authority_rules set department = 'payroll' where action like 'payroll.%';
insert into org_stacks (org_id, stack_id) values (current_org(), 'payroll'), (current_org(), 'finance') on conflict do nothing;
update earning_codes set federal_taxable = true, trs_creditable = true;
update settings set value = '"not_participating"' where key = 'payroll_social_security';
insert into pay_groups (id, name, frequency) values ('BI', 'Every two weeks', 'biweekly');
insert into payroll_people (person, employee_id, pay_group, pay_type, check_amount, checks, first_check, account, trs_eligible) values (:'E1', 'E-1', 'BI', 'Salaried', 2400, 26, current_date - 7, t_rec('account_code', 'INST'), false);
create function pg_temp.me(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
create function pg_temp.why(p jsonb) returns text language sql as $$ select p ->> 'reason' $$;
create function pg_temp.ap(p_obj text) returns numeric language sql security definer set search_path = public as $$
  select coalesce(sum(j.credit - j.debit), 0) from journal_lines j join journal_entries e on e.id = j.entry join records r on r.id = j.account where e.status in ('Posted', 'Reversed') and r.data -> 'fasrg' ->> 'object' = control_object(p_obj) $$;
select _order_due('SUPPORT', current_date) as sdue \gset
select pg_temp.ap('ap') as ap0, (select count(*) from ledger) as led0 \gset

set role authenticated;
select pg_temp.me(:'PAT');
select t_ok(t_allowed(save_withholding_order(jsonb_build_object('person', :'E1', 'kind', 'support', 'amount', 300, 'payee', 'State disbursement unit', 'case_no', 'CV-1', 'starts', current_date - 30))), 'An order');
select draft_pay_run('BI', current_date) ->> 'id' as r1 \gset
select submit_pay_run(:'r1'); select pg_temp.me(:'PAM'); select approve_pay_run(:'r1'); select pg_temp.me(:'PAD'); select t_ok(t_allowed(release_pay_run(:'r1')), 'and a released run');
select x as row_ from jsonb_array_elements(payroll_owed() -> 'open') x where x ->> 'payee' = 'State disbursement unit' \gset
select t_ok((:'row_'::jsonb ->> 'amount')::numeric = 300 and (:'row_'::jsonb ->> 'due')::date = :'sdue' and :'row_'::jsonb #>> '{orders,0,case_no}' = 'CV-1' and :'row_'::jsonb #>> '{orders,0,person}' = 'Eva Salas', 'What is owed is listed by payee with its due day, and what to send with it');
select pg_temp.me(:'PAT');
select t_ok((select x -> 'orders' from jsonb_array_elements(payroll_owed() -> 'open') x where x ->> 'payee' = 'State disbursement unit') = 'null', 'A specialist sees the amount, not whose it is');
select t_ok(not t_allowed(send_owed_to_payables(array[:'r1'], 'State disbursement unit', 'V-COASTAL')), 'and can''t send it on');

select pg_temp.me(:'PAM');
select t_ok((send_owed_to_payables(array[:'r1'], 'State disbursement unit') ->> 'ask') = 'vendor', 'A payee that is no vendor is asked about');
select send_owed_to_payables(array[:'r1'], 'State disbursement unit', 'V-COASTAL') as s \gset
select t_ok(t_allowed(:'s'::jsonb) and jsonb_array_length(:'s'::jsonb -> 'bills') = 1, 'Sent as one bill');
select t_ok(not t_allowed(send_owed_to_payables(array[:'r1'], 'State disbursement unit', 'V-COASTAL')) and not t_allowed(record_payroll_owed(array[:'r1'], 'State disbursement unit', current_date, 'Check', '1001')), 'It can''t be sent, or recorded, a second time');
select :'s'::jsonb #>> '{bills,0}' as bill, :'s'::jsonb ->> 'id' as wh \gset
reset role;
select t_ok((select status = 'Ready for approval' and pay_amount = 300 and note like 'Withheld from pay for State disbursement unit%Due%' and _is_payable_account(account) from invoices where id = :'bill'), 'It waits in Accounts Payable for approval, with its due day. Nothing is paid by itself');
select t_ok((select status from payroll_liabilities where run = :'r1' and code = 'SUPPORT') = 'Sent', 'and Payroll shows it as sent, not paid');
set role authenticated;

-- taken back, then sent again
select t_ok(t_allowed(undo_payroll_owed(:'wh', 'Wrong vendor chosen')), 'Payroll takes it back');
reset role;
select t_ok((select status = 'On hold' and note like 'Payroll took this back%' from invoices where id = :'bill') and (select status from payroll_liabilities where run = :'r1' and code = 'SUPPORT') = 'Open', 'The bill is held and the amount is owed again');
set role authenticated;
select pg_temp.me(:'TESS');
select t_ok(pg_temp.why(release_invoice_hold(:'bill')) like 'Payroll took this bill back%', 'and no one can put that bill back in line');
select pg_temp.me(:'PAM');
select send_owed_to_payables(array[:'r1'], 'State disbursement unit', 'V-COASTAL') as s \gset
select :'s'::jsonb #>> '{bills,0}' as bill, :'s'::jsonb ->> 'id' as wh \gset

-- approved and paid like any bill
select pg_temp.me(:'TESS');
select t_ok(t_allowed(approve_invoice(:'bill')), 'Accounts Payable approves it');
select pg_temp.me(:'PAM');
select t_ok(pg_temp.why(undo_payroll_owed(:'wh', 'Changed my mind')) like 'Accounts Payable has approved%', 'and now Payroll asks them first');
reset role;
insert into payment_runs (id, run_date, status, total, created_by) values ('RUN-WH', current_date, 'Draft', 300, null);
update invoices set run = 'RUN-WH', status = 'In payment run' where id = :'bill';
update authority_rules set role_min = 'Clerk', level_min = null where action = 'finance.payment.release';
set role authenticated;
select pg_temp.me(:'CORA');
select release_payment_run('RUN-WH') as rel \gset
reset role;
select t_ok((select status from payroll_liabilities where run = :'r1' and code = 'SUPPORT') = 'Paid' and (select status = 'Paid' and reference like '%RUN-WH' from payroll_remittances where id = :'wh'), 'Paid there, it reads paid in Payroll');
select t_ok(not exists (select 1 from ledger where source = :'bill'), 'and no budget was charged twice');
select t_ok(pg_temp.ap('ap') - :ap0 = (select sum(amount) from payroll_liabilities where run = :'r1' and code <> 'SUPPORT'), 'Accounts payable holds only what is still owed');
select id as pmt from payments where invoice = :'bill' \gset
update authority_rules set role_min = 'Clerk', level_min = null where action = 'finance.payment.void';
set role authenticated;
select pg_temp.me(:'TESS');
select t_ok(t_allowed(void_payment(:'pmt', 'Lost in the mail')), 'The payment is voided');
reset role;
select t_ok((select status from payroll_liabilities where run = :'r1' and code = 'SUPPORT') = 'Sent' and (select status from payroll_remittances where id = :'wh') = 'Sent', 'so Payroll shows it as not paid again');
select t_ok(pg_temp.ap('ap') - :ap0 = (select sum(amount) from payroll_liabilities where run = :'r1') and not exists (select 1 from ledger where source in (:'bill', :'pmt')), 'and the books agree');
select t_ok(not exists (select 1 from event_inbox where status = 'Failed'), 'Every event arrived');
