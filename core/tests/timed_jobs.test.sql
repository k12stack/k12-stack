-- The timed jobs that go through every district (0816; docs/timed-jobs.md). Each runs here as the timer runs it: nobody signed in, no
-- district chosen. Two districts, A and B, have the same kind of work waiting. What is checked: both are reached, nothing crosses
-- between them, a district that fails does not stop the next, and the first run does not send or end what went by long ago.
-- Run: core/tests/run.sh core/tests/timed_jobs.test.sql
\set A   'a0000000-0000-0000-0000-000000000001'
\set B   'b0000000-0000-0000-0000-00000000000b'
\set ANA 'a1000000-0000-0000-0000-000000000001'
\set ANN 'a1000000-0000-0000-0000-000000000002'
\set BEA 'b1000000-0000-0000-0000-000000000001'
\set BEN 'b1000000-0000-0000-0000-000000000002'
insert into organizations (id, name, slug) values (:'B', 'Second ISD (synthetic)', 'second-timers');
update organizations set kind = 'district' where id in (:'A', :'B');
insert into org_stacks (org_id, stack_id) select o, s.id from unnest(array[:'A', :'B']::uuid[]) o, stacks s on conflict do nothing;
insert into auth.users (id) values (:'ANA'), (:'ANN'), (:'BEA'), (:'BEN');
select set_config('k12.org', :'A', false);
insert into people (id, auth_user_id, full_name, title, level, email) values (:'ANA', :'ANA', 'Ana Alder', 'Director', 3, 'ana@a.example'), (:'ANN', :'ANN', 'Ann Ash', 'Specialist', 2, 'ann@a.example');
insert into org_units (id, name, kind, head_person) values ('t_office', 'Office A', 'department', :'ANA');
insert into role_assignments (person_id, department_id, role) values (:'ANA', 't_office', 'Director'), (:'ANN', 't_office', 'Specialist');
select set_config('k12.org', :'B', false);
insert into people (id, auth_user_id, full_name, title, level, email) values (:'BEA', :'BEA', 'Bea Birch', 'Director', 3, 'bea@b.example'), (:'BEN', :'BEN', 'Ben Beech', 'Specialist', 2, 'ben@b.example');
insert into roles (name, base, is_base) values ('Director', 'Director', true), ('Specialist', 'Specialist', true) on conflict do nothing;
insert into org_units (id, name, kind, head_person) values ('t_office', 'Office B', 'department', :'BEA');
insert into role_assignments (person_id, department_id, role) values (:'BEA', 't_office', 'Director'), (:'BEN', 't_office', 'Specialist');
select set_config('k12.org', '', false);

