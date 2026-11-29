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

-- A visitor's sandbox made before a demo login existed can't sign in as that login: make them a fresh copy instead of failing.
do $$ declare d text; a text := E'  end if;\n  if o is null then\n    if (select count(*)'; begin
  d := pg_get_functiondef('start_demo'::regproc);
  if position('fresh copy' in d) = 0 then
    if position(a in d) = 0 then raise exception 'start_demo changed; patch by hand'; end if;
    d := replace(d, a, E'  end if;\n  -- A sandbox made before this login existed can''t sign in as it: make a fresh copy\n  if o is not null and tpl.kind = ''demo'' and d.person is not null\n     and not exists (select 1 from people where org_id = o and template_id = d.person) then o := null; end if;\n  if o is null then\n    if (select count(*)');
    execute d;
  end if;
end $$;
