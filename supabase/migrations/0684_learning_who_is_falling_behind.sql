-- Who is falling behind, the simple version (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-groups-and-falling-behind.md
--
-- One screen for a teacher's classes, and the same for a campus leader. Each student with what the gradebook and the roll already
-- say: work missing or late lately, a low or falling average, days absent this month, when they last opened class work and
-- when anyone last reached the family. Every reason is a fact in words. There is no score, no color, no rank and no
-- prediction, and nothing here is kept: the list is worked out each time it is opened. The most reasons come first.
--
-- "Last opened" is the one new thing kept, and only when a district turns it on: the day, for a student and a class. Not what was opened, for
-- how long, on what or from where. Time spent and clicks say who has a slow computer or shares a phone, not who is
-- learning, and they are the start of a file on a child. Students and families are told on the class page while it is on, and the days
-- are deleted when the class's term ends. UNVERIFIED — LEGAL REVIEW REQUIRED: what notice a district owes before it turns this on.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'falling behind: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx
  from organizations o, (values
  ('lms_behind_missing', '2'::jsonb, 'District practice.', 'Falling behind: pieces missing or late',
   'This many pieces of work missing or turned in late lately put a student on the Falling behind list. 0 leaves this reason out.', 'number', 0::numeric, 50::numeric),
  ('lms_behind_days', '21', 'District practice.', 'Falling behind: how many days "lately" is',
   'Work due in this many days counts as lately on the Falling behind list.', 'number', 7, 90),
  ('lms_behind_drop', '10', 'District practice.', 'Falling behind: points lower than before',
   'When recent scores average this many percentage points lower than the ones before, the Falling behind list says so. 0 leaves this reason out.', 'number', 0, 100),
  ('lms_behind_absent', '3', 'District practice.', 'Falling behind: days absent this month',
   'This many days absent this month put a student on the Falling behind list, in classes that take roll here. 0 leaves this reason out.', 'number', 0, 31),
  ('lms_behind_quiet', '10', 'District practice.', 'Falling behind: school days without opening class work',
   'Used only when the last day a student opened class work is kept. 0 leaves this reason out.', 'number', 0, 60),
  ('lms_last_opened', 'false', 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: what notice a district owes students and families first.',
   'Keep the last day a student opened class work', 'Keeps one day for each student in each class: the last day they opened its page, a piece of work or a quiz. Never what they opened, for how long, or on what. Students and families are told while it is on. The days are deleted when the term ends, or the next school morning after this is turned off.', 'boolean', null, null)
  ) s(k, v, b, l, d, t, mn, mx)
on conflict do nothing;
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_last_opened', 'false'),$x$);

create function _behind_n(p_key text, p_else numeric) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce((select (value #>> '{}')::numeric from settings where key = p_key), p_else)
$$;
create function _last_opened_on() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_last_opened'), false)
$$;

-- ===========================================================================
-- 1. The last day a student opened a class
-- ===========================================================================
create table class_last_opened (
  id       uuid primary key default gen_random_uuid(),
  class    uuid not null references classes(id) on delete cascade,
  student  uuid not null references students(id),
  last_day date not null
);
select _org_table('class_last_opened');
create unique index class_last_opened_one on class_last_opened (org_id, class, student);
create index on class_last_opened (student);
select _legal_hold_guard_on('class_last_opened');
revoke all on class_last_opened from authenticated, anon;
comment on table class_last_opened is 'One day for a student and a class, kept only while lms_last_opened is on and until the term ends. Never a time, a page, a device or a place.';

-- The student opened it themselves. The same day again writes nothing.
create function _opened_class(p_class uuid, p_student uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  if not _last_opened_on() or p_student is null or p_student is distinct from current_student_id() then return; end if;
  insert into class_last_opened (class, student, last_day) values (p_class, p_student, _access_today())
  on conflict (org_id, class, student) do update set last_day = excluded.last_day where class_last_opened.last_day < excluded.last_day;
end $$;
select pg_temp.swap('_class_page_body(uuid)', $x$  return _class_page(p_class, viewer,$x$, $x$  if viewer = 'student' then perform _opened_class(p_class, me); end if;
  return _class_page(p_class, viewer,$x$);
alter function my_work_detail(uuid) volatile;
select pg_temp.swap('my_work_detail(uuid)', $x$  return _work_detail(a.id, me, 'student')$x$, $x$  perform _opened_class(a.class, me);
  return _work_detail(a.id, me, 'student')$x$);
select pg_temp.swap('my_quiz(uuid)', $x$  perform _quiz_time_sweep(a.id, me);$x$, $x$  perform _opened_class(a.class, me);
  perform _quiz_time_sweep(a.id, me);$x$);

-- Told on the class page, to the student and the family, while it is on
create function _opened_said(p_class uuid, p_student uuid) returns text language sql stable security definer set search_path = public as $$
  select case when p_student is not null and _last_opened_on() then
    case when p_class is null then 'The school keeps the last day a student opened each class here' else 'The school keeps the last day a student opened this class here' end
    || coalesce((select ', now ' || to_char(last_day, 'FMMonth FMDD') from class_last_opened where class = p_class and student = p_student), '')
    || '. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.' end
$$;
select pg_temp.swap('_class_page(uuid,text,uuid)', $x$jsonb_build_object('allowed', true, 'viewer', p_viewer,$x$, $x$jsonb_build_object('allowed', true, 'viewer', p_viewer, 'opened_said', _opened_said(p_class, p_student),$x$);

-- The term is over, or the district turned this off: the days go. A legal hold keeps what it covers.
create function _last_opened_sweep() returns int language plpgsql security definer set search_path = public as $$
declare r record; n int := 0;
begin
  for r in select o.id from class_last_opened o join classes c on c.id = o.class join academic_sessions s on s.id = c.session
            where not _last_opened_on() or c.status <> 'active' or s.ends_on < _access_today() loop
    begin delete from class_last_opened where id = r.id; n := n + 1;
    exception when sqlstate 'P0001' then null; end;
  end loop;
  return n;
end $$;
select pg_temp.swap('learning_sweep()', $x$declare t record; n int := 0; eid uuid;
begin$x$, $x$declare t record; n int := 0; eid uuid;
begin
  perform _last_opened_sweep();$x$);
select pg_temp.swap('learning_sweep_all()', $x$select distinct org_id from classes where status = 'active'$x$, $x$select org_id from classes where status = 'active' union select org_id from class_last_opened$x$);
alter function learning_sweep_all() security invoker;     -- it goes through every district, so it runs as the database's own timer (0680)

-- ===========================================================================
-- 2. What the gradebook and the roll say, for every student in some classes at once
-- ===========================================================================
-- The first day that is still "lately" for opening class work, in school days, holidays left out
create function _quiet_since(p_campus uuid) returns date language sql stable security definer set search_path = public as $$
  select case when _behind_n('lms_behind_quiet', 10) > 0 then coalesce(calendar_add_working_days(_access_today(), -_behind_n('lms_behind_quiet', 10)::int, p_campus), _access_today() - ceil(_behind_n('lms_behind_quiet', 10) * 1.4)::int) end
$$;

-- When anyone at school last reached the family, and how. A discipline contact is never told here.
create function _family_reached(p_student uuid, p_attendance boolean) returns table(day date, how text) language sql stable security definer set search_path = public as $$
  select z.day, z.how from (
    select (m.sent_at at time zone _tz())::date as day, 'a message' how from family_threads t join family_messages m on m.thread = t.id and m.sent_from = 'staff' where t.student = p_student
    union all select (n.sent_at at time zone _tz())::date, 'a progress notice' from progress_notices n where n.student = p_student and n.sent_at is not null
    union all select s.done_on, case s.kind when 'Call' then 'a call about attendance' when 'Meeting' then 'a meeting about attendance' else 'a notice about attendance' end
      from attendance_follow_ups f join attendance_steps s on s.follow_up = f.id and s.kind in ('Notice', 'Call', 'Meeting') where f.student = p_student and p_attendance
    ) z order by z.day desc limit 1
$$;

-- Every student in these classes with the reasons, in words. p_attendance: this person may see who was absent. The average is
-- _class_average (0591) worked out for the whole list at once, by the same rules; the tests hold the two to the same answer. What each
-- part finds is stacked and grouped, never joined, so a campus of a thousand students is read in a few seconds.
create function _behind_rows(p_classes uuid[], p_attendance boolean, p_student uuid default null)
returns table(class uuid, student uuid, name text, missing int, late int, missing_all int, average numeric, recent numeric, earlier numeric, absent int, roll boolean, opened date, reasons text[])
language sql stable security definer set search_path = public as $$
  with k as materialized (select _behind_n('lms_behind_missing', 2) few, _behind_n('lms_behind_days', 21)::int days, _behind_n('lms_behind_drop', 10) fall, _behind_n('lms_behind_absent', 3) away,
                    _behind_n('lms_passing_average', 70) pass, _last_opened_on() watch, _access_today() as today, date_trunc('month', _access_today())::date as month, _tz() as tz,
                    coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_missing_as_zero'), false) as zero),
  who as materialized (select e.class, e.student, max(s.last_name || ', ' || s.first_name) as name from class_enrollments e join students s on s.id = e.student
            where e.class = any (p_classes) and e.starts_on <= current_date and (e.ends_on is null or e.ends_on >= current_date) and (p_student is null or e.student = p_student) group by e.class, e.student),
  sq as materialized (select q.class, q.student, q.assignment, q.state, q.late, coalesce(q.excused, false) as excused, a.points, a.due_at, a.category, g.score, g.late_percent, (coalesce(q.due, g.graded_at) at time zone k.tz)::date as at_day, e.starts_on
             from _class_squares(p_classes, p_student) q cross join k join assignments a on a.id = q.assignment join class_enrollments e on e.class = q.class and e.student = q.student and (e.ends_on is null or e.ends_on >= current_date)
             left join grades g on g.assignment = q.assignment and g.student = q.student where q.visible),
  work as (select q.class, q.student,
              count(*) filter (where q.state = 'missing' and q.at_day > k.today - k.days and q.at_day >= q.starts_on)::int missing,
              count(*) filter (where q.late and q.state in ('submitted_late', 'graded', 'returned') and q.at_day > k.today - k.days and q.at_day >= q.starts_on)::int late,
              count(*) filter (where q.state = 'missing')::int missing_all,
              case when count(q.score) filter (where q.points > 0 and not q.excused and q.at_day > k.today - k.days) >= 2 then round(avg(q.score / nullif(q.points, 0) * 100) filter (where not q.excused and q.at_day > k.today - k.days), 0) end recent,
              case when count(q.score) filter (where q.points > 0 and not q.excused and q.at_day <= k.today - k.days) >= 2 then round(avg(q.score / nullif(q.points, 0) * 100) filter (where not q.excused and q.at_day <= k.today - k.days), 0) end earlier
             from sq q, k group by q.class, q.student),
  earned as (select q.class, q.student, gc.id cat, gc.weight, gc.drop_lowest, q.assignment, q.points, q.due_at,
              case when q.excused then null when q.score is not null then case when q.late_percent > 0 then _counts(q.score, q.points, q.late_percent) else q.score end when k.zero and q.state = 'missing' then 0 end earned
             from sq q cross join k join grading_categories gc on gc.id = q.category where q.points > 0),
  counted as (select i.*, row_number() over (partition by i.class, i.student, i.cat order by i.earned / i.points, i.points desc, i.due_at nulls last, i.assignment) <= least(i.drop_lowest, count(*) over (partition by i.class, i.student, i.cat) - 1) as dropped from earned i where i.earned is not null),
  cats as (select r.class, r.student, r.cat, max(r.weight) w, sum(r.earned) e, sum(r.points) p from counted r where not r.dropped group by r.class, r.student, r.cat),
  -- The class's own mark for a day, or the office's for the whole day
  marks as (select distinct on (e.class, a.student, a.day) e.class, a.student, a.day, a.code from k join attendance a on p_attendance and a.day >= k.month and a.day <= k.today and (p_student is null or a.student = p_student)
              join class_enrollments e on e.student = a.student and e.class = any (p_classes) and (a.class = e.class or a.class is null) order by e.class, a.student, a.day, a.class nulls last),
  every as (
    select w.class, w.student, w.name, null::int missing, null::int late, null::int missing_all, null::numeric average, null::numeric recent, null::numeric earlier, null::int absent, null::date opened from who w
    union all select t.class, t.student, null, t.missing, t.late, t.missing_all, null, t.recent, t.earlier, null, null from work t
    union all select c.class, c.student, null, null, null, null, round(sum(c.w * c.e / c.p) / nullif(sum(c.w), 0) * 100, 1), null, null, null, null from cats c group by c.class, c.student
    union all select m.class, m.student, null, null, null, null, null, null, null, count(*)::int, null from marks m join attendance_codes c on c.code = m.code and c.kind = 'absent' group by m.class, m.student
    union all select o.class, o.student, null, null, null, null, null, null, null, null, o.last_day from class_last_opened o, k where k.watch and o.class = any (p_classes) and (p_student is null or o.student = p_student)),
  one as (select x.class, x.student, max(x.name) as name, coalesce(max(x.missing), 0) missing, coalesce(max(x.late), 0) late, coalesce(max(x.missing_all), 0) missing_all, max(x.average) average, max(x.recent) recent, max(x.earlier) earlier,
                 coalesce(max(x.absent), 0) absent, max(x.opened) opened from every x group by x.class, x.student having max(x.name) is not null),
  -- For each class: whether it takes roll here, and since when a student has been quiet. A class nobody opens here says nothing about one student.
  cl as materialized (select c.id, p_attendance and exists (select 1 from attendance_rolls r where r.class = c.id and r.day >= k.month) as roll, q.since, case when k.watch then (select set_at::date from settings where key = 'lms_last_opened') end as turned_on
             from k, classes c left join lateral (select _quiet_since(c.campus) as since) q on (select watch from k) where c.id = any (p_classes)),
  used as materialized (select cl.id from cl where exists (select 1 from class_last_opened o where o.class = cl.id and o.last_day >= cl.since))
  select o.class, o.student, o.name, o.missing, o.late, o.missing_all, o.average, o.recent, o.earlier, o.absent, cl.roll, o.opened,
         array_remove(array[
           case when k.few > 0 and o.missing + o.late >= k.few then
             concat_ws(' and ', case when o.missing > 0 then _n_words(o.missing, 'piece', 'pieces') || ' of work missing' end, case when o.late > 0 then case when o.missing > 0 then o.late::text else _n_words(o.late, 'piece', 'pieces') || ' of work' end || ' turned in late' end) || ' since ' || to_char(k.today - k.days + 1, 'FMMon FMDD') end,
           case when o.average < k.pass then format('Average %s, below %s', trim_scale(o.average), trim_scale(k.pass)) end,
           case when k.fall > 0 and o.earlier - o.recent >= k.fall then format('Recent scores average %s, down from %s', o.recent, o.earlier) end,
           case when k.away > 0 and o.absent >= k.away then _n_words(o.absent, 'day', 'days') || ' absent this month' end,
           case when o.class in (select id from used) and coalesce(o.opened, cl.turned_on) < cl.since then
             case when o.opened is null then 'Has not opened class work here since ' || to_char(cl.turned_on, 'FMMon FMDD') else 'Last opened class work here on ' || to_char(o.opened, 'FMMon FMDD') end end], null)
    from one o join cl on cl.id = o.class cross join k
$$;

-- What puts a student on the list, with this district's own numbers
create function _behind_rule(p_attendance boolean) returns text language sql stable security definer set search_path = public as $$
  select 'A student is on this list for any of these: ' || array_to_string(array_remove(array[
    case when _behind_n('lms_behind_missing', 2) > 0 then format('%s or more pieces of work missing or late, of the work due in the last %s days', _behind_n('lms_behind_missing', 2), _behind_n('lms_behind_days', 21)) end,
    format('an average below %s', trim_scale(_behind_n('lms_passing_average', 70))),
    case when _behind_n('lms_behind_drop', 10) > 0 then format('scores in the last %s days that average %s or more points lower than the ones before', _behind_n('lms_behind_days', 21), _behind_n('lms_behind_drop', 10)) end,
    case when p_attendance and _behind_n('lms_behind_absent', 3) > 0 then format('%s or more days absent this month', _behind_n('lms_behind_absent', 3)) end,
    case when _last_opened_on() and _behind_n('lms_behind_quiet', 10) > 0 then format('no class work opened here in %s school days', _behind_n('lms_behind_quiet', 10)) end], null), '; ')
    || '. Your district sets these numbers. They are facts to start a conversation, not a prediction.'
$$;

-- ===========================================================================
-- 3. The screen, for the website and the phone
-- ===========================================================================
create function _behind_section(p_title text, p_rows jsonb, p_table jsonb, p_empty text, p_attendance boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_sec(p_title, p_rows, p_empty, jsonb_build_object('table', case when p_rows is not null then _sc_table(
    array_remove(array['Student', 'Why', 'Missing or late lately', 'Average', case when p_attendance then 'Days absent this month' end, case when _last_opened_on() then 'Last opened class work' end, 'Family last reached'], null), p_table) end))
$$;
-- One class's students. p_some: true for those with a reason, false for the rest, null for both
create function _behind_list(p_class uuid, p_attendance boolean, p_some boolean, p_title text, p_empty text) returns jsonb language sql stable security definer set search_path = public as $$
  with r as (select b.*, f.day fday, f.how fhow from _behind_rows(array[p_class], p_attendance) b left join lateral _family_reached(b.student, p_attendance) f on true
              where p_some is null or p_some = (cardinality(b.reasons) > 0)),
  s as (select r.*, row_number() over (order by cardinality(reasons) desc, name, student) o,
               case when fday is null then 'Nothing on record' else to_char(fday, 'FMMon FMDD') || ', ' || fhow end reached from r)
  select _behind_section(p_title,
    (select jsonb_agg(_gc_row(jsonb_build_object('id', class || ':' || student, 'title', name,
        'detail', concat_ws('. ', case when cardinality(reasons) > 0 then array_to_string(reasons, '. ') else concat_ws(', ', coalesce('Average ' || trim_scale(average), 'No average yet'), case when missing_all > 0 then missing_all || ' missing' end) end,
                                   case when fday is null then 'No one has reached the family here yet' else 'Family last reached ' || reached end) || '.',
        'open', jsonb_build_object('screen', 'Falling behind', 'ref', class || ':' || student))) order by o) from s),
    (select jsonb_agg(to_jsonb(array_remove(array[name, coalesce(nullif(array_to_string(reasons, '. '), ''), 'No reason right now'), case when missing + late = 0 then '0' else concat_ws(', ', case when missing > 0 then missing || ' missing' end, case when late > 0 then late || ' late' end) end,
        coalesce(trim_scale(average)::text, 'None yet'), case when p_attendance then case when roll then absent::text else 'No roll here' end end, case when _last_opened_on() then coalesce(to_char(opened, 'FMMon FMDD'), 'Not yet') end, reached], null)) order by o) from s),
    p_empty, p_attendance)
$$;

create function _behind_student(p_class uuid, p_student uuid, p_teacher boolean, p_attendance boolean) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); b record; s students; c classes; f record; n progress_notices; homes jsonb; due boolean; whom text;
begin
  select * into b from _behind_rows(array[p_class], p_attendance, p_student); if b.student is null then return null; end if;
  select * into s from students where id = p_student; select * into c from classes where id = p_class;
  select * into f from _family_reached(p_student, p_attendance);
  select * into n from progress_notices where class = p_class and student = p_student and status <> 'exempt' order by created_at desc limit 1;
  due := exists (select 1 from _notices_needed(array[p_class]) x where x.student = p_student);
  if p_teacher and _family_messages_open() and exists (select 1 from _teachers_of(p_student) x where x.person = me) then
    select jsonb_agg(jsonb_build_object('value', p_student || ':' || g.id, 'label', g.full_name) order by g.full_name) into homes
      from student_guardians sg join guardians g on g.id = sg.guardian where sg.student = p_student and sg.active and sg.identity_verified and _family_may_talk(p_student, g.id);
  end if;
  whom := case when p_teacher then 'Progress notices' else 'Notice tracker' end;
  return jsonb_build_object('title', s.first_name || ' ' || s.last_name, 'intro', format('Grade %s, in %s.', s.grade, c.name), 'private', true, 'back', jsonb_build_object('label', 'Everyone', 'screen', 'Falling behind'),
    'note', case when not p_teacher then 'You are reading this as a campus leader. It is logged.' end,
    'actions', case when homes is not null then jsonb_build_array(_gc_a('write', 'Write to the family', 'write_to_a_family', '{"p_mark":"{new}"}',
        jsonb_build_array(_gc_f('p_who', 'Who', 'choice', true, null, jsonb_build_object('options', homes, 'help', 'Each parent has a conversation of their own. They can''t see each other''s.')),
          _gc_f('p_body', 'Message', 'long', true, null, '{"help":"Leave out home addresses, phone numbers and anything another parent told you."}')), '{"submit":"Send","done":"Sent.","style":"primary"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(
      _gc_sec('Why', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'why' || o, 'title', x)) order by o) from unnest(b.reasons) with ordinality z(x, o)), 'No reason right now.', jsonb_build_object('footer', _behind_rule(p_attendance))),
      _gc_sec('Work that is missing or late', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.assignment, 'title', q.title, 'detail', case when q.due is not null then 'Due ' || _fs_time(q.due) else 'No due date' end,
            'status', case when q.state = 'missing' then 'Missing' else 'Turned in late' end, 'open', case when p_teacher then case when a.kind = 'quiz' then jsonb_build_object('screen', 'Quizzes', 'ref', q.assignment) else jsonb_build_object('screen', 'Grade work', 'ref', q.assignment || '/' || p_student) end end)) order by q.due desc nulls last)
          from _class_squares(array[p_class], p_student) q join assignments a on a.id = q.assignment where q.visible and (q.state = 'missing' or (q.late and q.state in ('submitted_late', 'graded', 'returned')))), 'Nothing is missing or late.'),
      _gc_sec('What is on record', jsonb_build_array(
        _gc_row(jsonb_build_object('id', 'average', 'title', 'Average', 'detail', 'Only graded work counts', 'value', coalesce(trim_scale(b.average)::text, 'None yet'))),
        _gc_row(jsonb_build_object('id', 'lately', 'title', 'Recent scores and the ones before', 'detail', format('A plain average of the scores on work due in the last %s days, and before that', _behind_n('lms_behind_days', 21)),
          'value', case when b.recent is null or b.earlier is null then 'Too few scores' else format('%s, was %s', b.recent, b.earlier) end)))
        || case when p_attendance then jsonb_build_array(_gc_row(jsonb_build_object('id', 'absent', 'title', 'Days absent this month', 'value', case when b.roll then b.absent::text else 'No roll taken here' end))) else '[]'::jsonb end
        || case when _last_opened_on() then jsonb_build_array(_gc_row(jsonb_build_object('id', 'opened', 'title', 'Last opened class work here', 'detail', 'Work on paper and work at a friend''s house don''t show', 'value', coalesce(to_char(b.opened, 'FMMon FMDD'), 'Not yet')))) else '[]'::jsonb end
        || jsonb_build_array(_gc_row(jsonb_build_object('id', 'family', 'title', 'Family last reached', 'detail', case when f.day is not null then 'By ' || f.how end, 'value', coalesce(to_char(f.day, 'FMMon FMDD'), 'Nothing on record'))))),
      _gc_sec('What you can do', jsonb_build_array(_gc_row(jsonb_build_object('id', 'notice', 'title', 'Progress notice', 'open', jsonb_build_object('screen', whom),
          'detail', case when n.id is null and due then 'Below the district''s line in this subject, and none has gone out lately' when n.id is null then 'None for this class yet' when n.status = 'draft' then 'A draft is waiting to be sent'
                         when n.ack_at is not null then 'Sent ' || to_char(n.sent_at at time zone _tz(), 'FMMon FMDD') || ' and signed' else 'Sent ' || to_char(n.sent_at at time zone _tz(), 'FMMon FMDD') || ', not signed yet' end)))
        || case when p_teacher and homes is null then jsonb_build_array(_gc_row(jsonb_build_object('id', 'office', 'title', 'Writing to the family', 'detail', 'No one at home can get messages here. The campus office can help you reach them.'))) else '[]'::jsonb end)));
end $$;

create function _behind_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r text := p_args ->> 'ref'; mine uuid[]; lead boolean; att boolean; scope uuid[]; camp uuid; cls uuid; stu uuid; teacher boolean; secs jsonb := '[]'; quiet text; pick jsonb; tiles jsonb := '[]'; opts jsonb; out jsonb; x record; q text := nullif(trim(coalesce(p_args ->> 'q', '')), ''); many int := 0; seen uuid[];
begin
  if me is null then return null; end if;
  -- Only a superintendent who has not read the notice: without it their wider reach stops at every student record
  if not record_notice_pass('student') then
    return jsonb_build_object('intro', 'Students who may need a hand, from the gradebook and the roll.', 'note', 'Open the student records notice first. It shows when you open Students or Gradebook.', 'sections', '[]'::jsonb, 'tiles', '[]'::jsonb, 'empty', 'Nothing is shown until then.');
  end if;
  mine := array(select c.id from classes c where c.status = 'active' and c.id in (select _classes_of(me)));
  lead := has_capability(me, 'learning.campus.view');
  if not lead and not has_capability(me, 'learning.class.teach') then return null; end if;
  scope := case when lead then campus_scope(me) else '{}' end;
  att := has_capability(me, 'sis.attendance.manage');

  -- One class, or one student in it
  if r ~ '^[0-9a-f-]{36}(:[0-9a-f-]{36})?$' then
    cls := split_part(r, ':', 1)::uuid; stu := nullif(split_part(r, ':', 2), '')::uuid;
    if exists (select 1 from classes where id = cls and status = 'active') then
      teacher := cls = any (mine);
      if not teacher and not (lead and (select campus from classes where id = cls) = any (scope)) then return null; end if;
      if not teacher then perform write_audit('learning.behind.view', 'Allowed', format('class %s%s (campus walkthrough)', cls, coalesce(' student ' || stu, ''))); end if;
      if stu is not null then return _behind_student(cls, stu, teacher, teacher or att); end if;
      secs := jsonb_build_array(_behind_list(cls, teacher or att, true, 'Worth a look', 'No one in this class is on the list.'), _behind_list(cls, teacher or att, false, 'Everyone else', 'Every student in this class is on the list.'));
      select jsonb_build_object('title', c.name, 'intro', case when teacher then 'Everyone in this class. The students with the most reasons are first.' else 'Taught by ' || coalesce((select string_agg(p.full_name, ', ' order by p.full_name) from class_staff s join people p on p.id = s.person
                where s.class = c.id and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= current_date)), 'no one yet') || '.' end) into out from classes c where c.id = cls;
      return out || jsonb_build_object('note', case when not teacher then 'You are reading this as a campus leader. It is logged.' end, 'private', true, 'back', jsonb_build_object('label', 'All classes', 'screen', 'Falling behind'), 'tiles', '[]'::jsonb,
        'sections', secs || jsonb_build_array(_gc_sec('How this list is made', '[]', null, jsonb_build_object('text', _behind_rule(teacher or att)))));
    end if;
    camp := cls;
  elsif r is not null then return null;
  end if;

  -- A teacher: each class, and only the students with a reason
  if cardinality(mine) > 0 and camp is null then
    for x in select c.id, c.name, (select count(*) from _behind_rows(array[c.id], true) b where cardinality(b.reasons) > 0) n from classes c where c.id = any (mine) order by c.period nulls last, c.name loop
      if x.n > 0 then secs := secs || jsonb_build_array(_behind_list(x.id, true, true, x.name, '')); else quiet := concat_ws(', ', quiet, x.name); end if;
    end loop;
    if quiet is not null then secs := secs || jsonb_build_array(_gc_sec('No one on the list', '[]', null, jsonb_build_object('text', quiet))); end if;
    select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.name, 'detail', 'Everyone in it, on the list or not', 'open', jsonb_build_object('screen', 'Falling behind', 'ref', c.id))) order by c.period nulls last, c.name) into opts from classes c where c.id = any (mine);
    secs := secs || jsonb_build_array(_gc_sec('A whole class', opts));
  end if;

  -- A campus leader: counts first, and names after a class is opened
  if lead and cardinality(scope) > 0 and (camp is not null or cardinality(mine) = 0 or p_args ->> 'ref' is null) then
    if camp is not null and not camp = any (scope) then return null; end if;
    camp := coalesce(camp, (select l.id from records l where l.id = any (scope) and exists (select 1 from classes c where c.campus = l.id and c.status = 'active') order by l.name limit 1));
    if cardinality(scope) > 1 then
      select jsonb_build_object('label', 'Campus', 'ref', camp, 'options', jsonb_agg(jsonb_build_object('value', l.id, 'label', l.name) order by l.name)) into pick from records l where l.id = any (scope);
    end if;
    perform write_audit('learning.behind.view', 'Allowed', format('campus %s, counts (campus walkthrough)', camp));
    -- A large campus is read 120 classes at a time, so the page always opens; a search finds the rest
    many := (select count(*) from classes c where c.campus = camp and c.status = 'active');
    seen := array(select c.id from classes c where c.campus = camp and c.status = 'active' and (q is null or position(lower(q) in lower(c.name)) > 0
              or exists (select 1 from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' and position(lower(q) in lower(p.full_name)) > 0)) order by c.name, c.id limit 120);
    with b as materialized (select * from _behind_rows(seen, att)),
    g as (select b.class, count(*) n, count(*) filter (where cardinality(b.reasons) > 0) k from b group by b.class)
    select case when many > 120 or q is not null then '[]' else jsonb_build_array(_gc_tile('Students with a reason', (select count(distinct student) from b where cardinality(reasons) > 0)::text, null, 'of ' || (select count(distinct student) from b)),
             _gc_tile('Work missing or late', (select count(distinct student) from b where missing + late >= greatest(1, _behind_n('lms_behind_missing', 2)))::text),
             _gc_tile(format('Average below %s', trim_scale(_behind_n('lms_passing_average', 70))), (select count(distinct student) from b where average < _behind_n('lms_passing_average', 70))::text)) end,
           (select jsonb_agg(_gc_row(jsonb_build_object('id', g.class, 'title', c.name, 'detail', (select string_agg(p.full_name, ', ' order by p.full_name) from class_staff s join people p on p.id = s.person where s.class = c.id and s.role = 'teacher' and (s.ends_on is null or s.ends_on >= current_date)),
               'value', format('%s of %s', g.k, g.n), 'open', jsonb_build_object('screen', 'Falling behind', 'ref', g.class))) order by c.name) from g join classes c on c.id = g.class)
      into tiles, opts;
    secs := secs || jsonb_build_array(_gc_sec(coalesce('Classes at ' || (select name from records where id = camp), 'Your campus'), opts, case when q is null then 'No classes here yet.' else 'No class or teacher by that name.' end,
      jsonb_build_object('footer', concat_ws(' ', case when cardinality(seen) = 120 and many > 120 then format('This shows 120 of %s classes. Search for a class or a teacher to see another.', many) end, 'How many students are on the list, of everyone in the class. Open a class for the names. Each opening is logged.'))));
  end if;
  if secs = '[]' then return jsonb_build_object('intro', 'Students who may need a hand, from the gradebook and the roll.', 'empty', 'You don''t have a class this term.', 'tiles', tiles, 'sections', secs); end if;
  return jsonb_build_object('intro', 'Students who may need a hand, from what the gradebook and the roll already say.', 'private', true, 'pick', pick, 'search', case when many > 12 then jsonb_build_object('prompt', 'Find a class or a teacher', 'q', q) end, 'tiles', tiles,
    'sections', secs || jsonb_build_array(_gc_sec('How this list is made', '[]', null, jsonb_build_object('text', _behind_rule(cardinality(mine) > 0 or att)))));
end $$;
-- Reading only, so the superintendent's wider reach holds (0224); the mark goes back to what it was
create function learning_falling_behind_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public set jit = off as $$
declare was text := coalesce(current_setting('k12.reading', true), ''); r jsonb;
begin
  perform set_config('k12.reading', 'on', true);
  r := _behind_screen(p_args);
  perform set_config('k12.reading', was, true);
  return r;
end $$;

-- ===========================================================================
-- 4. What a student and a family see: their own missing work, in plain words, and what is kept
-- ===========================================================================
create function _missing_said(p_classes jsonb) returns text language sql immutable set search_path = public as $$
  select case count(*) when 0 then null when 1 then '1 piece of work is missing.' else count(*) || ' pieces of work are missing.' end
    from jsonb_array_elements(coalesce(p_classes, '[]')) c, jsonb_array_elements(coalesce(c -> 'work', '[]')) w where w ->> 'state' = 'missing'
$$;
select pg_temp.swap('family_screen(uuid,text,text,text)', $x$format('%s''s classes. Open one to see the work.', s.first_name)$x$, $x$concat_ws(' ', format('%s''s classes. Open one to see the work.', s.first_name), _missing_said(r -> 'classes'))$x$);
select pg_temp.swap('family_screen(uuid,text,text,text)', $x$out := jsonb_build_object('intro', concat_ws(' ', format('%s''s classes.$x$, $x$out := jsonb_build_object('note', r ->> 'opened_said', 'intro', concat_ws(' ', format('%s''s classes.$x$);
select pg_temp.swap('student_screen(text,text,text)', $x$jsonb_build_object('intro', 'Your classes and your average in each.',$x$, $x$jsonb_build_object('note', h ->> 'opened_said', 'intro', concat_ws(' ', 'Your classes and your average in each.', _missing_said(h -> 'classes')),$x$);
select pg_temp.swap('family_grades(uuid)', $x$'classes', _student_classes(p_student));$x$, $x$'classes', _student_classes(p_student), 'opened_said', _opened_said(null, p_student));$x$);
select pg_temp.swap('student_home()', $x$    'classes', mine,$x$, $x$    'classes', mine, 'opened_said', _opened_said(null, me),$x$);
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$'intro', concat_ws(' ', 'Taught by ' || (c ->> 'teacher') || '.', _fs_text(cls ->> 'intro')),$x$,
  $x$'intro', concat_ws(' ', 'Taught by ' || (c ->> 'teacher') || '.', _missing_said(jsonb_build_array(c)), _fs_text(cls ->> 'intro')), 'note', d ->> 'opened_said',$x$);

revoke all on function _behind_n(text, numeric), _last_opened_on(), _opened_class(uuid, uuid), _opened_said(uuid, uuid), _last_opened_sweep(), _quiet_since(uuid), _family_reached(uuid, boolean),
  _behind_rows(uuid[], boolean, uuid), _behind_rule(boolean), _behind_section(text, jsonb, jsonb, text, boolean), _behind_list(uuid, boolean, boolean, text, text), _behind_student(uuid, uuid, boolean, boolean), _behind_screen(jsonb),
  learning_falling_behind_screen(jsonb), _missing_said(jsonb) from public, anon, authenticated;

select _register_provider('screen', 'learning.falling_behind', 'learning', 'learning_falling_behind_screen(jsonb)', 'learning/Falling behind');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Falling behind', array['cap:learning.class.teach', 'cap:learning.campus.view']::text[]);
select _register_app_screen('learning', 'Falling behind', 'Teaching and Learning', 'Falling behind', 'hand.raised', '_app_menu_may(text,text)', 35);
select _hand_functions_to_app();
