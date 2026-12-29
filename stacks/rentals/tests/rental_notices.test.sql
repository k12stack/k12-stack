-- Emails to renters (0804). Run: core/tests/run.sh stacks/rentals/tests/rental_notices.test.sql
\set RITA '00000000-0000-0000-0000-000000000016'
\set REX  '00000000-0000-0000-0000-000000000017'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set AP   '00000000-0000-0000-0000-000000000013'
\set RA   '00000000-0000-0000-0000-0000000000a1'
insert into auth.users (id) values (:'RA');
create function rn_as(p uuid) returns void language sql as $$ select set_config('request.jwt.claim.sub', p::text, false); select null::void $$;
grant execute on function rn_as(uuid) to authenticated;
create function rn_mail(p_kind text, p_like text) returns bigint language sql security definer set search_path = public as $$ select count(*) from email_outbox where kind = p_kind and subject || E'\n' || body like p_like $$;
grant execute on function rn_mail(text, text) to authenticated;
select id as org from organizations where kind = 'district' order by created_at limit 1 \gset
select count(*) = 1 as is_district from organizations where id = :'org' \gset
select t_ok(:'is_district', 'The test district is a real one, so an email waits to go');
set role authenticated;
select rn_as(:'RAY');
select save_record('account_code', 'RENT', '199-00-5744.00-999 Facility rental revenue', '{"fasrg":{"fund":"199","function":"00","object":"5744","sub":"00","org":"999","pic":"99"}}');
reset role;
update settings set value = '"RENT"' where key = 'rental_revenue_account';
set role authenticated;
select rn_as(:'REX');
select (save_venue('RBE', 'Main gym', 'Gym', 300, '{"District partner":0,"Nonprofit":50,"Commercial":120}', 100, 40, null)) ->> 'id' as gym \gset
select rn_as(:'RA');
select register_renter('Sugar Land Soccer Club', 'Pat Rivera', 'pat@example.org') ->> 'org' as club \gset

-- ===== the request: one email for a series =====
\set S1 '''' `date -d '+30 days' +%F` ' 17:00-06'''
select request_reservation(:'gym', 'U12 practice', (:S1)::timestamptz, (:S1)::timestamptz + interval '2 hours', 30, 'As is', 0, 0, '{}', null, 'weekly', 3) as ser \gset
select :'ser'::jsonb -> 'dates' -> 0 ->> 'id' as r1, :'ser'::jsonb -> 'dates' -> 1 ->> 'id' as r2, :'ser'::jsonb -> 'dates' -> 2 ->> 'id' as r3 \gset
reset role;
select t_ok((select count(*) = 1 and min(to_email) = 'pat@example.org' and min(to_name) = 'Pat Rivera' and min(status) = 'Queued' and min(link) like '%/rentals' from email_outbox where kind like 'rentals:%'),
  'Three dates asked for at once make one email, to the person who asked, with a link to their page');
select t_ok(rn_mail('rentals:requested', 'We have your request: U12 practice%Main gym%') = 1 and (select body like '%not approved yet%' and length(body) - length(replace(body, ' to ', '')) >= 12 from email_outbox where kind = 'rentals:requested'), 'It names the event, the place and each date, and says it isn''t approved yet');
select t_ok((select count(*) from rental_notices where what = 'requested') = 3 and (select count(distinct email) from rental_notices) = 1, 'Each date knows its email');
set role authenticated;

-- ===== approved, once; turned down; what staff see =====
select rn_as(:'RITA');
select verify_rental_org(:'club', 'Nonprofit', current_date + 365);
select t_ok(t_allowed(approve_reservation(:'r1')) and not t_allowed(approve_reservation(:'r1')) and rn_mail('rentals:approved', 'Approved: U12 practice%$320.00 is due by%') = 1, 'Approving emails once, with what is due and by when');
select t_ok(t_allowed(deny_reservation(:'r3', 'The gym floor is being refinished.')) and rn_mail('rentals:denied', '%Why: The gym floor is being refinished.%') = 1, 'Turning one down sends the reason');
select t_ok(rental_told_list() -> 'told' -> :'r1' ->> 'words' like 'Emailed pat@example.org on % (approved)' and (rental_told_list() -> 'told' -> :'r3' ->> 'ok')::boolean, 'Staff see what was sent, and to whom');
select t_ok(rentals_app_requests('Approved') -> 'requests' -> 0 -> 'told' ->> 'words' like 'Emailed pat@%', 'and so does the phone');
select rn_as('00000000-0000-0000-0000-000000000011');
select t_ok(rental_told_list() -> 'told' = '{}', 'Staff outside Rentals see only the bookings they asked for');
select rn_as(:'RA');
select t_ok(not t_allowed(rental_told_list()) and (select count(*) from rental_notices) = 0, 'A renter doesn''t read the staff list');

