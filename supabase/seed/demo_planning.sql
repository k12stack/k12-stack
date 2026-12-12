-- Demo district: the Planning and Funding Stack (synthetic; never run in a real district). Phase 2 (0214).
-- Everything here is sample data and is marked so: sample = true on every plan and priority, "(demo)" in no title,
-- because the screens show a "Sample data" label instead. Run after demo.sql and demo_campus.sql.
-- A district plan, approved and sealed, and Riverbend Elementary's campus plan, submitted and waiting for approval.
-- The reading strategy is the one in the owner's directive: 58% to 70%, $120,000 from three sources.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'df000000-0000-0000-0000-000000000001';
  spec uuid := 'df000000-0000-0000-0000-000000000002';
  fed uuid := 'df000000-0000-0000-0000-000000000003';
  prin uuid; teacher uuid; ap uuid; yr text; fy int; d0 date;
  p1 uuid; p2 uuid; p3 uuid; dplan uuid; cplan uuid; g uuid; g2 uuid; o uuid; s uuid; dg_read uuid;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values
    ('improvement_planning', 'Planning and Accountability', 'department', 'cfo', t), ('federal_programs', 'Federal Programs', 'department', 'cfo', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('improvement_planning', 'planning', t), ('federal_programs', 'federal_programs', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'planning'), (t, 'federal_programs') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Imani Brooks', 'Director of Planning and Accountability', 3, 'imani.brooks@demo.example', true, t),
    (spec, 'Theo Vance', 'Planning Specialist', 2, 'theo.vance@demo.example', true, t),
    (fed, 'Rosa Delgado', 'Director of Federal Programs', 3, 'rosa.delgado@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'improvement_planning' and head_person is null;
  update org_units set head_person = fed where org_id = t and id = 'federal_programs' and head_person is null;
  insert into role_assignments (person_id, department_id, role, org_id) values
    (dir, 'improvement_planning', 'Director', t), (spec, 'improvement_planning', 'Specialist', t), (fed, 'federal_programs', 'Director', t)
  on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'improvement_planning' where org_id = t and action like 'planning.%' and role_min is not null;

  select head_person into prin from org_units where org_id = t and id = 'campus_rbe';
  select person_id into teacher from role_assignments where org_id = t and department_id = 'campus_rbe' and role = 'Teacher' order by person_id limit 1;
  select person_id into ap from role_assignments where org_id = t and department_id = 'campus_rbe' and role = 'Assistant Principal' limit 1;

  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('planning_director', 'Planning and Funding Stack', 'Open the overview: one plan is waiting for your approval. Open it, read what is still missing, then approve or return it.', dir, 110, 'planning_funding', 'Director of Planning and Accountability', true),
    ('planning_specialist', 'Planning and Funding Stack', 'Record a measurement on the district reading objective, then open Funding to see the money planned behind it.', spec, 111, 'planning_funding', 'Planning Specialist', false)
  on conflict (key) do nothing;
  if prin is not null then
    insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
      ('planning_principal', 'Planning and Funding Stack', 'Your campus plan was submitted. You see your own campus and the approved district plan, and nothing of another campus.', prin, 112, 'planning_funding', 'Principal', false)
    on conflict (key) do nothing;
  end if;
  if exists (select 1 from pf_plans where org_id = t) then return; end if;   -- run once

  d0 := current_date;
  yr := to_char(d0 - interval '7 months', 'YYYY') || '-' || to_char(d0 + interval '5 months', 'YY');
  fy := extract(year from d0 + interval '5 months')::int;
  teacher := coalesce(teacher, spec); ap := coalesce(ap, spec);

  insert into pf_priorities (name, description, sort, sample, created_by) values ('Early literacy', 'Every child reads on grade level by the end of grade 3.', 1, true, dir) returning id into p1;
  insert into pf_priorities (name, description, sort, sample, created_by) values ('Every day counts', 'Students are in school and engaged every day.', 2, true, dir) returning id into p2;
  insert into pf_priorities (name, description, sort, sample, created_by) values ('Ready for what comes next', 'Graduates are ready for college, a career or military service.', 3, true, dir) returning id into p3;

  -- ---------------------------------------------------------------- the district plan (approved)
  insert into pf_plans (kind, unit, school_year, title, owner, drafted_by, sample) values ('District', null, yr, 'District improvement plan, ' || yr, dir, spec, true) returning id into dplan;
  insert into pf_needs (plan, category, kind, statement, data_source, root_cause, priority, addresses, created_by) values
    (dplan, 'Student achievement', 'Need', 'Grade 3 reading at Meets or above is 58 percent districtwide, and 41 percent for students who are economically disadvantaged.', 'State assessment results, spring (sample data)', 'Small-group intervention time is uneven across campuses.', true, '{TEC-11.252-a-1}', spec),
    (dplan, 'Attendance', 'Need', 'Attendance fell to 93.1 percent; grade 9 is lowest at 90.4 percent.', 'Attendance report, prior year (sample data)', 'Absences are followed up late, after the fifth day.', true, '{TEC-11.252-a-1}', spec),
    (dplan, 'Staffing', 'Strength', 'Ninety-four percent of teachers returned this year.', 'Human Resource staffing report (sample data)', null, false, '{}', spec),
    (dplan, 'Stakeholder feedback', 'Need', 'Parents ask for clearer information about course choices before grade 9.', 'Parent survey, 412 responses (sample data)', null, false, '{TEC-11.252-a-1}', spec);
  insert into pf_goals (plan, priority, title, description, required_for_campuses, seq, created_by) values (dplan, p1, 'Every student reads on grade level', 'Close the grade 3 reading gap in three years.', true, 1, spec) returning id into g;
  dg_read := g;
  insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by)
    values (g, 'Raise grade 3 reading at Meets or above from 58 percent to 70 percent.', 'State reading assessment, percent at Meets or above', 'All grade 3 students', '%', 58, 70, d0 - 120, d0 + 180, spec, '{TEC-11.252-a-2}', 1, spec) returning id into o;
  insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by)
    values (o, 'Daily small-group reading intervention in kindergarten to grade 3, taught by trained interventionists.', spec, 'Curriculum and Instruction', d0 - 110, d0 + 170, 'Under way', 'Every six weeks, at the campus data meeting', 'Benchmark results at the start, middle and end of year', '{TEC-11.252-a-3,TEC-11.252-a-6,TEC-11.252-a-7,TEC-11.252-a-8}', 1, spec) returning id into s;
  insert into pf_funding (strategy, source, account, grant_ref, fiscal_year, planned, note, entered_by) values
    (s, 'General Fund', (select id from records where org_id = t and kind = 'account_code' and key = 'INSTR'), null, fy, 85000, 'Interventionist stipends and materials', spec),
    (s, 'Title I, Part A', null, null, fy, 25000, 'Supplemental materials at Title I campuses', spec),
    (s, 'Title II, Part A', null, null, fy, 10000, 'Interventionist training', spec);
  insert into pf_actions (strategy, title, owner, due_on, status, done_at, done_by, note, created_by) values
    (s, 'Train interventionists on the adopted reading materials', spec, d0 - 80, 'Done', now() - interval '82 days', spec, 'Two sessions, 31 staff', spec),
    (s, 'Schedule a 30-minute intervention block at every elementary campus', ap, d0 - 20, 'Open', null, null, null, spec),
    (s, 'Share middle-of-year benchmark results with principals', spec, d0 + 21, 'Open', null, null, null, spec);
  insert into pf_measurements (objective, on_date, value, note, entered_by) values (o, d0 - 100, 58, 'Beginning-of-year benchmark (sample data)', spec), (o, d0 - 20, 64, 'Middle-of-year benchmark (sample data)', spec);
  insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by)
    values (o, 'A summer reading program for students entering grades 1 to 3 who are below benchmark.', dir, 'Curriculum and Instruction', d0 + 150, d0 + 200, 'Not started', 'Weekly during the program', 'Entry and exit screening', '{TEC-11.252-a-3}', 2, spec);

  insert into pf_goals (plan, priority, title, description, required_for_campuses, seq, created_by) values (dplan, p2, 'Students are in school every day', null, false, 2, spec) returning id into g;
  insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by)
    values (g, 'Raise the district attendance rate from 93.1 percent to 95 percent.', 'Attendance rate, year to date', 'All students', '%', 93.1, 95, d0 - 120, d0 + 180, dir, '{TEC-11.252-a-2}', 1, spec) returning id into o;
  insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by)
    values (o, 'Call home on the second absence, and meet with the family on the fifth.', dir, 'Student Services', d0 - 110, d0 + 170, 'Under way', 'Monthly', 'Attendance rate by campus and grade', '{TEC-11.252-a-3,TEC-11.252-a-6,TEC-11.252-a-7,TEC-11.252-a-8}', 1, spec) returning id into s;
  insert into pf_funding (strategy, source, account, fiscal_year, planned, note, entered_by) values (s, 'General Fund', null, fy, 18000, 'Attendance liaison hours', spec);
  insert into pf_measurements (objective, on_date, value, note, entered_by) values (o, d0 - 95, 93.1, 'Prior-year rate (sample data)', spec), (o, d0 - 75, 93.3, 'First six weeks (sample data)', spec);

  insert into pf_goals (plan, priority, title, description, required_for_campuses, seq, created_by) values (dplan, p3, 'Families know their choices', null, false, 3, spec) returning id into g;
  insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by)
    values (g, 'Raise the share of grade 8 families who attend a course-planning night from 35 percent to 60 percent.', 'Sign-in sheets against grade 8 enrollment', 'Grade 8 families', '%', 35, 60, d0 - 120, d0 + 120, dir, '{TEC-11.252-a-2}', 1, spec) returning id into o;
  insert into pf_strategies (objective, description, owner, department, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by)
    values (o, 'Hold a course-planning night at each middle school with counselors, covering admissions and financial aid.', dir, 'Student Services', d0 - 30, d0 + 100, 'Not started', 'After each event', 'Attendance and a short exit survey', '{TEC-11.252-a-4,TEC-11.252-a-6}', 1, spec);

  update pf_plans set status = 'Approved', submitted_by = spec, submitted_at = now() - interval '96 days', approved_by = dir, approved_at = now() - interval '94 days',
         board_action = 'Performance objectives approved 7-0 (sample data)', board_action_on = d0 - 90,
         content_sha256 = encode(sha256(convert_to(jsonb_build_object('kind', kind, 'unit', unit, 'school_year', school_year, 'title', title, 'version', version, 'content', _pf_tree(id))::text, 'UTF8')), 'hex')
   where id = dplan;

  -- ---------------------------------------------------------------- Riverbend Elementary (submitted, waiting for approval)
  if prin is null then return; end if;
  insert into pf_plans (kind, unit, school_year, title, owner, drafted_by, sample) values ('Campus', 'campus_rbe', yr, 'Riverbend Elementary campus improvement plan, ' || yr, prin, prin, true) returning id into cplan;
  insert into pf_needs (plan, category, kind, statement, data_source, root_cause, priority, addresses, created_by) values
    (cplan, 'Student achievement', 'Need', 'Grade 3 reading at Meets or above is 52 percent, six points under the district.', 'State assessment results, spring (sample data)', 'Two grade 3 sections had long-term substitutes last year.', true, '{TEC-11.253-d-1}', prin),
    (cplan, 'Stakeholder feedback', 'Strength', 'Eighty-eight percent of families say they feel welcome at school.', 'Family survey, 143 responses (sample data)', null, false, '{}', prin);
  insert into pf_goals (plan, priority, supports, title, seq, created_by) values (cplan, p1, dg_read, 'Riverbend readers', 1, prin) returning id into g2;
  insert into pf_objectives (goal, statement, measure, population, unit, baseline, target, starts_on, due_on, owner, addresses, seq, created_by)
    values (g2, 'Raise grade 3 reading at Meets or above from 52 percent to 64 percent.', 'State reading assessment, percent at Meets or above', 'Grade 3 students at Riverbend', '%', 52, 64, d0 - 100, d0 + 180, prin, '{TEC-11.253-d-2}', 1, prin) returning id into o;
  insert into pf_strategies (objective, description, owner, starts_on, ends_on, status, monitoring, formative, addresses, seq, created_by)
    values (o, 'A 30-minute intervention block every day in grades 1 to 3, grouped by benchmark results.', ap, d0 - 90, d0 + 170, 'Under way', 'Every six weeks', 'Benchmark results', '{TEC-11.253-d-3,TEC-11.253-d-5,TEC-11.253-d-6,TEC-11.253-d-7}', 1, prin) returning id into s;
  insert into pf_funding (strategy, source, account, fiscal_year, planned, note, entered_by) values
    (s, 'General Fund', (select id from records where org_id = t and kind = 'account_code' and key = 'INSTR'), fy, 14000, 'Leveled readers', prin), (s, 'Title I, Part A', null, fy, 9000, 'Tutoring hours', prin);
  insert into pf_actions (strategy, title, owner, due_on, created_by) values (s, 'Regroup students after the middle-of-year benchmark', teacher, d0 + 10, prin), (s, 'Order leveled readers for grade 2', ap, d0 - 5, prin);
  insert into pf_measurements (objective, on_date, value, note, entered_by) values (o, d0 - 95, 52, 'Beginning-of-year benchmark (sample data)', prin);
  insert into pf_strategies (objective, description, owner, starts_on, ends_on, monitoring, formative, addresses, seq, created_by)
    values (o, 'Family reading nights each nine weeks, with books to take home.', prin, d0 - 60, d0 + 160, 'After each event', 'Attendance and books checked out', '{TEC-11.253-d-9}', 2, prin);
  update pf_plans set status = 'Submitted', submitted_by = prin, submitted_at = now() - interval '2 days' where id = cplan;
