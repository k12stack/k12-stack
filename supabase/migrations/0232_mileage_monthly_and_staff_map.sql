-- 0232 Mileage, part 2: the month goes for approval by itself, at $0.75 a mile, and supervisors may see where staff
-- who chose to share are (docs/work-orders/2026-12-15-app-mileage.md, part 2). MONEY and PERSONAL LOCATION.
--
-- The owner's decisions (Dec 15, 2026):
--   * Approving a day on the phone is the employee's sign-off. Each month's approved days go for approval as one
--     reimbursement request, without the employee sending it, and then follow the ordinary approval (0133).
--   * The rate is $0.75 a mile unless the district changes it in Settings.
--   * Maintenance, directors and supervisors see, on a map, the staff in their own reporting line who turned location
--     sharing on.
--
-- What is here:
--   travel_mileage_rate               $0.75 where a district has not set one, and for each new district
--   my_mileage()                      also says when this month's report goes for approval
--   submit_tracked_mileage_all()      daily: a month's draft goes for approval on the 3rd of the next month
--   finance.expense_reports           a to-do for the traveler's supervisor, with its checks (my work, 0208; 0210)
--   staff_locations.line_since        the person's own choice to share with the people above them (0024's one row a
--                                     person, the last position only; Technology's own choice stays separate)
--   staff_location_*                  settings: the switch for the district, the hours and whether weekends count
--   share_location_with_supervisors   the person turns sharing on or off
--   share_my_location(...)            the phone sends where it is, only while sharing is on and in work hours
--   clear_my_location()               the phone took its position back (at home, or the app stopped sharing)
--   my_location_sharing()             what the phone shows the person: on or off, the hours, who can see
--   staff_map()                       the supervisor's map: their own reporting line, sharing, in work hours
--   purge_staff_locations_all()       hourly: positions older than 12 hours or outside work hours are deleted
--
-- No position goes anywhere but this database. Mileage trips and home stay on the phone, as in 0230. Viewing the map is
-- written to the audit log, so HR can see who looked.

-- ------------------------------------------------------------------ the rate
update settings
   set value = '0.75',
       basis = 'Owner default (Dec 15, 2026): $0.75 a mile. Change it in Settings to match the district''s travel policy.'
 where key = 'travel_mileage_rate' and (value is null or value = 'null'::jsonb);
update settings
   set description = 'Dollars a mile for mileage on expense reports and mileage tracked on the iPhone app. $0.75 unless the district changes it. The IRS business rate for 2026 is $0.725; anything above it is taxable pay.',
       min_value = 0, max_value = 5
 where key = 'travel_mileage_rate';

-- A new district starts at the owner's $0.75, never the demo's figure, and still chooses its own account (0230).
create or replace function _settings_no_demo_mileage() returns trigger
language plpgsql set search_path = public as $$
begin
  if coalesce(current_setting('k12.cloning', true), '') = 'on' then return new; end if;
  if new.key = 'travel_mileage_account' then
    new.value := 'null'::jsonb;
    if new.basis like 'Demo value%' then
      new.basis := 'A district choice from its own travel policy (DEE(LOCAL)). This stack supplies none.';
    end if;
  elsif new.key = 'travel_mileage_rate' then
    new.value := '0.75'::jsonb;
    new.basis := 'Owner default (Dec 15, 2026): $0.75 a mile. Change it in Settings to match the district''s travel policy.';
  end if;
  return new;
end $$;
revoke all on function _settings_no_demo_mileage() from public, anon, authenticated;

-- ------------------------------------------------------------------ the month goes for approval by itself
-- A month's report leaves on the 3rd of the next month, which gives two days to approve the month's last days.
create or replace function _tracked_mileage_sends_on(p_month date) returns date
language sql immutable set search_path = public as $$
  select (p_month + interval '1 month')::date + 2
$$;
revoke all on function _tracked_mileage_sends_on(date) from public, anon, authenticated;
grant execute on function _tracked_mileage_sends_on(date) to k12_app;

