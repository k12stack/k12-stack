-- 0451: Enrollment outlook, in Student Records (the gap plan of 2026-12-22, merge 2a).
--
-- How many students to plan for, by grade and campus, from the district's own counts. The method is the ordinary cohort
-- survival method, said in words on the screen: how many of last fall's third graders came back as fourth graders, over
-- the last few falls, carried forward. The middle figure uses the average of those years, the low and the high use the
-- lowest and highest year. Kindergarten comes from births the district loads, or from the average of its last three falls.
--   * Fewer than three falls of counts: no projection is shown.
--   * A number a person changes keeps the figure it replaced, who changed it and why.
--   * The screen says how close the same method came for the fall just counted.
--   * No student is named and none is looked up. Counts by campus and grade stay with the student records office; what is
--     shared with Finance is the district total by year (student.enrollment_outlook.shared).
--   * K12 Stack does not add anything it knows from elsewhere: a boundary, a new campus or a housing development is a
--     change a person makes, with the reason.

create table enrollment_history (
  fall int not null check (fall between 1990 and 2100),            -- the calendar year the school year starts in
  campus text not null,                                            -- the campus's location key
  grade text not null check (grade ~ '^(EE|PK|K|[1-9]|1[0-2])$'),
  students int not null check (students >= 0),
  source text not null,
  saved_by uuid references people(id) deferrable,
  saved_at timestamptz not null default now()
);
select _org_table('enrollment_history');
alter table enrollment_history add primary key (org_id, fall, campus, grade);
create table enrollment_births (
  fall int not null check (fall between 1990 and 2100),            -- the fall these children reach kindergarten
  births int not null check (births >= 0),
  source text not null,
  saved_by uuid references people(id) deferrable,
  saved_at timestamptz not null default now()
);
select _org_table('enrollment_births');
alter table enrollment_births add primary key (org_id, fall);
create sequence enrollment_outlook_seq;
create table enrollment_outlooks (
  id text not null default 'EO-' || nextval('enrollment_outlook_seq'),
  base_fall int not null,
  years int not null default 5 check (years between 1 and 10),
  back int not null default 4 check (back between 2 and 5),        -- how many year-to-year changes are averaged
  status text not null default 'Working' check (status in ('Working', 'Shared')),
  note text,
  totals jsonb,                                                    -- frozen when it is shared
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now(),
  shared_by uuid references people(id) deferrable, shared_at timestamptz
);
select _org_table('enrollment_outlooks');
alter table enrollment_outlooks add primary key (org_id, id);
create unique index enrollment_outlooks_one_working on enrollment_outlooks (org_id) where status = 'Working';
create table enrollment_changes (
  outlook text not null, fall int not null, grade text not null,
  students int not null check (students >= 0), was int, reason text not null,
  changed_by uuid references people(id) deferrable, changed_at timestamptz not null default now()
);
select _org_table('enrollment_changes');
alter table enrollment_changes add primary key (org_id, outlook, fall, grade), add foreign key (org_id, outlook) references enrollment_outlooks(org_id, id) on delete cascade deferrable;
select _legal_hold_guard_on(t) from unnest(array['enrollment_history', 'enrollment_births', 'enrollment_outlooks', 'enrollment_changes']::regclass[]) t;

insert into capabilities (key, app_id, area, label, description, sensitive, sort) values
  ('sis.outlook.manage', 'student_records', 'Enrollment', 'Plan for enrollment', 'See counts by campus and grade, project them, change a figure with a reason, and share the district''s totals with Finance. No student is named.', false, 22)
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability) select b, 'sis.outlook.manage' from unnest(array['Specialist', 'Manager', 'Assistant Director', 'Director']) b on conflict do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

create function _eo_may() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'sis.outlook.manage') or reads_all() $$;
create function _eo_grades() returns text[] language sql immutable set search_path = public as $$ select array['EE','PK','K','1','2','3','4','5','6','7','8','9','10','11','12'] $$;
create function _eo_grade(g text) returns text language sql immutable set search_path = public as $$
  select case when g in ('EE', 'PK') then g when g = 'K' then 'Kindergarten' else 'Grade ' || g end $$;
