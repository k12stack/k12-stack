-- 0372: Public Information: the public's own request page, and the Release screen on the phone
-- (docs/work-orders/2026-12-23-redact-and-deliver.md).
--
-- What was wrong: the design named a public page for requests and none existed. A person had to write, call or visit, staff
-- typed the words in again, and nobody outside could see where their request stood.
--
-- What is built:
--   - #/d/<district>/records: anyone files a request, gets its number and a follow code, and looks up its status with
--     both. No account. A name and an email are optional and nobody is asked why (§552.222(b)).
--   - The page is off until the district turns it on. A request made through a website counts as a written request only
--     where the district has approved that method and says so on its sign or website (§552.234(a)–(d), VERIFIED in the baseline).
--   - It is limited: so many requests an hour from one address on the internet, so many a day for the district, and few
--     emails to one mailbox. Addresses are kept only as a scrambled mark that changes daily, for one day.
--   - Nothing about any request shows without its own follow code, and a wrong number and a wrong code read the same.
-- When a request filed outside office hours is "received": UNVERIFIED — LEGAL REVIEW REQUIRED. The moment it was filed is kept.

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, v.key, v.value, v.basis, 'Public Information', v.label, v.descr, v.vt, 'department:public_information_office', v.mn, v.mx from organizations o, (values
  ('pir_public_page', 'false'::jsonb, 'Tex. Gov''t Code §552.234(a)–(d): a written request may be made through the district''s website only where the district has approved that method and says so on its sign or website.', 'Take public information requests online',
   'Opens the district''s public request page. Turn it on after the district has approved this way of asking and posted it.', 'boolean', null::numeric, null::numeric),
  ('pir_public_ways', '""'::jsonb, 'A district''s own words. §552.234 lets a district designate one mailing address and one email address for requests.', 'Other ways to make a request',
   'Shown on the public page: the mailing address, the email address and where to bring a request by hand.', 'text', null, null),
  ('pir_public_daily_limit', '100'::jsonb, 'A district practice against misuse. No law sets it. Past it, the page asks people to write or visit instead.', 'Online requests a day', 'The most requests the public page takes in one day (10 to 1000).', 'number', 10, 1000)) v(key, value, basis, label, descr, vt, mn, mx)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('public_information.online', 'public_information', 'Public information: a request was filed online', false, '{inapp,email}', 'New request {tracking_no}, filed online',
   'Request {tracking_no} was filed on the district''s public page. Its dates count from today. Open it to read it in the requestor''s own words.', '#/public_information/requests?r={request}')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.topic = 'public_information.online' on conflict do nothing;

alter table pir_requests drop constraint pir_requests_channel_check;
alter table pir_requests add constraint pir_requests_channel_check check (channel in ('Email', 'Mail', 'In person', 'Fax', 'Online', 'Other'));

create table pir_online (
  request uuid primary key references pir_requests(id), follow_hash text not null, filed_at timestamptz not null default now(), last_looked_at timestamptz, looks int not null default 0
);
-- Counting only: a scrambled mark of who asked, never the address. The scramble uses a random secret that is thrown away with the
-- marks after a day, so a mark can't be turned back into an address.
create table pir_public_hits (id bigserial primary key, kind text not null check (kind in ('request', 'status', 'mail', 'secret')), who text not null, at timestamptz not null default clock_timestamp());
select _org_table(t) from unnest(array['pir_online', 'pir_public_hits']::regclass[]) t;
select _legal_hold_guard_on('pir_online');
create index on pir_public_hits (kind, who, at);
revoke select on pir_online, pir_public_hits from authenticated;

-- One more from this address? Counts it and says no past the limit.
create or replace function _pir_within(p_kind text, p_who text, p_most int, p_span interval) returns boolean language plpgsql security definer set search_path = public as $$
declare w text; secret text; n int;
begin
  delete from pir_public_hits where at < now() - interval '1 day';
  select h.who into secret from pir_public_hits h where h.kind = 'secret' order by h.id limit 1;
  if secret is null then secret := gen_random_uuid()::text || gen_random_uuid()::text; insert into pir_public_hits (kind, who) values ('secret', secret); end if;
  w := _sig_hash(concat_ws('|', secret, p_kind, coalesce(nullif(p_who, ''), 'unknown')));
  select count(*) into n from pir_public_hits where kind = p_kind and who = w and at > now() - p_span;
  if n >= p_most then return false; end if;
  insert into pir_public_hits (kind, who) values (p_kind, w);
  return true;
