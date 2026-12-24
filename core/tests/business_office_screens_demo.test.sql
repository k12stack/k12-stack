-- The Business and Finance screens on the phone (migration 0297), to read, on the demo district. Who gets each screen
-- in my_app_areas() follows the website's menu (0281); every screen a person gets answers them, and every one they
-- don't get refuses with a plain reason; the reader runs as the person, through the website's own row security; a
-- record that waits on the person's own Face ID approval points to that to-do in Waiting on you; and no read returns a
-- bank account or routing number, a card number or a tax id.
-- Fixture: demo.sql, demo_payroll.sql and demo_business_screens.sql.
-- Run from the repo root, on a database with 0297 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/business_office_screens_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('bo6' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('bo6' || key)::uuid, key from demo_personas where person is not null;
create function bo6_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('bo6' || p_persona)::uuid::text, false) $$;

create temp table bo6_all (screen text, sort int, finance boolean);
insert into bo6_all values ('Overview', 10, false), ('Budget', 20, false), ('Next year''s budget', 30, false), ('Chart of accounts', 40, true),
  ('Requisitions', 50, false), ('Purchase orders', 60, false), ('Contracts', 70, true), ('Procurements', 80, false), ('Vendors', 90, true),
  ('Inventory', 100, true), ('Cards and travel', 110, false), ('Payments by year', 120, true), ('General ledger', 130, true),
  ('Financial statements', 140, true), ('Year end', 150, true), ('Receipts', 160, true), ('Receivables', 170, true),
  ('Activity funds', 180, false), ('Investments', 190, false), ('Grants', 200, false), ('Capital assets', 210, false), ('Leases', 220, true),
  ('Debt', 230, true), ('Working papers', 240, true), ('Board report', 250, true), ('Bank accounts', 260, true),
  ('Bank reconciliation', 270, true), ('Switching over', 280, true);
grant select on bo6_all to authenticated;

-- The person's Business and Finance screens on the phone, sorted byte by byte, without Payroll's own and the shared ones.
create function bo6_screens() returns text[] language sql as $$
  select coalesce(array_agg(s ->> 'screen' order by s ->> 'screen' collate "C"), '{}')
    from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s
   where s ->> 'stack' = 'business_office' and s ->> 'screen' in (select screen from bo6_all) $$;
-- The same, by the rule each screen is registered with, without the rest of the Areas list: the quick way, for the
-- personas whose list matches another's (my_app_areas() reads every stack's screens and takes a while).
create function bo6_screens_by_rule() returns text[] language plpgsql security definer as $$
declare s app_screens; ok boolean; out text[] := '{}';
begin
  for s in select * from app_screens where stack = 'business_office' and screen in (select screen from bo6_all) loop
    execute format('select coalesce(%I(%L, %L), false)', (select proname from pg_proc where oid = s.may), s.stack, s.screen) into ok;
    if ok then out := out || s.screen; end if;
  end loop;
  return (select coalesce(array_agg(x order by x collate "C"), '{}') from unnest(out) x);
end $$;
create function bo6_expect(p_finance boolean) returns text[] language sql as $$
  select array_agg(screen order by screen collate "C") from bo6_all where p_finance or not finance $$;
-- Every answer the person gets, one row each: the screen, whether it opened, and its whole text.
create temp table bo6_reads (persona text, screen text, allowed boolean, body text);
grant select, insert on bo6_reads to authenticated;
create function bo6_read_all(p_persona text) returns void language sql as $$
  insert into bo6_reads select p_persona, a.screen, t_allowed(r), r::text from bo6_all a, lateral (select business_app_screen(a.screen) r) x $$;
