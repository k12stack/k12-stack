-- Facility Rental by itself (0511): groups staff add, a booking to its end, payments that came back from finance.
\i stacks/tests/alone.sql
set role authenticated;
select pg_temp.district('facility_rentals');
select t_ok(pg_temp.loaded('venues', '[{"location_key":"NES","name":"Main gym","kind":"Gym","capacity":"200","rate_commercial":"120","rate_nonprofit":"50","deposit":"100","custodial_rate":"40"}]') = 'Committed', 'A gym to rent');

-- ----- Groups -----
select t_ok(pg_temp.said('rental_groups', '[{"organization":"Northside Soccer","contact_name":"Cody Lane","email":"Coach@Club.example","rate_class":"nonprofit","insurance_expires":"2099-06-30"},{"organization":"Bayou Dance"}]') ~ 'Check its insurance', 'Two groups load');
select t_ok((select status = 'Pending' and rate_class = 'Nonprofit' and insurance_expires = '2099-06-30' and contact_email = 'coach@club.example' and verified_by is null from rental_orgs where name = 'Northside Soccer'), 'A loaded group waits for a person, even with an insurance date');
select id as org from rental_orgs where name = 'Northside Soccer' \gset
select t_ok(pg_temp.loaded('reservations', '[{"location_key":"NES","venue":"Main gym","organization":"Nobody","event_name":"x","starts":"2099-01-05 18:00","ends":"2099-01-05 20:00","attendance":"10"}]') = 'No registered organization named Nobody. Load it on Rental groups first.', 'An unknown group says which sheet to load');
select t_ok(pg_temp.loaded('reservations', '[{"location_key":"NES","venue":"Main gym","organization":"northside soccer","event_name":"Practice","starts":"2099-01-05 18:00","ends":"2099-01-05 20:00","attendance":"10"}]') = 'Committed', 'A booking already promised loads');
select id as rid from reservations where event_name = 'Practice' \gset
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(pg_temp.no(approve_reservation(:'rid')) like '%isn''t verified yet%', 'It can''t be approved until someone verifies the group');
select t_ok(t_allowed(verify_rental_org(:'org', 'Nonprofit', '2099-06-30')), 'A Specialist looks at the certificate');
select t_ok(t_allowed(save_rental_org('northside soccer', 'New Coach', null, '555-0100', 'Commercial', '2030-01-01')), 'A Specialist changes how to reach a group');
select t_ok((select contact_name = 'New Coach' and contact_email = 'coach@club.example' and rate_class = 'Nonprofit' and insurance_expires = '2099-06-30' and status = 'Verified' from rental_orgs where id = :'org'),
  'Loading a verified group again changes how to reach it, never its rate or insurance');
select t_ok(t_allowed(approve_reservation(:'rid')), 'and approves the booking someone else entered');
select pg_temp.in_('cal@smalltown-isd.example');
select t_ok(pg_temp.no(save_rental_org('Clerk Club')) is not null and pg_temp.no(save_rental_equipment('Tuba', 5)) is not null, 'A Clerk adds neither a group nor a price');

-- ----- Money, and the end of the event -----
select t_ok(pg_temp.said('rental_payments', format('[{"reservation":"%s","amount":"320","method":"card","reference":"R-1","received_on":"2026-11-04"}]', :'rid')::jsonb) ~ 'paid \$320.00, balance', 'A payment the finance office took lowers the balance');
select t_ok(pg_temp.said('rental_payments', format('[{"reservation":"%s","amount":"320","method":"card","reference":"R-1"}]', :'rid')::jsonb) ~ 'already on file', 'Sent again, it says so');
select t_ok((select count(*) = 1 and min(received_at)::date = '2026-11-04' from rental_payments), 'and counts once');
select t_ok(pg_temp.no(complete_reservation(:'rid')) like '%hasn''t ended%', 'An event closes only after it ends');
reset role;
update reservations set during = tstzrange(now() - interval '5 hours', now() - interval '3 hours') where id = :'rid';
set role authenticated;
select t_ok(pg_temp.no(complete_reservation(:'rid', -500)) = 'The damage can''t be below zero, and extra hours are 0 to 24.', 'Damage below zero can''t raise a refund');
select complete_reservation(:'rid', 30, 'Scuffed floor') as c \gset
select t_ok((:'c'::jsonb ->> 'deposit_refund')::numeric = 70, 'Closing it takes the damage out of the deposit and says what goes back');
reset role;
select t_ok(exists (select 1 from hand_overs where from_app = 'facility_rentals' and name = 'rentals.reservation.completed' and to_app = 'business_office'), 'With Business and Finance off, the refund waits on Work for another program');
set role authenticated;

-- ----- Equipment -----
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.loaded('rental_equipment', '[{"name":"Projector and screen","rate":"45","unit":"per event"},{"name":"Scoreboard","rate":"20","unit":"hour"}]') = 'Committed' and t_allowed(save_rental_equipment('projector and screen', 50)), 'A Manager loads equipment and changes a price');
select t_ok((select count(*) = 2 and max(rate) = 50 from rental_equipment), 'with no second copy');

-- ----- The coach signs in later and finds the group -----
select set_config('k12.org', '', false); select pg_temp.in_('coach@club.example', 'Cody Lane');
select register_renter('Another name', 'Cody Lane', 'coach@club.example', null, 'smalltown-isd') as g \gset
select t_ok((:'g'::jsonb ->> 'org') = :'org' and :'g'::jsonb ->> 'status' = 'Verified', 'The contact''s own sign-in joins the group staff put on file');
select set_config('k12.org', '', false); select pg_temp.in_('thief@club.example', 'Not Cody');
select t_ok((register_renter('Northside Soccer', 'Not Cody', 'coach@club.example', null, 'smalltown-isd') ->> 'org') <> :'org', 'Typing someone else''s address does not');
