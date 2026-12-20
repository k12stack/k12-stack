-- 0276 Siri, the ask bar and Apple Intelligence read every stack (batch 1 of the native rebuild plan, Thomas, Dec 20:
-- "Go on the plan"). Before this, Siri could read 18 answers in 9 stacks; eleven stacks had none. This adds 24
-- answers (0226's contract) across 15 stacks. Each one reads only, runs in the API's read-only transaction, and is
-- offered only to the people who can already open those records on the stack's own screen. Learning and Student
-- Records answers carry counts only: no student's name, id or detail. Answers that state dollars are private and
-- carry a quiet sentence for reading aloud.
--
-- Safety's answers leave out anyone whose read the stack writes down (the superintendent by standing): an answer
-- can't write, so it can't keep that log. Those people read Safety on its screens.

-- ================================================================ ops
-- Answers a person can ask (0226) for three operations stacks: Safety and Security, Facility Rentals and Energy.
-- Each answer only reads. Each is offered to the people who may open the records on the stack's own screens, by the
-- stack's own read rule, and tells them nothing those screens would not.

-- ================================================================ Safety and Security
-- The Safety screens are open to the department (safety.view: Safety and Security staff, and the chief over them) on
-- every campus, and to a principal or assistant principal on their own campus (_ss_my_campuses(), 0261). The
-- superintendent also reads them, by standing rather than by a role in the department, and the stack writes each of
-- those reads down (_ss_note_read). An answer runs in a read-only transaction and can write nothing, so it cannot keep
-- that log: these answers are not offered to a person whose read the stack would have to write down. They open the
-- Today, Calendar, Doors and Drills screens instead, where the read is logged. Every other ss_ read function writes
-- that log too, so the answers read the tables directly and use only the pure readers (_ss_week_state, _ss_item).

-- ---------------------------------------------------------------- What my campus owes this week
-- What it answers: for each campus the person may see (and the district's own duties, for the department), the duties
-- that are overdue or due in the next 7 days, this week's exterior door inspection, and the open door and lock reports.
-- Who may ask: Safety and Security staff (safety.view) for every campus, and a principal or assistant principal for
-- their own campus, as on Safety today. Not a reader whose reads the stack logs (see above).
create or replace function safety_this_week_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  dept boolean; mine uuid[]; logged boolean; can boolean; today date; wk date; pick records; n_places int;
  o int; d int; n_rep int; n_rck int; door_names text[]; door_places int; place text; fst jsonb; nxt jsonb;
  rows jsonb; s1 text; s2 text; w jsonb; plain constant text := '\s*\((demo|synthetic)\)$';
begin
  dept := _ss_can('safety.view');
  mine := _ss_my_campuses();
  -- The superintendent's standing read, which _ss_note_read writes down: level 5 with no role in the department.
  logged := coalesce((select p.level from people p where p.id = me), 0) >= 5
            and not exists (select 1 from role_assignments a where a.person_id = me and a.department_id = 'safety' and assignment_active(a));
  can := _answer_staff() and (dept or cardinality(mine) > 0) and not logged;
  if op = 'describe' then
    return jsonb_build_object('title', 'What my campus owes this week', 'app', 'safety', 'can', can, 'private', false,
      'say', jsonb_build_array('safety this week', 'what does my campus owe', 'what is due this week', 'safety duties', 'overdue safety',
                               'door inspection', 'door inspections', 'door reports', 'lock reports', 'safety calendar', 'what safety is due'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'campus_key', 'label', 'Campus', 'ask', 'Which campus?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'campus_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', regexp_replace(r.name, plain, '')) order by r.name), '[]')
                                from records r where r.id = any (mine))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  today := _ss_today(); wk := _ss_week(today);
  select * into pick from records r where r.key = f ->> 'campus_key' and r.id = any (mine);
  f := jsonb_strip_nulls(jsonb_build_object('campus_key', pick.key));

  with c as (
    select u.location as campus, regexp_replace(r.name, plain, '') as name
      from org_units u join records r on r.id = u.location
     where u.kind = 'campus' and u.location = any (mine) and (pick.id is null or u.location = pick.id)
       and coalesce((select p.in_use from ss_campus_profile p where p.campus = u.location), true)
    union all
    select null, 'District' where dept and pick.id is null),
  q (campus, name, overdue, due, first_due, next_due, door, reports, rechecks) as (
  select c.campus, c.name,
    (select count(*) from ss_calendar_items i where i.org_id = current_org() and i.campus is not distinct from c.campus and i.status = 'Open' and i.due_on < today),
    (select count(*) from ss_calendar_items i where i.org_id = current_org() and i.campus is not distinct from c.campus and i.status = 'Open' and i.due_on between today and today + 7),
    (select jsonb_build_object('title', i.title, 'due', i.due_on, 'where', c.name) from ss_calendar_items i
      where i.org_id = current_org() and i.campus is not distinct from c.campus and i.status = 'Open' and i.due_on <= today + 7 order by i.due_on, i.title, i.seq limit 1),
    (select jsonb_build_object('title', i.title, 'due', i.due_on, 'where', c.name) from ss_calendar_items i
      where i.org_id = current_org() and i.campus is not distinct from c.campus and i.status = 'Open' and i.due_on > today + 7 order by i.due_on, i.title, i.seq limit 1),
    case when c.campus is not null and exists (select 1 from ss_doors x where x.campus = c.campus and _ss_sweep_door(x))
         then _ss_week_state(c.campus, wk) ->> 'state' end,
    (select count(*) from ss_deficiencies x where x.org_id = current_org() and x.campus = c.campus and x.status in ('Reported', 'Repair opened')),
    (select count(*) from ss_deficiencies x where x.org_id = current_org() and x.campus = c.campus and x.status = 'Fixed, awaiting re-check')
    from c)
  select coalesce(jsonb_agg(jsonb_build_object('campus', q.campus, 'name', q.name, 'overdue', q.overdue, 'due', q.due, 'first_due', q.first_due,
           'next_due', q.next_due, 'door', q.door, 'reports', q.reports, 'rechecks', q.rechecks)), '[]')
    into w from q;

  select coalesce(sum(overdue), 0), coalesce(sum(due), 0), coalesce(sum(reports), 0), coalesce(sum(rechecks), 0),
         count(*) filter (where campus is not null), count(*) filter (where door is not null),
         coalesce(array_agg(name order by name) filter (where door is not null and door <> 'Inspected'), '{}')
    into o, d, n_rep, n_rck, n_places, door_places, door_names from jsonb_to_recordset(w) as x(campus uuid, name text, overdue int, due int, first_due jsonb, next_due jsonb, door text, reports int, rechecks int);
  -- The oldest overdue duty, else the soonest due; and the next one after this week.
  select x.first_due into fst from jsonb_to_recordset(w) as x(campus uuid, name text, overdue int, due int, first_due jsonb, next_due jsonb, door text, reports int, rechecks int) where first_due is not null order by (first_due ->> 'due')::date, first_due ->> 'title' limit 1;
  select x.next_due into nxt from jsonb_to_recordset(w) as x(campus uuid, name text, overdue int, due int, first_due jsonb, next_due jsonb, door text, reports int, rechecks int) where next_due is not null order by (next_due ->> 'due')::date, next_due ->> 'title' limit 1;

  if jsonb_array_length(w) = 0 then
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/safety/today',
      'say', 'You have no campus in use to answer for.');
  end if;
  place := case when n_places = 1 and not exists (select 1 from jsonb_array_elements(w) e where e ->> 'campus' is null)
                     then 'at ' || (select e ->> 'name' from jsonb_array_elements(w) e where e ->> 'campus' is not null)
                when n_places = 0 then 'for the district'
                when exists (select 1 from jsonb_array_elements(w) e where e ->> 'campus' is null) then format('at your %s campuses or for the district', n_places)
                else format('at your %s campuses', n_places) end;

  if o + d = 0 then
    s1 := format('Nothing is overdue or due in the next 7 days %s', place)
          || coalesce(format('. The next duty is %s%s, due %s', lower(nxt ->> 'title'),
                             case when n_places > 1 or nxt ->> 'where' = 'District' then ' ' || case when nxt ->> 'where' = 'District' then 'for the district' else 'at ' || (nxt ->> 'where') end else '' end,
                             to_char((nxt ->> 'due')::date, 'FMMonth FMDD')), '') || '.';
  else
    s1 := format('You have %s %s. The %s is %s%s, %s %s.',
                 _and_list(array_remove(array[case when o > 0 then _n_words(o, 'duty', 'duties') || ' overdue' end,
                                              case when d > 0 then _n_words(d, 'duty', 'duties') || ' due in the next 7 days' end], null)),
                 place, case when o > 0 then 'oldest' else 'first' end, lower(fst ->> 'title'),
                 case when n_places > 1 or fst ->> 'where' = 'District' then ' ' || case when fst ->> 'where' = 'District' then 'for the district' else 'at ' || (fst ->> 'where') end else '' end,
                 case when (fst ->> 'due')::date < today then 'due since' else 'due' end, to_char((fst ->> 'due')::date, 'FMMonth FMDD'));
  end if;
  s2 := case when door_places = 0 then null
             when cardinality(door_names) = 0 then 'This week''s door inspection is recorded' || case when door_places > 1 then ' at every campus' else '' end
             when n_places = 1 then 'This week''s door inspection is not recorded yet'
             else 'This week''s door inspection is not recorded yet at ' || _and_list(door_names) end;
  if n_rep + n_rck > 0 then
    s2 := case when s2 is null then '' else s2 || ', and ' end
          || case when n_rep + n_rck = 1 then '1 door or lock report is open' else (n_rep + n_rck) || ' door or lock reports are open' end
          || case when n_rck = 0 then '' when n_rep + n_rck = 1 then ', fixed and waiting for its re-check' else format(', %s fixed and waiting for a re-check', n_rck) end;
  end if;
  if s2 is not null then s2 := upper(left(s2, 1)) || substr(s2, 2) || '.'; end if;

  select coalesce(jsonb_agg(jsonb_build_object('label', t.name,
           'value', case when t.overdue + t.due = 0 then 'Nothing due this week'
                         else _and_list(array_remove(array[case when t.overdue > 0 then t.overdue || ' overdue' end,
                                                           case when t.due > 0 then t.due || ' due this week' end], null)) end,
           'detail', trim(concat_ws(' ',
               case when t.first_due is not null then format('%s: %s, due %s.', case when (t.first_due ->> 'due')::date < today then 'Oldest' else 'First' end,
                                                            t.first_due ->> 'title', to_char((t.first_due ->> 'due')::date, 'FMMon FMDD')) end,
               case when t.door = 'Inspected' then 'Door inspection recorded this week.'
                    when t.door is not null then 'Door inspection not recorded yet this week.' end,
               case when t.reports + t.rechecks > 0 then _n_words(t.reports + t.rechecks, 'door or lock report', 'door or lock reports') || ' open'
                      || case when t.rechecks > 0 then format(', %s waiting for re-check.', t.rechecks) else '.' end end,
               case when t.overdue + t.due = 0 and t.next_due is not null then format('Next: %s, due %s.', t.next_due ->> 'title', to_char((t.next_due ->> 'due')::date, 'FMMon FMDD')) end)),
           'tone', case when t.overdue > 0 then 'bad' when t.due > 0 or (t.door is not null and t.door <> 'Inspected') or t.reports + t.rechecks > 0 then 'warn' else 'ok' end)
         order by t.overdue desc, t.due desc, t.campus is null, t.name) filter (where t.n <= 8), '[]')
    into rows from (select x.*, row_number() over (order by x.overdue desc, x.due desc, x.campus is null, x.name) n from jsonb_to_recordset(w) as x(campus uuid, name text, overdue int, due int, first_due jsonb, next_due jsonb, door text, reports int, rechecks int)) t;

  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', o + d, 'rows', rows,
    'link', '#/safety/today', 'say', concat_ws(' ', s1, s2));
end $$;
revoke all on function safety_this_week_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'safety.this_week', 'safety', 'safety_this_week_answer(jsonb)', 'What my campus owes this week');

-- ---------------------------------------------------------------- When is the next drill
-- What it answers: the drills planned at the person's campuses, soonest first, with who leads each; planned drills whose
-- day has passed and that are not logged yet; and drill duties on the calendar that are overdue.
-- Who may ask: the people who open Drills: Safety and Security staff for every campus, a principal or assistant
-- principal for their own. Not a reader whose reads the stack logs (see above).
create or replace function safety_drills_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); me uuid := current_person_id();
  dept boolean; mine uuid[]; logged boolean; can boolean; today date; pick records; camps uuid[]; many boolean;
  nxt record; n_planned int; n_late int; n_overdue int; n_soon int; late_one record; rows jsonb; s1 text; s2 text;
  plain constant text := '\s*\((demo|synthetic)\)$';
begin
  dept := _ss_can('safety.view');
  mine := _ss_my_campuses();
  logged := coalesce((select p.level from people p where p.id = me), 0) >= 5
            and not exists (select 1 from role_assignments a where a.person_id = me and a.department_id = 'safety' and assignment_active(a));
  can := _answer_staff() and cardinality(mine) > 0 and not logged;
  if op = 'describe' then
    return jsonb_build_object('title', 'When is the next drill', 'app', 'safety', 'can', can, 'private', false,
      'say', jsonb_build_array('next drill', 'drills', 'fire drill', 'lockdown drill', 'evacuation drill', 'shelter drill', 'secure drill',
                               'drill planned', 'drills to log', 'drill overdue', 'when is the drill'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'campus_key', 'label', 'Campus', 'ask', 'Which campus?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'campus_key' then (select coalesce(jsonb_agg(jsonb_build_object('value', r.key, 'label', regexp_replace(r.name, plain, '')) order by r.name), '[]')
                                from records r where r.id = any (mine))
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  today := _ss_today();
  select * into pick from records r where r.key = f ->> 'campus_key' and r.id = any (mine);
  f := jsonb_strip_nulls(jsonb_build_object('campus_key', pick.key));
  camps := case when pick.id is not null then array[pick.id] else mine end;
  many := cardinality(camps) > 1;

  select d.kind, d.planned_on, regexp_replace(r.name, plain, '') as campus, _ss_person(d.led_by) as led into nxt
    from ss_drills d join records r on r.id = d.campus
   where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on >= today
   order by d.planned_on, r.name, d.kind limit 1;
  select count(*) into n_planned from ss_drills d where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on >= today;
  select count(*) into n_late from ss_drills d where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on < today;
  select d.kind, d.planned_on, regexp_replace(r.name, plain, '') as campus into late_one
    from ss_drills d join records r on r.id = d.campus
   where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on < today order by d.planned_on limit 1;
  select count(*) filter (where i.due_on < today), count(*) filter (where i.due_on between today and today + 30)
    into n_overdue, n_soon
    from ss_calendar_items i
   where i.org_id = current_org() and i.campus = any (camps) and i.requirement like 'drill.%' and i.requirement <> 'drill.accommodations' and i.status = 'Open';

  s1 := case when nxt.planned_on is null then 'No drill is planned' || case when pick.id is not null then ' at ' || regexp_replace(pick.name, plain, '') else '' end
                                         || case when n_soon > 0 then format(', and %s due in the next 30 days', _n_words(n_soon, 'drill is', 'drills are')) else '' end || '.'
             else format('The next drill is a %s drill%s on %s%s.', lower(nxt.kind), case when many then ' at ' || nxt.campus else '' end,
                         case when nxt.planned_on = today then 'today' when nxt.planned_on = today + 1 then 'tomorrow' else to_char(nxt.planned_on, 'FMDay, FMMonth FMDD') end,
                         coalesce(', led by ' || regexp_replace(nxt.led, plain, ''), ''))
                  || case when n_planned > 1 then format(' %s planned after it.', case when n_planned = 2 then '1 more is' else (n_planned - 1) || ' more are' end) else '' end end;
  s2 := case when n_late = 0 and n_overdue = 0 then 'No drill is waiting to be logged and no drill is overdue.'
             else concat_ws(' ',
               case when n_late = 1 then format('The %s drill%s planned for %s has not been logged.', lower(late_one.kind), case when many then ' at ' || late_one.campus else '' end, to_char(late_one.planned_on, 'FMMonth FMDD'))
                    when n_late > 1 then format('%s planned drills have passed their day and are not logged; the oldest was planned for %s.', n_late, to_char(late_one.planned_on, 'FMMonth FMDD')) end,
               case when n_overdue = 1 then '1 drill on the calendar is overdue.' when n_overdue > 1 then n_overdue || ' drills on the calendar are overdue.' end) end;

  with x as (
    select 1 as k, d.planned_on as day, d.kind || ' drill, ' || regexp_replace(r.name, plain, '') as label, 'Not logged' as value,
           format('Planned for %s. Log it on Drills within 30 days of the day it was held.', to_char(d.planned_on, 'FMMon FMDD')) as detail, 'bad' as tone
      from ss_drills d join records r on r.id = d.campus
     where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on < today
    union all
    select 2, i.due_on, i.title || ', ' || regexp_replace(r.name, plain, ''), 'Overdue',
           format('Was due %s. No drill was logged for it.', to_char(i.due_on, 'FMMon FMDD')), 'bad'
      from ss_calendar_items i join records r on r.id = i.campus
     where i.org_id = current_org() and i.campus = any (camps) and i.requirement like 'drill.%' and i.requirement <> 'drill.accommodations' and i.status = 'Open' and i.due_on < today
    union all
    select 3, d.planned_on, d.kind || ' drill, ' || regexp_replace(r.name, plain, ''), to_char(d.planned_on, 'Dy, FMMon FMDD'),
           coalesce('Led by ' || regexp_replace(_ss_person(d.led_by), plain, '') || '.', 'No one is named to lead it yet.'), case when d.planned_on <= today + 7 then 'warn' else 'ok' end
      from ss_drills d join records r on r.id = d.campus
     where d.org_id = current_org() and d.campus = any (camps) and d.status = 'Planned' and d.planned_on >= today),
  n as (select x.*, row_number() over (order by k, day, label) as rn from x)
  select coalesce(jsonb_agg(jsonb_build_object('label', label, 'value', value, 'detail', detail, 'tone', tone) order by rn) filter (where rn <= 8), '[]')
    into rows from n;

  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', n_planned + n_late + n_overdue, 'rows', rows,
    'link', '#/safety/drills', 'say', concat_ws(' ', s1, s2));
end $$;
revoke all on function safety_drills_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'safety.drills', 'safety', 'safety_drills_answer(jsonb)', 'When is the next drill');

-- ================================================================ Facility Rentals
-- The Calendar and Requests screens are Facility Rentals staff screens: the reservations table opens to
-- app_staff('facility_rentals') (0217), and the screens' menu is the department's (app/menu-rules.js). An employee who
-- asked for a booking sees only their own, on their own list, so neither answer is offered to them.

-- Parses a day a person said, in the district's time zone: today, tonight, tomorrow, a weekday ("Saturday", "this
-- Saturday", "next Saturday"), this weekend, this week, next week, 2027-03-02, 3/2, or March 2. Returns the first and
-- last day, or nothing when the words are not a day.
create or replace function _rentals_said_days(p_text text, p_today date, out first_day date, out last_day date)
language plpgsql stable set search_path = public as $$
declare t text := lower(regexp_replace(trim(coalesce(p_text, '')), '\s+', ' ', 'g')); nxt boolean := false; dow int; d date; y int;
  names constant text[] := array['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
begin
  t := regexp_replace(t, '^(on|for|this coming|this) ', '');
  t := regexp_replace(t, '[?.!]+$', '');
  if t ~ '^next ' and t not in ('next week') then nxt := true; t := substr(t, 6); end if;
  if t in ('today', 'tonight', 'this evening', 'this afternoon', 'this morning') then first_day := p_today; last_day := p_today; return; end if;
  if t in ('tomorrow', 'tomorrow night') then first_day := p_today + 1; last_day := p_today + 1; return; end if;
  if t in ('weekend', 'the weekend') then
    first_day := case when extract(isodow from p_today) >= 6 then p_today else p_today + (6 - extract(isodow from p_today)::int) end;
    last_day := p_today + (7 - extract(isodow from p_today)::int); return;
  end if;
  if t = 'week' then first_day := p_today; last_day := p_today + (7 - extract(isodow from p_today)::int); return; end if;
  if t = 'next week' then first_day := p_today + (8 - extract(isodow from p_today)::int); last_day := first_day + 6; return; end if;
  dow := array_position(names, regexp_replace(t, '^(sun|mon|tue|tues|wed|thu|thur|thurs|fri|sat)$', '\1'));
  if dow is null then
    dow := (select array_position(names, n) from unnest(names) n where length(t) >= 3 and n like t || '%' limit 1);
  end if;
  if dow is not null then
    d := p_today + ((dow - 1 - extract(dow from p_today)::int + 7) % 7);
    if nxt and d = p_today then d := d + 7; end if;
    first_day := d; last_day := d; return;
  end if;
  begin
    if t ~ '^\d{4}-\d{1,2}-\d{1,2}$' then d := t::date;
    elsif t ~ '^\d{1,2}/\d{1,2}$' then d := to_date(t || '/' || extract(year from p_today)::int, 'MM/DD/YYYY');
    elsif t ~ '^\d{1,2}/\d{1,2}/\d{2,4}$' then d := to_date(t, case when t ~ '/\d{4}$' then 'MM/DD/YYYY' else 'MM/DD/YY' end);
    elsif t ~ '^[a-z]{3,9}\.? \d{1,2}(st|nd|rd|th)?$' then
      d := to_date(regexp_replace(t, '(st|nd|rd|th)$|\.', '', 'g') || ' ' || extract(year from p_today)::int, 'Month DD YYYY');
    elsif t ~ '^[a-z]{3,9}\.? \d{1,2}(st|nd|rd|th)?,? \d{4}$' then
      d := to_date(regexp_replace(t, '(st|nd|rd|th)(,? \d{4})$|\.|,', '\2', 'g'), 'Month DD YYYY');
    end if;
  exception when others then d := null;
  end;
  if d is not null then
    -- A day said without a year that has passed this year means next year's.
    if t !~ '\d{4}' and t !~ '/\d{2,4}$' and d < p_today - 30 then d := (d + interval '1 year')::date; end if;
    first_day := d; last_day := d;
  end if;
end $$;
revoke all on function _rentals_said_days(text, date) from public, anon, authenticated;

-- ---------------------------------------------------------------- What's booked
-- What it answers: the approved bookings at a venue or on a day (by default the next 7 days), soonest first, and how
-- many requests for the same days still wait for a decision.
-- Who may ask: Facility Rentals staff, who read every booking on Calendar.
create or replace function rentals_booked_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); can boolean;
  tz text; today date; v venues; vname text; said text; d1 date; d2 date; scope text; n int; n_req int; n_blk int;
  fst record; nxt record; rows jsonb; say text; bk jsonb; plain constant text := '\s*\((demo|synthetic)\)$';
