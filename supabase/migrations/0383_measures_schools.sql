-- 0383 Measures for schools: attendance, learning, and coaching (docs/design/goal-dashboards.md). Shape and rules: 0380.
-- Every campus number is a total with at least ten students behind it, so no student can be picked out of one.
-- A teacher sees numbers about their own classes' work, and only that teacher sees them. No measure here is a rating, a test
-- score or a referral count: appraisal lives in Elevate, which scores no one (Educ. Code 21.352, 21.355).

insert into goal_library (key, module, title, sort) values
  ('student.present', 'student',  'Students are here every day', 9),
  ('student.served',  'student',  'Families are helped the first time they ask', 57),
  ('learning.grow',   'learning', 'Students know how they are doing and what to do next', 11),
  ('elevate.better',  'elevate',  'Every educator gets useful feedback and a plan to grow', 13);

insert into measure_library (id, goal, label, scope, kind, better, span, counts, control, rank, top_rank, feeds, min_base) values
  ('student.attendance:rate', 'student.present', 'Attendance rate', 'unit', 'share', 'up', 'window', 'School days in the last four weeks times the students enrolled on them, and how many of those days a student was here. An excused absence is still a day missed.', 'partly', 2, 1, null, 10),
  ('student.attendance:chronic', 'student.present', 'Students missing a tenth of the year', 'unit', 'share', 'down', 'now', 'Students enrolled at least ten days this year, and how many have been absent for a tenth of their days or more.', 'partly', 4, 2, null, 10),
  ('student.attendance:district', 'student.present', 'Attendance rate', 'unit', 'share', 'up', 'window', 'School days in the last four weeks times the students enrolled on them, and how many of those days a student was here. Every job in the district helps this one.', 'partly', 8, null, null, 10),
  ('student.office:notes', 'student.present', 'Absence notes waiting', 'unit', 'count', 'down', 'now', 'Notes families sent about an absence that nobody has decided.', 'yes', 3, null, null, 1),
  ('student.office:my_notes', 'student.present', 'Family notes I answered', 'me', 'count', 'none', 'window', 'Notes from families you accepted or turned down in the last four weeks. A count, not a score.', 'yes', 1, null, null, 1),
  ('student.office:rolls', 'student.present', 'Class rolls taken the same day', 'unit', 'share', 'up', 'window', 'School days in the last four weeks times the classes with students in them, and how many had the roll taken that day. A total, with no teacher named.', 'partly', 3, 4, null, 1),
  ('student.office:registrations', 'student.served', 'Registrations waiting', 'unit', 'count', 'down', 'now', 'Registrations families have sent in that nobody has decided.', 'yes', 1, 3, null, 1),
  ('student.office:records', 'student.served', 'Records requests past their date', 'unit', 'count', 'down', 'now', 'Requests to send or get a student''s records that are open past their date.', 'yes', 5, null, null, 1),
  ('learning.classes:my_rolls', 'student.present', 'Class rolls taken the same day', 'me', 'share', 'up', 'window', 'School days in the last four weeks times your classes, and how many had the roll taken that day, by you or by whoever covered. A day you were out is left out.', 'yes', 2, null, 'student.office:rolls', 1),
  ('learning.classes:my_on_time', 'learning.grow', 'My grading done on time', 'me', 'share', 'up', 'window', 'Work you graded in the last four weeks, and how much of it was graded inside the district''s grading window.', 'yes', 1, null, 'learning.campus:on_time', 1),
  ('learning.classes:my_waiting', 'learning.grow', 'Work waiting past the grading window', 'me', 'count', 'down', 'now', 'Pieces of student work in your classes that have waited longer than the district''s grading window.', 'yes', 2, null, 'learning.campus:on_time', 1),
  ('learning.classes:my_turned_in', 'learning.grow', 'Work turned in, in my classes', 'me', 'share', 'up', 'window', 'Online assignments due in the last four weeks, and how many of them students turned in.', 'partly', 3, null, null, 10),
  ('learning.classes:my_feedback', 'learning.grow', 'Grades I gave with a comment', 'me', 'share', 'up', 'window', 'Grades you gave in the last four weeks, and how many had a written comment for the student.', 'yes', 4, null, null, 1),
  ('learning.campus:on_time', 'learning.grow', 'Student work graded on time', 'unit', 'share', 'up', 'window', 'Work graded in the last four weeks, and how much of it was graded inside the district''s grading window. A total, with no teacher named.', 'partly', 3, 1, null, 10),
  ('learning.campus:turned_in', 'learning.grow', 'Assignments turned in', 'unit', 'share', 'up', 'window', 'Online assignments due in the last four weeks, and how many of them students turned in.', 'partly', 5, 2, null, 10),
  ('learning.campus:notices', 'learning.grow', 'Progress notices a parent has answered', 'unit', 'share', 'up', 'year', 'Progress notices sent home this school year, and how many a parent has signed or answered.', 'partly', 6, 3, null, 1),
  ('elevate.growth:my_visits', 'elevate.better', 'Visits I shared', 'me', 'count', 'none', 'window', 'Classroom visits and coaching conversations you shared with the educator in the last four weeks. A count, not a score.', 'yes', 2, null, null, 1),
  ('elevate.growth:my_coached', 'elevate.better', 'People I coach who had a visit', 'me', 'share', 'up', 'window', 'Educators you are coaching now, and how many had a visit or a conversation with you in the last four weeks.', 'yes', 1, null, 'elevate.growth:feedback', 1),
  ('elevate.growth:my_feedback', 'elevate.better', 'My feedback shared on time', 'me', 'share', 'up', 'window', 'Your visits in the last four weeks, and how many you shared within the district''s number of days. A visit still inside that time is left out.', 'yes', 3, null, 'elevate.growth:feedback', 1),
  ('elevate.growth:my_goals', 'elevate.better', 'Educators I appraise with a goal agreed', 'me', 'share', 'up', 'now', 'Educators whose appraisal you are doing this year, and how many have agreed a goal with you.', 'yes', 4, null, 'elevate.growth:goals', 1),
  ('elevate.growth:my_plan', 'elevate.better', 'Steps done in my growth plan', 'me', 'share', 'up', 'now', 'Steps in your own open growth plan, and how many you have marked done. It is yours, and it is not a rating.', 'yes', 5, null, null, 1),
  ('elevate.growth:feedback', 'elevate.better', 'Feedback shared on time', 'unit', 'share', 'up', 'window', 'Classroom visits in the last four weeks, and how many were shared with the educator within the district''s number of days. No educator or observer is named.', 'partly', 1, 1, null, 5),
  ('elevate.growth:goals', 'elevate.better', 'Educators with a goal agreed', 'unit', 'share', 'up', 'now', 'Appraisals open this year, and how many have a goal the educator and appraiser agreed. No one is named and no rating is read.', 'partly', 2, 2, null, 5);

