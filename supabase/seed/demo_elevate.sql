-- Demo district: the Elevate Stack, phases 2 to 12. Synthetic only; never run in a real district.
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
    ('elevate_director', 'Elevate Stack', 'Open Calendar: the dates the Texas rules set, counted on each T-TESS appraisal. Then Frameworks: T-TESS is approved and sealed; the T-TESS 2 pilot rubric waits behind the pilot gate.', dir, 110, 'elevate', 'Director of Educator Effectiveness', true),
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

-- Phase 5 (0188): professional growth. A resource library filed under T-TESS dimensions and the district's priorities;
-- an instructional coach assigned to two Riverbend teachers, with a coaching conversation that stays between coach and
-- teacher; the demo teacher's growth plan, with needs taken from the shared formal visit, from her goal and from her
-- coach; and the learning she has recorded. Synthetic only.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  coach uuid := 'e1e00000-0000-0000-0000-000000000003'; dir uuid := 'e1e00000-0000-0000-0000-000000000001'; spec uuid := 'e1e00000-0000-0000-0000-000000000002';
  teacher uuid := 'd0000000-0000-0000-0000-000000000012'; lena uuid := 'd1000000-0000-0000-0000-000000000005'; maya uuid := 'd1000000-0000-0000-0000-000000000001';
  fw uuid := 'e1e00000-0000-0000-0000-0000000000f1'; e1 uuid := 'e1e00000-0000-0000-0000-0000000000e1'; o1 uuid := 'e1e00000-0000-0000-0000-0000000000a1';
  o5 uuid := 'e1e00000-0000-0000-0000-0000000000a5'; pl uuid := 'e1e00000-0000-0000-0000-0000000000b1';
  r1 uuid; r2 uuid; r3 uuid; r4 uuid; r5 uuid; r6 uuid; i1 uuid; i2 uuid; v uuid; g uuid;
  nw timestamptz := (date_trunc('day', now() at time zone 'America/Chicago') + interval '9 hours 40 minutes') at time zone 'America/Chicago';