begin
  can := _answer_staff() and app_staff('facility_rentals');
  if op = 'describe' then
    return jsonb_build_object('title', 'What''s booked', 'app', 'facility_rentals', 'can', can, 'private', false,
      'say', jsonb_build_array('what''s booked', 'what is booked', 'booked', 'bookings', 'rentals', 'rented', 'reservations',
                               'who is using the gym', 'is the gym free', 'facility rentals', 'on the rental calendar'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'venue', 'label', 'Venue', 'ask', 'Which venue?', 'kind', 'choice', 'optional', true),
        jsonb_build_object('key', 'day', 'label', 'Day', 'ask', 'Which day?', 'kind', 'text', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'venue' then (select coalesce(jsonb_agg(jsonb_build_object('value', vv.id::text, 'label', vv.name || ', ' || regexp_replace(r.name, plain, ''))
                                                   order by r.name, vv.name), '[]')
                           from venues vv join records r on r.id = vv.location where vv.org_id = current_org() and vv.active)
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  tz := coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago');
  today := (now() at time zone tz)::date;
  if coalesce(f ->> 'venue', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select * into v from venues x where x.org_id = current_org() and x.id = (f ->> 'venue')::uuid;
  end if;
  vname := (select v.name || ' at ' || regexp_replace(r.name, plain, '') from records r where r.id = v.location);
  said := nullif(left(trim(coalesce(f ->> 'day', '')), 40), '');
  if said is not null then
    select x.first_day, x.last_day into d1, d2 from _rentals_said_days(said, today) x;
    if d1 is null then
      return jsonb_build_object('facts', jsonb_strip_nulls(jsonb_build_object('venue', v.id::text)), 'missing', jsonb_build_array('day'), 'private', false,
        'say', format('I did not catch the day in "%s". Say a day like Saturday, tomorrow or March 2.', said));
    end if;
  else
    d1 := today; d2 := today + 6;
  end if;
  f := jsonb_strip_nulls(jsonb_build_object('venue', v.id::text, 'day', said));
  scope := case when said is null then 'in the next 7 days'
                when d1 = d2 and d1 = today then 'today'
                when d1 = d2 and d1 = today + 1 then 'tomorrow'
                when d1 = d2 then 'on ' || to_char(d1, 'FMDay, FMMonth FMDD')
                else format('from %s to %s', to_char(d1, 'FMDay, FMMonth FMDD'), to_char(d2, 'FMDay, FMMonth FMDD')) end
           || coalesce(' in the ' || vname, '');

  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'starts', lower(r.during), 'ends', upper(r.during), 'event', r.event_name, 'venue', x.name,
           'campus', regexp_replace(l.name, plain, ''), 'org', regexp_replace(o.name, plain, ''), 'attendance', r.attendance)), '[]')
    into bk
    from reservations r join venues x on x.id = r.venue join records l on l.id = x.location join rental_orgs o on o.id = r.org
   where r.org_id = current_org() and r.status = 'Approved' and (v.id is null or r.venue = v.id)
     and (lower(r.during) at time zone tz)::date between d1 and d2 and upper(r.during) > now() - interval '12 hours';
  n := jsonb_array_length(bk);
  select count(*) into n_req from reservations r
   where r.org_id = current_org() and r.status = 'Requested' and (v.id is null or r.venue = v.id) and (lower(r.during) at time zone tz)::date between d1 and d2;
  select count(*) into n_blk from rental_blackouts b
   where b.org_id = current_org() and b.during && tstzrange((d1::timestamp at time zone tz), ((d2 + 1)::timestamp at time zone tz))
     and (v.id is null or b.venue = v.id or (b.venue is null and (b.location = v.location or b.location is null)));
  select * into fst from jsonb_to_recordset(bk) as x(id text, starts timestamptz, ends timestamptz, event text, venue text, campus text, org text, attendance int) order by x.starts limit 1;

  if n = 0 then
    select r.event_name as event, x.name as venue, regexp_replace(l.name, plain, '') as campus, lower(r.during) as starts into nxt
      from reservations r join venues x on x.id = r.venue join records l on l.id = x.location
     where r.org_id = current_org() and r.status = 'Approved' and (v.id is null or r.venue = v.id) and (lower(r.during) at time zone tz)::date > d2
     order by lower(r.during) limit 1;
    say := format('Nothing is booked %s.', scope)
           || case when nxt.starts is not null
                   then format(' The next booking is %s%s on %s at %s.', nxt.event, case when v.id is null then format(' in the %s at %s', nxt.venue, nxt.campus) else '' end,
                               to_char(nxt.starts at time zone tz, 'FMDay, FMMonth FMDD'), lower(replace(to_char(nxt.starts at time zone tz, 'FMHH12:MI AM'), ':00', '')))
                   else '' end;
  else
    say := format('%s %s. %s %s%s%s at %s.',
                  case when n = 1 then 'There is 1 booking' else format('There are %s bookings', n) end, scope, case when n = 1 then 'It is' else 'The first is' end, fst.event,
                  case when v.id is null then format(' in the %s at %s', fst.venue, fst.campus) else '' end,
                  case when d1 = d2 then ''
                       when (fst.starts at time zone tz)::date = today then ', today' when (fst.starts at time zone tz)::date = today + 1 then ', tomorrow'
                       else ', ' || to_char(fst.starts at time zone tz, 'FMDay, FMMonth FMDD') end,
                  lower(replace(to_char(fst.starts at time zone tz, 'FMHH12:MI AM'), ':00', '')));
  end if;
  say := say || case when n_req = 1 then ' 1 request for those days waits for a decision.' when n_req > 1 then format(' %s requests for those days wait for a decision.', n_req) else '' end
             || case when n_blk = 1 then ' The district has 1 blackout for its own use then.' when n_blk > 1 then format(' The district has %s blackouts for its own use then.', n_blk) else '' end;

  select coalesce(jsonb_agg(jsonb_build_object('label', b.event,
           'value', to_char(b.starts at time zone tz, 'Dy, FMMon FMDD, ') || lower(replace(to_char(b.starts at time zone tz, 'FMHH12:MI AM'), ':00', ''))
                    || ' to ' || lower(replace(to_char(b.ends at time zone tz, 'FMHH12:MI AM'), ':00', '')),
           'detail', format('%s, %s. %s, %s expected.', b.venue, b.campus, b.org, b.attendance),
           'tone', '') order by b.starts) filter (where b.rn <= 8), '[]')
    into rows from (select x.*, row_number() over (order by x.starts) rn from jsonb_to_recordset(bk) as x(id text, starts timestamptz, ends timestamptz, event text, venue text, campus text, org text, attendance int)) b;
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/facility_rentals/calendar', 'say', say);
end $$;
revoke all on function rentals_booked_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'rentals.booked', 'rentals', 'rentals_booked_answer(jsonb)', 'What''s booked');

-- ---------------------------------------------------------------- Rental requests waiting on me
-- What it answers: the rental requests waiting for a decision that this person may approve, soonest event first, and
-- any reason one cannot be approved yet (the organization is not verified, its insurance ends before the event, or the
-- venue is taken or closed for district use). The rule is approve_reservation's own: rentals.reservation.approve in the
-- Facility Rentals department, and no one approves a booking they entered themselves.
-- Who may ask: Facility Rentals staff who may approve rental requests.
create or replace function rentals_requests_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); can boolean; dept text := dept_for('rentals');
  tz text; today date; n int; n_blocked int; n_own int; fst record; rows jsonb; say text; rq jsonb; plain constant text := '\s*\((demo|synthetic)\)$';
begin
  can := _answer_staff() and app_staff('facility_rentals') and check_authority(me, 'rentals.reservation.approve', dept) is null;
  if op = 'describe' then
    return jsonb_build_object('title', 'Rental requests waiting on me', 'app', 'facility_rentals', 'can', can, 'private', false,
      'say', jsonb_build_array('rental requests', 'rental request', 'requests waiting', 'rentals to approve', 'approve a rental', 'booking requests',
                               'facility requests', 'pending rentals', 'reservations waiting', 'who wants to rent'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  tz := coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago');
  today := (now() at time zone tz)::date;
  select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'starts', lower(r.during), 'event', r.event_name, 'venue', x.name,
           'campus', regexp_replace(l.name, plain, ''), 'org', regexp_replace(o.name, plain, ''), 'attendance', r.attendance, 'why',
         case when lower(r.during) < now() then 'Its day has passed.'
              when o.status <> 'Verified' then 'The organization is not verified yet.'
              when o.insurance_expires is null or o.insurance_expires < upper(r.during)::date then 'The organization''s insurance ends before the event.'
              else reservation_problem(r.venue, r.during, r.attendance, true) end)), '[]')
    into rq
    from reservations r join venues x on x.id = r.venue join records l on l.id = x.location join rental_orgs o on o.id = r.org
   where r.org_id = current_org() and r.status = 'Requested'
     and check_authority(me, 'rentals.reservation.approve', dept, null, array[r.requested_by_staff]) is null;
  select count(*), count(*) filter (where x.why is not null) into n, n_blocked from jsonb_to_recordset(rq) as x(id text, starts timestamptz, event text, venue text, campus text, org text, attendance int, why text);
  select count(*) into n_own from reservations r where r.org_id = current_org() and r.status = 'Requested' and r.requested_by_staff = me;
  select * into fst from jsonb_to_recordset(rq) as x(id text, starts timestamptz, event text, venue text, campus text, org text, attendance int, why text) where x.why is null or x.starts >= now() order by x.starts limit 1;

  say := case when n = 0 then 'No rental request is waiting on you.'
              else format('%s %s on you. %s %s for %s in the %s at %s on %s.', _n_words(n, 'rental request', 'rental requests'),
                          case when n = 1 then 'waits' else 'wait' end, case when n = 1 then 'It is' else 'The soonest is' end,
                          fst.event, fst.org, fst.venue, fst.campus,
                          case when (fst.starts at time zone tz)::date = today + 1 then 'tomorrow' else to_char(fst.starts at time zone tz, 'FMDay, FMMonth FMDD') end)
                   || case when n_blocked = 1 and n = 1 then ' It can''t be approved yet: ' || lower(left((select x.why from jsonb_to_recordset(rq) as x(id text, starts timestamptz, event text, venue text, campus text, org text, attendance int, why text) where x.why is not null), 1)) || substr((select x.why from jsonb_to_recordset(rq) as x(id text, starts timestamptz, event text, venue text, campus text, org text, attendance int, why text) where x.why is not null), 2)
                           when n_blocked = 1 then ' 1 of them can''t be approved yet.' when n_blocked > 1 then format(' %s of them can''t be approved yet.', n_blocked) else '' end end
         || case when n_own = 1 then ' 1 request you entered waits on someone else, since no one approves their own.'
                 when n_own > 1 then format(' %s requests you entered wait on someone else, since no one approves their own.', n_own) else '' end;

  select coalesce(jsonb_agg(jsonb_build_object('label', q.event || ', ' || q.org,
           'value', to_char(q.starts at time zone tz, 'Dy, FMMon FMDD, ') || lower(replace(to_char(q.starts at time zone tz, 'FMHH12:MI AM'), ':00', '')),
           'detail', format('%s, %s. %s expected.', q.venue, q.campus, q.attendance) || coalesce(' Can''t be approved yet: ' || lower(left(q.why, 1)) || substr(q.why, 2), ''),
           'tone', case when q.why is not null then 'bad' when (q.starts at time zone tz)::date <= today + 7 then 'warn' else 'ok' end) order by q.starts) filter (where q.rn <= 8), '[]')
    into rows from (select x.*, row_number() over (order by x.starts) rn from jsonb_to_recordset(rq) as x(id text, starts timestamptz, event text, venue text, campus text, org text, attendance int, why text)) q;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/facility_rentals/requests', 'say', say);
end $$;
revoke all on function rentals_requests_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'rentals.requests', 'rentals', 'rentals_requests_answer(jsonb)', 'Rental requests waiting on me');

-- ================================================================ Energy
-- The Energy screens read server functions that open to energy.view: Energy Management staff, and chiefs and the
-- superintendent (0163). Both answers carry dollars, so both are private.

-- ---------------------------------------------------------------- How a campus did on energy this month
-- What it answers: for the latest month that is fully billed, each building's utility cost against the same month last
-- year and against its budget, with electricity use beside it. Bills arrive weeks after the month, so "this month" is
-- answered with the latest month the bills fully cover, and the answer names it. The arithmetic is the Budget and
-- forecast screen's: each bill spread over the days it covers (_energy_site_months, 0166).
-- Who may ask: energy.view, as on Budget and forecast.
create or replace function energy_month_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}'); can boolean;
  site_id uuid; m date; mname text; mo jsonb; st jsonb; cost numeric; cost_ly numeric; ly numeric; cost_bud numeric; bud numeric; n_sites int; top record;
  rows jsonb; who text; vs_ly text; vs_bud text; say text; quiet text; money constant text := 'FM$999,999,990';
  plain constant text := '\s*\((demo|synthetic)\)$';
begin
  can := _answer_staff() and _energy_can('energy.view');
  if op = 'describe' then
    return jsonb_build_object('title', 'How a campus did on energy this month', 'app', 'energy', 'can', can, 'private', true,
      'say', jsonb_build_array('energy this month', 'energy use', 'utility cost', 'utility costs', 'electric bill', 'electricity cost',
                               'energy budget', 'over budget on energy', 'energy compared to last year', 'how did we do on energy', 'utilities this month'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'site', 'label', 'Campus', 'ask', 'Which campus?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'site' then (select coalesce(jsonb_agg(jsonb_build_object('value', s.id::text, 'label', regexp_replace(_energy_site_label(s.id), plain, ''))
                                                  order by _energy_site_label(s.id)), '[]') from energy_sites s where s.org_id = current_org())
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  if coalesce(f ->> 'site', '') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select s.id into site_id from energy_sites s where s.org_id = current_org() and s.id = (f ->> 'site')::uuid;
  end if;
  f := jsonb_strip_nulls(jsonb_build_object('site', site_id::text));

  -- Each building's cost by month, each bill spread over the days it covers, as on Budget and forecast.
  select coalesce(jsonb_agg(jsonb_build_object('site', x.site, 'commodity', x.commodity, 'month', x.month, 'amount', x.amount,
           'full_month', x.covered >= 0.9 * extract(day from (x.month + interval '1 month - 1 day')))), '[]')
    into mo from _energy_site_months() x where site_id is null or x.site = site_id;
  -- The latest month some building's bills fully cover.
  select max(x.month) into m from jsonb_to_recordset(mo) as x(site uuid, commodity text, month date, amount numeric, full_month boolean)
   where x.full_month and x.month <= date_trunc('month', current_date);
  if m is null then
    return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', true, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/energy/budget-and-forecast',
      'say', 'No month is fully billed yet, so there is nothing to compare.', 'quiet', 'No month is fully billed yet, so there is nothing to compare.');
  end if;
  mname := to_char(m, 'FMMonth');

  with mm as (select * from jsonb_to_recordset(mo) as x(site uuid, commodity text, month date, amount numeric, full_month boolean)),
       cur as (select site, commodity, amount from mm where month = m and full_month),
       use as (select b.site,
                      sum(b.usage * (least(b.period_end, (g + interval '1 month - 1 day')::date) - greatest(b.period_start, g::date) + 1) / (b.period_end - b.period_start + 1))
                        filter (where g::date = m) as now_kwh,
                      sum(b.usage * (least(b.period_end, (g + interval '1 month - 1 day')::date) - greatest(b.period_start, g::date) + 1) / (b.period_end - b.period_start + 1))
                        filter (where g::date = (m - interval '1 year')::date) as then_kwh
                 from _energy_site_bills() b cross join lateral generate_series(date_trunc('month', b.period_start), date_trunc('month', b.period_end), interval '1 month') g
                where b.commodity = 'electricity' and b.usage is not null and (site_id is null or b.site = site_id)
                group by b.site),
       q as (
         select s.id as site, regexp_replace(_energy_site_label(s.id), plain, '') as label,
                (select sum(c.amount) from cur c where c.site = s.id) as cost,
                -- against last year: the utilities billed in full both this month and the same month last year
                (select sum(c.amount) from cur c join mm p on p.site = c.site and p.commodity = c.commodity and p.month = (m - interval '1 year')::date and p.full_month
                  where c.site = s.id) as cost_ly,
                (select sum(p.amount) from cur c join mm p on p.site = c.site and p.commodity = c.commodity and p.month = (m - interval '1 year')::date and p.full_month
                  where c.site = s.id) as ly,
                -- against budget: the utilities billed this month that have a budget for it
                (select sum(c.amount) from cur c join energy_budgets b on b.site = c.site and b.commodity = c.commodity and b.month = m and b.org_id = current_org()
                  where c.site = s.id) as cost_bud,
                (select sum(b.amount) from cur c join energy_budgets b on b.site = c.site and b.commodity = c.commodity and b.month = m and b.org_id = current_org()
                  where c.site = s.id) as bud,
                round(u.now_kwh) as kwh, round(u.then_kwh) as kwh_ly
           from energy_sites s left join use u on u.site = s.id
          where s.org_id = current_org() and (site_id is null or s.id = site_id) and exists (select 1 from cur c where c.site = s.id))
  select coalesce(jsonb_agg(to_jsonb(q)), '[]') into st from q;

  -- Compare like with like: against last year, only the buildings billed both years; against budget, only those with one.
  select count(*), sum(x.cost), sum(x.cost_ly), sum(x.ly), sum(x.cost_bud), sum(x.bud)
    into n_sites, cost, cost_ly, ly, cost_bud, bud
    from jsonb_to_recordset(st) as x(site uuid, label text, cost numeric, cost_ly numeric, ly numeric, cost_bud numeric, bud numeric, kwh numeric, kwh_ly numeric);
  select x.label, round((x.cost_ly / x.ly - 1) * 100) as pct into top
    from jsonb_to_recordset(st) as x(site uuid, label text, cost numeric, cost_ly numeric, ly numeric, cost_bud numeric, bud numeric, kwh numeric, kwh_ly numeric)
   where x.ly > 0 order by x.cost_ly / x.ly desc, x.label limit 1;

  who := case when n_sites = 1 then (select e ->> 'label' from jsonb_array_elements(st) e limit 1) else format('the %s campuses', n_sites) end;
  vs_ly := case when ly > 0 then case when round((cost_ly / ly - 1) * 100) = 0 then format('about the same as last %s', mname)
                                      when cost_ly > ly then format('up %s%% on last %s', round((cost_ly / ly - 1) * 100), mname)
                                      else format('down %s%% from last %s', round((1 - cost_ly / ly) * 100), mname) end end;
  vs_bud := case when bud > 0 then case when round((cost_bud / bud - 1) * 100) = 0 then 'on budget'
                                        when cost_bud > bud then format('%s%% over budget', round((cost_bud / bud - 1) * 100))
                                        else format('%s%% under budget', round((1 - cost_bud / bud) * 100)) end end;
  say := format('In %s, the latest month fully billed, utilities at %s cost %s%s.', mname, who, to_char(cost, money),
                coalesce(', ' || _and_list(array_remove(array[vs_ly, vs_bud], null)), ''));
  quiet := format('In %s, the latest month fully billed, utilities at %s came in %s.', mname, who,
                  coalesce(_and_list(array_remove(array[vs_ly, vs_bud], null)), 'with nothing to compare them with'));
  if n_sites > 1 and top.label is not null and top.pct > 0 then
    say := say || format(' %s rose the most, up %s%%.', top.label, top.pct);
    quiet := quiet || format(' %s rose the most, up %s%%.', top.label, top.pct);
  end if;
  quiet := quiet || ' The amounts are on your screen.';

  select coalesce(jsonb_agg(jsonb_build_object('label', x.label, 'value', to_char(x.cost, money),
           'detail', trim(concat_ws(' ',
               case when x.ly > 0 then format('Last %s %s%s (%s%s%%).', mname, to_char(x.ly, money), case when x.cost_ly <> x.cost then ' for the same utilities' else '' end,
                                              case when x.cost_ly >= x.ly then '+' else '-' end, abs(round((x.cost_ly / x.ly - 1) * 100))) end,
               case when x.bud > 0 then format('Budget %s%s (%s).', to_char(x.bud, money), case when x.cost_bud <> x.cost then ' for the budgeted utilities' else '' end,
                                               case when round((x.cost_bud / x.bud - 1) * 100) = 0 then 'on budget'
                                                    else abs(round((x.cost_bud / x.bud - 1) * 100)) || '%' || case when x.cost_bud > x.bud then ' over' else ' under' end end) end,
               case when x.kwh > 0 then format('Electricity %s kWh%s.', to_char(x.kwh, 'FM999,999,990'),
                                               case when x.kwh_ly > 0 then format(' (%s%s%% on last year)', case when x.kwh >= x.kwh_ly then '+' else '-' end, abs(round((x.kwh / x.kwh_ly - 1) * 100))) else '' end) end)),
           'tone', case when x.bud > 0 and x.cost_bud > x.bud * (1 + _energy_num('energy_over_budget_pct', 5) / 100.0) then 'bad'
                        when (x.bud > 0 and x.cost_bud > x.bud) or (x.ly > 0 and x.cost_ly > x.ly * (1 + _energy_num('energy_drift_pct', 8) / 100.0)) then 'warn'
                        else 'ok' end)
         order by x.rn) filter (where x.rn <= 8), '[]')
    into rows from (select y.*, row_number() over (order by coalesce(y.cost_bud / nullif(y.bud, 0), y.cost_ly / nullif(y.ly, 0)) desc nulls last, y.label) rn
                      from jsonb_to_recordset(st) as y(site uuid, label text, cost numeric, cost_ly numeric, ly numeric, cost_bud numeric, bud numeric, kwh numeric, kwh_ly numeric)) x;

  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', true, 'count', n_sites, 'rows', rows,
    'link', '#/energy/budget-and-forecast', 'say', say, 'quiet', quiet);