end $seed$;

-- Phase 3 (0215): review windows, one filed review and one in draft. A block of its own, guarded on its own rows, so a
-- demo district that already has the plans gets the reviews added.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'df000000-0000-0000-0000-000000000001';
  spec uuid := 'df000000-0000-0000-0000-000000000002';
  d0 date := current_date; yr text; w1 uuid; o record; n int := 0;
begin
  perform set_config('k12.org', t::text, true);
  update authority_rules set department = 'improvement_planning' where org_id = t and action like 'planning.%' and role_min is not null and department is null;
  if exists (select 1 from pf_review_windows where org_id = t) or not exists (select 1 from pf_plans where org_id = t and kind = 'District' and status = 'Approved') then return; end if;
  select school_year into yr from pf_plans where org_id = t and kind = 'District' and status = 'Approved' order by school_year desc limit 1;
  insert into pf_review_windows (school_year, name, kind, opens_on, due_on, sample, created_by) values (yr, 'Fall formative review', 'Formative', d0 - 12, d0 + 9, true, dir) returning id into w1;
  insert into pf_review_windows (school_year, name, kind, opens_on, due_on, sample, created_by) values
    (yr, 'Spring formative review', 'Formative', d0 + 75, d0 + 96, true, dir), (yr, 'Summative review', 'Summative', d0 + 170, d0 + 190, true, dir);
  for o in select ob.*, (select value from pf_measurements m where m.objective = ob.id order by on_date desc, created_at desc limit 1) latest,
                  (select on_date from pf_measurements m where m.objective = ob.id order by on_date desc, created_at desc limit 1) latest_on
             from pf_objectives ob join pf_goals g on g.id = ob.goal join pf_plans p on p.id = g.plan
            where p.org_id = t and p.kind = 'District' and p.status = 'Approved' and p.school_year = yr order by g.seq, ob.seq limit 2 loop
    n := n + 1;
    insert into pf_reviews (objective, review_window, status, expected, actual, actual_on, implementation, evidence, obstacles, corrective, changes, next_review_on, reviewer, filed_at)
    values (o.id, w1, case when n = 1 then 'Filed' else 'Draft' end, _pf_expected(o.baseline, o.target, o.starts_on, o.due_on, d0), o.latest, o.latest_on, 'Under way',
      case when n = 1 then 'Middle-of-year benchmark report, all elementary campuses (sample data)' else 'Six-weeks attendance report (sample data)' end,
      case when n = 1 then 'Two campuses started the intervention block three weeks late.' else 'Family meetings on the fifth absence are not happening at two campuses.' end,
      case when n = 1 then 'Both campuses now have the block on the master schedule.' end, null, d0 + 75, spec, case when n = 1 then now() - interval '3 days' end);
  end loop;
