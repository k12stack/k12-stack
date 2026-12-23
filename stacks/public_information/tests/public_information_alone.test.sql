-- Public Information used by itself (0533): the requests already open, their steps, the days not counted and the places to look.
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"20000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows text) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows::jsonb, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.said(p_kind text, p_rows text) returns text language sql as $$
  select string_agg(x ->> 'message', '; ') from jsonb_array_elements(import_rows(p_kind, p_rows::jsonb, true, 'x.csv') -> 'results') x $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) select ('20000000-0000-0000-0000-0000000000' || x.n)::uuid, x.mail, now(), false
  from (values ('a1', 'gina@alone.example'), ('b1', 'pat@alone.example'), ('b2', 'tess@alone.example'), ('b3', 'cass@alone.example'), ('b4', 'dee@alone.example')) x(n, mail);
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(t_allowed(create_organization('Alone ISD', '{public_information}', true)), 'A district starts with Public Information only');
select t_ok(t_allowed(save_org_unit('purchasing', 'Purchasing', 'department', 'cfo', null)) and pg_temp.hat('Director'), 'with one department to ask');
select t_ok((select count(*) from jsonb_array_elements(my_import_kinds('public_information') -> 'kinds')) = 4, 'Its Import screen has four sheets');
select '[{"old_reference":"2026-114","request_text":"Copies of all bus maintenance invoices for October.","channel":"Email","received_at":"' || to_char(current_date - 20, 'YYYY-MM-DD') || ' 09:30","requestor_name":"Jordan Vale","requestor_email":"jordan@example.org","status":"In progress"},{"old_reference":"2026-115","request_text":"The contract with the copier company.","channel":"Mail","received_at":"' || (current_date - 9) || '"}]' as reqs \gset
select t_ok(pg_temp.loaded('records_requests', :'reqs') = 'Committed', 'The open requests load');
select t_ok(pg_temp.said('records_requests', :'reqs') ~ '^Already on file as PIR-.*Already on file as PIR-', 'Loading them again adds nothing');
select t_ok(pg_temp.loaded('records_requests', '[{"old_reference":"2026-9","request_text":"The superintendent''s contract, please.","channel":"Email","received_at":"' || (current_date - 9) || '","status":"Closed"}]') ~ 'open requests', 'A closed one is not this sheet''s');
reset role;
select id as rid from pir_requests where old_reference = '2026-114' \gset
select t_ok((select status = 'In progress' and late_entry_reason ~ 'old log' and (received_at at time zone _pir_tz())::time = '09:30' and task is not null from pir_requests where id = :'rid'), 'each keeps the day and hour it really arrived, in the district''s own time');
select t_ok((select received_at at time zone _pir_tz() = (current_date - 9)::timestamp from pir_requests where old_reference = '2026-115'), 'and a day alone stays that day');
set role authenticated;
select t_ok(pir_request(:'rid') ->> 'old_reference' = '2026-114' and pir_request(:'rid') ->> 'start' is not null and jsonb_array_length(pir_request(:'rid') -> 'dates') > 0, 'The dates are counted from it');
select t_ok(pg_temp.loaded('records_request_steps', '[{"old_reference":"2026-999","step":"Cost estimate sent","happened_on":"' || (current_date - 10) || '"}]') ~ 'no request with the old number', 'A step for a request that isn''t here is caught');
select t_ok(pg_temp.loaded('records_request_steps', '[{"old_reference":"2026-114","step":"Deposit required","happened_on":"' || (current_date - 10) || '","amount":"40"}]') ~ 'cost estimate first', 'and so is a deposit with no estimate');
select '[{"old_reference":"2026-114","step":"Clarification sent","happened_on":"' || (current_date - 18) || '","detail":"Email to the address the request came from","consequences_stated":"Yes"},{"old_reference":"2026-114","step":"Clarification answered","happened_on":"' || (current_date - 15) || '"},{"old_reference":"2026-114","step":"Cost estimate sent","happened_on":"' || (current_date - 10) || '","amount":"86.50"}]' as steps \gset
select t_ok(pg_temp.loaded('records_request_steps', :'steps') = 'Committed', 'The steps already taken load in order');
select t_ok(pg_temp.said('records_request_steps', :'steps') = 'Already on file; Already on file; Already on file', 'and only once');
select t_ok(pir_request(:'rid') ->> 'status' = 'Awaiting requestor', 'The request stands where the last step left it');
select t_ok(pg_temp.loaded('nonbusiness_days', '[{"day":"' || (current_date + 14 - extract(isodow from current_date)::int + 2) || '","kind":"designated","label":"District day"}]') ~ '552.0031', 'A designated day needs the Board''s action');
select t_ok(pg_temp.loaded('records_places', '[{"name":"Bus files, north yard","what_it_holds":"Paper work orders since 2019","owner_department":"Purchasing"}]') = 'Committed'
  and pg_temp.loaded('records_places', '[{"name":"Bus files, north yard","what_it_holds":"Paper work orders since 2018"}]') = 'Committed', 'The places records are kept load, and load again');
reset role; select t_ok((select count(*) from pir_sources where name ~ 'north yard') = 1, 'as one place'); set role authenticated;
select t_ok(not (pir_request(:'rid') ->> 'made_available')::boolean, 'The page knows the day the records were made available isn''t on file');
select t_ok(t_allowed(pir_record_event(:'rid', 'Made available', current_date)), 'The office records it');
select t_ok((pir_request(:'rid') ->> 'made_available')::boolean, 'and the page knows that too');
select t_ok(jsonb_array_length(pir_request(:'rid') -> 'units') >= 2, 'and there is a department to ask');
