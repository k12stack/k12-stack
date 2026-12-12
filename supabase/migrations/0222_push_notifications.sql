-- 0222 The App, phase 8: phone notifications (docs/work-orders/2026-12-10-app.md; docs/design/app.md, Notifications).
--
-- The phone is one more channel of Core notifications, beside in the app, email and text. A person turns it on for a
-- device; that device's browser gives a subscription (an address at the browser maker's push service and two keys),
-- which is kept here. notify() then queues one push for each of the person's devices whenever it writes an in-app
-- notification, and the push-send function sends it (Web Push, signed with the deployment's VAPID key).
--
-- Rules set here:
--   * The lock-screen wording rule. A push carries the stack's name and the kind of ask (the topic's label), and
--     nothing else: no title, body, name, amount or date from a record, and nothing from an employee file. The
--     words are read in the App after it is opened.
--   * Turning a device on is that person's own choice, on that device, and it is turned off the same way. Quiet
--     hours a person set for all notifications hold a push until they end.
--   * A subscription is a delivery address, like a person's notification choices: it is not a district record, so
--     it has no retention class and no legal-hold guard, and it is deleted when the browser drops it.
--   * Nothing is sent until the owner sets the push keys (function secrets VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY,
--     VAPID_SUBJECT). Until then the App says phone notifications are not connected and nothing is queued.

create table push_subscriptions (
  id         uuid primary key default gen_random_uuid(),
  person     uuid not null references people(id) on delete cascade,
  endpoint   text not null check (endpoint ~ '^https://[^/]+/' and length(endpoint) <= 1000),
  p256dh     text not null check (length(p256dh) between 80 and 100),
  auth       text not null check (length(auth) between 16 and 40),
  device     text,                                  -- the person's own name for it, or what the browser calls itself
  created_at timestamptz not null default now(),
  last_sent_at timestamptz,
  failures   int not null default 0
);
create table push_outbox (
  id           uuid primary key default gen_random_uuid(),
  subscription uuid not null references push_subscriptions(id) on delete cascade,
  topic        text not null,
  title        text not null,                       -- the stack's name
  body         text not null,                       -- the kind of ask
  status       text not null default 'Queued' check (status in ('Queued', 'Sending', 'Sent', 'Failed')),
  attempts     int not null default 0,
  next_try_at  timestamptz not null default now(),
  error        text,
  created_at   timestamptz not null default now(),
  sent_at      timestamptz
);
select _org_table(t) from unnest(array['push_subscriptions', 'push_outbox']::regclass[]) t;
create unique index push_subscriptions_one on push_subscriptions (org_id, endpoint);
create index on push_subscriptions (person);
create index on push_outbox (status, next_try_at);
revoke select, insert, update, delete on push_subscriptions, push_outbox from authenticated;

-- The words a phone may show for a topic: the stack that raised it and the kind of ask. Never a record's own words.
create or replace function _push_words(p_topic text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'title', coalesce((select c.name from catalog_departments d join stack_catalog c on c.app_id = d.app_id where d.stack_id = t.module order by c.sort limit 1),
                      (select s.name from stacks s where s.id = t.module), 'K12 Stack'),
    'body', t.label)
  from notification_topics t where t.topic = p_topic
$$;
revoke all on function _push_words(text) from public, anon, authenticated;

-- ------------------------------------------------------------------ a person's own devices
create or replace function my_push() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'devices', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'device', s.device, 'since', s.created_at, 'last_sent_at', s.last_sent_at, 'endpoint_end', right(s.endpoint, 12)) order by s.created_at)
                           from push_subscriptions s where s.person = current_person_id()), '[]'))
   where current_person_id() is not null
$$;

