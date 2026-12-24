-- What the live audit of Dec 24 found in the demo (0720). Each check here failed before 0720.
-- Run: core/tests/run.sh core/tests/live_audit_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set BOX 'a0000000-0000-0000-0000-0000000000b1'
\set PRACTICE 'a0000000-0000-0000-0000-0000000000b2'
select set_config('k12.org', :'TPL', false);

-- ===== the page knows whose clock to use =====
select t_ok(whoami() ->> 'time_zone' = 'America/Chicago', 'The page is told the district''s time zone');

-- ===== the demo was loaded three weeks ago, and some of it since =====
select count(*) as before from audit_log where at <= now() \gset
select r.id as res, w.id as wo, w.title as was from work_orders w join reservations r on w.client_ref = 'res:' || r.id where w.kind = 'Event setup' order by w.id limit 1 \gset
insert into organizations (id, name, slug, kind, expires_at, terms_accepted_at, seeded_at)
  values (:'BOX', 'Copy', 'sandbox-live-audit', 'sandbox', now() + interval '1 day', now(), now());
select set_config('k12.org', :'BOX', false);
select _clone_org(:'TPL', :'BOX', '21 days');
select set_config('k12.org', :'TPL', false);
select t_ok((select count(*) from audit_log where org_id = :'BOX' and at > now()) = 0 and (select count(*) from audit_log where org_id = :'BOX') >= :before, 'Nothing in a copy''s audit log happened in the future, and none of it is lost');
select t_ok((select bool_and(at >= lag) from (select at, lag(at) over (order by id) as lag from audit_log where org_id = :'BOX') x where lag is not null)
          = (select bool_and(at >= lag) from (select at, lag(at) over (order by id) as lag from audit_log where org_id = :'TPL') x where lag is not null), 'and its lines are still in the order they happened');
select t_ok(not exists (select 1 from purchase_orders where org_id = :'BOX' and issued_at > now()) and not exists (select 1 from work_orders where org_id = :'BOX' and (created_at > now() or completed_at > now()))
        and not exists (select 1 from invoices where org_id = :'BOX' and received > now()::date + 1), 'No order, invoice or work order in it was made in the future');
select t_ok(not exists (select 1 from attendance_rolls where org_id = :'BOX' and day > current_date) and not exists (select 1 from attendance where org_id = :'BOX' and day > current_date), 'and no roll was taken on a day that has not come');
select t_ok((select max(lower(during)) from reservations where org_id = :'BOX') = (select max(lower(during)) from reservations where org_id = :'TPL') + interval '21 days', 'What is still to come moves by the whole three weeks');
select t_ok((select max(due_at) from work_orders where org_id = :'BOX' and status = 'Open') > now(), 'and work that was due soon is due soon');
select t_ok((select bool_and(w.title = 'Event setup: ' || v.name || ', ' || to_char(lower(r.during) at time zone 'America/Chicago', 'Mon DD HH12:MI AM')) and count(*) > 0
               from work_orders w join reservations r on w.client_ref = 'res:' || r.id and r.org_id = w.org_id join venues v on v.id = r.venue where w.org_id = :'BOX' and w.kind = 'Event setup'),
            'A rental''s setup work names the day and hour the event is on now');
select t_ok(_clone_time(now() - interval '1 day', '21 days') < now() and _clone_time(now() - interval '1 day', '21 days') > _clone_time(now() - interval '2 days', '21 days')
        and _clone_time(now() - interval '40 days', '21 days') = now() - interval '19 days' and _clone_time(now() + interval '1 day', '21 days') = now() + interval '22 days', 'A time moves forward, stays in order, and never passes now');

-- ===== "demo" is the demo, never the practice district beside it =====
insert into auth.users (id, is_anonymous) values ('a0000000-0000-0000-0000-0000000000f7', true) on conflict do nothing;
insert into organizations (id, name, slug, kind, practice, expires_at, terms_accepted_at, created_at) values (:'PRACTICE', 'Practice', 'practice-live-audit', 'sandbox', true, now() + interval '1 day', now(), now() + interval '1 second');
insert into org_members (org_id, auth_user_id, role) select o, 'a0000000-0000-0000-0000-0000000000f7', 'member' from unnest(array[:'BOX', :'PRACTICE']::uuid[]) o;
select ops.tend_demo() \g /dev/null
select set_config('request.jwt.claim.sub', 'a0000000-0000-0000-0000-0000000000f7', false);
select t_ok((select count(*) from _hire_orgs('demo')) = 1 and (select id from _hire_orgs('demo')) = (select id from organizations where shared), 'A visitor with a practice district still sees the demo at the demo''s own address');
select set_config('request.jwt.claim.sub', '', false);

-- ===== a parent's first page says the same thing twice =====
select student as kid from (select s.id as student, (select count(*) from jsonb_array_elements(_student_classes(s.id)) c, jsonb_array_elements(c -> 'work') w where w ->> 'state' = 'missing') as n from students s where s.org_id = :'TPL') x where n > 0 limit 1 \gset
select guardian as mom from student_guardians where student = :'kid' limit 1 \gset
select t_ok(not (_fs_home(:'kid', :'mom')::text like '%"Missing work"%' and _fs_home(:'kid', :'mom')::text not like '%missing"%' and _fs_home(:'kid', :'mom')::text like '%Nothing needs you right now.%'), 'A child with missing work has something that needs the parent');

-- ===== a notification starts with a capital =====
select id as someone from people where org_id = :'TPL' and active order by id limit 1 \gset
select notify(:'someone', 'finance.rental_refund_waiting', '{"what":"a deposit back","reservation":"RES-1","amount":"$1"}') as n \gset
select t_ok((select title from notifications where id = (:'n'::jsonb ->> 'id')::uuid) = 'A deposit back for RES-1 is waiting', 'A title that starts with a word from the event starts with a capital');
select t_ok(not exists (select 1 from notifications where title ~ '^[a-z]'), 'as every one in the demo does');

-- ===== the audit log's newest lines have an index of their own =====
select t_ok(exists (select 1 from pg_indexes where tablename = 'audit_log' and indexdef like '%(org_id, id DESC)%'), 'The newest lines of one district are read without sorting them all');
-- ===== the server's own reading of the catalog may take longer than a person's request =====
select t_ok(coalesce((select bool_or(x = 'statement_timeout=60s') from pg_roles, unnest(rolconfig) x where rolname = 'authenticator'), not exists (select 1 from pg_roles where rolname = 'authenticator')), 'A catalog of thousands of functions has a minute to be read');
