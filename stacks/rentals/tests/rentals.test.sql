-- Facility Rentals tests. Run: core/tests/run.sh stacks/rentals/tests/rentals.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set RITA '00000000-0000-0000-0000-000000000016'
\set REX  '00000000-0000-0000-0000-000000000017'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set RA   '00000000-0000-0000-0000-0000000000a1'
\set RB   '00000000-0000-0000-0000-0000000000b2'
-- Two outside renters: auth accounts only, no staff records
insert into auth.users (id) values (:'RA'), (:'RB');
set role authenticated;

-- ===== Setup by staff =====
select set_config('request.jwt.claim.sub', :'RAY', false);
-- Revenue is not a cost, so it carries function 00 (see 0090's header). Segments are required by BF-01.
select save_record('account_code', 'RENT', '199-00-5744.00-999 Facility rental revenue',
  '{"fasrg":{"fund":"199","function":"00","object":"5744","sub":"00","org":"999","pic":"99"}}');
reset role;
update settings set value = '"RENT"' where key = 'rental_revenue_account';
set role authenticated;

select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not t_allowed(save_venue('RBE', 'Main gym', 'Gym', 300, '{"Commercial":120}')), 'Only a Facility Rentals manager sets venues and rates');
select set_config('request.jwt.claim.sub', :'REX', false);
select t_ok(not t_allowed(save_venue('RBE', 'Main gym', 'Gym', 300, '{"Nonprofit":50}')), 'Every venue needs a Commercial rate');
select (save_venue('RBE', 'Main gym', 'Gym', 300, '{"District partner":0,"Nonprofit":50,"Commercial":120}', 100, 40, 'RBE-AHU-2')) ->> 'id' as gym \gset

-- ===== Renters register =====
select set_config('request.jwt.claim.sub', :'RA', false);
select register_renter('Sugar Land Soccer Club', 'Pat Rivera', 'pat@example.org', '281-555-0100') as reg \gset
select t_ok(t_allowed(:'reg'::jsonb) and (:'reg'::jsonb ->> 'status') = 'Pending', 'An outside group registers; it starts Pending');
select (:'reg'::jsonb ->> 'org') as org_a \gset
select t_ok(not t_allowed(register_renter('Second Club', 'Pat', 'pat@example.org')), 'One renter account per sign-in');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(register_renter('Mike''s Club', 'Mike', 'mike@example.org')), 'Staff book through their staff account, not as renters');
select set_config('request.jwt.claim.sub', :'RB', false);
select (register_renter('Riverbend Church', 'Lee Tran', 'lee@example.org')) ->> 'org' as org_b \gset

-- ===== Renters are walled off from district data =====
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok((select count(*) from people) = 0 and (select count(*) from records) = 0 and (select count(*) from work_orders) = 0, 'A renter sees no staff, records or work orders');
select t_ok((select count(*) from rental_orgs) = 1, 'A renter sees only their own organization');
select t_ok((select count(*) from venues) = 1 and (select count(*) from rental_equipment) = 5, 'A renter sees venues and the equipment list');
select t_ok(not t_allowed(save_record('vendor', 'V-X', 'Sneaky')), 'A renter can''t enter district records');
select t_ok(not t_allowed(authorize('rentals.reservation.approve', 'facility_rentals')), 'A renter can''t approve anything');
do $$ begin
  perform rental_quote((select id from venues limit 1), (select id from rental_orgs where name = 'Riverbend Church'), tstzrange(now(), now() + interval '1 hour'));
  raise exception 'FAIL - priced for another org';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - A renter can price bookings only for their own organization';
end $$;

-- ===== Requests and the checks on each date =====
\set D1 '''' `date -d '+20 days' +%F` ' 18:00-06'''
select request_reservation(:'gym', 'Spring awards banquet', (:D1)::timestamptz, (:D1)::timestamptz + interval '3 hours',
                           150, 'Banquet', 16, 128, '{"projector":1}') as req \gset
