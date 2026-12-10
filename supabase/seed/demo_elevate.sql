-- Demo district: the Elevate Stack, phases 2 and 3. Synthetic only; never run in a real district.
-- Run after demo_campus.sql. Every appraisal, visit, goal and rating here is invented and marked `sample`; no real
-- educator was observed or rated. Shows December of a school year: T-TESS approved and in use, the T-TESS 2 pilot
-- rubric drafted and waiting behind the pilot gate, Riverbend Elementary part-way through its cycle (one teacher with
-- goals, a shared formal visit, a coaching walkthrough and a draft past the district's target; others not started),
-- two more campuses assigned, three instructional priorities, and one closed appraisal from last year.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e1e00000-0000-0000-0000-000000000001'; spec uuid := 'e1e00000-0000-0000-0000-000000000002';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; maya uuid := 'd1000000-0000-0000-0000-000000000001';
  jordan uuid := 'd1000000-0000-0000-0000-000000000004'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; sam uuid := 'd1000000-0000-0000-0000-000000000006';
  ap uuid := 'd2000000-0000-0000-0000-000000000001'; cao uuid := 'd2000000-0000-0000-0000-000000000030';
  fw uuid := 'e1e00000-0000-0000-0000-0000000000f1'; fw2 uuid := 'e1e00000-0000-0000-0000-0000000000f2';
  cy uuid := 'e1e00000-0000-0000-0000-0000000000c2'; cy0 uuid := 'e1e00000-0000-0000-0000-0000000000c1';
  e1 uuid := 'e1e00000-0000-0000-0000-0000000000e1'; e0 uuid := 'e1e00000-0000-0000-0000-0000000000e0'; eid uuid;
  o1 uuid := 'e1e00000-0000-0000-0000-0000000000a1'; o2 uuid := 'e1e00000-0000-0000-0000-0000000000a2'; o3 uuid := 'e1e00000-0000-0000-0000-0000000000a3'; o4 uuid := 'e1e00000-0000-0000-0000-0000000000a4';
  v uuid; p1 uuid; p2 uuid; p3 uuid; l record; d jsonb; m jsonb; i text; f uuid; n int; k int; j int; r record;
  -- visits and conferences happen in school hours, in the district's time
  nw timestamptz := (date_trunc('day', now() at time zone 'America/Chicago') + interval '9 hours 40 minutes') at time zone 'America/Chicago';
  sy int := extract(year from current_date)::int - case when extract(month from current_date) < 7 then 1 else 0 end;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'cao', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('educator_effectiveness', 'elevate', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'elevate') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (dir, 'Imani Okoro', 'Director of Educator Effectiveness', 3, 'imani.okoro@demo.example', true, t), (spec, 'Caleb Nguyen', 'Appraisal Specialist', 2, 'caleb.nguyen@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = dir where org_id = t and id = 'educator_effectiveness';
  insert into role_assignments (person_id, department_id, role, org_id) values (dir, 'educator_effectiveness', 'Director', t), (spec, 'educator_effectiveness', 'Specialist', t) on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'educator_effectiveness' where org_id = t and action like 'elevate.%' and role_min is not null;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('elevate_director', 'Elevate Stack', 'Open Frameworks: T-TESS is approved and sealed; the T-TESS 2 pilot rubric is drafted and cannot be approved without the pilot record. Then open Instruction.', dir, 110, 'elevate', 'Director of Educator Effectiveness', true),
    ('elevate_principal', 'Elevate Stack', 'Open the command center: who you appraise, what is waiting, and a draft visit past the district''s target. Open a teacher to see evidence filed under each dimension.', maya, 111, 'elevate', 'Principal', false),
    ('elevate_teacher', 'Elevate Stack', 'Open My appraisal: your appraiser, the framework version, what is done and what is left, the feedback you were given, and your own evidence and answers.', teacher, 112, 'elevate', 'Teacher', false),
    ('elevate_cao', 'Elevate Stack', 'Open Instruction: where evidence is being gathered, how feedback is moving at each campus, and the district''s instructional priorities. Groups only; no one is ranked.', cao, 113, 'elevate', 'Chief Academic Officer', false)
  on conflict (key) do nothing;
  if exists (select 1 from elv_frameworks where org_id = t) then return; end if;

  -- frameworks: copies of the library, as elevate_framework_adopt makes them
  for l in select * from elv_library where key in ('ttess', 'ttess2-pilot') loop
    f := case l.key when 'ttess' then fw else fw2 end; n := 0;
    insert into elv_frameworks (id, name, short, kind, origin, library_key, version, effective_from, governance, drafted_by, sample)
      values (f, l.name, l.short, 'Teacher', 'State library', l.key, l.version, case l.key when 'ttess' then date '2016-08-01' else make_date(sy, 8, 1) end,
              case l.key when 'ttess' then '{"policy_reference":"DNA(LOCAL) (demo)","board_action":"MIN-2016-06-14 item 9 (demo)"}'::jsonb else '{"policy_reference":"DNA(LOCAL) (demo)","board_action":"Not yet taken to the board (demo)"}'::jsonb end, spec, true);
    insert into elv_framework_levels (framework, rank, name) select f, (x ->> 'rank')::int, x ->> 'name' from jsonb_array_elements(l.levels) x;
    for d in select * from jsonb_array_elements(l.structure) loop
      n := n + 1; k := 0;
      insert into elv_framework_items (framework, kind, code, name, sort) values (f, 'domain', d ->> 'code', d ->> 'name', n);
      for m in select * from jsonb_array_elements(d -> 'dimensions') loop
        k := k + 1; j := 0;
        insert into elv_framework_items (framework, kind, code, parent, name, applies_note, sort) values (f, 'dimension', m ->> 'code', d ->> 'code', m ->> 'name', m ->> 'applies_note', k);
        for i in select * from jsonb_array_elements_text(coalesce(m -> 'indicators', '[]')) loop
          j := j + 1; insert into elv_framework_items (framework, kind, code, parent, name, sort) values (f, 'indicator', (m ->> 'code') || '.' || j, m ->> 'code', i, j);
        end loop;
      end loop;
    end loop;
  end loop;
  update elv_frameworks set status = 'Active', approved_by = dir, approved_at = nw - interval '300 days',
      structure_sha256 = encode(sha256(convert_to(jsonb_build_object('name', name, 'short', short, 'version', version, 'levels', _elv_levels(fw), 'structure', _elv_tree(fw))::text, 'UTF8')), 'hex') where id = fw;

  insert into elv_cycles (id, name, starts, ends, status, created_by) values (cy0, format('%s-%s', sy - 1, right((sy)::text, 2)), make_date(sy - 1, 8, 1), make_date(sy, 6, 15), 'Closed', spec),
    (cy, format('%s-%s', sy, right((sy + 1)::text, 2)), make_date(sy, 8, 1), make_date(sy + 1, 6, 15), 'Open', spec);
  insert into elv_appraisers (person, framework_short, credential, certified_on, expires_on, recorded_by)
  select u.head_person, 'T-TESS', 'T-TESS appraiser certificate (demo)', current_date - 700, null::date, spec from org_units u where u.org_id = t and u.kind = 'campus' and u.head_person is not null
  union all select ap, 'T-TESS', 'T-TESS appraiser certificate (demo)', current_date - 420, null, spec;

  -- this year: Riverbend, then the other campuses
  insert into elv_evaluations (id, cycle, employee, appraiser, framework, campus, role_label, status, assigned_by, sample, created_at) values
    (e1, cy, teacher, maya, fw, 'campus_rbe', 'Teacher', 'In progress', spec, true, nw - interval '110 days');
  insert into elv_evaluations (cycle, employee, appraiser, framework, campus, role_label, status, assigned_by, sample, created_at) values
    (cy, jordan, maya, fw, 'campus_rbe', 'Teacher', 'Assigned', spec, true, nw - interval '110 days'),
    (cy, lena, ap, fw, 'campus_rbe', 'Teacher', 'In progress', spec, true, nw - interval '110 days'),
    (cy, sam, ap, fw, 'campus_rbe', 'Teacher', 'Assigned', spec, true, nw - interval '110 days');
  insert into elv_evaluations (cycle, employee, appraiser, framework, campus, role_label, status, assigned_by, sample, created_at)
  select cy, x.person_id, u.head_person, fw, u.id, 'Teacher', 'Assigned', spec, true, nw - interval '100 days'
    from (select ra.person_id, ra.department_id, row_number() over (partition by ra.department_id order by ra.person_id) rn from role_assignments ra
           where ra.org_id = t and ra.department_id in ('campus_lms', 'campus_fhs') and ra.role = 'Teacher') x
    join org_units u on u.org_id = t and u.id = x.department_id and u.head_person is not null and u.head_person <> x.person_id where x.rn <= 4;
  insert into elv_events (evaluation, kind, detail, by, at) select e.id, 'Assigned', 'Assigned under T-TESS, version 2016 (demo).', spec, e.created_at from elv_evaluations e where e.org_id = t;

  insert into elv_goals (evaluation, kind, statement, measure, status, set_by, agreed_by, agreed_at) values
    (e1, 'Professional growth', 'Plan a check for understanding into every math lesson and act on what it shows the same day. (demo)', 'Lesson plans; evidence from visits', 'Agreed', teacher, maya, nw - interval '95 days'),
    (e1, 'Student growth', 'Students in my two math sections grow from their fall baseline on the district''s chosen measure. (demo)', 'The district''s growth measure for grade 3 math; not yet connected', 'Draft', teacher, null, null);
  insert into elv_conferences (evaluation, kind, scheduled_at, held_at, notes, by) values
    (e1, 'Goal setting', null, nw - interval '95 days', 'Agreed the professional growth goal. The student growth goal waits for the district''s measure. (demo)', maya),
    (e1, 'Post-conference', nw + interval '5 days 6 hours', null, null, maya);

  -- a formal visit, shared, with its evidence and feedback
  insert into elv_observations (id, employee, observer, evaluation, purpose, kind, started_at, minutes, setting, status, in_appraisal, shared_at, sample) values
    (o1, teacher, maya, e1, 'Formal appraisal', 'Formal observation', nw - interval '20 days', 48, 'Grade 3 math: regrouping in subtraction', 'Shared', true, nw - interval '17 days', true),
    (o2, teacher, maya, e1, 'Formative coaching', 'Walkthrough', nw - interval '9 days', 8, 'Grade 3 math: fraction equivalence', 'Shared', false, nw - interval '8 days', true),
    (o3, teacher, maya, e1, 'Formative coaching', 'Walkthrough', nw - interval '7 days', 6, 'Grade 3 science', 'Draft', false, null, true),
    (o4, lena, ap, (select id from elv_evaluations where org_id = t and employee = lena and cycle = cy), 'Formative coaching', 'Informal visit', nw - interval '12 days', 10, 'Grade 2 reading groups', 'Shared', false, nw - interval '11 days', true);
  insert into elv_feedback (observation, observed, shows, matters, working, improve, support, review_plan, review_on) values
    (o1, 'Students subtracted three-digit numbers with regrouping. Three students were asked to explain their steps; two pointed to the place value chart. Four tables finished early and waited. (demo)',
         'Students who were asked could explain regrouping. The check reached three of twenty-two students, so the lesson moved on without knowing where the rest were.',
         'A check that reaches every student tells you the same day who needs the small group tomorrow.',
         'Asking students to explain how, not only to give the answer. The place value chart is being used by students without prompting.',
         'Check every table before moving on, and have the next task ready for tables that finish.',
         'Try whiteboards for a whole-class show of work at the midpoint. Ms. Alvarez in grade 5 does this; I will cover your class for twenty minutes so you can see it.',
         'I will stop by a math lesson for ten minutes and look only at the midpoint check.', current_date + 10),
    (o2, 'Pairs sorted fraction cards into equivalent sets and argued about one-half and two-fourths. Every pair had a recording sheet. (demo)',
         'The whole-class check from the last visit is in place: every pair held up a set at the midpoint.', 'You knew before the bell which three pairs to pull tomorrow.',
         'The midpoint check, and students settling a disagreement with the fraction strips rather than asking you.', null, null, null, null),
    (o3, 'Students were labelling parts of a plant from the textbook diagram. (demo)', null, null, null, null, null, null, null),
    (o4, 'Three reading groups rotated on a timer. The teacher-led group read a decodable text and reread one page for fluency. (demo)', 'Rotations run without the teacher leaving her group.',
         'Protected small-group time is where the reading growth comes from.', 'The timer and the posted rotation chart.', 'The independent group finished in six minutes and had nothing next.', 'A second task card in each independent folder.', 'Next visit to reading groups.', current_date + 14);
  for r in select * from (values
      (o1, 'Direct observation', 'Teacher: "Tell me how you knew to regroup." Student: "There were not enough ones, so I traded a ten." Two of three students asked used the place value chart. (demo)', array['2.5', '2.2'], interval '20 days'),
      (o1, 'Direct observation', 'Four tables finished the practice set by minute 30 and had no next task until minute 41. (demo)', array['2.1', '3.1'], interval '20 days'),
      (o1, 'Student work', 'Six practice sheets collected at the door: four correct throughout, two with the same error in the tens place. (demo)', array['1.2'], interval '20 days'),
      (o2, 'Direct observation', 'At the midpoint every pair held up one equivalent set; the teacher noted three pairs on a clipboard. (demo)', array['2.5'], interval '9 days'),
      (o2, 'Direct observation', 'Two students settled a disagreement about one-half and two-fourths with fraction strips, without asking the teacher. (demo)', array['3.3'], interval '9 days'),
      (o3, 'Direct observation', 'Students copied labels from the textbook diagram onto a worksheet. (demo)', array[]::text[], interval '7 days'),
      (o4, 'Direct observation', 'Teacher-led group reread page 4 twice; the second read was smoother for all four students. (demo)', array['2.4'], interval '12 days')) x(o, src, body, codes, ago) loop
    insert into elv_evidence (employee, evaluation, observation, source, body, noted_at, author, sample)
      select ob.employee, ob.evaluation, ob.id, r.src, r.body, now() - r.ago, ob.observer, true from elv_observations ob where ob.id = r.o returning id into v;
    insert into elv_evidence_tags (evidence, code, tagged_by) select v, c, (select observer from elv_observations where id = r.o) from unnest(r.codes) c;
  end loop;
  insert into elv_evidence (employee, evaluation, source, body, noted_at, author, sample) values
    (teacher, e1, 'Teacher-provided evidence', 'Exit tickets from the week after the formal visit, sorted by error, with the small groups I formed from them. (demo)', nw - interval '13 days', teacher, true) returning id into v;
  insert into elv_evidence_tags (evidence, code, tagged_by) values (v, '1.2', teacher), (v, '2.5', teacher);
  insert into elv_responses (employee, evaluation, observation, body, at) values
    (teacher, e1, o1, 'Thank you. The chart was new that week. I have started the whiteboard check at the midpoint and would like to see Ms. Alvarez''s class. (demo)', nw - interval '16 days');
  insert into elv_events (evaluation, kind, detail, by, at) values
    (e1, 'Goal agreed', 'Plan a check for understanding into every math lesson. (demo)', maya, nw - interval '95 days'), (e1, 'Conference held', 'Goal setting', maya, nw - interval '95 days'),
    (e1, 'Visit shared', 'Formal observation (formal appraisal) shared with the employee.', maya, nw - interval '17 days'), (e1, 'Employee answered', 'The employee answered a visit.', teacher, nw - interval '16 days'),
    (e1, 'Evidence added', 'Teacher-provided evidence added by the employee.', teacher, nw - interval '13 days'), (e1, 'Visit shared', 'Walkthrough (formative coaching) shared with the employee.', maya, nw - interval '8 days');

  -- last year, closed: the record a teacher keeps
  insert into elv_evaluations (id, cycle, employee, appraiser, framework, campus, role_label, status, summative_shared_at, acknowledged_at, closed_at, closed_by, assigned_by, sample, created_at) values
    (e0, cy0, teacher, maya, fw, 'campus_rbe', 'Teacher', 'Closed', make_date(sy, 5, 12), make_date(sy, 5, 14), make_date(sy, 5, 20), maya, spec, true, make_date(sy - 1, 9, 2));
  insert into elv_evidence (employee, evaluation, source, body, noted_at, author, sample) values
    (teacher, e0, 'Conference', 'End of year conference: reviewed the year''s visits, lesson plans, the data binder, the parent contact log and the professional learning record together. (demo)', make_date(sy, 5, 8), maya, true) returning id into v;
  insert into elv_evidence_tags (evidence, code, tagged_by) select v, code, maya from elv_framework_items where framework = fw and kind = 'dimension';
  insert into elv_ratings (evaluation, code, level_rank, rationale, by, at)
  select e0, code, case when code in ('2.2', '3.3', '4.1') then 4 when code = '2.5' then 2 else 3 end, 'From the evidence reviewed at the end of year conference. (demo)', maya, make_date(sy, 5, 10) from elv_framework_items where framework = fw and kind = 'dimension';
  insert into elv_events (evaluation, kind, detail, by, at) values (e0, 'Summative shared', 'The ratings and their reasons were shared with the employee.', maya, make_date(sy, 5, 12)),
    (e0, 'Acknowledged', 'The employee acknowledged receiving the summative. Acknowledging is not agreeing.', teacher, make_date(sy, 5, 14)), (e0, 'Closed', 'Closed.', maya, make_date(sy, 5, 20));

  -- the district's instructional priorities, beside the dimensions they speak to
  insert into elv_priorities (name, description, kind, created_by, sort, sample) values
    ('Every student shows their thinking, every lesson', 'From the district instructional model: a check for understanding that reaches every student, and a response the same day. (demo)', 'Instructional priority', dir, 1, true) returning id into p1;
  insert into elv_priorities (name, description, kind, created_by, sort, sample) values
    ('Adopted materials taught as designed', 'Lessons from the district-adopted materials are internalized and taught at their intended rigor. (demo)', 'Curriculum expectation', dir, 2, true) returning id into p2;
  insert into elv_priorities (name, description, kind, campus, created_by, sort, sample) values
    ('Small-group reading in every K-2 room', 'Riverbend''s campus improvement plan, goal 1. (demo)', 'Campus improvement priority', 'campus_rbe', dir, 3, true) returning id into p3;
  insert into elv_priority_links (priority, framework, code) values (p1, fw, '2.5'), (p1, fw, '1.2'), (p2, fw, '1.1'), (p2, fw, '2.1'), (p3, fw, '2.4');
end $seed$;
