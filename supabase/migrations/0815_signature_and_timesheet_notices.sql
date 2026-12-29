-- 0815: whoever sent a document hears how it ended, and an employee hears that their week is not sent yet.
-- (Build 1, notices that arrive)
--
-- Signatures (0204). A signer who has not signed is already reminded every few days, by the envelope's own days (_sig_sweep, hourly,
-- in each district): nothing to add there. The sender heard only by email, of a decline at once and of a finished envelope when its
-- sealed copy was filed; of one that ran out, nothing at all. Now the sender is told in the app, and on their phone if they turned
-- that on, when everyone has signed, when someone declines and when the days to sign run out. The last one also goes by email.
-- signature_notices_on turns these off. The emails of 0204 stay.
--
-- Timesheets (0020). The supervisor hears of weeks that wait and HR hears of weeks that are late; the employee who did not send theirs
-- heard nothing. On the first weekday morning after the week ends, anyone with hours in it that they have not sent hears once.
-- A week from before this, or past its approval days, is not brought up. A week sent back by the supervisor is not this notice.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0815: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, v.k, 'true'::jsonb, v.b, v.c, v.l, v.d, 'boolean', v.w from organizations o, (values
  ('signature_notices_on', 'District practice.', 'Signatures', 'Tell the sender how an envelope ended', 'The person who sent a document is told when everyone has signed, when someone declines and when the days to sign run out.', 'cfo'),
  ('hr_time_notices_on', 'District practice.', 'Human Resources', 'Remind an employee whose week is not sent', 'One reminder on the first weekday after the week ends, to anyone with hours in it that they have not sent.', 'department:human_resources')) v(k, b, c, l, d, w)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.k);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.signature_completed', 'core', 'Everyone signed a document you sent', false, '{inapp}', 'Everyone signed: {title}', 'The signed copy is being filed. You will find it with the envelope.', '#/signatures?e={envelope}'),
  ('core.signature_declined', 'core', 'Someone declined to sign a document you sent', false, '{inapp}', 'Declined: {title}', '{name} declined to sign. Open the envelope to read why.', '#/signatures?e={envelope}'),
  ('core.signature_expired', 'core', 'The days to sign a document you sent ran out', false, '{inapp,email}', 'Not signed in time: {title}', '{why} Its links no longer work. Send it again if it is still needed.', '#/signatures?e={envelope}'),
  ('people.timesheet_not_sent', 'people', 'Your hours for last week are not sent yet', false, '{inapp,email}', 'Send your hours for the week of {week}', 'You have hours in that week and have not sent them. Check them, then send them, so your supervisor can approve them by {due}.', '#/campus/my-hr')
on conflict (topic) do nothing;

-- ------------------------------------------------------------------ signatures
create function _sig_tell_sender(p_envelope uuid, p_topic text, p_more jsonb default '{}') returns void language plpgsql security definer set search_path = public as $$
declare e sig_envelopes;
begin
  select * into e from sig_envelopes where id = p_envelope;
  if e.id is null or e.sample or e.created_by is null or not coalesce((_setting('signature_notices_on') #>> '{}')::boolean, true) then return; end if;
  perform notify(e.created_by, p_topic, jsonb_build_object('title', e.title, 'envelope', e.id) || p_more);
end $$;
-- Each of the three happens to an envelope once: its status leaves "Sent" for good
select pg_temp.swap('_sig_complete(uuid)', $x$  perform _publish('core.signature.completed'$x$, $x$  perform _sig_tell_sender(e.id, 'core.signature_completed');
  perform _publish('core.signature.completed'$x$);
select pg_temp.swap('public_signature_decline(text,text)', $x$    perform _publish('core.signature.declined'$x$, $x$    perform _sig_tell_sender(e.id, 'core.signature_declined', jsonb_build_object('name', r.name));
    perform _publish('core.signature.declined'$x$);
select pg_temp.swap('public_signature_decline(text,text)', $x$Open Signatures to follow up into a new draft or follow up.$x$, $x$Open Signatures to see the envelope or to start a new one.$x$);
select pg_temp.swap('_sig_sweep()', $x$      perform _publish('core.signature.expired'$x$, $x$      perform _sig_tell_sender(e.id, 'core.signature_expired', jsonb_build_object('why', _sig_expired_words(e.id)));
      perform _publish('core.signature.expired'$x$);

-- ------------------------------------------------------------------ timesheets
-- Every weekday morning, inside one district (the timer that calls it is not here)
create function _daily_timesheet_notices() returns int language plpgsql security definer set search_path = public as $$
declare today date := _hr_local_today(); days int := hr_setting_int('hr_time_approval_days', 2); wk date; r record; n int := 0;
begin
  if not coalesce((_setting('hr_time_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  wk := _hr_week_start(today) - 7;                                   -- the week that just ended
  if today > wk + 7 + days then return 0; end if;                    -- its approval days are over: HR has it (hr_time_sweep)
  for r in select distinct x.person from time_punches x join people p on p.id = x.person and p.active
            where x.voided_at is null and x.punched_at >= (wk::timestamp at time zone _hr_tz()) and x.punched_at < ((wk + 7)::timestamp at time zone _hr_tz()) loop
    perform _hr_timesheet_sync(r.person, wk);
  end loop;
  for r in select t.person from timesheets t where t.week_start = wk and t.status = 'Open' and t.minutes_worked > 0 and _hr_time_employee(t.person) is null
            and not exists (select 1 from time_alerts a where a.key = format('send:%s:%s', t.person, wk)) loop
    insert into time_alerts (key) values (format('send:%s:%s', r.person, wk));
    if (notify(r.person, 'people.timesheet_not_sent', jsonb_build_object('week', to_char(wk, 'FMMonth FMDD'), 'due', to_char(wk + 7 + days, 'FMMonth FMDD'))) ->> 'sent')::boolean then n := n + 1; end if;
  end loop;
  return n;
end $$;

revoke all on function _sig_tell_sender(uuid, text, jsonb), _daily_timesheet_notices() from public, anon, authenticated;
select _hand_functions_to_app();
