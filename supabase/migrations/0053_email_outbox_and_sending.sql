-- Applied to the dev project on 2026-11-29 as migration 20261129003651_email_outbox_and_sending.

-- pg_net sends the mail (Supabase). Where it isn't installed (a test database) the net schema is a stand-in.
do $$ begin create extension if not exists pg_net with schema extensions;
exception when undefined_file or feature_not_supported then raise notice 'pg_net not installed: email sending is off'; end $$;

create table if not exists public.email_outbox (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  kind text not null,
  application uuid references applications(id) on delete cascade,
  to_email text not null,
  to_name text,
  reply_to text,
  subject text not null,
  body text not null,
  link text,
  link_label text,
  status text not null default 'Queued' check (status in ('Queued', 'Sending', 'Sent', 'Failed', 'Skipped')),
  attempts int not null default 0,
  next_try_at timestamptz not null default now(),
  provider_id text,
  error text,
  created_by uuid default current_person_id(),
  created_at timestamptz not null default now(),
  sent_at timestamptz
);
create index if not exists email_outbox_queue on public.email_outbox (next_try_at) where status = 'Queued';
create index if not exists email_outbox_app on public.email_outbox (application);
create index if not exists email_outbox_org_day on public.email_outbox (org_id, created_at);
alter table public.email_outbox enable row level security;
grant select, insert, update on public.email_outbox to k12_app;
grant all on public.email_outbox to service_role;
create policy app_all on public.email_outbox to k12_app using (true) with check (true);
create policy org_wall on public.email_outbox as restrictive using (org_id = (select current_org())) with check (org_id = (select current_org()));

insert into settings (key, value, basis, category, label, description, value_type, owner, org_id)
select k, v, b, 'Human Resources', l, d, t, 'department:human_resources', o.id
from organizations o,
  (values ('hr_email_reply_to', '""'::jsonb, 'District practice: the inbox that receives replies to hiring emails.', 'Hiring reply-to email', 'Where candidates'' and references'' replies go. Blank uses the posting''s requester.', 'text'),
          ('email_daily_limit', '300'::jsonb, 'District practice: protects the district''s sending reputation and the platform''s email quota.', 'Emails per day', 'The most emails the district sends in a day. Past it, emails are logged but not sent.', 'number')) s(k, v, b, l, d, t)
where not exists (select 1 from settings x where x.org_id = o.id and x.key = s.k);

create or replace function public._queue_email(p_kind text, p_app uuid, p_to text, p_name text, p_subject text, p_body text,
  p_link text default null, p_link_label text default null, p_reply_to text default null)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare o organizations; st text := 'Queued'; err text; lim int; id_ uuid;
