-- A signed thank-you (0384): from a leader to someone who reports to them, read by nobody else.
-- Run: core/tests/run.sh core/tests/thanks.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
set role authenticated;
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(t_allowed(my_thanks()) and my_thanks() -> 'received' = '[]' and my_thanks() -> 'people' = '[]', 'A technician has no thank-yous yet, and nobody reports to him');
select t_ok(not t_allowed(send_thanks(:'MIKE', 'Thank you for the new ladder')), 'He cannot send one to his manager');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(exists (select 1 from jsonb_array_elements(my_thanks() -> 'people') p where p ->> 'id' = :'CARL'), 'His manager may thank the people who report to him');
select t_ok(not exists (select 1 from jsonb_array_elements(my_thanks() -> 'people') p where p ->> 'id' in (:'DANA', :'MIKE')), 'and not his own Director, nor himself');
select t_ok(not t_allowed(send_thanks(:'CARL', 'Thanks')) and not t_allowed(send_thanks(:'CARL', repeat('Thank you. ', 40))) and not t_allowed(send_thanks(:'DANA', 'Thank you for the budget')), 'It says what the person did, in 280 letters, and goes only to them');
select t_ok(t_allowed(send_thanks(:'CARL', '  You had the gym leak fixed before   first bell. ')), 'He thanks the technician');
select t_ok(send_thanks(:'CARL', 'And again for the same thing') ->> 'reason' ~ 'today', 'once a day');
select t_ok(my_thanks() -> 'received' = '[]' and my_thanks()::text !~ 'gym leak', 'The manager''s own page does not list what he sent');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(jsonb_array_length(my_thanks() -> 'received') = 1 and my_thanks() -> 'received' -> 0 ->> 'about' = 'You had the gym leak fixed before first bell.'
        and my_thanks() -> 'received' -> 0 ->> 'from' = (select full_name from people where id = :'MIKE'), 'The technician reads it, with the manager''s name');
select t_ok((select count(*) = 1 from notifications where person = :'CARL' and topic = 'core.thanks'), 'and is told once');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(my_thanks()::text !~ 'gym leak', 'Their Director does not see it');
reset role;
select t_ok(not has_table_privilege('authenticated', 'thank_yous', 'select') and not has_table_privilege('anon', 'thank_yous', 'select'), 'No browser reads the table');
select t_ok(not exists (select 1 from audit_log where action = 'core.thanks.send' and detail ~ 'gym leak') and exists (select 1 from audit_log where action = 'core.thanks.send' and outcome = 'Allowed'), 'The audit log says who and when, never the words');
select t_ok(not exists (select 1 from email_outbox e where e::text ~ 'gym leak'), 'and it is not sent by email');