-- ===== the list they share =====
insert into organizations (id, name, slug, kind, expires_at) values ('c0000000-0000-0000-0000-000000000001', 'A visitor''s copy', 'visitor-copy', 'sandbox', now() + interval '1 day');
insert into organizations (id, name, slug, status) values ('c0000000-0000-0000-0000-000000000002', 'Suspended ISD (synthetic)', 'suspended-one', 'Suspended');
insert into organizations (id, name, slug, expires_at) values ('c0000000-0000-0000-0000-000000000003', 'Run out ISD (synthetic)', 'run-out-one', now() - interval '1 day');
insert into organizations (id, name, slug, kind) values ('c0000000-0000-0000-0000-000000000004', 'The original demo', 'original-demo', 'demo');
select t_ok((select array_agg(x order by x) from _timer_orgs() x) = array[:'A', :'B', 'c0000000-0000-0000-0000-000000000004']::uuid[], 'A timer sees every active district and the demo; no visitor''s copy, no suspended or run-out one');
insert into organizations (id, name, slug, kind, shared) values ('dede0000-0000-0000-0000-000000000001', 'The shared demo', 'shared-demo', 'sandbox', true);
select t_ok((select array_agg(x order by x) from _timer_orgs() x) = array[:'A', :'B']::uuid[], 'With a shared demo the hidden original is left out, and the shared one too');
select t_ok((select count(*) from _timer_orgs(null, true) x where x = 'dede0000-0000-0000-0000-000000000001') = 1, 'except for the jobs that may run in it');
delete from org_stacks where org_id = :'B' and stack_id = 'energy';
select t_ok((select array_agg(x) from _timer_orgs('energy') x) = array[:'A']::uuid[], 'A stack''s job goes only to districts that have the stack');
insert into org_stacks (org_id, stack_id) values (:'B', 'energy');
select t_ok(not exists (select 1 from pg_proc p, unnest(array['anon', 'authenticated']) r where p.pronamespace = 'public'::regnamespace
     and p.proname in ('_timer_orgs', '_comm_send_due', '_energy_hourly', '_sync_auto_apply', '_close_sis_access_reviews', 'daily_notices_all', 'comm_send_due', 'elevate_digest_all', 'governance_morning_all', 'energy_detect_all',
        'pir_sweep_all', 'federal_reminder_sweep', 'submit_tracked_mileage_all', 'purge_staff_locations_all', 'sync_auto_apply', 'close_sis_access_reviews', 'report_check_all', 'sub_sweep_all')
     and has_function_privilege(r, p.oid, 'execute')), 'Nobody signed in can run a timer');
select t_ok((select count(*) from pg_proc p where p.pronamespace = 'public'::regnamespace and not p.prosecdef and p.proname in ('comm_send_due', 'elevate_digest_all', 'governance_morning_all', 'energy_detect_all', 'pir_sweep_all',
        'federal_reminder_sweep', 'submit_tracked_mileage_all', 'purge_staff_locations_all', 'sync_auto_apply', 'close_sis_access_reviews', 'report_check_all', 'sub_sweep_all', 'daily_notices_all')) = 13,
        'Each lists the districts as the timer itself, never as the server''s role, which sees none');

-- ===== 1. messages set to go later =====
select set_config('k12.org', :'A', false);
insert into comm_messages (id, title, body, audience, ref, status, send_at, drafted_by) values
  ('T-A1', 'A now', 'For district A.', 'staff_department', 't_office', 'Scheduled', now() - interval '3 minutes', :'ANN'),
  ('T-A2', 'A old', 'Three days late.', 'staff_department', 't_office', 'Scheduled', now() - interval '3 days', :'ANN'),
  ('T-A3', 'A later', 'Not yet.', 'staff_department', 't_office', 'Scheduled', now() + interval '3 hours', :'ANN'),
  ('T-A4', 'A nobody', 'To a department with nobody in it.', 'staff_department', 'accounts_nowhere', 'Scheduled', now() - interval '3 minutes', :'ANN');
insert into comm_message_versions (message, language, title, body, approved_at) select id, 'en', title, body, now() from comm_messages where id like 'T-A%';
select set_config('k12.org', :'B', false);
insert into comm_messages (id, title, body, audience, ref, status, send_at, drafted_by) values ('T-B1', 'B now', 'For district B.', 'staff_department', 't_office', 'Scheduled', now() - interval '3 minutes', :'BEN');
insert into comm_message_versions (message, language, title, body, approved_at) values ('T-B1', 'en', 'B now', 'For district B.', now());
select set_config('k12.org', '', false);
select t_ok(comm_send_due() = 4, 'Both districts'' messages leave when their time comes: two people each');
select t_ok((select array_agg(recipient order by recipient) from comm_deliveries where message = 'T-A1' and channel = 'inapp') = array[:'ANA', :'ANN']::uuid[]
        and (select array_agg(recipient order by recipient) from comm_deliveries where message = 'T-B1' and channel = 'inapp') = array[:'BEA', :'BEN']::uuid[], 'each to its own people, though both departments have the same name');