begin
  perform set_config('k12.org', t::text, true);
  -- visits seeded before 0188 learn which framework they were made under
  update elv_observations o set framework = e.framework from elv_evaluations e where e.id = o.evaluation and o.framework is null and o.org_id = t;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (coach, 'Hollis Grant', 'Instructional Coach', 2, 'hollis.grant@demo.example', true, t) on conflict (id) do nothing;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('elevate_coach', 'Elevate Stack', 'Open Visits: record a coaching conversation for a teacher you coach. It stays between you and the teacher. Then open Growth plan.', coach, 114, 'elevate', 'Instructional Coach', false)
  on conflict (key) do nothing;
  if exists (select 1 from elv_resources where org_id = t) then return; end if;

  insert into elv_resources (title, description, kind, owner, source, url, roles, published_on, review_on, accessibility, licence, created_by, sample) values
    ('Checks for understanding that reach every student', 'Three ways to see every student''s thinking in under two minutes, with practice. (demo)', 'Workshop', spec, 'District curriculum office (demo)', null, '{Teacher}', current_date - 200, current_date + 165, 'Recorded with captions', 'District staff only', spec, true)
    returning id into r1;
  insert into elv_resources (title, description, kind, owner, source, roles, created_by, sample) values
    ('Whiteboards at the midpoint: twenty minutes in a grade 5 math class', 'Watch a colleague run a whole-class show of work at the midpoint, then talk for ten minutes. (demo)', 'Observation of a colleague', maya, 'Riverbend Elementary (demo)', '{Teacher}', spec, true)
    returning id into r2;
  insert into elv_resources (title, description, kind, owner, source, url, roles, published_on, accessibility, licence, created_by, sample) values
    ('Small-group reading routines that run without you', 'Short video series on rotations, task cards and timers for K-2. (demo)', 'Video', spec, 'Regional education service center (demo)', 'https://example.org/demo/small-group-routines', '{Teacher}', current_date - 400, 'Captions and transcripts', 'Free to district staff (demo)', spec, true)
    returning id into r3;
  insert into elv_resources (title, description, kind, owner, source, roles, created_by, sample) values
    ('Looking at student work: a PLC protocol', 'A forty-minute protocol for sorting exit tickets by error and planning tomorrow''s groups. (demo)', 'PLC protocol', spec, 'District curriculum office (demo)', '{Teacher,Instructional Coach}', spec, true)
    returning id into r4;
  insert into elv_resources (title, description, kind, owner, source, roles, review_on, created_by, sample) values
    ('Internalizing a lesson from the adopted materials', 'How to prepare a lesson from the district''s adopted math materials so it is taught at its intended rigor. (demo)', 'Course', spec, 'District curriculum office (demo)', '{Teacher}', current_date - 10, spec, true)
    returning id into r5;
  insert into elv_resources (title, description, kind, owner, source, roles, created_by, sample) values
    ('Coaching cycle: one practice, six weeks', 'A coach and teacher pick one practice, watch it, adjust, and watch again. (demo)', 'Coaching cycle', coach, 'Educator Effectiveness (demo)', '{Teacher}', spec, true)
    returning id into r6;
  insert into elv_resource_links (resource, framework_short, code) values (r1, 'T-TESS', '2.5'), (r1, 'T-TESS', '1.2'), (r3, 'T-TESS', '2.4'), (r3, 'T-TESS', '3.1'), (r4, 'T-TESS', '1.2'), (r4, 'T-TESS', '2.4'),
    (r5, 'T-TESS', '1.1'), (r5, 'T-TESS', '2.1'), (r6, 'T-TESS', '4.3');
  insert into elv_resource_priorities (resource, priority) select r2, id from elv_priorities where org_id = t and name like 'Every student shows their thinking%';
  insert into elv_resource_priorities (resource, priority) select r5, id from elv_priorities where org_id = t and name like 'Adopted materials%';

  -- the coach, and a coaching conversation that stays between coach and teacher
  insert into elv_coaches (coach, employee, starts, focus, assigned_by) values (coach, teacher, current_date - 40, 'Midpoint checks in math (demo)', spec), (coach, lena, current_date - 40, 'Small-group reading routines (demo)', spec);
  insert into elv_observations (id, employee, observer, evaluation, framework, purpose, kind, started_at, minutes, setting, status, in_appraisal, shared_at, sample) values
    (o5, teacher, coach, null, fw, 'Formative coaching', 'Coaching conversation', nw - interval '5 days', 25, 'Planning period: two weeks of exit tickets', 'Shared', false, nw - interval '5 days', true);
  insert into elv_feedback (observation, observed, shows, working, improve, support, review_plan) values
    (o5, 'We sorted two weeks of exit tickets by error. Regrouping in the tens place was the most common, from the same two tables. (demo)', 'The midpoint check is catching who is lost; the same students need a different first explanation.',
         'You sort the tickets the same day and change tomorrow''s groups.', 'Try a second model with base-ten blocks for the two tables before the practice set.', 'I will co-teach the first ten minutes on Thursday.', 'We look at Friday''s tickets together.');
  insert into elv_evidence (employee, evaluation, observation, source, body, noted_at, author, sample)
    values (teacher, null, o5, 'Student work', 'Exit tickets, two weeks: eleven of twenty-two show the tens-place error at least once; nine of those eleven sit at two tables. (demo)', nw - interval '5 days', coach, true) returning id into v;
  insert into elv_evidence_tags (evidence, code, tagged_by) values (v, '2.5', coach), (v, '1.2', coach);

  -- the teacher's growth plan
  insert into elv_plans (id, employee, opened_at, sample) values (pl, teacher, nw - interval '16 days', true);
  insert into elv_plan_items (plan, need, came_from, observation, framework, code, action, resource, due_on, status, reflection, added_by, updated_by, sample, created_at)
    values (pl, 'Check every table at the midpoint before moving on. (demo)', 'Feedback on a visit', o1, fw, '2.5', 'Whiteboards at the midpoint every math lesson for three weeks.', r2, current_date + 10, 'In progress',
            'The whiteboards showed me the same two tables every day. That is where the small group starts now.', teacher, teacher, true, nw - interval '16 days') returning id into i1;
  select id into g from elv_goals where evaluation = e1 and kind = 'Professional growth' limit 1;
  insert into elv_plan_items (plan, need, came_from, goal, framework, code, action, resource, due_on, status, added_by, updated_by, sample, created_at)
    values (pl, 'Plan the check for understanding before the lesson, not during it. (demo)', 'A goal', g, fw, '1.2', 'Write the midpoint question into each lesson plan on Sunday.', r4, current_date + 21, 'Planned', maya, maya, true, nw - interval '14 days') returning id into i2;
  insert into elv_plan_items (plan, need, came_from, observation, framework, code, action, due_on, status, added_by, updated_by, sample, created_at)
    values (pl, 'A second first explanation, with blocks, for the students the first one did not reach. (demo)', 'Feedback on a visit', o5, fw, '2.4', 'Co-teach the first ten minutes on Thursday with the coach.', current_date + 3, 'Planned', coach, coach, true, nw - interval '5 days');
  insert into elv_learning (employee, resource, title, kind, on_date, hours, plan_item, note, recorded_by, sample) values
    (teacher, r1, 'Checks for understanding that reach every student', 'Attended', current_date - 12, 3, i1, 'Campus professional learning day. (demo)', teacher, true),
    (teacher, r2, 'Whiteboards at the midpoint: twenty minutes in a grade 5 math class', 'Attended', current_date - 9, 0.5, i1, null, teacher, true),
    (teacher, null, 'Regional math academy, session 2', 'Completed', current_date - 60, 6, null, 'Recorded from the academy''s sign-in sheet. (demo)', spec, true),
    (lena, r3, 'Small-group reading routines that run without you', 'Completed', current_date - 20, 2, null, null, lena, true);