-- my_mileage (0230) with one more fact for the phone: the day the open report goes for approval by itself. A report
-- the approver returned waits for the person to send it again.
create or replace function my_mileage() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := current_person_id();
  rate numeric := _setting_num('travel_mileage_rate');
  acct_key text := _setting('travel_mileage_account') #>> '{}';
  commute jsonb := _setting('travel_mileage_counts_commute');
  acct records;
  month_report jsonb;
  days jsonb;
  missing text[] := '{}';
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff claim mileage. Sign in with your staff account.');
  end if;
  select * into acct from records where kind = 'account_code' and key = acct_key;
  if rate is null then missing := array_append(missing, 'its mileage rate'); end if;
  if acct.id is null then missing := array_append(missing, 'the account that pays tracked mileage'); end if;

  select coalesce(jsonb_agg(jsonb_build_object('on', l.on_date, 'miles', l.quantity, 'amount', l.amount,
                                               'report', r.id, 'status', r.status) order by l.on_date desc), '[]')
    into days
    from expense_lines l join expense_reports r on r.id = l.report
   where r.traveler = me and l.tracked and l.on_date >= _mileage_today() - 62;

  select jsonb_build_object('id', r.id, 'status', r.status, 'month', r.mileage_month,
                            'days', count(l.line), 'miles', coalesce(sum(l.quantity), 0), 'amount', coalesce(sum(l.amount), 0),
                            'note', r.note,
                            'sends_on', case when r.status = 'Draft' then _tracked_mileage_sends_on(r.mileage_month) end)
    into month_report
    from expense_reports r left join expense_lines l on l.report = r.id
   where r.traveler = me and r.mileage_month is not null and r.status in ('Draft', 'Returned')
   group by r.id, r.status, r.mileage_month, r.note, r.created_at
   order by r.mileage_month desc, r.created_at desc
   limit 1;

  return jsonb_build_object(
    'allowed', true,
    'ready', cardinality(missing) = 0,
    'reason', case when cardinality(missing) > 0 then
      format('The district has not set %s yet. Finance sets it in Settings; until then the phone keeps your days and sends nothing.',
             array_to_string(missing, ' or '))
    end,
    'rate', rate,
    'account', case when acct.id is not null then acct.name end,
    'counts_commute', case when jsonb_typeof(commute) = 'boolean' then commute else 'false'::jsonb end,
    'commute_set', jsonb_typeof(commute) = 'boolean',
    'auto_send', true,
    'today', _mileage_today(),
    'open_report', month_report,
    'days', days);
end $$;

-- In the district now set in k12.org: each finished month's draft that has days goes for approval. The days on it
-- were each approved by the traveler on the phone, which the owner made their sign-off.
create or replace function _submit_tracked_mileage() returns int
language plpgsql security definer set search_path = public as $$
declare r record; n int := 0; tot numeric;
begin
  for r in select e.id, e.mileage_month from expense_reports e
            where e.status = 'Draft' and e.mileage_month is not null
              and _tracked_mileage_sends_on(e.mileage_month) <= _mileage_today()
              and exists (select 1 from expense_lines l where l.report = e.id)
            order by e.id
            for update skip locked loop
    select sum(amount) into tot from expense_lines where report = r.id;
    update expense_reports set status = 'Submitted', submitted_at = now() where id = r.id;
    perform write_audit('finance.travel.request', 'Allowed',
      format('%s sent for approval by itself: %s tracked mileage, $%s, each day approved by the traveler on the phone',
             r.id, to_char(r.mileage_month, 'FMMonth YYYY'), tot));
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function submit_tracked_mileage_all() returns int
language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- A visitor's sandbox sends nothing.
  for o in select id from organizations where kind <> 'sandbox' loop
    perform set_config('k12.org', o.id::text, true);
    n := n + _submit_tracked_mileage();
  end loop;
  return n;
end $$;
revoke all on function _submit_tracked_mileage(), submit_tracked_mileage_all() from public, anon, authenticated;