end $$;
revoke all on function energy_month_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'energy.month', 'energy', 'energy_month_answer(jsonb)', 'How a campus did on energy this month');

-- ---------------------------------------------------------------- Which energy bills look high or wait on someone
-- What it answers: the bills the bill audit found high or wrong (open findings on a bill), the flagged bills waiting for
-- a review by someone other than the person who entered them, bills not yet sent to Business and Finance for payment
-- (due within the last 30 days or later), bill documents waiting to be entered, and bills that have not arrived.
-- Who may ask: energy.view, as on Bills.
create or replace function energy_bills_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); can boolean; may_review boolean; today date;
  n_high int; n_flag int; n_flag_mine int; n_ready int; n_late int; first_due date; n_docs int; n_missing int; highs text[]; waits text[];
  rows jsonb; say text; bl jsonb; money constant text := 'FM$999,999,990.00';
begin
  can := _answer_staff() and _energy_can('energy.view');
  if op = 'describe' then
    return jsonb_build_object('title', 'Which energy bills look high or wait on someone', 'app', 'energy', 'can', can, 'private', true,
      'say', jsonb_build_array('energy bills', 'utility bills', 'electric bills', 'high bills', 'bill looks high', 'flagged bills',
                               'bills waiting', 'bills to review', 'bills to pay', 'missing bills', 'late fee'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  today := (now() at time zone _energy_tz())::date;
  may_review := _energy_can('energy.bill.review');
  select coalesce(jsonb_agg(to_jsonb(q)), '[]') into bl from (
  select b.id as bill,
         case when b.status = 'Flagged' or e.kind is not null then 1 else 2 end as k,
         a.account_no as account, p.name as provider, to_char(b.period_start, 'FMMon FMDD') || ' to ' || to_char(b.period_end, 'FMMon FMDD') as period,
         b.amount, b.due_on as due, b.status, e.title as finding,
         case e.kind when 'bill_jump' then 'is ' || coalesce(substring(e.title from '(\d+)%') || '% ', '') || 'above its usual cost'
                     when 'bill_rate' then 'costs ' || coalesce(substring(e.title from '(\d+)%') || '% ', '') || case when e.title ~ ' up ' then 'more' else 'less' end || ' per unit'
                     when 'bill_demand' then 'has demand above last year''s highest'
                     when 'bill_late_fee' then 'carries a late fee'
                     when 'bill_duplicate' then 'may be a duplicate'
                     when 'bill_math' then 'has lines that do not add up'
                     when 'bill_meter' then 'does not match the meter data'
                     when 'bill_overlap' then 'overlaps the bill before it'
                     when 'bill_gap' then 'leaves days unbilled'
                     when 'bill_estimated' then 'has an estimated reading'
                     else case when e.kind is not null then 'has a finding' end end as phrase,
         coalesce(e.priority, 0) as sev, b.entered_by, (select x.full_name from people x where x.id = b.entered_by) as entered_name
    from utility_bills b join utility_accounts a on a.id = b.account join utility_providers p on p.id = a.provider
    left join lateral (select x.kind, x.title, x.priority from energy_exceptions x
                        where x.bill = b.id and x.status in ('Open', 'Acknowledged', 'In progress') order by x.priority desc, x.first_seen limit 1) e on true
   where b.org_id = current_org()
     and (b.status = 'Flagged' or e.kind is not null
          or (b.status in ('Received', 'Reviewed') and b.requisition is null and b.due_on >= today - 30))) q;

  select count(*) filter (where finding is not null), count(*) filter (where status = 'Flagged'),
         count(*) filter (where status = 'Flagged' and may_review and entered_by is distinct from me),
         count(*) filter (where status in ('Received', 'Reviewed') and finding is null), min(due) filter (where status in ('Received', 'Reviewed') and finding is null),
         count(*) filter (where status in ('Received', 'Reviewed') and finding is null and due < today)
    into n_high, n_flag, n_flag_mine, n_ready, first_due, n_late from jsonb_to_recordset(bl) as x(bill uuid, k int, account text, provider text, period text, amount numeric, due date, status text, finding text, phrase text, sev int, entered_by uuid, entered_name text);
  select count(*) into n_docs from utility_bill_intake i where i.org_id = current_org() and i.status = 'Needs review';
  select count(*) into n_missing from energy_exceptions x where x.org_id = current_org() and x.kind = 'missing_bill' and x.status in ('Open', 'Acknowledged', 'In progress');
  select array_agg(format('account %s %s', account, phrase) order by sev desc, account) into highs
    from (select * from jsonb_to_recordset(bl) as x(bill uuid, k int, account text, provider text, period text, amount numeric, due date, status text, finding text, phrase text, sev int, entered_by uuid, entered_name text) where x.finding is not null order by x.sev desc, x.account limit 3) h;

  waits := array_remove(array[
    case when n_flag_mine > 0 then format('%s %s your review', _n_words(n_flag_mine, 'flagged bill', 'flagged bills'), case when n_flag_mine = 1 then 'needs' else 'need' end)
         when n_flag > 0 then format('%s %s a review by someone other than the person who entered %s', _n_words(n_flag, 'flagged bill', 'flagged bills'),
                                     case when n_flag = 1 then 'needs' else 'need' end, case when n_flag = 1 then 'it' else 'them' end) end,
    case when n_ready > 0 then format('%s not been sent for payment', case when n_ready = 1 then '1 bill has' else n_ready || ' bills have' end)
                               || case when n_late = 1 and n_ready = 1 then ' and is past its due date'
                                       when n_late > 0 then format(', %s past %s due date', n_late, case when n_late = 1 then 'its' else 'their' end)
                                       else ', the first due ' || to_char(first_due, 'FMMonth FMDD') end end,
    case when n_docs > 0 then format('%s %s to be entered', _n_words(n_docs, 'bill document', 'bill documents'), case when n_docs = 1 then 'waits' else 'wait' end) end,
    case when n_missing > 0 then format('%s %s not arrived', _n_words(n_missing, 'expected bill', 'expected bills'), case when n_missing = 1 then 'has' else 'have' end) end], null);
  say := case when n_high = 0 then 'No bill looks high or wrong.'
              when n_high = 1 then format('1 bill looks high or wrong: %s.', highs[1])
              else format('%s bills look high or wrong: %s%s.', n_high, _and_list(highs), case when n_high > 3 then format(', and %s more', n_high - 3) else '' end) end
         || case when cardinality(waits) = 0 then ' Nothing else waits on anyone.'
                 else ' ' || upper(left(_and_list(waits), 1)) || substr(_and_list(waits), 2) || '.' end;

  with x as (
    select 1 as k, sev, due, 'Account ' || account || ', ' || provider as label, to_char(amount, money) as value,
           concat_ws(' ', period || '.', regexp_replace(finding, ':\s.*$', '') || '.',
                     case when status = 'Flagged' then case when may_review and entered_by is distinct from me then 'Flagged: yours to review.'
                                                            else 'Flagged: waits on a review by someone other than ' || coalesce(entered_name, 'the person who entered it') || '.' end end,
                     case when due is not null then 'Due ' || to_char(due, 'FMMon FMDD') || '.' end) as detail,
           'bad' as tone
      from jsonb_to_recordset(bl) as x(bill uuid, k int, account text, provider text, period text, amount numeric, due date, status text, finding text, phrase text, sev int, entered_by uuid, entered_name text) where x.k = 1
    union all
    select 2, 0, due, 'Account ' || account || ', ' || provider, to_char(amount, money),
           period || '. Not sent for payment yet' || coalesce(case when due < today then ', past due since ' else ', due ' end || to_char(due, 'FMMon FMDD'), '') || '.',
           case when due < today then 'bad' when due <= today + 7 then 'warn' else '' end
      from jsonb_to_recordset(bl) as x(bill uuid, k int, account text, provider text, period text, amount numeric, due date, status text, finding text, phrase text, sev int, entered_by uuid, entered_name text) where x.k = 2
    union all
    select 3, 0, i.received_at::date, coalesce(i.file_name, 'A bill document'), 'To enter', 'Received ' || to_char(i.received_at, 'FMMon FMDD') || '. Waits to be entered as a bill.', 'warn'
      from utility_bill_intake i where i.org_id = current_org() and i.status = 'Needs review'
    union all
    select 4, 0, x.first_seen::date, x.title, 'Not received', coalesce(x.description, ''), 'warn'
      from energy_exceptions x where x.org_id = current_org() and x.kind = 'missing_bill' and x.status in ('Open', 'Acknowledged', 'In progress')),
  n as (select x.*, row_number() over (order by k, sev desc, due nulls last, label) rn from x)
  select coalesce(jsonb_agg(jsonb_build_object('label', label, 'value', value, 'detail', detail, 'tone', tone) order by rn) filter (where rn <= 8), '[]')
    into rows from n;

  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true,
    'count', jsonb_array_length(bl) + n_docs + n_missing, 'rows', rows, 'link', '#/energy/bills', 'say', say,
    -- The sentence names no amount: the amounts are on the rows.
    'quiet', say);
end $$;
revoke all on function energy_bills_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'energy.bills', 'energy', 'energy_bills_answer(jsonb)', 'Which energy bills look high or wait on someone');

select _hand_functions_to_app();

