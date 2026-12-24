-- Sealed bids (0481) on the demo district: off until the district turns them on; nobody at the district can read a bid, or see who
-- sent one, before two people open it after the deadline; a late bid is refused by the server's clock; a firm sees its own only.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_bids.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fd' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fd' || key)::uuid, key from demo_personas where person is not null;
insert into auth.users (id, email, email_confirmed_at) values (md5('c1')::uuid, 'bids@brightline.example', now()), (md5('c2')::uuid, 'new.firm@another.example', now()), (md5('c3')::uuid, 'not.confirmed@another.example', null);
update bid_firms set auth_user_id = md5('c1')::uuid where email = 'bids@brightline.example';
create function fd_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fd' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('fd' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_con(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5(p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5(p)::uuid, 'role', 'authenticated', 'email', (select email from auth.users where id = md5(p)::uuid))::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_find(j jsonb, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(j -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = p_title limit 1 $$;
create function fd_acts(j jsonb) returns text language sql as $$ select string_agg(a ->> 'id', ',' order by a ->> 'id') from jsonb_array_elements(j -> 'actions') a $$;
create function fd_shut(p_sql text) returns boolean language plpgsql as $$ declare j jsonb; begin execute p_sql into j; return not coalesce((j ->> 'allowed')::boolean, false); exception when others then return true; end $$;
alter function fd_con(text) security definer;
create function fd_s(p_ref text default null, p_web boolean default true) returns jsonb language sql as $$ select shared_screen('business_office', 'Sealed bids', p_ref, null, p_web) $$;
create function fd_env(p_sol text, p_firm text) returns bid_envelopes language sql security definer as $$ select e from bid_envelopes e join bid_firms f on f.id = e.firm where e.solicitation = p_sol and f.firm like p_firm || '%' order by e.started_at desc limit 1 $$;
create function fd_sealed(p_sol text, p_firm text) returns numeric language sql security definer as $$ select amount from bid_sealed where envelope = (fd_env(p_sol, p_firm)).id $$;
create function fd_path(p_firm text, p_sha text) returns text language sql security definer as $$ select path from bid_uploads u join bid_firms f on f.id = u.firm where f.firm like p_firm || '%' and path like '%' || p_sha || '%' $$;
create function fd_firm(p_firm text) returns uuid language sql security definer as $$ select id from bid_firms where firm like p_firm || '%' $$;
create function fd_due(p_sol text, p timestamptz) returns void language sql security definer as $$ update solicitations set due_at = p where id = p_sol $$;
create function fd_set(p_key text, p jsonb) returns void language sql security definer as $$ update settings set value = p where key = p_key $$;
create function fd_mail(p text) returns int language sql security definer as $$ select count(*)::int from email_outbox where kind = 'bid_notice' and subject like p $$;
create function fd_audit(p text) returns int language sql security definer as $$ select count(*)::int from audit_log where detail like p $$;
create function fd_event(p text) returns int language sql security definer as $$ select count(*)::int from events where name = p $$;
create function fd_opened(p text) returns int language sql security definer as $$ select count(*)::int from bid_opened where solicitation = p $$;
create function fd_responses(p text) returns int language sql security definer as $$ select count(*)::int from solicitation_responses where solicitation = p $$;
grant execute on all functions in schema public to authenticated;
revoke execute on function procurement_bids_todo(jsonb), _bid_response(uuid), _bidder(text) from authenticated;

-- As on Supabase, signed-in people can read storage.objects; the policies decide which rows
do $$ begin if to_regclass('storage.objects') is not null then grant usage on schema storage to authenticated; grant select on storage.objects to authenticated; end if; end $$;
create function fd_stored(p_path text) returns void language plpgsql security definer as $$ begin if to_regclass('storage.objects') is not null then execute 'insert into storage.objects (bucket_id, name) values ($1, $2)' using 'sealed-bids', p_path; end if; end $$;
grant execute on function fd_stored(text) to authenticated;