-- ------------------------------------------------------------------ the request waits on the supervisor
-- The traveler's direct supervisor (their role assignment), the first answer of _may_approve_travel (0133). Accounts
-- Payable may also decide a report, on Cards and travel, but is not sent each one: `authorize` logs when it is asked,
-- and a list must not write (0208, decision D7).
create or replace function finance_expense_report_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select e.id,
         case when e.mileage_month is not null
              then format('Approve %s''s %s mileage', p.full_name, to_char(e.mileage_month, 'FMMonth'))
              else format('Decide %s''s expense report %s', p.full_name, e.id) end,
         concat_ws(' · ', '$' || to_char(t.total, 'FM999,990.00'),
                   case when t.miles > 0 then trim_scale(t.miles)::text || ' miles' end,
                   case when e.mileage_month is not null then t.days || case when t.days = 1 then ' day' else ' days' end end),
         (e.submitted_at at time zone _tz())::date + 7,
         '#/business_office/cards-and-travel'
    from expense_reports e
    join people p on p.id = e.traveler
    cross join lateral (select coalesce(sum(l.amount), 0) as total,
                               coalesce(sum(l.quantity) filter (where l.kind = 'Mileage'), 0) as miles,
                               count(distinct l.on_date) as days
                          from expense_lines l where l.report = e.id) t
   where e.status = 'Submitted' and e.traveler <> current_person_id()
     and exists (select 1 from role_assignments a
                  where a.person_id = e.traveler and a.supervisor = current_person_id() and assignment_active(a))
$$;
revoke all on function finance_expense_report_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'finance.expense_reports', 'finance', 'finance_expense_report_todo(jsonb)',
                          'Expense and mileage reports waiting on a supervisor');

-- The card's checks. Read only: deciding runs decide_expense_report, which checks the approver again.
create or replace function finance_expense_report_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  e expense_reports; who text; acct text; v_rate numeric := _setting_num('travel_mileage_rate');
  total numeric; miles numeric; days int; lines int; by_hand int; old_rate int; top record; reasons jsonb;
begin
  select * into e from expense_reports where id = p_args ->> 'key';
  if not found then return null; end if;
  select full_name into who from people where id = e.traveler;
  select concat_ws(' ', key, name) into acct from records where id = e.account;
  select coalesce(sum(amount), 0), coalesce(sum(quantity) filter (where kind = 'Mileage'), 0), count(distinct on_date), count(*),
         count(*) filter (where kind = 'Mileage' and not tracked),
         count(*) filter (where kind = 'Mileage' and l.rate is distinct from v_rate)
    into total, miles, days, lines, by_hand, old_rate
    from expense_lines l where l.report = e.id;
  select l.on_date, l.quantity into top from expense_lines l
   where l.report = e.id and l.kind = 'Mileage' order by l.quantity desc nulls last limit 1;

  reasons := jsonb_build_array(
    case when e.mileage_month is null then
           jsonb_build_object('name', 'Receipts', 'ok', null, 'text', 'This report was entered by hand, not tracked on the phone.',
                              'fix', 'Open it on Cards and travel to see each line before you approve.')
         when by_hand = 0 then
           jsonb_build_object('name', 'Signed off', 'ok', true,
                              'text', format('%s approved each of the %s days on the phone, the day it was driven or soon after.', who, days))
         else jsonb_build_object('name', 'Signed off', 'ok', null,
                              'text', format('%s of the mileage lines were entered by hand, not tracked on the phone.', by_hand),
                              'fix', 'Ask what the hand-entered miles were for before you approve.') end,
    case when old_rate = 0 then
           jsonb_build_object('name', 'Rate', 'ok', true, 'text', format('Every mileage line uses the district''s rate, $%s a mile.', trim_scale(v_rate)))
         else jsonb_build_object('name', 'Rate', 'ok', null,
                              'text', format('%s mileage lines use a rate other than today''s $%s a mile.', old_rate, trim_scale(v_rate)),
                              'fix', 'This happens when the rate changed during the month. Approve if the dates match the change.') end,
    case when top.quantity is null or top.quantity <= 250 then
           jsonb_build_object('name', 'Miles in a day', 'ok', true, 'text',
                              coalesce(format('The longest day is %s miles.', trim_scale(top.quantity)), 'There are no mileage lines.'))
         else jsonb_build_object('name', 'Miles in a day', 'ok', null,
                              'text', format('%s has %s miles in one day.', to_char(top.on_date, 'FMMon FMDD'), trim_scale(top.quantity)),
                              'fix', 'Check that the whole day was work driving before you approve.') end);
  return jsonb_build_object(
    'facts', jsonb_build_array(
      jsonb_build_array('Employee', who),
      jsonb_build_array('For', coalesce(to_char(e.mileage_month, 'FMMonth YYYY') || ' mileage', 'Expense report ' || e.id)),
      jsonb_build_array('Total', '$' || to_char(total, 'FM999,990.00')),
      jsonb_build_array('Miles', trim_scale(miles)::text || case when e.mileage_month is not null then format(' on %s days', days) else '' end),
      jsonb_build_array('Account', coalesce(acct, ''))),
    'rec', _review_rec(reasons, 'Ready to approve', 'Review before approving', 'Do not approve yet'));