-- ================================================================ gov
-- Answers a person can ask (0226) for four stacks that had none: Planning and Funding, Board and Governance, Public
-- Information and Communications. Each answer reads only. Who may ask is the read rule the stack's own screens use,
-- so an answer never tells a person anything they could not open there.
--
--   planning.objectives             Where our objectives stand             (pf_progress_overview's rule)
--   planning.reviews_due            What reviews are due                   (pf_reviews_overview's rule)
--   governance.next_meeting         What's on the next board agenda        (governance_agendas' rule, closed sessions held back)
--   governance.my_directives        Which board directives are mine        (governance_directives' rule)
--   public_information.requests_due Which records requests are due soon    (pir_request_list's and pir_department_work's rules)
--   communications.today            What went out today                    (the comm_messages read rule, 0217)

-- ================================================================ Planning and Funding
-- ---------------------------------------------------------------- Where our objectives stand
-- Every performance objective in the plans a person may read, with its standing (_pf_standing, the arithmetic the
-- Progress screen shows): behind first, then those not measured, then on track and met. Who may ask: staff who can
-- read at least one plan that has not been replaced (_pf_can_count, the rule pf_progress_overview applies: Planning
-- and Accountability, chiefs, whoever leads or owns a plan or has work in it, and every staff member once a plan is
-- approved). Only those plans are counted.
create or replace function planning_objectives_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean; n int; n_behind int; n_good int; n_unmeasured int; n_stale int; rows jsonb;
  first_behind record; say text;
begin
  can := _answer_staff() and exists (select 1 from pf_plans p where p.org_id = current_org() and _pf_can_count(p.id));
  if op = 'describe' then
    return jsonb_build_object('title', 'Where our objectives stand', 'app', 'planning_funding', 'can', can, 'private', false,
      'say', jsonb_build_array('objectives', 'our objectives', 'objectives stand', 'off track', 'behind on our goals', 'improvement plan',
                               'campus plan', 'district plan', 'performance objectives', 'on track', 'progress on our goals'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with o as (
    select ob.statement, _pf_unit_name(p.unit) unit_name, ob.due_on, ob.unit, ob.target, _pf_standing(ob) st
      from pf_objectives ob join pf_goals g on g.id = ob.goal join pf_plans p on p.id = g.plan
     where p.org_id = current_org() and _pf_can_count(p.id)),
  r as (select o.*, o.st ->> 'label' label, coalesce((o.st ->> 'stale')::boolean, false) and o.st ->> 'label' not in ('Met', 'Not measurable yet') stale,
               case o.st ->> 'label' when 'Behind' then 1 when 'Not measured' then 2 when 'Not measurable yet' then 3 when 'On track' then 4 else 5 end rank
          from o),
  x as (select r.*, row_number() over (order by rank, stale desc, due_on nulls last, unit_name, statement) k from r)
  select count(*), count(*) filter (where label = 'Behind'), count(*) filter (where label in ('On track', 'Met')),
         count(*) filter (where label in ('Not measured', 'Not measurable yet')), count(*) filter (where stale),
         coalesce(jsonb_agg(jsonb_build_object('label', statement, 'value', label,
                    'detail', concat_ws('. ', unit_name,
                                        case when st ->> 'latest' is not null then 'Latest ' || trim_scale((st ->> 'latest')::numeric)
                                             || case when unit = '%' then '%' when unit is not null then ' ' || unit else '' end
                                             || ' on ' || to_char((st ->> 'latest_on')::date, 'FMMon FMDD') end,
                                        case when target is not null then 'Target ' || trim_scale(target)
                                             || case when unit = '%' then '%' when unit is not null then ' ' || unit else '' end
                                             || coalesce(' by ' || to_char(due_on, 'FMMon FMDD, YYYY'), '') end,
                                        case when stale then 'Needs a new measurement' end),
                    'tone', case when label = 'Behind' then 'bad' when label in ('On track', 'Met') and not stale then 'ok' else 'warn' end) order by k)
                  filter (where k <= 8), '[]')
    into n, n_behind, n_good, n_unmeasured, n_stale, rows
    from x;

  select o.statement, _pf_unit_name(p.unit) unit_name into first_behind
    from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
   where p.org_id = current_org() and _pf_can_count(p.id) and _pf_standing(o) ->> 'label' = 'Behind'
   order by coalesce((_pf_standing(o) ->> 'stale')::boolean, false) desc, o.due_on nulls last, _pf_unit_name(p.unit), o.statement limit 1;

  say := case
    when n = 0 then 'The plans you can open have no performance objectives yet.'
    when n_behind = 0 and n = 1 then format('The one objective is not behind. It is %s.', case when n_good = 1 then 'on track or met' else 'not measured yet' end)
    when n_behind = 0 then format('None of the %s behind. %s on track or met%s.', _n_words(n, 'objective is', 'objectives are'),
                                  case when n_good = 1 then '1 is' else n_good || ' are' end,
                                  case when n_unmeasured > 0 then format(', and %s not measured yet', n_unmeasured) else '' end)
    else format('%s of %s behind. %s in the %s plan: %s.', n_behind, _n_words(n, 'objective is', 'objectives are'),
                case when n_behind = 1 then 'It is' else 'The first is' end,
                case when first_behind.unit_name = 'District' then 'district' else first_behind.unit_name end,
                rtrim(first_behind.statement, '.'))
         || format(' %s on track or met', case when n_good = 1 then '1 is' else n_good || ' are' end)
         || case when n_unmeasured > 0 then format(', and %s not measured yet.', n_unmeasured) else '.' end end
    || case when n_stale = 1 then ' 1 objective needs a new measurement.' when n_stale > 1 then format(' %s objectives need a new measurement.', n_stale) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/planning_funding/progress', 'say', say);
end $$;
revoke all on function planning_objectives_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'planning.objectives', 'planning', 'planning_objectives_answer(jsonb)', 'Where our objectives stand');

-- ---------------------------------------------------------------- What reviews are due
-- The review windows that are open (the district's own dates), and the objective reviews in them that are not filed:
-- the ones the person owes (they are the objective's responsible person) and the ones their campus or department owes
-- (a plan they own or lead), nearest due date first. Planning and Accountability also hears how many are unfiled
-- across the district. Who may ask: the rule pf_reviews_overview applies, staff who can read an approved plan, or
-- Planning and Accountability; only approved plans they can read are counted.
create or replace function planning_reviews_due_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); today date := _pf_today(); office boolean; can boolean;
  n_mine int; n_dept int; n_all int; n_late int; first_due date; next_win record; rows jsonb; wrows jsonb; wsay text; say text;
begin
  office := _pf_can('planning.view');
  can := _answer_staff() and (office or exists (select 1 from pf_plans p where p.org_id = current_org() and p.status = 'Approved' and _pf_can_see(p.id)));
  if op = 'describe' then
    return jsonb_build_object('title', 'What reviews are due', 'app', 'planning_funding', 'can', can, 'private', false,
      'say', jsonb_build_array('reviews due', 'plan reviews', 'objective reviews', 'formative review', 'summative review', 'review window',
                               'reviews do i owe', 'reviews to write', 'plan review due', 'reviews past due'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with due as (
    select o.statement, w.name window_name, w.due_on, _pf_unit_name(p.unit) unit_name,
           o.owner = me mine, (p.owner = me or _pf_leads(p.unit)) and o.owner is distinct from me dept,
           exists (select 1 from pf_reviews r where r.objective = o.id and r.review_window = w.id and r.status = 'Draft') drafted
      from pf_objectives o join pf_goals g on g.id = o.goal join pf_plans p on p.id = g.plan
      join pf_review_windows w on w.school_year = p.school_year and w.org_id = p.org_id and w.opens_on <= today
     where p.org_id = current_org() and p.status = 'Approved' and _pf_can_see(p.id)
       and not exists (select 1 from pf_reviews r where r.objective = o.id and r.review_window = w.id and r.status = 'Filed')),
  owed as (select d.*, row_number() over (order by d.due_on, not d.mine, d.unit_name, d.statement) k from due d where d.mine or d.dept)
  select (select count(*) from due where mine), (select count(*) from due where dept), (select count(*) from due),
         (select count(*) from owed where due_on < today), (select min(due_on) from owed),
         (select coalesce(jsonb_agg(jsonb_build_object('label', statement,
                    'value', case when due_on < today then 'Past due ' || to_char(due_on, 'FMMon FMDD') else 'Due ' || to_char(due_on, 'FMMon FMDD') end,
                    'detail', concat_ws('. ', window_name, unit_name, case when mine then 'Yours to write' else 'Your campus or department''s' end,
                                        case when drafted then 'A draft is saved' end),
                    'tone', case when due_on < today then 'bad' when due_on - today <= 7 then 'warn' else 'ok' end) order by k), '[]')
            from owed where k <= 8)
    into n_mine, n_dept, n_all, n_late, first_due, rows;

  -- The windows open today, with how far along they are. Shown after the person's own reviews, in the room left.
  select coalesce(jsonb_agg(jsonb_build_object('label', w.name, 'value', format('%s of %s filed', w.filed, w.total),
                  'detail', format('%s review, %s %s', w.kind, case when w.due_on < today then 'was due' else 'due' end, to_char(w.due_on, 'FMMonth FMDD')),
                  'tone', case when w.filed >= w.total then 'ok' when w.due_on < today then 'bad' else 'warn' end) order by w.due_on), '[]'),
         string_agg(format('The %s %s %s, with %s of %s filed', w.name, case when w.due_on < today then 'was due' else 'is open until' end,
                           to_char(w.due_on, 'FMMonth FMDD'), w.filed, _n_words(w.total, 'review', 'reviews')), '. ' order by w.due_on)
    into wrows, wsay
    from (select w.name, w.kind, w.due_on,
                 count(o.id) total,
                 count(o.id) filter (where exists (select 1 from pf_reviews r where r.objective = o.id and r.review_window = w.id and r.status = 'Filed')) filed
            from pf_review_windows w
            left join pf_plans p on p.org_id = w.org_id and p.school_year = w.school_year and p.status = 'Approved' and _pf_can_see(p.id)
            left join pf_goals g on g.plan = p.id left join pf_objectives o on o.goal = g.id
           where w.org_id = current_org() and w.opens_on <= today
             and (w.due_on >= today or exists (select 1 from pf_objectives o2 join pf_goals g2 on g2.id = o2.goal join pf_plans p2 on p2.id = g2.plan
                                                where p2.org_id = w.org_id and p2.school_year = w.school_year and p2.status = 'Approved' and _pf_can_see(p2.id)
                                                  and not exists (select 1 from pf_reviews r where r.objective = o2.id and r.review_window = w.id and r.status = 'Filed')))
           group by w.id, w.name, w.kind, w.due_on) w;
  rows := rows || coalesce((select jsonb_agg(e) from (select e from jsonb_array_elements(wrows) e limit greatest(0, 8 - jsonb_array_length(rows))) q), '[]');

  select w.name, w.opens_on, w.due_on into next_win from pf_review_windows w
   where w.org_id = current_org() and w.opens_on > today order by w.opens_on limit 1;

  say := case
    when n_mine + n_dept = 0 and jsonb_array_length(wrows) = 0 then 'No review window is open.'
    when n_mine + n_dept = 0 then format('You owe no objective reviews. %s.', wsay)
    else concat_ws(' ',
           case when n_mine > 0 then format('You owe %s.', _n_words(n_mine, 'objective review', 'objective reviews')) end,
           case when n_dept > 0 then format('Your campus or department owes %s%s.', case when n_mine > 0 then n_dept || ' more' else _n_words(n_dept, 'objective review', 'objective reviews') end, '') end,
           case when n_late > 0 then format('%s past due.', case when n_late = 1 then '1 is' else n_late || ' are' end) end,
           case when first_due >= today then format('The nearest is due %s.', to_char(first_due, 'FMDay, FMMonth FMDD'))
                else format('The oldest was due %s.', to_char(first_due, 'FMDay, FMMonth FMDD')) end) end
    || case when office and n_all > n_mine + n_dept then format(' Across the district, %s not filed yet.', _n_words(n_all, 'review is', 'reviews are')) else '' end
    || case when next_win.name is not null and jsonb_array_length(wrows) = 0
            then format(' The next, the %s, opens %s.', next_win.name, to_char(next_win.opens_on, 'FMMonth FMDD')) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_mine + n_dept, 'rows', rows,
    'link', '#/planning_funding/reviews', 'say', say);
end $$;
revoke all on function planning_reviews_due_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'planning.reviews_due', 'planning', 'planning_reviews_due_answer(jsonb)', 'What reviews are due');

-- ================================================================ Board and Governance
-- ---------------------------------------------------------------- What's on the next board agenda
-- The next board meeting that is planned or posted, and its agenda in order, with whether each item is ready. Items in
-- a closed section, and items marked for closed session, are never named: the answer says only that a closed session
-- is on the agenda and the section of chapter 551 it is held under, as the posted notice does. No amount is said or
-- shown. Who may ask: the rule governance_agendas applies (governance.view: Board Services, chiefs and the
-- superintendent).
create or replace function governance_next_meeting_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and _gov_can('governance.view');
  m board_meetings; n_open int; n_ready int; n_vote int; n_closed int; closed_under text; votes text[]; rows jsonb; say text; post_by date;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'What''s on the next board agenda', 'app', 'governance', 'can', can, 'private', false,
      'say', jsonb_build_array('board agenda', 'next board meeting', 'board meeting', 'on the agenda', 'agenda items', 'next agenda',
                               'board meets', 'trustees meet', 'school board', 'when does the board meet'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  select * into m from board_meetings
   where org_id = current_org() and status in ('Planned', 'Posted') and meeting_date >= current_date
   order by meeting_date, starts_at nulls last limit 1;
  if m.id is null then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
      'link', '#/governance/calendar', 'say', 'No board meeting is planned yet.');
  end if;
  post_by := _gov_post_by(m.meeting_date);

  with it as (
    select i.title, i.action_type, s.title section_title, coalesce(s.position, 99) sp, i.position, i.created_at,
           s.kind = 'closed' or i.action_type = 'closed' closed, _gov_readiness(i.id) r
      from agenda_items i left join agenda_sections s on s.id = i.section
     where i.org_id = current_org() and i.meeting = m.id and i.status <> 'Withdrawn'),
  o as (select it.*, row_number() over (order by sp, position, created_at, title) k from it where not closed)
  select (select count(*) from o), (select count(*) from o where (r ->> 'score')::int = 100),
         (select count(*) from o where action_type in ('approval', 'consent')), (select count(*) from it where closed),
         (select array_agg(title order by k) from o where action_type = 'approval'),
         (select coalesce(jsonb_agg(jsonb_build_object('label', title, 'value', coalesce(section_title, 'Not in a section yet'),
                    'detail', case when (r ->> 'score')::int = 100 then 'Ready'
                                   else 'Not ready: ' || lower(left((select string_agg(x, '; ') from jsonb_array_elements_text(r -> 'missing') x), 1))
                                        || substr((select string_agg(x, '; ') from jsonb_array_elements_text(r -> 'missing') x), 2) end,
                    'tone', case when (r ->> 'score')::int = 100 then 'ok' else 'warn' end) order by k), '[]')
            from o where k <= 7)
    into n_open, n_ready, n_vote, n_closed, votes, rows;
  select string_agg(distinct s.closed_under, ', ') into closed_under
    from agenda_sections s where s.meeting = m.id and s.kind = 'closed' and nullif(trim(s.closed_under), '') is not null;

  rows := jsonb_build_array(jsonb_build_object('label', m.kind || ' meeting',
            'value', to_char(m.meeting_date, 'FMDay, FMMonth FMDD') || coalesce(' at ' || to_char(m.starts_at, 'FMHH12:MI AM'), ''),
            'detail', case when m.status = 'Posted' then 'The agenda is posted.'
                           when m.kind = 'Emergency' then 'Emergency meeting.'
                           when post_by < current_date then 'The agenda is not posted, and the last day to post it has passed.'
                           else 'The agenda is not posted yet. Post it by ' || to_char(post_by, 'FMDay, FMMonth FMDD') || '.' end
                      || case when n_closed > 0 then ' It includes a closed session' || coalesce(' under Tex. Gov''t Code §' || closed_under, '') || '.' else '' end,
            'tone', case when m.status = 'Posted' then 'ok' when m.kind <> 'Emergency' and post_by - current_date <= 2 then 'bad' else 'warn' end))
          || rows;

  say := format('The next board meeting is the %s meeting on %s%s.', lower(m.kind), to_char(m.meeting_date, 'FMDay, FMMonth FMDD'),
                coalesce(' at ' || to_char(m.starts_at, 'FMHH12:MI AM'), ''))
    || case when n_open = 0 then ' No items are on its agenda yet.'
            else format(' Its agenda has %s, and %s ready.', _n_words(n_open, 'item', 'items'), case when n_ready = n_open then 'all are' when n_ready = 1 then '1 is' else n_ready || ' are' end) end
    || case when cardinality(votes) > 0 then format(' Up for a vote: %s%s.', _and_list(votes[1:3]::text[]),
                                                    case when cardinality(votes) > 3 then format(', and %s more', cardinality(votes) - 3) else '' end) else '' end
    || case when n_closed > 0 then ' It includes a closed session.' else '' end
    || case when m.status = 'Posted' then ' The agenda is posted.'
            when m.kind = 'Emergency' then ''
            when post_by < current_date then ' The agenda is not posted, and the last day to post it has passed.'
            else format(' The agenda is not posted yet; the last day to post it is %s.', to_char(post_by, 'FMDay, FMMonth FMDD')) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_open, 'rows', rows,
    'link', '#/governance/agendas?m=' || m.id, 'say', say);
end $$;
revoke all on function governance_next_meeting_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'governance.next_meeting', 'governance', 'governance_next_meeting_answer(jsonb)', 'What''s on the next board agenda');

-- ---------------------------------------------------------------- Which board directives are mine
-- The open Board directives (open or in progress) the person is responsible for, and those named for a department or
-- campus they belong to or lead (a directive's department is the name the Board Services staff typed, matched to the
-- unit's name or id). Overdue first, then by due date. Who may ask: the rule governance_directives and the
-- governance.owned to-do apply (governance.view: Board Services, chiefs and the superintendent).
create or replace function governance_my_directives_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); can boolean := _answer_staff() and _gov_can('governance.view');
  n int; n_mine int; n_late int; first_late record; next_due date; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Which board directives are mine', 'app', 'governance', 'can', can, 'private', false,
      'say', jsonb_build_array('board directives', 'my directives', 'directives', 'board asked', 'board asked for', 'owe the board',
                               'report back to the board', 'directives overdue', 'what the board wants', 'board follow up'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with units as (
    select u.id, lower(u.name) nm from org_units u
     where u.org_id = current_org()
       and (u.head_person = me or exists (select 1 from role_assignments ra where ra.person_id = me and ra.department_id = u.id
                                            and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)))),
  d as (
    select dv.description, dv.status, dv.due_on, dv.department, dv.responsible = me mine, mt.meeting_date,
           (select meeting_date from board_meetings where id = dv.report_meeting) report_date,
           dv.due_on < current_date late
      from board_directives dv join board_meetings mt on mt.id = dv.meeting
     where dv.org_id = current_org() and dv.status in ('Open', 'In progress')
       and (dv.responsible = me
            or exists (select 1 from units u where lower(trim(dv.department)) = u.nm or lower(trim(dv.department)) = u.id
                                                 or u.nm like lower(trim(dv.department)) || ' %'))),
  x as (select d.*, row_number() over (order by coalesce(late, false) desc, due_on nulls last, meeting_date, description) k from d)
  select count(*), count(*) filter (where mine), count(*) filter (where late), min(due_on) filter (where not coalesce(late, false)),
         coalesce(jsonb_agg(jsonb_build_object('label', description,
                    'value', case when late then 'Overdue since ' || to_char(due_on, 'FMMon FMDD') when due_on is not null then 'Due ' || to_char(due_on, 'FMMon FMDD') else 'No due date' end,
                    'detail', concat_ws('. ', status, case when mine then 'Yours' else 'Your department''s (' || department || ')' end,
                                        'From the ' || to_char(meeting_date, 'FMMonth FMDD') || ' meeting',
                                        case when report_date is not null then 'Report back ' || to_char(report_date, 'FMMonth FMDD') end),
                    'tone', case when late then 'bad' when due_on - current_date <= 14 then 'warn' else 'ok' end) order by k) filter (where k <= 8), '[]')
    into n, n_mine, n_late, next_due, rows
    from x;

  select dv.description, dv.due_on into first_late
    from board_directives dv
   where dv.org_id = current_org() and dv.status in ('Open', 'In progress') and dv.due_on < current_date
     and (dv.responsible = me
          or exists (select 1 from org_units u where u.org_id = current_org()
                        and (u.head_person = me or exists (select 1 from role_assignments ra where ra.person_id = me and ra.department_id = u.id
                                                             and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)))
                        and (lower(trim(dv.department)) in (lower(u.name), u.id) or lower(u.name) like lower(trim(dv.department)) || ' %')))
   order by dv.due_on, dv.description limit 1;

  say := case
    when n = 0 then 'No open board directive is yours or your department''s.'
    else format('You have %s%s.', _n_words(n, 'open board directive', 'open board directives'),
                case when n_mine = n then '' when n_mine = 0 then ', all for your department' else format(', %s for your department', n - n_mine) end)
         || case when n_late = 1 then format(' 1 was due %s and is overdue: %s.', to_char(first_late.due_on, 'FMMonth FMDD'), rtrim(first_late.description, '.'))
                 when n_late > 1 then format(' %s are overdue. The oldest was due %s: %s.', n_late, to_char(first_late.due_on, 'FMMonth FMDD'), rtrim(first_late.description, '.'))
                 else '' end
         || case when next_due is not null then format(' %s due %s.', case when n - n_late = 1 then 'It is' else 'The next is' end, to_char(next_due, 'FMDay, FMMonth FMDD')) else '' end end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/governance/directives', 'say', say);
end $$;
revoke all on function governance_my_directives_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'governance.my_directives', 'governance', 'governance_my_directives_answer(jsonb)', 'Which board directives are mine');

