-- 0235 "Your technician is on site" (docs/work-orders/2026-12-16-app-offline-watch-photos.md).
--
-- Whoever opened a work order hears when its technician reaches the campus. Only the person who opened it hears,
-- and only this:
--
--   * The technician turned it on in the iPhone app (set_arrival_notices). The app says plainly, before and after,
--     that the person who opened a work order is told when they arrive. Turning it off stops it at once.
--   * The work order is assigned to them and still open (not completed or on hold), and has a campus.
--   * Arrival only: the phone says it reached the campus of a work order assigned to the technician. No location,
--     no route and no time on site is sent or kept: the server keeps only which work order and which day.
--   * Work hours only: Monday to Friday, 6 AM to 6 PM in the district's time zone.
--   * Once per work order per day, and never to the technician themself.
--
-- The notice goes through notify() (0146), so it lands in the K12 Stack inbox, and on a phone or browser that has
-- notifications on (0222) as "Work Orders: Your technician is on site." with nothing from the work order on the
-- Lock Screen. In the inbox the person sees which work order.
--
--   arrival_notices()            the technician's own switch
--   set_arrival_notices(p_on)    turn it on or off
--   work_order_arrived(p_id)     the phone reached this work order's campus

create table if not exists arrival_notice_consent (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person uuid not null references people(id) on delete cascade,
  turned_on_at timestamptz not null default now(),
  primary key (org_id, person)
);
select _org_table('arrival_notice_consent');
revoke select, insert, update, delete on arrival_notice_consent from authenticated;

create table if not exists work_order_arrivals (
  org_id uuid not null default current_org() references organizations(id) on delete cascade,
  work_order text not null references work_orders(id),
  day date not null,
  technician uuid not null references people(id),
  requester uuid not null references people(id),
  at timestamptz not null default now(),
  primary key (org_id, work_order, day)
);
select _org_table('work_order_arrivals');
revoke select, insert, update, delete on work_order_arrivals from authenticated;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('facilities.technician_arrived', 'facilities', 'Your technician is on site', false, '{inapp}',
   'Your technician is on site for {work_order}',
   'The technician assigned to {work_order} has arrived at the campus.', '#/facilities/work-orders?id={work_order}')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t
 where t.topic = 'facilities.technician_arrived' on conflict do nothing;

-- The district's working hours for this notice: Monday to Friday, 6 AM to 6 PM where the district is.
create or replace function _arrival_in_work_hours(p_at timestamptz default now()) returns boolean
language sql stable set search_path = public as $$
  with here as (select p_at at time zone coalesce(
      (select value #>> '{}' from settings where key = 'district_timezone' and org_id = current_org()),
      (select value #>> '{}' from settings where key = 'hr_time_zone' and org_id = current_org()),
      'America/Chicago') as t)
  select extract(isodow from t) between 1 and 5 and t::time >= time '06:00' and t::time < time '18:00' from here
$$;
revoke all on function _arrival_in_work_hours(timestamptz) from public, anon, authenticated;

create or replace function arrival_notices() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  return jsonb_build_object('allowed', true,
    'on', exists (select 1 from arrival_notice_consent where person = me and org_id = current_org()),
    'explain', 'When you reach the campus of a work order assigned to you, during work hours, the person who opened it is told you are on site. Only that is sent: not where you are, and not when you leave.');
end $$;

create or replace function set_arrival_notices(p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  if coalesce(p_on, false) then
    insert into arrival_notice_consent (person) values (me) on conflict do nothing;
    perform write_audit('facilities.arrival_notice', 'Allowed', 'Turned on');
  else
    delete from arrival_notice_consent where person = me and org_id = current_org();
    perform write_audit('facilities.arrival_notice', 'Allowed', 'Turned off');
  end if;
  return jsonb_build_object('allowed', true, 'on', coalesce(p_on, false));
end $$;

create or replace function work_order_arrived(p_id text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); w work_orders; today date; tz text;
begin
  if me is null or coalesce(current_level(), 6) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  if not exists (select 1 from arrival_notice_consent where person = me and org_id = current_org()) then
    return jsonb_build_object('allowed', false, 'reason', 'Arrival notices are off. Turn them on in Settings.');
  end if;
  select * into w from work_orders where id = p_id and org_id = current_org();
  if not found or w.assigned_to is distinct from me then
    return jsonb_build_object('allowed', false, 'reason', 'Only a work order assigned to you sends an arrival notice.');
  end if;
  if w.status in ('Completed', 'On hold') or w.location is null then
    return jsonb_build_object('allowed', true, 'sent', false, 'reason', 'This work order is not waiting on a visit.');
  end if;
  if not _arrival_in_work_hours() then
    return jsonb_build_object('allowed', true, 'sent', false, 'reason', 'Arrival notices go only during work hours.');
  end if;
  if w.created_by is null or w.created_by = me
     or not exists (select 1 from people p where p.id = w.created_by and p.active) then
    return jsonb_build_object('allowed', true, 'sent', false, 'reason', 'Nobody else is waiting to hear.');
  end if;
  tz := coalesce((select value #>> '{}' from settings where key = 'district_timezone' and org_id = current_org()),
                 (select value #>> '{}' from settings where key = 'hr_time_zone' and org_id = current_org()), 'America/Chicago');
  today := (now() at time zone tz)::date;
  insert into work_order_arrivals (work_order, day, technician, requester) values (w.id, today, me, w.created_by)
    on conflict do nothing;
  if not found then
    return jsonb_build_object('allowed', true, 'sent', false, 'reason', 'Already told today.');
  end if;
  perform notify(w.created_by, 'facilities.technician_arrived', jsonb_build_object('work_order', w.id));
  perform write_audit('facilities.arrival_notice', 'Allowed', w.id);
  return jsonb_build_object('allowed', true, 'sent', true);
end $$;

grant execute on function arrival_notices(), set_arrival_notices(boolean), work_order_arrived(text) to authenticated;
revoke execute on function arrival_notices(), set_arrival_notices(boolean), work_order_arrived(text) from public, anon;

select _hand_functions_to_app();
