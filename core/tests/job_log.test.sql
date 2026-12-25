-- 0721: the log of timed jobs keeps three days.
select t_ok(ops.trim_job_log() = 'no log here' and ops.trim_job_log(true) = 'no log here', 'A server with no log of timed jobs has nothing to trim');
create table cron.job_run_details (jobid bigint, runid bigserial primary key, job_pid integer, database text, username text, command text, status text, return_message text, start_time timestamptz, end_time timestamptz);
insert into cron.job_run_details (jobid, command, status, start_time, end_time)
  select 1, 'select 1', 'succeeded', now() - make_interval(hours => h), now() - make_interval(hours => h) from generate_series(1, 240) h;
insert into cron.job_run_details (jobid, command, status) values (2, 'select 2', 'starting');
select t_ok(ops.trim_job_log(true) = 'kept 72', 'Emptying it keeps the last three days, and a run that is about to start');
select t_ok(not exists (select 1 from cron.job_run_details where start_time < now() - interval '3 days') and exists (select 1 from cron.job_run_details where status = 'starting'), 'Nothing older is left');
insert into cron.job_run_details (jobid, command, status, start_time) values (1, 'select 1', 'failed', now() - interval '4 days');
select t_ok((select max(runid) from cron.job_run_details) = 242, 'New runs go on from the last number');
select t_ok(ops.trim_job_log() = 'deleted 1', 'The daily trim takes what has passed three days');
select t_ok(exists (select 1 from cron.job where jobname = 'job-log-trim' and command = 'select ops.trim_job_log()'), 'and it is on the list of timed jobs');
set role authenticated;
do $$ begin perform ops.trim_job_log(true); raise exception 'FAIL - a signed-in person emptied the log';
exception when insufficient_privilege then raise notice 'ok - A signed-in person can''t'; end $$;
reset role;
