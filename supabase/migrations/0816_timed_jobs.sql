-- 0816: the timed jobs that go through every district find their districts (docs/backlog.md; docs/timed-jobs.md; Build 1).
--
-- What was wrong. Twelve timers were SECURITY DEFINER functions owned by k12_app, and k12_app sees no district before one is
-- chosen (0011). So their list of districts was empty and they did nothing: a message set to go later never left, no weekly or
-- morning list was sent, no access review ever closed. 0680, 0686 and 0808 mended four others the same way as here:
--   * the function that LISTS the districts runs as whoever runs it, which is the database's own timer (nobody signed in may run it);
--   * the work inside one district is still a SECURITY DEFINER function of k12_app with that district chosen, so the wall between
--     districts holds: a job can read and write only the district it was given;
--   * a district that fails is written to the database's log as a warning, its own work is undone, and the next one still runs.
-- _timer_orgs() is the one list they share: districts that are Active and not run out, with the stack turned on; no practice or
-- visitor's copy; and once there is one shared demo (0730), not the hidden original. A job that only tells people something may
-- also run in the shared demo, which sends nothing outside; one that would change its made-up records does not.
--
-- The first run must not flood anyone. A job that has never run finds everything that ever went by:
--   * comm_send_due: a message whose time passed more than a day ago goes back to Draft, with the reason on it and a notice to
--     whoever wrote it. It is never sent late by surprise.
--   * sub_sweep: a job that has begun is offered to nobody new (the call made at the last minute is still offered when it is made).
--   * submit_tracked_mileage: only the latest month that is due goes on its own. An older one waits for the person.
--   * close_sis_access_reviews: nobody's access ends at a review nobody was warned about. One already past its date gets 14 more
--     days, and the person who opened it is told; after this every review says so three days ahead.
--   * sync_auto_apply: scheduled runs waiting from before this change stay waiting for a person (marked once, below).
--   * energy and public information: one notice for each person and kind, however many things it is about.
--   * appraisal, governance and federal reminders already say one thing to each person: a count or a list, kept in elv_digests and
--     fp_reminders so it is not said twice.
-- Space: one column on comm_messages, one on sis_access_reviews; no table.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0816: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the list every timer shares
create or replace function _timer_orgs(p_stack text default null, p_shared_demo boolean default false) returns setof uuid
language sql stable set search_path = public as $$
  select g.id from organizations g
   where g.status = 'Active' and (g.expires_at is null or g.expires_at > now())
     and case when g.shared then p_shared_demo
              when g.kind = 'demo' then not exists (select 1 from organizations x where x.shared)
              else g.kind = 'district' end
     and (p_stack is null or exists (select 1 from org_stacks s where s.org_id = g.id and s.stack_id = p_stack))
   order by g.id
$$;
revoke all on function _timer_orgs(text, boolean) from public, anon, authenticated;
grant execute on function _timer_orgs(text, boolean) to k12_app;

-- ------------------------------------------------------------------ 1. messages set to go later
-- Put back to Draft: why, for whoever wrote it
alter table comm_messages add column if not exists held_reason text;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('communications.message_held', 'communications', 'A message you set to go later was not sent', true, '{inapp}', 'Not sent: {title}',
   '{why} It is a draft again. Check that it still makes sense, then send it.', '#/communications/messages'),
  ('student.access_review', 'student', 'An access review is close to its date', true, '{inapp,email}', 'Access review: confirm by {due}',
   '{what} Access to student records that nobody confirms by {due} ends on its own the day after. Open the review to confirm who still needs it.', '#/student_records/data-protection')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.topic in ('communications.message_held', 'student.access_review')
on conflict do nothing;

