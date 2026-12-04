-- 0146 Wave 1, CM-01: the Core notification service (docs/work-orders/2026-12-03-money-and-people-loop.md).
--
-- notify(person, topic, data, trace) is how any stack tells one person something. It renders the district's template
-- for the topic, writes the in-app row, and queues email or text through the outboxes that already exist (0053,
-- 0062), by the person's own choices. Existing outbox calls are untouched.
--
--   * Topics are code (global notification_topics): a key, a label, the module that raises it, the default channels,
--     and `required`. A required topic (a pay stub, a credential expiring) always lands in the in-app inbox; opting
--     out only turns off its email and text.
--   * Templates are the district's (notification_templates, per district), seeded from the topic's default wording
--     for every organization; {placeholders} are filled from the data.
--   * Preferences are each person's (notification_prefs): channels per topic (or '*' for all), quiet hours, and a
--     mobile number with recorded consent. A text goes only to a number with consent, and quiet hours hold a text
--     until they end. Email and the in-app row are never held.
--   * No message carries a sensitive number (decision 0003, G4): a run of 9 or more digits, or a Social Security
--     shaped number, is masked to its last four before anything is written or queued.
--
-- The backlog item "only the database may start a send run" is done here: the senders accept a call only with the
-- shared secret in x-k12-kick when KICK_SECRET is set (supabase/functions/_shared/kick.js), and every call from the
-- database sends it from Vault (secret k12_kick_secret). Until the owner sets both, nothing changes.

-- ------------------------------------------------------------------ the shared secret on every call to a sender
create or replace function _kick_headers() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s text;
begin
  if exists (select 1 from pg_namespace where nspname = 'vault') then
    begin
      execute 'select decrypted_secret from vault.decrypted_secrets where name = ''k12_kick_secret'' limit 1' into s;
    exception when others then s := null;
    end;
  end if;
  return jsonb_build_object('Content-Type', 'application/json') || case when s is null then '{}'::jsonb else jsonb_build_object('x-k12-kick', s) end;
end $$;
revoke all on function _kick_headers() from public, anon, authenticated;

create or replace function public._email_kick() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  if exists (select 1 from new_rows where status = 'Queued') then
    perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/email-send', body := '{}'::jsonb,
      headers := public._kick_headers(), timeout_milliseconds := 5000);
  end if;
  return null;
exception when others then return null;
end $$;
select cron.unschedule(jobid) from cron.job where jobname in ('email-send', 'sms-send');
select cron.schedule('email-send', '* * * * *', $c$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/email-send', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 10000)
  where exists (select 1 from public.email_outbox where status = 'Queued' and next_try_at <= now())
     or exists (select 1 from public.email_outbox where status = 'Sending' and next_try_at < now() - interval '10 minutes');
$c$);
select cron.schedule('sms-send', '* * * * *', $c$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/sms-send', body := '{}'::jsonb,
    headers := public._kick_headers(), timeout_milliseconds := 10000)
  where exists (select 1 from public.sms_outbox where status = 'Queued' and next_try_at <= now())
     or exists (select 1 from public.sms_outbox where status = 'Sending' and next_try_at < now() - interval '10 minutes');
$c$);

-- ------------------------------------------------------------------ topics (global, code)
create table notification_topics (
  topic            text primary key check (topic ~ '^[a-z][a-z_]*\.[a-z_]+$'),
  module           text not null,          -- 'core' or a stacks.id
  label            text not null,
  required         boolean not null default false,
  default_channels text[] not null default '{inapp,email}' check (default_channels <@ array['inapp', 'email', 'sms']),
  subject          text not null,
  body             text not null,
  link             text                     -- may hold {placeholders}
);
alter table notification_topics enable row level security;
create policy notification_topics_read on notification_topics for select to authenticated using (true);
grant select on notification_topics to authenticated, k12_app;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.notice', 'core', 'General notices', false, '{inapp,email}', '{title}', '{body}', '{link}'),
  ('core.report_due', 'core', 'State report due', false, '{inapp,email}', '{collection} is due {due}',
   'The {collection} submission is due on {due}. Your department signs its part on Core › Reporting.', '#/core/reporting'),
  ('people.credential_expiring', 'people', 'A credential is expiring', true, '{inapp,email}', 'Your {credential} expires {expires}',
   'Your {credential} expires on {expires}. Renew it and send HR the new copy.', '#/hr/my-hr'),
  ('payroll.pay_stub', 'payroll', 'Your pay stub', true, '{inapp,email}', 'Your pay stub for {pay_date}',
   'Your pay stub for {pay_date} is ready to view.', '#/campus/my-day');