-- ================================================================ Public Information
-- ---------------------------------------------------------------- Which records requests are due soon
-- Two parts, each for the people its screen is for.
--   Open requests, by the district's next legal date (_pir_next_date: the dates counted from Government Code chapter
--   552 on the Legal screen; a date the rules do not count is said to be not counted). For the people pir_request_list
--   is for: the Public Information Office, chiefs and the superintendent, and the district's counsel (_pir_can_view).
--   No requestor is named.
--   Records searches the office asked of the person or their department and that are not certified (_pir_answers_for,
--   the rule pir_department_work applies). Their part says the tracking number and the date, never what was asked.
-- Who may ask: anyone in the first group, and anyone a search is waiting on.
create or replace function pir_requests_due_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; office boolean := _pir_can_view(); today date := _pir_today(); can boolean;
  soon int := coalesce((_setting('pir_due_soon_days') #>> '{}')::int, 3);
  n_open int := 0; n_passed int := 0; n_soon int := 0; n_uncounted int := 0; first_due date; req_rows jsonb := '[]';
  n_dept int := 0; n_dept_late int := 0; dept_due date; dept_rows jsonb := '[]'; say text; rows jsonb;
begin
  can := _answer_staff() and (office or exists (select 1 from pir_assignments x where x.org_id = current_org() and x.status = 'Assigned' and _pir_answers_for(x)));
  if op = 'describe' then
    return jsonb_build_object('title', 'Which records requests are due soon', 'app', 'public_information', 'can', can, 'private', false,
      'say', jsonb_build_array('records requests', 'records request', 'open records', 'public information requests', 'public information request',
                               'pia request', 'records search', 'due soon', 'ten day deadline', 'requests due'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  if office then
    with r as (
      select q.tracking_no, q.status, q.category, q.received_at, _pir_next_date(q) nxt, _pir_tenth(q) ->> 'state' tenth_state,
             (select full_name from people where id = q.coordinator) coordinator
        from pir_requests q
       where q.org_id = current_org() and q.status in ('Received', 'In progress', 'Awaiting requestor')),
    x as (select r.*, row_number() over (order by nxt nulls last, received_at, tracking_no) k,
                 case when nxt >= today then _pir_business_days_between(today, nxt) end left_days from r)
    select count(*), count(*) filter (where nxt < today), count(*) filter (where nxt >= today and left_days <= soon),
           count(*) filter (where nxt is null and tenth_state = 'not counted'), min(nxt) filter (where nxt >= today),
           coalesce(jsonb_agg(jsonb_build_object('label', tracking_no,
                      'value', case when nxt is null then 'No date counted' when nxt < today then 'Past due since ' || to_char(nxt, 'FMMon FMDD')
                                    else 'Due ' || to_char(nxt, 'FMMon FMDD') end,
                      'detail', concat_ws('. ', status, category, coalesce('Coordinator ' || coordinator, 'No coordinator named'),
                                          case when left_days is not null then _n_words(left_days, 'business day left', 'business days left') end),
                      'tone', case when nxt < today then 'bad' when left_days <= soon or nxt is null then 'warn' else 'ok' end) order by k)
                    filter (where k <= 8), '[]')
      into n_open, n_passed, n_soon, n_uncounted, first_due, req_rows
      from x;
  end if;

  with a as (
    select q.tracking_no, x.due, u.name unit_name, row_number() over (order by x.due, q.tracking_no) k
      from pir_assignments x join pir_requests q on q.id = x.request join org_units u on u.id = x.unit and u.org_id = x.org_id
     where x.org_id = current_org() and x.status = 'Assigned' and _pir_answers_for(x))
  select count(*), count(*) filter (where due < today), min(due),
         coalesce(jsonb_agg(jsonb_build_object('label', tracking_no,
                    'value', case when due < today then 'Search past due since ' || to_char(due, 'FMMon FMDD') else 'Search due ' || to_char(due, 'FMMon FMDD') end,
                    'detail', 'Asked of ' || unit_name || '. Certify where you searched and what you found.',
                    'tone', case when due < today then 'bad' when due - today <= 3 then 'warn' else 'ok' end) order by k) filter (where k <= 8), '[]')
    into n_dept, n_dept_late, dept_due, dept_rows
    from a;

  rows := dept_rows || req_rows;
  rows := coalesce((select jsonb_agg(e) from (select e from jsonb_array_elements(rows) with ordinality t(e, i) order by i limit 8) q), '[]');

  say := concat_ws(' ',
    case when n_dept > 0 then
      format('The Public Information Office is waiting on your department for %s%s.', _n_words(n_dept, 'records search', 'records searches'),
             case when n_dept_late = n_dept then case when n_dept = 1 then ', and it is past due' else ', all past due' end
                  when n_dept_late > 0 then format(', %s past due', n_dept_late)
                  else format(',%s due %s', case when n_dept = 1 then '' else ' the first' end, to_char(dept_due, 'FMDay, FMMonth FMDD')) end) end,
    case when office and n_open = 0 then 'No records request is open.'
         when office then
           format('There %s %s.', case when n_open = 1 then 'is' else 'are' end, _n_words(n_open, 'open records request', 'open records requests'))
           || case when n_passed > 0 then format(' %s past a legal due date.', case when n_passed = 1 then '1 is' else n_passed || ' are' end) else '' end
           || case when first_due is not null then format(' The next is due %s, in %s.', to_char(first_due, 'FMDay, FMMonth FMDD'),
                                                          _n_words(_pir_business_days_between(today, first_due), 'business day', 'business days')) else '' end
           || case when n_soon > 1 then format(' %s are due within %s.', n_soon, _n_words(soon, 'business day', 'business days')) else '' end
           || case when n_uncounted > 0 then format(' %s no date the district counts yet.', case when n_uncounted = 1 then '1 has' else n_uncounted || ' have' end) else '' end end);
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', case when office then n_open else n_dept end, 'rows', rows,
    'link', case when office then '#/public_information/requests' else '#/public_information/department-work' end, 'say', say);
end $$;
revoke all on function pir_requests_due_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'public_information.requests_due', 'public_information', 'pir_requests_due_answer(jsonb)', 'Which records requests are due soon');

-- ================================================================ Communications
-- ---------------------------------------------------------------- What went out today, and which alerts are active
-- The messages sent today (the district's date), with how many people each reached and any failed deliveries; the
-- emergency alerts sent today, which are the ones still in force (an alert has no end in this stack); what is
-- scheduled for later today; and how many messages wait for approval. Practice alerts reach only their sender and are
-- left out. Who may ask: the people who may read Communications' messages (the comm_messages read rule, 0217:
-- app_staff('communications')).
create or replace function communications_today_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('communications');
  tz text := coalesce(nullif(_setting('district_timezone') #>> '{}', ''), 'America/Chicago'); today date;
  n_sent int; n_alerts int; n_people int; n_failed int; n_later int; n_waiting int; alerts text[]; titles text[]; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'What went out today', 'app', 'communications', 'can', can, 'private', false,
      'say', jsonb_build_array('went out today', 'messages today', 'sent today', 'emergency alert', 'active alerts', 'alerts', 'any alerts',
                               'district messages', 'communications today', 'what did we send'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  today := (now() at time zone tz)::date;

  with m as (
    select c.id, c.kind, c.title, c.audience, c.status, c.recipients, coalesce(c.sent_at, c.send_at) at_,
           (select count(*) from comm_deliveries d where d.message = c.id and d.status = 'Failed') failed
      from comm_messages c
     where c.org_id = current_org() and not c.practice
       and ((c.status = 'Sent' and (c.sent_at at time zone tz)::date = today)
            or (c.status = 'Scheduled' and (c.send_at at time zone tz)::date = today))),
  x as (select m.*, row_number() over (order by (kind = 'alert') desc, (status = 'Sent') desc, at_ desc, title) k from m)
  select count(*) filter (where status = 'Sent'), count(*) filter (where status = 'Sent' and kind = 'alert'),
         coalesce(sum(recipients) filter (where status = 'Sent'), 0), coalesce(sum(failed) filter (where status = 'Sent'), 0),
         count(*) filter (where status = 'Scheduled'),
         array_agg(title || ' at ' || to_char(at_ at time zone tz, 'FMHH12:MI AM') order by at_) filter (where status = 'Sent' and kind = 'alert'),
         array_agg(title order by at_ desc) filter (where status = 'Sent' and kind = 'message'),
         coalesce(jsonb_agg(jsonb_build_object('label', title,
                    'value', case when status = 'Scheduled' then 'Scheduled for ' || to_char(at_ at time zone tz, 'FMHH12:MI AM')
                                  when kind = 'alert' then 'Emergency alert, ' || to_char(at_ at time zone tz, 'FMHH12:MI AM')
                                  else 'Sent ' || to_char(at_ at time zone tz, 'FMHH12:MI AM') end,
                    'detail', concat_ws('. ', case audience when 'staff_all' then 'All staff' when 'staff_department' then 'A department''s staff'
                                                            when 'staff_campus' then 'A campus''s staff' when 'guardians_campus' then 'A campus''s families'
                                                            when 'guardians_class' then 'A class''s families' when 'guardians_student' then 'One student''s family' else audience end,
                                        case when recipients is not null then _n_words(recipients, 'person', 'people') end,
                                        case when failed > 0 then _n_words(failed, 'delivery failed', 'deliveries failed') end),
                    'tone', case when kind = 'alert' then 'bad' when failed > 0 then 'warn' when status = 'Scheduled' then '' else 'ok' end) order by k)
                  filter (where k <= 8), '[]')
    into n_sent, n_alerts, n_people, n_failed, n_later, alerts, titles, rows
    from x;
  n_waiting := (select count(*) from comm_messages where org_id = current_org() and status = 'Awaiting approval');

  say := case when n_alerts = 0 then 'No emergency alert has gone out today.'
              when n_alerts = 1 then format('1 emergency alert went out today: %s.', alerts[1])
              else format('%s emergency alerts went out today: %s.', n_alerts, _and_list(alerts)) end
    || case when n_sent - n_alerts = 0 then ' No other message went out today.'
            when n_sent - n_alerts = 1 then format(' 1 message went out: %s.', titles[1])
            else format(' %s messages went out%s.', n_sent - n_alerts,
                        case when n_sent - n_alerts <= 3 then ': ' || _and_list(titles) else ', the latest ' || titles[1] end) end
    || case when n_sent > 0 then format(' %s %s', case when n_sent = 1 then 'It reached' else 'Together they reached' end, _n_words(n_people, 'person', 'people'))
                                 || case when n_failed > 0 then format(', and %s.', _n_words(n_failed, 'delivery failed', 'deliveries failed')) else '.' end else '' end
    || case when n_later = 1 then ' 1 more is scheduled for later today.' when n_later > 1 then format(' %s more are scheduled for later today.', n_later) else '' end
    || case when n_waiting = 1 then ' 1 message waits for approval.' when n_waiting > 1 then format(' %s messages wait for approval.', n_waiting) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_sent, 'rows', rows,
    'link', '#/communications/messages', 'say', say);
end $$;
revoke all on function communications_today_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'communications.today', 'communications', 'communications_today_answer(jsonb)', 'What went out today');

select _hand_functions_to_app();

-- ================================================================ people
-- Answers for the people stacks: Campus (module employee, app campus), Human Resources (module people, app hr),
-- Teaching and Learning (module learning) and Student Records (module student). Each answer reads only, and each is
-- offered only to the people who can already open the records on that stack's own screen (0226, 0228).
-- Learning and Student Records answers carry counts only: no student's name, id or detail is ever returned.

-- A name as a person says it: the demo district's "(demo)" and "(synthetic)" marks are dropped, as the screens drop them.
create or replace function _people_ans_name(p text) returns text language sql immutable set search_path = public as $$
  select regexp_replace(coalesce(p, ''), '\s*\((demo|synthetic)\)\s*$', '')
$$;

-- ================================================================ Campus (module employee, app campus)

-- ---------------------------------------------------------------- Who is out today
-- Answers: which staff are out today, and whether each has a sub. No leave type, reason or medical detail is said.
-- Who may ask:
--   * a campus leader: the people who see "Out today" on My day and the Absences screen, that is, campus_overview's
--     rule (the campus.absence.view permission, for the campuses in campus_scope). They hear their campus staff.
-- A department head's own team is left out until a website screen shows it: an answer never tells a person more
-- than a screen does. Staff names are said: the campus leader's screen shows them.
create or replace function employee_out_today_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); d date := (now() at time zone _tz())::date;
  sc uuid[] := '{}'; lead boolean := false; head boolean := false; can boolean; rows jsonb; n int; n_need int; n_req int;
  names text[]; place text; say text; link text;
begin
  if _answer_staff() then
    sc := campus_scope(me);
    lead := has_capability(me, 'campus.absence.view') and cardinality(sc) > 0;
    head := false;   -- see above: no screen shows a director their team's absences yet
  end if;
  can := lead or head;
  if op = 'describe' then
    return jsonb_build_object('title', 'Who is out today', 'app', 'campus', 'can', can, 'private', false,
      'say', jsonb_build_array('who is out', 'who''s out today', 'out today', 'absent today', 'staff out', 'who is absent',
                               'who called in', 'teachers out', 'staff absences', 'who is missing today', 'do we have coverage'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with out_ as (
    select a.id, _people_ans_name(pe.full_name) as name, pe.title, a.portion, a.status, a.needs_sub,
           j.status as job, _people_ans_name((select full_name from people where id = j.assigned_sub)) as sub
      from absences a join people pe on pe.id = a.person
      left join lateral (select x.status, x.assigned_sub from sub_jobs x
                          where x.absence = a.id and x.org_id = current_org() and x.status <> 'Cancelled'
                          order by x.posted_at desc limit 1) j on true
     where a.org_id = current_org() and a.status in ('Requested', 'Approved') and d between a.starts and a.ends
       and ((lead and campus_of(a.person) = any (sc))
            or (head and a.person <> me and hr_reports_to(a.person, me)))),
  ranked as (
    select o.*, row_number() over (order by (o.needs_sub and coalesce(o.job, '') <> 'Filled') desc, o.name) as k from out_ o)
  select count(*), count(*) filter (where needs_sub and coalesce(job, '') <> 'Filled'), count(*) filter (where status = 'Requested'),
         coalesce(jsonb_agg(jsonb_build_object('label', name,
           'value', case when not needs_sub then 'No sub needed'
                         when job = 'Filled' then 'Sub: ' || coalesce(nullif(sub, ''), 'booked')
                         when job = 'Open' then 'Sub job open'
                         when job = 'Unfilled' then 'No sub found yet'
                         else 'No sub job posted' end,
           'detail', concat_ws('. ', nullif(title, ''), case when portion <> 'Full day' then portion end,
                               case when status = 'Requested' then 'Not yet approved' end),
           'tone', case when not needs_sub or job = 'Filled' then 'ok' when job = 'Open' then 'warn' else 'bad' end) order by k)
           filter (where k <= 8), '[]'),
         array_agg(name order by k) filter (where k <= 3)
    into n, n_need, n_req, rows, names
    from ranked;

  place := case when lead then
                  case when cardinality(sc) <= 3 then ' at ' || _and_list(array(select _place(c) from unnest(sc) c order by 1))
                       else ' at your campuses' end
                else '' end
           || case when head and lead then ' or on your team' when head then ' on your team' else '' end;
  say := case when n = 0 then format('No one%s is out today.', place)
              when n = 1 then format('1 person%s is out today: %s.', place, names[1])
              when n <= 3 then format('%s people%s are out today: %s.', n, place, _and_list(names))
              else format('%s people%s are out today: %s and %s more.', n, place, array_to_string(names, ', '), n - 3) end
         || case when n_need = 1 then ' 1 still needs a sub.'
                 when n_need > 1 then format(' %s still need a sub.', n_need)
                 when n > 0 and exists (select 1 from jsonb_array_elements(rows) r where r ->> 'value' <> 'No sub needed') then ' Every one who needs a sub has one.'
                 else '' end
         || case when n_req = 1 and n = 1 then ' It is not yet approved.'
                 when n_req = 1 then ' 1 of these absences is not yet approved.'
                 when n_req > 1 then format(' %s of these absences are not yet approved.', n_req) else '' end;
  link := case when lead then '#/campus/absences' else '#/campus/my-day' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n,
    'link', link, 'private', false);
end $$;
revoke all on function employee_out_today_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'employee.out_today', 'employee', 'employee_out_today_answer(jsonb)', 'Who is out today');

-- ---------------------------------------------------------------- Which sub jobs are open
-- Answers: open substitute jobs, the soonest first. No pay is said.
-- Who may ask:
--   * the people who open the Subs fill board (campus_fill_board): the campus.sub.fill permission, for the campuses in
--     campus_scope, or hr.sub.manage (Human Resources), for every campus. They hear open and unfilled jobs from today
--     through the next two weeks, the board's own window, and only jobs _sub_job_visible lets them see.
--   * a substitute in the pool: the jobs offered to them on Sub jobs (my_sub_home): open, in the next 45 days, past
--     any favorites-only head start, and ones they may take (_sub_why_not is empty).
create or replace function employee_sub_jobs_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); d date := (now() at time zone _tz())::date;
  board boolean := false; sub boolean := false; can boolean; rows jsonb; n int; n_unf int; first_ jsonb; say text;
begin
  if _answer_staff() or (me is not null and exists (select 1 from sub_profiles where person = me and org_id = current_org())) then
    board := has_capability(me, 'campus.sub.fill') or has_capability(me, 'hr.sub.manage');
    sub := exists (select 1 from sub_profiles where person = me and org_id = current_org());
  end if;
  can := board or sub;
  if op = 'describe' then
    return jsonb_build_object('title', 'Which sub jobs are open', 'app', 'campus', 'can', can, 'private', false,
      'say', jsonb_build_array('sub jobs', 'open sub jobs', 'substitute jobs', 'jobs for subs', 'any sub jobs', 'unfilled sub jobs',
                               'need a sub', 'substitute openings', 'jobs i can take', 'can i sub'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  if board then
    with jobs as (
      select j.*, _sub_when(j) as at_text, row_number() over (order by j.starts, j.start_time, j.job_no) as k
        from sub_jobs j
       where j.org_id = current_org() and j.status in ('Open', 'Unfilled') and j.ends >= d and j.starts <= d + 14
         and (has_capability(me, 'hr.sub.manage') or j.campus = any (campus_scope(me))))
    select count(*), count(*) filter (where status = 'Unfilled'),
           coalesce(jsonb_agg(jsonb_build_object('label', title || ', ' || _place(campus),
             'value', case when status = 'Unfilled' then 'No one has taken it' else 'Open' end,
             'detail', concat_ws('. ', at_text || case when portion <> 'Full day' then ', ' || lower(portion) else '' end,
                                 'Job ' || job_no,
                                 case when reason = 'Vacancy' then 'A vacancy' else 'Covers ' || _people_ans_name((select full_name from people where id = absent_person)) end),
             'tone', case when status = 'Unfilled' or starts <= d + 1 then 'bad' else 'warn' end) order by k) filter (where k <= 8), '[]'),
           (array_agg(jsonb_build_object('title', title, 'campus', _place(campus), 'starts', starts) order by k))[1]
      into n, n_unf, rows, first_
      from jobs;
    say := case when n = 0 then 'No sub jobs are open from today through the next two weeks.'
                else format('%s %s open from today through the next two weeks. The soonest is %s at %s on %s.',
                            n, case when n = 1 then 'sub job is' else 'sub jobs are' end,
                            first_ ->> 'title', first_ ->> 'campus', to_char((first_ ->> 'starts')::date, 'FMDay, FMMonth FMDD'))
                     || case when n_unf = 1 then ' 1 has gone out to every sub and no one has taken it.'
                             when n_unf > 1 then format(' %s have gone out to every sub and no one has taken them.', n_unf) else '' end end;
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n,
      'link', '#/campus/subs', 'private', false);
  end if;

  -- A substitute: the jobs my_sub_home offers them
  with jobs as (
    select j.*, _sub_when(j) as at_text, row_number() over (order by j.starts, j.start_time, j.job_no) as k
      from sub_jobs j
     where j.org_id = current_org() and j.status = 'Open' and j.ends >= d and j.starts <= d + 45
       and not (j.stage = 'Favorites' and j.favorites_until > now()
                and not exists (select 1 from sub_favorites f where f.sub = me and (f.owner_person = j.absent_person or f.campus = j.campus)))
       and _sub_why_not(j, me) is null)
  select count(*),
         coalesce(jsonb_agg(jsonb_build_object('label', title || ', ' || _place(campus), 'value', 'Open for you',
           'detail', at_text || case when portion <> 'Full day' then ', ' || lower(portion) else '' end || '. Job ' || job_no,
           'tone', 'ok') order by k) filter (where k <= 8), '[]'),
         (array_agg(jsonb_build_object('title', title, 'campus', _place(campus), 'starts', starts) order by k))[1]
    into n, rows, first_
    from jobs;
  say := case when n = 0 then 'No sub jobs are open for you right now.'
              else format('%s %s open for you. The soonest is %s at %s on %s. The first sub to accept gets it.',
                          n, case when n = 1 then 'sub job is' else 'sub jobs are' end,
                          first_ ->> 'title', first_ ->> 'campus', to_char((first_ ->> 'starts')::date, 'FMDay, FMMonth FMDD')) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n,
    'link', '#/campus/sub-jobs', 'private', false);
end $$;
revoke all on function employee_sub_jobs_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'employee.sub_jobs', 'employee', 'employee_sub_jobs_answer(jsonb)', 'Which sub jobs are open');

-- ================================================================ Human Resources (module people, app hr)

-- ---------------------------------------------------------------- Which credentials expire soon
-- Answers: staff credentials (certificates, licenses, trainings) that expire in the next 60 days, the soonest first,
-- and how many have already expired.
-- Who may ask: Human Resources staff, the CHRO and the Superintendent (hr_staff()), the people who open the HR
-- Credentials screen. A supervisor may read their own team's credentials in the table, but the HR screens give a
-- supervisor only My HR, so a supervisor is not offered this answer.
create or replace function people_credentials_expiring_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and hr_staff(); d date := current_date;
  rows jsonb; n int; n_crit int; n_past int; first_ jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Which credentials expire soon', 'app', 'hr', 'can', can, 'private', false,
      'say', jsonb_build_array('credentials expiring', 'expiring credentials', 'certifications expiring', 'certificates expiring',
                               'licenses expiring', 'who needs to renew', 'expiring soon', 'credential renewals', 'expired credentials',
                               'certification renewals'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with soon as (
    select _people_ans_name(p.full_name) as name, t.name as credential, c.expires, c.expires - d as days_left,
           row_number() over (order by c.expires, p.full_name, t.name) as k
      from employee_credentials c join people p on p.id = c.person
      join credential_types t on t.org_id = c.org_id and t.id = c.credential_type
     where c.org_id = current_org() and p.active and c.expires between d and d + 60)
  select count(*), count(*) filter (where days_left <= 30),
         coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', 'Expires ' || to_char(expires, 'FMMon FMDD'),
           'detail', credential || '. ' || case when days_left = 0 then 'Today' when days_left = 1 then '1 day left' else days_left || ' days left' end || '.',
           'tone', case when days_left <= 30 then 'bad' else 'warn' end) order by k) filter (where k <= 8), '[]'),
         (array_agg(jsonb_build_object('name', name, 'credential', credential, 'expires', expires) order by k))[1]
    into n, n_crit, rows, first_
    from soon;
  select count(*) into n_past
    from employee_credentials c join people p on p.id = c.person
   where c.org_id = current_org() and p.active and c.expires < d;
  say := case when n = 0 then 'No staff credential expires in the next 60 days.'
              else format('%s in the next 60 days. The first is %s''s %s, on %s.',
                          case when n = 1 then '1 staff credential expires' else n || ' staff credentials expire' end,
                          first_ ->> 'name', first_ ->> 'credential', to_char((first_ ->> 'expires')::date, 'FMMonth FMDD'))
                   || case when n_crit = 1 and n > 1 then ' 1 expires within 30 days.' when n_crit > 1 then format(' %s expire within 30 days.', n_crit) else '' end end
         || case when n_past = 1 then ' 1 has already expired.' when n_past > 1 then format(' %s have already expired.', n_past) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n,
    'link', '#/hr/credentials', 'private', false);
end $$;
revoke all on function people_credentials_expiring_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'people.credentials_expiring', 'people', 'people_credentials_expiring_answer(jsonb)', 'Which credentials expire soon');

-- ================================================================ Teaching and Learning (module learning)
-- Counts only. A class section is named by its class name ("Math, Grade 3 (period 1)"); a teacher by their name, as
-- the Campus screen shows a principal. No student is ever named, numbered or described.

-- ---------------------------------------------------------------- Which grading alerts are mine
-- Answers: work waiting past the district's grading window (overdue) or close to it (due soon).
-- Who may ask:
--   * a teacher: the classes they teach today (_teaches, the rule of my_grading_alerts and the Grading alerts screen).
--     They hear counts per class section.
--   * a campus leader: the learning.campus.view permission for the campuses in campus_scope (the rule of
--     campus_grading_timeliness and the Campus screen). They hear counts per teacher.
-- A person who teaches hears their own classes first.
create or replace function learning_grading_alerts_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); mine uuid[] := '{}'; sc uuid[] := '{}';
  teach boolean := false; lead boolean := false; can boolean; rows jsonb; n_over int; n_soon int; n_who int; n_items int;
  top text; win int := _grading_window(); say text; cls uuid[];
begin
  if _answer_staff() then
    mine := array(select c.id from classes c where c.org_id = current_org() and c.status = 'active' and _teaches(c.id, me));
    teach := cardinality(mine) > 0;
    if has_capability(me, 'learning.campus.view') then sc := campus_scope(me); end if;
    lead := cardinality(sc) > 0;
  end if;
  can := teach or lead;
  if op = 'describe' then
    return jsonb_build_object('title', 'Which grading alerts are mine', 'app', 'learning', 'can', can, 'private', false,
      'say', jsonb_build_array('grading alerts', 'what do i need to grade', 'ungraded work', 'grading overdue', 'behind on grading',
                               'work to grade', 'grades due', 'late grading', 'papers to grade', 'grading backlog'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  if teach then
    -- Per class section: how many assignments are overdue or due soon, and how many pieces of work wait
    with a as (
      select b.class, b.assignment, count(*) as waiting, max(b.days_waiting) as oldest, bool_or(b.overdue) as overdue
        from _grading_backlog(mine) b group by b.class, b.assignment),
    s as (
      select a.class, count(*) filter (where overdue) as over_n, count(*) filter (where not overdue and oldest >= win - 2) as soon_n,
             (sum(waiting) filter (where overdue or oldest >= win - 2))::bigint as work, max(oldest) as oldest
        from a group by a.class having count(*) filter (where overdue or oldest >= win - 2) > 0),
    r as (select s.*, _people_ans_name(c.name) as name, row_number() over (order by s.over_n desc, s.oldest desc, c.name) as k
            from s join classes c on c.id = s.class)
    select coalesce(sum(over_n), 0), coalesce(sum(soon_n), 0), count(*),
           coalesce(jsonb_agg(jsonb_build_object('label', name,
             'value', concat_ws(', ', case when over_n > 0 then over_n || ' overdue' end, case when soon_n > 0 then soon_n || ' due soon' end),
             'detail', format('%s waiting for a grade, the oldest %s days.', _n_words(work::bigint, 'piece of work', 'pieces of work'), oldest),
             'tone', case when over_n > 0 then 'bad' else 'warn' end) order by k) filter (where k <= 8), '[]'),
           (array_agg(name order by k))[1]
      into n_over, n_soon, n_who, rows, top
      from r;
    say := case when n_over + n_soon = 0 then format('Nothing of yours is waiting past the %s-day grading window. Thank you.', win)
                else concat_ws(' ',
                       case when n_over > 0 then format('%s past the %s-day grading window in %s.',
                                                        case when n_over = 1 then '1 assignment is' else n_over || ' assignments are' end, win,
                                                        case when n_who = 1 then top else _n_words(n_who, 'class', 'classes') || ', the most in ' || top end) end,
                       case when n_soon > 0 then format('%s due soon.', case when n_soon = 1 then '1 more is' else n_soon || ' more are' end) end) end;
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_over + n_soon,
      'link', '#/learning/grading-alerts', 'private', false);
  end if;

  -- A campus leader: per teacher at their campuses, what is past the window
  cls := array(select id from classes where org_id = current_org() and status = 'active' and campus = any (sc));
  with b as (select * from _grading_backlog(cls) where overdue),
  t as (
    select p.id, _people_ans_name(p.full_name) as teacher, count(distinct b.assignment) as items, count(*) as work, max(b.days_waiting) as oldest
      from b join class_staff s on s.class = b.class and s.role = 'teacher' join people p on p.id = s.person
     group by p.id, p.full_name),
  r as (select t.*, row_number() over (order by t.items desc, t.oldest desc, t.teacher) as k from t)
  select coalesce(sum(items), 0), count(*),
         coalesce(jsonb_agg(jsonb_build_object('label', teacher, 'value', _n_words(items, 'assignment overdue', 'assignments overdue'),
           'detail', format('%s waiting for a grade, the oldest %s days.', _n_words(work::bigint, 'piece of work', 'pieces of work'), oldest),
           'tone', 'bad') order by k) filter (where k <= 8), '[]'),
         (array_agg(teacher order by k))[1]
    into n_over, n_who, rows, top
    from r;
  select count(distinct s.person) into n_items
    from classes c join class_staff s on s.class = c.id and s.role = 'teacher' where c.id = any (cls);
  say := case when n_who = 0
              then format('No teacher at %s has grading past the %s-day window.',
                          case when cardinality(sc) <= 3 then _and_list(array(select _place(c) from unnest(sc) c order by 1)) else 'your campuses' end, win)
              when n_who = 1
              then format('%s has %s past the %s-day grading window. The other teachers at %s are within it.',
                          top, _n_words(n_over, 'assignment', 'assignments'), win,
                          case when cardinality(sc) <= 3 then _and_list(array(select _place(c) from unnest(sc) c order by 1)) else 'your campuses' end)
              else format('%s of %s at %s have grading past the %s-day window, %s in all. The most is with %s.',
                          n_who, _n_words(n_items, 'teacher', 'teachers'),
                          case when cardinality(sc) <= 3 then _and_list(array(select _place(c) from unnest(sc) c order by 1)) else 'your campuses' end,
                          win, _n_words(n_over, 'assignment', 'assignments'), top) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_who,
    'link', '#/learning/campus', 'private', false);