end $$;
revoke all on function finance_expense_report_review(jsonb) from public, anon, authenticated;
select _register_provider('review', 'finance.expense_reports', 'finance', 'finance_expense_report_review(jsonb)',
                          'Deciding an expense or mileage report');

-- ------------------------------------------------------------------ staff location, shared by choice
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.k, x.v::jsonb, x.b, 'Human Resources', x.l, x.d, x.t, 'department:human_resources', x.mn, x.mx
  from organizations o, (values
    ('staff_location_sharing', 'true', 'boolean', null::numeric, null::numeric,
     'Owner decision (Dec 15, 2026): supervisors see staff who choose to share. HR and counsel confirm before staff are told.',
     'Staff may share their location with supervisors',
     'When on, each employee may turn on "Share my location with my supervisor" in the iPhone app. It is off for everyone until they turn it on. Turning this off stops all sharing and deletes every shared position.'),
    ('staff_location_start_hour', '7', 'number', 0, 23,
     'Product default: work hours start at 7 AM. Change to match the district''s schedules.',
     'Location sharing starts at (hour)',
     'The hour, on the district''s clock, when shared positions start being sent. Before it, nothing is sent or shown.'),
    ('staff_location_end_hour', '18', 'number', 1, 24,
     'Product default: work hours end at 6 PM. Change to match the district''s schedules.',
     'Location sharing ends at (hour)',
     'The hour when shared positions stop being sent. At this hour every shared position is deleted within the hour.'),
    ('staff_location_weekends', 'false', 'boolean', null, null,
     'Product default: weekdays only.',
     'Location sharing on weekends',
     'Whether shared positions are sent and shown on Saturdays and Sundays. Off: weekdays only.')) x(k, v, t, mn, mx, b, l, d)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

-- Technology already keeps one row a person in staff_locations (0024): the last position, nothing earlier, readable
-- by its owner, and its "share for a few hours" choice for the Technology team screen. The same row now also holds a
-- second, separate choice: share with the people above me in my reporting line, in work hours, until I turn it off.
-- One choice never turns on the other, and each screen shows a position only under its own choice.
alter table staff_locations add column if not exists line_since timestamptz;   -- null: not shared with my line

create or replace function _location_hours() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'on', coalesce((_setting('staff_location_sharing'))::text = 'true', false),
    'start', coalesce(_setting_num('staff_location_start_hour'), 7)::int,
    'end', coalesce(_setting_num('staff_location_end_hour'), 18)::int,
    'weekends', coalesce((_setting('staff_location_weekends'))::text = 'true', false))
$$;