-- ===== 1. Off until a district turns it on =====
select t_ok((select count(*) from settings where key = 'electronic_bids' and value = 'true' and org_id <> 'a0000000-0000-0000-0000-000000000001') = 0, 'No district has electronic bids on by itself');
select t_ok((select count(*) from unnest(array['bid_envelopes', 'bid_sealed', 'bid_sealed_files', 'bid_uploads', 'bid_late']) x where not x = any (_backup_excluded())) = 0 and not 'bid_opened' = any (_backup_excluded()), 'What is still sealed, and who sent it, stays out of the district''s backup until the opening');
select t_ok((select count(*) from pg_policies where tablename like 'bid\_%' and policyname not in ('app_all', 'org_wall')) = 0, 'No bid table has a rule that lets a browser read it');
set role authenticated;

-- ===== 2. Before the deadline =====
select fd_as('pur_manager');
select fd_s('SOL-DEMO-2') as j \gset
select t_ok(:'j'::jsonb -> 'tiles' -> 2 ->> 'value' = 'Sealed' and :'j' !~ '398400|398,400|411250|Pecan Field|Brightline|Gulf Coast|T7Q2M4XK9A', 'Purchasing sees that bids are sealed: no amount, no firm, no receipt and no count');
select t_ok(:'j'::jsonb -> 'tiles' -> 1 ->> 'value' = '3' and fd_find(:'j', 'Can the work start before the last home game?') ->> 'status' = 'Needs an answer', 'but how many firms have the package, and a question to answer without who asked');
select t_ok((select count(*) from bid_envelopes) + (select count(*) from bid_firms) + (select count(*) from bid_postings) = 0, 'and a browser reads no bid table');
select t_ok(fd_shut('select to_jsonb(count(*)) from bid_sealed'), 'nor what is sealed');
select t_ok(open_bids('SOL-DEMO-2') ->> 'reason' like '%stay sealed until%' and start_bid_opening('SOL-DEMO-2') ->> 'reason' like '%stay sealed until%', 'No one opens a bid before the deadline');
select t_ok(record_solicitation_response('SOL-DEMO-2', 'V-BRIGHT', 1) ->> 'reason' like '%sealed%', 'No response is typed in while bids are sealed');
select t_ok(save_solicitation_timeline('SOL-DEMO-2', null, null, now() - interval '1 hour') ->> 'reason' like '%Move the deadline%', 'and the older timeline step cannot bring the deadline forward');
select t_ok(move_bid_deadline('SOL-DEMO-2', now() + interval '1 day', 'Sooner please') ->> 'reason' like '%only moves later%', 'A deadline only moves later');
select t_allowed(move_bid_deadline('SOL-DEMO-2', now() + interval '20 days', 'A holiday week.')) as moved, fd_mail('New deadline%') as told \gset
select t_ok(:'moved' and :told = 3, 'and every firm with the package is told');
select t_ok(post_bid('SOL-DEMO-1', 'Supplies for a year of cleaning', 'One total amount and samples', now() + interval '9 days') ->> 'reason' like '%already has responses%', 'A procurement with typed-in responses cannot go online');
select t_ok(fd_acts(fd_s('SOL-DEMO-2', false)) is null and (fd_s('SOL-DEMO-2', false) ->> 'note') like '%K12 Stack website%', 'The phone shows it and changes nothing');
select fd_as('pur_buyer');
select t_ok(not t_allowed(move_bid_deadline('SOL-DEMO-2', now() + interval '30 days', 'A holiday week.')), 'A buyer cannot move a deadline');
select fd_as('bo_ap_manager');
select t_ok(not t_allowed(fd_s()) and not t_allowed(open_bids('SOL-DEMO-3')), 'Accounts payable neither sees the screen nor opens a bid');