-- ------------------------------------------------------------------------------------------------ attendance and the campus office
-- Whose students a person sees totals for: every campus for the student and teaching offices, the chief over them and the
-- superintendent; their own campus for everyone who works at one. p_everyone: a person with no campus gets the whole district.
create or replace function _measure_student_campuses(p_everyone boolean default false) returns table (name text, ids uuid[], office boolean) language sql stable security definer set search_path = public as $$
  select case when o.ok then 'All campuses' else _measure_place(c.ids) end,
         case when o.ok then array(select distinct campus from enrollments where campus is not null) else c.ids end, o.ok
    from (select _measure_office('student') or _measure_office('learning') or (p_everyone and cardinality(_measure_my_campuses()) = 0) as ok) o, (select _measure_my_campuses() as ids) c
   where o.ok or exists (select 1 from enrollments e where e.campus = any (c.ids))
$$;
revoke all on function _measure_student_campuses(boolean) from public, anon, authenticated;

create or replace function student_attendance_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), see as materialized (select s.name, s.ids, _measure_office('student') or _measure_office('learning') as office, s.office as every from _measure_student_campuses(true) s where coalesce(current_level(), 0) between 1 and 5), y as (select (_answer_year() ->> 'starts_on')::date as d1),
       last as (select least(w.d2, current_date - 1) as d from w),   -- today's roll may still be open
       -- each campus's school days: the district's calendar, less what that campus's own calendar changes
       days as materialized (select c.id as campus, sd.day from see cross join lateral unnest(see.ids) c(id) join school_days sd on sd.campus is null
                               left join school_days own on own.campus = c.id and own.day = sd.day, y, last
                              where coalesce(own.kind, sd.kind) = 'instruction' and sd.day between y.d1 and last.d),
       en as materialized (select e.student, e.campus, greatest(e.entered_on, y.d1) as d1, coalesce(e.exited_on, 'infinity'::date) as d2 from see, y, enrollments e where e.campus = any (see.ids)),
       off as materialized (select distinct on (a.student, a.day) a.student, a.day, c.kind = 'absent' as absent
                              from see, y, last, attendance a join attendance_codes c on c.code = a.code left join classes k on k.id = a.class
                             where a.day between y.d1 and last.d and (a.class is null or k.period = _setting('sis_attendance_official_period') #>> '{}')
                             order by a.student, a.day, (a.class is null) desc),
       -- days owed, counted by (campus, first day, last day), so a district of any size asks once for each pair of dates
       span as (select campus, d1, d2, count(*) as students from en group by 1, 2, 3),
       owed as (select coalesce(sum(s.students * (select count(*) from days d, w where d.campus = s.campus and d.day between greatest(s.d1, w.d1) and least(s.d2, w.d2))), 0) as n from span s),
       missed as (select count(*) as n from w, off join en on en.student = off.student and off.day between en.d1 and en.d2 join days d on d.campus = en.campus and d.day = off.day where off.absent and off.day between w.d1 and w.d2),
       per as (select en.student, (select count(*) from days d where d.campus = en.campus and d.day between en.d1 and en.d2) as days,
                      (select count(*) from off where off.student = en.student and off.absent and off.day between en.d1 and en.d2) as gone from en where en.d2 = 'infinity' and (p_args ->> 'to')::date >= current_date - 1)
  select case when see.every and not see.office then 'district' else 'rate' end, see.name, (owed.n - missed.n)::numeric, owed.n::numeric, null::numeric, null::numeric, null::text, null::text, '#/student_records/attendance'
    from see, owed, missed where (select count(*) from en) >= 10
  union all
  select 'chronic', see.name, (select count(*) from per where days >= 10 and gone >= days * 0.1), (select count(*) from per where days >= 10), null, null, null,
         case when exists (select 1 from per where days >= 10 and gone >= days * 0.1) then 'Call home for the students on the attendance watch list.' end, '#/student_records/attendance'
    from see, w where (select count(*) from en) >= 10
     and (see.office or campus_roles(w.me) && array['Principal', 'Assistant Principal', 'Counselor', 'Attendance Clerk', 'Administrative Assistant'])
$$;
revoke all on function student_attendance_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'student.attendance', 'student', 'student_attendance_measures(jsonb)', 'Attendance');

