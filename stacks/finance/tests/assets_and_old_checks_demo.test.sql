-- Depreciation, one asset list and old checks (0369, 0370): the lives are the district's, the entry is posted by a second
-- person, the lists are compared and not changed, and each office sees only its own checks.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_assets_checks.sql
\i supabase/seed/demo_assets_checks.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fe', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql security definer as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fe", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fe', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.tag(p text) returns uuid language sql security definer as $$ select asset from capital_assets where tag = p $$;
create function pg_temp.dep(p_fy int, p_tag text) returns jsonb language sql as $$ select x from jsonb_array_elements(depreciation_schedule(p_fy) -> 'rows') x where x ->> 'tag' = p_tag $$;
create function pg_temp.fast(p text) returns void language plpgsql security definer as $$ begin execute p; end $$;
create function pg_temp.mis(p_kind text) returns jsonb language sql as $$ select coalesce(jsonb_agg(x), '[]') from jsonb_array_elements(asset_mismatches() -> 'open') x where x ->> 'kind' = p_kind $$;

select t_ok((select count(*) = 7 from capital_assets where tag like 'FA-DEMO-%') and (select count(*) = 4 from payments where id like 'PMT-DEMO-OLD%') and (select count(*) = 3 from old_check_steps), 'The demo file loads twice and adds its rows once');
select t_ok(not exists (select 1 from asset_classes where org_id <> 'a0000000-0000-0000-0000-000000000001'), 'Only the demo has classes: K12 Stack ships none');
-- a ten-year, $12,000 asset with $2,000 left at the end, in service in October
insert into records (id, kind, key, name, owner_stack) values ('77770000-0000-0000-0000-000000000001', 'asset', 'T-1', 'Test unit', 'finance');
insert into capital_assets (asset, tag, cost, acquired_on, status, confirmed_by) values ('77770000-0000-0000-0000-000000000001', 'T-1', 12000, '2015-10-20', 'Active', (select person from demo_personas where key = 'bo_ap_clerk'));
set role authenticated;

-- ===== The classes =====
select pg_temp.as_('bo_ap_manager');
select t_ok(not t_allowed(save_asset_class('TEN', 'Ten years', 10, 0, 'DEP-EXP', 'DEP-ACC', 'Policy CFB')), 'Accounts Payable doesn''t set useful lives');
select pg_temp.as_('bo_finance_chief');
select t_ok(pg_temp.said(save_asset_class('TEN', 'Ten years', 10, 0, 'DEP-EXP', 'DEP-ACC', '')) like 'Say where the life comes from%', 'A life needs its source');
select t_ok(pg_temp.said(save_asset_class('TEN', 'Ten years', 10, 0, 'DEP-EXP', null, 'District policy')) like 'Choose two accounts%', 'and two accounts');
select t_ok(pg_temp.said(save_asset_class('TEN', 'Ten years', 10, 0, 'DEP-EXP', '616-1110', 'District policy')) like 'Both accounts must be in the same fund%', 'in one fund');
select t_ok(t_allowed(save_asset_class('TEN', 'Ten years', 10, 0, 'DEP-EXP', 'DEP-ACC', 'District policy')), 'The finance chief saves a class');

-- ===== The schedule =====
select pg_temp.as_('bo_ap_clerk');
select t_ok(not t_allowed(set_asset_depreciation(pg_temp.tag('T-1'), 'TEN')), 'A clerk doesn''t class an asset');
select pg_temp.as_('bo_ap_manager');
select t_ok(pg_temp.said(set_asset_depreciation(pg_temp.tag('T-1'), 'TEN', '2015-01-01')) like 'It can''t go into service before%', 'It isn''t in service before it is bought');
select t_ok(t_allowed(set_asset_depreciation(pg_temp.tag('T-1'), 'TEN', null, 2000)), 'A manager gives it a class and a salvage value');
select t_ok((pg_temp.dep(2016, 'T-1') ->> 'this_year')::numeric = 750, 'First year, October to June: nine months of $1,000');
select t_ok((pg_temp.dep(2017, 'T-1') ->> 'this_year')::numeric = 1000 and (pg_temp.dep(2017, 'T-1') ->> 'after')::numeric = 1750 and (pg_temp.dep(2017, 'T-1') ->> 'book')::numeric = 10250, 'then a whole year');
select t_ok((pg_temp.dep(2026, 'T-1') ->> 'this_year')::numeric = 250 and (pg_temp.dep(2026, 'T-1') ->> 'book')::numeric = 2000, 'The last year takes what is left, and it stops at the salvage value');
select t_ok((pg_temp.dep(2027, 'T-1') ->> 'this_year')::numeric = 0, 'and never goes below it');
select t_ok((select sum((pg_temp.dep(y, 'FA-DEMO-0005') ->> 'this_year')::numeric) from generate_series(2023, 2034) y) = 16650, 'A cost that doesn''t divide evenly still adds up to the cent');
select t_ok(pg_temp.dep(2026, 'LAND') is null and not exists (select 1 from jsonb_array_elements(depreciation_schedule(2026) -> 'rows') x where x ->> 'class' = 'LAND'), 'Land isn''t depreciated');
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(set_setting('depreciation_first_year', '"Half year"')) and (pg_temp.dep(2016, 'T-1') ->> 'this_year')::numeric = 500 and (pg_temp.dep(2026, 'T-1') ->> 'this_year')::numeric = 500, 'Half year: half in the first and half in the last');
select t_ok(t_allowed(set_setting('depreciation_first_year', '"By month"')), 'and back');