select (:'req'::jsonb -> 'dates' -> 0 ->> 'id') as res1 \gset
select t_ok((:'req'::jsonb -> 'dates' -> 0 ->> 'created')::boolean, 'A renter requests a date');
-- rent 3h x $50 + projector $25 + 16 tables x $3 + 128 chairs x $0.50 + custodial 4h x $40 + $100 deposit
select t_ok((select (quote ->> 'total')::numeric = 150 + 25 + 48 + 64 + 160 + 100 from reservations where id = :'res1'), 'The quote adds rent, equipment, layout, custodial and deposit');
select t_ok((request_reservation(:'gym', 'Last-minute practice', now() + interval '2 days', now() + interval '2 days 2 hours', 20)) -> 'dates' -> 0 ->> 'reason' like 'Requests need 7 days%', 'Requests need advance notice');
select t_ok((request_reservation(:'gym', 'Big tournament', (:D1)::timestamptz + interval '1 day', (:D1)::timestamptz + interval '1 day 4 hours', 400)) -> 'dates' -> 0 ->> 'reason' like '%over the venue''s capacity of 300%', 'Attendance can''t exceed capacity');
select t_ok(not t_allowed(request_reservation(:'gym', 'Party', (:D1)::timestamptz, (:D1)::timestamptz + interval '1 hour', 20, 'Disco')), 'Layouts come from the list');
do $$ begin
  perform request_reservation((select id from venues limit 1), 'Gear', now() + interval '30 days', now() + interval '30 days 1 hour', 10, 'As is', 0, 0, '{"jetpack":1}');
  raise exception 'FAIL - unknown equipment accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Equipment comes from the catalog';
end $$;

-- District use first: a testing day blocks rentals at that campus
\set W2 '''' `date -d '+37 days' +%F` ''''
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(not t_allowed(save_blackout(now(), now() + interval '1 day', 'x', 'RBE')), 'A renter can''t set district blackouts');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(t_allowed(save_blackout((:W2)::timestamptz, (:W2)::timestamptz + interval '1 day', 'STAAR testing', 'RBE')), 'Staff block a testing day');
select set_config('request.jwt.claim.sub', :'RA', false);
\set S1 '''' `date -d '+30 days' +%F` ' 17:00-06'''
select request_reservation(:'gym', 'U12 practice', (:S1)::timestamptz, (:S1)::timestamptz + interval '2 hours', 30,
                           'As is', 0, 0, '{}', null, 'weekly', 4) as ser \gset
select t_ok((select count(*) from jsonb_array_elements(:'ser'::jsonb -> 'dates') d where (d ->> 'created')::boolean) = 3, 'A weekly series creates the dates that pass');
select t_ok((select d ->> 'reason' from jsonb_array_elements(:'ser'::jsonb -> 'dates') d where not (d ->> 'created')::boolean) = 'District use: STAAR testing.', 'The date on the testing day is reported, not booked');
select t_ok((select count(distinct series) from reservations where event_name = 'U12 practice') = 1, 'The series dates share a series id');

-- ===== Approval needs a verified organization with current insurance =====
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok((approve_reservation(:'res1')) ->> 'reason' like '%isn''t verified%', 'An unverified organization can''t be approved');
select t_ok(not t_allowed(verify_rental_org(:'org_a', 'Nonprofit', current_date - 1)), 'Verification needs current insurance');
select t_ok(t_allowed(verify_rental_org(:'org_a', 'Nonprofit', current_date + 10)), 'Staff verify the organization');
select t_ok((approve_reservation(:'res1')) ->> 'reason' like '%insurance expires before the event%', 'Insurance must last through the event');
select verify_rental_org(:'org_a', 'Nonprofit', current_date + 365);
select approve_reservation(:'res1') as ap \gset
select t_ok(t_allowed(:'ap'::jsonb), 'With insurance through the event date, staff approve');

-- Facilities picks it up: setup work order and HVAC schedule
select t_ok((select kind = 'Event setup' and priority = 'Low' and category = 'Custodial'
              and due_at = (select lower(during) - interval '60 minutes' from reservations where id = :'res1')
              and detail like 'Spring awards banquet. Layout: Banquet (16 tables, 128 chairs)%'
             from work_orders where client_ref = 'res:' || :'res1'), 'Approval opens setup work due an hour before the event');