end $$;
revoke all on function learning_grading_alerts_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'learning.grading_alerts', 'learning', 'learning_grading_alerts_answer(jsonb)', 'Which grading alerts are mine');

-- ---------------------------------------------------------------- Which progress notices are due
-- Answers, in counts per class section: progress notices due (students below the passing line with no notice yet, and
-- drafted notices not yet sent) and overdue (sent, with no parent signature after the district's return window).
-- TEC 28.022(a)(3). No student is named.
-- Who may ask:
--   * a teacher: the classes they teach today (_teaches, the rule of my_progress_notices and the Progress notices screen).
--   * a campus leader or the campus office: learning.campus.view or learning.schedule.manage, for the campuses in
--     campus_scope (the rule of notice_tracker and the Notice tracker screen). They also hear the 12-week notices.
create or replace function learning_progress_notices_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); mine uuid[] := '{}'; sc uuid[] := '{}'; cls uuid[];
  teach boolean := false; lead boolean := false; can boolean; rd int := _notice_return_days();
  rows jsonb; n_need int; n_draft int; n_over int; n_cls int; tw_draft int := 0; tw_over int := 0; say text; place text;
begin
  if _answer_staff() then
    mine := array(select c.id from classes c where c.org_id = current_org() and c.status = 'active' and _teaches(c.id, me));
    teach := cardinality(mine) > 0;
    if has_capability(me, 'learning.campus.view') or has_capability(me, 'learning.schedule.manage') then sc := campus_scope(me); end if;
    lead := cardinality(sc) > 0;
  end if;
  can := teach or lead;
  if op = 'describe' then
    return jsonb_build_object('title', 'Which progress notices are due', 'app', 'learning', 'can', can, 'private', false,
      'say', jsonb_build_array('progress notices', 'progress reports', 'three week notices', 'notices due', 'failing notices',
                               'unsigned notices', 'notices overdue', 'parent signatures', 'twelve week notices', 'progress notices due'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  cls := case when teach then mine
              else array(select id from classes where org_id = current_org() and status = 'active' and campus = any (sc)) end;
  with need as (select class, count(*) as n from _notices_needed(cls) group by class),
  sent as (
    select x.class, count(*) filter (where x.status = 'draft') as drafts,
           count(*) filter (where x.status = 'sent' and x.sent_at < now() - make_interval(days => rd)) as overdue
      from progress_notices x
     where x.org_id = current_org() and x.kind = 'unsatisfactory' and x.class = any (cls) and x.created_at > now() - interval '120 days'
     group by x.class),
  s as (
    select c.id, _people_ans_name(c.name) as name, coalesce(need.n, 0) as need_n, coalesce(sent.drafts, 0) as draft_n, coalesce(sent.overdue, 0) as over_n,
           (select _people_ans_name(string_agg(p.full_name, ', ' order by p.full_name)) from class_staff st join people p on p.id = st.person
             where st.class = c.id and st.role = 'teacher') as teacher
      from classes c left join need on need.class = c.id left join sent on sent.class = c.id
     where c.id = any (cls) and (coalesce(need.n, 0) + coalesce(sent.drafts, 0) + coalesce(sent.overdue, 0)) > 0),
  r as (select s.*, row_number() over (order by s.over_n desc, s.need_n + s.draft_n desc, s.name) as k from s)
  select coalesce(sum(need_n), 0), coalesce(sum(draft_n), 0), coalesce(sum(over_n), 0), count(*) filter (where need_n + draft_n > 0),
         coalesce(jsonb_agg(jsonb_build_object('label', name,
           'value', concat_ws(', ', case when need_n + draft_n > 0 then (need_n + draft_n) || ' due' end, case when over_n > 0 then over_n || ' overdue' end),
           'detail', concat_ws('. ', case when not teach then teacher end,
                               case when need_n > 0 then _n_words(need_n, 'student needs a notice', 'students need a notice') end,
                               case when draft_n > 0 then _n_words(draft_n, 'draft is not sent', 'drafts are not sent') end,
                               case when over_n > 0 then _n_words(over_n, 'signature is overdue', 'signatures are overdue') end) || '.',
           'tone', case when over_n > 0 then 'bad' else 'warn' end) order by k) filter (where k <= 8), '[]')
    into n_need, n_draft, n_over, n_cls, rows
    from r;

  if not teach then
    select count(*) filter (where x.status = 'draft'), count(*) filter (where x.status = 'sent' and x.sent_at < now() - make_interval(days => rd))
      into tw_draft, tw_over
      from progress_notices x
     where x.org_id = current_org() and x.kind = 'twelve_week' and x.campus = any (sc) and x.created_at > now() - interval '120 days';
    if tw_draft + tw_over > 0 and jsonb_array_length(rows) < 8 then
      rows := rows || jsonb_build_array(jsonb_build_object('label', '12-week notices',
        'value', concat_ws(', ', case when tw_draft > 0 then tw_draft || ' due' end, case when tw_over > 0 then tw_over || ' overdue' end),
        'detail', concat_ws('. ', case when tw_draft > 0 then _n_words(tw_draft, 'draft is not sent', 'drafts are not sent') end,
                            case when tw_over > 0 then _n_words(tw_over, 'signature is overdue', 'signatures are overdue') end) || '.',
        'tone', case when tw_over > 0 then 'bad' else 'warn' end));
    end if;
  end if;

  place := case when teach then 'in your classes'
                when cardinality(sc) <= 3 then 'at ' || _and_list(array(select _place(c) from unnest(sc) c order by 1))
                else 'at your campuses' end;
  say := case when n_need + n_draft + n_over + tw_draft + tw_over = 0
              then format('No progress notices are due or overdue %s.', place)
              else concat_ws(' ',
                     case when n_need + n_draft > 0
                          then format('%s due %s%s: %s.',
                                      case when n_need + n_draft = 1 then '1 progress notice is' else (n_need + n_draft) || ' progress notices are' end, place,
                                      case when n_cls > 1 then ', in ' || _n_words(n_cls, 'class', 'classes') else '' end,
                                      _and_list(array_remove(array[
                                        case when n_need > 0 then _n_words(n_need, 'student needs a notice drafted', 'students need a notice drafted') end,
                                        case when n_draft > 0 then _n_words(n_draft, 'draft is waiting to be sent', 'drafts are waiting to be sent') end], null))) end,
                     case when n_over > 0
                          then format('%s past the %s-day window for a parent''s signature.',
                                      case when n_over = 1 then '1 sent notice is' else n_over || ' sent notices are' end, rd) end,
                     case when tw_draft + tw_over > 0
                          then format('12-week notices: %s.', _and_list(array_remove(array[
                                 case when tw_draft > 0 then tw_draft || ' to send' end, case when tw_over > 0 then tw_over || ' overdue' end], null))) end) end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows,
    'count', n_need + n_draft + n_over + tw_draft + tw_over,
    'link', case when teach then '#/learning/progress-notices' else '#/learning/notice-tracker' end, 'private', false);
end $$;
revoke all on function learning_progress_notices_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'learning.progress_notices', 'learning', 'learning_progress_notices_answer(jsonb)', 'Which progress notices are due');

-- ================================================================ Student Records (module student, app student_records)

-- ---------------------------------------------------------------- What is attendance today at my campus
-- Answers, in counts per campus: students present and absent today, the rate, tardies, and class rolls not yet taken.
-- On a day that is not a school day it answers for the latest school day in the last two weeks, and says so.
-- No student is named.
-- Who may ask (the rule of attendance_overview and the Attendance screen):
--   * the campus office and campus leaders: the sis.attendance.manage permission, for the campuses in
--     student_campus_scope. They hear each campus.
--   * a teacher: the classes they teach (_sis_teaches). They hear whether roll is taken in each class and how many
--     students are marked absent or tardy, as their My classes card shows. Nothing campus-wide.
create or replace function student_attendance_today_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id(); today date := (now() at time zone _tz())::date; d date;
  sc uuid[] := '{}'; mine uuid[] := '{}'; lead boolean := false; teach boolean := false; can boolean;
  rows jsonb; n_enr int; n_abs int; n_tardy int; n_due int; n_rec int; n_camp int; n_taken int; n_cls int; n_marked int;
  rate text; place text; lead_in text; say text;
begin
  if _answer_staff() then
    if has_capability(me, 'sis.attendance.manage') then sc := student_campus_scope(me); end if;
    lead := cardinality(sc) > 0;
    if has_capability(me, 'sis.attendance.take') or has_capability(me, 'sis.attendance.manage') then
      mine := array(select c.id from classes c where c.org_id = current_org() and c.status = 'active' and _sis_teaches(c.id));
    end if;
    teach := cardinality(mine) > 0;
  end if;
  can := lead or teach;
  if op = 'describe' then
    return jsonb_build_object('title', 'What is attendance today at my campus', 'app', 'student_records', 'can', can, 'private', false,
      'say', jsonb_build_array('attendance today', 'attendance rate', 'how many students are absent', 'students absent today',
                               'who is here today', 'attendance at my campus', 'daily attendance', 'how is attendance',
                               'absences today', 'rolls not taken', 'did i take roll'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  if lead then
    -- Today, or the latest school day in the last two weeks at one of these campuses
    d := case when exists (select 1 from unnest(sc) c where is_school_day(today, c)) then today
              else (select max(g::date) from generate_series(today - 14, today - 1, interval '1 day') g
                     where exists (select 1 from unnest(sc) c where is_school_day(g::date, c))) end;
    if d is null then
      return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb,
        'link', '#/student_records/attendance', 'say', 'There has been no school day in the last two weeks, so there is no attendance to report.');
    end if;
    with daily as (
      select s.campus, _att_kind(_daily_code(s.id, d)) as kind
        from students s where s.org_id = current_org() and s.status = 'enrolled' and s.campus = any (sc)),
    camp as (
      select u.location as id, _people_ans_name(u.name) as name,
             (select count(*) from daily x where x.campus = u.location) as enrolled,
             (select count(*) from daily x where x.campus = u.location and x.kind like 'absent%') as absent,
             (select count(*) from daily x where x.campus = u.location and x.kind like 'tardy%') as tardy,
             (select count(*) from classes c where c.campus = u.location and c.status = 'active' and is_school_day(d, c.campus)
                 and exists (select 1 from class_enrollments e where e.class = c.id and e.starts_on <= d and (e.ends_on is null or e.ends_on >= d))
                 and not exists (select 1 from attendance_rolls r where r.class = c.id and r.day = d)) as rolls_due,
             (select count(*) from attendance a join students s on s.id = a.student where a.day = d and s.campus = u.location)
               + (select count(*) from attendance_rolls r join classes c on c.id = r.class where r.day = d and c.campus = u.location) as recorded
        from org_units u
       where u.org_id = current_org() and u.kind = 'campus' and u.location = any (sc) and is_school_day(d, u.location)),
    r as (select camp.*, row_number() over (order by camp.name) as k from camp)
    select coalesce(sum(enrolled), 0), coalesce(sum(absent), 0), coalesce(sum(tardy), 0), coalesce(sum(rolls_due), 0), coalesce(sum(recorded), 0), count(*),
           coalesce(jsonb_agg(jsonb_build_object('label', name,
             'value', case when enrolled = 0 then 'No students enrolled'
                           when recorded = 0 then 'Not taken yet'
                           else trim_scale(round(100.0 * (enrolled - absent) / enrolled, 1))::text || '% present' end,
             'detail', format('%s present, %s absent, %s tardy.', enrolled - absent, absent, tardy)
                       || case when rolls_due = 1 then ' 1 class roll is not taken.' when rolls_due > 1 then format(' %s class rolls are not taken.', rolls_due) else '' end,
             'tone', case when recorded = 0 or rolls_due > 0 then 'warn' when enrolled > 0 and absent::numeric / enrolled > 0.1 then 'bad' else 'ok' end)
             order by k) filter (where k <= 8), '[]')
      into n_enr, n_abs, n_tardy, n_due, n_rec, n_camp, rows
      from r;
    place := case when n_camp = 1 then (rows -> 0 ->> 'label')
                  when cardinality(sc) <= 3 then _and_list(array(select r ->> 'label' from jsonb_array_elements(rows) r))
                  else 'your ' || n_camp || ' campuses' end;
    lead_in := case when d = today then format('Attendance today at %s', place)
                    else format('Today is not a school day. On %s, attendance at %s', to_char(d, 'FMDay, FMMonth FMDD'), place) end;
    rate := case when n_enr > 0 then trim_scale(round(100.0 * (n_enr - n_abs) / n_enr, 1))::text || '%' end;
    say := case when n_enr = 0 then format('%s: no students are enrolled.', lead_in)
                when n_rec = 0 then format('%s: no attendance has been taken yet for %s.', lead_in, _n_words(n_enr, 'enrolled student', 'enrolled students'))
                else format('%s %s %s. %s of %s students present, %s absent.', lead_in, case when d = today then 'is' else 'was' end, rate,
                            n_enr - n_abs, n_enr, n_abs)
                     || case when n_tardy = 1 then ' 1 tardy.' when n_tardy > 1 then format(' %s tardy.', n_tardy) else '' end end
           || case when n_due = 1 then format(' 1 class roll %s not taken.', case when d = today then 'is' else 'was' end) when n_due > 1 then format(' %s class rolls %s not taken.', n_due, case when d = today then 'are' else 'were' end) else '' end;
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_enr,
      'link', '#/student_records/attendance', 'private', false);
  end if;

  -- A teacher: their own classes' rolls today
  with c as (
    select c.id, _people_ans_name(c.name) as name, c.period,
           (select count(*) from class_enrollments e where e.class = c.id and e.starts_on <= today and (e.ends_on is null or e.ends_on >= today)) as students,
           exists (select 1 from attendance_rolls r where r.class = c.id and r.day = today) as taken,
           (select count(*) from attendance a where a.class = c.id and a.day = today) as marked,
           is_school_day(today, c.campus) as school_day
      from classes c where c.id = any (mine)),
  r as (select c.*, row_number() over (order by c.period nulls last, c.name) as k from c where school_day)
  select count(*), count(*) filter (where taken), coalesce(sum(marked), 0),
         coalesce(jsonb_agg(jsonb_build_object('label', name, 'value', case when taken then 'Roll taken' else 'Roll not taken' end,
           'detail', format('%s. %s marked absent or tardy.', _n_words(students, 'student', 'students'), marked),
           'tone', case when taken then 'ok' else 'warn' end) order by k) filter (where k <= 8), '[]')
    into n_cls, n_taken, n_marked, rows
    from r;
  say := case when n_cls = 0 then 'Today is not a school day for your classes.'
              when n_taken = n_cls then format('You have taken roll in %s today. %s marked absent or tardy.',
                                              case when n_cls = 1 then 'your class' else 'all ' || n_cls || ' of your classes' end,
                                              _n_words(n_marked, 'student is', 'students are'))
              else format('You have taken roll in %s of %s today.', n_taken, _n_words(n_cls, 'class', 'classes'))
                   || case when n_taken > 0 then format(' %s marked absent or tardy so far.', _n_words(n_marked, 'student is', 'students are')) else '' end end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'say', say, 'rows', rows, 'count', n_cls,
    'link', '#/student_records/attendance', 'private', false);
end $$;
revoke all on function student_attendance_today_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'student.attendance_today', 'student', 'student_attendance_today_answer(jsonb)', 'What is attendance today at my campus');

select _hand_functions_to_app();

-- ================================================================ more
-- Answers for Elevate, Projects and Construction, Technology and Transportation (group "more").
-- Each answer reads only, follows 0226's contract (describe / choices / answer) and is offered only to the people the
-- stack's own screens already show the records to. Nothing here writes, logs or notifies.

-- ================================================================ Elevate
-- Appraisal records are personnel records. These answers carry names, steps and dates only: never a rating, a score
-- or a level, for anyone, the person themself included.