-- ===== The entry: proposed by one person, posted by another =====
select pg_temp.as_('bo_ap_manager');
select t_ok(pg_temp.said(propose_depreciation(fiscal_year() + 0)) like '%is proposed once the year is over.', 'A year that isn''t over isn''t proposed');
select t_ok((propose_depreciation(2026) ->> 'no_class')::int = 1, 'An asset with no class stops it');
select propose_depreciation(2026, true) as p \gset
select t_ok(t_allowed(:'p'), 'unless the person says to leave it out');
select t_ok((:'p'::jsonb ->> 'total')::numeric = (select sum((x ->> 'this_year')::numeric) from jsonb_array_elements(depreciation_schedule(2026) -> 'rows') x), 'The entry is the schedule''s total');
select t_ok((select status = 'Draft' and entry_date = '2026-06-30' from journal_entries where id = :'p'::jsonb ->> 'entry'), 'It is a draft, dated the last day of the year');
select t_ok(not t_allowed(post_journal_entry(:'p'::jsonb ->> 'entry')), 'Whoever proposed it can''t post it');
select t_ok(not t_allowed(propose_depreciation(2026, true)), 'and the year isn''t proposed twice');
select t_ok(not t_allowed(propose_depreciation(2025, true)), 'nor an earlier year after a later one');
select t_ok(not t_allowed(set_asset_depreciation(pg_temp.tag('T-1'), 'TECH')), 'An asset in an entry keeps its class');
select pg_temp.as_('bo_finance_chief');
select t_ok(not t_allowed(save_asset_class('TEN', 'Ten years', 12, 0, 'DEP-EXP', 'DEP-ACC', 'District policy')), 'and a class in an entry keeps its life');
select t_ok(t_allowed(post_journal_entry(:'p'::jsonb ->> 'entry')), 'The finance chief posts it');
select t_ok((depreciation_schedule(2026) #>> '{run,status}') = 'Posted' and (pg_temp.dep(2027, 'T-1') ->> 'posted_before')::numeric = 250, 'The schedule says so, and next year knows what is in the books');
select t_ok(t_allowed(reverse_journal_entry(:'p'::jsonb ->> 'entry', 'Wrong class on one asset')), 'Reversed');
select t_ok(depreciation_schedule(2026) -> 'run' = 'null'::jsonb, 'the year can be proposed again');
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(depreciation_schedule(2026)) and not t_allowed(propose_depreciation(2026, true)), 'A technician sees none of it');
select t_ok((select count(*) from depreciation_lines) = 0 and (select count(*) from asset_classes) = 0, 'in the tables either');

-- ===== One asset list =====
select t_ok(jsonb_array_length(asset_find('AHU-2') -> 'rows') = 1 and jsonb_array_length(asset_find('AHU-2') -> 'rows' -> 0 -> 'lists') = 2, 'A technician''s search finds the air handler once, with Finance''s tag and Maintenance''s record');
select t_ok((asset_find('Grade 4 cart') ->> 'total')::int >= 2 and asset_find()::text not like '%Student 1:1%', 'Technology''s devices are found, without who has them');
select t_ok(asset_find('100%') ->> 'total' = '0', 'A percent sign is only a percent sign');
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(asset_find('AHU-2')) and not t_allowed(asset_mismatches()), 'A teacher can''t search it');
select pg_temp.as_('bo_ap_manager');
select t_ok(pg_temp.mis('Maybe the same thing') -> 0 ->> 'says' like '%FA-DEMO-0006%DC-CORE-2%same serial number.', 'Two records with one serial number are listed');
select t_ok(pg_temp.mis('Disposed of, still in service') -> 0 ->> 'says' like 'Finance disposed of FA-DEMO-0007%Technology still lists it%', 'as is a disposed unit still in service');
select t_ok(pg_temp.mis('In two places') -> 0 ->> 'says' like '%Lakeview Middle%Riverbend Elementary%', 'and one counted at another campus');
select t_ok(pg_temp.mis('Only Finance has it')::text like '%FA-DEMO-0005%' and pg_temp.mis('Only Finance has it')::text not like '%FA-DEMO-0006%', 'and one nobody looks after');
select t_ok(pg_temp.mis('Not on the register') = '[]'::jsonb, 'Nothing is measured against a threshold the district hasn''t set');
select pg_temp.fast($$update settings set value = '15000' where key = 'capital_asset_threshold'$$);
select t_ok(pg_temp.mis('Not on the register')::text like '%DC-FW-1%', 'Once it is set, a costly item Finance doesn''t have is listed');
select t_ok(t_allowed(link_asset_record((pg_temp.mis('Maybe the same thing') -> 0 ->> 'asset')::uuid, 'Technology', (pg_temp.mis('Maybe the same thing') -> 0 ->> 'ref')::uuid)), 'A person says they are one thing');
select t_ok(pg_temp.mis('Maybe the same thing') = '[]'::jsonb and jsonb_array_length(asset_find('DC-CORE-2') -> 'rows' -> 0 -> 'lists') = 2, 'and the search shows it once');
select t_ok(not t_allowed(link_asset_record(pg_temp.tag('FA-DEMO-0005'), 'Technology', (pg_temp.mis('Disposed of, still in service') -> 0 ->> 'ref')::uuid)), 'A record tied to one asset isn''t tied to another');
select (pg_temp.mis('In two places') -> 0 ->> 'key') as mk \gset
select t_ok(not t_allowed(settle_asset_mismatch(:'mk', '')), 'Settling one takes a note');
select t_ok(t_allowed(settle_asset_mismatch(:'mk', 'Moved for the gym repairs until March')), 'A person settles it');
select t_ok(pg_temp.mis('In two places') = '[]'::jsonb and asset_mismatches() -> 'settled' -> 0 ->> 'note' like 'Moved%', 'and it leaves the list, with the note kept');
select pg_temp.as_('it_tech');
select t_ok(t_allowed(asset_mismatches()) and not t_allowed(settle_asset_mismatch('x', 'Looks fine to me')), 'Technology reads the list and doesn''t settle it');
reset role;
select t_ok((select count(*) from it_equipment where tag = 'DC-CORE-2' and status = 'Up') = 1 and (select owner_stack from records where key = 'AHU-2') = 'facilities', 'Neither Technology''s nor Maintenance''s records changed');
set role authenticated;

