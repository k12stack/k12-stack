-- 0553: what a parent and a student see, described once by the server and drawn by the website and the phone
-- (docs/work-orders/2026-12-23-families-and-students.md). Module `student`.
--
-- family_app() and student_app() say which screens a person has. family_screen() and student_screen() answer one of them.
-- Every answer asks again who this is and what they may see of this child: a parent through _parent_permissions (0073), so a court order, a
-- withdrawn right, an 18th birthday or a parent whose identity was never checked closes a screen at once; invited family only what the parent
-- ticked. A student sees their own record. Nothing here takes a student id from a student.
-- A screen a person may not open is not named to them, and asking for it by hand is refused and logged.
-- family_news() is for the phone's own notice. It answers yes or no, so there is nothing in it that could show on a lock screen.

create table school_events (
  id uuid primary key default gen_random_uuid(), campus uuid references records(id), title text not null check (length(trim(title)) between 3 and 80), starts_on date not null, ends_on date, starts_at time,
  place text check (length(place) <= 80), note text check (length(note) <= 500), ref text check (length(ref) <= 60), status text not null default 'On' check (status in ('On', 'Cancelled')),
  added_by uuid references people(id), added_at timestamptz not null default now(), changed_by uuid references people(id), changed_at timestamptz,
  check (ends_on is null or ends_on >= starts_on)
);
comment on column school_events.campus is 'Null: every campus.';
select _org_table('school_events'); select _legal_hold_guard_on('school_events');
revoke all on school_events from public, anon, authenticated;
create index on school_events (org_id, starts_on);
create unique index on school_events (org_id, ref) where ref is not null;

create function _events_staff(p_campus uuid) returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'sis.events.manage') and case when p_campus is null
    then exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = current_person_id() and a.department_id = 'student_services' and assignment_active(a) and r.base in ('Director', 'Assistant Director', 'Manager', 'Specialist'))
    else p_campus = any (student_campus_scope(current_person_id())) end