create or replace function _comm_send_due() returns int language plpgsql security definer set search_path = public as $$
declare m comm_messages; n int := 0; k int; why text;
begin
  for m in select * from comm_messages where status = 'Scheduled' and send_at <= now() order by send_at for update skip locked loop
    why := null;
    if m.send_at < now() - interval '24 hours' then
      why := format('It was set to go on %s and that time passed more than a day ago.', to_char(m.send_at at time zone _tz(), 'FMMonth FMDD "at" FMHH12:MI AM'));
    else
      begin
        k := _send_message(m.id);
        if k = 0 then raise exception 'Nobody is in this audience now.'; end if;
        n := n + k;
        perform write_audit('communications.message.send', 'Allowed', format('%s sent to %s at its scheduled time', m.id, k));
      exception when others then
        why := format('It was set to go on %s and could not be sent: %s', to_char(m.send_at at time zone _tz(), 'FMMonth FMDD "at" FMHH12:MI AM'), left(sqlerrm, 200));
      end;
    end if;
    if why is not null then
      update comm_messages set status = 'Draft', held_reason = why, send_at = null, approved_by = null, approved_at = null where id = m.id;
      perform write_audit('communications.message.held', 'Allowed', format('%s put back to Draft. %s', m.id, why));
      if m.drafted_by is not null then perform notify(m.drafted_by, 'communications.message_held', jsonb_build_object('title', m.title, 'why', why)); end if;
    end if;
  end loop;
  return n;
end $$;
revoke all on function _comm_send_due() from public, anon, authenticated;

create or replace function comm_send_due() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select x from _timer_orgs('communications', true) x where exists (select 1 from comm_messages m where m.org_id = x and m.status = 'Scheduled' and m.send_at <= now()) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _comm_send_due(); exception when others then raise warning 'messages set to go later for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- A class's list belongs to its own staff (0147), and the list is read again when the message goes. By then the person at the
-- keyboard is the approver, or nobody at all, so an approved or scheduled message to a class's families reached no one. It is read
-- as whoever wrote the message, whose right to the class was checked when they sent it and is checked again now.
select pg_temp.swap('learning_class_students_audience(jsonb)', 'current_person_id()', 'coalesce((p_args ->> ''for'')::uuid, current_person_id())', 2);
drop function _comm_recipients(text, text);
create function _comm_recipients(p_kind text, p_ref text, p_for uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare studs jsonb; raw jsonb; wrong text := _comm_ref_problem(p_kind, p_ref);
begin
  if wrong is not null then raise exception '%', wrong; end if;
  case p_kind
    when 'staff_all' then raw := call_provider('audience', 'core.staff', '{"scope":"all"}');
    when 'staff_department' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'department', 'id', p_ref));
    when 'staff_campus' then raw := call_provider('audience', 'core.staff', jsonb_build_object('scope', 'campus', 'id', p_ref));
    when 'guardians_campus' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('campus', _comm_campus(trim(p_ref))));
    when 'guardians_student' then raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', (select jsonb_agg(id) from students where id::text = lower(trim(p_ref)) or local_id = trim(p_ref))));
    when 'guardians_class' then
      if not exists (select 1 from core_providers where kind = 'audience' and key = 'learning.class_students') then
        raise exception 'Teaching and Learning is not supplying class lists here.';
      end if;
      studs := (select coalesce(jsonb_agg(x -> 'person'), '[]') from jsonb_array_elements(call_provider('audience', 'learning.class_students', jsonb_build_object('class', p_ref, 'for', coalesce(p_for, current_person_id())))) x);
      raw := call_provider('audience', 'student.guardians', jsonb_build_object('students', studs));
    else raise exception 'Unknown audience %', p_kind;
  end case;
  return (select coalesce(jsonb_agg(jsonb_build_object('person', x -> 'person', 'kind', coalesce(x -> 'channel_hints' ->> 'kind', 'staff'),
            'email', x -> 'channel_hints' ->> 'email', 'language', coalesce(x -> 'channel_hints' ->> 'language', 'en'),
            'name', x -> 'channel_hints' ->> 'name')), '[]') from jsonb_array_elements(raw) x);
end $$;
revoke all on function _comm_recipients(text, text, uuid) from public, anon, authenticated;
select pg_temp.swap('_send_message(text)', '_comm_recipients(m.audience, m.ref)', '_comm_recipients(m.audience, m.ref, m.drafted_by)');
-- Sent again after it was put back: the reason goes
select pg_temp.swap('submit_message(text, timestamptz)', 'update comm_messages set recipients = cnt, send_at = p_send_at where id = p_message;',
                                                         'update comm_messages set recipients = cnt, send_at = p_send_at, held_reason = null where id = p_message;');