end $seed$;

-- Phases 4 to 12 (0191 to 0198): the day each cycle's appraisal calendar was given to teachers, T-TESS
-- orientation for the teachers new to it, an approved growth measure with results and last year's student performance,
-- an open calibration set with one attempt, and last year's closed appraisal classified under SD3575-05. Synthetic only.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  dir uuid := 'e1e00000-0000-0000-0000-000000000001'; spec uuid := 'e1e00000-0000-0000-0000-000000000002';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; ap uuid := 'd2000000-0000-0000-0000-000000000001';
  fw uuid := 'e1e00000-0000-0000-0000-0000000000f1';
  cy uuid := 'e1e00000-0000-0000-0000-0000000000c2'; cy0 uuid := 'e1e00000-0000-0000-0000-0000000000c1';
  e1 uuid := 'e1e00000-0000-0000-0000-0000000000e1'; e0 uuid := 'e1e00000-0000-0000-0000-0000000000e0';
  nw timestamptz := (date_trunc('day', now() at time zone 'America/Chicago') + interval '9 hours 40 minutes') at time zone 'America/Chicago';
  sy int := extract(year from current_date)::int - case when extract(month from current_date) < 7 then 1 else 0 end;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from elv_growth_measures where org_id = t) or not exists (select 1 from elv_evaluations where id = e0) then return; end if;

  -- phases 4 to 12 (0191 to 0198): each cycle's calendar, orientations, a growth measure, student performance, a
  -- calibration set, and last year's closed appraisal classified under SD3575-05
  -- dates are counted on the instructional calendar Student Records keeps (demo_sis); Elevate records only when its
  -- appraisal calendar was given to teachers
  update elv_cycles set calendar_given_on = make_date(sy - 1, 8, 26) where id = cy0;
  update elv_cycles set calendar_given_on = make_date(sy, 8, 25) where id = cy;
  insert into elv_orientations (employee, framework_short, held_on, how, note, recorded_by)
  select e.employee, 'T-TESS', make_date(sy, 8, 20), 'Face to face', 'New-teacher orientation week. (demo)', spec from elv_evaluations e
   where e.org_id = t and e.cycle = cy and not exists (select 1 from elv_evaluations x where x.org_id = t and x.employee = e.employee and x.cycle = cy0);
  insert into elv_growth_measures (id, name, kind, method, expected, source, applies_to, for_kind, status, drafted_by, approved_by, approved_at, sample) values
    ('e1e00000-0000-0000-0000-0000000000d1', 'Grade-level unit assessments (demo)', 'District assessment', 'A pre-test and a post-test on each unit; growth is the change in band between them.',
     'A gain of at least one band from pre-test to post-test.', 'District assessment platform export (demo)', 'Grades 3 to 5, mathematics and reading', 'Teacher', 'Active', spec, dir, nw - interval '300 days', true);
  insert into elv_growth_results (evaluation, measure, students, met, period, note, entered_by, entered_at, sample) values
    (e0, 'e1e00000-0000-0000-0000-0000000000d1', 22, 15, 'Last school year, units 1 to 8', null, maya, make_date(sy, 5, 9), true),
    (e1, 'e1e00000-0000-0000-0000-0000000000d1', 24, 14, 'Fall units 1 to 3', 'Entered from the platform export after unit 3. (demo)', maya, nw - interval '6 days', true);
  insert into elv_ratings (evaluation, code, level_rank, rationale, by, at) values
    (e0, 'SP', 3, 'Fifteen of twenty-two students met the unit growth target across the year. (demo)', maya, make_date(sy, 5, 10));
  insert into elv_calibration_sets (framework, name, description, codes, expert, expert_ratings, expert_reasons, expert_at, status, created_by, opened_by, opened_at, sample) values
    (fw, 'Grade 4 fractions lesson (demo recording)', 'A twenty-minute recorded lesson on equivalent fractions, with the lesson plan. Rate what you see on questioning and checks for understanding.',
     array['2.4', '2.5'], maya, '{"2.4":3,"2.5":3}'::jsonb,
     '{"2.4":"Most questions asked for recall; two asked students to justify an answer, and the teacher followed one up. (demo)","2.5":"A whiteboard check at the midpoint reached every student, and the teacher regrouped two pairs from it. (demo)"}'::jsonb,
     nw - interval '30 days', 'Open', spec, dir, nw - interval '28 days', true);
  insert into elv_calibration_attempts (set, person, ratings, at)
  select s.id, ap, '{"2.4":3,"2.5":2}'::jsonb, nw - interval '20 days' from elv_calibration_sets s where s.org_id = t and s.expert = maya;
  perform _elv_classify(e0);