-- ===== Finance disposes of a device, and Technology hears =====
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(dispose_capital_asset(pg_temp.tag('FA-DEMO-0004'), current_date, 'Recycled', 'Board action of December 14, 2026')), 'Finance disposes of a Chromebook');
reset role;
select t_ok((select count(*) = 1 from it_tickets where title = 'Retire CB-RBE-0412: Finance disposed of it' and status = 'New'), 'Technology gets one ticket to wipe and retire it');
select t_ok((select data ->> 'status' from records where key = 'CB-RBE-0412') = 'In service', 'and changes its own record when that is done');
select t_ok(not exists (select 1 from event_inbox where status <> 'Handled'), 'No hand-off failed');
set role authenticated;

-- ===== Loading the register from a file =====
select pg_temp.as_('bo_ap_manager');
select t_ok((select count(*) from jsonb_array_elements(import_rows('capital_assets', '[{"tag": "L-1", "name": "Oven", "cost": "9000", "acquired_on": "2024-01-10", "class": "KITCHEN", "location_key": "RBE"}, {"tag": "L-2", "asset_number": "BLR-1", "cost": "96000", "acquired_on": "2001-10-15"}, {"tag": "L-3", "asset_number": "NOPE", "cost": "5", "acquired_on": "2001-10-15"}]', false, 'x.csv') -> 'results') x where (x ->> 'ok')::boolean) = 2, 'Two rows are ready, and one names an asset nobody has');
select t_ok(t_allowed(import_rows('capital_assets', '[{"tag": "L-1", "name": "Oven", "cost": "9000", "acquired_on": "2024-01-10", "class": "KITCHEN", "location_key": "RBE"}, {"tag": "L-2", "asset_number": "BLR-1", "cost": "96000", "acquired_on": "2001-10-15"}]', true, 'x.csv')), 'They load');
select t_ok((select count(*) = 2 from capital_assets where tag in ('L-1', 'L-2')) and pg_temp.tag('L-2') = (select id from records where key = 'BLR-1'), 'and the boiler stays one record');