end $$;
create or replace function _pir_visitor() returns text language sql stable set search_path = public as $$
  select left(coalesce(nullif(h ->> 'cf-connecting-ip', ''), nullif(h ->> 'x-real-ip', ''), split_part(coalesce(h ->> 'x-forwarded-for', ''), ',', 1)), 64)
    from (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb h) r
$$;
create or replace function _pir_public_open() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('pir_public_page') #>> '{}')::boolean, false) and exists (select 1 from org_stacks where stack_id = 'public_information')
$$;
-- The district a public address names, set for the rest of the call. False when there is none or its page is off.
create or replace function _pir_public_door(p_district text) returns boolean language plpgsql security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return false; end if;
  perform set_config('k12.org', o.id::text, true);
  return _pir_public_open();
end $$;

create or replace function public_request_page(p_district text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _pir_public_door(p_district) then return jsonb_build_object('open', false); end if;
  return jsonb_build_object('open', true, 'district', _sig_district(), 'ways', nullif(trim(coalesce(_setting('pir_public_ways') #>> '{}', '')), ''), 'sample', (select kind <> 'district' from organizations where id = current_org()));
end $$;

create or replace function public_request_submit(p_district text, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); txt text := f ->> 'request_text'; mail text := lower(nullif(trim(coalesce(f ->> 'email', '')), '')); yr int; n int; tno text; rid uuid; tid uuid; coord uuid; code text; ways text; rec timestamptz := now(); lim int; sent boolean;
begin
  if not _pir_public_door(p_district) then return jsonb_build_object('allowed', false, 'reason', 'This district does not take requests on this page.'); end if;
  ways := coalesce(' ' || nullif(trim(coalesce(_setting('pir_public_ways') #>> '{}', '')), ''), ' Write to the district or bring your request in.');
  if nullif(trim(coalesce(f ->> 'website', '')), '') is not null then return jsonb_build_object('allowed', false, 'reason', 'The request could not be filed here.' || ways); end if;   -- a box people do not see; programs fill it
  if length(trim(coalesce(txt, ''))) < 10 then return jsonb_build_object('allowed', false, 'reason', 'Say what records you are asking for.'); end if;
  if length(txt) > 20000 then return jsonb_build_object('allowed', false, 'reason', 'That is too long for this page.' || ways); end if;
  if mail is not null and (length(mail) > 200 or mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$') then return jsonb_build_object('allowed', false, 'reason', 'That email address does not look right.'); end if;
  if coalesce(f ->> 'delivery', 'No preference stated') not in ('Electronic copies', 'Paper copies', 'Inspection in person', 'No preference stated') then return jsonb_build_object('allowed', false, 'reason', 'Choose how you want the records.'); end if;
  if coalesce(f ->> 'delivery', '') = 'Electronic copies' and mail is null then return jsonb_build_object('allowed', false, 'reason', 'Give an email address for electronic copies, or choose another way to get the records.'); end if;
  lim := coalesce((_setting('pir_public_daily_limit') #>> '{}')::int, 100);
  if (select count(*) from pir_online where filed_at > now() - interval '1 day') >= lim or not _pir_within('request', _pir_visitor(), 5, interval '1 hour') then
    return jsonb_build_object('allowed', false, 'reason', 'This page has taken as many requests as it can for now. Your request was not filed.' || ways); end if;

  yr := extract(year from rec at time zone _pir_tz())::int;
  insert into pir_counters (year, last_no) values (yr, 1) on conflict (org_id, year) do update set last_no = pir_counters.last_no + 1 returning last_no into n;
  tno := format('%s-%s-%s', upper(coalesce(nullif(regexp_replace(_setting('pir_tracking_prefix') #>> '{}', '[^A-Za-z0-9]', '', 'g'), ''), 'PIR')), yr, lpad(n::text, 4, '0'));
  coord := (select head_person from org_units where id = 'public_information_office');
  insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, requestor_name, requestor_email, requestor_phone, requestor_address, delivery, coordinator)
    values (tno, txt, rec, 'Online', encode(sha256(convert_to(concat_ws(E'\n', tno, to_char(rec at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'Online', txt), 'UTF8')), 'hex'),
      left(nullif(trim(f ->> 'name'), ''), 200), mail, left(nullif(trim(f ->> 'phone'), ''), 60), left(nullif(trim(f ->> 'address'), ''), 400), coalesce(f ->> 'delivery', 'No preference stated'), coord) returning id into rid;
  -- the same task and hold as a request entered by staff (0174, 0070)
  insert into tasks (kind, title, details, requestor) values ('public_information', tno || ': ' || left(regexp_replace(txt, '\s+', ' ', 'g'), 80),
    format('Public information request %s, filed online %s. Open it in the Public Information Stack.', tno, to_char(rec at time zone _pir_tz(), 'FMMonth FMDD, YYYY')), coalesce(nullif(trim(f ->> 'name'), ''), 'A requestor who gave no name')) returning id into tid;
  if coord is not null then insert into task_assignments (task_id, assignee) values (tid, coord); end if;
  update pir_requests set task = tid where id = rid;
  code := upper(left(replace(gen_random_uuid()::text, '-', ''), 12));
  insert into pir_online (request, follow_hash) values (rid, _sig_hash(rid::text || code));
  perform _pir_log(rid, 'Received', format('Filed online by the requestor on %s.', to_char(rec at time zone _pir_tz(), 'FMMonth FMDD, YYYY "at" FMHH12:MI am')), jsonb_build_object('channel', 'Online', 'received_at', rec));
  perform _publish('public_information.request.received', jsonb_build_object('request', rid, 'tracking_no', tno, 'channel', 'Online', 'received_at', rec), null);
  if coord is not null then perform notify(coord, 'public_information.online', jsonb_build_object('tracking_no', tno, 'request', rid)); end if;
  code := substr(code, 1, 4) || '-' || substr(code, 5, 4) || '-' || substr(code, 9, 4);
  sent := mail is not null and _pir_within('mail', mail, 3, interval '1 day');
  if sent then
    sent := _pir_emailed(_queue_email('public_request_filed', null, mail, null, format('Your request %s was filed', tno),
      format(E'Your public information request was filed as %s.\n\nTo see where it stands, open the link below and enter the number and this follow code: %s\n\nIf you did not file a request, ignore this email.\n\n%s', tno, code, _sig_district()),
      format('%s/#/d/%s/records', _portal_base(), (select slug from organizations where id = current_org())), 'See where it stands'));
  end if;
  return jsonb_build_object('allowed', true, 'tracking_no', tno, 'code', code, 'received_at', rec, 'emailed', sent);
end $$;

-- Where one request stands, to whoever holds its number and follow code. Never its words, a name, or that it exists.
create or replace function public_request_status(p_district text, p_tracking text, p_code text) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pir_requests; no_ text := 'No request matches that number and follow code. Check both and try again.'; d timestamptz;
begin
  if not _pir_public_door(p_district) then return jsonb_build_object('allowed', false, 'reason', 'This district does not take requests on this page.'); end if;
  if not _pir_within('status', _pir_visitor(), 30, interval '1 hour') then return jsonb_build_object('allowed', false, 'reason', 'Too many tries from here. Wait an hour, or ask the district.'); end if;
  select q.* into r from pir_requests q join pir_online o on o.request = q.id
   where q.tracking_no = upper(trim(coalesce(p_tracking, ''))) and o.follow_hash = _sig_hash(q.id::text || upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g')));
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', no_); end if;
  update pir_online set last_looked_at = now(), looks = looks + 1 where request = r.id;
  select max(sent_at) into d from pir_deliveries where request = r.id;
  return jsonb_build_object('allowed', true, 'tracking_no', r.tracking_no, 'received_at', r.received_at, 'status', r.status, 'sent_at', d,
    'says', case r.status when 'Received' then 'The district has your request. Work on it has not been recorded yet.' when 'In progress' then 'The district is working on your request.'
      when 'Awaiting requestor' then 'The district is waiting to hear from you. Look for its message where you asked to be reached, or contact the district.'
      when 'Withdrawn' then 'This request was withdrawn. You may file a new one.' else 'This request is closed: ' || lower(coalesce(r.close_reason, 'finished')) || '.' end,
    'closed_at', r.closed_at);
end $$;

-- the district's directory lists the page once it is on
do $$ declare d text := replace(pg_get_functiondef('_district_portals()'::regprocedure), E'\r', ''); k text := $x$      jsonb_build_object('key', 'bond', 'name', 'Bond dashboard',$x$; begin
  if position(k in d) = 0 then raise exception '_district_portals changed; update this migration'; end if;
  execute replace(d, k, $x$      jsonb_build_object('key', 'records', 'name', 'Public information requests', 'open', _pir_public_open(),
        'blurb', 'Ask for the district''s records and see where your request stands. No account needed.'),
$x$ || k);
end $$;

-- a district that signs up starts with the page off and no address of the demo's (0352)
do $$ declare d text := replace(pg_get_functiondef('_settings_start_unanswered()'::regprocedure), E'\r', ''); k text := $x$('public_bond_dashboard', 'false'),$x$; begin
  if position(k in d) = 0 then raise exception '_settings_start_unanswered changed; update this migration'; end if;
  execute replace(d, k, k || $x$ ('pir_public_page', 'false'), ('pir_public_ways', '""'),$x$);
end $$;

-- ================================================================================================ the Release screen on the phone
-- Every step the website offers: adding a record's PDF, how each file goes out, marking it (the phone draws the page itself), the copy, sending
-- for approval, deciding, sending, ending a link, pulling back, the ledger, and counsel's reasons.
create or replace function _pp_pi_release_label(p_treatment text) returns text language sql immutable set search_path = public as $$
  select case p_treatment when 'As it is' then 'Goes out as it is' when 'Pictures' then 'Goes out as pictures, marked parts blacked out' when 'Withheld' then 'Withheld' else 'Not decided' end
$$;
create or replace function _pp_pi_withheld(f jsonb) returns text language sql stable set search_path = public as $$
  select nullif(concat_ws('; ', case when jsonb_typeof(f -> 'withheld') = 'object' then format('The whole file: %s (%s)', f #>> '{withheld,label}', f #>> '{withheld,citation}') end,
    (select string_agg(format('%s part%s: %s (%s)', m ->> 'count', case when (m ->> 'count')::int = 1 then '' else 's' end, m ->> 'label', m ->> 'citation'), '; ') from jsonb_array_elements(case when jsonb_typeof(f -> 'marks') = 'array' then f -> 'marks' else '[]' end) m)), '')
$$;
create or replace function _pp_pi_delivery_row(d jsonb, p_title text, p_can boolean) returns jsonb language sql stable set search_path = public as $$
  select _pp_r(d ->> 'id', p_title, d ->> 'to', null, d ->> 'state', case when d ->> 'state' = 'Open' then 'ok' else 'warn' end)
    || jsonb_build_object('facts', _pp_facts('Sent', concat_ws(', ', _pp_w(d -> 'sent_at'), d ->> 'sent_by'), 'Works until', _pp_d(d -> 'expires_at'), 'Times opened', d ->> 'opens', 'Files downloaded', d ->> 'downloads', 'Last opened', _pp_w(d -> 'last_opened'), 'How it ended', d ->> 'end_reason'),
      'actions', case when p_can and d ->> 'state' = 'Open' then jsonb_build_array(_pp_a('end:' || (d ->> 'id'), 'End this link', 'pir_delivery_end', jsonb_build_object('p_delivery', d ->> 'id'), jsonb_build_array(_pp_f('p_reason', 'Why', 'text', true)), null, 'The link was ended.', 'End this link now?', 'destructive')) else '[]' end)
$$;
create or replace function _pp_pi_request_release(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare o jsonb := pir_release(p_id); s jsonb; r jsonb; acts jsonb := '[]'; secs jsonb := '[]'; reasons jsonb; rs jsonb; opened boolean; live boolean; draft boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, false) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'That request is not available.')); end if;
  r := o -> 'request'; reasons := o -> 'reasons'; s := o #> '{sets,0}';
  live := (o ->> 'can_manage')::boolean and (s is null or s ->> 'status' <> 'Waiting for approval');
  draft := (o ->> 'can_manage')::boolean and s ->> 'status' = 'Draft';
  rs := (select coalesce(jsonb_agg(jsonb_build_object('value', x ->> 'key', 'label', format('%s (%s)', x ->> 'label', x ->> 'citation'))), '[]') from jsonb_array_elements(reasons) x);
  if draft and jsonb_array_length(s -> 'files') > 0 then
    acts := acts || jsonb_build_array(_pp_a('submit', 'Send for approval', 'pir_set_submit', jsonb_build_object('p_set', s ->> 'id'), jsonb_build_array(_pp_f('p_note', 'Note for the person who approves it', 'long')),
      coalesce('Before it can be approved: ' || (select string_agg(g, ' ') from jsonb_array_elements_text(s -> 'gaps') g), 'A second person opens each file and decides.'), 'Sent. A second person decides.', null, 'primary')); end if;
  if s ->> 'status' = 'Waiting for approval' and (o ->> 'can_manage')::boolean then
    acts := acts || jsonb_build_array(_pp_a('takeback', 'Take it back', 'pir_set_take_back', jsonb_build_object('p_set', s ->> 'id'), '[]', null, 'It is a draft again.')); end if;
  if s is not null then
    opened := not exists (select 1 from jsonb_array_elements(s -> 'files') f where f ->> 'treatment' <> 'Withheld' and not (f ->> 'opened_by_me')::boolean);
    if (s ->> 'may_approve')::boolean then
      if opened then acts := acts || jsonb_build_array(_pp_a('approve', 'Approve this set', 'pir_set_decide', jsonb_build_object('p_set', s ->> 'id', 'p_approve', true), '[]', 'You opened each file as it will go out. Your name is kept with what you approve.', 'Approved. It can be sent.', 'Approve these files to go out?', 'primary')); end if;
      acts := acts || jsonb_build_array(_pp_a('back', 'Send back', 'pir_set_decide', jsonb_build_object('p_set', s ->> 'id', 'p_approve', false), jsonb_build_array(_pp_f('p_note', 'What needs to change', 'long', true)), null, 'Sent back to the office.'));
    end if;
    if s ->> 'status' = 'Approved' and (o ->> 'can_deliver')::boolean then
      acts := acts || jsonb_build_array(_pp_a('send', case when jsonb_array_length(s -> 'deliveries') > 0 then 'Send a new link' else 'Send to the requestor' end, 'pir_deliver', jsonb_build_object('p_set', s ->> 'id'),
        jsonb_build_array(_pp_f('p_email', 'Email', 'text', true, r -> 'email'), _pp_f('p_note', 'If this is not the address on the request, how the requestor gave it')),
        format('A private link goes to this address and works for %s days. It asks for a code we email there. A new link ends the last one.', o ->> 'days'), 'Sent.', 'Send these records?')); end if;
    if s ->> 'status' = 'Approved' and (o ->> 'can_release')::boolean then
      acts := acts || jsonb_build_array(_pp_a('pull', 'Pull back', 'pir_set_pull_back', jsonb_build_object('p_set', s ->> 'id'), jsonb_build_array(_pp_f('p_reason', 'Why', 'long', true)), 'Every link to it stops at once. A file already downloaded cannot be recalled.', 'Pulled back.', 'Pull this set back?', 'destructive')); end if;
    secs := secs || jsonb_build_array(_pp_s(format('Set %s: files', s ->> 'no'), (select jsonb_agg(_pp_r(f ->> 'id', f ->> 'title', _pp_plural(jsonb_array_length(f -> 'pages'), 'page', 'pages'), null, _pp_pi_release_label(f ->> 'treatment'),
          case when f ->> 'treatment' = 'Undecided' then 'warn' when f ->> 'treatment' = 'Withheld' then 'bad' else 'ok' end)
        || jsonb_build_object('facts', _pp_facts('Withheld', (select nullif(concat_ws('; ', case when f ->> 'treatment' = 'Withheld' then 'The whole file: ' || (select concat(x ->> 'label', ' (', x ->> 'citation', ')') from jsonb_array_elements(reasons) x where x ->> 'key' = f ->> 'reason') end,
              (select string_agg(format('page %s: %s (%s)', m ->> 'page', x ->> 'label', x ->> 'citation'), '; ') from jsonb_array_elements(f -> 'marks') m join jsonb_array_elements(reasons) x on x ->> 'key' = m ->> 'reason' where m ->> 'state' = 'Marked')), '')),
            'You opened the copy that goes out', case when f ->> 'treatment' <> 'Withheld' then case when (f ->> 'opened_by_me')::boolean then 'Yes' else 'Not yet' end end, 'Fingerprint', left(coalesce(f ->> 'released_sha256', f ->> 'original_sha256'), 16)),
          'actions', case when draft then jsonb_build_array(
              _pp_a('how:' || (f ->> 'id'), 'How it goes out', 'pir_file_treat', jsonb_build_object('p_file', f ->> 'id'), jsonb_build_array(
                _pp_f('p_treatment', 'How it goes out', 'select', true, case when f ->> 'treatment' = 'Undecided' then '"As it is"'::jsonb else f -> 'treatment' end, _pp_o(array['As it is', 'Pictures', 'Withheld'],
                  array['As it is, with any hidden words and file details it carries', 'As pictures of its pages, marked parts blacked out', 'Not at all: withheld'])),
                _pp_f('p_reason', 'If it is withheld, the reason', 'select', false, coalesce(f -> 'reason', 'null'), '[{"value": null, "label": "None"}]'::jsonb || rs), _pp_f('p_note', 'Note (kept in the office, not sent)', 'text', false, f -> 'reason_note')),
                'Which law allows a record to be withheld, and whether the Attorney General must be asked first, is for counsel.', 'Saved.'),
              _pp_a('off:' || (f ->> 'id'), 'Take off the set', 'pir_file_remove', jsonb_build_object('p_file', f ->> 'id'), '[]', 'The file and its marks are kept.', 'Taken off the set.', 'Take this file off the set?', 'destructive')) else '[]' end,
          'files', case when draft then jsonb_build_array(jsonb_build_object('id', f ->> 'id', 'which', 'mark', 'request', p_id, 'label', 'Mark what to take out')) else '[]' end || case when f ->> 'treatment' in ('As it is', 'Pictures') and (f ->> 'treatment' = 'As it is' or f ->> 'copy' = 'ready') then jsonb_build_array(jsonb_build_object('id', f ->> 'id', 'which', 'released', 'label', 'Open what goes out')) else '[]' end
            || case when s ->> 'status' <> 'Pulled back' then jsonb_build_array(jsonb_build_object('id', f ->> 'id', 'which', 'original', 'label', 'Open the original')) else '[]' end))
        from jsonb_array_elements(s -> 'files') f), 'No file yet.', concat_ws(' ', case when (s ->> 'may_approve')::boolean and not opened then 'Open what goes out for each file, then pull to refresh: the Approve button comes when you have opened them all.' end, case when s ->> 'back_reason' is not null then 'Sent back or pulled back: ' || (s ->> 'back_reason') end)));
  end if;
  secs := secs || jsonb_build_array(
    _pp_s('Links sent', (select jsonb_agg(_pp_pi_delivery_row(d, 'Set ' || (x ->> 'no'), (o ->> 'can_deliver')::boolean)) from jsonb_array_elements(o -> 'sets') x, jsonb_array_elements(x -> 'deliveries') d), 'Nothing has been sent.'),
    _pp_s('Responsive, and in no set yet', (select jsonb_agg(_pp_r(i ->> 'id', i ->> 'title', concat_ws(', ', i ->> 'kind', i ->> 'held_by'))
      || jsonb_build_object('files', case when live then jsonb_build_array(jsonb_build_object('id', i ->> 'id', 'which', 'add', 'request', p_id, 'label', 'Add its PDF')) else '[]' end)) from jsonb_array_elements(o -> 'not_in_a_set') i), 'Every responsive item is in a set.'),
    case when live then _pp_s('Add another record', jsonb_build_array(_pp_r('new', 'A PDF from this phone', 'It joins the open set, or starts one.') || jsonb_build_object('files', jsonb_build_array(jsonb_build_object('id', 'new', 'which', 'add', 'request', p_id, 'label', 'Add a PDF')))) ) end,
    _pp_s('What was opened, and when', (select jsonb_agg(_pp_r('l' || n, l ->> 'kind', l ->> 'detail', null, concat_ws(', ', _pp_w(l -> 'at'), l ->> 'by'))) from jsonb_array_elements(pir_ledger(p_id) -> 'rows') w, jsonb_array_elements(w -> 'log') with ordinality z(l, n)), 'Nothing yet.'));
  return jsonb_build_object('allowed', true, 'title', 'Release: ' || (r ->> 'tracking_no'), 'intro', concat_ws(' ', r ->> 'summary', case when (r ->> 'sample')::boolean then 'Sample data.' end, o ->> 'says', case when s is not null then format('Set %s: %s.', s ->> 'no', lower(s ->> 'status')) end),
    'actions', acts || jsonb_build_array(jsonb_build_object('id', 'request', 'label', 'The request', 'open', _pp_open('Requests', jsonb_build_object('r', p_id)))),
    'sections', secs);
end $$;
create or replace function _pp_pi_release(a jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid; o jsonb; c jsonb; acts jsonb := '[]'; f text := coalesce(a ->> 'f', 'work');
begin
  if a ->> 'r' is not null then begin id_ := (a ->> 'r')::uuid; exception when others then id_ := null; end; return _pp_pi_request_release(id_); end if;
  o := pir_release_overview();
  if o is null then return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office.'); end if;
  c := o -> 'counts';
  if (o ->> 'can_counsel')::boolean then
    acts := jsonb_build_array(_pp_a('reason', 'Add a reason to withhold', 'pir_save_withhold_reason', '{}', jsonb_build_array(_pp_f('p_fields.label', 'The reason, in plain words', 'text', true), _pp_f('p_fields.citation', 'The law, with its section', 'text', true),
      _pp_f('p_fields.authority', 'What lets the district withhold it', 'select', true, '"Previous determination"', _pp_o(array['Previous determination', 'Attorney General decision', 'Another law'])), _pp_f('p_fields.reference', 'Its number or name', 'text', true)),
      'Staff choose from this list when they take something out. Your name is kept with it.', 'Added. Staff can choose it now.')); end if;
  return jsonb_build_object('allowed', true, 'actions', acts, 'title', 'Release', 'intro', 'Records on their way out: prepared by one person, approved by another, then sent by a private link.',
    'tiles', jsonb_build_array(_pp_t('Waiting for approval', c ->> 'waiting', null, case when (c ->> 'waiting')::int > 0 then 'warn' end), _pp_t('Being prepared', c ->> 'draft'), _pp_t('Approved, not sent', c ->> 'to_send', null, case when (c ->> 'to_send')::int > 0 then 'warn' end), _pp_t('Links open now', c ->> 'open_links')),
    'choices', jsonb_build_object('key', 'f', 'value', f, 'options', _pp_o(array['work', 'ledger'], array['Requests', 'The ledger'])),
    'sections', case when f = 'ledger' then jsonb_build_array(_pp_s('What was given, and what was withheld', (select jsonb_agg(_pp_r(w ->> 'set', format('%s, set %s', w ->> 'tracking_no', w ->> 'no'), format('Approved by %s, %s', w ->> 'approved_by', _pp_d(w -> 'approved_at')), null,
          case when w ->> 'status' = 'Pulled back' then 'Pulled back' when jsonb_array_length(w -> 'deliveries') > 0 then 'Sent' else 'Not sent' end, case when w ->> 'status' = 'Pulled back' then 'bad' when jsonb_array_length(w -> 'deliveries') > 0 then 'ok' else 'warn' end)
          || jsonb_build_object('badge', case when (w ->> 'sample')::boolean then 'Sample data' end, 'open', _pp_open('Release', jsonb_build_object('r', w ->> 'request')),
            'lines', (select jsonb_agg(_pp_l(x ->> 'title', coalesce('Withheld: ' || _pp_pi_withheld(x), 'Nothing withheld'), _pp_plural((x ->> 'pages')::bigint, 'page', 'pages'))) from jsonb_array_elements(w -> 'files') x)))
        from jsonb_array_elements(pir_ledger() -> 'rows') w), 'Nothing has been approved to go out yet.'))
      else jsonb_build_array(_pp_s('Requests', (select jsonb_agg(_pp_r(q ->> 'id', q ->> 'tracking_no', q ->> 'summary', null,
            case when jsonb_typeof(q -> 'set') <> 'object' then _pp_plural((q ->> 'responsive')::bigint, 'responsive item', 'responsive items') || ', no set yet' else format('Set %s: %s%s', q #>> '{set,no}', lower(q #>> '{set,status}'), case when (q #>> '{set,sent}')::boolean then ', sent' else '' end) end,
            case when q #>> '{set,status}' = 'Waiting for approval' then 'warn' when q #>> '{set,status}' = 'Approved' then 'ok' end)
          || jsonb_build_object('badge', case when (q ->> 'sample')::boolean then 'Sample data' end, 'open', _pp_open('Release', jsonb_build_object('r', q ->> 'id')))) from jsonb_array_elements(o -> 'requests') q), 'No request has records ready to prepare.'),
        _pp_s('Reasons to withhold', (select jsonb_agg(_pp_r(x ->> 'key', x ->> 'label', x ->> 'citation', null, x ->> 'from') || jsonb_build_object('text', x ->> 'says',
            'actions', case when (o ->> 'can_counsel')::boolean and x ? 'id' then jsonb_build_array(_pp_a('retire:' || (x ->> 'id'), 'Retire this reason', 'pir_retire_withhold_reason', jsonb_build_object('p_id', x ->> 'id'), '[]', 'What was already approved under it stays as it was.', 'Retired.', 'Retire this reason?', 'destructive')) else '[]' end))
          from jsonb_array_elements(o -> 'reasons') x), 'No reason can be used yet.', 'The software offers only what the legal baseline holds. The district''s counsel adds any other, with its law.')) end);
end $$;

do $$ declare d text := pg_get_functiondef('pir_app_screen(text, jsonb)'::regprocedure); k text := $x$    when 'Department work' then _pp_pi_department_work(a)$x$; begin
  if position(k in d) = 0 then raise exception 'pir_app_screen changed; update this migration'; end if;
  execute replace(d, k, $x$    when 'Release' then _pp_pi_release(a)
$x$ || k);
end $$;
-- the request and its review lead to it, as on the website
do $$ declare d text; k text; begin
  d := pg_get_functiondef('_pp_pi_request(jsonb)'::regprocedure); k := $x$jsonb_build_object('id', 'review', 'label', 'Review', 'open', _pp_open('Review', jsonb_build_object('r', id_))));$x$;
  if position(k in d) = 0 then raise exception '_pp_pi_request changed; update this migration'; end if;
  execute replace(d, k, replace(k, '))));', '))), jsonb_build_object(''id'', ''release'', ''label'', ''Release'', ''open'', _pp_open(''Release'', jsonb_build_object(''r'', id_))));'));
  d := pg_get_functiondef('_pp_pi_request_review(jsonb)'::regprocedure); k := $x$jsonb_build_object('id', 'request', 'label', 'The request', 'open', _pp_open('Requests', jsonb_build_object('r', id_))));$x$;
  if position(k in d) = 0 or position('exceptions and approvals come with redaction.' in d) = 0 then raise exception '_pp_pi_request_review changed; update this migration'; end if;
  execute replace(replace(d, k, replace(k, '))));', '))), jsonb_build_object(''id'', ''release'', ''label'', ''Release'', ''open'', _pp_open(''Release'', jsonb_build_object(''r'', id_))));')),
    'exceptions and approvals come with redaction.', 'taking something out, with its reason and a second person''''s approval, is on the Release screen.');
end $$;
insert into app_menu_screens (stack, screen, needs) values
  ('public_information', 'Release', array['part:staff', 'part:counsel']::text[])
on conflict (stack, screen) do update set needs = excluded.needs;
select _register_app_screen('public_information', 'Release', 'Public Information', 'Release', 'paperplane', '_app_menu_may(text,text)', 45);

-- ------------------------------------------------------------------ grants
do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('_pp_pi_release_label', '_pp_pi_withheld', '_pp_pi_delivery_row', '_pp_pi_request_release', '_pp_pi_release', '_pir_within', '_pir_visitor', '_pir_public_open', '_pir_public_door') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop;
end $$;
revoke all on function public_request_page(text), public_request_submit(text, jsonb), public_request_status(text, text, text) from public;
grant execute on function public_request_page(text), public_request_submit(text, jsonb), public_request_status(text, text, text) to anon, authenticated;
select _hand_functions_to_app();