end $seed$;

-- 0201 and 0202: files and voice notes on visits, and a login for each part a person plays in Elevate.
-- Sample files carry no bytes (a seed cannot write to storage); the screen says so instead of opening them.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  spec uuid := 'e1e00000-0000-0000-0000-000000000002'; ap uuid := 'd2000000-0000-0000-0000-000000000001';
  maya uuid := 'd1000000-0000-0000-0000-000000000001'; coach uuid := 'e1e00000-0000-0000-0000-000000000003';
  o1 uuid := 'e1e00000-0000-0000-0000-0000000000a1'; o3 uuid := 'e1e00000-0000-0000-0000-0000000000a3'; o5 uuid := 'e1e00000-0000-0000-0000-0000000000a5';
  nw timestamptz := (date_trunc('day', now() at time zone 'America/Chicago') + interval '9 hours 40 minutes') at time zone 'America/Chicago';
  p text := t::text || '/';
begin
  perform set_config('k12.org', t::text, true);
  if not exists (select 1 from elv_observations where id = o1) then return; end if;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('elevate_appraiser', 'Elevate Stack', 'Open Overview: your queue of appraisal steps, most pressing first. You appraise two teachers and lead no campus, so you see only what an appraiser needs.', ap, 115, 'elevate', 'Assistant Principal', false),
    ('elevate_specialist', 'Elevate Stack', 'Open Overview: the cycle in counts and dates. The office tracks each appraisal''s stage and dates, not its content (Educ. Code 21.355).', spec, 116, 'elevate', 'Appraisal Specialist', false)
  on conflict (key) do nothing;
  if exists (select 1 from elv_visit_files where org_id = t) then return; end if;
  insert into elv_visit_files (observation, kind, name, path, sha256, mime, bytes, seconds, transcript, transcript_by, added_by, added_at, sample) values
    (o1, 'Attachment', 'Lesson plan, regrouping in subtraction (sample).pdf', p || o1 || '/' || repeat('1', 64) || '.pdf', repeat('1', 64), 'application/pdf', 184320, null, null, null, maya, nw - interval '20 days', true),
    (o1, 'Voice note', 'Voice note after the observation (sample)', p || o1 || '/' || repeat('2', 64) || '.webm', repeat('2', 64), 'audio/webm', 412000, 68,
     'Strong opening: base-ten blocks out before the first problem. At minute twenty the two back tables were still borrowing from the hundreds. Ask about a midpoint check at the post-conference. (demo)', 'observer', maya, nw - interval '20 days', true),
    (o3, 'Voice note', 'Walkthrough, grade 3 science (sample)', p || o3 || '/' || repeat('3', 64) || '.webm', repeat('3', 64), 'audio/webm', 160000, 31, null, null, maya, nw - interval '7 days', true),
    (o5, 'Attachment', 'Exit tickets sorted by error (sample).jpg', p || o5 || '/' || repeat('4', 64) || '.jpg', repeat('4', 64), 'image/jpeg', 96000, null, null, null, coach, nw - interval '5 days', true);
end $seed$;