create temp table bo6_seen (persona text, screens text[]);
grant select, insert on bo6_seen to authenticated;
-- Every last four digits the district keeps of a bank account, a vendor's bank account, a card or a tax id, read as the
-- test's owner: none may come to the phone.
create function bo6_secret_digits() returns text[] language sql security definer as $$
  select coalesce(array_agg(distinct d) filter (where d ~ '^[0-9]{4}$'), '{}') from (
    select data ->> 'last4' d from records where kind = 'bank_account'
    union all select last4 from vendor_bank_details
    union all select last4 from purchasing_cards
    union all select tax_id_last4 from vendor_compliance) x $$;
create function bo6_has_secret(p_body text) returns boolean language sql as $$
  select p_body ~ '"(last4|tax_id_last4|routing|routing_number|account_number)"'
      -- a record's own random id can hold a group of four digits by chance ("-4211-"), so ids are taken out first
      or exists (select 1 from unnest(bo6_secret_digits()) d
                  where regexp_replace(p_body, '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '', 'g') ~ ('\m' || d || '\M')) $$;
grant execute on function bo6_as(text), bo6_screens(), bo6_screens_by_rule(), bo6_expect(boolean), bo6_read_all(text), bo6_secret_digits(), bo6_has_secret(text) to authenticated;

-- ===================================================================== Registration
select t_ok((select count(*) from app_screens a join bo6_all x on x.screen = a.screen and x.sort = a.sort
              where a.stack = 'business_office' and a.area = 'Business and Finance' and a.may = '_app_menu_may(text,text)'::regprocedure) = 28,
            'Twenty-eight Business and Finance screens are registered, each shown as the website''s menu shows it');
select t_ok((select bool_and(exists (select 1 from app_menu_screens m where m.stack = 'business_office' and m.screen = x.screen
                                       and (cardinality(m.needs) > 0) = x.finance)) from bo6_all x),
            'and every one is on the website''s menu (0281), the ledger side for Accounts Payable and Purchasing');
select t_ok(not exists (select 1 from app_screens where stack = 'business_office' and screen in ('Accounts payable', 'Payment runs', 'Journal')),
            'Accounts payable, Payment runs and Journal stay on the website');
select t_ok((select p.prosecdef and pg_get_userbyid(p.proowner) = 'k12_app' from pg_proc p where p.oid = 'business_app_gate(text)'::regprocedure)
              and not (select prosecdef from pg_proc where oid = 'business_app_screen(text, text)'::regprocedure),
            'The gate runs as the app; the reader runs as the person, so every row comes through the website''s own row security');
select t_ok((select bool_and(coalesce(array_to_string(p.proconfig, ',') like '%search_path=public%', false)) from pg_proc p
              where p.pronamespace = 'public'::regnamespace and p.proname like 'business\_app\_%')
              and (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname like 'business\_app\_%') >= 4,
            'The functions behind the Business and Finance screens on the phone each set their search path');
select t_ok(has_function_privilege('authenticated', 'business_app_screen(text, text)', 'execute') and has_function_privilege('authenticated', 'business_app_gate(text)', 'execute')
              and not has_function_privilege('anon', 'business_app_screen(text, text)', 'execute') and not has_function_privilege('anon', 'business_app_gate(text)', 'execute'),
            'and only signed-in people may call them');
select t_ok(not exists (select 1 from core_providers where fn::text like 'business\_app\_%'), 'Nothing new is offered to Siri');
set role authenticated;

-- ===================================================================== The Finance chief
select bo6_as('bo_finance_chief');
insert into bo6_seen values ('chief', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'chief') = bo6_expect(true), 'The Finance chief gets every Business and Finance screen');
select t_ok(bo6_screens_by_rule() = (select screens from bo6_seen where persona = 'chief'), 'and the screens'' own rule gives the same list as the Areas list');
select bo6_read_all('bo_finance_chief');
select t_ok((select bool_and(allowed) from bo6_reads where persona = 'bo_finance_chief'), 'and every one opens for them');
select t_ok(not exists (select 1 from bo6_reads r, jsonb_array_elements(r.body::jsonb -> 'sections') s, jsonb_array_elements(s -> 'rows') x
                         where r.persona = 'bo_finance_chief' and x ->> 'next' is null and x ->> 'status' is distinct from 'Sealed'
                           and r.screen not in ('Chart of accounts', 'General ledger', 'Financial statements', 'Payments by year', 'Board report', 'Next year''s budget',
                                                'Working papers', 'Switching over', 'Receipts', 'Activity funds', 'Investments', 'Inventory')),
            'Each record on a screen with steps says where its next step happens');
select t_ok((select bool_and(r.body::jsonb ->> 'next' is not null) from bo6_reads r where r.persona = 'bo_finance_chief'),
            'and every screen says where its steps are taken');
select t_ok((select count(*) from jsonb_array_elements(business_app_screen('Overview') -> 'sections' -> 0 -> 'rows')) = (select count(*) from needs_me()),
            'The Overview lists exactly what needs_me() says waits on them');
select t_ok((select bool_and(x ->> 'next' like 'Waiting on you: % on the K12 Stack website.' and x ->> 'todo' is null)
               from jsonb_array_elements(business_app_screen('Overview') -> 'sections' -> 0 -> 'rows') x),
            'and every one of the chief''s is a Business and Finance step, taken on the website');
select t_ok((select bool_and(x ->> 'next' like 'Next step: the % approver approves it, with Face ID on their phone or on the K12 Stack website.' and x ->> 'todo' is null)
               from jsonb_array_elements(business_app_screen('Requisitions') -> 'sections' -> 0 -> 'rows') x where x ->> 'status' = 'Pending approval'),
            'A requisition waiting on a department says whose approval it waits for');
select t_ok(jsonb_array_length(business_app_screen('Bank accounts') -> 'sections' -> 0 -> 'rows') = 2
              and (select bool_and(x -> 'facts' @> '[["Account number", "On the website only"]]') from jsonb_array_elements(business_app_screen('Bank accounts') -> 'sections' -> 0 -> 'rows') x),
            'Bank accounts shows each account''s name and cash, and says its number is on the website only');
select t_ok((select bool_and(x ->> 'next' is not null) from jsonb_array_elements(business_app_screen('Vendors') -> 'sections' -> 0 -> 'rows') x)
              and (select bool_and(x -> 'facts' @> '[["Bank details", "On the website only"]]') from jsonb_array_elements(business_app_screen('Vendors') -> 'sections' -> 0 -> 'rows') x),
            'Vendors never shows bank details, and says they are on the website');
select t_ok(not exists (select 1 from bo6_reads where persona = 'bo_finance_chief' and bo6_has_secret(body)),
            'No read of theirs returns a bank account or routing number, a card number or a tax id, not even the last four digits');

-- ===================================================================== The superintendent, who reads everything
select bo6_as('supt_business_office');
insert into bo6_seen values ('supt', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'supt') = bo6_expect(true), 'The superintendent gets every screen');
select bo6_read_all('supt_business_office');
select t_ok((select bool_and(allowed) from bo6_reads where persona = 'supt_business_office'), 'and each opens');
select t_ok(not exists (select 1 from bo6_reads where persona = 'supt_business_office' and bo6_has_secret(body)),
            'with no bank, card or tax id digits in any of them');

