-- 0407 A student's past, brought in; and this system checked against the old one (docs/work-orders/2026-12-23-student-record.md).
-- Student Records, module `student`.
--
-- Three sheets bring in earlier years: enrollments, final grades and credit, and absences. A row sent twice is one row. Nothing
-- here touches the current year. Then a file of students from the old system can be compared with the records, field by field,
-- any time, and each check is kept as a count, so a district can see the differences reach zero before it switches.
--
-- NOT here: earlier discipline (it needs counsel and its own access rules), and the state's transcript and exchange files.

-- ------------------------------------------------------------------ one course, two half-year grades; a grade that isn't a number
alter table transcript_entries add column if not exists term text not null default '';      -- '' when the credit is for the whole year
alter table transcript_entries add column if not exists mark text;                         -- P, A, NG: kept as it was, never averaged
drop index transcript_entries_one;
create unique index transcript_entries_one on transcript_entries (org_id, student, year_name, course, term) where source = 'district';
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'history: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('finalize_year_grades(uuid,uuid)', $x$on conflict (org_id, student, year_name, course) where$x$, $x$on conflict (org_id, student, year_name, course, term) where$x$);
  perform pg_temp.swap('_transcript(uuid)', $x$'grade', t.grade, 'attempted'$x$, $x$'grade', t.grade, 'mark', t.mark, 'term', nullif(t.term, ''), 'attempted'$x$);
  perform pg_temp.swap('_transcript(uuid)', $x$order by t.course_title) entries$x$, $x$order by t.course_title, t.term) entries$x$);
end $do$;
alter table attendance drop constraint attendance_source_check;
alter table attendance add constraint attendance_source_check check (source in ('teacher', 'office', 'note', 'history'));

-- A pass mark earns its credit but has no number to average, so credits count every row and averages only the graded ones
do $do$ begin
  perform pg_temp.swap('_student_gpa(uuid)', $x$round(sum(t.grade * t.credit_attempted) / nullif(sum(t.credit_attempted), 0), 2),$x$, $x$round(sum(t.grade * t.credit_attempted) / nullif(sum(t.credit_attempted) filter (where t.grade is not null), 0), 2),$x$);
  perform pg_temp.swap('_student_gpa(uuid)', $x$* t.credit_attempted) / nullif(sum(t.credit_attempted), 0), 2) end$x$, $x$* t.credit_attempted) / nullif(sum(t.credit_attempted) filter (where t.grade is not null), 0), 2) end$x$);
  perform pg_temp.swap('_student_gpa(uuid)', $x$t.student = p_student and t.grade is not null and t.credit_attempted > 0$x$, $x$t.student = p_student and t.credit_attempted > 0$x$);
  -- Final grades go to the campus that taught the year, though the student may have moved up since
  perform pg_temp.swap('finalize_year_grades(uuid, uuid)', $x$and s.campus = p_campus and g.grade$x$,
    $x$and coalesce((select e.campus from enrollments e where e.student = g.student and e.year = p_year order by e.entered_on desc limit 1), s.campus) = p_campus and g.grade$x$);
end $do$;

-- ------------------------------------------------------------------ the three sheets
create or replace function _history_student(p_number text) returns uuid language plpgsql stable security definer set search_path = public as $$
declare s students;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then raise exception 'Earlier records are brought in by Student Services.'; end if;
  select * into s from students where local_id = trim(p_number);
  if s.id is null then raise exception 'There is no student with number %.', p_number; end if;
  if not (s.campus = any (_office_scope(current_person_id()))) then raise exception 'Student % isn''t at your campuses.', p_number; end if;
  return s.id;
end $$;