select t_ok(not exists (select 1 from notifications n join people p on p.id = n.person where n.org_id <> p.org_id) and not exists (select 1 from comm_deliveries d join people p on p.id = d.recipient where d.org_id <> p.org_id),
        'and nothing crosses from one district to the other');
select t_ok((select status = 'Draft' and send_at is null and held_reason like '%more than a day ago%' from comm_messages where id = 'T-A2') and not exists (select 1 from comm_deliveries where message = 'T-A2'),
        'A message whose time passed days ago is not sent: it is a draft again, with the reason');
select t_ok((select status = 'Draft' and held_reason like '%could not be sent%' from comm_messages where id = 'T-A4'), 'One that cannot be sent goes back too, and the others still leave');
select t_ok((select count(*) from notifications where person = :'ANN' and topic = 'communications.message_held') = 2, 'and whoever wrote them is told');
select t_ok((select status from comm_messages where id = 'T-A3') = 'Scheduled', 'One whose time has not come waits');
select comm_send_due() as did \gset
select t_ok(:did = 0 and (select count(*) from comm_deliveries where message = 'T-A1' and channel = 'inapp') = 2, 'The next run sends nothing twice');

-- ===== 5. searches asked of a department: once a morning for each person =====
select set_config('k12.org', :'A', false);
insert into pir_requests (id, tracking_no, request_text, received_at, channel, original_sha256, status, coordinator)
  select ('a2000000-0000-0000-0000-00000000000' || k)::uuid, 'A-00' || k, 'Test records', now() - interval '20 days', 'Email', 'x', 'In progress', :'ANA' from generate_series(1, 4) k;
insert into pir_assignments (request, unit, person, asked, due) select id, 't_office', :'ANN', 'Test search', current_date - 10 from pir_requests;
select set_config('k12.org', :'B', false);
insert into pir_requests (id, tracking_no, request_text, received_at, channel, original_sha256, status, coordinator) values ('b2000000-0000-0000-0000-000000000001', 'B-001', 'Test records', now() - interval '20 days', 'Email', 'x', 'In progress', :'BEA');
insert into pir_assignments (request, unit, person, asked, due) values ('b2000000-0000-0000-0000-000000000001', 't_office', :'BEN', 'Test search', current_date - 10);
select set_config('k12.org', '', false);
select pir_sweep_all();
select t_ok((select count(*) = 1 and max(title) like '%A-001 and 3 more%' from notifications where person = :'ANN' and topic = 'public_information.overdue'), 'Four searches past due are one notice, not four');
select t_ok((select count(*) = 1 and max(title) like '%B-001 was due%' and max(title) not like '%more%' from notifications where person = :'BEN' and topic = 'public_information.overdue'), 'One reads as it always has, in the other district');
select t_ok((select count(*) from notifications where person = :'ANA' and topic = 'public_information.escalated') = 1, 'The coordinator hears once');
select t_ok(pir_sweep_all() = 0, 'The same morning again says nothing');

-- ===== 7. tracked mileage =====
select _tracked_mileage_due_month((now() at time zone 'America/Chicago')::date) as due_month \gset
select t_ok(_tracked_mileage_due_month('2026-12-02') = '2026-10-01' and _tracked_mileage_due_month('2026-12-03') = '2026-11-01', 'November''s report goes from December 3; until then October''s was the last');
create function pg_temp.mileage(o uuid, who uuid, m date) returns text language plpgsql as $$ declare r text; a uuid; begin
  perform set_config('k12.org', o::text, false);
  perform set_config('session_replication_role', 'replica', true);   -- an account with no state code will do here
  insert into records (kind, key, name) values ('account_code', 'T-' || m, 'Travel') on conflict do nothing;
  perform set_config('session_replication_role', 'origin', true);
  select id into a from records where kind = 'account_code' and key = 'T-' || m;
  insert into expense_reports (traveler, account, mileage_month) values (who, a, m) returning id into r;
  insert into expense_lines (report, line, kind, on_date, amount, description) values (r, 1, 'Mileage', m + 4, 15, 'Campus visits');
  perform set_config('k12.org', '', false); return r; end $$;