-- ===================================================================== Accounts Payable
select bo6_as('bo_ap_manager');
insert into bo6_seen values ('ap_manager', bo6_screens_by_rule());
select t_ok((select screens from bo6_seen where persona = 'ap_manager') = bo6_expect(true), 'The AP Manager gets every screen');
create temp table bo6_ap_cards as select business_app_screen('Cards and travel') r;
select t_ok((select x ->> 'todo' = 'finance.expense_reports|ER-DEMO-1' and x ->> 'next' = 'Waiting on you: approve it in Waiting on you.'
               from bo6_ap_cards, jsonb_array_elements(r -> 'sections' -> 0 -> 'rows') x where x ->> 'id' = 'ER-DEMO-1'),
            'Their clerk''s expense report waits on them, and points to their Face ID approval in Waiting on you');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') i
                     where i ->> 'source' || '|' || (i ->> 'key') = 'finance.expense_reports|ER-DEMO-1'),
            'and that to-do is the one Waiting on you lists for them');
select t_ok(not exists (select 1 from bo6_ap_cards, jsonb_array_elements(r -> 'sections') s, jsonb_array_elements(s -> 'rows') x
                         where x ? 'todo' and x ->> 'id' <> 'ER-DEMO-1'),
            'Nothing else on the screen claims a Face ID step');