-- ------------------------------------------------------------------ 2. to 6. lists and reminders
create or replace function elevate_digest_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('elevate', true) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _elv_digest(); exception when others then raise warning 'appraisal steps for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- "1 appraisal steps are due": it had never gone out, so nobody had read it. A district's own wording is left alone.
select pg_temp.swap('_elv_digest()', 'jsonb_build_object(''count'', x.items)', 'jsonb_build_object(''count'', x.items, ''steps'', x.items || case when x.items = 1 then '' step is'' else '' steps are'' end)');
update notification_templates t set subject = 'Appraisals: {steps} due or past due', body = 'In the appraisals you are part of, {steps} due within a week or past due. Open the calendar to see each one and the rule behind it.'
  from notification_topics d where d.topic = t.topic and t.topic = 'elevate.digest' and t.subject = d.subject and t.body = d.body;
update notification_topics set subject = 'Appraisals: {steps} due or past due', body = 'In the appraisals you are part of, {steps} due within a week or past due. Open the calendar to see each one and the rule behind it.' where topic = 'elevate.digest';

create or replace function governance_morning_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('governance', true) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _gov_morning(); exception when others then raise warning 'governance morning for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

create or replace function federal_reminder_sweep() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('federal_programs', true) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _fp_remind(); exception when others then raise warning 'federal reminders for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- Public information: each search asked of a department still gets each of its three notices once, but a person hears once a
-- morning of each kind, however many searches it is about ("26-014 and 3 more").
create or replace function _pir_sweep() returns int language plpgsql security definer set search_path = public as $$
declare x record; today date := _pir_today(); n int := 0; said jsonb := '[]';
        before int := coalesce((_setting('pir_remind_days_before') #>> '{}')::int, 1); after int := coalesce((_setting('pir_escalate_after_days') #>> '{}')::int, 1);
begin
  for x in select a.*, r.tracking_no, r.coordinator, u.name unit_name, u.head_person
             from pir_assignments a join pir_requests r on r.id = a.request and r.status in ('Received', 'In progress', 'Awaiting requestor') join org_units u on u.id = a.unit
            where a.status = 'Assigned' loop
    if x.due >= today and x.reminded_at is null and _pir_business_days_between(today, x.due) <= before then
      said := said || jsonb_build_object('t', 'reminder', 'p', x.person, 'a', x.id, 'r', x.request, 'no', x.tracking_no, 'u', x.unit_name, 'd', x.due);
      update pir_assignments set reminded_at = now() where id = x.id;
    end if;
    if x.due < today and x.overdue_at is null then
      said := said || (select jsonb_agg(jsonb_build_object('t', 'overdue', 'p', p, 'a', x.id, 'r', x.request, 'no', x.tracking_no, 'u', x.unit_name, 'd', x.due)) from (select distinct p from unnest(array[x.person, x.head_person]) p) q);
      update pir_assignments set overdue_at = now() where id = x.id;
    end if;
    if x.due < today and x.escalated_at is null and _pir_business_days_between(x.due, today) >= after then
      said := said || (select jsonb_agg(jsonb_build_object('t', 'escalated', 'p', p, 'a', x.id, 'r', x.request, 'no', x.tracking_no, 'u', x.unit_name, 'd', x.due)) from (select x.coordinator p union
          select ra.person_id from role_assignments ra where ra.department_id = 'public_information_office' and ra.role = 'Director' and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)) q);
      update pir_assignments set escalated_at = now() where id = x.id;
    end if;
  end loop;
  for x in select i ->> 't' as topic, (i ->> 'p')::uuid as who, count(*) as c, count(distinct i ->> 'u') as units, min(i ->> 'u') as unit, min((i ->> 'd')::date) as due,
                  (array_agg(i ->> 'no' order by i ->> 'd', i ->> 'no'))[1] as no, (array_agg(i ->> 'a' order by i ->> 'd', i ->> 'no'))[1] as a, (array_agg(i ->> 'r' order by i ->> 'd', i ->> 'no'))[1] as r
             from jsonb_array_elements(said) i where i ->> 'p' is not null group by 1, 2 loop
    perform notify(x.who, 'public_information.' || x.topic, jsonb_build_object('tracking_no', x.no || case when x.c > 1 then format(' and %s more', x.c - 1) else '' end,
      'unit', case when x.units = 1 then x.unit when x.topic = 'escalated' then x.unit || ' or another department' else 'your departments' end,
      'due', to_char(x.due, 'FMMonth FMDD'), 'assignment', x.a, 'request', x.r));
    n := n + 1;
  end loop;
  return n;
end $$;
create or replace function pir_sweep_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('public_information', true) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _pir_sweep(); exception when others then raise warning 'public information searches for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- Energy: what the hourly checks find is told together. One new serious item reads as it always has; several are one notice.
select pg_temp.swap((select oid::regprocedure from pg_proc where proname = f and pronamespace = 'public'::regnamespace),
    'if p_severity in (''High'', ''Critical'') then', 'if p_severity in (''High'', ''Critical'') and coalesce(current_setting(''k12.energy_hourly'', true), '''') = '''' then')
  from unnest(array['_energy_raise', '_energy_raise_equipment']) f;   -- one about a whole site tells nobody
-- An hour in which nothing changed writes nothing here
select pg_temp.swap('_energy_detect()', 'where status in (''Open'', ''Acknowledged'', ''In progress'');', 'where status in (''Open'', ''Acknowledged'', ''In progress'') and priority is distinct from _energy_priority(est_monthly_cost, severity, first_seen, confidence);');
select pg_temp.swap('_energy_detect_meters()', 'where status in (''Open'', ''Acknowledged'', ''In progress'');', 'where status in (''Open'', ''Acknowledged'', ''In progress'') and priority is distinct from _energy_priority(est_monthly_cost, severity, first_seen, confidence);');
create or replace function _energy_hourly() returns int language plpgsql security definer set search_path = public as $$
declare n int; f record; p uuid := (select head_person from org_units where id = 'energy'); was uuid[] := array(select id from energy_exceptions);
begin
  perform set_config('k12.energy_hourly', 'on', true);
  n := _energy_detect();
  perform set_config('k12.energy_hourly', '', true);
  select count(*) as c, (array_agg(title order by priority desc nulls last, title))[1] as title, (array_agg(coalesce(_energy_site_label(site), 'District') order by priority desc nulls last, title))[1] as site,
         (array_agg(recommended_action order by priority desc nulls last, title))[1] as action
    into f from energy_exceptions where severity in ('High', 'Critical') and status = 'Open' and id <> all (was);
  if p is not null and f.c > 0 then
    perform notify(p, 'energy.exception', jsonb_build_object('title', f.title || case when f.c > 1 then format(' (and %s more)', f.c - 1) else '' end, 'site', f.site, 'action', coalesce(f.action, '')));
  end if;
  return n;
end $$;
revoke all on function _energy_hourly() from public, anon, authenticated;
create or replace function energy_detect_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('energy') loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _energy_hourly(); exception when others then raise warning 'energy checks for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.energy_hourly', '', true);
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 7. a month of tracked mileage goes for approval by itself
-- Only the latest month whose day (the 3rd of the next month) has come. An older one waits for the person to look at it and send it.
create or replace function _tracked_mileage_due_month(p_today date) returns date language sql immutable set search_path = public as $$
  select (date_trunc('month', p_today - 2) - interval '1 month')::date