-- True during the district's work hours, on its own clock, while the district allows sharing.
create or replace function _location_hours_now() returns boolean
language plpgsql stable security definer set search_path = public as $$
declare h jsonb := _location_hours(); local timestamp := now() at time zone _tz(); hr int;
begin
  hr := extract(hour from local)::int;
  return (h ->> 'on')::boolean
     and hr >= (h ->> 'start')::int and hr < (h ->> 'end')::int
     and ((h ->> 'weekends')::boolean or extract(isodow from local) < 6);
end $$;

-- Technology's own choice is still on for this row, so its position stays for Technology's screen.
create or replace function _location_tech_sharing(s staff_locations) returns boolean
language sql stable set search_path = public as $$
  select coalesce(s.sharing and s.sharing_until > now(), false)
$$;

-- The position is taken back, unless Technology's choice still holds it.
create or replace function _location_forget(p_person uuid) returns void
language sql security definer set search_path = public as $$
  update staff_locations s set lat = null, lng = null, accuracy_m = null, source = null, updated_at = now()
   where s.person_id = p_person and not _location_tech_sharing(s) and s.lat is not null
$$;
revoke all on function _location_hours(), _location_hours_now(), _location_tech_sharing(staff_locations), _location_forget(uuid)
  from public, anon, authenticated;
grant execute on function _location_tech_sharing(staff_locations) to k12_app;

create or replace function my_location_sharing() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); h jsonb := _location_hours(); boss text; s staff_locations;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff share their location. Sign in with your staff account.');
  end if;
  select p.full_name into boss from role_assignments a join people p on p.id = a.supervisor
   where a.person_id = me and a.supervisor is not null and assignment_active(a) limit 1;
  select * into s from staff_locations where person_id = me;
  return jsonb_build_object(
    'allowed', true,
    'district_on', (h ->> 'on')::boolean,
    'on', s.line_since is not null and (h ->> 'on')::boolean,
    'since', s.line_since,
    'hours', h - 'on',
    'in_hours', _location_hours_now(),
    'supervisor', boss,
    'last_sent', case when s.line_since is not null and s.lat is not null then s.updated_at end,
    'sees_staff', exists (select 1 from role_assignments a where a.supervisor = me and assignment_active(a)));
end $$;

