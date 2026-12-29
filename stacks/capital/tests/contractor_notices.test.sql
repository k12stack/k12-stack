-- Notices between Construction and contractors (0806). Run: core/tests/run.sh stacks/capital/tests/contractor_notices.test.sql
\set CFO  '00000000-0000-0000-0000-000000000003'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set RITA '00000000-0000-0000-0000-000000000016'
\set CARA '00000000-0000-0000-0000-000000000018'
\set DAN  '00000000-0000-0000-0000-000000000019'
insert into auth.users (id, email, email_confirmed_at) values (md5('c1')::uuid, 'marisol@builders.example', now()), (md5('c2')::uuid, 'owen@builders.example', now()), (md5('c3')::uuid, 'other@sitework.example', now());
create function cn_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false), set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function cn_con(p text) returns void language sql security definer as $$ select set_config('request.jwt.claim.sub', md5(p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5(p)::uuid, 'role', 'authenticated', 'email', (select email from auth.users where id = md5(p)::uuid))::text, false), set_config('k12.org', '', false); select null::void $$;
create function cn_mail(p_kind text, p_to text, p_like text) returns bigint language sql security definer set search_path = public as $$ select count(*) from email_outbox where kind = 'capital:' || p_kind and to_email like p_to and subject || E'\n' || body like p_like $$;
create function cn_told(p uuid, p_like text) returns bigint language sql security definer set search_path = public as $$ select count(*) from notifications where person = p and topic = 'capital.contractor_sent' and title || E'\n' || body like p_like $$;
grant execute on function cn_as(text), cn_con(text), cn_mail(text, text, text), cn_told(uuid, text) to authenticated;
select slug as d from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset
update settings set value = 'true' where key = 'contractor_portal';
update settings set value = to_jsonb('Test terms only. This sign-in is for you alone, for your own contract.'::text) where key = 'contractor_terms';
set role authenticated;
select cn_as(:'RAY');
select save_record('account_code', 'BOND-A', '616-81-6629.00-999 bond, Proposition A', '{"fasrg":{"fund":"616","function":"81","object":"6629","sub":"00","org":"999","pic":"99"}}');
select cn_as(:'CFO');
select set_budget('BOND-A', 50000000);
select cn_as(:'PIA');
select save_vendor('V-BUILDCO', 'Gulf Coast Builders (synthetic)', true, true, 'Construction manager at risk');
select save_vendor('V-SITE', 'Brazos Sitework (synthetic)', true, true, 'Competitive sealed proposals');
select save_contract('K-CMAR-1', 'V-BUILDCO', 'CMAR GMP', 'Construction manager at risk', 3000000, current_date - 30, current_date + 700, 'MIN-2026-10-12 item 9');
select save_contract('K-SITE-2', 'V-SITE', 'Site utilities', 'Competitive sealed proposals', 1200000, current_date - 30, current_date + 400, 'MIN-2026-10-12 item 10');
select cn_as(:'DAN');
select save_capital_program('2023-BOND', '2023 Bond (synthetic)', 'Bond', 'Order calling the election, MIN-2023-02-13 item 4', '2023-05-06');
select save_funding_source('2023-A', '2023-BOND', 'Proposition A', 'Bond proposition', 100000000, 'Schools and renovations', 'BOND-A');
select (save_capital_project('2023-BOND', 'Riverbend Elementary renovation', 'RBE', 'Construction manager at risk', :'CARA', current_date, current_date + 600)) ->> 'id' as cp \gset
select set_project_budget(:'cp', '02-100', '2023-A', 4000000, 'GMP budget');
select set_project_budget(:'cp', '02-200', '2023-A', 1000000, 'Site utilities');
select (register_construction_contract(:'cp', 'K-CMAR-1', 'Construction', 2000000, 5, '02-100', '2023-A')) ->> 'id' as cc \gset
select (register_construction_contract(:'cp', 'K-SITE-2', 'Construction', 900000, 10, '02-200', '2023-A')) ->> 'id' as cc2 \gset
select cn_as(:'CARA');
select save_schedule_of_values(:'cc', '[{"description":"General conditions","value":500000},{"description":"Structure","value":1500000}]');
select t_ok(t_allowed(invite_contractor(:'cc', 'Marisol Trent', 'marisol@builders.example', current_date + 200)) and t_allowed(invite_contractor(:'cc', 'Owen Pike', 'owen@builders.example', current_date + 200)) and t_allowed(invite_contractor(:'cc2', 'Lena Cho', 'other@sitework.example', current_date + 200)), 'Two people at one firm, one at another');
select cn_con('c1');
select link_contractor_account(:'d'), accept_contractor_terms(:'d');

