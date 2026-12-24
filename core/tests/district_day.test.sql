-- 0611: today is the district's day, at any hour. This file means the most between 6 PM and midnight Central.
select t_ok(current_setting('TimeZone') = 'America/Chicago', 'The database keeps Central time, as a district in Texas does');
select t_ok(current_date = (now() at time zone 'America/Chicago')::date and current_date = _access_today(), 'Today is the same day to every function, evening included');
select t_ok('2027-01-01 01:30:00+00'::timestamptz::date = '2026-12-31', 'A payment at 7:30 PM on December 31 belongs to that day, month and year');
select t_ok(extract(epoch from '2027-01-01 01:30:00+00'::timestamptz) = 1798767000, 'and the moment itself is unchanged');
select t_ok((select bool_and(coalesce('timezone=UTC' = any (select lower(split_part(c, '=', 1)) || '=' || split_part(c, '=', 2) from unnest(p.proconfig) c), false))
               from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('undo_load', '_load_change')), 'A load made before the change can still be undone');
-- 0614: what leaned on a clock kept in London without saying so
select t_ok((select count(*) = 2 from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('_backups_due', '_elv_report') and 'timezone=utc' = any (select lower(c) from unnest(p.proconfig) c)),
  'The nightly backup keeps its hour, and an appraisal report its fingerprint');
select t_ok((select array_agg(proname::text order by proname::text) from pg_proc where pronamespace = 'public'::regnamespace and prokind = 'f' and prosrc ~* 'time zone ''utc''') = array['_sig_row_hash', 'audit_row_hash', 'pir_intake', 'public_request_submit'],
  'Only the four sealed records still read a time as London''s: a screen that did would show tomorrow in the evening');
