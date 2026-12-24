-- 0721: a busy demo server gets a rest, and the log of timed jobs keeps three days (docs/work-orders/2026-12-24-demo-copies-and-job-log.md).
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n = 0 or (p_times > 0 and n <> p_times) then raise exception '0721: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ one demo job at a time, and a rest after one that ran out of time
-- After the release on Dec 24 a copy was being made and an old one deleted at the same time. Both ran into their two minutes,
-- undid all of it and began again a minute later, and screens took up to 30 seconds. 0562 has the job wait half an hour after
-- a copy that failed, but "others" leaves out a statement that ran out of time.
do $do$ begin
  perform pg_temp.swap('ops.keep_demo_ready()', $x$  exception when others then$x$, $x$  exception when query_canceled or others then$x$);
  -- With two or more ready, the old copies go before another is made. Then this holds the lock that deleting takes, to the end
  -- of the copy, so the two never run together. A visitor who finds none ready still gets one made at once (start_demo).
  perform pg_temp.swap('ops.keep_demo_ready()', $x$  if n > 1 and ops.demo_in_use() then return 'the demo is in use'; end if;$x$, $x$  if n > 1 and ops.demo_in_use() then return 'the demo is in use'; end if;
  if n > 1 and exists (select 1 from organizations where kind = 'sandbox' and expires_at < now()) then return 'old copies go first'; end if;
  if not pg_try_advisory_xact_lock(hashtext('ops.clear_demo_copy')) then return 'an old copy is being deleted'; end if;$x$);
end $do$;
-- Deleting one copy is all arithmetic (about 1,100 references checked for each person in it): 7 seconds on a quiet server and
-- about 115 on the live one while its share of the processor is used up. A try that is stopped at two minutes undoes everything
-- and starts again, which is what kept the server busy. So this job alone may take ten.
do $$ begin
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'demo-clear-old';
    perform cron.schedule('demo-clear-old', '* * * * *', $c$set statement_timeout = '10min'; select ops.clear_demo_copy()$c$);
  end if;
end $$;

-- ------------------------------------------------------------------ the log of timed jobs keeps three days
-- pg_cron writes a row for every run and never deletes one. Thirty jobs make about 7,700 rows a day: by Dec 24 the log was
-- 83 MB of a 412 MB database, on a plan that stops taking writes at 500. It holds no district's data. Deleting rows leaves the
-- file as big as it was, so the first time the days to keep are set aside and the table is emptied (p_rewrite).
create or replace function ops.trim_job_log(p_rewrite boolean default false) returns text
language plpgsql security definer set search_path = pg_catalog, pg_temp as $$
declare n bigint;
begin
  if to_regclass('cron.job_run_details') is null then return 'no log here'; end if;
  if p_rewrite then
    lock table cron.job_run_details in access exclusive mode;
    create temp table job_log_kept on commit drop as select * from cron.job_run_details where coalesce(start_time, now()) > now() - interval '3 days';
    truncate cron.job_run_details;
    insert into cron.job_run_details select * from job_log_kept;
    get diagnostics n = row_count;
    drop table job_log_kept;
    return 'kept ' || n;
  end if;
  delete from cron.job_run_details where start_time < now() - interval '3 days';
  get diagnostics n = row_count;
  return 'deleted ' || n;
end $$;
revoke all on function ops.trim_job_log(boolean) from public, anon, authenticated;
do $$ begin
  -- A server that doesn't let this role empty the log still gets the daily trim
  begin perform ops.trim_job_log(true); exception when insufficient_privilege then raise notice 'The log of timed jobs was not emptied here.'; end;
  if to_regclass('cron.job') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'job-log-trim';
    perform cron.schedule('job-log-trim', '25 9 * * *', 'select ops.trim_job_log()');   -- 3:25 AM Central, 4:25 in summer
  end if;
end $$;

select _hand_functions_to_app();