-- Work waiting in the campus office. For the people who do it: whoever manages attendance or enrollment at the campus.
-- Each class and each school day before today with students in the class, and whether its roll was taken that same day.
-- Days before a campus took its first roll here are left out, so a school that starts mid-year does not open on zeros.
create or replace function _measure_rolls(p_args jsonb, p_classes uuid[]) returns table (class uuid, day date, ok boolean) language sql stable security definer set search_path = public as $$
  select c.id, d.day, exists (select 1 from attendance_rolls r where r.class = c.id and r.day = d.day and (r.taken_at at time zone _tz())::date = d.day)
    from _measure_window(p_args) w, lateral (select g::date as day from generate_series(w.d1, least(w.d2, (now() at time zone _tz())::date - 1), interval '1 day') g) d, classes c
   where c.id = any (p_classes) and is_school_day(d.day, c.campus)
     and d.day >= (select min(f.day) from attendance_rolls f join classes k on k.id = f.class where k.campus = c.campus)
     and exists (select 1 from class_enrollments e where e.class = c.id and e.starts_on <= d.day and (e.ends_on is null or e.ends_on >= d.day))
$$;
revoke all on function _measure_rolls(jsonb, uuid[]) from public, anon, authenticated;

create or replace function student_office_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with see as (select s.* from _measure_student_campuses() s where s.office or campus_roles(current_person_id()) && array['Principal', 'Assistant Principal', 'Attendance Clerk', 'Administrative Assistant']),
       n as (select a.* from see, absence_notes a join students s on s.id = a.student where a.status = 'Received' and s.campus = any (see.ids)),
       g as (select r.* from see, registrations r where r.status = 'Submitted' and (see.office or r.campus = any (see.ids))),
       cl as (select array(select c.id from see, classes c where c.campus = any (see.ids) and c.status = 'active') as ids,
                     (select count(distinct t.person) >= 3 from see, classes c join class_staff t on t.class = c.id where c.campus = any (see.ids) and c.status = 'active' and t.role = 'teacher') as enough),
       ro as (select count(*) as n, count(*) filter (where r.ok) as ok from cl, _measure_rolls(p_args, cl.ids) r where cl.enough),
       q as (select r.* from see, records_requests r join students s on s.id = r.student where r.status = 'Open' and r.due_on < current_date and s.campus = any (see.ids))
  select 'notes', see.name, (select count(*) from n)::numeric, null::numeric, null::numeric, null::numeric, null::text, case when exists (select 1 from n) then 'Read the oldest note, from ' || (select to_char(min(day_from), 'FMMonth FMDD') from n) || ', first.' end, '#/student_records/attendance' from see where record_notice_pass('student')
  union all select 'registrations', see.name, (select count(*) from g), null, null, null, null, case when exists (select 1 from g) then 'Start with the one sent ' || (select to_char(min(submitted_at) at time zone _tz(), 'FMMonth FMDD') from g) || '.' end, '#/student_records/enrollment' from see
  union all select 'rolls', see.name, ro.ok, ro.n, null, null, null, null, '#/student_records/attendance' from see, ro where ro.n > 0
  union all select 'records', see.name, (select count(*) from q), null, null, null, null, case when exists (select 1 from q) then 'Send the one that was due ' || (select to_char(min(due_on), 'FMMonth FMDD') from q) || ' first.' end, '#/student_records/students' from see where record_notice_pass('student')
  union all select 'my_notes', null, (select count(*) from absence_notes a, _measure_window(p_args) w where a.decided_by = w.me and a.decided_at >= w.t1 and a.decided_at < w.t2), null, null, null, null, null, '#/student_records/attendance'
   where exists (select 1 from absence_notes a where a.decided_by = current_person_id())