-- ===== what a contractor sends reaches the project manager =====
select contractor_ask(:'d', :'cc', 'Beam at grid C', 'Which size?') ->> 'id' as q \gset
select contractor_send_submittal(:'d', :'cc', 'Roof hatch', '07 72 00') ->> 'id' as s \gset
reset role; select id as l1 from sov_lines where cc = :'cc' order by line_no limit 1 \gset
set role authenticated;
select cn_con('c1');
select contractor_send_pay_app(:'d', :'cc', current_date, format('[{"sov_line":%s,"this_period":"100000","stored":"0"}]', :'l1')::jsonb) ->> 'id' as pa \gset
select t_ok(cn_told(:'CARA', 'Gulf Coast Builders%sent a question%Beam at grid C%Riverbend Elementary renovation%') = 1 and cn_told(:'CARA', '%sent a submittal%Roof hatch%') = 1 and cn_told(:'CARA', '%sent a pay application%$95,000.00%') = 1, 'The project manager is told of each, once');
select t_ok(cn_told(:'DAN', '%') = 0 and cn_told(:'RITA', '%') = 0, 'and nobody else is');

-- ===== what the district decides reaches the person who sent it =====
select cn_as(:'CARA');
select t_ok(t_allowed(answer_rfi(:'q', 'W12 by 26.')) and cn_mail('question', 'marisol@%', 'Answered: Beam at grid C%Sign in to read the answer.%') = 1 and cn_mail('question', '%', '%') = 1, 'An answered question emails the person who asked, and only them');
select t_ok(cn_mail('question', '%', '%W12 by 26%') = 0, 'The answer itself stays behind the sign-in');
select t_ok(t_allowed(answer_rfi(:'q', 'W12 by 26.')) and cn_mail('question', '%', '%') = 1, 'Saving the same answer again sends nothing');
select t_ok(t_allowed(answer_rfi(:'q', 'W14 by 30. The first answer was wrong.')) and cn_mail('question', '%', '%') = 2, 'A changed answer is told');
select t_ok(t_allowed(answer_rfi(:'q', null, true)) and cn_mail('question', '%', '%') = 2, 'and closing one already answered is not');
select t_ok(t_allowed(review_submittal(:'s', 'Revise and resubmit', 'Show the curb.')) and cn_mail('submittal', 'marisol@%', 'Revise and resubmit: Roof hatch%send it again%') = 1, 'A submittal sent back is told');
select cn_con('c1');
select t_ok(t_allowed(contractor_send_submittal(:'d', :'cc', null, null, :'s', 'Curb added')) and cn_told(:'CARA', '%sent a submittal again%Roof hatch%') = 1, 'Sent again, the project manager is told again');
select cn_as(:'CARA');
select t_ok(t_allowed(review_submittal(:'s', 'Approved')) and cn_mail('submittal', 'marisol@%', 'Approved: Roof hatch%') = 1, 'and the approval is told');
select t_ok(t_allowed(return_pay_app(:'pa', 'Bill general conditions by the month.')) and cn_mail('pay_app', 'marisol@%', 'Sent back: pay application 1%What to fix: Bill general conditions by the month.%') = 1, 'A returned pay application says what to fix');
select cn_con('c1');
select contractor_send_pay_app(:'d', :'cc', current_date, format('[{"sov_line":%s,"this_period":"50000","stored":"0"}]', :'l1')::jsonb) ->> 'id' as pa2 \gset
select cn_as(:'CARA');
select t_ok(t_allowed(certify_pay_app(:'pa2')) and cn_mail('pay_app', '%', '%pay application 2%') = 0, 'Certifying is a step inside the district, so it tells nobody outside');
select cn_as(:'DAN');
select t_ok(t_allowed(approve_pay_app(:'pa2')) and cn_mail('pay_app', 'marisol@%', 'Approved: pay application 2%$47,500.00%') = 1, 'An approved one is told, with its amount');
reset role;
select t_ok((select bool_and(link like '%/#/d/%/contractor?t=%&c=' || :'cc') and count(distinct link) = 3 from email_outbox where kind in ('capital:question', 'capital:submittal', 'capital:pay_app')), 'Each link opens the right page of that contract');
set role authenticated;

