-- 0817: messages and alerts that arrive, and a report that says what happened (Build 1, notices that arrive).
--
-- Email
--   * An emergency alert is never held back by the district's emails-a-day limit. Before, the emails past the limit were logged
--     as Skipped while the report said Delivered. email-send also takes alerts first (supabase/functions/_shared/mail.js).
--   * What a family or the staff is sent by the district carries the reply address the Communications office sets
--     (comm_reply_to). Blank: no reply address, and the email says replies are not read. Only hiring, HR and substitute mail
--     still falls back to the hiring inbox (hr_email_reply_to); before, every email did, a message to families included.
-- Truth
--   * comm_deliveries keeps which email (and now which phone notice) it became, and the screens read what happened to it:
--     Sent, Waiting, or Not sent and why. The lighter way of the two: a join by primary key when someone looks, no write for
--     each email. "Sent" means it left for the person's mail service or phone. Nothing here says anyone read it.
-- Phone (Web Push, 0222; it reaches a browser that turned notices on. The iPhone app reads My notices when it is opened.)
--   * A family with notices turned on hears of a message ("You have a message from school") and of an alert (its own title).
--     A message waits for quiet hours to end; an alert never does. No message text is put on a lock screen, only an alert's title.
--   * Staff: an alert shows its own title and words, and does not wait for quiet hours.
--   * An alert can have an approved Spanish version, written and approved with it. A family whose language is Spanish gets it.
-- Words
--   * An ordinary phone number typed without dashes (call 2815550142) is left as it is in a message or an alert. Social Security
--     numbers, card numbers and long account numbers are still masked, and so is a ten-digit number called an account. The
--     general filter (_mask_numbers) is unchanged for every other stack.
-- Texts and voice calls stay off (C-01). Space: two columns on comm_deliveries, two on alert_templates, one setting.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0817: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- Several at once, for a function that only works with all of them in: from, to, from, to...
create or replace function pg_temp.swaps(p_fn regprocedure, variadic p text[]) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  for i in 1 .. array_length(p, 1) / 2 loop
    n := (length(def) - length(replace(def, p[2 * i - 1], ''))) / length(p[2 * i - 1]);
    if n <> 1 then raise exception '0817: % changed (found % of "%"); update this migration', p_fn, n, left(p[2 * i - 1], 60); end if;
    def := replace(def, p[2 * i - 1], p[2 * i]);
  end loop;
  execute def;
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'comm_reply_to', '""'::jsonb, 'A district choice. No law sets it.', 'Communications', 'Reply address for messages to staff and families',
       'The email address that gets the replies, such as the Communications office''s. Blank: the email says replies are not read.', 'text', 'department:communications'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'comm_reply_to');
update settings set description = 'The most emails the district sends in a day. Past it, emails are logged but not sent. An emergency alert is always sent.' where key = 'email_daily_limit';

-- ------------------------------------------------------------------ email: the limit and the reply address
create or replace function _mail_is_alert(p_kind text) returns boolean language sql immutable set search_path = public as $$
  select p_kind in ('communications:alert', 'notification:communications.alert')
$$;
-- Where the replies go when the sender named nobody
create or replace function _mail_reply_to(p_kind text) returns text language sql stable security definer set search_path = public as $$
  select nullif(trim(coalesce((select value #>> '{}' from settings where key = case
    -- hiring, HR's own notices and substitute jobs: the hiring inbox, as always
    when p_kind in ('candidate_update', 'reference_request') or p_kind ~ '^(sub_|notification:people\.)' then 'hr_email_reply_to'
    -- what the district sends to families and to its staff. Not a teacher's own message (family_message): it is answered signed in.
    when p_kind ~ '^(communications:|notification:communications\.|family:|transportation)' or p_kind in ('family_welcome', 'family_invite', 'class_notice', 'progress_notice', 'athletics:form') then 'comm_reply_to'
    end), '')), '')