select pg_temp.mileage(:'A', :'ANN', :'due_month') as a_due, pg_temp.mileage(:'A', :'ANN', (:'due_month'::date - interval '1 month')::date) as a_old, pg_temp.mileage(:'B', :'BEN', :'due_month') as b_due \gset
select submit_tracked_mileage_all() as did \gset
select t_ok(:did = 2 and (select count(*) from expense_reports where id in (:'a_due', :'b_due') and status = 'Submitted') = 2, 'Last month''s report goes by itself in each district');
select t_ok((select status from expense_reports where id = :'a_old') = 'Draft', 'An older month waits for the person');
select t_ok((select count(*) from audit_log where org_id = :'B' and detail like '%' || :'b_due' || '%') = 1 and not exists (select 1 from audit_log where org_id = :'A' and detail like '%' || :'b_due' || ' sent%'), 'and each district''s log has its own');

-- ===== 8. where staff were =====
insert into staff_locations (person_id, org_id, sharing, lat, lng, updated_at) values (:'ANN', :'A', true, 29.6, -95.6, now() - interval '20 hours'), (:'BEN', :'B', true, 29.7, -95.7, now() - interval '20 hours');
select purge_staff_locations_all() as did \gset
select t_ok(:did = 2 and not exists (select 1 from staff_locations where person_id in (:'ANN', :'BEN') and lat is not null), 'Old positions are deleted in both districts');

-- ===== 9. feeds that apply themselves =====
insert into org_integrations (org_id, domain, mode, auto_apply, owner, connector) select o, 'vendors', 'read', true, p, (select id from integration_connectors where 'vendors' = any (domains) order by id limit 1) from (values (:'A'::uuid, :'ANA'::uuid), (:'B', :'BEA')) v(o, p)
  on conflict (org_id, domain) do update set auto_apply = true, owner = excluded.owner, mode = 'read', connector = excluded.connector;
select sync_stage_scheduled(:'B', 'vendors', '[{"key":"TB-1","name":"Vendor of B"}]') as sb \gset
select set_config('k12.org', '', false);
select sync_auto_apply();
select t_ok(exists (select 1 from sync_runs where id = (:'sb'::jsonb ->> 'run')::uuid and status = 'Applied') and (select array_agg(org_id) from records where kind = 'vendor' and key = 'TB-1') = array[:'B']::uuid[], 'A scheduled feed applies itself to its own district only');

-- ===== 10. reviews of access: nobody is cut off by a review nobody was warned about =====
insert into sis_access_reviews (id, org_id, opened_by, due) values ('a3000000-0000-0000-0000-000000000001', :'A', :'ANA', current_date - 60), ('b3000000-0000-0000-0000-000000000001', :'B', :'BEA', current_date + 2);
insert into sis_access_review_items (org_id, review, person, capability) values (:'A', 'a3000000-0000-0000-0000-000000000001', :'ANN', 'sis.export'), (:'B', 'b3000000-0000-0000-0000-000000000001', :'BEN', 'sis.export');
select close_sis_access_reviews() as did \gset
select t_ok(:did = 0 and (select closed_at is null and due >= current_date + 13 and warned_at is not null from sis_access_reviews where org_id = :'A') and not exists (select 1 from person_capabilities where person_id in (:'ANN', :'BEN')),
        'The first run ends nobody''s access: a review long past its date gets 14 more days');
select t_ok((select count(*) from notifications where topic = 'student.access_review' and person = :'ANA' and body like '%14 more days%') = 1 and (select count(*) from notifications where topic = 'student.access_review' and person = :'BEA' and body not like '%14 more days%') = 1,
        'whoever opened it is told, and one with a date three days off says so');
