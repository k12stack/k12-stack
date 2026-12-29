-- 0841: the budget book, the public budget page that stays off until the finance chief publishes it, and the Board's monthly page.
-- Run: core/tests/run.sh stacks/finance/tests/budget_book_demo.test.sql
\i supabase/seed/demo.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fc', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql security definer as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fc", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fc', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.scr(p_screen text, p_ref text default null, p_web boolean default true) returns jsonb language sql as $$ select shared_screen('business_office', p_screen, p_ref, null, p_web) $$;
create function pg_temp.calls(j jsonb) returns text language sql as $$ select coalesce(string_agg(a ->> 'call', ',' order by a ->> 'call'), '') from jsonb_array_elements(j -> 'actions') a $$;
select id as v from budget_versions where kind = 'Working' \gset

-- ===== The book adds up to the budget =====
set role authenticated;
select pg_temp.as_('pur_requester');
select t_ok(not t_allowed(budget_book(:'v')) and not t_allowed(budget_book_lines(:'v')), 'Someone outside finance does not open the book or its lines');
select pg_temp.as_('bo_ap_manager');
select budget_book(:'v') as b \gset
reset role;
select t_ok((:'b'::jsonb ->> 'money_out')::numeric = (select sum(amount) from budget_version_lines where version = :'v'), 'Money out is every line of the version');
select t_ok((select bool_and((select sum((x ->> 'next')::numeric) from jsonb_array_elements(:'b'::jsonb -> k) x) = (:'b'::jsonb ->> 'money_out')::numeric) from unnest(array['functions', 'objects', 'places']) k), 'By function, kind of cost and campus, each adds up to the same');
select t_ok((:'b'::jsonb ->> 'last_out')::numeric = (select sum(amount) from budget_lines where fiscal_year = fiscal_year()), 'and is set beside this year''s budget');
select t_ok((select sum((s ->> 'filled')::int + (s ->> 'vacant')::int) from jsonb_array_elements(:'b'::jsonb -> 'staff') s) = (select count(*) from position_budget where status in ('Filled', 'Vacant') and account is not null), 'Positions are counted by what they do');
select t_ok(not exists (select 1 from people p where p.full_name ~ ' ' and :'b' like '%' || p.full_name || '%') and :'b' !~ 'annual_rate|PROP-', 'No one''s name, pay or position number is in it');
-- Revenue counts apart from spending
insert into budget_version_lines (version, account, organization, amount, starting) values (:'v', (select id from records where kind = 'account_code' and key = 'LOCAL'), '999', 3000000, 0);
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select t_ok((budget_book(:'v') ->> 'money_in')::numeric = 3000000 and (budget_book(:'v') ->> 'money_out')::numeric = (:'b'::jsonb ->> 'money_out')::numeric, 'Money coming in is kept apart from money going out');
select t_ok(jsonb_array_length(budget_book_lines(:'v') -> 'rows') = (select count(*) from budget_version_lines where version = :'v'), 'The spreadsheet has every line');