$$;
revoke all on function student_office_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'student.office', 'student', 'student_office_measures(jsonb)', 'Campus office');

-- ------------------------------------------------------------------------------------------------ learning
-- A grade is on time when it came inside the district's window (lms_grading_window_days), counted from the later of the due
-- date and the day the student turned the work in.
create or replace function learning_class_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), mine as materialized (select array(select c.id from w, classes c where c.status = 'active' and _teaches(c.id, w.me)) as ids),
       g as (select g.graded_at <= greatest(a.due_at, s.submitted_at) + make_interval(days => _grading_window()) as ok, coalesce(trim(g.feedback), '') <> '' as said
               from w, mine, assignments a join grades g on g.assignment = a.id left join submissions s on s.assignment = a.id and s.student = g.student
              where a.class = any (mine.ids) and a.due_at is not null and g.graded_by = w.me and g.graded_at >= w.t1 and g.graded_at < w.t2),
       b as (select title, waiting_since from w, mine, _grading_backlog(mine.ids) q where q.overdue and w.d2 >= current_date),
       t as (select count(*) as owed, count(s.id) as got from w, mine, assignments a join class_enrollments e on e.class = a.class and e.starts_on <= a.due_at::date and (e.ends_on is null or e.ends_on >= a.due_at::date)
               left join submissions s on s.assignment = a.id and s.student = e.student and s.state in ('submitted', 'returned')
              where a.class = any (mine.ids) and _visible(a) and a.submission_type = 'online' and a.due_at >= w.t1 and a.due_at < least(w.t2, now()))
  select 'my_on_time', null::text, (select count(*) from g where ok)::numeric, (select count(*) from g)::numeric, null::numeric, null::numeric, null::text, null::text, '#/learning/gradebook' from mine where cardinality(ids) > 0
  union all select 'my_waiting', null, (select count(*) from b), null, null, null, null, (select 'Grade ' || title || ' first.' from b order by waiting_since limit 1), '#/learning/grading-alerts' from mine where cardinality(ids) > 0
  union all select 'my_turned_in', null, (select got from t), (select owed from t), null, null, null, case when (select owed - got from t) > 0 then (select owed - got from t) || case when (select owed - got from t) = 1 then ' piece has' else ' pieces have' end || ' not come in. Ask those students what got in the way.' end, '#/learning/gradebook' from mine where cardinality(ids) > 0
  union all select 'my_feedback', null, (select count(*) from g where said), (select count(*) from g), null, null, null, null, '#/learning/gradebook' from mine where cardinality(ids) > 0
  union all select 'my_rolls', null, count(*) filter (where r.ok), count(*), null, null, null, null, '#/student_records/attendance'
    from w, mine, _measure_rolls(p_args, mine.ids) r where cardinality(mine.ids) > 0 and not exists (select 1 from absences x where x.person = w.me and x.status = 'Approved' and r.day between x.starts and x.ends) having count(*) > 0