$$;
create function save_school_event(p_id uuid, p_campus uuid, p_title text, p_starts_on date, p_ends_on date default null, p_starts_at time default null, p_place text default null, p_note text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare e school_events; id_ uuid;
begin
  if p_id is not null then
    select * into e from school_events where id = p_id for update;
    if e.id is null or not coalesce(_events_staff(e.campus), false) then return refuse('student.event.save', 'You keep the events for your own campuses.', p_id::text); end if;
    if e.status <> 'On' then return jsonb_build_object('allowed', false, 'reason', 'That event was cancelled. Add a new one.'); end if;
  end if;
  if not coalesce(_events_staff(p_campus), false) then return refuse('student.event.save', case when p_campus is null then 'Student Services adds events for every campus. Choose your campus.' else 'You keep the events for your own campuses.' end, p_title); end if;
  if length(trim(coalesce(p_title, ''))) not between 3 and 80 then return jsonb_build_object('allowed', false, 'reason', 'Give the event a name, 3 to 80 letters.'); end if;
  if p_starts_on is null or p_starts_on < _access_today() - 1 or p_starts_on > _access_today() + 730 then return jsonb_build_object('allowed', false, 'reason', 'Choose a day from today to two years from now.'); end if;
  if p_ends_on < p_starts_on or p_ends_on > p_starts_on + 60 then return jsonb_build_object('allowed', false, 'reason', 'The last day comes after the first, and within two months.'); end if;
  if length(p_place) > 80 or length(p_note) > 500 then return jsonb_build_object('allowed', false, 'reason', 'Keep the place under 80 letters and the note under 500.'); end if;
  if p_id is null then insert into school_events (campus, title, starts_on, ends_on, starts_at, place, note, added_by) values (p_campus, trim(p_title), p_starts_on, p_ends_on, p_starts_at, nullif(trim(p_place), ''), nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  else update school_events set campus = p_campus, title = trim(p_title), starts_on = p_starts_on, ends_on = p_ends_on, starts_at = p_starts_at, place = nullif(trim(p_place), ''), note = nullif(trim(p_note), ''), changed_by = current_person_id(), changed_at = now() where id = p_id returning id into id_; end if;
  perform write_audit('student.event.save', 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function cancel_school_event(p_id uuid) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare e school_events;
begin
  select * into e from school_events where id = p_id for update;
  if e.id is null or not coalesce(_events_staff(e.campus), false) then return refuse('student.event.cancel', 'You keep the events for your own campuses.', p_id::text); end if;
  update school_events set status = 'Cancelled', changed_by = current_person_id(), changed_at = now() where id = p_id;
  perform write_audit('student.event.cancel', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;
create function student_school_event_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare c uuid; r jsonb; rf text := left(_cell(p_args, 'ref'), 60); d date; d2 date; t time; old uuid;
begin
  if _cell(p_args, 'campus') is not null then
    select id into c from records where kind = 'location' and (lower(key) = lower(_cell(p_args, 'campus')) or lower(name) = lower(_cell(p_args, 'campus'))) limit 1;
    if c is null then return jsonb_build_object('allowed', false, 'reason', 'No campus by that code or name.'); end if;
  end if;
  begin d := _cell(p_args, 'starts_on')::date; d2 := _cell(p_args, 'ends_on')::date; t := _cell(p_args, 'time')::time; exception when others then return jsonb_build_object('allowed', false, 'reason', 'Dates look like 2026-08-14 and times like 18:00.'); end;
  select id into old from school_events where ref = rf and status = 'On';
  r := save_school_event(old, c, _cell(p_args, 'title'), d, d2, t, _cell(p_args, 'place'), _cell(p_args, 'note'));
  if not (r ->> 'allowed')::boolean then return r; end if;
  update school_events set ref = rf where id = (r ->> 'id')::uuid and ref is distinct from rf;
  return jsonb_build_object('allowed', true, 'said', _cell(p_args, 'title'));
end $$;

create function student_events_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); scope uuid[] := student_campus_scope(current_person_id()); f jsonb; camps jsonb; dist boolean := coalesce(_events_staff(null), false); one uuid;
begin
  if not has_capability(me, 'sis.events.manage') then return null; end if;
  select jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name), case when count(*) = 1 then (array_agg(id))[1] end into camps, one from records where kind = 'location' and id = any (scope);
  f := jsonb_build_array(_gc_f('p_title', 'Name', 'text', true), _gc_f('p_campus', 'Campus', 'choice', not dist, one::text, jsonb_strip_nulls(jsonb_build_object('options', camps, 'none', case when dist then 'Every campus' end))),
    _gc_f('p_starts_on', 'Day', 'date', true), _gc_f('p_starts_at', 'Time', 'time'), _gc_f('p_ends_on', 'Last day, if it runs longer', 'date'), _gc_f('p_place', 'Place'), _gc_f('p_note', 'What families should know', 'long', false, null, '{"help":"Every family at the campus reads this. Don''t name a student."}'));
  return jsonb_build_object('intro', 'What students and families see on their calendar, beside holidays, grading periods and games.',
    'actions', jsonb_build_array(_gc_a('add', 'Add an event', 'save_school_event', '{"p_id":null}', f, '{"done":"Added. Families can see it.","style":"primary"}')),
    'tiles', '[]'::jsonb,
    'sections', jsonb_build_array(_gc_sec('Coming up', (select jsonb_agg(_gc_row(jsonb_build_object('id', e.id, 'title', e.title, 'detail', concat_ws(' · ', to_char(e.starts_on, 'FMDy, FMMon FMDD'), to_char(e.starts_at, 'FMHH12:MI AM'), e.place, coalesce(l.name, 'Every campus')), 'body', e.note,
        'actions', case when _events_staff(e.campus) then jsonb_build_array(
          _gc_a('edit', 'Change it', 'save_school_event', jsonb_build_object('p_id', e.id), jsonb_build_array(_gc_f('p_title', 'Name', 'text', true, e.title), _gc_f('p_campus', 'Campus', 'choice', not dist, e.campus::text, jsonb_strip_nulls(jsonb_build_object('options', camps, 'none', case when dist then 'Every campus' end))),
            _gc_f('p_starts_on', 'Day', 'date', true, e.starts_on::text), _gc_f('p_starts_at', 'Time', 'time', false, to_char(e.starts_at, 'HH24:MI')), _gc_f('p_ends_on', 'Last day, if it runs longer', 'date', false, e.ends_on::text), _gc_f('p_place', 'Place', 'text', false, e.place), _gc_f('p_note', 'What families should know', 'long', false, e.note)), '{"done":"Saved."}'),
          _gc_a('off', 'Cancel it', 'cancel_school_event', jsonb_build_object('p_id', e.id), '[]', '{"confirm":"Take this event off every family''s calendar?","done":"Cancelled.","style":"destructive"}')) end)) order by e.starts_on, e.starts_at nulls first, e.title)
      from (select * from school_events where status = 'On' and coalesce(ends_on, starts_on) >= _access_today() and (campus is null or campus = any (scope)) order by starts_on limit 200) e left join records l on l.id = e.campus), 'No events yet.')));
end $$;

-- ================================================================== small helpers
create function _fs_time(t timestamptz) returns text language sql stable security definer set search_path to 'public' as $$ select to_char(t at time zone _tz(), 'FMDy, FMMon FMDD, FMHH12:MI AM') $$;
create function _fs_date(d date) returns text language sql immutable set search_path to 'public' as $$ select to_char(d, 'FMDy, FMMon FMDD') $$;
create function _fs_text(t text) returns text language sql immutable set search_path to 'public' as $$ select nullif(trim(regexp_replace(regexp_replace(coalesce(t, ''), '\*\*|__', '', 'g'), '(^|\n)#+ *', '\1', 'g')), '') $$;
create function _fs_state(s text) returns text[] language sql immutable set search_path to 'public' as $$
  select case s when 'graded' then array['Graded', 'ok'] when 'excused' then array['Excused', null] when 'missing' then array['Missing', 'bad'] when 'submitted' then array['Turned in', null] when 'submitted_late' then array['Turned in late', 'warn']
    when 'returned' then array['Sent back', 'warn'] when 'draft' then array['Started', 'warn'] when 'not_started' then array['Not started', null] when 'not_graded' then array['Not graded yet', null] else array[initcap(replace(s, '_', ' ')), null] end
$$;
create function _fs_tidy(j jsonb) returns jsonb language sql immutable set search_path to 'public' as $$ select jsonb_object_agg(key, value) from jsonb_each(j) where value <> 'null'::jsonb $$;
create function _fs_num(n numeric) returns text language sql immutable set search_path to 'public' as $$ select case when n is null then null else trim_scale(round(n, 1))::text end $$;

-- One piece of work as a row. w is what _student_work, family_grades and student_home already give
create function _fs_work(w jsonb, p_class boolean default true) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select _gc_row(jsonb_build_object('id', w ->> 'assignment', 'title', w ->> 'title', 'detail', concat_ws(' · ', case when p_class then w ->> 'class_name' end, case when w ->> 'due_at' is not null then 'Due ' || _fs_time((w ->> 'due_at')::timestamptz) else 'No due date' end),
    'value', case when w ->> 'score' is not null then _fs_num((w ->> 'score')::numeric) || case when w ->> 'points' is not null then ' of ' || _fs_num((w ->> 'points')::numeric) else '' end end,
    'status', (_fs_state(w ->> 'state'))[1], 'tone', (_fs_state(w ->> 'state'))[2], 'open', jsonb_build_object('screen', 'Work', 'ref', w ->> 'assignment')))
$$;

-- What one adult is to one student today: 'parent' (on file and checked), 'family' (invited, still allowed) or null
create function _fs_tie(p_student uuid, p_guardian uuid) returns text language sql stable security definer set search_path to 'public' as $$
  select case when p_guardian is null then null
    when exists (select 1 from student_guardians sg join students s on s.id = sg.student where sg.student = p_student and sg.guardian = p_guardian and sg.active and sg.identity_verified and s.status = 'enrolled') then 'parent'
    when exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active) then null
    when exists (select 1 from family_access_grants g join students s on s.id = g.student where g.student = p_student and g.guardian = p_guardian and g.active and s.status = 'enrolled' and not (_age_on(s.birth_date) >= 18 and g.student_confirmed_at is null))
     and not exists (select 1 from student_restricted_contacts c join guardians x on lower(x.email) = c.email where c.student = p_student and c.active and x.id = p_guardian) then 'family' end
$$;

-- Every screen a family can have, in order, and whether this adult has it for this student
create function _fs_screens(p_student uuid, p_guardian uuid) returns table (screen text, symbol text, sort int) language plpgsql stable security definer set search_path to 'public' as $$
declare tie text := _fs_tie(p_student, p_guardian); parent boolean; told boolean := false; prim boolean := false;
begin
  if tie is null then return; end if;
  parent := tie = 'parent';
  if parent then
    told := exists (select 1 from _notice_parents(p_student) n where n.guardian = p_guardian);
    prim := exists (select 1 from student_guardians where student = p_student and guardian = p_guardian and active and is_primary);
  end if;
  return query select v.s, v.i, v.o from (values
    ('Home', 'house', 1, true),
    ('Grades', 'graduationcap', 2, _portal_may(p_student, 'grades')),
    ('Messages', 'bubble.left.and.bubble.right', 3, _family_may_talk(p_student, p_guardian) and (_family_messages_open() or exists (select 1 from family_threads t where t.student = p_student and t.guardian = p_guardian))),
    ('Calendar', 'calendar', 4, true),
    ('Fees and lunch', 'fork.knife', 5, _family_money_right(p_student, p_guardian) is not null),
    ('Books and devices', 'books.vertical', 6, parent and told and coalesce((_setting('checkout_family_view') #>> '{}')::boolean, false)),
    ('Attendance', 'checklist', 7, _portal_may(p_student, 'attendance')),
    ('Report cards', 'doc.text', 8, _portal_may(p_student, 'grades')),
    ('Notices', 'envelope.badge', 9, told),
    ('Forms', 'square.and.pencil', 10, parent),
    ('Bus', 'bus', 11, parent and told),
    ('Discipline', 'exclamationmark.bubble', 12, _portal_may(p_student, 'discipline')),
    ('Teaching materials', 'book', 13, told),
    ('Registration', 'person.crop.circle.badge.plus', 14, parent),
    ('Family', 'figure.2.and.child.holdinghands', 15, parent)) v(s, i, o, ok) where v.ok order by v.o;
end $$;

create function _fs_unread(p_student uuid, p_guardian uuid) returns int language sql stable security definer set search_path to 'public' as $$
  select count(*)::int from family_threads t join family_messages m on m.thread = t.id and m.sent_from = 'staff' and m.sent_at > coalesce(t.family_read_at, '-infinity') where t.student = p_student and t.guardian = p_guardian
$$;

-- ================================================================== the calendar, for both
create function _fs_calendar_rows(p_student uuid, p_from date, p_to date, p_work boolean) returns table (day date, at time, row_ jsonb) language sql stable security definer set search_path to 'public' as $$
  with s as (select * from students where id = p_student),
  days as (select d.day, d.kind, coalesce(nullif(trim(d.note), ''), case d.kind when 'holiday' then 'No school' when 'staff_day' then 'No school for students' else 'School closed' end) said
             from school_days d, s where d.kind <> 'instruction' and (d.campus is null or d.campus = s.campus) and d.day between p_from - 21 and p_to + 21 and extract(isodow from d.day) < 6),
  runs as (select min(day) a, max(day) b, said, kind from (select *, sum(brk) over (partition by said, kind order by day) g from
             (select *, case when day - lag(day) over (partition by said, kind order by day) <= 3 then 0 else 1 end brk from days) x) y group by said, kind, g)
  select r.a, null::time, _gc_row(jsonb_build_object('id', 'day-' || r.a, 'title', r.said, 'detail', case when r.b > r.a then _fs_date(r.a) || ' to ' || _fs_date(r.b) else _fs_date(r.a) end, 'status', case r.kind when 'closure' then 'Closed' else 'No school' end)) from runs r where r.b >= p_from and r.a <= p_to
  union all
  select g.ends_on, null, _gc_row(jsonb_build_object('id', 'gp-' || g.id, 'title', g.name || ' ends', 'detail', _fs_date(g.ends_on), 'status', 'Grades')) from grading_periods g where g.ends_on between p_from and p_to
  union all
  select e.starts_on, e.starts_at, _gc_row(jsonb_build_object('id', e.id, 'title', e.title, 'detail', concat_ws(' · ', _fs_date(e.starts_on) || case when e.ends_on > e.starts_on then ' to ' || _fs_date(e.ends_on) else '' end, to_char(e.starts_at, 'FMHH12:MI AM'), e.place), 'body', e.note, 'status', 'Event'))
    from school_events e, s where e.status = 'On' and (e.campus is null or e.campus = s.campus) and coalesce(e.ends_on, e.starts_on) >= p_from and e.starts_on <= p_to
  union all
  select (t.starts_at at time zone _tz())::date, (t.starts_at at time zone _tz())::time, _gc_row(jsonb_build_object('id', t.id, 'title', t.title, 'detail', concat_ws(' · ', _fs_time(t.starts_at), t.venue), 'status', t.kind))
    from ticket_events t where t.status <> 'Cancelled' and (t.starts_at at time zone _tz())::date between p_from and p_to
  union all
  select (w.due_at at time zone _tz())::date, (w.due_at at time zone _tz())::time, _fs_work(to_jsonb(w)) from _student_work(p_student, true) w where p_work and (w.due_at at time zone _tz())::date between p_from and p_to
$$;
create function _fs_calendar(p_student uuid, p_ref text, p_work boolean) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare today date := _access_today(); m date; a date; z date; rows jsonb; opts jsonb;
begin
  m := case when p_ref ~ '^\d{4}-(0[1-9]|1[0-2])$' then to_date(p_ref, 'YYYY-MM') else date_trunc('month', today)::date end;
  if m < date_trunc('month', today)::date - 366 or m > today + 400 then m := date_trunc('month', today)::date; end if;
  a := case when m = date_trunc('month', today)::date then today else m end; z := (m + interval '1 month - 1 day')::date;
  select jsonb_agg(c.row_ order by c.day, c.at nulls first, c.row_ ->> 'title') into rows from _fs_calendar_rows(p_student, a, z, p_work) c;
  select jsonb_agg(jsonb_build_object('value', to_char(x, 'YYYY-MM'), 'label', to_char(x, 'FMMonth YYYY')) order by x) into opts from generate_series(date_trunc('month', today), date_trunc('month', today) + interval '9 months', interval '1 month') x;
  return jsonb_build_object('intro', case when p_work then 'Days off, events, games and work that is due.' else 'Days off, events and games.' end, 'pick', jsonb_build_object('label', 'Month', 'ref', to_char(m, 'YYYY-MM'), 'options', opts),
    'sections', jsonb_build_array(_gc_sec(case when a = today then 'Today and the rest of ' || to_char(m, 'FMMonth') else to_char(m, 'FMMonth YYYY') end, rows, 'Nothing on the calendar yet.')));
end $$;

-- ================================================================== money, as rows
create function _fs_money(p_student uuid, p_guardian uuid, p_right text) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare a lunch_accounts; owed numeric; n int; mode text := _family_pay_mode(); pay boolean := p_right = 'pay' and _family_pay_mode() = 'practice'; p family_payments; rows jsonb; done jsonb; lunch jsonb; top jsonb := '[]'; act jsonb := '[]'; ids jsonb; enrolled boolean;
begin
  select * into a from lunch_accounts where student = p_student; select status = 'enrolled' into enrolled from students where id = p_student;
  select coalesce(sum(amount), 0), count(*), jsonb_agg(id) into owed, n, ids from student_charges where student = p_student and status = 'Open';
  if pay then
    select * into p from family_payments where guardian = p_guardian and student = p_student and status = 'Started' and started_at > now() - interval '30 minutes';
    if p.id is not null then
      return jsonb_build_object('title', 'Practice payment', 'intro', format('You are about to pay %s. This is practice: no card is asked for and no real money moves.', _gc_money(p.total)), 'private', true,
        'actions', jsonb_build_array(_gc_a('go', format('Pay %s', _gc_money(p.total)), 'finish_practice_payment', jsonb_build_object('p_payment', p.id, 'p_answer', 'Paid'), '[]', '{"done":"{say}","style":"primary"}'),
          _gc_a('no', 'See a card that is declined', 'finish_practice_payment', jsonb_build_object('p_payment', p.id, 'p_answer', 'Declined'), '[]', '{"done":"{say}"}'),
          _gc_a('stop', 'Stop', 'finish_practice_payment', jsonb_build_object('p_payment', p.id, 'p_answer', 'Stopped'), '[]', '{"done":"{say}"}')),
        'sections', jsonb_build_array(_gc_sec('What you are paying', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', l.what, 'value', _gc_money(l.amount))) order by l.lunch, l.what) from family_payment_lines l where l.payment = p.id), null,
          '{"footer":"When your district connects a payment company, its own page opens here for the card. K12 Stack never sees the number."}')));
    end if;
    if n > 1 then act := act || jsonb_build_array(_gc_a('all', format('Pay all of it, %s', _gc_money(owed)), 'start_family_payment', jsonb_build_object('p_student', p_student, 'p_charges', ids, 'p_mark', '{new}'), '[]', '{"done":"Check it, then pay.","style":"primary"}')); end if;
    if enrolled then act := act || jsonb_build_array(_gc_a('lunch', 'Add lunch money', 'start_family_payment', jsonb_build_object('p_student', p_student, 'p_charges', '[]'::jsonb, 'p_mark', '{new}'),
      jsonb_build_array(_gc_f('p_lunch', 'How much', 'number', true, '25', '{"as":"number","help":"In dollars. You check it before you pay."}')), '{"submit":"Next","done":"Check it, then pay."}')); end if;
  end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.what, 'value', _gc_money(c.amount), 'detail', concat_ws(' · ', c.kind, case when c.due_on is not null then 'Due ' || _fs_date(c.due_on) end), 'status', case when c.due_on < _access_today() then 'Past due' end, 'tone', case when c.due_on < _access_today() then 'warn' end,
      'actions', case when pay then jsonb_build_array(_gc_a('pay', 'Pay ' || _gc_money(c.amount), 'start_family_payment', jsonb_build_object('p_student', p_student, 'p_charges', jsonb_build_array(c.id), 'p_mark', '{new}'), '[]', '{"done":"Check it, then pay."}')) end)) order by c.due_on nulls last, c.added_at) into rows
    from student_charges c where c.student = p_student and c.status = 'Open';
  select jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', c.what, 'value', _gc_money(c.amount), 'status', c.status, 'tone', case when c.status = 'Paid' then 'ok' end, 'detail', concat_ws(' · ', _fs_date((c.closed_at at time zone _tz())::date), case c.paid_how when 'Practice payment' then 'Practice payment' when 'Cash' then 'Cash at the campus' when 'Check' then 'Check at the campus' end))) order by c.closed_at desc) into done
    from (select * from student_charges where student = p_student and status in ('Paid', 'Waived') order by closed_at desc limit 30) c;
  select jsonb_agg(_gc_row(jsonb_build_object('id', e.id, 'title', e.kind, 'value', _gc_money(e.amount), 'detail', concat_ws(' · ', _fs_time(e.at), case when e.payment is not null then 'Practice payment' end), 'facts', jsonb_build_array(jsonb_build_array('Balance after', _gc_money(e.balance))))) order by e.at desc) into lunch
    from (select * from lunch_entries where student = p_student order by at desc limit 20) e;
  return jsonb_build_object('intro', 'What is owed, and what is in the lunch account.', 'private', true,
    'note', case when p_guardian is null then 'Pay at the campus office.' when mode = 'practice' then 'Payments here are practice. No card is asked for and no real money moves.' else 'Your district doesn''t take payments here yet. You can pay at the campus office.' end,
    'tiles', jsonb_build_array(_gc_tile('Owed', _gc_money(owed), case when owed > 0 then 'warn' else 'ok' end), _gc_tile('Lunch account', case when a.student is null then 'None' else _gc_money(a.balance) end, case when a.balance < 0 then 'warn' end, case when a.loaded_as_of is not null then 'As of ' || _fs_time(greatest(a.loaded_as_of, a.updated_at)) end)),
    'actions', act,
    'sections', jsonb_build_array(_gc_sec('Owed now', rows, 'Nothing is owed.'), _gc_sec('Lunch account', lunch, 'Nothing here yet.', '{"footer":"What was eaten each day isn''t shown here."}'), _gc_sec('Paid or let go', done, 'Nothing yet.')));
end $$;

-- ================================================================== work and classes, as a page to read
create function _fs_work_page(d jsonb) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare a jsonb := d -> 'assignment'; w jsonb := d -> 'work'; g jsonb := d -> 'grade'; st text[] := _fs_state(d ->> 'state'); s jsonb := '[]';
begin
  s := s || jsonb_build_array(_gc_sec('What to do', case when _fs_text(a ->> 'instructions') is not null or jsonb_array_length(coalesce(a -> 'files', '[]')) > 0 or jsonb_array_length(coalesce(a -> 'links', '[]')) > 0 then
    jsonb_build_array(_gc_row(jsonb_build_object('id', 'todo', 'title', a ->> 'title', 'body', _fs_text(a ->> 'instructions'), 'files', _fs_files(a -> 'files')))) || _fs_links(a -> 'links') end, 'No directions were written.', '{"read":true}'));
  if w is not null and w <> 'null'::jsonb then
    s := s || jsonb_build_array(_gc_sec('What was turned in', jsonb_build_array(_gc_row(jsonb_build_object('id', 'work', 'title', case when w ->> 'submitted_at' is not null then 'Turned in ' || _fs_time((w ->> 'submitted_at')::timestamptz) else 'Started, not turned in' end,
      'status', case when (w ->> 'late')::boolean then 'Late' end, 'tone', case when (w ->> 'late')::boolean then 'warn' end, 'body', w ->> 'body', 'files', _fs_files(w -> 'files'), 'facts', jsonb_build_array(jsonb_build_array('Sent back because', w ->> 'returned_note'))))) || _fs_links(w -> 'links'), null, '{"read":true}'));
  end if;
  if g is not null and g <> 'null'::jsonb and coalesce((g ->> 'released')::boolean, false) then
    s := s || jsonb_build_array(_gc_sec('Grade', jsonb_build_array(_gc_row(jsonb_build_object('id', 'grade', 'title', case when (g ->> 'excused')::boolean then 'Excused' when g ->> 'score' is null then 'No score' else _fs_num((g ->> 'score')::numeric) || coalesce(' of ' || _fs_num((a ->> 'points')::numeric), '') end,
      'detail', case when g ->> 'graded_at' is not null then 'Graded ' || _fs_time((g ->> 'graded_at')::timestamptz) end, 'body', g ->> 'feedback'))), null, '{"read":true}'));
  end if;
  if jsonb_array_length(coalesce(d -> 'comments', '[]')) > 0 then
    s := s || jsonb_build_array(_gc_sec('Comments', (select jsonb_agg(_gc_row(jsonb_build_object('id', o::text, 'title', coalesce(c ->> 'by', 'Teacher'), 'detail', _fs_time((c ->> 'at')::timestamptz), 'body', c ->> 'body')) order by o) from jsonb_array_elements(d -> 'comments') with ordinality z(c, o)), null, '{"read":true}')); end if;
  return jsonb_build_object('title', a ->> 'title', 'intro', concat_ws(' ', a ->> 'class_name' || '.', case when a ->> 'due_at' is not null then 'Due ' || _fs_time((a ->> 'due_at')::timestamptz) || '.' end),
    'tiles', jsonb_build_array(_gc_tile('Where it stands', st[1], st[2]), _gc_tile('Points', coalesce(_fs_num((a ->> 'points')::numeric), 'None'))), 'sections', s);
end $$;
create function _fs_files(p jsonb) returns jsonb language sql immutable set search_path to 'public' as $$
  select case when jsonb_typeof(p) = 'array' and jsonb_array_length(p) > 0 then (select jsonb_agg(jsonb_build_object('title', f ->> 'name', 'path', case when f ->> 'url' ~ '^/app/samples/[a-z0-9-]+\.[a-z]{3,4}$' then 'sample/' || substr(f ->> 'url', 14) else 'class-files/' || (f ->> 'path') end) order by o) from jsonb_array_elements(p) with ordinality z(f, o) where f ->> 'path' is not null) end
$$;
create function _fs_links(p jsonb) returns jsonb language sql immutable set search_path to 'public' as $$
  select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', 'l' || o, 'title', coalesce(nullif(l ->> 'label', ''), 'A link'), 'link', l ->> 'url', 'link_label', 'Open the link')) order by o), '[]') from jsonb_array_elements(case when jsonb_typeof(p) = 'array' then p else '[]' end) with ordinality z(l, o) where l ->> 'url' ~* '^https://'
$$;
create function _fs_class_page(d jsonb, c jsonb) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare s jsonb := '[]'; u jsonb; cls jsonb := d -> 'class';
begin
  if jsonb_array_length(coalesce(d -> 'updates', '[]')) > 0 then
    s := s || jsonb_build_array(_gc_sec('From the teacher', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'by', 'detail', _fs_time((x ->> 'at')::timestamptz), 'body', _fs_text(x ->> 'body'), 'files', _fs_files(x -> 'files'))) order by o) from jsonb_array_elements(d -> 'updates') with ordinality z(x, o) where o <= 20), null, '{"read":true}')); end if;
  s := s || jsonb_build_array(_gc_sec('Work', (select jsonb_agg(_fs_work(w, false) order by o) from jsonb_array_elements(coalesce(c -> 'work', '[]')) with ordinality z(w, o)), 'No work yet.'));
  for u in select x from jsonb_array_elements(coalesce(d -> 'units', '[]')) with ordinality z(x, o) order by o loop
    s := s || jsonb_build_array(_gc_sec(u ->> 'title', (select jsonb_agg(_gc_row(jsonb_build_object('id', i ->> 'id', 'title', i ->> 'title', 'body', _fs_text(i ->> 'body'), 'files', _fs_files(i -> 'files'), 'link', (select l ->> 'url' from jsonb_array_elements(coalesce(i -> 'links', '[]')) l where l ->> 'url' ~* '^https://' limit 1), 'link_label', 'Open the link',
        'open', case when i ->> 'kind' in ('work', 'quiz') and i ->> 'assignment' is not null then jsonb_build_object('screen', 'Work', 'ref', i ->> 'assignment') end)) order by o) from jsonb_array_elements(coalesce(u -> 'items', '[]')) with ordinality z(i, o)), 'Nothing here yet.', jsonb_strip_nulls(jsonb_build_object('footer', _fs_text(u ->> 'summary')))));
  end loop;
  if jsonb_array_length(coalesce(c -> 'mastery', '[]')) > 0 then
    s := s || jsonb_build_array(_gc_sec('What is being learned', (select jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'standard', 'title', m ->> 'statement', 'detail', m ->> 'code', 'value', (m ->> 'level') || ' of 4')) order by o) from jsonb_array_elements(c -> 'mastery') with ordinality z(m, o)))); end if;
  return jsonb_build_object('title', c ->> 'name', 'intro', concat_ws(' ', 'Taught by ' || (c ->> 'teacher') || '.', _fs_text(cls ->> 'intro')),
    'tiles', jsonb_build_array(_gc_tile('Average', coalesce(_fs_num((c ->> 'average')::numeric), 'None yet')), _gc_tile('Waiting to be graded', coalesce(c ->> 'waiting', '0'))), 'sections', s);
