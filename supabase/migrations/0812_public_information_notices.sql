-- 0812: the person who asked for records hears where the request stands, and the coordinator hears of a date in time.
-- (docs/design/public-information.md; Build 1, notices that arrive)
--
-- To the requestor, by email, when the request has an email address:
--   * received, with its number, when staff enter it (a request filed online already gets its own email, 0372);
--   * a request to clarify, or a cost estimate, was sent, when staff record that step (0175);
--   * the records are ready, when staff record it (records sent by a private link already get their own email, 0371);
--   * closed or withdrawn, with the reason on file.
-- An email here points to the district's own message. It is not that message: the written notices chapter 552 asks for are still
-- the office's to send, and no wording of the law is added. A date shown is one the system already counts (_pir_deadlines); where
-- it counts none, or the record does not show that the rule was met, no date is given. UNVERIFIED — LEGAL REVIEW REQUIRED:
-- whether a district wants its counsel to read these words first; pir_notices_on turns them all off.
-- To the coordinator: a date of the district's own that is close (pir_due_soon_days), and one that went by after that notice.
-- Each goes once: pir_told holds one small row for each. Requests loaded from an old log tell nobody, and neither do sample requests.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0812: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'pir_notices_on', 'true'::jsonb, 'A district choice. The written notices the law asks for are still sent by the office.', 'Public Information', 'Email people about their request, and remind the coordinator of dates',
       'The person who asked gets a short email when a request is received, when a question or a cost estimate was sent, when records are ready and when it closes. The coordinator is told of a date that is close or went by. No sends none of these.',
       'boolean', 'department:public_information_office'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'pir_notices_on');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('public_information.date_soon', 'public_information', 'Public information: a date on a request is close', false, '{inapp,email}', '{tracking_no}: a date is close',
   'Coming up on request {tracking_no}: {what}. Open the request to see what meets it.', '#/public_information/requests?r={request}'),
  ('public_information.date_passed', 'public_information', 'Public information: a date on a request went by', false, '{inapp,email}', '{tracking_no}: a date went by',
   'Nothing on file meets this on request {tracking_no}: {what}. If it was done, record it on the request.', '#/public_information/requests?r={request}')
on conflict (topic) do nothing;

-- One row for each thing said, so it is said once
create table pir_told (
  request uuid not null references pir_requests(id) on delete cascade,
  notice text not null,                 -- what was said: Received, Clarification sent, ..., soon:<rule>, passed:<rule>
  on_day date not null,                 -- the day of the step, or the date itself
  at timestamptz not null default now(),
  primary key (request, notice, on_day)
);
select _org_table('pir_told');
select _legal_hold_guard_on('pir_told');
revoke all on pir_told from anon, authenticated;

