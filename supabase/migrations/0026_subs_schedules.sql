-- Every 5 minutes: move favorites-only jobs to everyone, offer jobs to subs who just became eligible, mark missed jobs Unfilled.
-- Every minute: send queued texts (sms-send sends nothing until the district stores its Twilio secrets).
select cron.unschedule(jobid) from cron.job where jobname in ('sub-sweep', 'sms-send');
select cron.schedule('sub-sweep', '*/5 * * * *', 'select public.sub_sweep_all()');
select cron.schedule('sms-send', '* * * * *', $$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/sms-send', body := '{}'::jsonb,
    headers := '{"Content-Type": "application/json"}'::jsonb, timeout_milliseconds := 10000)
  where exists (select 1 from public.sms_outbox where status = 'Queued' and next_try_at <= now())
     or exists (select 1 from public.sms_outbox where status = 'Sending' and next_try_at < now() - interval '10 minutes');
$$);