-- ===== Publishing is the finance chief's, and never a working budget =====
select t_ok(t_allowed(save_budget_words(:'v', 'Class sizes stay the same.', 'Supplies went up.')) and pg_temp.scr('Budget book')::text like '%Class sizes stay the same.%', 'Finance writes the front page');
select t_ok(pg_temp.calls(pg_temp.scr('Budget book')) = 'save_budget_words' and not t_allowed(publish_budget_book(:'v')), 'A manager does not publish, and is not offered it');
select pg_temp.as_('bo_finance_chief');
select t_ok((publish_budget_book(:'v') ->> 'reason') like 'A working budget is not published%', 'The chief does not publish a working budget');
reset role;
set role anon;
select t_ok(public_budget('demo') = '{"found": true, "open": false}' and public_budget('nowhere') = '{"found": false}', 'Until then the public page is off');
reset role;
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select propose_budget(:'v') ->> 'id' as p \gset
select t_ok(t_allowed(save_budget_words(:'p', 'Class sizes stay the same.')) and not t_allowed(publish_budget_book(:'p')), 'Nor does a manager publish a proposed one');
select pg_temp.as_('bo_finance_chief');
select t_ok(pg_temp.calls(pg_temp.scr('Budget book', :'p')) like '%publish_budget_book%' and pg_temp.calls(pg_temp.scr('Budget book', :'p', false)) = '', 'The chief is offered it on the website; the phone only shows');
select t_ok(t_allowed(publish_budget_book(:'p')), 'and publishes');
reset role;
set role anon;
select public_budget('demo') as w \gset
select t_ok((:'w'::jsonb ->> 'open')::boolean and :'w'::jsonb #>> '{book,kind}' = 'Proposed' and :'w'::jsonb #>> '{book,opening}' = 'Class sizes stay the same.' and not (:'w'::jsonb -> 'book') ? 'version', 'Anyone reads it, and it says it is proposed');
select t_ok(public_board_screen('demo', 'Budget') ->> 'intro' like 'The proposed budget. The Board has not adopted it.%' and jsonb_array_length(public_board_screen('demo', 'Budget') -> 'sections') = 7, 'The phone''s district pages draw the same copy');
select t_ok((select (p ->> 'open')::boolean from jsonb_array_elements(public_portals('demo') -> 'portals') p where p ->> 'key' = 'budget'), 'The district''s front page links to it');
do $$ begin perform 1 from budget_publications; raise exception 'open'; exception when insufficient_privilege then perform t_ok(true, 'The table itself is not public'); end $$;
reset role;

-- ===== The public copy stays still =====
update budget_version_lines set amount = amount + 777 where version = :'p' and account = (select id from records where kind = 'account_code' and key = 'UTIL');
select t_ok(public_budget('demo') -> 'book' = :'w'::jsonb -> 'book', 'A change to the budget does not change the public copy');
set role authenticated;
select pg_temp.as_('bo_finance_chief');
select t_ok(pg_temp.scr('Budget book', :'p') ->> 'note' like '%the figures have changed since%' and pg_temp.calls(pg_temp.scr('Budget book', :'p')) like 'publish_budget_book%', 'The screen says so, and offers the newer figures');
select t_ok(t_allowed(publish_budget_book(:'p')), 'Published again');
reset role;
select t_ok((select count(*) = 2 and count(*) filter (where ended_at is null) = 1 from budget_publications), 'one copy is up, and the first is kept');
select id as pub from budget_publications where ended_at is null \gset
set role authenticated;
select pg_temp.as_('bo_ap_manager');
select t_ok(not t_allowed(take_down_budget_book(:'pub')), 'A manager does not take it down');
select pg_temp.as_('bo_finance_chief');
select t_ok(t_allowed(take_down_budget_book(:'pub')) and not t_allowed(take_down_budget_book(:'pub')), 'The chief does, once');
select t_ok(public_budget('demo') ->> 'open' = 'false', 'and the page is off again');

-- ===== The Board's page =====
select pg_temp.scr('Monthly picture') as m \gset
reset role;
select t_ok(:'m'::jsonb ->> 'allowed' = 'true' and :'m'::jsonb #>> '{picture,month}' = (date_trunc('month', (now() at time zone _tz())::date) - interval '1 month')::date::text, 'It opens on the month that ended last');
select t_ok((:'m'::jsonb #>> '{picture,spent}')::numeric = (select sum(actual) from budget_to_actual((:'m'::jsonb #>> '{picture,fiscal_year}')::int, (:'m'::jsonb #>> '{picture,through}')::date)), 'What is spent is the ledger''s own figure');
select t_ok((select sum((x ->> 'spent')::numeric) from jsonb_array_elements(:'m'::jsonb #> '{picture,months}') x) = (:'m'::jsonb #>> '{picture,spent}')::numeric, 'and the months add up to it');
set role authenticated;
select pg_temp.as_('pur_requester');
select t_ok(pg_temp.scr('Monthly picture') ->> 'allowed' = 'false' and pg_temp.scr('Budget book') ->> 'allowed' = 'false', 'Someone outside finance opens neither');
select pg_temp.as_('supt_business_office');
select t_ok(pg_temp.scr('Monthly picture') ->> 'allowed' = 'true' and pg_temp.scr('Monthly picture', '2199-01') ->> 'note' like '%no longer here%', 'The superintendent reads it, and a month that is not here opens the last one');
reset role;