end $$;
create function _fs_classes(p jsonb, p_passing numeric) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', c ->> 'id', 'title', c ->> 'name', 'detail', concat_ws(' · ', c ->> 'teacher', case when (c ->> 'waiting')::int > 0 then _n_words((c ->> 'waiting')::int, 'piece', 'pieces') || ' waiting to be graded' end), 'value', coalesce(_fs_num((c ->> 'average')::numeric), 'None yet'),
    'status', case when (c ->> 'average')::numeric < p_passing then 'Below ' || _fs_num(p_passing) end, 'tone', case when (c ->> 'average')::numeric < p_passing then 'bad' end, 'open', jsonb_build_object('screen', 'Class', 'ref', c ->> 'id'))) order by o) from jsonb_array_elements(coalesce(p, '[]')) with ordinality z(c, o)
$$;

-- ================================================================== what a parent has
create function family_app() returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_guardian_id(); g guardians; kids jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'registered', false, 'reason', 'This sign-in isn''t linked to a family account. Use the link in your welcome email, or ask the campus office.'); end if;
  select * into g from guardians where id = me;
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.first_name || ' ' || s.last_name, 'first', s.first_name, 'grade', s.grade, 'campus', (select name from records where id = s.campus), 'tie', x.tie, 'unread', case when _family_may_talk(s.id, me) then _fs_unread(s.id, me) else 0 end,
      'screens', (select jsonb_agg(jsonb_build_object('screen', f.screen, 'symbol', f.symbol) order by f.sort) from _fs_screens(s.id, me) f)) order by s.first_name, s.last_name), '[]') into kids
    from (select student from student_guardians where guardian = me and active union select student from family_access_grants where guardian = me and active) k join students s on s.id = k.student, lateral (select _fs_tie(s.id, me) tie) x where x.tie is not null;
  return jsonb_build_object('allowed', true, 'registered', true, 'name', g.full_name, 'district', _district_display(), 'students', kids,
    'general', jsonb_build_array(jsonb_build_object('screen', 'School news', 'symbol', 'megaphone')), 'pay', _family_pay_mode());