-- ------------------------------------------------------------------ per district: templates, preferences, the inbox
create table notification_templates (
  topic      text not null references notification_topics(topic),
  subject    text not null,
  body       text not null,
  saved_by   uuid references people(id),
  saved_at   timestamptz not null default now()
);
create table notification_prefs (
  person       uuid not null references people(id) on delete cascade,
  topic        text not null,                    -- a topic, or '*' for every topic
  channels     text[] not null check (channels <@ array['inapp', 'email', 'sms']),
  quiet_start  time,
  quiet_end    time,
  sms_phone    text,                             -- the person's own mobile, for texts only
  sms_consent_at timestamptz,                    -- texts go only with consent recorded
  saved_at     timestamptz not null default now()
);
create table notifications (
  id         uuid primary key default gen_random_uuid(),
  person     uuid not null references people(id) on delete cascade,
  topic      text not null references notification_topics(topic),
  title      text not null,
  body       text not null,
  link       text,
  trace      bigint references events(id),
  channels   text[] not null default '{}',       -- what was actually used
  created_at timestamptz not null default now(),
  read_at    timestamptz
);
select _org_table(t) from unnest(array['notification_templates', 'notification_prefs', 'notifications']::regclass[]) t;
alter table notification_templates add primary key (org_id, topic);
alter table notification_prefs add primary key (org_id, person, topic);
create index on notifications (person, read_at);
select _legal_hold_guard_on('notifications');
create policy notification_templates_read on notification_templates for select to authenticated using ((select current_level()) between 1 and 6);
create policy notification_prefs_own on notification_prefs for select to authenticated using (person = (select current_person_id()));
create policy notifications_own on notifications for select to authenticated using (person = (select current_person_id()));

insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
on conflict do nothing;

-- ------------------------------------------------------------------ helpers
-- Mask anything that could be a Social Security, bank or routing number: keep the last four (G4).
create or replace function _mask_numbers(p text) returns text language sql immutable set search_path = public as $$
  select regexp_replace(regexp_replace(coalesce(p, ''),
           '\m\d{3}-\d{2}-(\d{4})\M', '•••-••-\1', 'g'),
           '\m\d{5,13}(\d{4})\M', '••••\1', 'g')
$$;

create or replace function _fill(p_text text, p_data jsonb) returns text language plpgsql immutable set search_path = public as $$
declare k text; v text; out text := coalesce(p_text, '');
begin
  for k, v in select key, value #>> '{}' from jsonb_each(coalesce(p_data, '{}')) loop
    out := replace(out, '{' || k || '}', coalesce(v, ''));
  end loop;
  return regexp_replace(out, '\{[a-z_]+\}', '', 'g');
end $$;

-- When quiet hours hold a text: the next moment outside them, in the district's time zone.
create or replace function _after_quiet(p_start time, p_end time, p_at timestamptz default now()) returns timestamptz
language plpgsql stable set search_path = public as $$
declare tz text := coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago');
        local timestamp := p_at at time zone tz; t time := local::time; end_at timestamp;
begin
  if p_start is null or p_end is null or p_start = p_end then return p_at; end if;
  if p_start < p_end then
    if t >= p_start and t < p_end then end_at := local::date + p_end; else return p_at; end if;
  else                                                  -- overnight, e.g. 21:00 to 07:00
    if t >= p_start then end_at := local::date + 1 + p_end;
    elsif t < p_end then end_at := local::date + p_end;
    else return p_at; end if;
  end if;
  return end_at at time zone tz;
end $$;