create function _eo_fall(p_fall int) returns text language sql immutable set search_path = public as $$ select p_fall || '-' || right((p_fall + 1)::text, 2) $$;

-- Counts by fall. What the district loaded stands for a fall; a fall with nothing loaded is counted from enrollment: the
-- students enrolled now for the current year, and at the end of the year for a closed one.
create function _eo_counts() returns table (fall int, campus text, grade text, students int, loaded boolean)
language sql stable security definer set search_path = public as $$
  select h.fall, h.campus, h.grade, h.students, true from enrollment_history h where h.org_id = current_org()
  union all
  select extract(year from y.starts_on)::int, r.key, e.grade, count(distinct e.student)::int, false
    from enrollments e join school_years y on y.id = e.year join records r on r.id = e.campus
   where e.org_id = current_org() and y.status in ('Current', 'Closed') and e.grade = any (_eo_grades())
     and (e.exited_on is null or e.exited_on > case when y.status = 'Closed' then y.ends_on - 1 else current_date end)
     and not exists (select 1 from enrollment_history h where h.org_id = current_org() and h.fall = extract(year from y.starts_on)::int)
   group by 1, 2, 3
$$;

-- The projection for a base fall: one row for each later fall and grade, for the district
create function _eo_run(p_base int, p_years int, p_back int, p_outlook text default null) returns table (fall int, grade text, low numeric, middle numeric, high numeric, changed boolean)
language plpgsql stable security definer set search_path = public as $$
declare g text[] := _eo_grades(); n int := array_length(_eo_grades(), 1); c jsonb; r_lo numeric[] := array_fill(null::numeric, array[15]); r_mid numeric[] := r_lo; r_hi numeric[] := r_lo;
  lo numeric[]; mid numeric[]; hi numeric[]; nlo numeric[]; nmid numeric[]; nhi numeric[]; y int; i int; b numeric; ch enrollment_changes; held_lo numeric; held_mid numeric; held_hi numeric; k_lo numeric; k_mid numeric; k_hi numeric;
begin
  select coalesce(jsonb_object_agg(x.fall || '/' || x.grade, x.s), '{}') into c
    from (select t.fall, t.grade, sum(t.students)::numeric as s from _eo_counts() t where t.fall between p_base - p_back - 3 and p_base group by 1, 2) x;
  if (select count(distinct split_part(k, '/', 1)) from jsonb_object_keys(c) k) < 3 or not exists (select 1 from jsonb_object_keys(c) k where split_part(k, '/', 1) = p_base::text) then return; end if;
  for i in 4..n loop   -- grade 1 and up: this grade over the grade below, a year earlier
    select min(v.t / v.f), sum(v.t) / nullif(sum(v.f), 0), max(v.t / v.f) into held_lo, held_mid, held_hi
      from (select (c ->> (s || '/' || g[i]))::numeric as t, nullif((c ->> ((s - 1) || '/' || g[i - 1]))::numeric, 0) as f from generate_series(p_base - p_back + 1, p_base) s) v where v.t is not null and v.f is not null;
    r_lo[i] := held_lo; r_mid[i] := held_mid; r_hi[i] := held_hi;
  end loop;
  select min(v.t / v.f), sum(v.t) / nullif(sum(v.f), 0), max(v.t / v.f) into k_lo, k_mid, k_hi
    from (select (c ->> (s || '/K'))::numeric as t, (select nullif(e.births, 0)::numeric from enrollment_births e where e.org_id = current_org() and e.fall = s) as f from generate_series(p_base - p_back + 1, p_base) s) v where v.t is not null and v.f is not null;
  lo := array(select coalesce((c ->> (p_base || '/' || g[s]))::numeric, 0) from generate_series(1, n) s); mid := lo; hi := lo;
  for y in 1..p_years loop
    nlo := lo; nmid := mid; nhi := hi;
    for i in 1..n loop
      if i <= 3 then
        select births into b from enrollment_births e where e.org_id = current_org() and e.fall = p_base + y;
        if g[i] = 'K' and b is not null and k_mid is not null then nlo[i] := b * k_lo; nmid[i] := b * k_mid; nhi[i] := b * k_hi;
        else
          select min(v), avg(v), max(v) into held_lo, held_mid, held_hi from (select (c ->> (s || '/' || g[i]))::numeric as v from generate_series(p_base - 2, p_base) s) z where v is not null;
          nlo[i] := coalesce(held_lo, 0); nmid[i] := coalesce(held_mid, 0); nhi[i] := coalesce(held_hi, 0);
        end if;
      else   -- a grade with no history behind it keeps the size of the grade that moves into it
        nlo[i] := lo[i - 1] * coalesce(r_lo[i], 1); nmid[i] := mid[i - 1] * coalesce(r_mid[i], 1); nhi[i] := hi[i - 1] * coalesce(r_hi[i], 1);
        if r_mid[i] is null and coalesce((c ->> (p_base || '/' || g[i]))::numeric, 0) = 0 then nlo[i] := 0; nmid[i] := 0; nhi[i] := 0; end if;
      end if;
      select * into ch from enrollment_changes x where x.org_id = current_org() and x.outlook = p_outlook and x.fall = p_base + y and x.grade = g[i];
      changed := found;
      if changed then nlo[i] := greatest(nlo[i] + ch.students - nmid[i], 0); nhi[i] := greatest(nhi[i] + ch.students - nmid[i], 0); nmid[i] := ch.students; end if;
      fall := p_base + y; grade := g[i]; low := nlo[i]; middle := nmid[i]; high := nhi[i];
      if high > 0 or changed then return next; end if;
    end loop;
    lo := nlo; mid := nmid; hi := nhi;
  end loop;