end $$;

create function _fs_home(p_student uuid, me uuid) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare s students; may text[]; t jsonb := '[]'; need jsonb := '[]'; n int; m int; a lunch_accounts; owed numeric; x record; r jsonb; mine jsonb;
begin
  select * into s from students where id = p_student; select array_agg(screen) into may from _fs_screens(p_student, me);
  if 'Messages' = any (may) then n := _fs_unread(p_student, me); t := t || _gc_tile('New messages', n::text, case when n > 0 then 'warn' end, null, '{"screen":"Messages"}'); end if;
  if 'Grades' = any (may) then
    mine := _student_classes(p_student);
    select count(*) into m from jsonb_array_elements(mine) c, jsonb_array_elements(c -> 'work') w where w ->> 'state' = 'missing';
    t := t || _gc_tile('Missing work', m::text, case when m > 0 then 'bad' else 'ok' end, null, '{"screen":"Grades"}'); end if;
  if 'Fees and lunch' = any (may) then
    select coalesce(sum(amount), 0) into owed from student_charges where student = p_student and status = 'Open'; select * into a from lunch_accounts where student = p_student;
    t := t || _gc_tile('Owed', _gc_money(owed), case when owed > 0 then 'warn' else 'ok' end, null, '{"screen":"Fees and lunch"}') || _gc_tile('Lunch account', case when a.student is null then 'None' else _gc_money(a.balance) end, case when a.balance < 0 then 'warn' end, null, '{"screen":"Fees and lunch"}'); end if;
  if 'Notices' = any (may) then
    select need || coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', 'Sign a notice from school', 'detail', concat_ws(' · ', p.snapshot ->> 'class', 'Sent ' || _fs_date((p.sent_at at time zone _tz())::date)), 'status', 'Needs you', 'tone', 'warn', 'open', '{"screen":"Notices"}'::jsonb)) order by p.sent_at), '[]') into need from progress_notices p where p.student = p_student and p.status = 'sent'; end if;
  if 'Forms' = any (may) then
    r := my_family_forms();
    select need || coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'form', 'title', 'Answer: ' || (f ->> 'title'), 'detail', concat_ws(' · ', f ->> 'unit', case when f ->> 'closes_on' is not null then 'By ' || _fs_date((f ->> 'closes_on')::date) end), 'status', 'Needs you', 'tone', 'warn', 'open', '{"screen":"Forms"}'::jsonb))), '[]') into need
      from jsonb_array_elements(coalesce(r -> 'forms', '[]')) f where (f ->> 'student')::uuid = p_student and (f ->> 'open')::boolean and (f -> 'last' = 'null'::jsonb or f #>> '{last,status}' = 'Sent back'); end if;
  if 'Books and devices' = any (may) then
    select need || coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', 'Bring back: ' || (j ->> 'name'), 'detail', 'Was due ' || _fs_date(c.due_on), 'status', 'Past due', 'tone', 'warn', 'open', '{"screen":"Books and devices"}'::jsonb)) order by c.due_on), '[]') into need
      from checkouts c, lateral _checkout_json(c) j where c.student = p_student and c.closed_on is null and c.due_on < _access_today(); end if;
  if 'Fees and lunch' = any (may) then
    select need || coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', c.id, 'title', 'Pay for: ' || c.what, 'value', _gc_money(c.amount), 'detail', 'Was due ' || _fs_date(c.due_on), 'status', 'Past due', 'tone', 'warn', 'open', '{"screen":"Fees and lunch"}'::jsonb)) order by c.due_on), '[]') into need
      from student_charges c where c.student = p_student and c.status = 'Open' and c.due_on < _access_today(); end if;
  return jsonb_build_object('title', s.first_name, 'intro', format('Grade %s at %s.', s.grade, (select name from records where id = s.campus)), 'private', true,
    'note', case when _age_on(s.birth_date) >= 18 then s.first_name || ' is 18, so some records now belong to them. The campus office can tell you more.' end, 'tiles', t,
    'sections', jsonb_build_array(_gc_sec('Needs you', need, 'Nothing needs you right now.'),
      _gc_sec('Next two weeks', (select jsonb_agg(z.row_ order by z.day, z.at nulls first) from (select * from _fs_calendar_rows(p_student, _access_today(), _access_today() + 14, 'Grades' = any (may)) order by day, at nulls first limit 8) z), 'Nothing on the calendar.', '{"footer":"The whole calendar is under Calendar."}')));
end $$;

create function _fs_messages(p_student uuid, me uuid, p_ref text) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare t family_threads; rows jsonb; opts jsonb; nm text; teach boolean;
begin
  if p_ref is not null then
    select * into t from family_threads where id::text = p_ref and student = p_student and guardian = me;
    if t.id is null then return null; end if;
    select full_name into nm from people where id = t.person; teach := exists (select 1 from _teachers_of(p_student) x where x.person = t.person);
    rows := _family_thread_rows(t.id, 'family'); update family_threads set family_read_at = clock_timestamp() where id = t.id;
    return jsonb_build_object('title', nm, 'intro', format('About %s.', (select first_name from students where id = p_student)), 'private', true, 'back', jsonb_build_object('label', 'All messages'),
      'note', case when t.paused_at is not null then 'The campus office paused this conversation. Please call the campus.' when not teach then 'This person doesn''t teach your child now, so you can read this but not write.' end,
      'actions', case when t.paused_at is null and teach and _family_messages_open() then jsonb_build_array(_gc_a('reply', 'Write back', 'write_to_teacher', jsonb_build_object('p_student', p_student, 'p_person', t.person, 'p_mark', '{new}'), jsonb_build_array(_gc_f('p_body', 'Message', 'long', true)), '{"submit":"Send","done":"Sent.","style":"primary"}')) else '[]'::jsonb end,
      'sections', jsonb_build_array(_gc_sec('Newest first', rows, 'Nothing written yet.', '{"read":true,"footer":"This stays with the school. Campus leaders can read it. If someone is in danger, call 911."}')));
  end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.full_name, 'detail', _fs_time(z.last_at), 'status', case when z.n > 0 then format('%s new', z.n) end, 'tone', case when z.n > 0 then 'warn' end, 'open', jsonb_build_object('screen', 'Messages', 'ref', z.id))) order by (z.n > 0) desc, z.last_at desc) into rows
    from (select f.id, f.last_at, p.full_name, (select count(*) from family_messages m where m.thread = f.id and m.sent_from = 'staff' and m.sent_at > coalesce(f.family_read_at, '-infinity')) n from family_threads f join people p on p.id = f.person where f.student = p_student and f.guardian = me) z;
  select jsonb_agg(jsonb_build_object('value', x.person, 'label', x.name || ', ' || x.classes) order by x.name) into opts from _teachers_of(p_student) x;
  return jsonb_build_object('intro', format('Write to the people who teach %s, and read what they send you.', (select first_name from students where id = p_student)), 'private', true,
    'note', case when not _family_messages_open() then 'Your district has turned messages off. You can read what was written before.' end,
    'actions', case when opts is not null and _family_messages_open() then jsonb_build_array(_gc_a('write', 'Write to a teacher', 'write_to_teacher', jsonb_build_object('p_student', p_student, 'p_mark', '{new}'),
      jsonb_build_array(_gc_f('p_person', 'Teacher', 'choice', true, case when jsonb_array_length(opts) = 1 then opts -> 0 ->> 'value' end, jsonb_build_object('options', opts)), _gc_f('p_body', 'Message', 'long', true)), '{"intro":"For something urgent, such as who picks up your child today, call the campus office.","submit":"Send","done":"Sent.","style":"primary"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Conversations', rows, 'No messages yet.', '{"footer":"Only you and the teacher see your conversation, and campus leaders if they need to. Another parent can''t see it."}')));