select t_ok((select zone = 'RBE-AHU-2' and on_at = (select lower(during) - interval '60 minutes' from reservations where id = :'res1')
             and off_at = (select upper(during) from reservations where id = :'res1') from hvac_schedule where reservation = :'res1'), 'HVAC is scheduled to start an hour early and stop at the end');
select t_ok((select detail like '%Heating and cooling for RBE-AHU-2: on by 5:00 PM, off at 9:00 PM. Set it by hand in the building controls.' from work_orders where client_ref = 'res:' || :'res1'),
  'and the setup work order tells the person when, because no building system is told (0783)');
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace((select trace from work_orders where client_ref = 'res:' || :'res1'))) = 'rentals.reservation.requested > rentals.reservation.approved > facilities.work_order.opened', 'Setup work traces back to the request');

-- ===== No double booking =====
select set_config('request.jwt.claim.sub', :'RB', false);
select t_ok((request_reservation(:'gym', 'Revival night', (:D1)::timestamptz + interval '1 hour', (:D1)::timestamptz + interval '2 hours', 50)) -> 'dates' -> 0 ->> 'reason' = 'Already booked at that time.', 'A booked slot can''t be requested');
select t_ok((select count(*) from reservations) = 0, 'One renter can''t see another''s bookings');
select t_ok((select count(*) from venue_availability(:'gym', current_date, current_date + 60) where kind = 'Booked') = 1
            and (select count(*) from venue_availability(:'gym', current_date, current_date + 60) where kind = 'Unavailable') = 1, 'Renters see busy times without names');
select set_config('request.jwt.claim.sub', :'RA', false);
select (request_reservation(:'gym', 'Coaches meeting', (:D1)::timestamptz + interval '1 day', (:D1)::timestamptz + interval '1 day 2 hours', 20)) -> 'dates' -> 0 ->> 'id' as res2 \gset
select set_config('request.jwt.claim.sub', :'RB', false);
select (request_reservation(:'gym', 'Choir', (:D1)::timestamptz + interval '1 day 1 hour', (:D1)::timestamptz + interval '1 day 3 hours', 40)) -> 'dates' -> 0 ->> 'id' as res3 \gset
select t_ok(:'res3' <> '', 'Two requests may overlap while neither is approved');
select set_config('request.jwt.claim.sub', :'RITA', false);
select verify_rental_org(:'org_b', 'Nonprofit', current_date + 365);
select approve_reservation(:'res2');
select t_ok((approve_reservation(:'res3')) ->> 'reason' = 'Already booked at that time.', 'Approving the second overlapping request is refused');
select t_ok(not t_allowed(deny_reservation(:'res3', '')), 'A denial needs a reason for the renter');
select t_ok(t_allowed(deny_reservation(:'res3', 'The gym is booked then; the cafeteria is open.')), 'Staff deny with a reason');

-- ===== Comments =====
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(t_allowed(add_reservation_comment(:'res1', 'Can we arrive 30 minutes early to decorate?')), 'A renter comments on their booking');
select set_config('request.jwt.claim.sub', :'RB', false);
select t_ok(not t_allowed(add_reservation_comment(:'res1', 'hello')), 'Another renter can''t comment on it');

-- ===== Fees, waivers, payments =====
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not t_allowed(waive_rental_fee(:'res2', 50, 'Youth league')), 'A specialist can''t waive fees');
select set_config('request.jwt.claim.sub', :'REX', false);
select t_ok(not t_allowed(waive_rental_fee(:'res2', 50, '')), 'A waiver needs a public purpose');
select t_ok(t_allowed(waive_rental_fee(:'res2', 50, 'District-sponsored coaches clinic for student athletes')), 'The director waives part of a fee with a public purpose');
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(not t_allowed(record_rental_payment(:'res1', 547, 'Check', '1042')), 'A renter can''t record their own payment');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not t_allowed(record_rental_payment(:'res1', 547, 'Card (processor)', '4111111111111111')), 'Card numbers are refused; only a receipt id is kept');
select t_ok((record_rental_payment(:'res1', 547, 'Check', '1042')) ->> 'balance' = '0.00', 'A payment clears the balance');
reset role;  -- the ledger is finance-only (0044); check what Finance posted as the server
select t_ok((select sum(amount) from ledger where kind = 'revenue') = 547, 'Finance posts the payment as rental revenue');
set role authenticated;