create or replace function _load_past_enrollment(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare sid uuid := _history_student(_cell(r, 'student_number')); y school_years; camp uuid; cur school_years; a date := _cell(r, 'entered_on')::date; b date := _cell(r, 'exited_on')::date;
begin
  select * into y from school_years where name = _cell(r, 'school_year');
  if y.id is null then raise exception 'There is no school year named %. Add it under Enrollment first.', _cell(r, 'school_year'); end if;
  select * into cur from school_years where status = 'Current';
  if y.status = 'Current' or y.starts_on >= coalesce(cur.starts_on, 'infinity') then raise exception '% isn''t an earlier year. This sheet is for years that are over.', y.name; end if;
  select id into camp from records where kind = 'location' and key = _cell(r, 'campus_key');
  if camp is null then raise exception 'There is no campus with key %.', _cell(r, 'campus_key'); end if;
  if b < a then raise exception 'The last day is before the first day.'; end if;
  if b >= coalesce(cur.starts_on, 'infinity') then raise exception 'The last day falls in the current year.'; end if;
  if exists (select 1 from enrollments where student = sid and not (year = y.id and entered_on = a) and daterange(entered_on, coalesce(exited_on, 'infinity'), '[]') && daterange(a, b, '[]')) then raise exception 'These days overlap an enrollment already on file.'; end if;
  if exists (select 1 from enrollments where student = sid and year = y.id and entered_on = a) then
    update enrollments set campus = camp, grade = _cell(r, 'grade'), exited_on = b, entry_code = _cell(r, 'entry_code'), exit_code = _cell(r, 'exit_code') where student = sid and year = y.id and entered_on = a;
  else
    insert into enrollments (student, year, campus, grade, entered_on, entry_code, exited_on, exit_code, created_by) values (sid, y.id, camp, _cell(r, 'grade'), a, _cell(r, 'entry_code'), b, _cell(r, 'exit_code'), current_person_id());
  end if;
  return format('%s in %s', _cell(r, 'student_number'), y.name);
end $$;

create or replace function _load_past_grade(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare sid uuid := _history_student(_cell(r, 'student_number')); c courses; g numeric; mark_ text; school_ text := _cell(r, 'school'); term_ text := coalesce(_cell(r, 'term'), ''); was uuid; yr text := _cell(r, 'school_year');
        tried numeric := _cell(r, 'credit_attempted')::numeric; got numeric := _cell(r, 'credit_earned')::numeric; raw text := rtrim(_cell(r, 'final_grade'), ' %'); title_ text; y school_years; cur date := (select starts_on from school_years where status = 'Current');
begin
  if yr = (select name from school_years where status = 'Current') then raise exception '% is the current year. Its grades come from teachers.', yr; end if;
  if school_ is null then
    -- One spelling of each year, or the same course would count twice
    select * into y from school_years where name = yr;
    if y.id is null then raise exception 'There is no school year named %. Add it under Enrollment first, or name the school if the credit came from somewhere else.', yr; end if;
    if y.starts_on >= coalesce(cur, 'infinity') then raise exception '% isn''t an earlier year. This sheet is for years that are over.', yr; end if;
  end if;
  if raw ~ '^[0-9]{1,3}(\.[0-9]{1,2})?$' then g := raw::numeric; if g > 120 then raise exception 'A final grade of % is too high.', raw; end if;
  elsif raw ~ '^[0-9]' then raise exception '% isn''t a grade this can read. Use a number with up to two decimals, or a letter.', raw;
  elsif raw is not null then mark_ := left(raw, 10); end if;
  if tried < 0 or got < 0 or got > tried then raise exception 'Credit earned can''t be more than credit attempted.'; end if;
  if _cell(r, 'course_code') is not null then select * into c from courses where code = _cell(r, 'course_code'); end if;
  title_ := coalesce(_cell(r, 'course_title'), c.title);
  -- The same course again replaces its row, even if the catalogue learned the course's code in between
  select id into was from transcript_entries t where t.student = sid and t.year_name = yr and t.term = term_ and t.school is not distinct from school_ and (t.source = 'district') = (school_ is null)
     and (t.course = c.id or (t.course is null and (lower(t.course_code) = lower(_cell(r, 'course_code')) or lower(t.course_title) = lower(title_)))) order by t.course is null limit 1;
  if was is null and exists (select 1 from transcript_entries t where t.student = sid and t.year_name = yr and (t.term = '') <> (term_ = '') and t.school is not distinct from school_
     and (t.course = c.id or lower(t.course_code) = lower(_cell(r, 'course_code')) or lower(t.course_title) = lower(title_))) then
    raise exception '% in % is already on file %. Use one way or the other, or its credit counts twice.', title_, yr, case when term_ = '' then 'by term' else 'for the whole year' end; end if;
  if was is not null then
    update transcript_entries set course = case when school_ is null then coalesce(c.id, course) end, course_code = coalesce(c.code, _cell(r, 'course_code')), course_title = title_, subject = coalesce(_cell(r, 'subject'), c.subject), grade = g, mark = mark_,
      credit_attempted = tried, credit_earned = got, entered_by = current_person_id(), entered_at = now() where id = was;
  else
    insert into transcript_entries (student, year_name, term, course, course_code, course_title, subject, grade, mark, credit_attempted, credit_earned, source, school, entered_by)
      values (sid, yr, term_, case when school_ is null then c.id end, coalesce(c.code, _cell(r, 'course_code')), title_, coalesce(_cell(r, 'subject'), c.subject), g, mark_, tried, got, case when school_ is null then 'district' else 'transfer' end, school_, current_person_id());
  end if;
  return format('%s: %s, %s', _cell(r, 'student_number'), _cell(r, 'course_title'), yr);
end $$;

create or replace function _load_past_absence(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare sid uuid := _history_student(_cell(r, 'student_number')); d date := _cell(r, 'day')::date; c text;
begin
  if d >= coalesce((select starts_on from school_years where status = 'Current'), 'infinity') then raise exception '% is in the current year. Enter it on Attendance.', d; end if;
  select code into c from attendance_codes where code = _cell(r, 'code');
  if c is null then raise exception 'There is no attendance code %.', _cell(r, 'code'); end if;
  if exists (select 1 from attendance where student = sid and day = d and class is null) then
    update attendance set code = c, minutes_late = _cell(r, 'minutes_late')::int, source = 'history', taken_by = current_person_id(), taken_at = now() where student = sid and day = d and class is null;
  else insert into attendance (student, day, code, minutes_late, source, taken_by) values (sid, d, c, _cell(r, 'minutes_late')::int, 'history', current_person_id()); end if;
  return format('%s on %s', _cell(r, 'student_number'), d);
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'transportation_drivers' then return _load_driver(r);$x$, $x$  when 'past_enrollments' then return _load_past_enrollment(r);
  when 'past_grades' then return _load_past_grade(r);
  when 'past_absences' then return _load_past_absence(r);
  when 'transportation_drivers' then return _load_driver(r);$x$);
end $do$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('past_enrollments', 'Earlier enrollments', 'Where each student was enrolled in years that are over. Load Students and add the earlier school years under Enrollment first. The current year isn''t touched. A row for the same student, year and first day replaces what is on file.', 'Student Services (Assistant Director and above)', '[{"name": "student_number", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-1001"}, {"name": "school_year", "required": true, "type": "text", "help": "The year''s name on the Enrollment screen.", "example": "2025-26"}, {"name": "campus_key", "required": true, "type": "location key", "help": "", "example": "RBE"}, {"name": "grade", "required": false, "type": "text", "help": "", "example": "3"}, {"name": "entered_on", "required": true, "type": "date", "help": "First day.", "example": "2025-08-13"}, {"name": "exited_on", "required": true, "type": "date", "help": "Last day.", "example": "2026-05-28"}, {"name": "entry_code", "required": false, "type": "text", "help": "The district''s own code.", "example": ""}, {"name": "exit_code", "required": false, "type": "text", "help": "The district''s own code.", "example": ""}]'::jsonb, 64),
  ('past_grades', 'Earlier final grades and credit', 'Final grades and credit from earlier years, for transcripts, averages and graduation plans. Add the earlier school years under Enrollment first. One row for each course, or for each semester when credit is given by semester. A letter or pass mark is kept as it is and never averaged. A row for the same student, year, term and course replaces what is on file.', 'Student Services (Assistant Director and above)', '[{"name": "student_number", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-1001"}, {"name": "school_year", "required": true, "type": "text", "help": "The year''s name on the Enrollment screen. Any name when the credit came from another school.", "example": "2025-26"}, {"name": "term", "required": false, "type": "text", "help": "Only when credit is by semester.", "example": ""}, {"name": "course_code", "required": false, "type": "text", "help": "The code in the course catalogue. Leave blank for a course it no longer has.", "example": "ALG1"}, {"name": "course_title", "required": true, "type": "text", "help": "", "example": "Algebra I"}, {"name": "subject", "required": false, "type": "text", "help": "The subject graduation plans count it under.", "example": "Mathematics"}, {"name": "final_grade", "required": false, "type": "number, letter or mark", "help": "", "example": "88"}, {"name": "credit_attempted", "required": true, "type": "number", "help": "", "example": "1"}, {"name": "credit_earned", "required": true, "type": "number", "help": "", "example": "1"}, {"name": "school", "required": false, "type": "text", "help": "Another school''s name when the credit came from there.", "example": ""}]'::jsonb, 65),
  ('past_absences', 'Earlier absences', 'Daily absences and tardies from years that are over. Load Attendance codes first. The current year isn''t touched.', 'Student Services (Assistant Director and above)', '[{"name": "student_number", "required": true, "type": "text", "help": "The district''s student number.", "example": "S-1001"}, {"name": "day", "required": true, "type": "date", "help": "", "example": "2025-10-14"}, {"name": "code", "required": true, "type": "attendance code", "help": "The district''s own code.", "example": "UA"}, {"name": "minutes_late", "required": false, "type": "number", "help": "", "example": ""}]'::jsonb, 66)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
update import_kinds set in_pieces = true where kind in ('past_enrollments', 'past_grades', 'past_absences');
insert into app_stack_imports (stack, kind) values ('student_records', 'past_enrollments'), ('student_records', 'past_grades'), ('student_records', 'past_absences') on conflict do nothing;

-- ------------------------------------------------------------------ this system beside the old one
create table old_system_checks (                    -- counts only: what was compared, how much agreed. The file itself is never kept
  id uuid primary key default gen_random_uuid(),
  filename text, rows_ int not null, same_ int not null, different int not null, not_here int not null, not_there int not null, fields jsonb not null default '{}',
  person uuid references people(id), at timestamptz not null default now()
);
select _org_table('old_system_checks');
revoke all on old_system_checks from authenticated, anon;

create or replace function _said_status(p text) returns text language sql immutable set search_path = public as $$
  select case when lower(trim(p)) in ('enrolled', 'active', 'a', 'e', 'yes', 'y', 'true', '1') then 'enrolled' when lower(trim(p)) in ('graduated', 'graduate', 'g', 'finished') then 'graduated'
              when lower(trim(p)) in ('withdrawn', 'inactive', 'i', 'w', 'no', 'n', 'false', '0', 'left') then 'withdrawn' end
$$;
-- Up to 2,000 students of a file at a time. A blank cell isn't compared. A birth date that differs is named, never shown.
create or replace function compare_students(p_rows jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare scope uuid[] := _office_scope(current_person_id()); r jsonb; s students; lines jsonb := '[]'; bad jsonb := '{}'; f record; same_ int := 0; diff int := 0; gone int := 0; hit boolean; earned numeric;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return jsonb_build_object('allowed', false, 'reason', 'Comparing with the old system is done by Student Services.'); end if;
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) not between 1 and 2000 then return jsonb_build_object('allowed', false, 'reason', 'Compare up to 2,000 students at a time.'); end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    s := null; select * into s from students where local_id = trim(r ->> 'student_number') and campus = any (scope);
    if s.id is null then
      gone := gone + 1; lines := lines || jsonb_build_object('number', left(r ->> 'student_number', 40), 'what', 'Not here');
      continue;
    end if;
    hit := false;
    for f in select * from (values
        ('First name', _plain_name(r ->> 'first_name'), _plain_name(s.first_name), r ->> 'first_name', s.first_name),
        ('Last name', _plain_name(r ->> 'last_name'), _plain_name(s.last_name), r ->> 'last_name', s.last_name),
        ('Birth date', nullif(trim(r ->> 'birth_date'), ''), s.birth_date::text, null, null),
        ('Grade', coalesce(_grade_no(r ->> 'grade')::text, upper(trim(r ->> 'grade'))), coalesce(_grade_no(s.grade)::text, upper(trim(s.grade))), r ->> 'grade', s.grade),
        ('Campus', lower(trim(r ->> 'campus_key')), (select lower(key) from records where id = s.campus), r ->> 'campus_key', (select key from records where id = s.campus)),
        ('Status', coalesce(_said_status(r ->> 'status'), lower(trim(r ->> 'status'))), s.status, r ->> 'status', s.status),
        ('Credits earned', case when trim(r ->> 'credits_earned') ~ '^[0-9]+(\.[0-9]+)?$' then trim_scale((r ->> 'credits_earned')::numeric)::text else lower(trim(r ->> 'credits_earned')) end,
           case when coalesce(trim(r ->> 'credits_earned'), '') <> '' then (select trim_scale(coalesce(sum(credit_earned), 0))::text from transcript_entries where student = s.id) end, r ->> 'credits_earned', null)) v(what, there, here, there_shown, here_shown) loop
      if coalesce(f.there, '') <> '' and f.there is distinct from f.here then
        hit := true; bad := jsonb_set(bad, array[f.what], to_jsonb(coalesce((bad ->> f.what)::int, 0) + 1));
        if jsonb_array_length(lines) < 500 then lines := lines || jsonb_strip_nulls(jsonb_build_object('number', s.local_id, 'student', s.id, 'name', s.last_name || ', ' || s.first_name, 'what', f.what,
            'there', left(f.there_shown, 80), 'here', case when f.what = 'Credits earned' then f.here else f.here_shown end)); end if;
      end if;
    end loop;
    if hit then diff := diff + 1; else same_ := same_ + 1; end if;
  end loop;
  return jsonb_build_object('allowed', true, 'checked', jsonb_array_length(p_rows), 'same', same_, 'different', diff, 'not_here', gone, 'fields', bad, 'lines', lines);
end $$;

-- After the last part: who is enrolled here and was in no part of the file. Keeps the counts of the whole check.
create or replace function finish_comparison(p_numbers text[], p_filename text, p_counts jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare scope uuid[] := _office_scope(current_person_id()); n int; lines jsonb;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.compare', 'Comparing with the old system is done by Student Services.', p_filename); end if;
  if coalesce(cardinality(p_numbers), 0) not between 1 and 250000 then return jsonb_build_object('allowed', false, 'reason', 'The file has no student numbers.'); end if;
  with here as (select s.* from students s left join (select distinct trim(x) x from unnest(p_numbers) x) f on f.x = s.local_id where s.status = 'enrolled' and s.campus = any (scope) and f.x is null)
  select count(*), coalesce((select jsonb_agg(jsonb_build_object('number', h.local_id, 'student', h.id, 'name', h.last_name || ', ' || h.first_name, 'what', 'Not in the file') order by h.last_name, h.first_name)
    from (select * from here order by last_name, first_name limit 500) h), '[]') into n, lines from here;
  insert into old_system_checks (filename, rows_, same_, different, not_here, not_there, fields, person)
    values (left(p_filename, 200), cardinality(p_numbers), coalesce((p_counts ->> 'same')::int, 0), coalesce((p_counts ->> 'different')::int, 0), coalesce((p_counts ->> 'not_here')::int, 0), n, coalesce(p_counts -> 'fields', '{}'), current_person_id());
  perform write_audit('sis.compare', 'Allowed', format('%s students compared', cardinality(p_numbers)));
  return jsonb_build_object('allowed', true, 'not_there', n, 'lines', lines);
end $$;
create or replace function comparison_history() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'students', (select count(*) from students where status = 'enrolled' and campus = any (student_campus_scope(current_person_id()))),
    'checks', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'at', c.at, 'by', (select full_name from people where id = c.person), 'filename', c.filename, 'rows', c.rows_, 'same', c.same_, 'different', c.different,
        'not_here', c.not_here, 'not_there', c.not_there, 'fields', c.fields) order by c.at desc), '[]') from (select * from old_system_checks order by at desc limit 50) c))
   where has_capability(current_person_id(), 'sis.calendar.manage')
$$;
insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'Compare', array['cap:sis.calendar.manage']::text[]) on conflict do nothing;
select _register_app_screen('student_records', 'Compare', 'Student Records', 'Compare with the old system', 'arrow.left.arrow.right.square', '_app_menu_may(text,text)', 88);

revoke all on function _history_student(text), _load_past_enrollment(jsonb), _load_past_grade(jsonb), _load_past_absence(jsonb), _said_status(text) from public, anon, authenticated;
select _hand_functions_to_app();