select bo6_as('bo_ap_clerk');
insert into bo6_seen values ('ap_clerk', bo6_screens_by_rule());
select t_ok((select screens from bo6_seen where persona = 'ap_clerk') = bo6_expect(true), 'The AP Clerk gets every screen');
select bo6_read_all('bo_ap_clerk');
select t_ok((select bool_and(allowed) from bo6_reads where persona = 'bo_ap_clerk'), 'and each opens');
select t_ok((select x ->> 'next' = 'Next step: the traveler''s supervisor approves it, with Face ID on their phone or on the K12 Stack website.' and not x ? 'todo'
               from jsonb_array_elements(business_app_screen('Cards and travel') -> 'sections' -> 0 -> 'rows') x where x ->> 'id' = 'ER-DEMO-1'),
            'Their own expense report says it waits on their supervisor, and offers them nothing to approve');
select t_ok(not exists (select 1 from bo6_reads where persona = 'bo_ap_clerk' and bo6_has_secret(body)), 'with no bank, card or tax id digits anywhere');

-- ===================================================================== Purchasing
select bo6_as('pur_buyer');
insert into bo6_seen values ('buyer', bo6_screens_by_rule());
select t_ok((select screens from bo6_seen where persona = 'buyer') = bo6_expect(true), 'The Buyer gets every screen');
create temp table bo6_buyer_proc as select business_app_screen('Procurements') r;
select t_ok((select x ->> 'id' = 'SOL-DEMO-1' and x -> 'facts' @> '[["Responses", "2"]]' and x ->> 'next' like 'Responses are due %'
               from bo6_buyer_proc, jsonb_array_elements(r -> 'sections' -> 0 -> 'rows') x),
            'Procurements shows the open procurement with its two responses and when they are due');
select bo6_as('pur_manager');
insert into bo6_seen values ('pur_manager', bo6_screens_by_rule());
select t_ok((select screens from bo6_seen where persona = 'pur_manager') = bo6_expect(true), 'The Purchasing Manager gets every screen');
select t_ok((select x ->> 'status' = 'Requested' and x ->> 'next' like 'Next step: %on the K12 Stack website.'
               from jsonb_array_elements(business_app_screen('Cards and travel') -> 'sections' -> 1 -> 'rows') x where x ->> 'id' = 'TR-DEMO-1'),
            'Their conference trip says who approves it, on the website');

select bo6_as('pur_requester');
insert into bo6_seen values ('requester', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'requester') = '{}',
            'The campus requester gets no Business and Finance screen, as the website''s menu shows them none');
select bo6_read_all('pur_requester');
select t_ok((select bool_and(not allowed and body::jsonb ->> 'reason' like '% Ask the Business Office if your work needs %') from bo6_reads where persona = 'pur_requester'),
            'and every read refuses them with a plain reason');

-- ===================================================================== Payroll: the open screens only
select bo6_as('pay_director');
insert into bo6_seen values ('payroll', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'payroll') = bo6_expect(false),
            'The Director of Payroll gets the open screens, not the ledger side');
select bo6_read_all('pay_director');
select t_ok((select bool_and(allowed = not a.finance) from bo6_reads r join bo6_all a using (screen) where r.persona = 'pay_director'),
            'and exactly those open; the ledger side refuses them');
select t_ok((select bool_and(body::jsonb ->> 'reason' = 'This screen is for Accounts Payable and Purchasing. Ask the Business Office if your work needs it.')
               from bo6_reads r join bo6_all a using (screen) where r.persona = 'pay_director' and a.finance),
            'with a plain reason');
