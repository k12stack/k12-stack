-- 0811: a trustee hears when a board packet is ready, replaced or withdrawn (rivals audit, December 2026).
-- Every serving trustee hears the same thing, at the moment Board Services publishes or withdraws. The words are the day and hour of the
-- meeting and nothing else: no item, no title, no reason, and never a word about a closed session, not even that there is one.
-- By email to the address Board Services has on file, in the trustee portal (the packet reads "Not opened yet"), and in any browser the
-- trustee turned on there (a packet has a place in push_subscriptions, as a parent's and a student's do since 0686). A trustee who is also on
-- the staff list has it as a staff notice instead, by their own choices.
-- A draft tells nobody. A meeting that is over tells nobody. governance_notices_on turns it off.
-- Space: one setting, one column on push_subscriptions, one email row for each trustee each time.
-- Checks: stacks/governance/tests/packet_notices.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0811: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'governance_notices_on', 'true', 'A district choice. No law asks for the message.', 'Governance', 'Tell trustees when a packet is ready or changes', 'By email, and in a browser they turned on in the trustee portal. It gives the day of the meeting and nothing from the packet.', 'boolean', 'department:board_services'
  from organizations o on conflict do nothing;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('governance.packet', 'governance', 'A board packet is ready or has changed', false, '{inapp,email}', '{what}', '{detail}', '#/d/{district}/trustee')
on conflict (topic) do nothing;

-- A device belongs to one person: staff, a parent, a student or a trustee
alter table push_subscriptions add column member uuid references board_members(id) on delete cascade, drop constraint push_subscriptions_one_owner,
  add constraint push_subscriptions_one_owner check (num_nonnulls(person, student, guardian, member) = 1);
create index on push_subscriptions (member) where member is not null;
do $do$ begin
  perform pg_temp.swap('save_push_subscription(text,text,text,text)', 'student = null, guardian = null,', 'student = null, guardian = null, member = null,');
  perform pg_temp.swap('save_class_push(text,text,text,text,text)', 'person = null, student = excluded.student,', 'person = null, member = null, student = excluded.student,');
end $do$;
create function save_trustee_push(p_district text, p_endpoint text, p_p256dh text, p_auth text, p_device text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district);
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  if coalesce(p_endpoint, '') !~* '^https://([a-z0-9-]+\.)*(push\.services\.mozilla\.com|googleapis\.com|push\.apple\.com|notify\.windows\.com)/' or length(p_endpoint) > 1000 then
    return jsonb_build_object('allowed', false, 'reason', 'This browser''s notification service is not one K12 Stack sends to.'); end if;
  if length(coalesce(p_p256dh, '')) not between 80 and 100 or length(coalesce(p_auth, '')) not between 16 and 40 then return jsonb_build_object('allowed', false, 'reason', 'The browser did not give a complete subscription. Try again.'); end if;
  if (select count(*) from push_subscriptions where member = me) >= 10 and not exists (select 1 from push_subscriptions where endpoint = p_endpoint) then return jsonb_build_object('allowed', false, 'reason', 'Ten devices are already turned on. Turn one off first.'); end if;
  insert into push_subscriptions (member, endpoint, p256dh, auth, device) values (me, p_endpoint, p_p256dh, p_auth, nullif(left(trim(coalesce(p_device, '')), 60), ''))
    on conflict (org_id, endpoint) do update set person = null, student = null, guardian = null, member = excluded.member, p256dh = excluded.p256dh, auth = excluded.auth, device = coalesce(excluded.device, push_subscriptions.device), failures = 0;
  return jsonb_build_object('allowed', true);
end $$;
create function remove_trustee_push(p_district text, p_endpoint text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := _gov_trustee_for(p_district); n int;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in as a trustee.'); end if;
  delete from push_subscriptions where endpoint = p_endpoint and member = me;
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'removed', n);
end $$;

-- How many trustees were told. p_how: ready, replaced or withdrawn.
create function _gov_tell_trustees(p_meeting uuid, p_how text) returns int language plpgsql security definer set search_path = public as $$
declare m board_meetings; b record; n int := 0; what text; detail text; slug_ text := (select slug from organizations where id = current_org()); w jsonb := _push_words('governance.packet'); r jsonb;
begin
  select * into m from board_meetings where id = p_meeting;
  if m.id is null or m.meeting_date < _gov_today() or m.status = 'Cancelled' or not coalesce((_setting('governance_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  what := format('Board packet %s: %s meeting', p_how, to_char(m.meeting_date, 'FMMonth FMDD'));
  detail := format(case p_how when 'ready' then 'The packet for the Board meeting on %s is ready to read. Sign in to the trustee portal to open it.'
                              when 'replaced' then 'There is a new version of the packet for the Board meeting on %s. It takes the place of the one before. Sign in to the trustee portal to open it.'
                              else 'The packet for the Board meeting on %s was withdrawn. You will hear when a new one is ready.' end,
                   to_char(m.meeting_date, 'FMDay, FMMonth FMDD') || case when m.starts_at is null then '' else ' at ' || to_char(m.starts_at, 'FMHH12:MI AM') end);
  for b in select x.id, x.name, x.email, p.id as staff, p.email as staff_email from board_members x left join people p on p.id = x.person and p.active where x.active order by x.name loop
    r := null;
    if b.staff is not null then r := notify(b.staff, 'governance.packet', jsonb_build_object('what', what, 'detail', detail, 'district', slug_)); end if;
    if b.staff is null or coalesce(b.staff_email, '') = '' then
      if _queue_email('governance:packet', null, b.email, _hire_strip(b.name), what, detail, _portal_link('trustee'), 'Open the trustee portal') is not null then r := '{}'; end if;
    end if;
    insert into push_outbox (subscription, topic, title, body) select s.id, 'governance.packet', w ->> 'title', w ->> 'body' from push_subscriptions s where s.member = b.id;
    if r is not null then n := n + 1; end if;
  end loop;
  return n;
end $$;
do $do$ begin
  perform pg_temp.swap('publish_board_packet(uuid)', $x$  return a;
end$x$, $x$  return a || jsonb_build_object('told', _gov_tell_trustees(p.meeting, case when exists (select 1 from board_packets x where x.meeting = p.meeting and x.id <> p.id and x.published_at is not null) then 'replaced' else 'ready' end));
end$x$);
  perform pg_temp.swap('withdraw_board_packet(uuid,text)', $x$  return a;
end$x$, $x$  return a || jsonb_build_object('told', case when p.status = 'Published' then _gov_tell_trustees(p.meeting, 'withdrawn') else 0 end);
end$x$);
  perform pg_temp.swap('_gc_g_packets(text)', 'Publishing makes it visible to every trustee with a sign-in. A person does this, not the system.',
    'Publishing makes it visible to every trustee with a sign-in, and each one is told unless the district turned that off. A person does this, not the system.');
  perform pg_temp.swap('_gov_portal_trustee(text)', $x$then '. You opened it' else '' end$x$, $x$then '. You opened it' else '. Not opened yet' end$x$);
end $do$;

revoke all on function _gov_tell_trustees(uuid, text), save_trustee_push(text, text, text, text, text), remove_trustee_push(text, text) from public, anon, authenticated;
grant execute on function save_trustee_push(text, text, text, text, text), remove_trustee_push(text, text) to authenticated;
select _hand_functions_to_app();