begin
  if coalesce(trim(p_to), '') !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return null; end if;
  select * into o from organizations where id = current_org();
  if o.id is null then return null; end if;
  if o.kind <> 'district' then st := 'Skipped'; err := 'Demo districts log emails but don''t send them.';
  else
    lim := coalesce((select (value #>> '{}')::int from settings where key = 'email_daily_limit'), 300);
    if (select count(*) from email_outbox where created_at > now() - interval '1 day' and status <> 'Skipped') >= lim then
      st := 'Skipped'; err := 'The district''s daily email limit was reached.';
    end if;
  end if;
  insert into email_outbox (kind, application, to_email, to_name, reply_to, subject, body, link, link_label, status, error)
  values (p_kind, p_app, lower(trim(p_to)), nullif(trim(p_name), ''),
    coalesce(nullif(trim(p_reply_to), ''), nullif((select value #>> '{}' from settings where key = 'hr_email_reply_to'), '')),
    left(p_subject, 200), p_body, p_link, p_link_label, st, err)
  returning id into id_;
  return id_;
end $$;

create or replace function public._email_on_event() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare ap applications; j job_postings; dist text; subj text; body text; who text; reply text; ln text;
begin
  if not new.visible_to_candidate or new.kind not in ('Status', 'Interview', 'Offer', 'Email', 'Letter') then return new; end if;
  select * into ap from applications where id = new.application;
  if ap.id is null then return new; end if;
  if auth.uid() = ap.candidate and new.body not like 'Application received.%' then return new; end if;
  select * into j from job_postings where id = ap.posting;
  dist := coalesce((select display_name from brand_kits limit 1), (select value #>> '{}' from settings where key = 'district_name'), 'the district');
  who := ap.snapshot->>'full_name';
  reply := (select email from people where id = j.requested_by);
  if new.kind in ('Email', 'Letter') then
    ln := split_part(new.body, E'\n', 1);
    if position(E'\n\n' in new.body) > 0 then subj := ln; body := substr(new.body, position(E'\n\n' in new.body) + 2);
    else subj := 'A message about your application for ' || j.title; body := new.body; end if;
  elsif new.body like 'Application received.%' then
    subj := 'We received your application for ' || j.title;
    body := format(E'Thank you for applying for %s (%s) with %s. Your application number is %s.\n\nWe review every application. You can follow where yours stands at any time.', j.title, j.job_no, dist, ap.app_no);
  elsif new.kind = 'Interview' then subj := 'Interview scheduled: ' || j.title; body := new.body || E'\n\nIf you need to change the time, reply to this email.';
  elsif new.kind = 'Offer' then subj := 'Your offer for ' || j.title; body := new.body || E'\n\nAnswer the offer from My applications.';
  elsif new.body like 'Hired.%' then subj := 'Welcome to ' || dist; body := new.body;
  else subj := 'Update on your application for ' || j.title; body := new.body;
  end if;
  perform _queue_email('candidate_update', ap.id, ap.snapshot->>'email', who, subj,
    'Hello ' || coalesce(split_part(who, ' ', 1), '') || E',\n\n' || body,
    'https://app.k12stack.org/#/careers/me', 'See my applications', reply);
  return new;
end $$;
create trigger email_on_event after insert on public.application_events for each row execute function public._email_on_event();

create or replace function public._email_on_reference() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare ap applications; j job_postings; dist text; who text;
begin
  if new.status <> 'Requested' or (old.status is not distinct from 'Requested' and old.requested_at is not distinct from new.requested_at) then return new; end if;
  if new.email is null then return new; end if;
  select * into ap from applications where id = new.application;
  select * into j from job_postings where id = ap.posting;
  dist := coalesce((select display_name from brand_kits limit 1), (select value #>> '{}' from settings where key = 'district_name'), 'the district');
  who := coalesce(ap.snapshot->>'full_name', 'A candidate');
  perform _queue_email('reference_request', ap.id, new.email, new.name,
    who || ' listed you as a reference',
    format(E'Hello %s,\n\n%s applied for %s with %s and listed you as a reference. The district would value your view of their work.\n\nThe form takes about five minutes. The link works once and needs no account. Your answers go to the district''s hiring team, not to the candidate.',
      split_part(new.name, ' ', 1), who, j.title, dist),
    'https://app.k12stack.org/#/reference/' || new.token, 'Answer the reference form',
    (select email from people where id = j.requested_by));
  return new;
end $$;
create trigger email_on_reference after update of status, requested_at on public.application_references for each row execute function public._email_on_reference();

create or replace function public._email_kick() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  if exists (select 1 from new_rows where status = 'Queued') then
    perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/email-send', body := '{}'::jsonb,
      headers := '{"Content-Type": "application/json"}'::jsonb, timeout_milliseconds := 5000);
  end if;
  return null;
exception when others then return null;
end $$;
create trigger email_kick after insert on public.email_outbox referencing new table as new_rows for each statement execute function public._email_kick();

select cron.schedule('email-send', '* * * * *', $c$
  select net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/email-send', body := '{}'::jsonb,
    headers := '{"Content-Type": "application/json"}'::jsonb, timeout_milliseconds := 10000)
  where exists (select 1 from public.email_outbox where status = 'Queued' and next_try_at <= now())
     or exists (select 1 from public.email_outbox where status = 'Sending' and next_try_at < now() - interval '10 minutes');
$c$);

create or replace function public.application_emails(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
begin
  if hiring_access(p_id) not in ('hr', 'manager') then return jsonb_build_object('allowed', false, 'reason', 'You don''t have this application.'); end if;
  return jsonb_build_object('allowed', true, 'emails', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'to', e.to_email, 'name', e.to_name,
    'subject', e.subject, 'status', e.status, 'error', e.error, 'created', e.created_at, 'sent', e.sent_at) order by e.created_at desc), '[]')
    from email_outbox e where e.application = p_id));
end $$;
grant execute on function public.application_emails(uuid) to authenticated;