create function _pir_notices_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((_setting('pir_notices_on') #>> '{}')::boolean, true)
$$;

-- Tell the person who asked. True when an email was written.
create function _pir_tell(p_request uuid, p_notice text, p_on date) returns boolean language plpgsql security definer set search_path = public as $$
declare r pir_requests; d jsonb; due date; sub text; txt text; ways text := nullif(trim(coalesce(_setting('pir_public_ways') #>> '{}', '')), ''); said text := to_char(p_on, 'FMMonth FMDD, YYYY'); follow boolean; ok boolean;
begin
  select * into r from pir_requests where id = p_request;
  -- never for an old log being loaded (k12.load, 0356), a sample, or something that happened more than a week ago
  if r.id is null or r.requestor_email is null or r.sample or p_on < _pir_today() - 7 or coalesce(current_setting('k12.load', true), '') <> '' or not _pir_notices_on() then return false; end if;
  if p_notice in ('Clarification sent', 'Cost estimate sent') then
    select e into d from jsonb_array_elements(_pir_deadlines(r)) e where e ->> 'key' = case p_notice when 'Clarification sent' then 'tx.pia.clarification' else 'tx.pia.estimate_response' end limit 1;
    if d ->> 'state' = 'open' and not exists (select 1 from jsonb_array_elements(coalesce(d -> 'conditions', '[]')) c where c ->> 'ok' is distinct from 'true') then due := (d ->> 'due')::date; end if;
  end if;
  case p_notice
    when 'Received' then sub := 'We have your request ' || r.tracking_no;
      txt := format('The district has your request for records. It came in on %s, and its number is %s. Use that number when you write or call about it.', said, r.tracking_no);
    when 'Clarification sent' then sub := 'A question about your request ' || r.tracking_no;
      txt := format('On %s the district wrote to you with a question about your request %s. Please read that message and answer it in writing%s.', said, r.tracking_no, coalesce(' by ' || to_char(due, 'FMMonth FMDD, YYYY'), ''));
    when 'Cost estimate sent' then sub := 'A cost estimate for your request ' || r.tracking_no;
      txt := format('On %s the district sent you a written estimate of what your request %s would cost. Please read it and answer it in writing%s.', said, r.tracking_no, coalesce(' by ' || to_char(due, 'FMMonth FMDD, YYYY'), ''));
    when 'Made available' then sub := 'The records for your request ' || r.tracking_no || ' are ready';
      txt := format('The records for your request %s are ready. ', r.tracking_no) || case r.delivery when 'Inspection in person' then 'Contact the office to set a time to look at them.'
        when 'Paper copies' then 'Contact the office about getting your copies.' else 'If you don''t have them yet, contact the office.' end;
    when 'Closed' then sub := 'Your request ' || r.tracking_no || ' is closed';
      txt := format('The district closed your request %s on %s.%s If you think that is wrong, or you still need something, contact the office.', r.tracking_no, said,
        case when r.close_reason is null or r.close_reason = 'Other' then '' else ' The reason on file: ' || lower(left(r.close_reason, 1)) || substr(r.close_reason, 2) || '.' end);
    else return false;
  end case;
  insert into pir_told (request, notice, on_day) values (r.id, p_notice, p_on) on conflict do nothing;
  if not found then return false; end if;
  follow := _pir_public_open() and exists (select 1 from pir_online where request = r.id);
  txt := txt || coalesce(E'\n\nHow to reach the office: ' || ways, '') || E'\n\nIf you did not ask for records, ignore this email.\n\n' || _sig_district();
  ok := _pir_emailed(_queue_email('public_information:' || lower(replace(p_notice, ' ', '_')), null, r.requestor_email, r.requestor_name, sub, txt,
          case when follow then _portal_link('records') end, case when follow then 'See where it stands' end));
  perform _pir_log(r.id, 'Note', case when ok then format('The requestor was emailed: "%s".', sub) else format('The email to the requestor did not go: "%s". The district reached its daily email limit.', sub) end, '{}');
  return ok;
end $$;

select pg_temp.swap('pir_intake(jsonb)', $x$who text; coord uuid;$x$, $x$who text; coord uuid; told boolean;$x$);
select pg_temp.swap('pir_intake(jsonb)', $x$  return a || jsonb_build_object('id', rid, 'tracking_no', tno);$x$,
  $x$  told := _pir_tell(rid, 'Received', (rec at time zone _pir_tz())::date);
  return a || jsonb_build_object('id', rid, 'tracking_no', tno, 'emailed', told);$x$);
select pg_temp.swap('pir_record_event(uuid,text,date,jsonb,text)', $x$  return a || jsonb_build_object('status', coalesce(k.status_to, r.status));$x$,
  $x$  return a || jsonb_build_object('status', coalesce(k.status_to, r.status), 'emailed', p_kind in ('Clarification sent', 'Cost estimate sent', 'Made available') and _pir_tell(p_id, p_kind, p_on));$x$);
select pg_temp.swap('pir_set_status(uuid,text,text,text)', $x$    perform _publish('public_information.request.closed'$x$, $x$    perform _pir_tell(p_id, 'Closed', _pir_today());
    perform _publish('public_information.request.closed'$x$, 2);
select pg_temp.swap('pir_withdraw_by_rule(uuid,text,text)', $x$  perform _publish('public_information.request.closed'$x$, $x$  perform _pir_tell(p_id, 'Closed', _pir_today());
  perform _publish('public_information.request.closed'$x$);

-- Every weekday morning, inside one district (the timer that calls it is not here). One notice for a request however many of its
-- dates come close together. A date already gone by when this first runs is never told: "went by" follows a "close" that was sent.
create function _daily_public_information_notices() returns int language plpgsql security definer set search_path = public as $$
declare r pir_requests; today date := _pir_today(); ahead int := coalesce((_setting('pir_due_soon_days') #>> '{}')::int, 3); dates jsonb; soon jsonb; gone jsonb; who uuid; head uuid; n int := 0; k text; list_ jsonb;
begin
  if not _pir_notices_on() then return 0; end if;
  head := (select head_person from org_units where id = 'public_information_office');
  for r in select * from pir_requests where status in ('Received', 'In progress', 'Awaiting requestor') and not sample order by received_at loop
    select coalesce(jsonb_agg(e), '[]') into dates from jsonb_array_elements(_pir_deadlines(r)) e where e ->> 'who' = 'district' and e ->> 'due' is not null and not coalesce((e ->> 'optional')::boolean, false);
    select jsonb_agg(e) into soon from jsonb_array_elements(dates) e where e ->> 'state' = 'open' and _pir_business_days_between(today, (e ->> 'due')::date) <= ahead
       and not exists (select 1 from pir_told t where t.request = r.id and t.notice = 'soon:' || (e ->> 'key') and t.on_day = (e ->> 'due')::date);
    select jsonb_agg(e) into gone from jsonb_array_elements(dates) e where e ->> 'state' = 'passed'
       and exists (select 1 from pir_told t where t.request = r.id and t.notice = 'soon:' || (e ->> 'key') and t.on_day = (e ->> 'due')::date)
       and not exists (select 1 from pir_told t where t.request = r.id and t.notice = 'passed:' || (e ->> 'key') and t.on_day = (e ->> 'due')::date);
    who := coalesce((select id from people where id = r.coordinator and active and _access_state(id) is distinct from 'ended'), head);
    continue when who is null;
    foreach k in array array['soon', 'passed'] loop
      list_ := case k when 'soon' then soon else gone end;
      continue when list_ is null;
      perform notify(who, 'public_information.date_' || k, jsonb_build_object('tracking_no', r.tracking_no, 'request', r.id,
        'what', (select string_agg(format('%s (%s)', e ->> 'title', to_char((e ->> 'due')::date, 'FMMonth FMDD')), '; ' order by e ->> 'due', e ->> 'title') from jsonb_array_elements(list_) e)));
      insert into pir_told (request, notice, on_day) select r.id, k || ':' || (e ->> 'key'), (e ->> 'due')::date from jsonb_array_elements(list_) e on conflict do nothing;
      n := n + 1;
    end loop;
  end loop;
  return n;
end $$;

revoke all on function _pir_notices_on(), _pir_tell(uuid, text, date), _daily_public_information_notices() from public, anon, authenticated;
select _hand_functions_to_app();