end $seed$;

-- Phase 4a (0220): the Riverbend campus-level committee and the district-level committee. Its own guarded block.
-- Parents, community members and business representatives are invented names with no contact details.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'df000000-0000-0000-0000-000000000001'; spec uuid := 'df000000-0000-0000-0000-000000000002';
  d0 date := current_date; yr text; prin uuid; c uuid; dc uuid; m1 uuid; m2 uuid; cplan uuid; r record; n int := 0;
begin
  perform set_config('k12.org', t::text, true);
  update authority_rules set department = 'improvement_planning' where org_id = t and action like 'planning.%' and role_min is not null and department is null;
  if exists (select 1 from pf_committees where org_id = t) or not exists (select 1 from pf_plans where org_id = t and kind = 'Campus' and unit = 'campus_rbe') then return; end if;
  select school_year, id into yr, cplan from pf_plans where org_id = t and kind = 'Campus' and unit = 'campus_rbe' and status <> 'Superseded' order by version desc limit 1;
  select head_person into prin from org_units where org_id = t and id = 'campus_rbe';
  insert into pf_committees (kind, unit, school_year, name, report_received_on, sample, created_by)
    values ('Campus', 'campus_rbe', yr, 'Riverbend Elementary campus-level committee', d0 - 75, true, prin) returning id into c;
  for r in select ra.person_id, ra.role, p.full_name from role_assignments ra join people p on p.id = ra.person_id
            where ra.org_id = t and ra.department_id = 'campus_rbe' and ra.role in ('Teacher', 'Counselor', 'Assistant Principal') order by (ra.role = 'Teacher') desc, p.full_name limit 5 loop
    n := n + 1;
    insert into pf_committee_members (committee, person, member_name, seat, elected, special_education, starts_on, added_by)
      values (c, r.person_id, r.full_name, case when r.role = 'Teacher' then 'Classroom teacher' else 'Campus professional staff' end, true, n = 2, d0 - 110, prin);
  end loop;
  insert into pf_committee_members (committee, person, member_name, seat, starts_on, added_by) values (c, spec, 'Theo Vance', 'District professional staff', d0 - 110, prin);
  insert into pf_committee_members (committee, member_name, seat, lives_in_district, adult, starts_on, added_by) values
    (c, 'Marisol Peña (sample)', 'Parent', null, null, d0 - 110, prin), (c, 'Darnell Brooks (sample)', 'Parent', null, null, d0 - 110, prin),
    (c, 'Helen Tran (sample)', 'Community member', true, true, d0 - 110, prin), (c, 'Oscar Ruiz (sample)', 'Community member', null, null, d0 - 40, prin),
    (c, 'Gulf Coast Credit Union, Priya Shah (sample)', 'Business representative', null, null, d0 - 110, prin);
  insert into pf_meetings (committee, held_on, starts_at, place, kind, agenda, minutes, status, public_notice, recorded_by, recorded_at, created_by)
    values (c, d0 - 60, '17:30', 'Riverbend library', 'Public meeting on performance', 'The campus rating; performance objectives for the year',
            'The principal presented the campus rating and the three performance objectives. Eleven families attended. Questions about the reading block were answered. (sample data)',
            'Held', 'Posted on the campus website and sent home in backpacks two weeks before', prin, now() - interval '59 days', prin) returning id into m1;
  insert into pf_meetings (committee, held_on, starts_at, place, kind, agenda, minutes, status, recorded_by, recorded_at, created_by)
    values (c, d0 - 18, '16:00', 'Riverbend library', 'Regular', 'Draft campus improvement plan; staff development',
            'Reviewed the draft plan goal by goal. Approved the staff development portions 9-0. Asked for a family reading night each nine weeks. (sample data)', 'Held', prin, now() - interval '17 days', prin) returning id into m2;
  insert into pf_meetings (committee, held_on, starts_at, place, kind, agenda, created_by) values (c, d0 + 24, '16:00', 'Riverbend library', 'Regular', 'Fall formative review results', prin);
  insert into pf_meeting_attendance (meeting, member, present) select m1, id, true from pf_committee_members where committee = c and starts_on <= d0 - 60;
  insert into pf_meeting_attendance (meeting, member, present) select m2, id, seat <> 'Business representative' from pf_committee_members where committee = c and starts_on <= d0 - 18;
  insert into pf_committee_actions (meeting, plan, kind, detail, recorded_by) values
    (m2, cplan, 'Reviewed the plan', 'Goal by goal', prin), (m2, cplan, 'Approved the staff development portions of the plan', '9-0', prin),
    (m2, cplan, 'Recommendation', 'A family reading night each nine weeks', prin);
  insert into pf_committees (kind, unit, school_year, name, sample, created_by) values ('District', null, yr, 'District-level committee', true, dir) returning id into dc;
  insert into pf_committee_members (committee, person, member_name, seat, starts_on, added_by) values (dc, spec, 'Theo Vance', 'District professional staff', d0 - 110, dir);
  insert into pf_meetings (committee, held_on, starts_at, place, kind, agenda, created_by) values (dc, d0 + 12, '17:30', 'Administration building', 'Public meeting on performance', 'The district performance report; district performance objectives', dir);
end $seed$;