$$;
revoke all on function _tracked_mileage_due_month(date) from public, anon, authenticated;
grant execute on function _tracked_mileage_due_month(date) to k12_app;
select pg_temp.swap('_submit_tracked_mileage()', 'and _tracked_mileage_sends_on(e.mileage_month) <= _mileage_today()', 'and e.mileage_month = _tracked_mileage_due_month(_mileage_today())');
select pg_temp.swap('my_mileage()', 'case when r.status = ''Draft'' then _tracked_mileage_sends_on(r.mileage_month) end', 'case when r.status = ''Draft'' and r.mileage_month >= _tracked_mileage_due_month(_mileage_today()) then _tracked_mileage_sends_on(r.mileage_month) end');
create or replace function submit_tracked_mileage_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select _timer_orgs('finance') loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _submit_tracked_mileage(); exception when others then raise warning 'tracked mileage for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 8. where staff were
-- A promise about people's privacy, so it is kept everywhere a position is held, also in a suspended district or a practice copy.
-- Only the demo's made-up positions stay.
create or replace function purge_staff_locations_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select g.id from organizations g where not g.shared and not (g.kind = 'demo' and exists (select 1 from organizations where shared))
      and exists (select 1 from staff_locations s where s.org_id = g.id and (s.lat is not null or s.line_since is not null)) order by g.id loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _purge_staff_locations(); exception when others then raise warning 'staff positions for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 9. feeds that apply themselves