$$;
revoke all on function learning_class_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'learning.classes', 'learning', 'learning_class_measures(jsonb)', 'My classes');

create or replace function learning_campus_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), y as (select (_answer_year() ->> 'starts_on')::date as d1),
       see as materialized (select s.* from _measure_student_campuses() s where s.office or campus_roles(current_person_id()) && array['Principal', 'Assistant Principal', 'Counselor']),
       cl as materialized (select c.id from see, classes c where c.campus = any (see.ids) and c.status = 'active'),
       -- a campus with fewer than three teachers of record would point at one of them
       enough as (select count(distinct s.person) >= 3 as ok from class_staff s where s.class in (select id from cl) and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= current_date)),
       g as (select count(*) as n, count(*) filter (where g.graded_at <= greatest(a.due_at, s.submitted_at) + make_interval(days => _grading_window())) as ok
               from w, assignments a join grades g on g.assignment = a.id left join submissions s on s.assignment = a.id and s.student = g.student
              where a.class in (select id from cl) and a.due_at is not null and g.graded_at >= w.t1 and g.graded_at < w.t2),
       t as (select count(*) as owed, count(s.id) as got from w, assignments a join class_enrollments e on e.class = a.class and e.starts_on <= a.due_at::date and (e.ends_on is null or e.ends_on >= a.due_at::date)
               left join submissions s on s.assignment = a.id and s.student = e.student and s.state in ('submitted', 'returned')
              where a.class in (select id from cl) and _visible(a) and a.submission_type = 'online' and a.due_at >= w.t1 and a.due_at < least(w.t2, now())),
       p as (select count(*) as n, count(*) filter (where p.ack_at is not null) as ok from see, y, progress_notices p where p.campus = any (see.ids) and p.status in ('sent', 'acknowledged') and p.sent_at::date >= y.d1)
  -- the superintendent reads the student records notice before anything drawn from a student's record (0224), totals included
  select 'on_time', see.name, g.ok::numeric, g.n::numeric, null::numeric, null::numeric, null::text, null::text, '#/learning/campus' from see, g, enough where enough.ok and record_notice_pass('student')
  union all select 'turned_in', see.name, t.got, t.owed, null, null, null, null, '#/learning/campus' from see, t where (select count(*) from cl) > 0 and record_notice_pass('student')
  union all select 'notices', see.name, p.ok, p.n, null, null, null, case when p.n > p.ok then (p.n - p.ok) || case when p.n - p.ok = 1 then ' notice needs' else ' notices need' end || ' a call home.' end, '#/learning/notice-tracker' from see, p where (select count(*) from cl) > 0 and record_notice_pass('student')