-- ===== 3. A firm =====
select fd_con('c2');
select t_ok(jsonb_array_length(public_bids('demo') -> 'bids') = 1 and public_bids('demo')::text !~ 'Pecan|398400', 'Anyone sees what is out for bid');
select t_ok(not t_allowed(bidder_screen('demo', null, 'SOL-DEMO-2')) and not t_allowed(bidder_get_files('demo', 'SOL-DEMO-2')), 'but nothing more until the firm says who it is');
select t_ok(t_allowed(register_bidder('demo', 'Quiet Pine Electric', 'Jo Reyes')) and (bidder_home('demo') ->> 'terms_due')::boolean, 'A firm registers with its own confirmed email, and has terms to read');
select t_ok(not t_allowed(bidder_get_files('demo', 'SOL-DEMO-2')), 'No package before the terms are accepted');
select t_ok(t_allowed(accept_bidder_terms('demo')) and bidder_screen('demo', null, 'SOL-DEMO-2') -> 'tiles' -> 2 ->> 'value' = 'Not started', 'and then it opens the bid');
select t_ok(send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes', 400000) ->> 'reason' like '%not taken the bid package%' and bidder_upload_path('demo', 'SOL-DEMO-2', repeat('a', 64), 'pdf') is null, 'It cannot bid, or send a file, without taking the package');
select t_ok((bidder_get_files('demo', 'SOL-DEMO-2') ->> 'files')::int = 2 and (bidder_get_files('demo', 'SOL-DEMO-2') ->> 'files')::int = 0, 'Taking the package is on record once');
select bidder_screen('demo', null, 'SOL-DEMO-2') as b \gset
select t_ok(:'b' !~ 'Pecan|Brightline|398400' and fd_find(:'b', 'Do the existing poles need a new footing?') ->> 'status' = 'Answered' and fd_find(:'b', 'Can the work start before the last home game?') is null, 'It reads the answers, never who asked, and no question still waiting that is not its own');
select t_ok(t_allowed(bidder_ask('demo', 'SOL-DEMO-2', 'May we visit the stadium?')) and fd_find(bidder_screen('demo', null, 'SOL-DEMO-2'), 'May we visit the stadium?') ->> 'detail' = 'Your question', 'It asks its own');
select t_ok(bidder_upload_path('demo', 'SOL-DEMO-2', repeat('a', 64), 'exe') is null and bidder_upload_path('demo', 'SOL-DEMO-2', repeat('a', 64), 'pdf') is not null, 'A file is a document or a picture');
select t_ok(bidder_add_file('demo', 'SOL-DEMO-2', repeat('a', 64), 'pdf', 'form.pdf') ->> 'reason' like '%did not finish%' or to_regclass('storage.objects') is null, 'A file that never landed is not added');
select fd_stored(fd_path('Quiet', repeat('a', 64)));
select t_ok(t_allowed(bidder_add_file('demo', 'SOL-DEMO-2', repeat('a', 64), 'pdf', 'form.pdf', 'Bid form')) and not t_allowed(bidder_add_file('demo', 'SOL-DEMO-2', repeat('b', 64), 'pdf', 'x.pdf')), 'and is added only after it arrives');
select t_ok(send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes') ->> 'reason' like '%amount%' and send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes', 'NaN') ->> 'reason' like '%not an amount%', 'An amount is needed when the district asked for one');
select send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes', 389999, 'We can start in March.') as sent \gset
select t_ok(t_allowed(:'sent') and length(:'sent'::jsonb ->> 'receipt') = 10 and fd_opened('SOL-DEMO-2') = 0 and fd_sealed('SOL-DEMO-2', 'Quiet') = 389999, 'It is sealed with a receipt, and the amount is only in the sealed place');
select t_ok(fd_audit('%389%') = 0 and fd_audit('%sealed bid%') = 0 and fd_audit('%' || (:'sent'::jsonb ->> 'receipt') || '%') = 0, 'The audit log says nothing of a bid while it is sealed: not that one came in');
select t_ok(not t_allowed(send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes', 1)) and not t_allowed(bidder_add_file('demo', 'SOL-DEMO-2', repeat('a', 64), 'pdf', 'x.pdf')) and bidder_upload_path('demo', 'SOL-DEMO-2', repeat('c', 64), 'pdf') is null, 'A sealed bid does not change');
select t_ok(bid_file_ok(fd_path('Quiet', repeat('a', 64)), false), 'The firm can read its own file');
select fd_con('c1');
select t_ok(not bid_file_ok(fd_path('Quiet', repeat('a', 64)), false) and bidder_screen('demo', 'My bids')::text !~ 'Quiet|389999' and bidder_screen('demo', null, 'SOL-DEMO-2')::text !~ 'Quiet|389999', 'and another firm cannot, nor see that it bid');
select t_ok(bidder_screen('demo', null, 'SOL-DEMO-2') ->> 'note' like '%addendum%' and send_sealed_bid('demo', 'SOL-DEMO-2', 'Dana Whitlock', 5) ->> 'reason' like '%not taken yet%', 'A firm that has not taken the addendum has to take it first');
select fd_as('pur_manager');
select t_ok(not bid_file_ok(fd_path('Quiet', repeat('a', 64)), false), 'Purchasing cannot read a sealed file');
select t_ok(fd_s('SOL-DEMO-2')::text !~ 'Quiet|389,?999', 'and is not told that one more came in');
select fd_con('c2');
select t_ok(t_allowed(withdraw_sealed_bid('demo', 'SOL-DEMO-2')) and bidder_screen('demo', null, 'SOL-DEMO-2') -> 'tiles' -> 2 ->> 'value' = 'Not sent yet' and fd_find(bidder_screen('demo', null, 'SOL-DEMO-2'), 'Bid form') is not null, 'A firm can withdraw until the deadline, and its files stay for the next try');
select t_ok(t_allowed(send_sealed_bid('demo', 'SOL-DEMO-2', 'Jo Reyes', 377000)) and fd_sealed('SOL-DEMO-2', 'Quiet') = 377000, 'and send again');
select fd_con('c3');
select t_ok(register_bidder('demo', 'Someone Else', 'Pat Doe') ->> 'reason' like '%Confirm your email%', 'An address nobody confirmed cannot register');

-- ===== 4. The deadline is the server's =====
select fd_due('SOL-DEMO-2', now() - interval '1 second');
select fd_con('c2');
select t_ok(withdraw_sealed_bid('demo', 'SOL-DEMO-2') ->> 'reason' like '%late bid is not taken%' and fd_audit('SOL-DEMO-2%tried to%') = 0 and bidder_ask('demo', 'SOL-DEMO-2', 'One more question?') ->> 'reason' like '%passed%', 'After the deadline nothing is withdrawn or asked');
select fd_con('c1');
select t_ok(send_sealed_bid('demo', 'SOL-DEMO-2', 'Dana Whitlock', 5) ->> 'reason' like '%late bid is not taken%' and fd_audit('SOL-DEMO-2%tried to%') = 0, 'A late bid is refused, and the audit log does not say who tried until the opening');

-- ===== 5. Two people open them =====
select fd_as('pur_manager');
select t_ok(fd_s('SOL-DEMO-2') -> 'tiles' -> 2 ->> 'value' = 'Sealed' and fd_s('SOL-DEMO-2')::text !~ 'Pecan|377,?000', 'After the deadline Purchasing still does not see how many, who or how much');
select t_ok(open_bids('SOL-DEMO-2') ->> 'reason' like '%Two people%', 'One person cannot open them');
select t_ok(t_allowed(start_bid_opening('SOL-DEMO-2')) and open_bids('SOL-DEMO-2') ->> 'reason' like '%someone else%', 'The one who starts is not the one who opens');
select fd_as('pur_buyer');
select open_bids('SOL-DEMO-2') as o \gset
select t_ok((:'o'::jsonb ->> 'opened')::int = 3 and (:'o'::jsonb ->> 'unmatched')::int = 2 and fd_responses('SOL-DEMO-2') = 1 and fd_event('procurement.bids.opened') = 2, 'The second person opens them all at once, and a known vendor''s bid is on the procurement');
select fd_s('SOL-DEMO-2') as j \gset
select t_ok(:'j'::jsonb -> 'sections' -> 0 -> 'rows' -> 0 ->> 'title' = 'Quiet Pine Electric' and :'j'::jsonb -> 'sections' -> 0 -> 'rows' -> 0 ->> 'value' like '%377,000%', 'The bids show, lowest first');
select t_ok(bid_file_ok(fd_path('Quiet', repeat('a', 64)), false), 'and now their files open');
select t_ok(not t_allowed(open_bids('SOL-DEMO-2')) and not t_allowed(start_bid_opening('SOL-DEMO-2')), 'Bids are opened once');
select t_ok(fd_audit('SOL-DEMO-2: receipt%opened') = 3 and fd_audit('SOL-DEMO-2: 3 bids opened%; 1 withdrawn%') = 1 and fd_audit('SOL-DEMO-2: Brightline%tried to send a bid after the deadline%') = 1 and fd_audit('SOL-DEMO-2: Quiet%tried to withdraw a bid after the deadline%') = 1, 'and the audit log now has each receipt, when it came in, and who tried late');
select t_ok(record_solicitation_response('SOL-DEMO-2', 'V-BUILDCO', 1) ->> 'reason' like '%does not change%' and t_allowed(record_solicitation_response('SOL-DEMO-2', 'V-CLEANCO', 450000)) and match_bid_firm(fd_firm('Quiet'), 'V-CLEANCO') ->> 'reason' like '%typed in for that vendor%', 'A typed-in bid never replaces one a firm sent, either way round');
select t_ok(match_bid_firm(fd_firm('Quiet'), 'V-BUILDCO') ->> 'reason' like '%already matched%' and t_allowed(match_bid_firm(fd_firm('Quiet'), 'V-POWER')) and fd_responses('SOL-DEMO-2') = 3 and not t_allowed(match_bid_firm(fd_firm('Quiet'), 'V-ARCH')), 'A new firm is matched to a vendor by hand, once, and its bid follows');
select fd_as('bo_ap_manager');
select t_ok(not bid_file_ok(fd_path('Quiet', repeat('a', 64)), false), 'Accounts payable reads no bid before the award, as before');
select fd_con('c1');
select t_ok(bidder_screen('demo', null, 'SOL-DEMO-2')::text !~ '377|Quiet', 'A firm is not shown what others bid');

-- ===== 6. Cancelled means never opened =====
select fd_as('pur_buyer');
select t_ok(t_allowed(start_bid_opening('SOL-DEMO-3')) and t_allowed(cancel_solicitation('SOL-DEMO-3', 'The roof was replaced under warranty.')) and (fd_env('SOL-DEMO-3', 'Prairie')).status = 'Never opened' and fd_opened('SOL-DEMO-3') = 0 and fd_mail('Cancelled%') = 3, 'A cancelled procurement''s bids are never opened, and every firm is told');
select fd_as('pur_manager');
select t_ok(open_bids('SOL-DEMO-3') ->> 'reason' like '%nothing sealed%' and fd_s('SOL-DEMO-3')::text !~ '171900|171,900|Prairie', 'Nobody can open them afterwards');

-- ===== 7. Turned off =====
select fd_set('electronic_bids', 'false');
select t_ok(fd_s() ->> 'note' like '%attorney%' and fd_acts(fd_s()) is null, 'Off, the screen says to ask an attorney first and offers nothing to post');
select fd_con('c1');
select t_ok((bidder_home('demo') ->> 'open')::boolean = false and not t_allowed(bidder_screen('demo')) and (public_bids('demo') ->> 'open')::boolean = false, 'and the bid page is closed');
select fd_set('electronic_bids', 'true'), fd_set('bidder_terms', '"New terms, longer than before, that every firm has to read and accept again."');
select t_ok((bidder_home('demo') ->> 'terms_due')::boolean and not t_allowed(bidder_screen('demo')), 'New terms are read and accepted again');
reset role;
select t_ok(not has_function_privilege('anon', 'bidder_screen(text,text,text)', 'execute') and not has_function_privilege('anon', 'open_bids(text)', 'execute') and has_function_privilege('anon', 'public_bids(text)', 'execute'), 'Without a sign-in, only the list of what is out for bid');