-- ---------------------------------------------------------------- Elevate: the observations and conferences I owe
-- What it answers: for a person who appraises someone in an appraisal not yet closed, the steps of those appraisals
-- that are theirs and are overdue or due in the next 14 days (the dates the Texas rules set, counted by _elv_deadlines,
-- 0191), the visits they recorded and have not yet shared (due within the district's feedback target), and the
-- conferences they have scheduled in the next 14 days. By teacher name and date. No ratings.
-- Who may ask: staff who play the appraiser part (elevate_roles(), 0202): the same people the Overview's appraiser
-- queue and the Calendar show these steps to, each for the people they appraise.
create or replace function elevate_owed_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id();
  can boolean := _answer_staff() and coalesce(elevate_roles() ? 'appraiser', false);
  today date; target int; items jsonb; n int; late int; rows jsonb; first_late record; first_next record; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Observations and conferences I owe', 'app', 'elevate', 'can', can, 'private', false,
      'say', jsonb_build_array('observations i owe', 'conferences i owe', 'what do i owe', 'walkthroughs due', 'observations due', 'post-conference',
                               'appraisals due', 'my appraisal deadlines', 'who do i need to observe', 'overdue observations', 't-tess deadlines'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  today := _elv_today();
  target := coalesce((_setting('elevate_feedback_target_days') #>> '{}')::int, 5);

  -- the steps of the appraisals I lead, from the rules' dates; visits I recorded and have not shared, due by the
  -- district's feedback target; and conferences I scheduled in the next 14 days
  with st as (
    select p.full_name as teacher, s ->> 'what' as what, (s ->> 'due')::date as due, s ->> 'status' = 'Overdue' as overdue, false as sched
      from elv_evaluations e join people p on p.id = e.employee, jsonb_array_elements(_elv_open_steps(e.id, 'appraiser')) s
     where e.appraiser = me and e.status <> 'Closed' and e.org_id = current_org()
       and (s ->> 'status' = 'Overdue' or (s ->> 'due')::date <= today + 14)
    union all
    select p.full_name, 'Share your notes from the ' || lower(o.kind) || ' of ' || to_char((o.started_at at time zone 'America/Chicago')::date, 'FMMonth FMDD'),
           (o.started_at at time zone 'America/Chicago')::date + target, (o.started_at at time zone 'America/Chicago')::date + target < today, false
      from elv_observations o join people p on p.id = o.employee
     where o.observer = me and o.status = 'Draft' and o.org_id = current_org()
       and (o.started_at at time zone 'America/Chicago')::date + target <= today + 14
    union all
    select p.full_name, case when c.kind ilike '%conference%' then c.kind else c.kind || ' conference' end,
           (c.scheduled_at at time zone 'America/Chicago')::date, false, true
      from elv_conferences c join elv_evaluations e on e.id = c.evaluation join people p on p.id = e.employee
     where e.appraiser = me and e.status <> 'Closed' and c.held_at is null and e.org_id = current_org()
       and c.scheduled_at between now() and now() + interval '14 days')
  select coalesce(jsonb_agg(jsonb_build_object('teacher', teacher, 'due', due, 'overdue', overdue, 'sched', sched,
           -- the rules' wording carries a date as 2026-11-30: say it as a person does
           'what', case when what ~ '\d{4}-\d{2}-\d{2}'
                        then replace(what, substring(what from '\d{4}-\d{2}-\d{2}'), to_char(substring(what from '\d{4}-\d{2}-\d{2}')::date, 'FMMonth FMDD'))
                        else what end)), '[]')
    into items from st;

  select count(*), count(*) filter (where (i ->> 'overdue')::boolean) into n, late from jsonb_array_elements(items) i;
  select i ->> 'teacher' as teacher, i ->> 'what' as what, (i ->> 'due')::date as due into first_late
    from jsonb_array_elements(items) i where (i ->> 'overdue')::boolean order by (i ->> 'due')::date nulls last, i ->> 'teacher' limit 1;
  select i ->> 'teacher' as teacher, i ->> 'what' as what, (i ->> 'due')::date as due, (i ->> 'sched')::boolean as sched into first_next
    from jsonb_array_elements(items) i where not (i ->> 'overdue')::boolean order by (i ->> 'due')::date nulls last, i ->> 'teacher' limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('label', teacher, 'value', coalesce(to_char(due, 'FMMon FMDD'), 'No date'),
           'detail', what || '.' || case when overdue then ' Overdue.' when sched then ' Scheduled.' else ' Due.' end,
           'tone', case when overdue then 'bad' when due <= today + 3 then 'warn' else '' end) order by k), '[]')
    into rows
    from (select i ->> 'teacher' as teacher, i ->> 'what' as what, (i ->> 'due')::date as due, (i ->> 'overdue')::boolean as overdue, (i ->> 'sched')::boolean as sched,
                 row_number() over (order by not (i ->> 'overdue')::boolean, (i ->> 'due')::date nulls last, i ->> 'teacher') k
            from jsonb_array_elements(items) i) x where k <= 8;

  say := case when n = 0 then 'Nothing is overdue, and you have no observation, write-up or conference due in the next 14 days.'
              when late = 0 then format('You have %s due in the next 14 days, and none is overdue.', _n_words(n, 'item', 'items'))
              when late = n then format('You have %s.', _n_words(n, 'overdue item', 'overdue items'))
              else format('You have %s due in the next 14 days, and %s of them %s overdue.', _n_words(n, 'item', 'items'), late, case when late = 1 then 'is' else 'are' end) end
         || case when first_late.teacher is not null
                 then format(' The most overdue: %s for %s, due %s.', lower(left(first_late.what, 1)) || substr(first_late.what, 2), first_late.teacher, to_char(first_late.due, 'FMMonth FMDD')) else '' end
         || case when first_next.teacher is not null
                 then format(' Next: %s for %s, %s %s.', lower(left(first_next.what, 1)) || substr(first_next.what, 2), first_next.teacher,
                             case when first_next.sched then 'scheduled for' else 'due' end,
                             case when first_next.due = today then 'today' else to_char(first_next.due, 'FMMonth FMDD') end) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n, 'rows', rows,
    'link', '#/elevate/calendar', 'say', say);
end $$;
revoke all on function elevate_owed_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'elevate.owed', 'elevate', 'elevate_owed_answer(jsonb)', 'Observations and conferences I owe');

-- ---------------------------------------------------------------- Elevate: where my appraisal stands
-- What it answers: the asking person's own appraisal in the open cycle: its stage, the next step the rules set with
-- its date and who has it (the person, their appraiser, or both), and what waits on the person (a summative to
-- acknowledge, visits to answer, goals still in draft). Only their own appraisal, never anyone else's, and no rating.
-- Who may ask: staff who play the employee part (elevate_roles(), 0202): people with an appraisal, a shared visit or a
-- growth plan of their own, as My appraisal shows them.
create or replace function elevate_my_appraisal_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; me uuid := current_person_id();
  can boolean := _answer_staff() and coalesce(elevate_roles() ? 'employee', false);
  ev uuid; e record; nxt jsonb; who text; to_ack int; to_answer int; goals int; open_steps int; overdue int; rows jsonb := '[]'; say text; stage text; what text; due date;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where my appraisal stands', 'app', 'elevate', 'can', can, 'private', false,
      'say', jsonb_build_array('my appraisal', 'my evaluation', 'where is my appraisal', 'my t-tess', 'my end of year conference', 'my summative',
                               'what is next in my appraisal', 'who is my appraiser', 'my goals', 'my observation'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  ev := _elv_open_evaluation(me);
  select count(*) into to_answer from elv_observations o
   where o.employee = me and o.status = 'Shared' and o.shared_at > now() - interval '30 days' and not exists (select 1 from elv_responses r where r.observation = o.id);
  if ev is null then
    return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', 0, 'rows', '[]'::jsonb, 'link', '#/elevate/my-appraisal',
      'say', 'You have no appraisal open in this cycle.'
             || case when to_answer = 1 then ' 1 visit shared with you waits for your answer.' when to_answer > 1 then format(' %s visits shared with you wait for your answer.', to_answer) else '' end);
  end if;
  select x.status, x.employee, ap.full_name as appraiser, f.short as framework, c.name as cycle
    into e from elv_evaluations x join people ap on ap.id = x.appraiser join elv_frameworks f on f.id = x.framework join elv_cycles c on c.id = x.cycle
   where x.id = ev and x.employee = me;
  select count(*) into to_ack from elv_evaluations x where x.employee = me and x.status = 'Summative shared';
  select count(*) into goals from elv_goals g where g.evaluation = ev and g.status = 'Draft';
  -- the rules' steps still to do, both sides; a window to answer is the person's to use, not a step that waits
  with s as (select i from jsonb_array_elements(_elv_deadlines(ev) -> 'items') i
              where i ->> 'status' in ('Overdue', 'Due soon', 'Open') and not coalesce((i ->> 'window')::boolean, false))
  select count(*), count(*) filter (where i ->> 'status' = 'Overdue'),
         (select i from s order by (i ->> 'status' <> 'Overdue'), (i ->> 'due')::date nulls last limit 1)
    into open_steps, overdue, nxt from s;
  stage := case e.status when 'Assigned' then 'assigned and not started yet' when 'In progress' then 'in progress'
                         when 'Summative shared' then 'at the summative, which has been shared with you'
                         when 'Acknowledged' then 'acknowledged, and waiting to be closed' else lower(e.status) end;
  if nxt is not null then
    what := nxt ->> 'what';
    if what ~ '\d{4}-\d{2}-\d{2}' then
      what := replace(what, substring(what from '\d{4}-\d{2}-\d{2}'), to_char(substring(what from '\d{4}-\d{2}-\d{2}')::date, 'FMMonth FMDD'));
    end if;
    due := (nxt ->> 'due')::date;
    who := case nxt ->> 'who' when 'Appraiser' then e.appraiser when 'Employee' then 'you'
                               when 'Office or appraiser' then 'Educator Effectiveness or ' || e.appraiser
                               else 'you and ' || e.appraiser end;
  end if;
  say := format('Your %s appraisal for %s, with %s, is %s.', e.framework, e.cycle, e.appraiser, stage)
         || case when nxt is null then ' No step the rules set is open right now.'
                 else format(' Next: %s, %s %s. It is with %s.', lower(left(what, 1)) || substr(what, 2),
                             case when nxt ->> 'status' = 'Overdue' then 'which was due' else 'due' end,
                             coalesce(to_char(due, 'FMMonth FMDD, YYYY'), 'with no date yet'), who) end
         || case when to_ack > 0 then ' Your summative waits for you to acknowledge it. Acknowledging is not agreeing.' else '' end
         || case when to_answer = 1 then ' 1 visit shared with you waits for your answer.' when to_answer > 1 then format(' %s visits shared with you wait for your answer.', to_answer) else '' end
         || case when goals = 1 then ' 1 goal is still a draft.' when goals > 1 then format(' %s goals are still drafts.', goals) else '' end;
  rows := jsonb_build_array(
    jsonb_build_object('label', 'Stage', 'value', e.status, 'detail', format('%s, %s. Appraiser: %s.', e.framework, e.cycle, e.appraiser), 'tone', ''))
    || case when nxt is not null then jsonb_build_array(jsonb_build_object('label', 'Next step', 'value', coalesce(to_char(due, 'FMMon FMDD'), 'No date'),
              'detail', what || '. With ' || who || '.', 'tone', case nxt ->> 'status' when 'Overdue' then 'bad' when 'Due soon' then 'warn' else '' end)) else '[]'::jsonb end
    || case when open_steps > 1 then jsonb_build_array(jsonb_build_object('label', 'Steps still open', 'value', open_steps::text,
              'detail', case when overdue > 0 then _n_words(overdue, 'is past its date.', 'are past their date.') else 'None is past its date.' end, 'tone', case when overdue > 0 then 'warn' else '' end)) else '[]'::jsonb end
    || case when to_ack > 0 then jsonb_build_array(jsonb_build_object('label', 'Summative to acknowledge', 'value', to_ack::text, 'detail', 'Acknowledging is not agreeing.', 'tone', 'warn')) else '[]'::jsonb end
    || case when to_answer > 0 then jsonb_build_array(jsonb_build_object('label', 'Visits to answer', 'value', to_answer::text, 'detail', 'Shared with you in the last 30 days.', 'tone', 'warn')) else '[]'::jsonb end
    || case when goals > 0 then jsonb_build_array(jsonb_build_object('label', 'Goals in draft', 'value', goals::text, 'detail', 'Agree them with your appraiser.', 'tone', '')) else '[]'::jsonb end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', open_steps, 'rows', rows,
    'link', '#/elevate/my-appraisal', 'say', say);
end $$;
revoke all on function elevate_my_appraisal_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'elevate.my_appraisal', 'elevate', 'elevate_my_appraisal_answer(jsonb)', 'Where my appraisal stands');

-- ================================================================ Projects and Construction
-- Both answers are for the people who read capital projects, change orders and RFIs (0217): Construction and Business
-- and Finance staff, and chiefs over them (app_staff('projects', 'business_office')), as Time to pay contractors (0228).

-- A sum of money said aloud: "$36.1 million", "$420,000".
create or replace function _capital_money_words(p numeric) returns text language sql immutable set search_path = public as $$
  select case when p is null then null
              when abs(p) >= 1000000 then '$' || trim_scale(round(p / 1000000, 1))::text || ' million'
              else to_char(p, 'FM$999,999,990') end
$$;
revoke all on function _capital_money_words(numeric) from public, anon, authenticated;

-- ---------------------------------------------------------------- Projects: where a project stands
-- What it answers: for one project, its budget against what is spent and committed, its phase and substantial
-- completion date, and the change orders and RFIs still open. With no project named, every project not complete.
-- Who may ask: Construction and Business and Finance staff (the read rule of capital_projects, project_budget,
-- project_actuals, change_orders and rfis, 0217). Private: it carries amounts; "quiet" says the same without them.
create or replace function capital_project_status_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and app_staff('projects', 'business_office');
  p record; tail text; b numeric; k numeric; s numeric; n_co int; co_amt numeric; n_rfi int; n_rfi_late int; rows jsonb; say text; quiet text;
  n int; tb numeric; ts numeric; soon record; late_n int; cos int; rfi int; today date := current_date;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Where a project stands', 'app', 'projects', 'can', can, 'private', true,
      'say', jsonb_build_array('project status', 'where does the project stand', 'construction project', 'how is the project', 'project budget',
                               'budget spent', 'substantial completion', 'on schedule', 'bond project', 'renovation', 'how much is spent on'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'project', 'label', 'Project', 'ask', 'Which project?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'project' then (select coalesce(jsonb_agg(jsonb_build_object('value', c.id, 'label', c.name) order by c.name), '[]')
                             from capital_projects c where c.org_id = current_org() and c.phase <> 'Complete')
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  select c.*, l.name as place into p from capital_projects c left join records l on l.id = c.location
   where c.org_id = current_org() and (c.id = f ->> 'project' or (f ->> 'project' is not null and lower(c.name) = lower(trim(f ->> 'project'))));

  if p.id is not null then
    select coalesce(sum(amount), 0) into b from project_budget where project = p.id;
    select coalesce(sum(amount), 0) into k from project_commitments where project = p.id;
    select coalesce(sum(amount), 0) into s from project_actuals where project = p.id;
    select count(*), coalesce(sum(amount), 0) into n_co, co_amt from change_orders where project = p.id and status in ('Pending approval', 'Needs board approval');
    select count(*), count(*) filter (where due_on < today) into n_rfi, n_rfi_late from rfis where project = p.id and status = 'Open';
    say := format('%s is in %s. It has spent %s of its %s budget, %s%%, and %s is committed.', p.name, lower(p.phase),
                  _capital_money_words(s), _capital_money_words(b), case when b > 0 then round(100 * s / b)::text else '0' end, _capital_money_words(k));
    quiet := format('%s is in %s. It has spent %s%% of its budget and committed %s%%.', p.name, lower(p.phase),
                    case when b > 0 then round(100 * s / b)::text else '0' end, case when b > 0 then round(100 * k / b)::text else '0' end);
    tail := case when p.substantial_completion is null then ' It has no substantial completion date.'
                 when p.substantial_completion < today and p.phase not in ('Closeout', 'Complete')
                   then format(' Substantial completion was due %s and has passed.', to_char(p.substantial_completion, 'FMMonth FMDD, YYYY'))
                 when p.substantial_completion < today then format(' Substantial completion was %s.', to_char(p.substantial_completion, 'FMMonth FMDD, YYYY'))
                 else format(' Substantial completion is set for %s.', to_char(p.substantial_completion, 'FMMonth FMDD, YYYY')) end;
    say := say || tail
           || case when n_co = 0 then ' No change order is waiting.'
                   else format(' %s %s waiting, %s in all.', _n_words(n_co, 'change order', 'change orders'), case when n_co = 1 then 'is' else 'are' end, _capital_money_words(co_amt)) end;
    quiet := quiet || tail
           || case when n_co = 0 then ' No change order is waiting.'
                   else format(' %s %s waiting.', _n_words(n_co, 'change order', 'change orders'), case when n_co = 1 then 'is' else 'are' end) end;
    tail := case when n_rfi = 0 then ' No RFI is open.'
                 else format(' %s %s open%s.', _n_words(n_rfi, 'RFI', 'RFIs'), case when n_rfi = 1 then 'is' else 'are' end,
                             case when n_rfi_late > 0 then format(', %s past the due date', n_rfi_late) else '' end) end;
    say := say || tail;
    quiet := quiet || tail;
    rows := jsonb_build_array(
      jsonb_build_object('label', 'Budget', 'value', money_text(b), 'detail', coalesce(regexp_replace(p.place, ' \(demo\)$', '') || '. ', '') || p.phase || '.', 'tone', ''),
      jsonb_build_object('label', 'Spent', 'value', money_text(s), 'detail', case when b > 0 then round(100 * s / b) || '% of budget.' else '' end, 'tone', case when s > b then 'bad' else '' end),
      jsonb_build_object('label', 'Committed', 'value', money_text(k), 'detail', 'Uncommitted: ' || money_text(b - k) || '.', 'tone', case when k > b then 'bad' else '' end),
      jsonb_build_object('label', 'Substantial completion', 'value', coalesce(to_char(p.substantial_completion, 'FMMon FMDD, YYYY'), 'Not set'), 'detail', 'Phase: ' || p.phase || '.',
                         'tone', case when p.substantial_completion < today and p.phase not in ('Closeout', 'Complete') then 'bad' else '' end),
      jsonb_build_object('label', 'Change orders waiting', 'value', n_co::text, 'detail', case when n_co > 0 then money_text(co_amt) || ' in all.' else '' end, 'tone', case when n_co > 0 then 'warn' else 'ok' end),
      jsonb_build_object('label', 'Open RFIs', 'value', n_rfi::text, 'detail', case when n_rfi_late > 0 then n_rfi_late || ' past the due date.' else '' end, 'tone', case when n_rfi_late > 0 then 'bad' when n_rfi > 0 then 'warn' else 'ok' end));
    return jsonb_build_object('facts', jsonb_build_object('project', p.id), 'missing', '[]'::jsonb, 'private', true, 'count', 1, 'rows', rows,
      'link', '#/projects/projects', 'say', say, 'quiet', quiet);
  end if;

  -- No project named (or one not found): every project that is not complete.
  with pr as (select c.name as pname, c.phase as pphase, c.substantial_completion as sc,
                     (select coalesce(sum(x.amount), 0) from project_budget x where x.project = c.id) as pb,
                     (select coalesce(sum(x.amount), 0) from project_actuals x where x.project = c.id) as ps,
                     (select count(*) from change_orders x where x.project = c.id and x.status in ('Pending approval', 'Needs board approval')) as pco,
                     (select count(*) from rfis x where x.project = c.id and x.status = 'Open') as prfi
                from capital_projects c where c.org_id = current_org() and c.phase <> 'Complete')
  select count(*), coalesce(sum(pb), 0), coalesce(sum(ps), 0), coalesce(sum(pco), 0), coalesce(sum(prfi), 0),
         count(*) filter (where sc < today and pphase not in ('Closeout', 'Complete')),
         coalesce(jsonb_agg(jsonb_build_object('label', pname,
           'value', case when pb > 0 then round(100 * ps / pb) || '% spent' else 'No budget' end,
           'detail', format('%s. Substantial completion %s. ', pphase, coalesce(to_char(sc, 'FMMon FMDD, YYYY'), 'not set'))
                     || case when pco + prfi = 0 then 'No change order or RFI open.'
                             else format('%s waiting, %s open.', _n_words(pco, 'change order', 'change orders'), _n_words(prfi, 'RFI', 'RFIs')) end,
           'tone', case when sc < today and pphase not in ('Closeout', 'Complete') then 'bad' when pco + prfi > 0 then 'warn' else '' end)
           order by sc nulls last, pname), '[]')
    into n, tb, ts, cos, rfi, late_n, rows from pr;
  select c.name, c.substantial_completion into soon from capital_projects c
   where c.org_id = current_org() and c.phase <> 'Complete' and c.substantial_completion >= today order by c.substantial_completion, c.name limit 1;
  rows := (select coalesce(jsonb_agg(r), '[]') from (select r from jsonb_array_elements(rows) with ordinality q(r, i) where i <= 8) z);
  if n = 0 then
    say := 'No capital project is open.';
    quiet := say;
  else
    quiet := format('%s open. ', case when n = 1 then '1 capital project is' else n || ' capital projects are' end);
    say := quiet || format('Together they have spent %s of %s budgeted, %s%%.', _capital_money_words(ts), _capital_money_words(tb), case when tb > 0 then round(100 * ts / tb)::text else '0' end);
    quiet := quiet || format('Together they have spent %s%% of their budgets.', case when tb > 0 then round(100 * ts / tb)::text else '0' end);
    say := say || case when soon.name is not null then format(' The next substantial completion is %s, %s.', soon.name, to_char(soon.substantial_completion, 'FMMonth FMDD, YYYY')) else '' end
               || case when late_n = 1 then ' 1 project is past its substantial completion date.' when late_n > 1 then format(' %s projects are past their substantial completion date.', late_n) else '' end
               || format(' %s waiting and %s open.', _n_words(cos, 'change order is', 'change orders are'), _n_words(rfi, 'RFI is', 'RFIs are'));
    quiet := quiet || case when soon.name is not null then format(' The next substantial completion is %s, %s.', soon.name, to_char(soon.substantial_completion, 'FMMonth FMDD, YYYY')) else '' end
               || case when late_n = 1 then ' 1 project is past its substantial completion date.' when late_n > 1 then format(' %s projects are past their substantial completion date.', late_n) else '' end
               || format(' %s waiting and %s open.', _n_words(cos, 'change order is', 'change orders are'), _n_words(rfi, 'RFI is', 'RFIs are'));
  end if;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', n, 'rows', rows,
    'link', '#/projects/projects', 'say', say, 'quiet', quiet);
end $$;
revoke all on function capital_project_status_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'capital.project_status', 'capital', 'capital_project_status_answer(jsonb)', 'Where a project stands');