-- ------------------------------------------------------------------ notify(): server functions only
create or replace function notify(p_person uuid, p_topic text, p_data jsonb default '{}', p_trace bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare t notification_topics; tpl notification_templates; pr notification_prefs; p people;
        ch text[]; used text[] := '{}'; title text; body text; link text; nid uuid;
begin
  select * into t from notification_topics where topic = p_topic;
  if not found then raise exception 'No notification topic %', p_topic; end if;
  select * into p from people where id = p_person and active;
  if not found then return jsonb_build_object('sent', false, 'reason', 'No active person'); end if;
  select * into tpl from notification_templates where topic = p_topic;
  select * into pr from notification_prefs where person = p_person and topic in (p_topic, '*') order by (topic = '*') limit 1;
  ch := coalesce(pr.channels, t.default_channels);
  title := _mask_numbers(_fill(coalesce(tpl.subject, t.subject), p_data));
  body := _mask_numbers(_fill(coalesce(tpl.body, t.body), p_data));
  link := nullif(_fill(t.link, p_data), '');

  if 'inapp' = any (ch) or t.required then
    insert into notifications (person, topic, title, body, link, trace) values (p_person, p_topic, title, body, link, p_trace) returning id into nid;
    used := used || 'inapp'::text;
  end if;
  if 'email' = any (ch) and coalesce(p.email, '') <> '' then
    if _queue_email('notification:' || p_topic, null, p.email, p.full_name, title, body,
                    case when link like '#%' then rtrim(coalesce(nullif(_setting('portal_base_url') #>> '{}', ''), 'https://app.k12stack.org'), '/') || '/' || link else link end,
                    case when link is not null then 'Open K12 Stack' end) is not null then
      used := used || 'email'::text;
    end if;
  end if;
  if 'sms' = any (ch) and pr.sms_consent_at is not null and coalesce(pr.sms_phone, '') <> '' then
    insert into sms_outbox (kind, to_phone, body, next_try_at)
      values ('notification:' || p_topic, pr.sms_phone, left(title || '. ' || body, 320), _after_quiet(pr.quiet_start, pr.quiet_end));
    used := used || 'sms'::text;
  end if;
  if nid is not null then update notifications set channels = used where id = nid; end if;
  return jsonb_build_object('sent', true, 'id', nid, 'channels', used);
end $$;
revoke all on function notify(uuid, text, jsonb, bigint) from public, anon, authenticated;

-- ------------------------------------------------------------------ the person's own inbox and choices
create or replace function my_notifications(p_limit int default 30) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'unread', (select count(*) from notifications where person = current_person_id() and read_at is null),
    'items', coalesce((select jsonb_agg(to_jsonb(n) - 'org_id' - 'person' order by n.created_at desc)
                         from (select * from notifications where person = current_person_id() order by created_at desc limit greatest(1, least(p_limit, 200))) n), '[]'),
    'topics', (select jsonb_agg(jsonb_build_object('topic', topic, 'label', label, 'required', required, 'default_channels', default_channels) order by label) from notification_topics),
    'prefs', coalesce((select jsonb_agg(to_jsonb(x) - 'org_id' - 'person') from notification_prefs x where x.person = current_person_id()), '[]'))
  where current_person_id() is not null
$$;

create or replace function mark_notification_read(p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  update notifications set read_at = now() where person = current_person_id() and read_at is null and (p_id is null or id = p_id);
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'marked', n);
end $$;

-- Your own choices. Required topics keep their in-app row whatever you choose (CM-01).
create or replace function save_notification_prefs(p_topic text, p_channels text[], p_quiet_start time default null, p_quiet_end time default null,
                                                   p_sms_phone text default null, p_sms_consent boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); phone text := nullif(regexp_replace(coalesce(p_sms_phone, ''), '[^0-9+]', '', 'g'), '');
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in.'); end if;
  if p_topic <> '*' and not exists (select 1 from notification_topics where topic = p_topic) then
    return jsonb_build_object('allowed', false, 'reason', 'There is no such notification.');
  end if;
  if not (coalesce(p_channels, '{}') <@ array['inapp', 'email', 'sms']) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose from in the app, email and text.');
  end if;
  if 'sms' = any (p_channels) and (phone is null or not coalesce(p_sms_consent, false)) then
    return jsonb_build_object('allowed', false, 'reason', 'To get texts, give your mobile number and agree to receive texts from the district.');
  end if;
  insert into notification_prefs (person, topic, channels, quiet_start, quiet_end, sms_phone, sms_consent_at)
    values (me, p_topic, coalesce(p_channels, '{}'), p_quiet_start, p_quiet_end, phone, case when p_sms_consent then now() end)
    on conflict (org_id, person, topic) do update set channels = excluded.channels, quiet_start = excluded.quiet_start,
      quiet_end = excluded.quiet_end, sms_phone = excluded.sms_phone,
      sms_consent_at = case when excluded.sms_phone is null then null else coalesce(notification_prefs.sms_consent_at, excluded.sms_consent_at) end,
      saved_at = now();
  perform write_audit('core.notification.prefs', 'Allowed', format('%s: %s', p_topic, array_to_string(p_channels, ',')));
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function my_notifications(int), mark_notification_read(uuid),
  save_notification_prefs(text, text[], time, time, text, boolean) to authenticated;

select _hand_functions_to_app();