end $$;

create function _fs_forms(p_student uuid) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare r jsonb := my_family_forms(); rows jsonb;
begin
  select jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'form', 'title', f ->> 'title', 'detail', concat_ws(' · ', f ->> 'unit', case when f ->> 'closes_on' is not null then 'Answer by ' || _fs_date((f ->> 'closes_on')::date) end), 'body', _fs_text(f ->> 'intro'),
      'status', case when f -> 'last' = 'null'::jsonb then case when (f ->> 'open')::boolean then 'Needs you' else 'Closed' end when f #>> '{last,status}' = 'Sent back' then 'Sent back' when f #>> '{last,says}' is not null then case when (f #>> '{last,says}')::boolean then 'You said yes' else 'You said no' end else 'Answered' end,
      'tone', case when (f ->> 'open')::boolean and (f -> 'last' = 'null'::jsonb or f #>> '{last,status}' = 'Sent back') then 'warn' when f -> 'last' <> 'null'::jsonb then 'ok' end,
      'facts', jsonb_build_array(jsonb_build_array('What the school said', case when f #>> '{last,status}' = 'Sent back' then f #>> '{last,note}' end)),
      'actions', case when not (f ->> 'open')::boolean then case when nullif(f ->> 'consent', '') is not null and (f #>> '{last,says}')::boolean then jsonb_build_array(_gc_a('back', 'Take back your yes', 'send_family_form', q.base || '{"p_says":false,"p_answers":{}}'::jsonb, '[]', '{"confirm":"Take back your yes? The school keeps both answers, with the dates.","done":"The school has your answer."}')) end
        when q.file then '[]'::jsonb
        when nullif(f ->> 'consent', '') is null then jsonb_build_array(_gc_a('answer', 'Answer', 'send_family_form', q.base || '{"p_answers":{}}'::jsonb, q.fields, jsonb_build_object('intro', q.priv, 'submit', 'Send', 'done', 'Sent. The school has your answer.', 'style', 'primary')))
        else jsonb_build_array(_gc_a('yes', 'Say yes', 'send_family_form', q.base || '{"p_says":true,"p_answers":{}}'::jsonb, q.fields, jsonb_build_object('intro', concat_ws(' ', f ->> 'consent', q.priv), 'submit', 'Yes, send it', 'confirm', case when jsonb_array_length(q.fields) = 0 then f ->> 'consent' end, 'done', 'Sent. The school has your answer.', 'style', 'primary')),
          _gc_a('no', 'Say no', 'send_family_form', q.base || '{"p_says":false,"p_answers":{}}'::jsonb, '[]', jsonb_build_object('confirm', 'Send a no for this? "' || (f ->> 'consent') || '"', 'done', 'Sent. The school has your answer.'))) end)) order by o) into rows
    from jsonb_array_elements(coalesce(r -> 'forms', '[]')) with ordinality z(f, o),
    lateral (select jsonb_build_object('p_form', f ->> 'form', 'p_student', p_student, 'p_replaces', case when (f ->> 'many')::boolean and f #>> '{last,status}' = 'Sent back' then f #>> '{last,id}' end) base,
        case when (f ->> 'private')::boolean then 'Some of these questions are private. Your answers are stored locked, and each time someone opens them it is recorded.' end priv,
        exists (select 1 from jsonb_array_elements(coalesce(f -> 'sections', '[]')) sc, jsonb_array_elements(coalesce(sc -> 'questions', '[]')) qu where qu ->> 'kind' = 'file') file,
        (select coalesce(jsonb_agg(_gc_f(qu ->> 'id', qu ->> 'label', case qu ->> 'kind' when 'short' then 'text' else qu ->> 'kind' end, coalesce((qu ->> 'required')::boolean, false), null,
             jsonb_strip_nulls(jsonb_build_object('arg', 'p_answers.' || (qu ->> 'id'), 'blank', 'omit', 'help', qu ->> 'help', 'options', case when qu ->> 'kind' = 'choice' then (select jsonb_agg(jsonb_build_object('value', c, 'label', c)) from jsonb_array_elements_text(qu -> 'choices') c) end,
               'when', case when qu ? 'show_if' and qu -> 'show_if' <> 'null'::jsonb then jsonb_build_object('field', qu #>> '{show_if,q}', 'is', qu #>> '{show_if,is}') end))) order by so, qo), '[]')
           from jsonb_array_elements(coalesce(f -> 'sections', '[]')) with ordinality sx(sc, so), jsonb_array_elements(coalesce(sc -> 'questions', '[]')) with ordinality qx(qu, qo)) fields) q
   where (f ->> 'student')::uuid = p_student;
  return jsonb_build_object('intro', 'Forms the school sent about this student.', 'private', true, 'sections', jsonb_build_array(_gc_sec('Forms to read and answer', rows, 'No forms right now.', '{"read":true,"footer":"Your answer is a record, not a signature. If you change your mind, answer again. The school keeps both, with the dates. A form that asks for a file is answered at the campus office."}')));
end $$;

create function send_registration(p_id uuid, p_phone text default null, p_email text default null, p_address text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare r jsonb;
begin
  r := update_registration(p_id, jsonb_build_object('adult_phone', p_phone, 'adult_email', p_email, 'address', p_address));
  if not (r ->> 'allowed')::boolean then return r; end if;
  return submit_registration(p_id);
end $$;

create function _fs_registration(p_student uuid) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare r jsonb := my_registrations(); t jsonb := my_transfers(); camps jsonb; acts jsonb := '[]'; regs jsonb; trs jsonb; me_ boolean;
begin
  select jsonb_agg(jsonb_build_object('value', c ->> 'id', 'label', c ->> 'name')) into camps from jsonb_array_elements(coalesce(r -> 'campuses', '[]')) c;
  if coalesce((r ->> 'open')::boolean, false) then acts := acts || jsonb_build_array(_gc_a('reg', 'Register another child', 'start_registration', '{"p":{}}', jsonb_build_array(_gc_f('first_name', 'First name', 'text', true, null, '{"arg":"p.first_name"}'), _gc_f('last_name', 'Last name', 'text', true, null, '{"arg":"p.last_name"}'),
      _gc_f('birth_date', 'Date of birth', 'date', true, null, '{"arg":"p.birth_date"}'), _gc_f('grade', 'Grade', 'text', false, null, '{"arg":"p.grade","help":"K, 1, 2 and so on"}'), _gc_f('campus', 'Campus', 'choice', true, null, jsonb_build_object('arg', 'p.campus', 'options', camps))), '{"done":"Started. Check the details below and send it in."}')); end if;
  me_ := exists (select 1 from jsonb_array_elements(coalesce(t -> 'students', '[]')) k where (k ->> 'id')::uuid = p_student)
     and not exists (select 1 from transfer_requests q where q.student = p_student and q.guardian = current_guardian_id() and q.status in ('Asked', 'Offered', 'Accepted'));
  if coalesce((t ->> 'open')::boolean, false) and me_ then acts := acts || jsonb_build_array(_gc_a('move', 'Ask for another campus', 'ask_transfer', jsonb_build_object('p_student', p_student), jsonb_build_array(
      _gc_f('p_year', 'School year', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', y ->> 'id', 'label', y ->> 'name')) from jsonb_array_elements(coalesce(t -> 'years', '[]')) y))),
      _gc_f('p_campus', 'Campus you are asking for', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', c ->> 'id', 'label', c ->> 'name')) from jsonb_array_elements(coalesce(t -> 'campuses', '[]')) c))),
      _gc_f('p_reason', 'Why you are asking', 'long', true, null, '{"help":"Only the people who decide can open what you write, and each opening is recorded."}')), '{"intro":"Nothing changes until you say yes to an offer. The district''s rules are on this screen.","submit":"Send the request","done":"Sent. The answer comes back here."}')); end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'student', 'detail', concat_ws(' · ', x ->> 'year', x ->> 'campus'), 'status', case when x ->> 'status' = 'Draft' then 'Needs you' else x ->> 'status' end, 'tone', case x ->> 'status' when 'Draft' then 'warn' when 'Approved' then 'ok' when 'Denied' then 'bad' end, 'body', case when x ->> 'status' = 'Denied' then x ->> 'decision_note' end,
      'lines', (select jsonb_agg(jsonb_build_object('title', q ->> 'label', 'value', case when q ->> 'status' = 'Missing' then 'Bring it to the campus' else 'Here' end)) from jsonb_array_elements(coalesce(x -> 'documents', '[]')) q),
      'actions', case when x ->> 'status' = 'Draft' then jsonb_build_array(_gc_a('send', 'Check and send it in', 'send_registration', jsonb_build_object('p_id', x ->> 'id'), jsonb_build_array(_gc_f('p_phone', 'Phone', 'text', false, x ->> 'adult_phone'), _gc_f('p_email', 'Email', 'email', false, x ->> 'adult_email'), _gc_f('p_address', 'Home address', 'text', false, x ->> 'address')), '{"submit":"These are right. Send it in","done":"Sent to the campus office.","style":"primary"}')) end)) order by o) into regs
    from jsonb_array_elements(coalesce(r -> 'registrations', '[]')) with ordinality z(x, o);
  select jsonb_agg(_gc_row(jsonb_build_object('id', q ->> 'id', 'title', (q ->> 'student') || ' to ' || (q ->> 'to'), 'detail', concat_ws(' · ', q ->> 'year', case when q ->> 'status' in ('Offered', 'Accepted') and q ->> 'starts_on' is not null then 'First day ' || _fs_date((q ->> 'starts_on')::date) end, case when q ->> 'status' = 'Offered' and q ->> 'answer_by' is not null then 'Answer by ' || _fs_date((q ->> 'answer_by')::date) end), 'body', q ->> 'decision',
      'status', case q ->> 'status' when 'Asked' then 'The district is reading it' when 'Offered' then 'A place is offered' when 'Accepted' then 'You said yes' when 'Declined' then 'You said no' when 'Withdrawn' then 'Taken back' when 'Expired' then 'The day to answer has passed' when 'Moved' then 'Moved' when 'Stopped' then 'Contact the campus office' else q ->> 'status' end,
      'tone', case when q ->> 'status' in ('Offered', 'Asked') then 'warn' when q ->> 'status' in ('Not approved', 'Expired', 'Stopped') then 'bad' when q ->> 'status' in ('Accepted', 'Moved') then 'ok' end,
      'actions', case when q ->> 'status' = 'Offered' then jsonb_build_array(_gc_a('yes', 'Yes, move', 'answer_transfer', jsonb_build_object('p_id', q ->> 'id', 'p_accept', true), '[]', jsonb_build_object('confirm', format('Move %s to %s?', q ->> 'student', q ->> 'to'), 'done', 'Done.', 'style', 'primary')), _gc_a('no', 'No, stay', 'answer_transfer', jsonb_build_object('p_id', q ->> 'id', 'p_accept', false), '[]', '{"confirm":"Turn this place down?","done":"The district is told."}'))
        when q ->> 'status' in ('Asked', 'Accepted') then jsonb_build_array(_gc_a('back', 'Take this request back', 'withdraw_transfer', jsonb_build_object('p_id', q ->> 'id'), '[]', '{"confirm":"Take this request back?","done":"Taken back.","style":"destructive"}')) end)) order by o) into trs
    from jsonb_array_elements(coalesce(t -> 'requests', '[]')) with ordinality z(q, o);
  return jsonb_build_object('intro', 'Register a child, or ask for another campus.', 'private', true, 'actions', acts, 'sections', jsonb_build_array(_gc_sec('Registration', regs, 'Nothing here. ' || case when coalesce((r ->> 'open')::boolean, false) then '' else 'Online registration isn''t open right now.' end))
    || case when trs is not null or coalesce((t ->> 'open')::boolean, false) then jsonb_build_array(_gc_sec('Another campus', trs, 'You haven''t asked for another campus.')) else '[]'::jsonb end
    || case when coalesce((t ->> 'open')::boolean, false) and nullif(t ->> 'rules', '') is not null then jsonb_build_array(jsonb_build_object('title', 'The district''s rules for transfers', 'text', t ->> 'rules')) else '[]'::jsonb end);
end $$;

create function _fs_family(p_student uuid, me uuid) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare h jsonb; k jsonb; prim boolean; words constant jsonb := '{"grades":"Grades","attendance":"Attendance","fees_view":"See fees and lunch","fees_pay":"Pay fees and lunch","discipline":"Discipline","messages":"Messages with teachers","transportation":"Bus"}'; pick jsonb;
begin
  h := family_home(); select x into k from jsonb_array_elements(coalesce(h -> 'students', '[]')) x where (x ->> 'id')::uuid = p_student; prim := coalesce((k ->> 'primary')::boolean, false);
  select jsonb_agg(_gc_f(s, words ->> s, 'yesno', false, 'No', jsonb_build_object('arg', 'p_scopes', 'as', 'flag', 'item', s)) order by o) into pick from unnest(_family_scopes()) with ordinality z(s, o);
  return jsonb_build_object('intro', 'The adults on file for this student, and family you invited.', 'private', true,
    'actions', case when prim and not (k ->> 'age18')::boolean then jsonb_build_array(_gc_a('invite', 'Invite family', 'invite_family', jsonb_build_object('p_student', p_student, 'p_scopes', '[]'::jsonb), jsonb_build_array(_gc_f('p_email', 'Their email', 'email', true), _gc_f('p_relationship', 'How they are related', 'text', true, null, '{"help":"Grandparent, sitter, tutor and so on"}')) || pick,
      '{"intro":"Choose what they can see. You can change or remove this any time. It never changes a parent''s own rights.","submit":"Send the invitation","done":"Invited. The link is good for {expires_in_days} days."}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('On file', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.guardian, 'title', c.full_name, 'detail', concat_ws(' · ', initcap(c.relationship), case when c.is_primary then 'Primary' end), 'facts', jsonb_build_array(jsonb_build_array('Email', c.email), jsonb_build_array('Phone', c.phone), jsonb_build_array('Address', case when c.guardian = me then c.address end)))) order by c.is_primary desc, c.full_name) from family_contacts(p_student) c), null, '{"footer":"The campus office keeps this list. Ask them to change it."}'))
      || case when prim then jsonb_build_array(_gc_sec('Family you invited', (select jsonb_agg(_gc_row(jsonb_build_object('id', f ->> 'grant', 'title', f ->> 'name', 'detail', (select string_agg(words ->> s, ', ') from jsonb_array_elements_text(f -> 'scopes') s),
          'actions', jsonb_build_array(_gc_a('change', 'Change what they see', 'change_family_access', jsonb_build_object('p_grant', f ->> 'grant', 'p_scopes', '[]'::jsonb), (select jsonb_agg(_gc_f(s, words ->> s, 'yesno', false, case when f -> 'scopes' ? s then 'Yes' else 'No' end, jsonb_build_object('arg', 'p_scopes', 'as', 'flag', 'item', s)) order by o) from unnest(_family_scopes()) with ordinality z(s, o)), '{"intro":"With every answer on No, they can''t see anything any more.","done":"Saved."}'),
            _gc_a('remove', 'Remove them', 'change_family_access', jsonb_build_object('p_grant', f ->> 'grant', 'p_scopes', '[]'::jsonb), '[]', '{"confirm":"Remove this person? They stop seeing anything at once.","done":"Removed.","style":"destructive"}'))))) from jsonb_array_elements(coalesce(k -> 'family', '[]')) f), 'No one yet.'),
        _gc_sec('Waiting for an answer', (select jsonb_agg(_gc_row(jsonb_build_object('id', i ->> 'id', 'title', i ->> 'email', 'detail', concat_ws(' · ', i ->> 'relationship', 'Good until ' || _fs_date(((i ->> 'expires')::timestamptz at time zone _tz())::date)), 'actions', jsonb_build_array(_gc_a('cancel', 'Cancel it', 'cancel_family_invitation', jsonb_build_object('p_id', i ->> 'id'), '[]', '{"done":"Cancelled.","style":"destructive"}'))))) from jsonb_array_elements(coalesce(k -> 'pending', '[]')) i), 'No invitations are waiting.')) else '[]'::jsonb end);
end $$;

-- One screen for one child. The student is checked first, then the screen, then the part of it that has its own rule.
create function family_screen(p_student uuid, p_screen text, p_ref text default null, p_q text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_guardian_id(); r jsonb; out jsonb; ref text := nullif(trim(coalesce(p_ref, '')), ''); s students; c jsonb; base text := case when p_screen in ('Class', 'Work') then 'Grades' else p_screen end;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the family portal.'); end if;
  if p_screen = 'School news' then
    r := my_family_messages();
    return jsonb_build_object('allowed', true, 'screen', p_screen, 'intro', 'What the district and your campuses sent to every family.', 'sections', jsonb_build_array(_gc_sec('Newest first', (select jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', m ->> 'title', 'detail', _fs_time((m ->> 'sent_at')::timestamptz), 'body', _fs_text(m ->> 'body'))) order by o) from jsonb_array_elements(r) with ordinality z(m, o)), 'Nothing yet.', '{"read":true}')));
  end if;
  if p_student is null or not exists (select 1 from _fs_screens(p_student, me) f where f.screen = base) then
    return refuse('student.portal.view', 'This isn''t open to you for this student. The campus office can help.', format('guardian %s student %s %s', me, p_student, left(p_screen, 40))); end if;
  select * into s from students where id = p_student;
  case p_screen
    when 'Home' then out := _fs_home(p_student, me); insert into disclosure_log (student, guardian, area, basis) values (p_student, me, 'summary', 'family app');
    when 'Grades' then r := family_grades(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', format('%s''s classes. Open one to see the work.', s.first_name), 'private', true, 'sections', jsonb_build_array(_gc_sec('Classes', _fs_classes(r -> 'classes', (r ->> 'passing')::numeric), 'No classes yet.', jsonb_build_object('footer', format('Teachers have %s days to grade work after it is due.', r ->> 'window_days'))),
        _gc_sec('Not turned in', (select jsonb_agg(_fs_work(w) order by w ->> 'due_at') from jsonb_array_elements(r -> 'classes') k, jsonb_array_elements(k -> 'work') w where w ->> 'state' in ('missing', 'returned')), 'Nothing is missing.')));
    when 'Class' then r := family_grades(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      select k into c from jsonb_array_elements(r -> 'classes') k where k ->> 'id' = ref; if c is null then return refuse('student.portal.view', 'That class isn''t one of this student''s.', left(ref, 60)); end if;
      r := family_class_page(p_student, ref::uuid); out := _fs_class_page(case when (r ->> 'allowed')::boolean then r else '{}'::jsonb end, c) || jsonb_build_object('private', true, 'back', jsonb_build_object('label', 'Grades', 'screen', 'Grades'));
    when 'Work' then if ref !~ '^[0-9a-f-]{36}$' or ref is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a piece of work.'); end if;
      r := family_work_detail(p_student, ref::uuid); if not (r ->> 'allowed')::boolean then return r; end if; out := _fs_work_page(r) || jsonb_build_object('private', true, 'back', jsonb_build_object('label', 'Grades', 'screen', 'Grades'));
    when 'Messages' then out := _fs_messages(p_student, me, ref);
    when 'Calendar' then out := _fs_calendar(p_student, ref, coalesce(_portal_may(p_student, 'grades'), false)) || case when _portal_may(p_student, 'grades') then '{"private":true}'::jsonb else '{}'::jsonb end;
    when 'Fees and lunch' then r := portal_view(p_student, 'fees'); if not (r ->> 'allowed')::boolean then return r; end if; out := _fs_money(p_student, me, _family_money_right(p_student, me));
    when 'Books and devices' then r := my_student_items(); select k into c from jsonb_array_elements(coalesce(r -> 'students', '[]')) k where (k ->> 'id')::uuid = p_student;
      out := _fs_items(c, s.first_name);
    when 'Attendance' then r := family_attendance(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', 'Absences and tardies from the last four months.', 'private', true,
        'actions', case when _fs_tie(p_student, me) = 'parent' then jsonb_build_array(_gc_a('note', 'Report an absence', 'report_absence', jsonb_build_object('p_student', p_student), jsonb_build_array(_gc_f('p_from', 'First day', 'date', true, _access_today()::text), _gc_f('p_to', 'Last day, if more than one', 'date'), _gc_f('p_reason', 'Why', 'long', true)), '{"submit":"Send the note","done":"Sent to the campus.","style":"primary"}')) else '[]'::jsonb end,
        'sections', jsonb_build_array(_gc_sec('Days', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'd' || o, 'title', _fs_date((d ->> 'day')::date), 'detail', d ->> 'label', 'status', case when (d ->> 'excused')::boolean then 'Excused' end, 'tone', case when d ->> 'kind' = 'absent' and not coalesce((d ->> 'excused')::boolean, false) then 'warn' end)) order by o) from jsonb_array_elements(r -> 'days') with ordinality z(d, o)), 'No absences or tardies.'),
          _gc_sec('Notes you sent', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'n' || o, 'title', _fs_date((n ->> 'from')::date) || case when n ->> 'to' > n ->> 'from' then ' to ' || _fs_date((n ->> 'to')::date) else '' end, 'status', n ->> 'status', 'tone', case n ->> 'status' when 'Accepted' then 'ok' when 'Not accepted' then 'bad' end)) order by o) from jsonb_array_elements(r -> 'notes') with ordinality z(n, o)), 'None yet.'))
          || case when jsonb_array_length(coalesce(r -> 'letters', '[]')) > 0 then jsonb_build_array(_gc_sec('Letters from the campus', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'l' || o, 'title', l ->> 'title', 'detail', _fs_date((l ->> 'on')::date), 'body', l ->> 'body')) order by o) from jsonb_array_elements(r -> 'letters') with ordinality z(l, o)), null, '{"read":true}')) else '[]'::jsonb end);
    when 'Report cards' then r := family_report_cards(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', 'Grades as they were posted at the end of each grading period.', 'private', true, 'empty', 'No report cards yet.', 'sections', coalesce((select jsonb_agg(_gc_sec(k ->> 'period', (select jsonb_agg(_gc_row(jsonb_build_object('id', g ->> 'id', 'title', g ->> 'course', 'detail', g ->> 'teacher', 'value', _fs_num((g ->> 'grade')::numeric), 'body', g ->> 'comment', 'status', case when (g ->> 'grade')::numeric < (r ->> 'passing')::numeric then 'Below ' || (r ->> 'passing') end, 'tone', case when (g ->> 'grade')::numeric < (r ->> 'passing')::numeric then 'bad' end)) order by g ->> 'course') from jsonb_array_elements(k -> 'grades') g), 'No grades posted.',
        jsonb_build_object('footer', format('%s, %s.', _n_words(coalesce((k ->> 'absences')::int, 0), 'absence', 'absences'), _n_words(coalesce((k ->> 'tardies')::int, 0), 'tardy', 'tardies')))) order by o) from jsonb_array_elements(r -> 'cards') with ordinality z(k, o)), '[]'));
    when 'Notices' then r := family_notices(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', 'Notices about progress. Sign each one to say you received it.', 'private', true, 'sections', jsonb_build_array(_gc_sec('Notices', (select jsonb_agg(_gc_row(jsonb_build_object('id', n ->> 'id', 'title', case when n ->> 'kind' = 'twelve_week' then '12-week progress notice' else 'Progress notice: ' || coalesce(n #>> '{snapshot,class}', '') end, 'detail', format('No. %s · Sent %s', n ->> 'no', _fs_date(((n ->> 'sent_at')::timestamptz at time zone _tz())::date)),
          'status', case when n ->> 'status' = 'acknowledged' then 'Signed' else 'Needs you' end, 'tone', case when n ->> 'status' = 'acknowledged' then 'ok' else 'warn' end, 'body', concat_ws(E'\n\n', n ->> 'comment', n #>> '{snapshot,basis}'),
          'facts', jsonb_build_array(jsonb_build_array('Average', case when n ->> 'average' is not null then format('%s (the district''s line is %s)', _fs_num((n ->> 'average')::numeric), coalesce(n #>> '{snapshot,threshold}', '70')) end), jsonb_build_array('Missing work', (select string_agg(x, ', ') from jsonb_array_elements_text(coalesce(n #> '{snapshot,missing}', '[]')) x)), jsonb_build_array('Signed by', n ->> 'signed_by')),
          'actions', case when n ->> 'status' <> 'acknowledged' and (r ->> 'esign')::boolean then jsonb_build_array(_gc_a('sign', 'Sign it', 'acknowledge_progress_notice', jsonb_build_object('p_id', n ->> 'id'), jsonb_build_array(_gc_f('p_typed_name', 'Your full name', 'text', true), _gc_f('p_conference', 'I''d like a conference with the teacher', 'yesno', false, 'No', '{"as":"bool"}'), _gc_f('p_comment', 'Comment for the teacher', 'long')),
            '{"intro":"By typing your name you sign that you received this notice. The school keeps a record of when and how you signed.","submit":"Sign","done":"Signed.","style":"primary"}')) end)) order by o) from jsonb_array_elements(r -> 'notices') with ordinality z(n, o)), 'No notices.', jsonb_build_object('read', true, 'footer', case when (r ->> 'esign')::boolean then 'You can sign here, or sign a paper copy from the campus. Both count.' else 'The district takes signatures on paper. Ask the campus for a copy.' end))));
    when 'Forms' then out := _fs_forms(p_student);
    when 'Bus' then r := tr_family_bus(p_student);
      if not (r ->> 'allowed')::boolean then out := jsonb_build_object('intro', r ->> 'reason', 'sections', '[]'::jsonb);
      else out := jsonb_build_object('intro', format('%s''s bus today.', s.first_name), 'private', true, 'sections', jsonb_build_array(_gc_sec('Today', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'b' || o, 'title', concat_ws(', ', case x ->> 'direction' when 'AM' then 'To school' when 'PM' then 'Home from school' when 'to_school' then 'To school' when 'from_school' then 'Home from school' else x ->> 'direction' end, x ->> 'time'), 'detail', concat_ws(' · ', x ->> 'stop', 'Bus ' || (x ->> 'bus')),
          'status', case when (x ->> 'minutes_late')::int > 2 then format('%s minutes late', x ->> 'minutes_late') else x ->> 'state' end, 'tone', case when (x ->> 'minutes_late')::int > 2 then 'warn' end, 'facts', jsonb_build_array(jsonb_build_array('Reached your stop', x ->> 'reached'), jsonb_build_array('Where the bus is', case when x -> 'near' is not null and x -> 'near' <> 'null'::jsonb then 'Near your stop now' else x ->> 'near_note' end)))) order by o) from jsonb_array_elements(r -> 'rides') with ordinality z(x, o)), 'No bus is planned for this student today.'))); end if;
    when 'Discipline' then r := family_discipline(p_student); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', 'Anything from the last year. The campus can talk with you about any of it.', 'private', true, 'sections', jsonb_build_array(_gc_sec('Records', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'x' || o, 'title', a ->> 'action', 'detail', concat_ws(' · ', _fs_date((a ->> 'date')::date), a ->> 'behavior', case when (a ->> 'days')::numeric > 0 then _n_words((a ->> 'days')::numeric::bigint, 'day', 'days') end))) order by o) from jsonb_array_elements(r -> 'actions') with ordinality z(a, o)), 'Nothing on record.')));
    when 'Teaching materials' then r := family_materials(p_student, p_q); if not (r ->> 'allowed')::boolean then return r; end if;
      out := jsonb_build_object('intro', concat_ws(' ', r ->> 'basis', 'In person: ' || nullif(r ->> 'hours', '')), 'search', jsonb_build_object('prompt', 'Search the materials', 'q', p_q),
        'actions', case when jsonb_array_length(coalesce(r -> 'subjects', '[]')) > 0 and _fs_tie(p_student, me) = 'parent' then jsonb_build_array(_gc_a('ask', 'Ask for a review', 'request_material_review', jsonb_build_object('p_student', p_student), jsonb_build_array(_gc_f('p_subject', 'Subject', 'choice', true, null, jsonb_build_object('options', (select jsonb_agg(jsonb_build_object('value', x, 'label', x)) from jsonb_array_elements_text(r -> 'subjects') x))), _gc_f('p_reason', 'What concerns you', 'long')), '{"submit":"Send the request","done":"Sent. Your request is number {request_no}."}')) else '[]'::jsonb end,
        'sections', coalesce((select jsonb_agg(_gc_sec(k ->> 'class', (select jsonb_agg(_gc_row(jsonb_build_object('id', m ->> 'id', 'title', m ->> 'title', 'detail', m ->> 'summary', 'body', _fs_text(m ->> 'body'), 'link', (select l ->> 'url' from jsonb_array_elements(coalesce(m -> 'links', '[]')) l where l ->> 'url' ~* '^https://' limit 1), 'link_label', 'Open the material')) order by mo) from jsonb_array_elements(k -> 'materials') with ordinality mz(m, mo)), 'Nothing to show for this class.') order by o) from jsonb_array_elements(coalesce(r -> 'classes', '[]')) with ordinality z(k, o)), '[]')
          || case when jsonb_array_length(coalesce(r -> 'my_requests', '[]')) > 0 then jsonb_build_array(_gc_sec('What you asked for', (select jsonb_agg(_gc_row(jsonb_build_object('id', q ->> 'no', 'title', format('Request %s, %s', q ->> 'no', q ->> 'subject'), 'status', initcap(q ->> 'status'), 'body', concat_ws(E'\n', q ->> 'decision', q ->> 'outcome')))) from jsonb_array_elements(r -> 'my_requests') q))) else '[]'::jsonb end);
    when 'Registration' then out := _fs_registration(p_student);
    when 'Family' then out := _fs_family(p_student, me);
  end case;
  if out is null then return jsonb_build_object('allowed', false, 'reason', 'That isn''t here any more. Go back and look at the list.'); end if;
  return _fs_tidy(jsonb_build_object('allowed', true, 'screen', p_screen, 'student', s.first_name, 'ref', coalesce(ref, out -> 'pick' ->> 'ref')) || out);