-- ===== Cancelling an approved booking stops setup and HVAC =====
select set_config('request.jwt.claim.sub', :'RB', false);
select t_ok(not t_allowed(cancel_reservation(:'res2')), 'Another renter can''t cancel it');
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(t_allowed(cancel_reservation(:'res2', 'Clinic moved online')), 'The renter cancels their approved booking');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok((select status from hvac_schedule where reservation = :'res2') = 'Cancelled', 'Its HVAC run is cancelled');
select t_ok((select status = 'Completed' and note like 'Event cancelled%' from work_orders where client_ref = 'res:' || :'res2'), 'Its setup work is closed');

-- ===== After the event: damage comes out of the deposit =====
select (request_reservation(:'gym', 'Fundraiser dinner', now() - interval '1 day', now() - interval '21 hours', 100,
        'As is', 0, 0, '{}', null, 'once', 1, :'org_a')) -> 'dates' -> 0 ->> 'id' as past \gset
select set_config('request.jwt.claim.sub', :'REX', false);
select approve_reservation(:'past');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not t_allowed(complete_reservation(:'res1')), 'An event can''t be closed out before it ends');
select record_rental_payment(:'past', (select (quote ->> 'total')::numeric from reservations where id = :'past'), 'ACH', 'ACH-7781');
select t_ok(not t_allowed(complete_reservation(:'past', 30)), 'Damage needs a description');
select complete_reservation(:'past', 30, 'Scuffed gym floor near the door') as done \gset
select t_ok((:'done'::jsonb ->> 'deposit_refund')::numeric = 70, 'Damage comes out of the deposit; the rest is refunded');
reset role;  -- the ledger is finance-only (0044); check what Finance posted as the server
select t_ok((select count(*) from ledger where kind = 'refund') = 0 and (select status = 'Waiting' and amount = 70 from rental_refunds), 'Finance gets a draft: nothing is refunded until a second person there approves it');
set role authenticated;