$$;
revoke all on function learning_campus_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'learning.campus', 'learning', 'learning_campus_measures(jsonb)', 'Learning');

-- ------------------------------------------------------------------------------------------------ coaching and appraisal
-- Dates and counts only. Nothing here reads a rating, a score, evidence or what a visit said, and nothing about one
-- educator is shown to anyone but that educator. The office sees totals with at least five behind them.
create or replace function elevate_measures(p_args jsonb) returns table (key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)
language sql stable security definer set search_path = public as $$
  with w as (select * from _measure_window(p_args)), days as (select coalesce(setting_num('elevate_feedback_target_days'), 5)::int as n),
       see as (select _measure_office('elevate') or (_measure_office('learning') and _measure_tier() = 'chief') as ok, _measure_dept('elevate') as name),
       ob as (select o.id, o.observer, o.employee, o.status, o.started_at, o.shared_at is not null and o.shared_at <= o.started_at + make_interval(days => days.n) as ok
                from w, days, elv_observations o where o.status <> 'Discarded' and o.started_at >= w.t1 and o.started_at < w.t2 and (o.status = 'Shared' or o.started_at + make_interval(days => days.n) < now())),
       co as (select c.employee from w, elv_coaches c where c.coach = w.me and c.starts <= current_date and (c.ends is null or c.ends >= current_date)),
       ev as (select e.id, e.appraiser, e.employee, exists (select 1 from elv_goals g where g.evaluation = e.id and g.status <> 'Draft') as goal from elv_evaluations e where e.status in ('Assigned', 'In progress')),
       pi as (select i.need, i.status, i.due_on from w, elv_plans p join elv_plan_items i on i.plan = p.id where p.employee = w.me and p.closed_at is null and i.status <> 'Set aside'),
       watches as (select exists (select 1 from elv_observations o where o.observer = w.me) or exists (select 1 from co) as ok from w)
  select 'my_visits', null::text, (select count(*) from ob, w where ob.observer = w.me and ob.status = 'Shared')::numeric, null::numeric, null::numeric, null::numeric, null::text, null::text, '#/elevate/visits' from watches where ok
  union all select 'my_coached', null, count(*) filter (where exists (select 1 from ob, w where ob.observer = w.me and ob.employee = co.employee)), count(*), null, null, null,
         case when count(*) filter (where not exists (select 1 from ob, w where ob.observer = w.me and ob.employee = co.employee)) > 0 then 'Plan a visit with the people you have not seen lately.' end, '#/elevate/calendar' from co having count(*) > 0
  union all select 'my_feedback', null, (select count(*) from ob, w where ob.observer = w.me and ob.ok), (select count(*) from ob, w where ob.observer = w.me), null, null, null,
         case when exists (select 1 from ob, w where ob.observer = w.me and ob.status = 'Draft') then 'A visit is written and not shared yet.' end, '#/elevate/visits' from watches where ok
  union all select 'my_goals', null, count(*) filter (where ev.goal), count(*), null, null, null, case when count(*) filter (where not ev.goal) > 0 then count(*) filter (where not ev.goal) || ' still to agree.' end, '#/elevate/command-center'
    from ev, w where ev.appraiser = w.me having count(*) > 0
  union all select 'my_plan', null, count(*) filter (where pi.status = 'Done'), count(*), null, null, null, (array_agg('Next: ' || pi.need || '.' order by pi.due_on nulls last) filter (where pi.status <> 'Done'))[1], '#/elevate/growth-plan' from pi having count(*) > 0
  union all select 'feedback', see.name, (select count(*) from ob where ok), (select count(*) from ob), null, null, null, null, '#/elevate/overview' from see where see.ok
  union all select 'goals', see.name, (select count(*) from ev where goal), (select count(*) from ev), null, null, null, null, '#/elevate/overview' from see where see.ok
$$;
revoke all on function elevate_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'elevate.growth', 'elevate', 'elevate_measures(jsonb)', 'Coaching and appraisal');

select _hand_functions_to_app();
