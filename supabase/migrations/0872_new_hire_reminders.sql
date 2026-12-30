-- 0872: new hire papers say so by themselves (rivals audit, December 2026).
-- To the new hire   when their papers are ready, two days before one is due, and once when it is late. One message a morning, whatever it holds.
-- To HR             the people who do the work hear on a morning when a step of ours is late, or a new hire's is: names and how many.
-- To those named    for the I-9 (0871): section 2 due or late, a receipt or an end date coming up at 90 days, 30 days and once past. The message says
--                   only that a form needs a look and never why, because an email or a phone's lock screen may be read by someone else.
-- _daily_newhire_notices() is one of the reminders the weekday morning job calls inside each district (0816 finds it by its name). It is not a
-- timer itself. One switch turns all of it off. Someone already hired before this hears nothing old: only steps started since 0870 are said.
-- Space: what has been said is kept on the step or the form itself. No new table.
-- Checks: stacks/people/tests/new_hire_reminders.test.sql.
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'newhire_notices_on', 'true'::jsonb, 'A district choice. No law asks for the reminder.', 'Human Resources', 'Remind people about new hire papers',
       'A message to a new hire when papers are ready, before one is due and once when it is late, and to Human Resources when a step is late.', 'boolean', 'department:human_resources' from organizations o on conflict do nothing;
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.newhire_ready', 'employee', 'Your new hire papers are ready', false, '{inapp,email}', 'Your new hire papers are ready', '{what} for you to fill in or sign. You can start before your first day.', '#/campus/my-papers'),
  ('people.newhire_due', 'employee', 'One of your new hire papers is due or late', false, '{inapp,email}', '{what}', '{list} Open My papers to finish.', '#/campus/my-papers'),
  ('people.newhire_team', 'people', 'New hire papers are late', false, '{inapp,email}', '{what}', '{list} Open New hires to see each one.', '#/hr/new-hires'),
  ('people.form_look', 'people', 'A Form I-9 needs a look', false, '{inapp,email}', '{what}', 'Open I-9 forms to see which and why. This message doesn''t say.', '#/hr/i-9-forms')
on conflict (topic) do nothing;
alter table i9_forms add column told jsonb not null default '{}';
comment on column i9_forms.told is 'What the people named have been told about this form (0872): due2, and for the receipt and the end date the day it was about and the stage.';

create function _daily_newhire_notices() returns int language plpgsql security definer set search_path = public as $$
declare x record; n int := 0; today date := (now() at time zone _tz())::date; who uuid; late_ int; names text[];
begin
  if not hr_setting_bool('newhire_notices_on', true) then return 0; end if;
  -- the new hire
  for x in
    with say as (select i.id, i.person, i.label, i.due, i.told, case when not i.told ? 'ready' and i.due >= today then 'ready' when i.due < today and not i.told ? 'late' then 'late' when i.due between today and today + 2 and not i.told ? 'soon' then 'soon' end as what
                   from onboarding_items i join people p on p.id = i.person and p.active where i.paper is not null and i.owner = 'employee' and i.done_at is null and (i.paper <> 'notice' or i.envelope is not null) and i.due > today - 60)
    select person, what = 'ready' as fresh, count(*) n, count(*) filter (where what = 'late') late, array_agg(id) ids, (array_agg(label || case when what = 'late' then ', was due ' else ', due ' end || to_char(due, 'FMMonth FMDD') || '.' order by due, label))[1:6] lines
      from say where what is not null group by person, what = 'ready' loop
    update onboarding_items i set told = i.told || case when x.fresh then case when i.due <= today + 2 then '{"ready":1,"soon":1}'::jsonb else '{"ready":1}'::jsonb end when i.due < today then '{"ready":1,"soon":1,"late":1}'::jsonb else '{"soon":1}'::jsonb end where i.id = any (x.ids);
    perform notify(x.person, case when x.fresh then 'people.newhire_ready' else 'people.newhire_due' end, jsonb_build_object('list', array_to_string(x.lines, ' '),
      'what', case when x.fresh then _n_words(x.n, 'paper is', 'papers are') || ' ready' when x.late > 0 then _n_words(x.late, 'new hire paper is', 'new hire papers are') || ' late' else _n_words(x.n, 'new hire paper is', 'new hire papers are') || ' due soon' end));
    n := n + 1;
  end loop;
  -- Human Resources: each late step once, in one message
  select count(*), (array_agg(distinct _hire_strip(p.full_name)))[1:12] into late_, names from onboarding_items i join people p on p.id = i.person and p.active
   where i.paper is not null and i.done_at is null and i.due < today and not i.told ? 'team' and i.due > today - 60;
  if late_ > 0 then
    update onboarding_items set told = told || '{"team":1}' where paper is not null and done_at is null and due < today and not told ? 'team' and due > today - 60;
    for who in select distinct a.person_id from role_assignments a join roles r on r.name = a.role join people p on p.id = a.person_id and p.active where a.department_id = 'human_resources' and assignment_active(a) and role_rank(r.base) between 2 and 3 loop
      perform notify(who, 'people.newhire_team', jsonb_build_object('what', _n_words(late_, 'new hire paper is', 'new hire papers are') || ' late', 'list', 'For ' || array_to_string(names, ', ') || '.')); n := n + 1;
    end loop;
  end if;
  -- the people named for the I-9. The message holds no name and no reason.
  if _newhire_mode('hr_i9_here') <> 'off' then
    late_ := 0;
    for x in
      select f.id, f.told, least(f.receipt_by, f.look_again_by) as by_, case when f.short_job then f.first_day else _weekdays_after(f.first_day, 3) end as due2,
             exists (select 1 from i9_parts where form = f.id and part = 'Section 1') and (not exists (select 1 from i9_parts where form = f.id and part = 'Section 2') or f.reopened = 'Section 2') as wants2
        from i9_forms f join people p on p.id = f.person and p.active where f.set_aside_at is null loop
      if x.wants2 and x.due2 <= today + 1 and x.told ->> 'due2' is distinct from (x.due2::text || case when x.due2 < today then ' late' else '' end) and x.due2 > today - 60 then
        update i9_forms set told = told || jsonb_build_object('due2', x.due2::text || case when x.due2 < today then ' late' else '' end) where id = x.id; late_ := late_ + 1;
      elsif x.by_ <= today + 90 and x.told ->> 'again' is distinct from (x.by_::text || case when x.by_ < today then ' late' when x.by_ <= today + 30 then ' 30' else ' 90' end) then
        update i9_forms set told = told || jsonb_build_object('again', x.by_::text || case when x.by_ < today then ' late' when x.by_ <= today + 30 then ' 30' else ' 90' end) where id = x.id; late_ := late_ + 1;
      end if;
    end loop;
    if late_ > 0 then
      for who in select person from i9_people where ended_at is null loop perform notify(who, 'people.form_look', jsonb_build_object('what', _n_words(late_, 'Form I-9 needs a look', 'Forms I-9 need a look'))); n := n + 1; end loop;
    end if;
  end if;
  return n;
end $$;
revoke all on function _daily_newhire_notices() from public, anon, authenticated;
select _hand_functions_to_app();