-- ===== Old checks =====
select t_ok((select count(*) = 3 and bool_and(x ->> 'kind' = 'Vendor') from jsonb_array_elements(old_checks() -> 'open') x), 'Accounts Payable sees three old vendor checks and no payroll check');
select t_ok(old_checks() -> 'done' -> 0 ->> 'state' = 'Voided', 'and the one that was voided');
select t_ok(t_allowed(note_old_check('Vendor', 'PMT-DEMO-OLD3', 'Called', current_date, 'Spoke to the owner')), 'A call is recorded');
select t_ok((select x -> 'steps' -> 0 ->> 'step' = 'Called' and x ->> 'state' = 'Being followed up' from jsonb_array_elements(old_checks() -> 'open') x where x ->> 'id' = 'PMT-DEMO-OLD3'), 'beside the check');
select t_ok(not t_allowed(note_old_check('Vendor', 'PMT-DEMO-OLD3', 'Called', current_date + 1)), 'not in the future');
select t_ok(not t_allowed(note_old_check('Vendor', 'PMT-DEMO-OLD4', 'Called')), 'and not for a voided check');
select t_ok(pg_temp.said(note_old_check('Vendor', 'PMT-DEMO-OLD3', 'It was cashed', null, 'October statement')) like 'Someone else says a check was cashed%', 'Whoever released it can''t say it was cashed');
select t_ok(not t_allowed(note_old_check('Payroll', 'PC-DEMO-OLD', 'Called')), 'Accounts Payable doesn''t touch a payroll check');
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(note_old_check('Vendor', 'PMT-DEMO-OLD3', 'It was cashed', null, 'October statement')), 'Someone else can');
select t_ok((select count(*) = 2 from jsonb_array_elements(old_checks() -> 'open') x where x ->> 'kind' = 'Vendor'), 'and it leaves the list');
select pg_temp.as_('pay_specialist');
select t_ok((select count(*) = 1 and bool_and(x ->> 'kind' = 'Payroll') from jsonb_array_elements(old_checks() -> 'open') x), 'Payroll sees the payroll check and no vendor check');
select t_ok((select count(*) from old_check_steps) = 0, 'in the table either');
select t_ok(t_allowed(note_old_check('Payroll', 'PC-DEMO-OLD', 'Letter sent', null, 'Last address on file')), 'and records a letter');
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(old_checks()) and not t_allowed(unclaimed_property_draft()), 'A technician sees neither');
reset role;
insert into bank_statements (id, bank_account, statement_date, closing_balance) select 'BS-T', id, current_date, 0 from records where kind = 'bank_account' limit 1;
insert into bank_lines (statement, bank_account, posted_date, amount, reference) select 'BS-T', bank_account, current_date, -291.17, 'CHK 00910501' from bank_statements where id = 'BS-T';
set role authenticated;
select pg_temp.as_('pay_specialist');
select t_ok(old_checks() -> 'open' = '[]'::jsonb, 'A bank line with a payroll check''s number and amount clears it');

-- ===== The unclaimed property draft =====
select pg_temp.as_('bo_ap_manager');
select t_ok(unclaimed_property_draft() -> 'rows' = '[]'::jsonb and unclaimed_property_draft() ->> 'note' like 'UNVERIFIED — LEGAL REVIEW REQUIRED%', 'The draft is empty until the district enters a period counsel confirmed');
select t_ok(not t_allowed(set_setting('unclaimed_vendor_months', '12')), 'which Accounts Payable doesn''t set');
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(set_setting('unclaimed_vendor_months', '12')), 'The finance chief does');
select t_ok((select count(*) = 1 and bool_and(x ->> 'owner' like 'Lone Star%' and x ->> 'last_letter' is not null) from jsonb_array_elements(unclaimed_property_draft() -> 'rows') x), 'Then a check older than that is on it, with its last letter');
select t_ok(t_allowed(set_setting('old_check_days', '500')), 'The finance chief changes the number of days');
select t_ok(old_checks() -> 'open' = '[]'::jsonb, 'and the list follows');

-- ===== On the phone, to read =====
select t_ok(t_allowed(business_app_screen('Old checks')) and business_app_screen('Capital assets') -> 'tiles' -> 0 ->> 'label' = 'Depreciation, fiscal year ' || (fiscal_year() - 1), 'Old checks and the depreciation schedule are on the phone');