end $$;

create function _fs_items(k jsonb, p_name text) returns jsonb language sql stable security definer set search_path to 'public' as $$
  select jsonb_build_object('intro', format('What %s has from school, and when it is due back.', p_name), 'private', true, 'sections', jsonb_build_array(
    _gc_sec('Checked out', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'i' || o, 'title', i ->> 'name', 'detail', concat_ws(' · ', i ->> 'what', i ->> 'code', case when (i ->> 'qty')::int > 1 then (i ->> 'qty') || ' of them' end, (select 'With ' || string_agg(lower(x), ' and ') from jsonb_array_elements_text(coalesce(i -> 'accessories', '[]')) x)),
      'value', case when i ->> 'due_on' is not null then 'Due ' || to_char((i ->> 'due_on')::date, 'FMMon FMDD') end, 'status', case when (i ->> 'overdue')::boolean then 'Past due' end, 'tone', case when (i ->> 'overdue')::boolean then 'warn' end)) order by (i ->> 'due_on')::date nulls last) from jsonb_array_elements(coalesce(k -> 'items', '[]')) with ordinality z(i, o)), 'Nothing is checked out.'))
    || case when jsonb_array_length(coalesce(k -> 'lost', '[]')) > 0 then jsonb_build_array(_gc_sec('Lost or damaged', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'x' || o, 'title', l ->> 'name', 'detail', concat_ws(' · ', l ->> 'kind', _fs_date((l ->> 'on')::date))))) from jsonb_array_elements(k -> 'lost') with ordinality z(l, o)), null, '{"footer":"The campus office can tell you what happens next."}')) else '[]'::jsonb end)
