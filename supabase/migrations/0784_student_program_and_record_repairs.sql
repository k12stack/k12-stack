-- 0784: special programs and student records say and do what the campus expects.
-- Special programs (0158):
--   * A plan outlived its case: a student who left the program, was found not eligible, or whose parent refused consent still had
--     accommodations on the teachers' lists. Now a plan is in force only while its case is Active. The plan itself stays on file.
--   * Starting a reevaluation took a working case out of force. Now the steps of a reevaluation are recorded on the timeline and the
--     case stays Active, so accommodations, plan reviews and special transportation go on under the plan in force.
--   * A refusal while a reevaluation waits for consent ends the reevaluation, not the plan. Any other refusal on an active case is a
--     parent withdrawing consent, and closes it. For counsel to confirm: what each kind of refusal means for each program.
--   * A clock whose first and last step are the same (a yearly review, a reevaluation) never showed: the step was read as its own
--     end. Now it starts the next one. A refused consent ends the clocks its request started.
--   * Of two progress notes on one day, the later one shows.
-- Student records (0156): a teacher writes a report card comment for each student when posting, and Student Services sets a course's
-- extra weight. The server took both and no screen sent them; the reader now hands the screen the names, comments and courses.
-- One nullable column and functions: no table, no timed job. Checks: stacks/student/tests/program_plans_in_force.test.sql and
-- report_card_comments.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0784: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ special programs
-- When a note was written. Older notes keep no time: the day still orders them.
alter table plan_goal_progress add column entered_at timestamptz;
alter table plan_goal_progress alter column entered_at set default now();

create or replace function add_program_event(p_case uuid, p_kind text, p_on date default current_date, p_notes text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare st text; c program_cases; kept boolean; waiting boolean; note_ text;
begin
  if not coalesce(_program_ok(p_case, true), false) then return refuse('sis.programs.event', 'Working that case isn''t part of your role.', p_case::text); end if;
  if p_kind not in ('consent_requested', 'consent_received', 'consent_refused', 'evaluation_completed', 'eligible', 'not_eligible', 'plan_meeting', 'annual_review', 'reevaluation', 'exit', 'note') then
    return jsonb_build_object('allowed', false, 'reason', 'That isn''t a step on a case.'); end if;
  if p_on is null or p_on > current_date then return jsonb_build_object('allowed', false, 'reason', 'A step is recorded on or after the day it happened.'); end if;
  select * into c from program_cases where id = p_case for update;
  -- a plan in force stays in force until the student leaves the program
  kept := c.status = 'Active' and exists (select 1 from program_plans p where p."case" = p_case and p.status = 'Final');
  -- the newest step that says where consent stands: is a request still waiting for its answer?
  waiting := coalesce((select e.kind = 'consent_requested' from program_events e where e."case" = p_case
                          and e.kind in ('referral', 'consent_requested', 'consent_received', 'consent_refused', 'plan_final', 'reevaluation')
                        order by e.entered_at desc, e.on_date desc limit 1), false);
  insert into program_events ("case", kind, on_date, notes_enc, entered_by) values (p_case, p_kind, p_on, sis_encrypt(nullif(trim(p_notes), '')), current_person_id());
  st := case p_kind when 'consent_requested' then 'Consent' when 'consent_received' then 'Evaluation' when 'consent_refused' then 'Closed' when 'evaluation_completed' then 'Eligibility'
                    when 'eligible' then 'Plan' when 'not_eligible' then 'Not eligible' when 'exit' then 'Exited' end;
  if kept and (p_kind in ('consent_requested', 'consent_received', 'evaluation_completed', 'eligible') or (p_kind = 'consent_refused' and waiting)) then
    st := null;
    note_ := case p_kind when 'consent_refused' then 'Recorded. The reevaluation stops and the plan in force stays.' else 'Recorded. The plan in force stays.' end;
  elsif kept and st is not null then note_ := 'Recorded. The case is closed, and teachers no longer see its accommodations. The plan stays on file.'; end if;
  if st is not null then update program_cases set status = st, closed_on = case when st in ('Closed', 'Not eligible', 'Exited') then p_on end where id = p_case; end if;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'note', note_));
end $$;