create or replace function save_push_subscription(p_endpoint text, p_p256dh text, p_auth text, p_device text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); id_ uuid;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  -- Only a browser maker's push service: the sender calls this address, so it is never one a person typed
  if coalesce(p_endpoint, '') !~* '^https://([a-z0-9-]+\.)*(push\.services\.mozilla\.com|googleapis\.com|push\.apple\.com|notify\.windows\.com)/' or length(p_endpoint) > 1000 then
    return jsonb_build_object('allowed', false, 'reason', 'This browser''s notification service is not one K12 Stack sends to.');
  end if;
  if length(coalesce(p_p256dh, '')) not between 80 and 100 or length(coalesce(p_auth, '')) not between 16 and 40 then
    return jsonb_build_object('allowed', false, 'reason', 'The browser did not give a complete subscription. Try again.');
  end if;
  if (select count(*) from push_subscriptions where person = me) >= 10 and not exists (select 1 from push_subscriptions where endpoint = p_endpoint) then
    return jsonb_build_object('allowed', false, 'reason', 'Ten devices are already turned on. Turn one off first.');
  end if;
  -- A device belongs to whoever turned it on last: a shared phone stops notifying the person before
  insert into push_subscriptions (person, endpoint, p256dh, auth, device) values (me, p_endpoint, p_p256dh, p_auth, nullif(left(trim(coalesce(p_device, '')), 60), ''))
    on conflict (org_id, endpoint) do update set person = excluded.person, p256dh = excluded.p256dh, auth = excluded.auth, device = coalesce(excluded.device, push_subscriptions.device), failures = 0
    returning id into id_;
  perform write_audit('core.notification.push', 'Allowed', 'Turned on for a device');
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function remove_push_subscription(p_endpoint text default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); n int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  delete from push_subscriptions where person = me and (endpoint = p_endpoint or id = p_id);
  get diagnostics n = row_count;
  if n > 0 then perform write_audit('core.notification.push', 'Allowed', 'Turned off for a device'); end if;
  return jsonb_build_object('allowed', true, 'removed', n);
end $$;
grant execute on function my_push(), save_push_subscription(text, text, text, text), remove_push_subscription(text, uuid) to authenticated;

-- ------------------------------------------------------------------ notify(): one more channel
-- Queued only beside an in-app notification, so the phone never knows of something the inbox does not hold.
do $do$
declare def text := pg_get_functiondef('notify(uuid,text,jsonb,bigint)'::regprocedure);
        old text := $s$  if nid is not null then update notifications set channels = used where id = nid; end if;$s$;
begin
  if position(old in def) = 0 then raise exception '0222: notify() is not the function this migration expects'; end if;
  execute replace(def, old, $s$  if nid is not null and exists (select 1 from push_subscriptions where person = p_person) then
    insert into push_outbox (subscription, topic, title, body, next_try_at)
      select s.id, p_topic, w ->> 'title', w ->> 'body',
             _after_quiet((select q.quiet_start from notification_prefs q where q.person = p_person and q.topic = '*'), (select q.quiet_end from notification_prefs q where q.person = p_person and q.topic = '*'))
        from push_subscriptions s, _push_words(p_topic) w where s.person = p_person;
    used := used || 'push'::text;
  end if;
$s$ || old);
end $do$;
revoke all on function notify(uuid, text, jsonb, bigint) from public, anon, authenticated;

-- ------------------------------------------------------------------ the sender, started only by the database
create or replace function public._push_kick() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  if exists (select 1 from new_rows where status = 'Queued' and next_try_at <= now()) then
    perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/push-send', body := '{}'::jsonb,
      headers := public._kick_headers(), timeout_milliseconds := 5000);
  end if;
  return null;
exception when others then return null;
end $$;
revoke all on function _push_kick() from public, anon, authenticated;
create trigger push_outbox_kick after insert on push_outbox referencing new table as new_rows for each statement execute function _push_kick();
select cron.unschedule(jobid) from cron.job where jobname = 'push-send';
select cron.schedule('push-send', '* * * * *', $c$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/push-send', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 10000)
  where exists (select 1 from public.push_outbox where status = 'Queued' and next_try_at <= now())
     or exists (select 1 from public.push_outbox where status = 'Sending' and next_try_at < now() - interval '10 minutes');
$c$);

select _hand_functions_to_app();