select t_ok((select x ->> 'next' = 'Next step: the traveler''s supervisor approves it, with Face ID on their phone or on the K12 Stack website.'
               from jsonb_array_elements(business_app_screen('Cards and travel') -> 'sections' -> 0 -> 'rows') x where x ->> 'id' = 'ER-DEMO-1')
              is not true,
            'The website''s row security still decides the rows: someone else''s expense report is not theirs to see');
select bo6_as('pay_specialist');
insert into bo6_seen values ('pay_specialist', bo6_screens_by_rule());
select t_ok((select screens from bo6_seen where persona = 'pay_specialist') = bo6_expect(false), 'and so does the Payroll Specialist');

-- ===================================================================== The demo's records
select bo6_as('bo_finance_chief');
select t_ok((select x ->> 'id' = 'TITLE-I-DEMO' and jsonb_array_length(x -> 'lines') = 3
               from jsonb_array_elements(business_app_screen('Grants') -> 'sections' -> 0 -> 'rows') x),
            'Grants shows the Title I award with its budget by object');
select t_ok((select x ->> 'value' = '$11,600,000.00' and x ->> 'next' like 'Next payment $232,000.00 on %'
               from jsonb_array_elements(business_app_screen('Debt') -> 'sections' -> 0 -> 'rows') x where x ->> 'id' = 'BOND-DEMO-2023'),
            'Debt shows what is still owed on the bond series and the next payment');
select t_ok(jsonb_array_length(business_app_screen('Activity funds') -> 'sections' -> 0 -> 'rows') = 2
              and (select x ->> 'value' = '$790.00' from jsonb_array_elements(business_app_screen('Activity funds') -> 'sections' -> 1 -> 'rows') x where x ->> 'id' = 'ACT-RBE-LIB'),
            'Activity funds shows the second count and the purchase waiting, and the library fund''s balance');
select t_ok((select array_agg(x ->> 'status' order by x ->> 'status') from jsonb_array_elements(business_app_screen('Capital assets') -> 'sections' -> 0 -> 'rows') x)
              = array['Active', 'Proposed'],
            'Capital assets shows the chiller on the register and the generator proposed');
select t_ok(jsonb_array_length(business_app_screen('Leases') -> 'sections' -> 0 -> 'rows') = 2, 'Leases shows the copier lease and the subscription');

-- ===================================================================== People the stack isn't for
select bo6_as('hr_employee');
insert into bo6_seen values ('teacher', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'teacher') = '{}', 'A teacher gets no Business and Finance screen');
select bo6_read_all('hr_employee');
select t_ok((select bool_and(not allowed) from bo6_reads where persona = 'hr_employee'), 'and every read refuses them');
select t_ok((select bool_and(body::jsonb -> 'sections' is null and body::jsonb -> 'tiles' is null) from bo6_reads where persona = 'hr_employee'),
            'with nothing of the screen in the answer');

select bo6_as('wo_director');
insert into bo6_seen values ('director', bo6_screens());
select t_ok((select screens from bo6_seen where persona = 'director') = '{}', 'A director outside Business and Finance gets none either');
select bo6_read_all('wo_director');
select t_ok((select bool_and(not allowed) from bo6_reads where persona = 'wo_director'), 'and every read refuses them');

select t_ok(not t_allowed(business_app_screen('Accounts payable')) and not t_allowed(business_app_screen('Journal')) and not t_allowed(business_app_screen('Payroll')),
            'The screens kept on the website, and Payroll''s own, are not answered here');

-- ===================================================================== Not signed in
select set_config('request.jwt.claim.sub', '', false);
select t_ok(not t_allowed(business_app_screen('Overview')) and business_app_screen('Overview') -> 'sections' is null,
            'Nobody signed in reads a screen');
select t_ok(jsonb_array_length(my_app_areas()) = 0, 'and sees no screen');
reset role;
