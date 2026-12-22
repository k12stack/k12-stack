-- Demo district: progress notices for the Teaching and Learning screens on the phone (0293). Synthetic only; never run
-- in a real district. Run after demo_learning.sql and demo_sis.sql. The demo's one notice is at Founders High, so the
-- demo Teacher and Principal at Riverbend Elementary had none to work on: this adds a three-week notice sent three
-- weeks ago to a parent of a Grade 3 math student and not signed yet (overdue; the student still needs this period's
-- notice), and a 12-week notice for another Riverbend student, sent and waiting. Both are made up. Safe to run again.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  t3 uuid := 'd0000000-0000-0000-0000-000000000012';   -- Demo Teacher, Grade 3 (RBE)
  prin uuid := 'd1000000-0000-0000-0000-000000000001'; -- Riverbend's principal
  rbe uuid; math3 uuid; kid uuid; kid12 uuid; nextno int;
begin
  perform set_config('k12.org', t::text, true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select k.id into math3 from classes k join courses co on co.id = k.course
   where k.org_id = t and co.code = 'DEMO-MATH3' and k.campus = rbe order by k.name limit 1;
  if rbe is null or math3 is null or exists (select 1 from progress_notices where org_id = t and campus = rbe) then
    perform set_config('k12.org', '', true);
    return;
  end if;
  -- the Grade 3 math student with the lowest average the demo has (below 70), and another student in the class
  select e.student into kid from class_enrollments e join students s on s.id = e.student
   where e.class = math3 and s.local_id = 'DEMO-S1087' limit 1;
  select e.student into kid12 from class_enrollments e join students s on s.id = e.student
   where e.class = math3 and e.student is distinct from kid order by s.last_name, s.first_name limit 1;
  if kid is null or kid12 is null then
    perform set_config('k12.org', '', true);
    return;
  end if;
  select coalesce(max(notice_no), 0) + 1 into nextno from progress_notices where org_id = t;

  insert into progress_notices (notice_no, kind, student, class, campus, as_of, average, snapshot, teacher_comment, status,
                                drafted_by, sent_by, sent_at, created_at, org_id)
  select nextno, 'unsatisfactory', kid, math3, rbe, current_date - 22, 64.0,
         jsonb_build_object('class', k.name, 'threshold', 70, 'teacher', 'Demo Teacher', 'missing', '[]'::jsonb,
           'basis', 'TEC §28.022(a)(3): notice of consistently unsatisfactory performance in a foundation subject, as determined by the district.'),
         'Practice sets help most. Math lab is Thursdays before school (synthetic).', 'sent', t3, t3,
         now() - interval '22 days', now() - interval '22 days', t
    from classes k where k.id = math3;

  insert into progress_notices (notice_no, kind, student, class, campus, as_of, average, snapshot, status,
                                drafted_by, sent_by, sent_at, created_at, org_id)
  values (nextno + 1, 'twelve_week', kid12, null, rbe, current_date - 2, null,
          jsonb_build_object('basis', 'TEC §28.022(a)(2): a written report of each student''s performance at least once every 12 weeks.'),
          'sent', prin, prin, now() - interval '2 days', now() - interval '2 days', t);
  perform set_config('k12.org', '', true);
end $seed$;
