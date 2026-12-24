-- Samples loaded on a server set to Greenwich time go to the hour their seed file gives them (demo_day_times.sql).
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_day_times.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
create function pg_temp.at_(p timestamptz) returns text language sql stable as $$ select to_char(p at time zone 'America/Chicago', 'HH24:MI') $$;
create function pg_temp.wrong() returns bigint language sql as $$
  select (select count(*) from reservations where pg_temp.at_(lower(during)) not in ('18:00', '17:00', '08:00', '19:00', '16:00'))
       + (select count(*) from assignments where instructions like 'Demo assignment (synthetic)%' and pg_temp.at_(due_at) <> '16:00') $$;
select t_ok((select count(*) from reservations) >= 15 and (select count(*) from assignments where instructions like 'Demo assignment (synthetic)%') >= 30, 'the bookings and the class work are here');
select t_ok(pg_temp.wrong() = 0, 'Every booking and due time is at the hour the demo means, whatever the server''s clock');

-- As it was on the live demo: the same clock reading, in Greenwich time
select set_config('k12.cloning', 'on', false);
update reservations set during = tstzrange((lower(during) at time zone 'America/Chicago') at time zone 'UTC', (upper(during) at time zone 'America/Chicago') at time zone 'UTC', '[)');
update hvac_schedule set on_at = (on_at at time zone 'America/Chicago') at time zone 'UTC', off_at = (off_at at time zone 'America/Chicago') at time zone 'UTC';
update work_orders set due_at = (due_at at time zone 'America/Chicago') at time zone 'UTC', title = 'Event setup: Main gym, 12:00 PM' where kind = 'Event setup';
update assignments set due_at = (due_at at time zone 'America/Chicago') at time zone 'UTC' where instructions like 'Demo assignment (synthetic)%';
insert into work_orders (org_id, id, title, location, priority, status, channel, created_at, completed_at, due_at, kind, note)
  select current_org(), 'WO-77' || h, 'Sample ' || h, (select id from records where kind = 'location' limit 1), 'Medium', 'Completed', 'Web form', d + make_interval(hours => h), d + make_interval(hours => h + 20), d + make_interval(days => 5, hours => h), 'Corrective', 'Sample history'
    from generate_series(8, 14) h, (select (current_date - 30)::timestamp at time zone 'UTC' as d) x;
select set_config('k12.cloning', '', false);
select t_ok(pg_temp.wrong() > 40 and exists (select 1 from reservations where event_name = 'Club volleyball tournament' and pg_temp.at_(lower(during)) in ('02:00', '03:00')), 'The fault: a tournament at 2:00 or 3:00 in the morning');
create temp table told as select (select count(*) from notifications) n, (select count(*) from events) e, (select count(*) from audit_log) a;

\i supabase/seed/demo_day_times.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(pg_temp.wrong() = 0, 'Loading the file puts them right');
select t_ok((select pg_temp.at_(lower(during)) || ' ' || pg_temp.at_(upper(during)) from reservations where event_name = 'Club volleyball tournament') = '08:00 18:00', 'the tournament is 8:00 AM to 6:00 PM');
select t_ok((select bool_and(h.on_at < lower(r.during) and h.off_at >= upper(r.during)) from hvac_schedule h join reservations r on r.id = h.reservation), 'the heating and cooling still covers each booking');
select t_ok((select bool_and(w.due_at = lower(r.during) - interval '1 hour' and w.title like '%' || to_char(lower(r.during) at time zone 'America/Chicago', 'Mon DD HH12:MI AM')) and count(*) > 5
               from work_orders w join reservations r on w.client_ref = 'res:' || r.id where w.kind = 'Event setup'), 'its setup work is due an hour before and names the hour');
select t_ok((select string_agg(pg_temp.at_(created_at), ' ' order by created_at) from work_orders where id like 'WO-77%') = '08:00 09:00 10:00 11:00 12:00 13:00 14:00', 'A morning of work orders moves together, the 2:00 PM one too');
select t_ok((select bool_and(completed_at - created_at = interval '20 hours') from work_orders where id like 'WO-77%'), 'and each took as long as it did');
select t_ok((select n = (select count(*) from notifications) and e = (select count(*) from events) and a = (select count(*) from audit_log) from told), 'Nobody is told, and no history is written');

create temp table was as select (select jsonb_agg(to_jsonb(r) order by id) from reservations r) r, (select jsonb_agg(to_jsonb(w) order by id) from work_orders w) w, (select jsonb_agg(to_jsonb(a) order by id) from assignments a) a;
\i supabase/seed/demo_day_times.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select r = (select jsonb_agg(to_jsonb(x) order by id) from reservations x) and w = (select jsonb_agg(to_jsonb(x) order by id) from work_orders x) and a = (select jsonb_agg(to_jsonb(x) order by id) from assignments x) from was), 'A second load changes nothing');