-- What was staged before the timer worked waits for a person: a feed weeks old must not overwrite what was entered since.
update sync_runs r set detail = coalesce(r.detail, '{}') || '{"notified": true}'
  from sync_staged st where st.run = r.id and st.scheduled and r.status = 'Preview' and not coalesce((r.detail ->> 'notified')::boolean, false);
create or replace function _sync_auto_apply() returns int language plpgsql security definer set search_path = public as $$
declare s record; n int := 0; res jsonb;
begin
  for s in select st.run, st.domain, st.preview, i.auto_apply, i.owner, d.label from sync_staged st
             join sync_runs r on r.id = st.run and r.status = 'Preview'
             join org_integrations i on i.domain = st.domain
             join sync_domains d on d.domain = st.domain
            where st.scheduled and not coalesce((r.detail ->> 'notified')::boolean, false) order by st.staged_at loop
    if s.auto_apply and not coalesce((s.preview ->> 'over_limit')::boolean, false) then
      res := _sync_apply(s.run, false);
      n := n + 1;
    else
      update sync_runs set detail = coalesce(detail, '{}') || '{"notified": true}' where id = s.run;
      if s.owner is not null then
        perform notify(s.owner, 'core.sync_problem', jsonb_build_object('domain', s.label, 'reason',
          case when coalesce((s.preview ->> 'over_limit')::boolean, false)
               then format('The scheduled run would end %s%% of the records, over the %s%% limit. It was stopped for review.', s.preview ->> 'end_share', s.preview ->> 'end_limit_percent')
               else 'A scheduled run is waiting for review.' end), null);
      end if;
    end if;
  end loop;
  return n;
end $$;
revoke all on function _sync_auto_apply() from public, anon, authenticated;
create or replace function sync_auto_apply() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select x from _timer_orgs() x where exists (select 1 from sync_staged st join sync_runs r on r.id = st.run and r.status = 'Preview'
                                                        where st.org_id = x and st.scheduled and not coalesce((r.detail ->> 'notified')::boolean, false)) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _sync_auto_apply(); exception when others then raise warning 'scheduled feeds for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 10. reviews of who may open sensitive student records
-- warned_at: the day someone was told the date is near. No access ends at a review without one.
alter table sis_access_reviews add column if not exists warned_at timestamptz;
create or replace function _close_sis_access_reviews() returns int language plpgsql security definer set search_path = public as $$
declare r sis_access_reviews; n int := 0; k int; left_ int; late boolean; who uuid; today date := (now() at time zone _tz())::date;
begin
  for r in select * from sis_access_reviews where closed_at is null and due <= today + 3 order by due for update loop
    if r.warned_at is null then
      late := r.due < today;
      if late then r.due := today + 14; end if;
      update sis_access_reviews set due = r.due, warned_at = now() where id = r.id;
      select count(*) into left_ from sis_access_review_items where review = r.id and confirmed_at is null;
      continue when left_ = 0;
      -- whoever opened it; if they have left, everyone who may run one
      for who in select p.id from people p where p.active and _access_state(p.id) is distinct from 'ended'
                  and (p.id = r.opened_by or not exists (select 1 from people q where q.id = r.opened_by and q.active and _access_state(q.id) is distinct from 'ended') and has_capability(p.id, 'sis.protect.manage')) loop
        perform notify(who, 'student.access_review', jsonb_build_object('due', to_char(r.due, 'FMMonth FMDD'),
          'what', case when late then 'This review was past its date and nobody had been told, so it has 14 more days. ' else '' end
                  || case when left_ = 1 then '1 line is not confirmed yet.' else left_ || ' lines are not confirmed yet.' end));
      end loop;
    elsif r.due < today then
      insert into person_capabilities (person_id, capability, effect, reason)
        select i.person, i.capability, 'deny', 'Access review ' || r.due || ': not confirmed' from sis_access_review_items i
         where i.review = r.id and i.confirmed_at is null
           and not exists (select 1 from person_capabilities p where p.person_id = i.person and p.capability = i.capability);
      get diagnostics k = row_count; n := n + k;
      update sis_access_review_items set lapsed = true where review = r.id and confirmed_at is null;
      update sis_access_reviews set closed_at = now() where id = r.id;
    end if;
  end loop;
  return n;