create or replace function share_location_with_supervisors(p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff share their location. Sign in with your staff account.');
  end if;
  if coalesce(p_on, false) then
    if not (_location_hours() ->> 'on')::boolean then
      return jsonb_build_object('allowed', false, 'reason', 'Your district has turned location sharing off. Human Resources can turn it on in Settings.');
    end if;
    insert into staff_locations (person_id, line_since) values (me, now())
      on conflict (person_id) do update set line_since = coalesce(staff_locations.line_since, now());
    perform write_audit('people.location.share', 'Allowed', 'Turned on sharing their location with the people above them, in work hours');
  else
    update staff_locations set line_since = null where person_id = me;
    perform _location_forget(me);
    perform write_audit('people.location.share', 'Allowed', 'Turned off sharing their location with the people above them; their position was taken back');
  end if;
  return my_location_sharing();
end $$;

create or replace function share_my_location(p_lat numeric, p_lon numeric, p_accuracy numeric default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not exists (select 1 from staff_locations where person_id = me and line_since is not null) then
    return jsonb_build_object('allowed', false, 'sharing_off', true, 'reason', 'Location sharing is off for you. Turn it on in the app to share.');
  end if;
  if not _location_hours_now() then
    perform _location_forget(me);
    return jsonb_build_object('allowed', false, 'outside_hours', true,
      'reason', 'It is outside work hours, so your location is not shared. Nothing was kept.');
  end if;
  if p_lat is null or p_lon is null or p_lat not between -90 and 90 or p_lon not between -180 and 180
     or coalesce(p_accuracy, 0) not between 0 and 1000 then
    return jsonb_build_object('allowed', false, 'reason', 'The phone could not tell where you are closely enough. It tries again on its own.');
  end if;
  update staff_locations set lat = round(p_lat, 4), lng = round(p_lon, 4), accuracy_m = round(p_accuracy), source = 'phone', updated_at = now()
   where person_id = me;
  return jsonb_build_object('allowed', true, 'at', now());
end $$;

create or replace function clear_my_location() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'You are not signed in. Sign in and try again.'); end if;
  perform _location_forget(me);
  return jsonb_build_object('allowed', true);
end $$;

-- The supervisor's map: people in their own reporting line who share with it, in work hours, sent in the last 12
-- hours. Each look is logged with how many people were shown.
create or replace function staff_map() returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); h jsonb := _location_hours(); staff jsonb; line int; sharing int;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff see the staff map. Sign in with your staff account.');
  end if;
  if not (h ->> 'on')::boolean then
    return jsonb_build_object('allowed', false, 'reason', 'Your district has turned location sharing off. Human Resources can turn it on in Settings.');
  end if;
  select count(*) into line from people p where p.active and p.id <> me and reports_to(p.id, me);
  if line = 0 then
    return jsonb_build_object('allowed', false, 'reason', 'No one reports to you in K12 Stack. The map shows only your own staff.');
  end if;
  select count(*) into sharing from staff_locations s join people p on p.id = s.person_id
   where s.line_since is not null and p.active and p.id <> me and reports_to(p.id, me);
  if _location_hours_now() then
    select coalesce(jsonb_agg(jsonb_build_object('person', p.id, 'name', p.full_name, 'title', p.title,
                                                 'lat', round(s.lat::numeric, 4), 'lon', round(s.lng::numeric, 4),
                                                 'accuracy', s.accuracy_m, 'at', s.updated_at,
                                                 'minutes', floor(extract(epoch from now() - s.updated_at) / 60)::int)
                              order by p.full_name), '[]')
      into staff
      from staff_locations s join people p on p.id = s.person_id
     where s.line_since is not null and s.lat is not null and s.updated_at > now() - interval '12 hours'
       and p.active and p.id <> me and reports_to(p.id, me);
  else
    staff := '[]';
  end if;
  perform write_audit('people.location.view', 'Allowed', format('Staff map: %s shown of %s sharing in their line', jsonb_array_length(staff), sharing));
  return jsonb_build_object('allowed', true, 'in_hours', _location_hours_now(), 'hours', h - 'on',
                            'staff', staff, 'in_line', line, 'sharing', sharing);
end $$;

-- In the district now set in k12.org: a position shared with the line is taken back outside work hours or once it is
-- 12 hours old, unless Technology's choice still holds it; with the district switch off, every line choice ends too.
create or replace function _purge_staff_locations() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not (_location_hours() ->> 'on')::boolean then update staff_locations set line_since = null where line_since is not null; end if;
  update staff_locations s set lat = null, lng = null, accuracy_m = null, source = null, updated_at = now()
   where s.lat is not null and not _location_tech_sharing(s)
     and (not _location_hours_now() or s.updated_at < now() - interval '12 hours' or s.line_since is null);
  get diagnostics n = row_count;
  return n;
end $$;

create or replace function purge_staff_locations_all() returns int
language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  for o in select id from organizations loop
    perform set_config('k12.org', o.id::text, true);
    n := n + _purge_staff_locations();
  end loop;
  return n;
end $$;
revoke all on function _purge_staff_locations(), purge_staff_locations_all() from public, anon, authenticated;

revoke all on function my_location_sharing(), share_location_with_supervisors(boolean), share_my_location(numeric, numeric, numeric),
                       clear_my_location(), staff_map() from public, anon;
grant execute on function my_location_sharing(), share_location_with_supervisors(boolean), share_my_location(numeric, numeric, numeric),
                          clear_my_location(), staff_map() to authenticated;

do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname in ('tracked-mileage-submit', 'staff-locations-purge');
    perform cron.schedule('tracked-mileage-submit', '0 12 * * *', 'select submit_tracked_mileage_all()');   -- 6 am Central (7 in summer)
    perform cron.schedule('staff-locations-purge', '5 * * * *', 'select purge_staff_locations_all()');      -- every hour
  end if;
end $$;

select _hand_functions_to_app();
