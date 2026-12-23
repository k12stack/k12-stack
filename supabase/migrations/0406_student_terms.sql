-- 0406 Semesters, and rooms (docs/work-orders/2026-12-23-student-record.md). Student Records, module `student`.
--
-- A school year may have terms: two semesters, three trimesters, a summer term. A section belongs to one term or to the whole
-- year, and two classes clash only when their days overlap. A room holds one class at a time, except the ones the district
-- lists as shared. Publishing sends each class to the classroom with its own dates, so a fall class ends by itself.

insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('sis_shared_rooms', '"Gym, Cafeteria, Library, Auditorium, Field"', 'A district choice: rooms that hold more than one class in the same period, with commas between them.', 'Scheduling', 'Rooms that classes share', 'text', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create table school_terms (
  id        uuid primary key default gen_random_uuid(),
  year      uuid not null references school_years(id),
  seq       int not null default 1,
  name      text not null,
  starts_on date not null, ends_on date not null check (ends_on > starts_on)
);
select _org_table('school_terms');
create unique index school_terms_name on school_terms (org_id, year, name);
create policy st_read on school_terms for select to authenticated using (true);
create policy superintendent_reads on school_terms for select to authenticated using ((select reads_all()));
grant select on school_terms to authenticated;
alter table schedule_sections add column if not exists term uuid references school_terms(id);     -- null: the whole year

create or replace function save_school_term(p_year uuid, p_name text, p_starts date, p_ends date, p_id uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare y school_years; id_ uuid;
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.term.save', 'Setting up terms isn''t part of your role.', p_name); end if;
  select * into y from school_years where id = p_year;
  if y.id is null or y.status = 'Closed' then return jsonb_build_object('allowed', false, 'reason', 'Pick a year that isn''t closed.'); end if;
  if coalesce(trim(p_name), '') = '' or p_starts is null or p_ends is null or p_ends <= p_starts then return jsonb_build_object('allowed', false, 'reason', 'A term needs a name, a first day and a later last day.'); end if;
  if p_starts < y.starts_on then return jsonb_build_object('allowed', false, 'reason', format('%s starts %s. A term starts on or after it.', y.name, to_char(y.starts_on, 'FMMonth FMDD, YYYY'))); end if;
  if exists (select 1 from school_terms where year = y.id and lower(name) = lower(trim(p_name)) and id is distinct from p_id) then return jsonb_build_object('allowed', false, 'reason', 'That year already has a term by that name.'); end if;
  if p_id is null then insert into school_terms (year, name, starts_on, ends_on) values (y.id, trim(p_name), p_starts, p_ends) returning id into id_;
  else
    update school_terms set name = trim(p_name), starts_on = p_starts, ends_on = p_ends where id = p_id and year = y.id returning id into id_;
    if id_ is null then return jsonb_build_object('allowed', false, 'reason', 'No such term.'); end if;
    update schedule_sections set status = 'Draft' where term = id_ and status = 'Published';            -- its dates go out with the next publish
  end if;
  update school_terms t set seq = x.n from (select id, row_number() over (order by starts_on, ends_on) n from school_terms where year = y.id) x where x.id = t.id and t.seq <> x.n;
  perform write_audit('sis.term.save', 'Allowed', format('%s %s', y.name, trim(p_name)));
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create or replace function remove_school_term(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.calendar.manage') then return refuse('sis.term.remove', 'Setting up terms isn''t part of your role.', p_id::text); end if;
  if exists (select 1 from schedule_sections where term = p_id) then return jsonb_build_object('allowed', false, 'reason', 'Sections use this term. Move them first.'); end if;
  delete from school_terms where id = p_id;
  perform write_audit('sis.term.remove', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- Do two terms share any day? The whole year (null) meets every term of it except one that starts after the year ends, such as summer.
create or replace function _terms_meet(p_year uuid, a uuid, b uuid) returns boolean language sql stable security definer set search_path = public as $$
  select a is not distinct from b or exists (
    select 1 from school_years y left join school_terms ta on ta.id = a left join school_terms tb on tb.id = b
     where y.id = p_year and coalesce(ta.starts_on, y.starts_on) <= coalesce(tb.ends_on, y.ends_on) and coalesce(tb.starts_on, y.starts_on) <= coalesce(ta.ends_on, y.ends_on))
$$;
create or replace function _shared_room(p_room text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from regexp_split_to_table(coalesce(_setting('sis_shared_rooms') #>> '{}', ''), ',') r where trim(r) <> '' and lower(trim(p_room)) = lower(trim(r)))
$$;

drop function save_schedule_section(uuid, uuid, uuid, text, text, uuid, text, int, uuid);
create function save_schedule_section(p_year uuid, p_campus uuid, p_course uuid, p_section text, p_period text, p_teacher uuid default null, p_room text default null, p_seats int default null, p_id uuid default null, p_term uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare id_ uuid := p_id; seats_ int := coalesce(p_seats, (_setting('sis_schedule_default_seats') #>> '{}')::int, 25); room_ text := nullif(trim(p_room), ''); other text;
begin
  if not _sis_campus_ok(p_campus, 'sis.schedule.manage') then return refuse('sis.schedule.section', 'Building the schedule at that campus isn''t part of your role.', p_campus::text); end if;
  if coalesce(trim(p_section), '') = '' or coalesce(trim(p_period), '') = '' or seats_ < 1 then return jsonb_build_object('allowed', false, 'reason', 'A section needs a section number, a period and at least one seat.'); end if;
  if p_term is not null and not exists (select 1 from school_terms where id = p_term and year = p_year) then return jsonb_build_object('allowed', false, 'reason', 'That term isn''t in this school year.'); end if;
  -- The same course and section number again is a change to that section
  if id_ is null then select id into id_ from schedule_sections where year = p_year and campus = p_campus and course = p_course and section = trim(p_section);
  elsif not exists (select 1 from schedule_sections where id = id_ and year = p_year and campus = p_campus) then return jsonb_build_object('allowed', false, 'reason', 'That section isn''t at this campus.');
  elsif exists (select 1 from schedule_sections s where s.year = p_year and s.campus = p_campus and s.course = (select course from schedule_sections where id = id_) and s.section = trim(p_section) and s.id <> id_) then
    return jsonb_build_object('allowed', false, 'reason', 'That course already has a section by that number.'); end if;
  if p_teacher is not null and exists (select 1 from schedule_sections s where s.year = p_year and s.teacher = p_teacher and s.period = trim(p_period) and s.id is distinct from id_ and _terms_meet(p_year, s.term, p_term)) then
    return jsonb_build_object('allowed', false, 'reason', 'That teacher already has a section that period.'); end if;
  if room_ is not null and not _shared_room(room_) then
    select c.title into other from schedule_sections s join courses c on c.id = s.course where s.year = p_year and s.campus = p_campus and s.period = trim(p_period) and lower(trim(s.room)) = lower(room_) and s.id is distinct from id_ and _terms_meet(p_year, s.term, p_term) limit 1;
    if other is not null then return jsonb_build_object('allowed', false, 'reason', format('%s already has %s that period.', room_, other)); end if;
  end if;
  if id_ is null then
    insert into schedule_sections (year, campus, course, section, period, teacher, room, seats, term) values (p_year, p_campus, p_course, trim(p_section), trim(p_period), p_teacher, room_, seats_, p_term) returning id into id_;
  else
    if exists (select 1 from schedule_seats t join schedule_seats o on o.student = t.student and o.ends_on is null and o.section <> t.section join schedule_sections os on os.id = o.section
                where t.section = id_ and t.ends_on is null and os.period = trim(p_period) and os.year = p_year and _terms_meet(p_year, os.term, p_term)) then
      return jsonb_build_object('allowed', false, 'reason', 'Moving this section to that period would double-book a student in it.'); end if;
    update schedule_sections set section = trim(p_section), period = trim(p_period), teacher = p_teacher, room = room_, seats = seats_, term = p_term, status = 'Draft' where id = id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- Rooms, teachers and students booked twice already: a schedule built before rooms were checked, or a term whose dates changed
create or replace function _schedule_clashes(p_year uuid, p_scope uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(j), '[]') from (
    select jsonb_build_object('kind', 'room', 'what', a.room, 'period', a.period, 'one', ca.title || ' ' || a.section, 'two', cb.title || ' ' || b.section, 'campus', a.campus) j
      from schedule_sections a join schedule_sections b on b.year = a.year and b.campus = a.campus and b.period = a.period and lower(trim(b.room)) = lower(trim(a.room)) and b.id > a.id join courses ca on ca.id = a.course join courses cb on cb.id = b.course
     where a.year = p_year and a.campus = any (p_scope) and not _shared_room(a.room) and _terms_meet(p_year, a.term, b.term)
    union all
    select jsonb_build_object('kind', 'teacher', 'what', (select full_name from people where id = a.teacher), 'period', a.period, 'one', ca.title || ' ' || a.section, 'two', cb.title || ' ' || b.section, 'campus', a.campus)
      from schedule_sections a join schedule_sections b on b.year = a.year and b.teacher = a.teacher and b.period = a.period and b.id > a.id join courses ca on ca.id = a.course join courses cb on cb.id = b.course
     where a.year = p_year and a.campus = any (p_scope) and _terms_meet(p_year, a.term, b.term)
    union all
    select jsonb_build_object('kind', 'student', 'what', count(*) || case when count(*) = 1 then ' student' else ' students' end, 'period', a.period, 'one', ca.title || ' ' || a.section, 'two', cb.title || ' ' || b.section, 'campus', a.campus)
      from schedule_sections a join schedule_seats sa on sa.section = a.id and sa.ends_on is null join schedule_seats sb on sb.student = sa.student and sb.ends_on is null and sb.section > a.id
      join schedule_sections b on b.id = sb.section and b.year = a.year and b.period = a.period join courses ca on ca.id = a.course join courses cb on cb.id = b.course
     where a.year = p_year and a.campus = any (p_scope) and _terms_meet(p_year, a.term, b.term) group by a.id, b.id, a.period, a.section, a.campus, ca.title, cb.title, b.section limit 100) x
$$;

-- The rest of the scheduler, told about terms. Each change is checked against the function as it stands, so a change made
-- elsewhere stops this migration instead of being lost.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'terms: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
do $do$ begin
  perform pg_temp.swap('_seat_problem(uuid, uuid)', $x$and o.year = s.year and o.period = s.period)$x$, $x$and o.year = s.year and o.period = s.period and _terms_meet(s.year, o.term, s.term))$x$);
  -- a one-semester class starts with its term
  perform pg_temp.swap('run_scheduler(uuid, uuid)', $x$greatest(current_date, (select starts_on from school_years where id = p_year))$x$,
    $x$greatest(current_date, coalesce((select t.starts_on from schedule_sections s join school_terms t on t.id = s.term where s.id = sec), (select starts_on from school_years where id = p_year)))$x$);
  perform pg_temp.swap('publish_schedule(uuid, uuid)', $x$'teacher', s.teacher,$x$, $x$'teacher', s.teacher,
           'term', (select jsonb_build_object('id', t.id, 'name', t.name, 'starts_on', t.starts_on, 'ends_on', t.ends_on) from school_terms t where t.id = s.term),$x$);
  perform pg_temp.swap('publish_schedule(uuid, uuid)', $x$|| ' - P' || s.period,$x$, $x$|| ' - P' || s.period || coalesce(', ' || (select t.name from school_terms t where t.id = s.term), ''),$x$);
  perform pg_temp.swap('schedule_overview(uuid)', $x$'room', sec.room, 'seats', sec.seats,$x$, $x$'room', sec.room, 'term_id', sec.term, 'term', (select name from school_terms where id = sec.term), 'teacher_id', sec.teacher, 'seats', sec.seats,$x$);
  perform pg_temp.swap('schedule_overview(uuid)', $x$jsonb_build_object('allowed', true, 'year',$x$, $x$jsonb_build_object('allowed', true, 'can_terms', has_capability(me.p, 'sis.calendar.manage'),
    'terms', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'starts_on', t.starts_on, 'ends_on', t.ends_on, 'sections', (select count(*) from schedule_sections s where s.term = t.id)) order by t.seq), '[]') from school_terms t where t.year = me.y),
    'clashes', _schedule_clashes(me.y, me.scope), 'year',$x$);
  perform pg_temp.swap('student_schedule(uuid)', $x$'room', s.room,$x$, $x$'room', s.room, 'term', (select name from school_terms where id = s.term), 'year', (select name from school_years where id = s.year),$x$);
end $do$;

-- Teaching and Learning's side: a class in a term belongs to that term's session, inside the year's
create or replace function learning_on_schedule_published(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; sess uuid; s jsonb; cls uuid; here uuid;
begin
  select payload into e from events where id = p_event;
  select id into sess from academic_sessions where kind = 'school_year' and starts_on = (e #>> '{year,starts_on}')::date and ends_on = (e #>> '{year,ends_on}')::date limit 1;
  if sess is null then select id into sess from academic_sessions where kind = 'school_year' and source_id = 'sis:' || (e #>> '{year,name}') limit 1; end if;
  if sess is null then
    insert into academic_sessions (name, kind, starts_on, ends_on, source_id) values (e #>> '{year,name}', 'school_year', (e #>> '{year,starts_on}')::date, (e #>> '{year,ends_on}')::date, 'sis:' || (e #>> '{year,name}'))
      returning id into sess;
  end if;
  for s in select * from jsonb_array_elements(e -> 'sections') loop
    here := sess;
    if s #>> '{term,id}' is not null then
      select id into here from academic_sessions where source_id = 'sis:term:' || (s #>> '{term,id}');
      if here is null then
        insert into academic_sessions (name, kind, parent, starts_on, ends_on, source_id)
          values (format('%s, %s', e #>> '{year,name}', s #>> '{term,name}'), 'semester', sess, (s #>> '{term,starts_on}')::date, (s #>> '{term,ends_on}')::date, 'sis:term:' || (s #>> '{term,id}')) returning id into here;
      else update academic_sessions set name = format('%s, %s', e #>> '{year,name}', s #>> '{term,name}'), starts_on = (s #>> '{term,starts_on}')::date, ends_on = (s #>> '{term,ends_on}')::date where id = here;
      end if;
    end if;
    select id into cls from classes where source_id = 'sis:' || (s ->> 'id');
    if cls is null then
      insert into classes (course, campus, session, section, period, name, source_id)
        values ((s ->> 'course')::uuid, (s ->> 'campus')::uuid, here, s ->> 'section', s ->> 'period', s ->> 'name', 'sis:' || (s ->> 'id'))
        on conflict (org_id, course, session, campus, section) do update set period = excluded.period, name = excluded.name, source_id = excluded.source_id returning id into cls;
    else update classes set period = s ->> 'period', name = s ->> 'name', session = here where id = cls;
    end if;
    update class_staff set ends_on = current_date where class = cls and role = 'teacher' and ends_on is null and person is distinct from (s ->> 'teacher')::uuid;
    if s ->> 'teacher' is not null then
      insert into class_staff (class, person, role) values (cls, (s ->> 'teacher')::uuid, 'teacher')
        on conflict (org_id, class, person, role) do update set ends_on = null;
    end if;
    -- A student leaves a one-term class on its last day without anyone doing it
    insert into class_enrollments (class, student, starts_on, ends_on)
      select distinct on (x.student) cls, x.student, x.starts_on, coalesce(x.ends_on, case when s #>> '{term,ends_on}' is not null then greatest(x.starts_on, (s #>> '{term,ends_on}')::date) end)
        from (select (k ->> 'student')::uuid student, (k ->> 'starts_on')::date starts_on, (k ->> 'ends_on')::date ends_on from jsonb_array_elements(s -> 'students') k) x
       order by x.student, x.ends_on desc nulls first, x.starts_on desc                                    -- someone who left and came back has two seats: the open one counts
      on conflict (org_id, class, student) do update set ends_on = excluded.ends_on where class_enrollments.ends_on is distinct from excluded.ends_on;
  end loop;
end $$;
revoke all on function learning_on_schedule_published(bigint), _terms_meet(uuid, uuid, uuid), _shared_room(text), _schedule_clashes(uuid, uuid[]) from public, anon, authenticated;
select _hand_functions_to_app();