select close_sis_access_reviews() as did \gset
select t_ok(:did = 0 and (select count(*) from notifications where topic = 'student.access_review') = 2, 'once');
update sis_access_reviews set due = current_date - 2 where org_id = :'B';
select close_sis_access_reviews() as did \gset
select t_ok(:did = 1 and (select array_agg(person_id) from person_capabilities where effect = 'deny' and capability = 'sis.export') = array[:'BEN']::uuid[], 'After that, a review past its date ends what nobody confirmed, in that district alone');

-- ===== 2, 3, 4, 6, 11, 12 and the morning: every district is reached, and one that fails does not stop the next =====
-- The work inside a district is each stack's own test; here it is replaced by a note of which district it was given.
create table probe (job text, org uuid, seen bigint);
alter table probe owner to k12_app;
do $$ declare f text; begin
  foreach f in array array['_elv_digest', '_gov_morning', '_energy_detect', '_fp_remind', 'sub_sweep', '_daily_rental_notices', '_daily_newhire_notices', '_daily_training_notices', '_daily_planning_notices',
                           '_daily_public_information_notices', '_daily_athletics_notices', '_daily_timesheet_notices', '_daily_technology_notices'] loop
    if to_regprocedure(f || '()') is null then raise exception '% is gone: a timer lost its work', f; end if;
    execute format('create or replace function %I() returns int language plpgsql security definer set search_path = public as $f$ begin
      insert into probe values (%L, current_org(), (select count(distinct org_id) from people));
      if current_org() = ''a0000000-0000-0000-0000-000000000001'' and current_setting(''t.break'', true) = ''on'' then raise exception ''broken on purpose''; end if;
      return 1; end $f$', f, f);
  end loop; end $$;
insert into sub_jobs (org_id, title, starts, ends) values (:'A', 'Room 4', current_date + 1, current_date + 1), (:'B', 'Room 5', current_date + 1, current_date + 1);
select elevate_digest_all(), governance_morning_all(), energy_detect_all(), federal_reminder_sweep(), sub_sweep_all(), daily_notices_all();
select t_ok((select count(*) from (select job from probe where org in (:'A', :'B') group by job having count(*) = 2) q) = 11, 'Each job runs once in each district');
select t_ok((select bool_and(seen <= 1) from probe), 'and sees one district''s people at a time');
select t_ok(not exists (select 1 from probe where job = '_daily_technology_notices'), 'Technology''s reminders keep their own hourly timer');
select t_ok(not exists (select 1 from probe where org in ('c0000000-0000-0000-0000-000000000001', 'c0000000-0000-0000-0000-000000000002', 'c0000000-0000-0000-0000-000000000003', 'c0000000-0000-0000-0000-000000000004')), 'No visitor''s copy, suspended or run-out district, or hidden demo is reached');
truncate probe;
select set_config('t.break', 'on', false);
select elevate_digest_all(), governance_morning_all(), energy_detect_all(), federal_reminder_sweep(), sub_sweep_all(), daily_notices_all();
select t_ok((select count(*) from probe where org = :'B') = 11 and not exists (select 1 from probe where org = :'A'), 'District A fails at every one, its work is undone, and district B still gets all of it');
select t_ok(nullif(current_setting('k12.org', true), '') is null, 'A timer leaves no district chosen behind it');

-- ===== when they run =====
select t_ok((select count(*) from cron.job where jobname in ('daily-notices', 'governance-morning', 'federal-reminders', 'public-information-sweep', 'elevate-digest', 'tracked-mileage-submit', 'sis-access-reviews', 'energy-detect',
    'staff-locations-purge', 'sync-auto-apply', 'report-check', 'comm-send-due', 'sub-sweep')) = 13
    and not exists (select 1 from cron.job where jobname in ('daily-notices', 'governance-morning', 'federal-reminders', 'public-information-sweep', 'elevate-digest', 'tracked-mileage-submit', 'sis-access-reviews', 'energy-detect', 'staff-locations-purge', 'report-check')
      group by schedule having count(*) > 1), 'All are on the timer, and no two of the big ones share a minute');