-- ---------------------------------------------------------------- Projects: change orders and RFIs waiting on us
-- What it answers: change orders waiting for the district's approval (pending, or needing the Board), and RFIs still
-- open with the ball in the district's court, oldest due first. It also counts open RFIs with someone else.
-- Who may ask: Construction and Business and Finance staff (0217's read rule for change_orders and rfis).
-- Private: change orders carry amounts; "quiet" says the same without them.
create or replace function capital_open_items_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and app_staff('projects', 'business_office');
  today date := current_date; n_co int; n_board int; co_amt numeric; co_names text[]; n_rfi int; n_rfi_late int; rfi_names text[]; n_other int;
  rows jsonb; say text; quiet text; part text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Change orders and RFIs waiting on us', 'app', 'projects', 'can', can, 'private', true,
      'say', jsonb_build_array('change orders', 'change order', 'rfis', 'rfi', 'waiting on us', 'waiting on the district', 'pending change orders',
                               'open rfis', 'ball in our court', 'requests for information', 'what needs a decision on the project'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;

  with co as (select x.title, x.amount, x.status, x.number, x.submitted_at, c.name as project, row_number() over (order by x.submitted_at, x.id) as k
                from change_orders x join capital_projects c on c.id = x.project
               where x.org_id = current_org() and x.status in ('Pending approval', 'Needs board approval'))
  select count(*), count(*) filter (where status = 'Needs board approval'), coalesce(sum(amount), 0),
         array_agg(format('%s on %s', title, project) order by k) filter (where k <= 3)
    into n_co, n_board, co_amt, co_names from co;
  with rf as (select x.subject, x.due_on, c.name as project, row_number() over (order by x.due_on nulls last, x.id) as k
                from rfis x join capital_projects c on c.id = x.project
               where x.org_id = current_org() and x.status = 'Open' and x.ball_in_court = 'District')
  select count(*), count(*) filter (where due_on < today),
         array_agg(x.subject || coalesce(', due ' || to_char(x.due_on, 'FMMonth FMDD'), '') order by k) filter (where k <= 3)
    into n_rfi, n_rfi_late, rfi_names from rf x;
  select count(*) into n_other from rfis x where x.org_id = current_org() and x.status = 'Open' and x.ball_in_court <> 'District';

  select coalesce(jsonb_agg(r order by g, k), '[]') into rows from (
    select 1 as g, row_number() over (order by x.submitted_at, x.id) as k,
           jsonb_build_object('label', format('Change order %s: %s', x.number, x.title), 'value', money_text(x.amount),
             'detail', format('%s. %s since %s.', c.name, x.status, to_char(x.submitted_at at time zone _tz(), 'FMMon FMDD')),
             'tone', case when x.status = 'Needs board approval' then 'bad' else 'warn' end) as r
      from change_orders x join capital_projects c on c.id = x.project
     where x.org_id = current_org() and x.status in ('Pending approval', 'Needs board approval')
    union all
    select 2, row_number() over (order by x.due_on nulls last, x.id),
           jsonb_build_object('label', x.id || ': ' || x.subject, 'value', coalesce('Due ' || to_char(x.due_on, 'FMMon FMDD'), 'No due date'),
             'detail', c.name || '. Waiting on the district.' || case when x.cost_impact then ' May change the cost.' else '' end || case when x.schedule_impact then ' May change the schedule.' else '' end,
             'tone', case when x.due_on < today then 'bad' else 'warn' end)
      from rfis x join capital_projects c on c.id = x.project
     where x.org_id = current_org() and x.status = 'Open' and x.ball_in_court = 'District') z
   where k <= 6;
  rows := (select coalesce(jsonb_agg(r), '[]') from (select r from jsonb_array_elements(rows) with ordinality q(r, i) where i <= 8) z);

  part := case when n_co = 0 then 'No change order is waiting for approval.'
               when n_co = 1 then format('1 change order is waiting for approval: %s', co_names[1])
               else format('%s change orders are waiting for approval%s', n_co, case when n_co > 3 then '. The oldest 3: ' else ': ' end) || _and_list(co_names) end;
  say := part || case when n_co > 0 then format(', %s in all.', _capital_money_words(co_amt)) else '' end
         || case when n_board = 1 then ' 1 of them needs the Board.' when n_board > 1 then format(' %s of them need the Board.', n_board) else '' end;
  quiet := part || case when n_co > 0 then '.' else '' end
         || case when n_board = 1 then ' 1 of them needs the Board.' when n_board > 1 then format(' %s of them need the Board.', n_board) else '' end;
  part := case when n_rfi = 0 then ' No open RFI is waiting on the district.'
               when n_rfi = 1 then format(' 1 RFI is waiting on the district: %s.', rfi_names[1])
               else format(' %s RFIs are waiting on the district%s', n_rfi, case when n_rfi > 3 then '. The first 3: ' else ': ' end) || _and_list(rfi_names) || '.' end
          || case when n_rfi_late = 1 and n_rfi > 1 then ' 1 is past its due date.' when n_rfi_late > 1 then format(' %s are past their due date.', n_rfi_late)
                  when n_rfi_late = 1 then ' It is past its due date.' else '' end
          || case when n_other = 1 then ' 1 more open RFI is with the architect, engineer or contractor.'
                  when n_other > 1 then format(' %s more open RFIs are with the architect, engineer or contractor.', n_other) else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', true, 'count', n_co + n_rfi, 'rows', rows,
    'link', case when n_co = 0 and n_rfi > 0 then '#/projects/rfis-and-submittals' else '#/projects/change-orders' end,
    'say', say || part, 'quiet', quiet || part);
end $$;
revoke all on function capital_open_items_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'capital.open_items', 'capital', 'capital_open_items_answer(jsonb)', 'Change orders and RFIs waiting on us');

-- ================================================================ Technology
-- ---------------------------------------------------------------- Technology: devices due for replacement
-- What it answers: how much equipment (devices and network gear, as the Equipment screen lists it) is due for
-- replacement this fiscal year, counting what is already past its expected life, and how much comes due next fiscal
-- year, by type and by campus. The year an item is due is the Replacement plan's (_it_equipment_scored, 0029). Counts
-- only, no amounts. Optional: one type or one campus.
-- Who may ask: the people who read IT equipment (_it_can_see_equipment(): a technology permission to see tickets,
-- manage devices, see reports or see the network), the same rule equipment_search and replacement_forecast use.
create or replace function technology_replacements_due_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; f jsonb := coalesce(p_args -> 'facts', '{}');
  can boolean := _answer_staff() and _it_can_see_equipment();
  cfy int := fy_of(current_date); want_type text; want_site text; place text;
  due jsonb; what text; n_past int; n_this int; n_next int; by_type text[]; by_site text[]; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Devices due for replacement', 'app', 'technology', 'can', can, 'private', false,
      'say', jsonb_build_array('due for replacement', 'replace', 'replacement', 'refresh', 'end of life', 'past their life', 'old devices',
                               'chromebooks due', 'devices due', 'equipment due', 'replacement plan'),
      'facts', jsonb_build_array(
        jsonb_build_object('key', 'type', 'label', 'Type of equipment', 'ask', 'Which type of equipment?', 'kind', 'choice', 'optional', true),
        jsonb_build_object('key', 'campus', 'label', 'Campus', 'ask', 'Which campus?', 'kind', 'choice', 'optional', true)));
  end if;
  if not can then return null; end if;
  if op = 'choices' then
    return case p_args ->> 'fact'
      when 'type' then (select coalesce(jsonb_agg(jsonb_build_object('value', category, 'label', category) order by category), '[]')
                          from (select distinct category from _it_equipment_scored() where category is not null) x)
      when 'campus' then (select coalesce(jsonb_agg(jsonb_build_object('value', site, 'label', regexp_replace(site, ' \(demo\)$', '')) order by site), '[]')
                            from (select distinct site from _it_equipment_scored() where site is not null) x)
      else '[]'::jsonb end;
  elsif op <> 'answer' then
    return null;
  end if;

  select category into want_type from (select distinct category from _it_equipment_scored()) x where lower(category) = lower(trim(f ->> 'type'));
  select site into want_site from (select distinct site from _it_equipment_scored()) x
   where lower(site) = lower(trim(f ->> 'campus')) or lower(regexp_replace(site, ' \(demo\)$', '')) = lower(trim(f ->> 'campus'));
  place := case when want_site is not null then ' at ' || regexp_replace(want_site, ' \(demo\)$', '') else '' end;

  -- what comes due by the end of next fiscal year, for the type and campus asked about
  select coalesce(jsonb_agg(jsonb_build_object('category', category, 'site', site, 'due_fy', due_fy)), '[]') into due
    from _it_equipment_scored()
   where due_fy <= cfy + 1 and (want_type is null or category = want_type) and (want_site is null or site = want_site);

  select count(*) filter (where due_fy < cfy), count(*) filter (where due_fy = cfy), count(*) filter (where due_fy = cfy + 1)
    into n_past, n_this, n_next from jsonb_to_recordset(due) as t(category text, site text, due_fy int);
  select array_agg(format('%s %s', to_char(c, 'FM999,999,990'), category) order by c desc, category) filter (where k <= 3)
    into by_type from (select category, count(*) c, row_number() over (order by count(*) desc, category) k from jsonb_to_recordset(due) as t(category text, site text, due_fy int) where due_fy <= cfy group by category) x;
  select array_agg(format('%s at %s', to_char(c, 'FM999,999,990'), regexp_replace(site, ' \(demo\)$', '')) order by c desc, site) filter (where k <= 3)
    into by_site from (select site, count(*) c, row_number() over (order by count(*) desc, site) k from jsonb_to_recordset(due) as t(category text, site text, due_fy int) where due_fy <= cfy and site is not null group by site) x;

  -- Rows: by campus when one type is asked about, else by type.
  if want_type is not null and want_site is null then
    select coalesce(jsonb_agg(jsonb_build_object('label', regexp_replace(coalesce(site, 'No campus'), ' \(demo\)$', ''),
             'value', to_char(now_n, 'FM999,999,990') || ' this year',
             'detail', concat_ws(' ', case when past_n > 0 then to_char(past_n, 'FM999,999,990') || ' past expected life.' end,
                                 case when next_n > 0 then to_char(next_n, 'FM999,999,990') || ' due next year.' end),
             'tone', case when past_n > 0 then 'bad' when now_n > 0 then 'warn' else '' end) order by now_n desc, next_n desc, site), '[]')
      into rows
      from (select site, count(*) filter (where due_fy <= cfy) now_n, count(*) filter (where due_fy < cfy) past_n, count(*) filter (where due_fy = cfy + 1) next_n,
                   row_number() over (order by count(*) filter (where due_fy <= cfy) desc, count(*) filter (where due_fy = cfy + 1) desc, site) k
              from jsonb_to_recordset(due) as t(category text, site text, due_fy int) group by site) x where k <= 8;
  else
    select coalesce(jsonb_agg(jsonb_build_object('label', category,
             'value', to_char(now_n, 'FM999,999,990') || ' this year',
             'detail', concat_ws(' ', case when past_n > 0 then to_char(past_n, 'FM999,999,990') || ' past expected life.' end,
                                 case when next_n > 0 then to_char(next_n, 'FM999,999,990') || ' due next year.' end),
             'tone', case when past_n > 0 then 'bad' when now_n > 0 then 'warn' else '' end) order by now_n desc, next_n desc, category), '[]')
      into rows
      from (select category, count(*) filter (where due_fy <= cfy) now_n, count(*) filter (where due_fy < cfy) past_n, count(*) filter (where due_fy = cfy + 1) next_n,
                   row_number() over (order by count(*) filter (where due_fy <= cfy) desc, count(*) filter (where due_fy = cfy + 1) desc, category) k
              from jsonb_to_recordset(due) as t(category text, site text, due_fy int) group by category) x where k <= 8;
  end if;

  what := coalesce(want_type || ' ', '');
  say := case when n_past + n_this = 0 then format('No %sequipment%s is due for replacement this fiscal year, which ends June 30, %s.', what, place, cfy)
              when n_past = 0 then format('%s %s%s %s %s expected life this fiscal year, which ends June 30, %s.',
                          to_char(n_this, 'FM999,999,990'), what, case when n_this = 1 then 'item' else 'items' end || place,
                          case when n_this = 1 then 'reaches' else 'reach' end, case when n_this = 1 then 'its' else 'their' end, cfy)
              when n_this = 0 then format('%s %s%s %s already past %s expected life and due for replacement.',
                          to_char(n_past, 'FM999,999,990'), what, case when n_past = 1 then 'item' else 'items' end || place,
                          case when n_past = 1 then 'is' else 'are' end, case when n_past = 1 then 'its' else 'their' end)
              else format('%s %s%s %s due for replacement this fiscal year, which ends June 30, %s: %s already past %s expected life and %s that %s it this year.',
                          to_char(n_past + n_this, 'FM999,999,990'), what, case when n_past + n_this = 1 then 'item' else 'items' end || place,
                          case when n_past + n_this = 1 then 'is' else 'are' end, cfy,
                          to_char(n_past, 'FM999,999,990'), case when n_past = 1 then 'its' else 'their' end,
                          to_char(n_this, 'FM999,999,990'), case when n_this = 1 then 'reaches' else 'reach' end) end
         || case when n_next = 0 then ' Nothing more comes due next fiscal year.'
                 else format(' %s more %s due next fiscal year.', to_char(n_next, 'FM999,999,990'), case when n_next = 1 then 'comes' else 'come' end) end
         || case when want_type is null and cardinality(by_type) > 1 then ' By type, due now: ' || _and_list(by_type) || '.' else '' end
         || case when want_site is null and cardinality(by_site) > 1 then ' The campuses with the most due now: ' || _and_list(by_site) || '.'
                 when want_site is null and cardinality(by_site) = 1
                   then case when n_past + n_this = 1 then ' It is at ' else ' All of them are at ' end || regexp_replace(by_site[1], '^[0-9,]+ at ', '') || '.' else '' end;
  f := jsonb_strip_nulls(jsonb_build_object('type', want_type, 'campus', want_site));
  return jsonb_build_object('facts', f, 'missing', '[]'::jsonb, 'private', false, 'count', n_past + n_this, 'rows', rows,
    'link', '#/technology/replacement-plan', 'say', say);
end $$;
revoke all on function technology_replacements_due_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'technology.replacements_due', 'technology', 'technology_replacements_due_answer(jsonb)', 'Devices due for replacement');

-- ================================================================ Transportation
-- ---------------------------------------------------------------- Transportation: who is out and what is down today
-- What it answers: the drivers who are off today (an approved absence in Human Resource) or have asked off, and the
-- routes that leaves without a driver or covered by someone else; routes with no driver at all or whose driver is not
-- cleared to drive; and the buses out of service, with the routes they carry. Never why a driver is off. It reads the
-- same day's coverage the Drivers screen shows (tr_coverage, 0244).
-- Who may ask: Transportation office staff and chiefs (transportation.view, 0238), as Where is a bus does. A driver
-- does not.
create or replace function transportation_today_answer(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare op text := p_args ->> 'op'; can boolean := _answer_staff() and _tr_can('transportation.view');
  d date; cov jsonb; school boolean; out_names text[]; asked_names text[]; need text[]; covered text[]; no_driver text[]; down text[];
  n_out int; n_asked int; n_down int; rows jsonb; say text;
begin
  if op = 'describe' then
    return jsonb_build_object('title', 'Drivers out and buses down today', 'app', 'transportation', 'can', can, 'private', false,
      'say', jsonb_build_array('drivers out', 'driver out', 'who is out today', 'buses down', 'bus down', 'out of service', 'routes need a driver',
                               'routes uncovered', 'driver absences', 'which buses are down', 'transportation today'),
      'facts', '[]'::jsonb);
  end if;
  if not can then return null; end if;
  if op = 'choices' then return '[]'::jsonb; elsif op <> 'answer' then return null; end if;
  d := _tr_today();
  cov := tr_coverage(d);
  school := coalesce((cov ->> 'school_day')::boolean, false);

  -- drivers off today, and the route each one drives
  with dr as (select x ->> 'name' as name, x ->> 'absence' as absence, x ->> 'route' as route from jsonb_array_elements(cov -> 'drivers') x
               where x ->> 'absence' in ('Absent', 'Asked off')),
       rt as (select x ->> 'name' as name, x ->> 'state' as state, x ->> 'driver_name' as driver, x ->> 'covering_name' as cover, x ->> 'why' as why
                from jsonb_array_elements(cov -> 'routes') x)
  select (select array_agg(name order by name) from dr where absence = 'Absent'),
         (select array_agg(name order by name) from dr where absence = 'Asked off'),
         (select array_agg(name order by name) from rt where state in ('Absent', 'Cover is off', 'Cover not ready', 'Not ready')),
         (select array_agg(format('%s by %s', name, cover) order by name) from rt where state = 'Covered'),
         (select array_agg(name order by name) from rt where state = 'No driver')
    into out_names, asked_names, need, covered, no_driver;
  n_out := coalesce(cardinality(out_names), 0); n_asked := coalesce(cardinality(asked_names), 0);

  select array_agg(_tr_vehicle_label(v.kind, v.number) || coalesce(', which carries ' || r.routes, ', which has no route') order by v.number), count(*)
    into down, n_down
    from tr_vehicles v left join lateral (select _and_list(array_agg(ro.name order by ro.name)) as routes from tr_routes ro where ro.vehicle = v.id and ro.active having count(*) > 0) r on true
   where v.status = 'Out of service' and v.org_id = current_org();

  select coalesce(jsonb_agg(r order by g, k), '[]') into rows from (
    select 1 g, x ->> 'name' k, jsonb_build_object('label', x ->> 'name', 'value', case when x ->> 'absence' = 'Absent' then 'Out today' else 'Asked off' end,
             'detail', coalesce((select case rt ->> 'state' when 'Covered' then format('%s is covered by %s.', rt ->> 'name', rt ->> 'covering_name')
                                                            else format('%s needs a driver.', rt ->> 'name') end
                                   from jsonb_array_elements(cov -> 'routes') rt where rt ->> 'driver_name' = x ->> 'name' limit 1), 'Has no route.')
                       || case when x ->> 'absence' = 'Asked off' then ' The request is not decided yet.' else '' end,
             'tone', case when x ->> 'absence' = 'Absent' then 'bad' else 'warn' end) r
      from jsonb_array_elements(cov -> 'drivers') x where x ->> 'absence' in ('Absent', 'Asked off')
    union all
    select 2, x ->> 'name', jsonb_build_object('label', x ->> 'name', 'value', case x ->> 'state' when 'No driver' then 'No driver' else 'Needs a driver' end,
             'detail', case x ->> 'state' when 'No driver' then 'No regular driver is assigned.'
                                          when 'Not ready' then coalesce(x ->> 'driver_name', 'The driver') || ' is not cleared to drive today.'
                                          when 'Cover is off' then 'Its cover, ' || coalesce(x ->> 'covering_name', 'another driver') || ', is off too.'
                                          when 'Cover not ready' then 'Its cover, ' || coalesce(x ->> 'covering_name', 'another driver') || ', is not cleared to drive today.'
                                          else '' end, 'tone', 'bad')
      from jsonb_array_elements(cov -> 'routes') x where x ->> 'state' in ('No driver', 'Not ready', 'Cover is off', 'Cover not ready')
    union all
    select 3, v.number, jsonb_build_object('label', _tr_vehicle_label(v.kind, v.number), 'value', 'Out of service',
             'detail', coalesce(nullif(regexp_replace(coalesce(v.note, ''), '\s*\(sample data\)$', ''), '') || '. ', '')
                       || coalesce((select 'Carries ' || _and_list(array_agg(ro.name order by ro.name)) || '.' from tr_routes ro where ro.vehicle = v.id and ro.active having count(*) > 0), 'No route.'),
             'tone', 'bad')
      from tr_vehicles v where v.status = 'Out of service' and v.org_id = current_org()) z;
  rows := (select coalesce(jsonb_agg(r), '[]') from (select r from jsonb_array_elements(rows) with ordinality q(r, i) where i <= 8) z);

  say := case when n_out = 0 then 'No driver is out today.'
              when n_out = 1 then format('1 driver is out today: %s.', out_names[1])
              else format('%s drivers are out today: %s.', n_out, _and_list(out_names)) end
         || case when n_asked = 1 then format(' %s has asked off, not yet decided.', asked_names[1])
                 when n_asked > 1 then format(' %s have asked off, not yet decided.', _and_list(asked_names)) else '' end
         || case when coalesce(cardinality(need), 0) = 1 then format(' %s needs a driver.', need[1])
                 when coalesce(cardinality(need), 0) > 1 then format(' %s need a driver.', _and_list(need)) else '' end
         || case when coalesce(cardinality(covered), 0) > 0 then format(' Covered: %s.', _and_list(covered)) else '' end
         || case when coalesce(cardinality(no_driver), 0) = 1 then format(' %s has no driver assigned.', no_driver[1])
                 when coalesce(cardinality(no_driver), 0) > 1 then format(' %s have no driver assigned.', _and_list(no_driver)) else '' end
         || case when n_down = 0 then ' Every bus is in service.'
                 when n_down = 1 then format(' 1 bus is out of service: %s.', down[1])
                 else format(' %s buses are out of service: %s.', n_down, array_to_string(down, '; ')) end
         || case when not school then ' Today is not a school day.' else '' end;
  return jsonb_build_object('facts', '{}'::jsonb, 'missing', '[]'::jsonb, 'private', false, 'count', n_out + n_down, 'rows', rows,
    'link', '#/transportation/drivers', 'say', say);
end $$;
revoke all on function transportation_today_answer(jsonb) from public, anon, authenticated;
select _register_provider('answer', 'transportation.today', 'transportation', 'transportation_today_answer(jsonb)', 'Drivers out and buses down today');

select _hand_functions_to_app();