-- ===== a balance before the date, once, and not while the approval is fresh =====
reset role;
select set_config('k12.org', :'org', false);
update settings set value = '40' where key = 'rental_balance_days';
select t_ok(_daily_rental_notices() = 0, 'Approved today with the amount in the email, nobody is reminded yet');
update reservations set decided_at = now() - interval '5 days' where id = :'r1';
select t_ok(_daily_rental_notices() = 1 and _daily_rental_notices() = 0 and rn_mail('rentals:balance', '$320.00 due by%U12 practice%Main gym%') = 1, 'Later it reminds them, once');
select t_ok((select count(*) from rental_notices where what = 'balance' and reservation <> :'r1') = 0, 'A date that isn''t approved has no balance to remind about');
delete from rental_notices where what = 'balance';
update settings set value = '5' where key = 'rental_balance_days';
select t_ok(_daily_rental_notices() = 0, 'A date further off than the district''s days waits');
update settings set value = '40' where key = 'rental_balance_days';
insert into rental_payments (reservation, amount, method) values (:'r1', 320, 'Check');
select t_ok(_daily_rental_notices() = 0, 'A paid booking is left alone');
select set_config('k12.org', '', false);
set role authenticated;

-- ===== cancelled after paying, then what happens to the money =====
select rn_as(:'RA');
select t_ok(t_allowed(cancel_reservation(:'r1', 'Season ended early')) and rn_mail('rentals:cancelled', '%Why: Season ended early%The district decides what part of your payment goes back%') = 1, 'Cancelling confirms it, and says the money is still to be decided');
select rn_as(:'RITA');
select t_ok(t_allowed(propose_cancel_refund(:'r1', 200, 'Less the custodial time')) and rn_mail('rentals:refund', '%') = 0 and rn_mail('rentals:closed', '%') = 0, 'What Rentals proposes isn''t promised to the renter');
reset role;
select id as rf from rental_refunds where reservation = :'r1' \gset
set role authenticated;
select rn_as(:'AP');
select t_ok(t_allowed(decide_rental_refund(:'rf', true)) and rn_mail('rentals:refund', 'Money back: U12 practice%$200.00 goes back to you.%final amount for this booking is $120.00%') = 1, 'Finance''s yes is the email');

-- ===== closed out after the event: owed, or money back =====
select rn_as(:'RITA');
select request_reservation(:'gym', 'Fundraiser dinner', now() - interval '1 day', now() - interval '21 hours', 100, 'As is', 0, 0, '{}', null, 'once', 1, :'club') -> 'dates' -> 0 ->> 'id' as past \gset
select rn_as(:'REX');
select t_ok(t_allowed(approve_reservation(:'past')) and rn_mail('rentals:requested', '%Fundraiser%') = 0 and rn_mail('rentals:approved', '%Fundraiser%') = 0, 'A date already past gets no request or approval email');
select rn_as(:'RITA');
select t_ok(t_allowed(close_out_rental(:'past', 'Good')) and rn_mail('rentals:closed', 'Closed out: Fundraiser dinner%You still owe%') = 1, 'Closing it out says what is still owed');

-- ===== nobody to email, the setting, and the demo =====
select t_ok(t_allowed(save_rental_org('Walk-in Club', 'Sam Lee', null, null, 'Nonprofit', current_date + 365, null)), 'Staff add a club that gave no address');
select id as club2 from rental_orgs where name = 'Walk-in Club' \gset
select request_reservation(:'gym', 'Card night', (:S1)::timestamptz + interval '1 day', (:S1)::timestamptz + interval '1 day 2 hours', 20, 'As is', 0, 0, '{}', null, 'once', 1, :'club2') -> 'dates' -> 0 ->> 'id' as r4 \gset
select t_ok(rn_mail('rentals:requested', '%Card night%') = 0 and rental_told_list() -> 'told' -> :'r4' ->> 'words' = 'Not emailed (request received): no address on file for this renter.', 'With no address nothing goes, and staff see why');
reset role;
update settings set value = 'false' where key = 'rental_notices_on';
set role authenticated;
select rn_as(:'RITA');
select t_ok(t_allowed(approve_reservation(:'r2')) and rn_mail('rentals:approved', '%') = 1, 'Turned off, nothing is sent');
reset role;
select set_config('k12.org', :'org', false);
select t_ok(_daily_rental_notices() = 0 and not exists (select 1 from rental_notices where reservation = :'r2' and what = 'approved'), 'and nothing is kept to send later');
update settings set value = 'true' where key = 'rental_notices_on';
update organizations set kind = 'demo' where id = :'org';
select set_config('k12.org', '', false);
set role authenticated;
select rn_as(:'RITA');
select t_ok(t_allowed(cancel_reservation(:'r2', 'Water leak')), 'In a demo district the same act');
select t_ok(rental_told_list() -> 'told' -> :'r2' ->> 'words' like 'Not emailed (cancelled): Demo districts log emails%', 'stores the email as skipped, and says so');
reset role;
select t_ok((select status = 'Skipped' and to_email = 'pat@example.org' from email_outbox where kind = 'rentals:cancelled' and body like '%Water leak%'), 'It is on file and never sent');