end $$;

create function _eo_working() returns enrollment_outlooks language sql stable security definer set search_path = public as $$
  select o from enrollment_outlooks o where o.org_id = current_org() and o.status = 'Working' $$;
create function _eo_base() returns int language sql stable security definer set search_path = public as $$ select max(fall) from _eo_counts() where students > 0 $$;

-- ---------------------------------------------------------------- what the office does
create function _eo_check(p_action text) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not has_capability(current_person_id(), 'sis.outlook.manage') then return refuse(p_action, 'Enrollment planning is done by the student records office.'); end if;
  return null;
end $$;
create function start_enrollment_outlook(p_years int default 5, p_back int default 4, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare bad jsonb := _eo_check('student.outlook.save'); w enrollment_outlooks := _eo_working(); b int := _eo_base();
begin
  if bad is not null then return bad; end if;
  if b is null then return refuse('student.outlook.save', 'There are no counts yet. Load past falls from Import, or enroll students first.'); end if;
  if coalesce(p_years, 5) not between 1 and 10 then return refuse('student.outlook.save', 'Look ahead between 1 and 10 years.'); end if;
  if coalesce(p_back, 4) not between 2 and 5 then return refuse('student.outlook.save', 'Average between 2 and 5 yearly changes.'); end if;
  if w.id is null then insert into enrollment_outlooks (base_fall, years, back, note, created_by) values (b, coalesce(p_years, 5), coalesce(p_back, 4), nullif(trim(p_note), ''), current_person_id()) returning * into w;
  else update enrollment_outlooks set base_fall = b, years = coalesce(p_years, years), back = coalesce(p_back, back), note = coalesce(nullif(trim(p_note), ''), note) where org_id = current_org() and id = w.id; end if;
  perform write_audit('student.outlook.save', 'Allowed', w.id);
  return jsonb_build_object('allowed', true, 'id', w.id);
end $$;
create function change_enrollment_figure(p_fall int, p_grade text, p_students int, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare bad jsonb := _eo_check('student.outlook.change'); w enrollment_outlooks := _eo_working(); was_ int;
begin
  if bad is not null then return bad; end if;
  if w.id is null then return refuse('student.outlook.change', 'Start an outlook first.'); end if;
  if p_fall is null or p_fall <= w.base_fall or p_fall > w.base_fall + w.years then return refuse('student.outlook.change', format('Choose a year from %s to %s.', _eo_fall(w.base_fall + 1), _eo_fall(w.base_fall + w.years))); end if;
  if p_grade is null or p_grade <> all (_eo_grades()) then return refuse('student.outlook.change', 'Choose a grade.'); end if;
  if p_students is null then
    delete from enrollment_changes where org_id = current_org() and outlook = w.id and fall = p_fall and grade = p_grade;
    perform write_audit('student.outlook.change', 'Allowed', format('%s %s %s back to the projection', w.id, p_fall, p_grade));
    return jsonb_build_object('allowed', true, 'say', 'Back to what the method says.');
  end if;
  if p_students < 0 then return refuse('student.outlook.change', 'Enter how many students.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('student.outlook.change', 'Say why this number is better than the projection, like a new campus or a housing development.'); end if;
  select round(middle)::int into was_ from _eo_run(w.base_fall, w.years, w.back, null) r where r.fall = p_fall and r.grade = p_grade;
  insert into enrollment_changes (outlook, fall, grade, students, was, reason, changed_by) values (w.id, p_fall, p_grade, p_students, was_, trim(p_reason), current_person_id())
    on conflict (org_id, outlook, fall, grade) do update set students = excluded.students, was = excluded.was, reason = excluded.reason, changed_by = excluded.changed_by, changed_at = now();
  perform write_audit('student.outlook.change', 'Allowed', format('%s %s %s: %s to %s', w.id, p_fall, p_grade, was_, p_students));
  return jsonb_build_object('allowed', true, 'say', format('%s in %s is now %s. The projection said %s.', _eo_grade(p_grade), _eo_fall(p_fall), _sc_int(p_students), coalesce(_sc_int(was_), 'nothing')));
end $$;
create function save_enrollment_births(p_fall int, p_births int, p_source text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare bad jsonb := _eo_check('student.outlook.births');
begin
  if bad is not null then return bad; end if;
  if p_fall is null or p_fall not between 1990 and 2100 or p_births is null or p_births < 0 then return refuse('student.outlook.births', 'Enter the fall these children reach kindergarten and how many were born.'); end if;
  if length(trim(coalesce(p_source, ''))) < 3 then return refuse('student.outlook.births', 'Say where the number is from.'); end if;
  insert into enrollment_births (fall, births, source, saved_by) values (p_fall, p_births, trim(p_source), current_person_id())
    on conflict (org_id, fall) do update set births = excluded.births, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('student.outlook.births', 'Allowed', p_fall::text);
  return jsonb_build_object('allowed', true, 'said', 'Births for fall ' || p_fall);
end $$;
create function save_enrollment_count(p_fall int, p_campus text, p_grade text, p_students int, p_source text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare bad jsonb := _eo_check('student.outlook.history');
begin
  if bad is not null then return bad; end if;
  if p_fall is null or p_fall not between 1990 and 2100 then return refuse('student.outlook.history', 'Enter the year the school year started, like 2025.'); end if;
  if not exists (select 1 from records where kind = 'location' and key = p_campus) then return refuse('student.outlook.history', 'No campus on file has that key.', p_campus); end if;
  if p_grade is null or p_grade <> all (_eo_grades()) then return refuse('student.outlook.history', 'Use EE, PK, K or 1 to 12 for the grade.', p_grade); end if;
  if p_students is null or p_students < 0 then return refuse('student.outlook.history', 'Enter how many students.'); end if;
  insert into enrollment_history (fall, campus, grade, students, source, saved_by) values (p_fall, p_campus, p_grade, p_students, coalesce(nullif(trim(p_source), ''), 'Loaded by the district'), current_person_id())
    on conflict (org_id, fall, campus, grade) do update set students = excluded.students, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('student.outlook.history', 'Allowed', concat_ws(' ', p_fall, p_campus, p_grade));
  return jsonb_build_object('allowed', true, 'said', format('%s, %s, %s: %s students', _eo_fall(p_fall), p_campus, _eo_grade(p_grade), p_students));
end $$;

create function _eo_totals(w enrollment_outlooks) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('fall', t.fall, 'fiscal_year', t.fall + 1, 'low', round(t.l), 'middle', round(t.m), 'high', round(t.h)) order by t.fall), '[]')
    from (select r.fall, sum(r.low) l, sum(r.middle) m, sum(r.high) h from _eo_run(w.base_fall, w.years, w.back, w.id) r group by 1) t
$$;
-- Finance hears the district's totals, never a campus or a grade
create function share_enrollment_outlook() returns jsonb language plpgsql security definer set search_path = public as $$
declare bad jsonb := _eo_check('student.outlook.share'); w enrollment_outlooks := _eo_working(); t jsonb; now_ int; next_ text;
begin
  if bad is not null then return bad; end if;
  if w.id is null then return refuse('student.outlook.share', 'Start an outlook first.'); end if;
  t := _eo_totals(w);
  if jsonb_array_length(t) = 0 then return refuse('student.outlook.share', 'There is no projection to share yet. It takes at least three falls of counts.'); end if;
  select sum(students) into now_ from _eo_counts() where fall = w.base_fall;
  update enrollment_outlooks set status = 'Shared', totals = t, shared_by = current_person_id(), shared_at = now() where org_id = current_org() and id = w.id;
  insert into enrollment_outlooks (base_fall, years, back, created_by) values (w.base_fall, w.years, w.back, current_person_id()) returning id into next_;
  insert into enrollment_changes (outlook, fall, grade, students, was, reason, changed_by, changed_at)
    select next_, fall, grade, students, was, reason, changed_by, changed_at from enrollment_changes where org_id = current_org() and outlook = w.id;
  perform write_audit('student.outlook.share', 'Allowed', w.id);
  perform _publish('student.enrollment_outlook.shared', jsonb_build_object('outlook', w.id, 'base_fall', w.base_fall, 'students', now_, 'years', t), null);
  return jsonb_build_object('allowed', true, 'id', w.id);
end $$;

-- ---------------------------------------------------------------- the screen, for the website and the phone
create function student_outlook_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare w enrollment_outlooks := _eo_working(); may boolean := has_capability(current_person_id(), 'sis.outlook.manage'); b int := _eo_base(); falls int[]; now_ numeric; t jsonb; proj jsonb; back_test jsonb; secs jsonb := '[]'; acts jsonb := '[]'; grades jsonb; yrs jsonb;
  start_ jsonb; last_ enrollment_outlooks; hist jsonb;
begin
  if not _eo_may() then return null; end if;
  select array_agg(distinct fall order by fall) into falls from _eo_counts() where students > 0;
  grades := (select jsonb_agg(jsonb_build_object('value', x, 'label', _eo_grade(x)) order by o) from unnest(_eo_grades()) with ordinality z(x, o));
  start_ := _gc_a('start', case when w.id is null then 'Start an outlook' else 'Change how it is worked out' end, 'start_enrollment_outlook', '{}', jsonb_build_array(
      _gc_f('p_years', 'Years ahead', 'number', true, coalesce(w.years, 5)::text, '{"as":"int","help":"From 1 to 10."}'),
      _gc_f('p_back', 'Yearly changes to average', 'number', true, coalesce(w.back, 4)::text, '{"as":"int","help":"From 2 to 5. Four is usual."}'), _gc_f('p_note', 'Note', 'long')), '{"done":"The outlook is worked out again.","style":"primary"}');
  if b is null or w.id is null then
    return jsonb_build_object('intro', 'How many students to plan for, by grade and campus, from your own counts.', 'empty', case when b is null then 'No counts yet. Load past falls from Import (Past enrollment counts).' else 'No outlook yet.' end,
      'sections', '[]'::jsonb, 'tiles', case when b is null then '[]'::jsonb else jsonb_build_array(_gc_tile('Falls counted', array_length(falls, 1)::text)) end, 'actions', case when may and b is not null then jsonb_build_array(start_) else '[]'::jsonb end);
  end if;
  select sum(students) into now_ from _eo_counts() where fall = w.base_fall;
  t := _eo_totals(w);
  select coalesce(jsonb_agg(jsonb_build_object('fall', x.fall, 'n', x.n) order by x.fall), '[]') into hist from (select fall, sum(students) n from _eo_counts() where fall between w.base_fall - 5 and w.base_fall group by 1) x;
  select jsonb_build_object('said', round(sum(r.middle)), 'came', now_) into back_test from _eo_run(w.base_fall - 1, 1, w.back) r having count(*) > 0;
  yrs := (select jsonb_agg(jsonb_build_object('value', s::text, 'label', _eo_fall(s))) from generate_series(w.base_fall + 1, w.base_fall + w.years) s);
  if may then
    acts := jsonb_build_array(
      _gc_a('change', 'Change a number', 'change_enrollment_figure', '{}', jsonb_build_array(_gc_f('p_fall', 'School year', 'choice', true, null, jsonb_build_object('options', yrs, 'as', 'int')),
        _gc_f('p_grade', 'Grade', 'choice', true, null, jsonb_build_object('options', grades)), _gc_f('p_students', 'Students', 'number', false, null, '{"as":"int","help":"Leave it blank to go back to the projection."}'),
        _gc_f('p_reason', 'Why this number is better', 'long', false, null, '{"help":"A new campus, a housing development, a program that opens or closes."}')), '{"done":"{say}","intro":"The figure it replaces stays on file with your name and reason."}'),
      _gc_a('births', 'Enter births', 'save_enrollment_births', '{}', jsonb_build_array(_gc_f('p_fall', 'Fall they reach kindergarten', 'number', true, null, '{"as":"int","help":"The year of birth plus five or six."}'),
        _gc_f('p_births', 'Births', 'number', true, null, '{"as":"int"}'), _gc_f('p_source', 'Where the number is from', 'text', true)), '{"done":"Saved.","intro":"Used only for kindergarten. With no births on file, kindergarten is held at the average of the last three falls."}'), start_);
    if jsonb_array_length(t) > 0 then
      acts := acts || jsonb_build_array(_gc_a('share', 'Share totals with Finance', 'share_enrollment_outlook', '{}', '[]', '{"confirm":"Finance will see the district''s total for each year, low, middle and high. No campus, grade or student is sent. Share it?","done":"Shared with Finance."}')); end if;
  end if;
  if jsonb_array_length(t) = 0 then
    return jsonb_build_object('intro', 'How many students to plan for, by grade and campus, from your own counts.', 'note', format('%s on file. It takes at least three falls before a projection is shown. Load the earlier ones from Import.', _gc_n(coalesce(array_length(falls, 1), 0), 'fall is', 'falls are')),
      'tiles', jsonb_build_array(_gc_tile('Students, ' || _eo_fall(w.base_fall), _sc_int(now_))), 'actions', acts, 'sections', '[]'::jsonb);
  end if;
  secs := jsonb_build_array(
    _gc_sec('District total', (select jsonb_agg(_gc_row(jsonb_build_object('id', y ->> 'fall', 'title', _eo_fall((y ->> 'fall')::int), 'value', _sc_int((y ->> 'middle')::numeric), 'detail', format('Between %s and %s', _sc_int((y ->> 'low')::numeric), _sc_int((y ->> 'high')::numeric))))) from jsonb_array_elements(t) y), null,
      jsonb_build_object('footer', 'The middle figure averages the last ' || w.back || ' yearly changes in each grade. The low and the high use the lowest and highest of them, year after year, so they are far apart on purpose.')),
    _gc_sec('By grade', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'g' || p.g, 'title', _eo_grade(p.g), 'value', _sc_int(p.nxt), 'detail', format('%s now', _sc_int(p.cur)), 'status', case when p.ch then 'Changed by hand' end, 'tone', case when p.ch then 'warn' end, 'facts', p.f)) order by p.o)
       from (select g.x as g, g.o, (select sum(c.students) from _eo_counts() c where c.fall = w.base_fall and c.grade = g.x) as cur, max(r.middle) filter (where r.fall = w.base_fall + 1) as nxt, bool_or(r.changed) as ch,
                    jsonb_agg(jsonb_build_array(_eo_fall(r.fall), _sc_int(r.middle)) order by r.fall) as f
               from unnest(_eo_grades()) with ordinality g(x, o) join _eo_run(w.base_fall, w.years, w.back, w.id) r on r.grade = g.x group by 1, 2) p), null,
      jsonb_build_object('table', _sc_table(array['Grade', _eo_fall(w.base_fall)] || array(select _eo_fall(s) from generate_series(w.base_fall + 1, w.base_fall + w.years) s),
        (select jsonb_agg(p.r order by p.o) from (select g.o, jsonb_build_array(_eo_grade(g.x), coalesce(_sc_int((select sum(c.students) from _eo_counts() c where c.fall = w.base_fall and c.grade = g.x)), '0')) || jsonb_agg(_sc_int(r.middle) || case when r.changed then ' *' else '' end order by r.fall) as r
               from unnest(_eo_grades()) with ordinality g(x, o) join _eo_run(w.base_fall, w.years, w.back, w.id) r on r.grade = g.x group by g.x, g.o) p)))),
    -- each campus keeps the share of a grade it has today
    _gc_sec('By campus', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'c' || p.campus, 'title', p.name, 'value', _sc_int(p.nxt), 'detail', format('%s now', _sc_int(p.cur)), 'facts', p.f)) order by p.name)
       from (select q.campus, rec.name, max(q.cur) cur, max(q.m) filter (where q.fall = w.base_fall + 1) nxt, jsonb_agg(jsonb_build_array(_eo_fall(q.fall), _sc_int(q.m)) order by q.fall) f
               from (select c.campus, r.fall, sum(r.middle * c.students / nullif(d.s, 0)) m, (select sum(z.students) from _eo_counts() z where z.fall = w.base_fall and z.campus = c.campus) cur
                       from _eo_counts() c join (select grade, sum(students)::numeric s from _eo_counts() where fall = w.base_fall group by 1) d on d.grade = c.grade join _eo_run(w.base_fall, w.years, w.back, w.id) r on r.grade = c.grade
                      where c.fall = w.base_fall group by 1, 2) q join records rec on rec.kind = 'location' and rec.key = q.campus and rec.org_id = current_org() group by 1, 2) p), null,
      jsonb_build_object('footer', 'Each campus keeps the share of a grade it has today. A new campus or a new boundary is a change you make.')));
  if exists (select 1 from enrollment_changes where org_id = current_org() and outlook = w.id) then
    secs := secs || jsonb_build_array(_gc_sec('Changed by hand', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'h' || c.fall || c.grade, 'title', _eo_grade(c.grade) || ', ' || _eo_fall(c.fall), 'value', _sc_int(c.students), 'detail', c.reason,
      'facts', jsonb_build_array(jsonb_build_array('The projection said', _sc_int(c.was)), jsonb_build_array('Changed by', p.full_name), jsonb_build_array('On', _gc_when(c.changed_at))),
      'actions', case when may then jsonb_build_array(_gc_a('undo', 'Go back to the projection', 'change_enrollment_figure', jsonb_build_object('p_fall', c.fall, 'p_grade', c.grade, 'p_students', null, 'p_reason', null), '[]', '{"done":"{say}"}')) else '[]'::jsonb end)) order by c.fall, c.grade)
        from enrollment_changes c left join people p on p.id = c.changed_by where c.org_id = current_org() and c.outlook = w.id)));
  end if;
  select * into last_ from enrollment_outlooks where org_id = current_org() and status = 'Shared' order by shared_at desc limit 1;
  return jsonb_build_object('intro', format('How many students to plan for, from %s falls of your own counts. It is a projection, not a promise.', array_length(falls, 1)),
    'note', case when back_test is not null then format('Run a year ago, this would have said %s students for %s. %s came.', _sc_int((back_test ->> 'said')::numeric), _eo_fall(w.base_fall), _sc_int(now_)) end,
    'tiles', jsonb_build_array(_gc_tile('Students, ' || _eo_fall(w.base_fall), _sc_int(now_)),
      _gc_tile('Next fall', _sc_int((t -> 0 ->> 'middle')::numeric), case when (t -> 0 ->> 'middle')::numeric < now_ then 'warn' end, format('Between %s and %s', _sc_int((t -> 0 ->> 'low')::numeric), _sc_int((t -> 0 ->> 'high')::numeric))),
      _gc_tile(format('In %s years', w.years), _sc_int((t -> -1 ->> 'middle')::numeric), case when (t -> -1 ->> 'middle')::numeric < now_ then 'warn' end, format('Between %s and %s', _sc_int((t -> -1 ->> 'low')::numeric), _sc_int((t -> -1 ->> 'high')::numeric))),
      _gc_tile('Shared with Finance', case when last_.id is null then 'Not yet' else _gc_day(last_.shared_at::date) end)),
    'actions', acts, 'sections', secs,
    'chart', jsonb_build_object('kind', 'line', 'title', 'Students by fall', 'x', (select jsonb_agg(_eo_fall((h ->> 'fall')::int)) from jsonb_array_elements(hist) h) || (select jsonb_agg(_eo_fall((y ->> 'fall')::int)) from jsonb_array_elements(t) y),
      'series', jsonb_build_array(
        jsonb_build_object('name', 'Counted', 'values', (select jsonb_agg((h ->> 'n')::numeric) from jsonb_array_elements(hist) h) || (select jsonb_agg('null'::jsonb) from jsonb_array_elements(t))),
        jsonb_build_object('name', 'Middle', 'values', (select jsonb_agg(case when (h ->> 'fall')::int = w.base_fall then h -> 'n' else 'null' end) from jsonb_array_elements(hist) h) || (select jsonb_agg(y -> 'middle') from jsonb_array_elements(t) y)),
        jsonb_build_object('name', 'Low', 'quiet', true, 'values', (select jsonb_agg(case when (h ->> 'fall')::int = w.base_fall then h -> 'n' else 'null' end) from jsonb_array_elements(hist) h) || (select jsonb_agg(y -> 'low') from jsonb_array_elements(t) y)),
        jsonb_build_object('name', 'High', 'quiet', true, 'values', (select jsonb_agg(case when (h ->> 'fall')::int = w.base_fall then h -> 'n' else 'null' end) from jsonb_array_elements(hist) h) || (select jsonb_agg(y -> 'high') from jsonb_array_elements(t) y)))));