$$;
revoke all on function _mail_is_alert(text), _mail_reply_to(text) from public, anon, authenticated;
select pg_temp.swap('_queue_email(text, uuid, text, text, text, text, text, text, text)', '  else
    lim := coalesce(', '  elsif not _mail_is_alert(p_kind) then
    lim := coalesce(');
select pg_temp.swap('_queue_email(text, uuid, text, text, text, text, text, text, text)', 'nullif((select value #>> ''{}'' from settings where key = ''hr_email_reply_to''), '''')', '_mail_reply_to(p_kind)');

-- ------------------------------------------------------------------ numbers in a message
create or replace function _mask_message_numbers(p text) returns text language plpgsql immutable set search_path = public as $$
declare out text := coalesce(p, ''); m text;
begin
  -- a Social Security number, dashed or spaced; a card number in groups of four
  out := regexp_replace(out, '\m\d{3}[- ]\d{2}[- ](\d{4})\M', '•••-••-\1', 'g');
  out := regexp_replace(out, '\m\d{4}[- ]\d{4}[- ]\d{4}[- ](\d{4})\M', '••••\1', 'g');
  -- called an account, card, routing, Social Security or ID number, whatever its length
  out := regexp_replace(out, '(\m(?:account|acct|routing|card|social security|ssn|student id|employee id|id)\M[^0-9\n]{0,20})\m\d{5,}(\d{4})\M', '\1••••\2', 'gi');
  -- any other long number, unless it is a phone number: 10 digits, or 11 with a 1 in front, whose area code and exchange can exist
  for m in select distinct x[1] from regexp_matches(out, '\m\d{9,}\M', 'g') x loop
    continue when m ~ '^1?[2-9][0-8][0-9][2-9][0-9]{6}$';
    out := regexp_replace(out, '\m' || m || '\M', '••••' || right(m, 4), 'g');
  end loop;
  return out;
end $$;
revoke all on function _mask_message_numbers(text) from public, anon, authenticated;
grant execute on function _mask_message_numbers(text) to k12_app;
select pg_temp.swap('draft_message(text, text, text, text, text[], text)', '_mask_numbers(', '_mask_message_numbers(', 2);
select pg_temp.swap('save_message_version(text, text, text, text, boolean)', '_mask_numbers(', '_mask_message_numbers(');

-- ------------------------------------------------------------------ notify: the alert's own words on the phone, and what each thing became
select pg_temp.swaps('notify(uuid, text, jsonb, bigint)',
  'link text; nid uuid;', 'link text; nid uuid; mail uuid; pushed uuid[]; alert boolean := p_topic = ''communications.alert'';',
  'title := _mask_numbers(_fill(coalesce(tpl.subject, t.subject), p_data));',
  'title := _fill(coalesce(tpl.subject, t.subject), p_data); title := case when t.module = ''communications'' then _mask_message_numbers(title) else _mask_numbers(title) end;',
  'body := _mask_numbers(_fill(coalesce(tpl.body, t.body), p_data));',
  'body := _fill(coalesce(tpl.body, t.body), p_data); body := case when t.module = ''communications'' then _mask_message_numbers(body) else _mask_numbers(body) end;',
  'if _queue_email(''notification:''', 'mail := _queue_email(''notification:''',
  'case when link is not null then ''Open K12 Stack'' end) is not null then', 'case when link is not null then ''Open K12 Stack'' end);
    if mail is not null then',
  '    insert into push_outbox (subscription, topic, title, body, next_try_at)
      select s.id, p_topic, w ->> ''title'', w ->> ''body'',
             _after_quiet(', '    with sent as (insert into push_outbox (subscription, topic, title, body, next_try_at)
      select s.id, p_topic, case when alert then left(title, 80) else w ->> ''title'' end, case when alert then case when length(body) > 160 then left(body, 159) || ''…'' else body end else w ->> ''body'' end,
             case when alert then now() else _after_quiet(',
  'q.person = p_person and q.topic = ''*''))
        from push_subscriptions s, _push_words(p_topic) w where s.person = p_person;', 'q.person = p_person and q.topic = ''*'')) end
        from push_subscriptions s, _push_words(p_topic) w where s.person = p_person returning id)
      select array_agg(id) into pushed from sent;',
  '''channels'', used);', '''channels'', used, ''email'', mail, ''push'', coalesce(to_jsonb(pushed), ''[]''));');

-- ------------------------------------------------------------------ an alert in Spanish, approved with the alert
alter table alert_templates add column if not exists title_es text, add column if not exists body_es text;
alter table comm_deliveries add column if not exists push uuid;                  -- the phone notice it became (push_outbox)
alter table comm_deliveries drop constraint if exists comm_deliveries_channel_check;
alter table comm_deliveries add constraint comm_deliveries_channel_check check (channel in ('inapp', 'email', 'sms', 'push'));

-- One family member's phone: a line for each browser they turned notices on in
create or replace function _comm_push_family(p_guardian uuid, p_alert boolean, p_title text, p_language text) returns setof uuid
language sql security definer set search_path = public as $$
  insert into push_outbox (subscription, topic, title, body, next_try_at)
  select s.id, case when p_alert then 'communications.alert' else 'communications.message' end,
         case when p_alert then case when p_language = 'es' then 'Alerta de emergencia' else 'Emergency alert' end else 'K12 Stack' end,
         case when p_alert then left(p_title, 160) when p_language = 'es' then 'Tiene un mensaje de la escuela. Abra K12 Stack.' else 'You have a message from school. Open K12 Stack.' end,
         case when p_alert then now() else _after_quiet(case when c.id is null then '21:00' else c.quiet_from end, case when c.id is null then '06:00' else c.quiet_to end) end
    from push_subscriptions s left join class_notice_choices c on c.guardian = s.guardian
   where s.guardian = p_guardian and (p_alert or coalesce(c.push, true))
  returning id
$$;
revoke all on function _comm_push_family(uuid, boolean, text, text) from public, anon, authenticated;

select pg_temp.swap('_send_message(text)', '      insert into comm_deliveries (message, recipient, kind, channel, language, status)
        select m.id, (rec ->> ''person'')::uuid, ''staff'', c, lang, ''Sent'' from jsonb_array_elements_text(coalesce(nres -> ''channels'', ''[]'')) c;',
'      insert into comm_deliveries (message, recipient, kind, channel, language, status, email, push)
        select m.id, (rec ->> ''person'')::uuid, ''staff'', c, lang, case when c = ''inapp'' then ''Sent'' else ''Queued'' end, case when c = ''email'' then (nres ->> ''email'')::uuid end, null
          from jsonb_array_elements_text(coalesce(nres -> ''channels'', ''[]'')) c where c <> ''push''
        union all select m.id, (rec ->> ''person'')::uuid, ''staff'', ''push'', lang, ''Queued'', null, (p #>> ''{}'')::uuid from jsonb_array_elements(coalesce(nres -> ''push'', ''[]'')) p;');
select pg_temp.swap('_send_message(text)', '      if e is null then failed := failed + 1; end if;', '      if e is null then failed := failed + 1; end if;
      insert into comm_deliveries (message, recipient, kind, channel, language, status, push)
        select m.id, (rec ->> ''person'')::uuid, ''guardian'', ''push'', lang, ''Queued'', p from _comm_push_family((rec ->> ''person'')::uuid, m.kind = ''alert'', v.title, lang) p;');

select pg_temp.swap('send_alert(text, text, text, boolean)', '  n := _send_message(id_);', '  if t.title_es is not null and t.body_es is not null then
    insert into comm_message_versions (message, language, title, body, drafted_by, approved_by, approved_at)
      values (id_, ''es'', case when p_practice then ''PRÁCTICA: '' else '''' end || t.title_es, t.body_es, me, t.approved_by, t.approved_at);
  end if;
  n := _send_message(id_);');

-- A family reads each message once in its list, however many ways it was sent
create or replace function my_family_messages() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'title', v.title, 'body', v.body, 'kind', m.kind, 'sent_at', m.sent_at, 'language', d.language) order by m.sent_at desc), '[]')
    from (select distinct message, language from comm_deliveries where recipient = current_guardian_id() and kind = 'guardian') d join comm_messages m on m.id = d.message
    join comm_message_versions v on v.message = m.id and v.language = coalesce(d.language, m.language)
   where current_guardian_id() is not null
$$;

-- ------------------------------------------------------------------ what happened to it
create or replace function _comm_delivery_rows(p_messages text[]) returns table (message text, recipient uuid, kind text, channel text, language text, state text, why text)
language sql stable security definer set search_path = public as $$
  select d.message, d.recipient, d.kind, d.channel, d.language,
         case when d.status in ('Failed', 'Skipped') or e.status in ('Failed', 'Skipped') or p.status = 'Failed' then 'Not sent'
              when coalesce(e.status, p.status, d.status) = 'Sent' then 'Sent'
              when d.email is not null and e.id is null or d.push is not null and p.id is null then 'Not known'       -- the email or notice is no longer on file
              else 'Waiting' end,
         coalesce(d.reason, case when e.status in ('Failed', 'Skipped') then coalesce(e.error, 'The mail service did not take it.')
                                 when p.status = 'Failed' then 'The phone or browser no longer takes notices.'
                                 when e.status = 'Queued' and e.attempts > 0 then 'The first try did not go through. It is tried again.'
                                 when p.status = 'Queued' and p.next_try_at > now() then 'Waits for the end of quiet hours.' end)
    from comm_deliveries d left join email_outbox e on e.id = d.email left join push_outbox p on p.id = d.push
   where d.message = any (p_messages)
$$;
revoke all on function _comm_delivery_rows(text[]) from public, anon, authenticated;

-- By person: reached if anything was sent, else waiting, else not sent
create or replace function _comm_reached(p_messages text[]) returns table (message text, people int, sent int, waiting int, not_sent int)
language sql stable security definer set search_path = public as $$
  select q.message, count(*)::int, count(*) filter (where s)::int, count(*) filter (where not s and w)::int, count(*) filter (where not s and not w)::int
    from (select r.message, r.recipient, bool_or(r.state = 'Sent') s, bool_or(r.state in ('Waiting', 'Not known')) w from _comm_delivery_rows(p_messages) r group by 1, 2) q group by 1
$$;
revoke all on function _comm_reached(text[]) from public, anon, authenticated;

-- One line for each person and way, those it did not reach first. A family member is only "A family member": who it was belongs
-- to Student Records, and the report is read by people who may not open a student's record.
create or replace function _comm_report_lines(p_message text, p_limit int) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('who', who, 'channel', channel, 'language', language, 'state', state, 'why', why) order by k, who, channel), '[]') from (
    select case when r.kind = 'staff' then coalesce(pe.full_name, 'Someone no longer on file') else 'A family member' end as who,
           r.channel, r.language, r.state, r.why, case r.state when 'Not sent' then 0 when 'Sent' then 2 else 1 end as k
      from _comm_delivery_rows(array[p_message]) r left join people pe on r.kind = 'staff' and pe.id = r.recipient
     order by k, who, r.channel limit p_limit) x
$$;
revoke all on function _comm_report_lines(text, int) from public, anon, authenticated;

create or replace function comm_message_report(p_message text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare m comm_messages;
begin
  select * into m from comm_messages where id = p_message;
  if m.id is null then return jsonb_build_object('allowed', false, 'reason', 'There is no such message.'); end if;
  if not (coalesce(app_staff('communications'), false) or _comm_may_edit(p_message)) then
    return jsonb_build_object('allowed', false, 'reason', 'Who got a message is for the Communications department and whoever wrote it.');
  end if;
  return jsonb_build_object('allowed', true, 'id', m.id, 'title', m.title, 'practice', m.practice, 'sent_at', m.sent_at,
    'people', (select jsonb_build_object('all', people, 'sent', sent, 'waiting', waiting, 'not_sent', not_sent) from _comm_reached(array[p_message])),
    'ways', (select coalesce(jsonb_agg(jsonb_build_object('channel', channel, 'sent', s, 'waiting', w, 'not_sent', n) order by array_position(array['inapp', 'push', 'email', 'sms'], channel)), '[]')
               from (select channel, count(*) filter (where state = 'Sent') s, count(*) filter (where state in ('Waiting', 'Not known')) w, count(*) filter (where state = 'Not sent') n from _comm_delivery_rows(array[p_message]) group by 1) c),
    'rows', _comm_report_lines(p_message, 500));
end $$;
revoke all on function comm_message_report(text) from public, anon, authenticated;
grant execute on function comm_message_report(text) to authenticated;

-- The counts that said "delivered" for what was only queued
select pg_temp.swap('comm_overview()', '(select count(*) from comm_deliveries where status = ''Failed'' and at > now() - interval ''30 days'')',
  '(select count(*) from _comm_delivery_rows(array(select id from comm_messages where status = ''Sent'' and sent_at > now() - interval ''30 days'')) where state = ''Not sent'')');
select pg_temp.swaps('communications_measures(jsonb)',
  'where v.message = m.id and v.language <> m.language)', 'where v.message = m.id and v.language <> m.language and v.approved_at is not null)',
  'count(d.id) filter (where d.status = ''Sent'')::numeric, count(d.id) filter (where d.status in (''Sent'', ''Failed'', ''Skipped''))::numeric',
                                                      'count(*) filter (where d.state = ''Sent'')::numeric, count(*) filter (where d.state in (''Sent'', ''Not sent''))::numeric',
  'case when count(d.id) filter (where d.status in (''Failed'', ''Skipped'')) > 0 then count(d.id) filter (where d.status in (''Failed'', ''Skipped'')) || '' did not go out. Ask the campus for a working address.'' end',
                                                      'case when count(*) filter (where d.state = ''Not sent'') > 0 then count(*) filter (where d.state = ''Not sent'') || '' did not go out. Open the message to see why.'' end',
  'left join sent on true left join comm_deliveries d on d.message = sent.id where', 'left join _comm_delivery_rows(array(select id from sent)) d on true where');

select _hand_functions_to_app();