end $$;
revoke all on function _close_sis_access_reviews() from public, anon, authenticated;
create or replace function close_sis_access_reviews() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select x from _timer_orgs('student') x where exists (select 1 from sis_access_reviews r where r.org_id = x and r.closed_at is null and r.due <= current_date + 3) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + _close_sis_access_reviews(); exception when others then raise warning 'access reviews for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 11. state report checks (nothing until a real collection is loaded)
create or replace function report_check_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  if not exists (select 1 from report_collections where not fixture) then return 0; end if;
  for o in select _timer_orgs() loop
    perform set_config('k12.org', o::text, true);
    begin n := n + report_check_today(); exception when others then raise warning 'report checks for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ 12. substitute jobs (mended in 0808; now on the shared list)
-- A job that has begun is offered to nobody new by the timer. It stays open an hour for anyone who has the offer, as 0808 set.
select pg_temp.swap('sub_sweep()', 'where status = ''Open'' and ends >= lt::date and coalesce(next_offers_at, now()) <= now()',
                                   'where status = ''Open'' and (starts > lt::date or starts = lt::date and start_time > lt::time) and coalesce(next_offers_at, now()) <= now()');
create or replace function sub_sweep_all() returns int language plpgsql set search_path = public as $$
declare o uuid; n int := 0;
begin
  for o in select x from _timer_orgs('people', true) x
      where exists (select 1 from sub_jobs j where j.org_id = x and j.status = 'Open' and (coalesce(j.next_offers_at, now()) <= now() or j.starts <= current_date)) loop
    perform set_config('k12.org', o::text, true);
    begin n := n + sub_sweep(); exception when others then raise warning 'sub jobs for %: %', o, sqlerrm; end;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;

-- ------------------------------------------------------------------ the morning's reminders, every area under one timer
-- Every _daily_<area>_notices() there is, one after another, one district after another. Technology's already runs each hour with
-- the facilities sweep (0810). One that fails is a warning in the log, and the next still runs.
create or replace function daily_notices_all() returns int language plpgsql set search_path = public as $$
declare o uuid; f text; n int := 0; k int; fns text[] := array(select p.proname::text from pg_proc p where p.pronamespace = 'public'::regnamespace and p.pronargs = 0
                                                                 and p.proname ~ '^_daily_[a-z_]+_notices$' and p.proname <> '_daily_technology_notices' order by 1);
begin
  for o in select _timer_orgs(null, true) loop
    perform set_config('k12.org', o::text, true);
    foreach f in array fns loop
      begin execute format('select %I()', f) into k; n := n + coalesce(k, 0);
      exception when others then raise warning '% for %: %', f, o, sqlerrm; end;
    end loop;
  end loop;
  perform set_config('k12.org', '', true);
  return n;
end $$;
revoke all on function daily_notices_all() from public, anon, authenticated;

-- ------------------------------------------------------------------ when each one runs: never two of the big ones in the same minute
-- UTC. Central is six hours behind in winter, five in summer. The same name replaces the old time.
do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.schedule('daily-notices', '52 12 * * 1-5', 'select public.daily_notices_all()');              -- 6:52 am Central (7:52 in summer), Monday to Friday
    perform cron.schedule('governance-morning', '36 12 * * 1-5', 'select public.governance_morning_all()');
    perform cron.schedule('federal-reminders', '12 13 * * 1-5', 'select public.federal_reminder_sweep()');
    perform cron.schedule('public-information-sweep', '22 13 * * 1-5', 'select public.pir_sweep_all()');
    perform cron.schedule('elevate-digest', '27 13 * * 1', 'select public.elevate_digest_all()');
    perform cron.schedule('tracked-mileage-submit', '12 12 * * *', 'select public.submit_tracked_mileage_all()');
    perform cron.schedule('sis-access-reviews', '23 11 * * *', 'select public.close_sis_access_reviews()');
    perform cron.schedule('energy-detect', '38 * * * *', 'select public.energy_detect_all()');
    perform cron.schedule('staff-locations-purge', '28 * * * *', 'select public.purge_staff_locations_all()');
    perform cron.schedule('sync-auto-apply', '9,24,39,54 * * * *', 'select public.sync_auto_apply()');
    perform cron.schedule('report-check', '42 10 * * *', 'select public.report_check_all()');                  -- after the shared demo's nightly reset
  end if;
end $$;

select _hand_functions_to_app();