do $do$ begin
  perform pg_temp.swap('_case_deadlines(uuid)', $x$and e2.kind = r.to_kind and e2.on_date >= e.on_date)$x$,
    $x$and e2.on_date >= e.on_date
                               and ((e2.kind = r.to_kind and r.to_kind <> r.from_kind) or (e2.kind = 'consent_refused' and r.from_kind = 'consent_requested')))$x$);
  perform pg_temp.swap('my_accommodations()', $x$where c.student = s.id and p.status = 'Final'$x$, $x$where c.student = s.id and c.status = 'Active' and p.status = 'Final'$x$);
  perform pg_temp.swap('my_accommodations()', $x$and p.status = 'Final' where cs.person$x$, $x$and p.status = 'Final' and c.status = 'Active' where cs.person$x$);
  perform pg_temp.swap('programs_overview()', $x$where p."case" = c.id and p.status = 'Final'))$x$, $x$where p."case" = c.id and p.status = 'Final' and c.status = 'Active'))$x$);
  perform pg_temp.swap('_program_case_detail_body(uuid)', $x$order by x.on_date desc, x.id desc limit 1$x$, $x$order by x.on_date desc, x.entered_at desc nulls last, x.id desc limit 1$x$);
  perform pg_temp.swap('finalize_plan(uuid)', $x$  if p.meeting_date is null or$x$,
    $x$  if (select status from program_cases where id = p."case") not in ('Plan', 'Active') then return jsonb_build_object('allowed', false, 'reason', 'A plan is made final once the student is found eligible.'); end if;
  if p.meeting_date is null or$x$);
end $do$;

-- Cases a reevaluation had already taken out of force go back to Active: a final plan, and no step since that closed the case.
update program_cases c set status = 'Active', closed_on = null
  from program_plans p
 where p."case" = c.id and p.status = 'Final' and c.status in ('Consent', 'Evaluation', 'Eligibility', 'Plan')
   and not exists (select 1 from program_events e where e."case" = c.id and e.kind in ('exit', 'not_eligible', 'consent_refused') and e.entered_at >= coalesce(p.finalized_at, '-infinity'));

-- ------------------------------------------------------------------ report cards
do $do$ begin
  -- a comment sent empty is taken off; one not sent stays as it was
  perform pg_temp.swap('student_on_grades_posted(bigint)', $x$comment = coalesce(excluded.comment, posted_grades.comment)$x$,
    $x$comment = case when x ->> 'comment' is null then posted_grades.comment else excluded.comment end$x$);
  perform pg_temp.swap('grades_overview()', $x$                    'posted', (select count(*) from posted_grades x, cur where x.period = cur.id and x.course = c.course and x.class_name = c.name)) order by c.name), '[]')
                    from classes c where c.status = 'active' and c.id in (select _classes_of())),$x$,
    $x$                    'posted', (select count(*) from posted_grades x, cur where x.period = cur.id and x.course = c.course and x.class_name = c.name),
                    -- who a comment can be written for: the class list during the open period
                    'kids', (select coalesce(jsonb_agg(jsonb_build_object('id', st.id, 'name', st.last_name || ', ' || st.first_name, 'grade', x.grade, 'comment', x.comment) order by st.last_name, st.first_name), '[]')
                               from cur join class_enrollments e on e.class = c.id and e.starts_on <= cur.ends_on and (e.ends_on is null or e.ends_on >= cur.starts_on)
                               join students st on st.id = e.student left join posted_grades x on x.student = st.id and x.period = cur.id and x.course = c.course)) order by c.name), '[]')
                    from classes c where c.status = 'active' and c.id in (select _classes_of())),
    'weights', case when has_capability(me.p, 'sis.calendar.manage') then jsonb_build_object('on', coalesce((_setting('sis_gpa_weighted') #>> '{}')::boolean, false),
      'courses', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'name', k.code || ' ' || k.title, 'extra', coalesce(w.extra_points, 0), 'label', w.label) order by k.title), '[]')
                    from courses k left join course_weights w on w.course = k.id where k.active or w.extra_points > 0)) end,$x$);
  perform pg_temp.swap('set_course_weight(uuid,numeric,text)', $x$  insert into course_weights$x$,
    $x$  if not exists (select 1 from courses where id = p_course) then return jsonb_build_object('allowed', false, 'reason', 'Pick a course.'); end if;
  if p_extra < 0 or p_extra >= 100 then return jsonb_build_object('allowed', false, 'reason', 'Extra points are 0 or more, and under 100. Enter 0 to take a weight off.'); end if;
  insert into course_weights$x$);
end $do$;

select _hand_functions_to_app();