$$;

-- ================================================================== what a student has
create function student_app() returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_student_id(); s students; adult boolean;
begin
  if me is null then
    if exists (select 1 from students x where x.auth_user_id = auth.uid() and not _student_old_enough(x.birth_date)) then return jsonb_build_object('allowed', false, 'registered', false, 'reason', 'Your school doesn''t open student sign-ins at your age. Your parent or guardian can see your classes and grades with theirs.'); end if;
    return jsonb_build_object('allowed', false, 'registered', false, 'reason', 'This sign-in isn''t linked to a student account. Use your school email, or ask your campus office.'); end if;
  select * into s from students where id = me; adult := _age_on(s.birth_date) >= 18;
  return jsonb_build_object('allowed', true, 'registered', true, 'name', s.first_name, 'grade', s.grade, 'campus', (select name from records where id = s.campus), 'district', _district_display(),
    'screens', jsonb_build_array(jsonb_build_object('screen', 'To do', 'symbol', 'checklist'), jsonb_build_object('screen', 'Classes', 'symbol', 'graduationcap'), jsonb_build_object('screen', 'Calendar', 'symbol', 'calendar'))
      || case when coalesce((_setting('checkout_family_view') #>> '{}')::boolean, false) then jsonb_build_array(jsonb_build_object('screen', 'Books and devices', 'symbol', 'books.vertical')) else '[]'::jsonb end
      || case when adult and coalesce((_setting('family_fees_view') #>> '{}')::boolean, true) then jsonb_build_array(jsonb_build_object('screen', 'Fees and lunch', 'symbol', 'fork.knife')) else '[]'::jsonb end);
end $$;

create function student_screen(p_screen text, p_ref text default null, p_q text default null) returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_student_id(); h jsonb; r jsonb; c jsonb; out jsonb; ref text := nullif(trim(coalesce(p_ref, '')), ''); s students; n int; m int; base text := case when p_screen in ('Class', 'Work') then 'Classes' else p_screen end;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your school account.'); end if;
  if not exists (select 1 from jsonb_array_elements(student_app() -> 'screens') x where x ->> 'screen' = base) then return refuse('student.portal.view', 'That screen isn''t yours.', left(p_screen, 40)); end if;
  select * into s from students where id = me;
  case p_screen
    when 'To do' then h := student_home(); select count(*) filter (where w ->> 'state' = 'missing'), count(*) filter (where w ->> 'state' <> 'missing' and (w ->> 'due_at')::timestamptz < now() + interval '7 days') into m, n from jsonb_array_elements(h -> 'todo') w;
      out := jsonb_build_object('title', 'Hello, ' || s.first_name, 'intro', 'What is due, and what is coming.', 'private', true, 'tiles', jsonb_build_array(_gc_tile('Missing', m::text, case when m > 0 then 'bad' else 'ok' end), _gc_tile('Due this week', n::text)),
        'sections', jsonb_build_array(_gc_sec('Do next', (select jsonb_agg(_fs_work(w) order by (w ->> 'state' = 'missing') desc, o) from jsonb_array_elements(h -> 'todo') with ordinality z(w, o)), 'Nothing to turn in right now.'))
          || case when exists (select 1 from checkouts k where k.student = me and k.closed_on is null and k.due_on <= _access_today() + 7) and coalesce((_setting('checkout_family_view') #>> '{}')::boolean, false) then jsonb_build_array(_gc_sec('Bring back', (select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', j ->> 'name', 'detail', 'Due ' || _fs_date(k.due_on), 'status', case when k.due_on < _access_today() then 'Past due' end, 'tone', case when k.due_on < _access_today() then 'warn' end, 'open', '{"screen":"Books and devices"}'::jsonb)) order by k.due_on) from checkouts k, lateral _checkout_json(k) j where k.student = me and k.closed_on is null and k.due_on <= _access_today() + 7))) else '[]'::jsonb end
          || jsonb_build_array(_gc_sec('Graded lately', (select jsonb_agg(_fs_work(w) order by w ->> 'graded_at' desc) from (select w from jsonb_array_elements(h -> 'done') w where w ->> 'state' = 'graded' order by w ->> 'graded_at' desc limit 5) z), 'Nothing graded yet.'),
            _gc_sec('Next two weeks', (select jsonb_agg(z.row_ order by z.day, z.at nulls first) from (select * from _fs_calendar_rows(me, _access_today(), _access_today() + 14, false) order by day, at nulls first limit 6) z), 'Nothing on the calendar.')));
    when 'Classes' then h := student_home(); out := jsonb_build_object('intro', 'Your classes and your average in each.', 'private', true, 'sections', jsonb_build_array(_gc_sec('Classes', _fs_classes(h -> 'classes', (h ->> 'passing')::numeric), 'No classes yet.')));
    when 'Class' then h := student_home(); select k into c from jsonb_array_elements(h -> 'classes') k where k ->> 'id' = ref; if c is null then return refuse('student.portal.view', 'That class isn''t one of yours.', left(ref, 60)); end if;
      r := class_page(ref::uuid); out := _fs_class_page(case when (r ->> 'allowed')::boolean then r else '{}'::jsonb end, c) || jsonb_build_object('private', true, 'back', jsonb_build_object('label', 'Classes', 'screen', 'Classes'));
    when 'Work' then if ref is null or ref !~ '^[0-9a-f-]{36}$' then return jsonb_build_object('allowed', false, 'reason', 'Choose a piece of work.'); end if;
      r := my_work_detail(ref::uuid); if not (r ->> 'allowed')::boolean then return r; end if; out := _fs_work_page(r) || jsonb_build_object('private', true, 'back', jsonb_build_object('label', 'To do', 'screen', 'To do'));
    when 'Calendar' then out := _fs_calendar(me, ref, true) || '{"private":true}'::jsonb;
    when 'Books and devices' then out := _fs_items((select jsonb_build_object('items', coalesce(jsonb_agg(jsonb_build_object('what', j ->> 'what', 'code', j ->> 'code', 'name', j ->> 'name', 'qty', k.qty, 'accessories', to_jsonb(k.accessories), 'due_on', k.due_on, 'overdue', (j ->> 'overdue')::boolean)), '[]')) from checkouts k, lateral _checkout_json(k) j where k.student = me and k.closed_on is null), 'you') || jsonb_build_object('intro', 'What you have from school, and when it is due back.');
    when 'Fees and lunch' then out := _fs_money(me, null, 'view');
  end case;
  return _fs_tidy(jsonb_build_object('allowed', true, 'screen', p_screen, 'ref', coalesce(ref, out -> 'pick' ->> 'ref')) || out);
end $$;

-- ================================================================== yes or no, for the phone's own notice
create function family_news(p_since timestamptz) returns jsonb language plpgsql stable security definer set search_path to 'public' as $$
declare g uuid := current_guardian_id(); s uuid := current_student_id(); since timestamptz := greatest(coalesce(p_since, now() - interval '1 day'), now() - interval '14 days'); yes boolean := false;
begin
  if g is not null then
    yes := exists (select 1 from family_threads t join family_messages m on m.thread = t.id and m.sent_from = 'staff' and m.sent_at > greatest(since, coalesce(t.family_read_at, '-infinity')) where t.guardian = g and _family_may_talk(t.student, g))
      or exists (select 1 from progress_notices n where n.status = 'sent' and n.sent_at > since and exists (select 1 from _notice_parents(n.student) p where p.guardian = g))
      or exists (select 1 from comm_deliveries d join comm_messages m on m.id = d.message where d.recipient = g and d.kind = 'guardian' and m.sent_at > since);
  end if;
  if s is not null and not yes then yes := exists (select 1 from _student_work(s, true) w where w.graded_at > since) or exists (select 1 from submissions x where x.student = s and x.returned_at > since); end if;
  return jsonb_build_object('allowed', g is not null or s is not null, 'news', yes);
end $$;

select _register_provider('screen', 'student.events', 'student', 'student_events_screen(jsonb)', 'student_records/School events');
select _register_provider('import_row', 'student.school_events', 'student', 'student_school_event_row(jsonb)', 'school_events');
insert into app_menu_screens (stack, screen, needs) values
  ('student_records', 'School events', array['cap:sis.events.manage']::text[]);
select _register_app_screen('student_records', 'School events', 'Student Records', 'School events', 'calendar.badge.plus', '_app_menu_may(text,text)', 86);
insert into app_stack_imports (stack, kind) values ('student_records', 'school_events') on conflict do nothing;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('school_events', 'School events', 'Events that students and families see on their calendar. Holidays and days off come from the school calendar, not from here.', 'Campus office, for its own campus; Student Services for every campus', '[{"name": "ref", "required": false, "type": "text", "help": "Your own number. With one, loading the file again changes the event instead of adding it twice.", "example": "EV-118"}, {"name": "campus", "required": false, "type": "campus code or name", "help": "Blank means every campus (Student Services only).", "example": "RBE"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Family reading night"}, {"name": "starts_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-10-08"}, {"name": "ends_on", "required": false, "type": "date YYYY-MM-DD", "help": "Only if it runs longer than a day.", "example": ""}, {"name": "time", "required": false, "type": "time HH:MM", "help": "", "example": "18:00"}, {"name": "place", "required": false, "type": "text", "help": "", "example": "Library"}, {"name": "note", "required": false, "type": "text", "help": "Every family at the campus reads this.", "example": "Bring a favorite book."}]'::jsonb, 174)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;
select _hand_functions_to_app();