end $$;
select _register_provider('screen', 'student.enrollment_outlook', 'student', 'student_outlook_screen(jsonb)', 'student_records/Enrollment outlook');

-- ---------------------------------------------------------------- loading past falls and births in bulk
create function student_enrollment_history_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_enrollment_count(_cell(p_args, 'fall')::int, _cell(p_args, 'campus'), upper(_cell(p_args, 'grade')), _cell(p_args, 'students')::int, _cell(p_args, 'source')) $$;
create function student_births_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_enrollment_births(_cell(p_args, 'fall')::int, _cell(p_args, 'births')::int, _cell(p_args, 'source')) $$;
select _register_provider('import_row', 'student.enrollment_history', 'student', 'student_enrollment_history_row(jsonb)', 'enrollment_history');
select _register_provider('import_row', 'student.enrollment_births', 'student', 'student_births_row(jsonb)', 'enrollment_births');

create policy superintendent_reads on enrollment_history for select to authenticated using ((select reads_all()));
create policy superintendent_reads on enrollment_births for select to authenticated using ((select reads_all()));
create policy superintendent_reads on enrollment_outlooks for select to authenticated using ((select reads_all()));
create policy superintendent_reads on enrollment_changes for select to authenticated using ((select reads_all()));
grant select on enrollment_history, enrollment_births, enrollment_outlooks, enrollment_changes to authenticated;

select _hand_functions_to_app();
