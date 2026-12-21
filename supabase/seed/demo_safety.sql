-- Demo district: the Safety and Security Stack (synthetic; never run in a real district). Phases 1 to 3 (0260 to 0263):
-- the calendar of duties, the door registers, weekly door inspections, deficiencies and drills; later phases add plans, the committee,
-- audits, people, equipment, threat teams with their process log, events, incidents and a practice reunification.
-- Everything here is sample data and is marked so: sample = true on every campus profile, calendar item, door,
-- inspection, deficiency, drill, follow-up and exercise. The screens show a "Sample data" label.
-- Run after demo.sql and demo_campus.sql. Every date is counted from the day this runs.
-- No door here exists. No drill here was held. No note names a student, and no real campus is described.
-- What a person opening it sees: Riverbend's inspection for this week is still due and one repair waits for its
-- re-check; Lakeview has a week with no inspection and no reason; Founders found a door that does not latch this week.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e3000000-0000-0000-0000-000000000001';
  spec uuid := 'e3000000-0000-0000-0000-000000000002';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; marcus uuid := 'd1000000-0000-0000-0000-000000000002'; renee uuid := 'd1000000-0000-0000-0000-000000000003';
  ap uuid := 'd2000000-0000-0000-0000-000000000001'; office uuid := 'd2000000-0000-0000-0000-000000000003';
  tech uuid := 'd0000000-0000-0000-0000-000000000009';
  rbe uuid; lms uuid; fhs uuid; d0 date := _ss_today(); wk date := _ss_week(_ss_today());   -- the district's own day and week, as the stack counts them
  c record; d record; i int; n int; insp uuid; def uuid; def2 uuid; dr uuid; door_ uuid; who uuid; day_ date; bad uuid; wo text;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('safety', 'Safety and Security', 'department', 'coo', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('safety', 'safety', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'safety') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Nadia Brooks', 'Director of Safety and Security', 3, 'nadia.brooks@demo.example', true, t),
    (spec, 'Eli Navarro', 'Safety Specialist', 2, 'eli.navarro@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'safety' and head_person is null;
  insert into role_assignments (person_id, department_id, role, org_id) values
    (dir, 'safety', 'Director', t), (spec, 'safety', 'Specialist', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'safety' where org_id = t and action like 'safety.%' and role_min is not null;

  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('safety_director', 'Safety and Security Stack', 'Open Today: what each campus owes this week, with the rule behind it. One campus has a week with no door inspection, and one repair waits for its re-check.', dir, 130, 'safety', 'Director of Safety and Security', true),
    ('safety_principal', 'Safety and Security Stack', 'Open Today as a principal: this week''s door inspection is due, a fixed door waits for you to check it, and a drill is planned. You see your campus only.', maya, 131, 'safety', 'Principal, Riverbend Elementary', false),
    ('safety_specialist', 'Safety and Security Stack', 'Open Doors, pick a campus and record a weekly inspection. A door that fails becomes a repair, and the repair closes only after a re-check.', spec, 132, 'safety', 'Safety Specialist', false)
  on conflict (key) do nothing;

  if exists (select 1 from ss_doors where org_id = t) then return; end if;   -- run once

  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select location into lms from org_units where org_id = t and id = 'campus_lms';
  select location into fhs from org_units where org_id = t and id = 'campus_fhs';
  if rbe is null or lms is null or fhs is null then return; end if;
  if not exists (select 1 from people where id = renee) then renee := marcus; end if;
  if not exists (select 1 from people where id = ap) then ap := maya; end if;
  if not exists (select 1 from people where id = office) then office := ap; end if;
  if not exists (select 1 from people where id = tech) then tech := spec; end if;

  -- ---------------------------------------------------------------- campus profiles, then the calendar they shape
  insert into ss_campus_profile (campus, in_use, near_rail, polling_place, fire_drills_per_semester, fire_authority, note, updated_by, updated_at, sample, created_by) values
    (rbe, true, false, true, null, null, 'Sample data', dir, now() - interval '60 days', true, dir),
    (lms, true, true, false, 3, 'Sample County Fire Marshal (made up)', 'Sample data. The made-up track runs behind the practice field.', dir, now() - interval '60 days', true, dir),
    (fhs, true, null, true, null, null, 'Sample data. Nobody has answered the railroad question yet.', dir, now() - interval '60 days', true, dir);
  perform _ss_build_calendar(d0);
  update ss_calendar_items set sample = true, created_by = dir where org_id = t;

  -- ---------------------------------------------------------------- door registers
  insert into ss_doors (campus, number, kind, location, numbered_outside, numbered_inside, primary_entrance, note, sample, created_by)
  select x.campus, x.number, x.kind, x.location, x.outside, x.inside, x.main, x.note, true, dir
    from (values
      (rbe, '1', 'Exterior', 'Front entrance, by the office', true, true, true, null),
      (rbe, '2', 'Exterior', 'Bus loop, east side', true, true, false, null),
      (rbe, '3', 'Exterior', 'Cafeteria, to the loading dock', true, true, false, null),
      (rbe, '4', 'Exterior', 'Gym, to the playground', true, true, false, null),
      (rbe, '5', 'Exterior classroom', 'Kindergarten wing, room 104', true, true, false, null),
      (rbe, '6', 'Exterior classroom', 'Kindergarten wing, room 106', true, true, false, null),
      (rbe, 'P1', 'Portable', 'Portable building 1, behind the gym', true, false, false, 'The inside number is on order (sample data)'),
      (rbe, '110', 'Interior classroom', 'Room 110, second grade hall', null, true, false, null),
      (lms, '1', 'Exterior', 'Front entrance', true, true, true, null),
      (lms, '2', 'Exterior', 'Band hall, to the parking lot', true, true, false, null),
      (lms, '3', 'Exterior', 'Gym lobby', true, true, false, null),
      (lms, '4', 'Exterior', 'Cafeteria, to the courtyard', false, true, false, 'No number outside yet (sample data)'),
      (lms, '5', 'Exterior', 'Science wing, north stair', true, true, false, null),
      (lms, '6', 'Exterior', 'Field house', null, null, false, 'Nobody has checked the numbers on this door (sample data)'),
      (fhs, '1', 'Exterior', 'Main entrance, by the front office', true, true, true, null),
      (fhs, '2', 'Exterior', 'Student parking entrance', true, true, false, null),
      (fhs, '3', 'Exterior', 'Fine arts wing', true, true, false, null),
      (fhs, '4', 'Exterior', 'Career and technical wing, to the shop yard', true, true, false, null),
      (fhs, '5', 'Exterior', 'Gym, north side', true, true, false, null),
      (fhs, '6', 'Exterior', 'Gym, south side', true, true, false, null),
      (fhs, '7', 'Exterior', 'Cafeteria, to the service drive', true, true, false, null),
      (fhs, '8', 'Exterior', 'Library courtyard', true, true, false, null),
      (fhs, 'P1', 'Portable', 'Portable building 1, west lot', true, true, false, null)
    ) as x (campus, number, kind, location, outside, inside, main, note);

  -- who each campus names to walk the weekly inspection
  insert into ss_campus_inspectors (campus, person, named_by, named_at, sample) values
    (rbe, ap, maya, now() - interval '70 days', true), (rbe, office, maya, now() - interval '70 days', true);

  -- ---------------------------------------------------------------- weekly inspections: eight weeks back
  -- Riverbend: every week but this one, which is still due. Lakeview: one week with a reason and one with none.
  -- Founders: one walked after school, which does not count, and this week's found a door that does not latch.
  for c in select * from (values (rbe, ap), (lms, spec), (fhs, spec)) as x (campus, by_) loop
    for i in 0 .. 8 loop
      day_ := least(wk - i * 7 + 1, d0);                        -- the Tuesday of that week (this week's on a Monday is today's)
      continue when day_ > d0;
      continue when c.campus = rbe and i = 0;
      continue when c.campus = lms and i in (0, 3, 5);
      select count(*) into n from ss_doors x where x.campus = c.campus and _ss_sweep_door(x);
      insert into ss_inspections (campus, kind, day, week_start, during_school_hours, inspector, checked, failed, note, sample, created_by, created_at)
        values (c.campus, 'Weekly exterior doors', day_, wk - i * 7, not (c.campus = fhs and i = 2), c.by_, n, 0,
                case when c.campus = fhs and i = 2 then 'Walked at 5:10 PM, after dismissal (sample data)' end, true, c.by_, day_ + time '15:30')
        returning id into insp;
      insert into ss_inspection_results (inspection, door, ok) select insp, x.id, true from ss_doors x where x.campus = c.campus and _ss_sweep_door(x);
    end loop;
  end loop;
  insert into ss_week_notes (campus, week_start, reason, noted_by, noted_at, sample)
    values (lms, wk - 21, 'Campus closed all week (sample data)', marcus, (wk - 14)::timestamptz + interval '9 hours', true);

  -- Founders, this week: door 4 does not latch. The report asks Maintenance for the repair.
  select id into insp from ss_inspections where campus = fhs and week_start = wk and kind = 'Weekly exterior doors';
  select id into door_ from ss_doors where campus = fhs and number = '4';
  if insp is not null then
    def := _ss_open_deficiency(fhs, door_, null, 'Weekly inspection', insp, 'Does not latch', 'Swings shut and bounces back open. Sample data.', 'Career and technical wing, to the shop yard');
    update ss_deficiencies set sample = true, reported_by = spec, reported_at = (select day from ss_inspections where id = insp) + time '15:30' where id = def;
    update ss_inspection_results set ok = false, problem = 'Does not latch', note = 'Bounces back open', deficiency = def where inspection = insp and door = door_;
    update ss_inspections set failed = 1 where id = insp;
  end if;

  -- Riverbend, nine days ago: staff reported a broken lock. Maintenance fixed it three days ago. It waits for a re-check
  -- by someone other than the person who fixed it.
  select id into door_ from ss_doors where campus = rbe and number = '3';
  def := _ss_open_deficiency(rbe, door_, null, 'Staff report', null, 'Lock or hardware broken', 'The key turns but the bolt does not move. Sample data.', 'Cafeteria, to the loading dock');
  select work_order into wo from ss_deficiencies where id = def;
  update ss_deficiencies set sample = true, reported_by = office, reported_at = now() - interval '9 days', status = 'Fixed, awaiting re-check',
         fixed_by = tech, fixed_at = now() - interval '3 days', fix_note = 'Replaced the lock cylinder (sample data)' where id = def;
  insert into ss_deficiency_steps (deficiency, at, person, step, note) values (def, now() - interval '3 days', tech, 'Fixed', 'Replaced the lock cylinder (sample data)');
  update ss_deficiency_steps set at = now() - interval '9 days', person = office where deficiency = def and step in ('Reported', 'Repair opened');
  if wo is not null then update work_orders set status = 'Completed', completed_at = now() - interval '3 days', assigned_to = tech, created_at = now() - interval '9 days' where org_id = t and id = wo; end if;

  -- Riverbend, five weeks ago: a door that did not close. Fixed, re-checked by the assistant principal, closed.
  select id into door_ from ss_doors where campus = rbe and number = '2';
  select id into insp from ss_inspections where campus = rbe and week_start = wk - 35;
  def := _ss_open_deficiency(rbe, door_, null, 'Weekly inspection', insp, 'Does not close', 'The closer arm is loose. Sample data.', 'Bus loop, east side');
  select work_order into wo from ss_deficiencies where id = def;
  update ss_deficiencies set sample = true, reported_by = ap, reported_at = (wk - 34) + time '15:30', status = 'Closed',
         fixed_by = tech, fixed_at = (wk - 31) + time '10:00', fix_note = 'Tightened and adjusted the closer (sample data)',
         rechecked_by = ap, rechecked_at = (wk - 30) + time '08:15', recheck_note = 'Closes and latches by itself (sample data)' where id = def;
  insert into ss_deficiency_steps (deficiency, at, person, step, note) values
    (def, (wk - 31) + time '10:00', tech, 'Fixed', 'Tightened and adjusted the closer (sample data)'),
    (def, (wk - 30) + time '08:15', ap, 'Re-checked: works', 'Closes and latches by itself (sample data)');
  update ss_deficiency_steps set at = (wk - 34) + time '15:30', person = ap where deficiency = def and step in ('Reported', 'Repair opened');
  if insp is not null then
    update ss_inspection_results set ok = false, problem = 'Does not close', deficiency = def where inspection = insp and door = door_;
    update ss_inspections set failed = 1 where id = insp;
  end if;
  if wo is not null then update work_orders set status = 'Completed', completed_at = (wk - 31) + time '10:00', assigned_to = tech, created_at = (wk - 34) + time '15:30' where org_id = t and id = wo; end if;

  -- Lakeview, yesterday: a door propped open. A practice to correct, so no repair is asked for.
  select id into door_ from ss_doors where campus = lms and number = '2';
  def := _ss_open_deficiency(lms, door_, null, 'Staff report', null, 'Propped open', 'Held open with a chair during a delivery. Sample data.', 'Band hall, to the parking lot');
  update ss_deficiencies set sample = true, reported_by = marcus, reported_at = now() - interval '1 day' where id = def;
  update ss_deficiency_steps set at = now() - interval '1 day', person = marcus where deficiency = def;

  -- ---------------------------------------------------------------- drills
  -- Held this semester, each closing its place on the calendar.
  for d in select * from (values
      (rbe, 'Fire', 75, time '09:40', 4, true, 412, maya, 'Building cleared and counted in four minutes. Sample data.'),
      (rbe, 'Fire', 33, time '13:15', 5, false, 398, maya, 'Unannounced. One class used the wrong exit. Sample data.'),
      (rbe, 'Lockdown', 47, time '10:05', 12, true, 405, ap, 'All rooms locked and lights off. Sample data.'),
      (rbe, 'Evacuation', 20, time '09:10', 18, true, 401, maya, 'Walked to the rally point at the far field. Sample data.'),
      (lms, 'Fire', 68, time '10:20', 5, true, 655, marcus, 'Sample data.'),
      (lms, 'Fire', 40, time '14:00', 6, false, 640, marcus, 'Sample data.'),
      (lms, 'Secure', 54, time '11:30', 10, true, 650, marcus, 'Outside doors locked; classes went on. Sample data.'),
      (fhs, 'Fire', 61, time '09:55', 7, true, 1180, renee, 'Sample data.'),
      (fhs, 'Lockdown', 26, time '10:45', 15, true, 1165, renee, 'Sample data.')
    ) as x (campus, kind, ago, at_, mins, told, ppl, by_, notes) loop
    day_ := d0 - d.ago;
    if extract(isodow from day_) > 5 then day_ := day_ - 2; end if;
    insert into ss_drills (campus, kind, status, planned_on, day, started_at, minutes, announced, participants, led_by, notes, accommodations_reviewed, accommodations_count,
                           logged_by, logged_at, sample, created_by, created_at)
      values (d.campus, d.kind, 'Held', day_, day_, d.at_, d.mins, d.told, d.ppl, d.by_, d.notes, true, case d.campus when rbe then 6 when lms then 9 else 14 end,
              d.by_, day_ + time '16:00', true, d.by_, (day_ - 14) + time '09:00')
      returning id into dr;
    perform _ss_tick('drill.' || lower(d.kind), d.campus, day_, 'Drill', dr,
              format('%s drill held %s, %s minutes, %s taking part.', d.kind, to_char(day_, 'FMMonth FMDD, YYYY'), d.mins, d.ppl));
    update ss_calendar_items set done_by = d.by_ where source_kind = 'Drill' and source_id = dr;
    if d.campus = rbe and d.kind = 'Evacuation' then bad := dr; end if;
    if d.campus = rbe and d.kind = 'Fire' and not d.told then
      insert into ss_drill_reviews (drill, kind, issue, done_on, done_by, done_note, sample, created_by)
        values (dr, 'Training', 'One class left by the wrong exit', day_ + 6, maya, 'Walked the route with the class and posted the map by the door (sample data)', true, maya);
    end if;
  end loop;
  -- What the evacuation drill found: one thing to practise, and one thing in the building, sent on as a report.
  if bad is not null then
    insert into ss_drill_reviews (drill, kind, issue, sample, created_by) values (bad, 'Communication', 'The office radio could not reach the far field', true, maya);
    def2 := _ss_open_deficiency(rbe, null, 'Gym speaker', 'Drill', null, 'Does not work', 'The announcement did not sound in the gym. Sample data.', 'Gym');
    update ss_deficiencies set sample = true, reported_by = maya, reported_at = (select day + time '16:00' from ss_drills where id = bad) where id = def2;
    update ss_deficiency_steps set at = (select day + time '16:00' from ss_drills where id = bad), person = maya where deficiency = def2;
    insert into ss_drill_reviews (drill, kind, issue, deficiency, sample, created_by) values (bad, 'Building', 'The announcement did not sound in the gym', def2, true, maya);
  end if;
  -- Planned
  day_ := d0 + 5; if extract(isodow from day_) > 5 then day_ := day_ + 2; end if;
  insert into ss_drills (campus, kind, status, planned_on, led_by, sample, created_by) values
    (rbe, 'Secure', 'Planned', day_, ap, true, maya),
    (lms, 'Lockdown', 'Planned', day_ - 1 - case when extract(isodow from day_ - 1) > 5 then 2 else 0 end, marcus, true, marcus);   -- the school day before, so Lakeview's is next whatever today is
  insert into ss_drills (campus, kind, status, planned_on, led_by, cancelled_reason, sample, created_by)
    values (fhs, 'Evacuation', 'Cancelled', d0 - 10, renee, 'Storm warning that morning (sample data)', true, renee);

  -- An active threat exercise is optional. Founders plans one: the notice went out, and the rest is not recorded yet.
  insert into ss_exercises (campus, planned_on, notice_sent_on, notice_how, opt_in, announced, note, updated_by, updated_at, sample, created_by)
    values (fhs, d0 + 24, d0 - 3, 'Letter home and a staff message (sample data)', true, true, 'With the made-up Sample County Sheriff''s Office. Sample data.', dir, now() - interval '3 days', true, dir);

  -- ---------------------------------------------------------------- the district's own duties
  update ss_calendar_items i set status = 'Done', done_on = d0 - 30, done_by = dir, evidence = 'Committee minutes, fall meeting (sample data: no such meeting was held)'
   where i.org_id = t and i.campus is null and i.requirement = 'committee.meets' and i.status = 'Open' and d0 - 30 between i.starts_on and i.due_on;
  -- ---------------------------------------------------------------- threat teams and the process log (0267)
  -- Riverbend's team is trained but one member; Lakeview has a chair; Founders has no team yet. Maya holds the grant to
  -- Riverbend's process log and reunification roster. The log entries are days and categories only: no student, no narrative.
  insert into ss_teams (campus, board_action_on, kept_at, note, sample, created_by) values
    (rbe, d0 - 200, 'Board minutes, last August (sample)', 'Sample data', true, dir),
    (lms, d0 - 200, 'Board minutes, last August (sample)', 'Sample data', true, dir);
  insert into ss_team_members (team, person, role, designation, trained_on, trained_by, joined_on, sample, created_by)
  select tm.id, v.person, v.role, 'District employee', v.trained_on, v.trained_by, d0 - 200, true, dir
    from (values (rbe, maya, 'Chair', d0 - 150, 'Texas School Safety Center'), (rbe, ap, 'Administrator', d0 - 150, 'Texas School Safety Center'),
                 (rbe, office, 'Other', null::date, null::text), (lms, marcus, 'Chair', d0 - 120, 'Education service center')) v(campus, person, role, trained_on, trained_by)
    join ss_teams tm on tm.campus = v.campus and tm.org_id = t
  on conflict do nothing;
  insert into ss_grants (person, kind, campus, reason, granted_by, ends_on, sample) values
    (maya, 'Threat process log', rbe, 'Chairs the campus threat assessment team (sample)', dir, d0 + 200, true),
    (maya, 'Reunification roster', rbe, 'Leads reunification for the campus (sample)', dir, d0 + 200, true);
  insert into ss_bta_log (campus, opened_on, sentinel_ref, parent_notified_on, assessed_on, special_education, threat_to_campus, outcome, outcome_on,
                          findings_shared_on, sentinel_on, closed_on, sample, created_by) values
    (rbe, d0 - 40, 'SAMPLE-1001', d0 - 40, d0 - 38, false, false, 'Not a serious risk', d0 - 38, d0 - 37, d0 - 37, d0 - 30, true, maya),
    (rbe, d0 - 9, 'SAMPLE-1002', d0 - 9, null, null, null, null, null, null, null, null, true, maya);

  -- ---------------------------------------------------------------- events, incidents and reunification (0268)
  -- Founders' homecoming game is two officers short; Riverbend's festival has no plan yet; Lakeview's concert was held.
  insert into ss_event_plans (campus, title, event_on, venue, expected, plan_kept_at, equipment_ready, officers, commander, status, attended, note, sample, created_by) values
    (fhs, 'Homecoming football game (sample)', d0 + 10, 'District stadium (sample)', 3200, 'Safety office, event binder (sample)', true, 2, dir, 'Planned', null, 'Sample data', true, dir),
    (rbe, 'Fall festival (sample)', d0 + 5, 'Riverbend field', 400, null, false, 0, maya, 'Planned', null, 'Sample data', true, dir),
    (lms, 'Winter band concert (sample)', d0 - 20, 'Lakeview cafeteria', 220, 'Front office (sample)', true, 0, marcus, 'Held', 180, 'Sample data', true, dir);
  insert into ss_incidents (campus, occurred_at, kind, what, sample, created_by)
    values (lms, now() - interval '2 days', 'Bomb threat', 'Phoned threat to the front office; building evacuated and searched; nothing found (sample)', true, marcus)
    returning id into def2;
  insert into ss_notices (incident, kind, required, done_at, done_by, how, sample, created_by) values
    (def2, 'Law enforcement report', true, now() - interval '2 days' + interval '10 minutes', marcus, 'Called the police non-emergency line (sample)', true, marcus),
    (def2, 'Sentinel event report', true, null, null, null, true, marcus);
  insert into ss_notices (incident, kind, title, body, sample, created_by)
  select inc.id, 'Parent notice', _ss_fill(tp.title, inc), _ss_fill(tp.body, inc), true, marcus from ss_incidents inc, _ss_template('Parent notice') tp where inc.id = def2;
  insert into ss_incidents (campus, occurred_at, kind, what, after_action_on, after_action_kept_at, closed_on, sample, created_by)
    values (rbe, now() - interval '30 days', 'Severe weather', 'Tornado warning; students sheltered in the interior halls for 40 minutes (sample)',
            d0 - 25, 'Safety office (sample)', d0 - 24, true, maya);
  insert into ss_reunifications (campus, site, lead, started_at, ended_at, sample, created_by)
    values (rbe, 'Church parking lot across the street (sample)', maya, now() - interval '45 days', now() - interval '45 days' + interval '2 hours', true, dir);
end $seed$;

-- Phases 4 to 6 (0264 to 0266): plans, site plans, the committee, audits and findings, campus coverage, training counts and
-- the equipment register. Sample data, marked sample = true. Nothing here was adopted, audited, tested or met.
-- What a person opening it sees: Founders has no campus plan yet; the Center's request was sent and waits on the Center;
-- Lakeview has a state finding with its board agenda and improvement plan still to do; Founders runs under a good cause
-- exception the board has not renewed this year; Riverbend's radio failed its last test and a repair is open.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e3000000-0000-0000-0000-000000000001'; spec uuid := 'e3000000-0000-0000-0000-000000000002';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; marcus uuid := 'd1000000-0000-0000-0000-000000000002';
  rbe uuid; lms uuid; fhs uuid; d0 date := _ss_today(); yr text; dp uuid; sp uuid; mt uuid; au uuid; ida uuid; eq uuid; def uuid;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from ss_plans where org_id = t) then return; end if;   -- run once
  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select location into lms from org_units where org_id = t and id = 'campus_lms';
  select location into fhs from org_units where org_id = t and id = 'campus_fhs';
  if rbe is null or lms is null or fhs is null or not exists (select 1 from people where id = dir) then return; end if;
  if not exists (select 1 from people where id = marcus) then marcus := maya; end if;
  yr := _ss_year_label(_ss_year_start(d0));

  -- ---------------------------------------------------------------- plans
  insert into ss_plans (campus, kind, title, version, status, adopted_on, adopted_by, held_at, covers, note, sample, created_by) values
    (null, 'District plan', 'District multihazard emergency operations plan', '2026.1', 'Adopted', d0 - 120, 'Board, regular meeting (sample data)', 'Safety office, binder 1 (sample)',
     '{"chain_of_command": true, "portables": true, "disabilities": true, "parent_notification": true, "psychological_safety": true, "substitutes": true,
       "srp_terms": true, "phases": true, "extracurricular": false, "rail": true, "polling": true}', 'Sample data', true, dir)
    returning id into dp;
  insert into ss_plans (campus, kind, parent, title, status, restricted, note, sample, created_by) values
    (null, 'Annex', dp, 'Annex R: radio channels and call signs', 'Draft', true, 'Sample data', true, dir),
    (null, 'Annex', dp, 'Annex W: severe weather', 'Draft', false, 'Sample data', true, dir);
  insert into ss_plans (campus, kind, title, version, status, adopted_on, adopted_by, held_at, sample, created_by) values
    (rbe, 'Campus plan', 'Riverbend Elementary campus plan', '2026.1', 'Adopted', d0 - 90, 'Principal (sample data)', 'Front office (sample)', true, maya),
    (lms, 'Campus plan', 'Lakeview Middle campus plan', '2026.1', 'Adopted', d0 - 85, 'Principal (sample data)', 'Front office (sample)', true, marcus);
  insert into ss_plan_requests (received_on, sent_on, note, sample, created_by) values (d0 - 20, d0 - 6, 'Sample data: no such request was made', true, dir);

  insert into ss_site_plans (campus, drawn_on, version, true_north, door_numbers, in_main_office, note, sample, created_by)
    values (rbe, d0 - 100, 'A', true, true, true, 'Sample data', true, spec) returning id into sp;
  insert into ss_plan_shares (site_plan, agency, agency_name, sent_on, walkthrough_offered_on, sample, created_by) values
    (sp, '9-1-1 district', 'Sample County 9-1-1 (made up)', d0 - 95, d0 - 95, true, spec),
    (sp, 'Law enforcement', 'Sample County Sheriff''s Office (made up)', d0 - 95, d0 - 95, true, spec);
  insert into ss_site_plans (campus, drawn_on, version, true_north, door_numbers, in_main_office, note, sample, created_by)
    values (lms, d0 - 60, 'A', true, false, true, 'Sample data. Door numbers still to be added.', true, spec);
  insert into ss_space_reviews (campus, space, kind, occupancy_on, note, sample, created_by)
    values (fhs, 'Science wing addition', 'New', d0 + 40, 'Sample data: no such wing exists', true, spec);

  -- ---------------------------------------------------------------- the committee
  insert into ss_committee_seats (seat, holder, person, starts_on, sample, created_by) values
    ('Board president', 'Board president (sample)', null, d0 - 300, true, dir),
    ('Second trustee', 'Trustee, place 4 (sample)', null, d0 - 300, true, dir),
    ('Superintendent', 'Superintendent (sample)', null, d0 - 300, true, dir),
    ('Classroom teacher', 'Fourth grade teacher, Riverbend (sample)', null, d0 - 300, true, dir),
    ('Law enforcement', 'Sample County Sheriff''s Office (made up)', null, d0 - 300, true, dir),
    ('Emergency management', 'Director of Safety and Security', dir, d0 - 300, true, dir),
    ('Parent', 'Parent, Lakeview Middle (sample)', null, d0 - 300, true, dir);
  insert into ss_meetings (year, term, meets_on, status, notice_posted_on, held_on, minutes_approved_on, note, sample, created_by)
    values (yr, 'Fall', d0 - 30, 'Held', d0 - 34, d0 - 30, null, 'Sample data: no such meeting was held', true, dir) returning id into mt;
  insert into ss_meeting_items (meeting, sort, title, session, closed_basis, outcome) values
    (mt, 1, 'Review of the district plan', 'Open', null, 'Reviewed; no changes (sample)'),
    (mt, 2, 'Results of the intruder detection audit', 'Closed', 'Security matters (sample)', 'Corrective plan to be drafted (sample)');
  insert into ss_meetings (year, term, meets_on, status, note, sample, created_by)
    values (yr, 'Spring', d0 + 50, 'Scheduled', 'Sample data', true, dir);

  -- ---------------------------------------------------------------- audits and findings
  insert into ss_audits (kind, title, started_on, kept_at, note, sample, created_by)
    values ('District safety and security audit', 'Three-year audit, this cycle', d0 - 40, 'Safety office (sample)', 'Sample data: no audit was done', true, dir) returning id into au;
  insert into ss_findings (audit, campus, area, summary, found_on, due_on, owner, status, proof, closed_by, closed_on, sample, created_by)
    values (au, null, 'Training', 'Substitute orientation did not cover the standard response terms (sample)', d0 - 35, d0 + 55, dir, 'Closed',
            'Orientation slides updated; sign-in sheets in the safety office (sample)', dir, d0 - 5, true, dir);
  insert into ss_audits (kind, campus, notice_on, report_on, kept_at, note, sample, created_by)
    values ('Intruder detection audit', lms, d0 - 27, d0 - 20, 'Safety office (sample)', 'Sample data: no audit was done', true, dir) returning id into ida;
  insert into ss_findings (audit, campus, area, summary, found_on, due_on, state_finding, owner, staff_trained_on, committee_reviewed_on, sample, created_by)
    values (ida, lms, 'Access control', 'A visitor reached a classroom hallway without being stopped (sample)', d0 - 20, d0 + 40, true, marcus, d0 - 8, null, true, dir);

  -- ---------------------------------------------------------------- coverage, training and people duties
  insert into ss_coverage (campus, year, how, officer_kind, officers, alternative_standard, note, sample, created_by) values
    (rbe, yr, 'Armed officer present', 'School resource officer', 1, null, 'Sample data', true, dir),
    (lms, yr, 'Armed officer present', 'District police officer', 1, null, 'Sample data', true, dir),
    (fhs, yr, 'Good cause exception', null, 0, 'Two trained staff and a camera feed to dispatch (sample data)', 'Sample data', true, dir);
  insert into ss_training_counts (year, as_of, in_scope, trained, kept_at, sample, created_by) values (yr, d0 - 7, 412, 198, 'Training system export (sample)', true, dir);
  insert into ss_people_log (kind, on_day, person, note, sample, created_by) values
    ('Public information officer appointed', d0 - 200, dir, 'Sample data', true, dir),
    ('Public information officer certified', d0 - 150, dir, 'Sample data', true, dir),
    ('Sheriff meeting attended', d0 - 60, dir, 'Sample data: no such meeting was held', true, dir);

  -- ---------------------------------------------------------------- equipment
  insert into ss_equipment (campus, kind, location, tag, installed_on, expires_on, sample, created_by) values
    (rbe, 'Silent panic alert', 'Room 101', 'PA-101', d0 - 200, null, true, spec),
    (rbe, 'Silent panic alert', 'Room 102', 'PA-102', d0 - 200, null, true, spec),
    (rbe, 'AED', 'Front office', 'AED-1', d0 - 400, d0 + 20, true, spec),
    (rbe, 'Bleeding control station', 'Gym', null, d0 - 300, null, true, spec),
    (lms, 'Silent panic alert', 'Room 210', 'PA-210', d0 - 180, null, true, spec),
    (lms, 'Breaching tool', 'Front office, locked cabinet', null, d0 - 100, null, true, spec),
    (lms, 'Ballistic shield', 'Front office, locked cabinet', null, d0 - 100, null, true, spec),
    (fhs, 'Breaching tool', 'Police office', null, d0 - 100, null, true, spec),
    (fhs, 'Opioid antagonist', 'Nurse''s office', null, d0 - 50, d0 + 300, true, spec);
  insert into ss_equipment_tests (equipment, tested_on, passed, note, sample, created_by)
    select e.id, d0 - 14, true, 'Signal reached dispatch (sample)', true, spec from ss_equipment e where e.org_id = t and e.kind = 'Silent panic alert';
  insert into ss_equipment (campus, kind, location, tag, installed_on, sample, created_by)
    values (rbe, 'Radio', 'Front office', 'R-1', d0 - 300, true, spec) returning id into eq;
  def := _ss_open_deficiency(rbe, null, 'Radio, Front office, R-1', 'Equipment test', null, 'Does not work', 'Could not reach the far field. Sample data.', 'Front office');
  update ss_deficiencies set sample = true, reported_by = spec where id = def;
  update ss_deficiency_steps set person = spec where deficiency = def and person is null;
  insert into ss_equipment_tests (equipment, tested_on, passed, note, deficiency, sample, created_by)
    values (eq, d0 - 3, false, 'Could not reach the far field (sample)', def, true, spec);
end $seed$;

-- Phase 9 (0269): the evidence binder. Each line says where a paper is kept; none of these papers exists, and no file is
-- attached. The reports and the public verification sheet are built from the records above when someone opens them.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e3000000-0000-0000-0000-000000000001'; spec uuid := 'e3000000-0000-0000-0000-000000000002';
  maya uuid := 'd1000000-0000-0000-0000-000000000001';
  rbe uuid; fhs uuid; d0 date := _ss_today();
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from ss_evidence where org_id = t) then return; end if;   -- run once
  select location into rbe from org_units where org_id = t and id = 'campus_rbe';
  select location into fhs from org_units where org_id = t and id = 'campus_fhs';
  if rbe is null or fhs is null or not exists (select 1 from people where id = dir) then return; end if;
  if not exists (select 1 from people where id = maya) then maya := spec; end if;
  insert into ss_evidence (campus, topic, requirement, title, dated_on, held_at, confidential, note, sample, created_by) values
    (null, 'Plans, committee and audit', 'plan.review', 'Committee minutes: yearly review of the emergency operations plan (sample)', d0 - 30,
     'Safety office, binder 1, tab 2 (sample)', true, 'Sample data: no such meeting was held', true, dir),
    (null, 'Plans, committee and audit', 'audit.cycle', 'Board agenda item: district safety and security audit results (sample)', d0 - 90,
     'Board records, public file (sample)', false, 'Sample data', true, dir),
    (null, 'People, training and money', 'money.allotment', 'School safety allotment uses, signed by the business office (sample)', d0 - 45,
     'Business office, grants drawer (sample)', true, 'Sample data. The amounts are in Finance, not here.', true, dir),
    (rbe, 'Drills, exercises and events', 'drill.lockdown', 'Lockdown drill sign-in sheet (sample)', d0 - 20,
     'Riverbend front office, drill folder (sample)', true, 'Sample data', true, maya),
    (fhs, 'Buildings, doors and equipment', 'door.maintenance', 'Twice-yearly door maintenance checklist, fall (sample)', d0 - 60,
     'Maintenance shop, Founders High folder (sample)', true, 'Sample data', true, spec);
end $seed$;