-- ===== a change order: everyone at that firm, nobody at another =====
select cn_as(:'CARA');
select submit_change_order(:'cc', 'Unsuitable soils', 'Unforeseen condition', 30000, 10) ->> 'id' as co \gset
select submit_change_order(:'cc', 'Gold faucets', 'Owner request', 5000) ->> 'id' as co2 \gset
select cn_as(:'DAN');
select t_ok(t_allowed(approve_change_order(:'co')) and cn_mail('change_order', 'marisol@%', '%approved change order 1, Unsuitable soils. It adds $30,000.00 and adds 10 days.%') = 1 and cn_mail('change_order', 'owen@%', '%') = 1 and cn_mail('change_order', '%sitework%', '%') = 0, 'An approved change order reaches everyone at that firm, and no other firm');
select t_ok(t_allowed(reject_change_order(:'co2', 'Out of scope, and the superintendent said no')) and cn_mail('change_order', 'marisol@%', '%did not approve change order 2, Gold faucets%') = 1 and cn_mail('change_order', '%', '%superintendent said%') = 0, 'A rejected one says so, without the note staff wrote for themselves');
select t_ok(project_paper_files() -> 'told' ->> ('change_order:' || :'co') like 'Emailed marisol@builders.example, owen@builders.example on %', 'Staff see who was emailed');
select t_ok(jsonb_path_exists(capital_app_rfis(), '$.submittals[*].told ? (@ like_regex "^Emailed marisol")') and capital_app_pay_apps()::text like '%"told": "Emailed marisol%' and capital_app_change_orders()::text like '%"told": "Emailed marisol%', 'and so does the phone');
select cn_as(:'RITA');
select t_ok(not t_allowed(project_paper_files()), 'Someone outside Construction does not');

-- ===== access ended, sign-in off, the setting, no manager, and the demo =====
reset role;
update contractor_people set ended_at = now() where email = 'marisol@builders.example';
set role authenticated;
select cn_as(:'CARA');
select save_rfi(:'cp', 'Door swing', 'Left or right?', null, 'District', :'cc') ->> 'id' as q2 \gset
select t_ok(t_allowed(answer_rfi(:'q2', 'Left.')) and cn_mail('question', 'owen@%', '%Door swing%') = 1 and cn_mail('question', 'marisol@%', '%Door swing%') = 0, 'When one person''s access has ended, whoever still has it at the firm is told');
reset role;
update settings set value = 'false' where key = 'capital_notices_on';
set role authenticated;
select cn_as(:'CARA');
select save_rfi(:'cp', 'Paint', 'Which white?', null, 'District', :'cc') ->> 'id' as q3 \gset
select t_ok(t_allowed(answer_rfi(:'q3', 'The warm one.')) and cn_mail('question', '%', '%Paint%') = 0, 'Turned off, nothing is sent');
reset role;
insert into contractor_people (cc, email, name, ends_on, auth_user_id, terms_hash) select :'cc', 'owen2@builders.example', 'Owen Again', current_date + 9, md5('c2')::uuid, _contractor_hash() from (select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true)) x;
set role authenticated;
select cn_con('c2');
select t_ok(t_allowed(contractor_ask(:'d', :'cc', 'Quiet question', 'Anyone?')) and cn_told(:'CARA', '%Quiet question%') = 0, 'and staff aren''t told either, though it is on their list');
reset role;
update settings set value = 'true' where key = 'capital_notices_on';
update capital_projects set manager = null;
set role authenticated;
select cn_con('c2');
select t_ok(t_allowed(contractor_ask(:'d', :'cc', 'Loud question', 'Anyone?')) and cn_told(:'DAN', '%Loud question%') = 1, 'A project with no manager tells whoever may certify');
reset role;
update settings set value = 'false' where key = 'contractor_portal';
set role authenticated;
select cn_as(:'CARA');
select save_rfi(:'cp', 'Handles', 'Which?', null, 'District', :'cc') ->> 'id' as q4 \gset
select t_ok(t_allowed(answer_rfi(:'q4', 'Levers.')) and cn_mail('question', '%', '%Handles%') = 0, 'With contractor sign-in off nothing goes: the link would open nothing');
reset role;
update settings set value = 'true' where key = 'contractor_portal';
update organizations set kind = 'demo' where id = 'a0000000-0000-0000-0000-000000000001';
set role authenticated;
select cn_as(:'CARA');
select save_rfi(:'cp', 'Hinges', 'Which?', null, 'District', :'cc') ->> 'id' as q5 \gset
select t_ok(t_allowed(answer_rfi(:'q5', 'Brass.')) and project_paper_files() #>> array['told', 'question:' || :'q5'] is null, 'In a demo district the same act');
select t_ok(project_paper_files() #>> array['told', 'question:' || :'q5'] like 'Not emailed: Demo districts%', 'stores the email as skipped, and staff see that');
reset role;
select t_ok((select bool_and(status = 'Skipped') and count(*) = 2 from email_outbox where kind = 'capital:question' and subject like '%Hinges%'), 'It is on file and never sent');