-- ===== Money paid on a booking that is then cancelled goes back through Finance (0783) =====
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(not t_allowed(propose_cancel_refund(:'res1', 100, 'Renter moved')), 'A booking that still stands has no cancel refund');
select t_ok(propose_cancel_refund(:'res2', 10, 'Moved online') ->> 'reason' like 'Nothing was paid%', 'nor one nobody paid for');
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(t_allowed(cancel_reservation(:'res1', 'The banquet is off')), 'The renter cancels the banquet they paid for');
reset role;
select t_ok((select status = 'Paid' and amount = 547 from receivables where source_ref = :'res1'), 'The bill was paid in full and stays so');
set role authenticated;
select t_ok(not t_allowed(propose_cancel_refund(:'res1', 547, 'Give it back')), 'A renter proposes nothing');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok((select (j ->> 'can_propose')::boolean and (j ->> 'paid')::numeric = 547 from jsonb_array_elements(rental_closeouts() -> 'cancelled') j where j ->> 'id' = :'res1'), 'Rentals sees it was paid and then cancelled');
select t_ok(not t_allowed(propose_cancel_refund(:'res1', 600, 'All of it')), 'No more goes back than was paid');
select t_ok(not t_allowed(propose_cancel_refund(:'res1', 500, ' ')), 'and the amount has a reason');
select t_ok(t_allowed(propose_cancel_refund(:'res1', 500, 'Cancelled three weeks ahead; custodial time was already booked')), 'Rentals proposes what goes back');
select t_ok((select final_amount = 47 and refund_status = 'Waiting' and status = 'Cancelled' and status_reason like 'The banquet is off%$500.00 goes back to you once Finance approves it.' from reservations where id = :'res1'), 'What is kept is the final amount, and the renter reads what goes back');
select t_ok((select balance = 0 from reservation_balances where reservation = :'res1'), 'so nothing is owed either way');
select t_ok(not t_allowed(propose_cancel_refund(:'res1', 547, 'Again')), 'It is not proposed twice');
reset role;
select t_ok((select count(*) = 1 and min(amount) = 500 and min(kind) = 'Return' and min(status) = 'Waiting' and min(description) like 'Spring awards banquet, cancelled: Cancelled three weeks%' from rental_refunds where reservation = :'res1'), 'Finance gets one draft with the reason');
select t_ok((select count(*) from ledger where kind = 'refund') = 0, 'and nothing has moved');
select id as rf from rental_refunds where reservation = :'res1' \gset
set role authenticated;
select t_ok(not t_allowed(decide_rental_refund(:'rf', true)), 'Whoever proposed it can''t approve it');
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
select t_ok(t_allowed(decide_rental_refund(:'rf', false, 'Keep the deposit too.')), 'Accounts Payable sends it back');
select set_config('request.jwt.claim.sub', :'RITA', false);
select t_ok(t_allowed(propose_cancel_refund(:'res1', 400, 'Less the deposit')), 'Sent back, it is proposed again');
select t_ok((select status_reason like 'The banquet is off $400.00 goes%' and final_amount = 147 from reservations where id = :'res1'), 'with the new amount in place of the old one');
reset role;
select id as rf from rental_refunds where reservation = :'res1' and status = 'Waiting' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000013', false);
select t_ok(t_allowed(decide_rental_refund(:'rf', true)), 'Accounts Payable approves it');
reset role;
select t_ok((select sum(amount) from ledger where kind = 'refund' and source = :'res1') = 400 and (select refund_status = 'Approved' from reservations where id = :'res1'), 'and only then is it posted');
set role authenticated;

-- ===== A blackout can be changed and taken away (0783) =====
select set_config('request.jwt.claim.sub', :'RA', false);
select t_ok(not t_allowed(remove_blackout((select id from rental_blackouts limit 1))), 'A renter removes no blackout');
select set_config('request.jwt.claim.sub', :'RITA', false);
select id as bo from rental_blackouts where reason = 'STAAR testing' \gset
select t_ok(not t_allowed(change_blackout(:'bo', current_date + 3, current_date + 2, 'STAAR testing')), 'It does not end before it starts');
select t_ok(not t_allowed(change_blackout(:'bo', current_date, current_date + 2, '')), 'and it keeps a reason');
select t_ok(t_allowed(change_blackout(:'bo', '2099-05-04', '2099-05-06', 'STAAR retest')), 'Staff move it');
select t_ok((select b ->> 'first_day' = '2099-05-04' and b ->> 'last_day' = '2099-05-06' and b ->> 'campus' is null and b ->> 'reason' = 'STAAR retest' from jsonb_array_elements(rentals_app_blackouts() -> 'blackouts') b where b ->> 'id' = :'bo'), 'and the list gives its days in the district''s own dates');
select t_ok(t_allowed(remove_blackout(:'bo')), 'and take it away');
select t_ok(not exists (select 1 from rental_blackouts where reason = 'STAAR retest'), 'It is gone from the list');
select t_ok(not t_allowed(remove_blackout(:'bo')), 'once');

-- ===== Suspended organizations and signed-out visitors =====
select verify_rental_org(:'org_b', 'Nonprofit', current_date + 365, null, 'Suspended');
select set_config('request.jwt.claim.sub', :'RB', false);
select t_ok(not t_allowed(request_reservation(:'gym', 'Choir', now() + interval '40 days', now() + interval '40 days 2 hours', 40)), 'A suspended organization can''t book');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from reservations) = 0, 'A trustee sees no renter bookings');
reset role;
set role anon;
do $$ begin
  perform register_renter('x', 'y', 'z@example.org');
  raise exception 'FAIL - anon registered';
exception when insufficient_privilege then
  raise notice 'ok - Signed-out visitors can''t call rental functions';
end $$;
