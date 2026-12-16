-- Transportation Stack, phase 9: special transportation and incidents.
--
-- What a student's plan requires of the ride is a restricted record (rule 6 of the design): a wheelchair spot, a car
-- seat, safety vest or other restraint the plan names, an aide, door-to-door service, and a note. Transportation enters
-- it from the plan, and only when Student Records shows an open special education or Section 504 case with a plan in
-- force (Educ. Code 48.151(b)(2) as read; Section 29.003 was not read, so the plan decides and the stack records what
-- Student Records shows). The plan itself is never opened here. The record is never in the Riders list, the overview, an
-- event, a notification or a routing job. It opens for Transportation Specialists and above with a written reason, and
-- for the driver and the aide of the rider's run that day, each opening written down; the note always takes a reason.
-- Who may read these records is for counsel to confirm.
--
-- An incident on a bus (a student's behavior, an injury, a medical event, a collision, equipment, other) is reported by
-- the run's driver or aide, or by Transportation. What happened is encrypted with the student records key, and students
-- are named by id. When students are named, Student Records hears transportation.incident.reported with the incident,
-- the kind and the students' ids and campuses, and nothing else. A behavior incident waits at each student's campus for
-- someone who handles discipline there to file it in Student Records, which they do from the incident in one step.
--
-- A collision keeps what Education Code 34.015 asks for the yearly report, as read: the type of bus, whether it had
-- seat belts and which kind, the students and adults involved, and each injury's kind and whether the person wore a belt.
-- No names. The worksheet asks a person to confirm the agency's form and due date, which were not read; nothing is filed.
--
-- The evacuation drill log is the district's own record. Section 34.0021 was not on the official page when phase 1 read
-- the code, so no rule for drills is shown and the district decides how often.

-- ------------------------------------------------------------------ who may do what
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('transportation.special.manage',  'Specialist', null::int, 'Transportation Specialist and above enter what a plan requires of the ride, open it with a reason, name aides and keep the drill log'),
  ('transportation.incident.manage', 'Specialist', null, 'Transportation Specialist and above see every bus incident, complete collision records and close incidents')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'transportation' where action in ('transportation.special.manage', 'transportation.incident.manage') and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'transportation');

-- ------------------------------------------------------------------ tables
alter table tr_reveals add column what text not null default 'Home and stop' check (what in ('Home and stop', 'Plan-required transportation'));

create table tr_rider_needs (
  id uuid primary key default gen_random_uuid(), rider uuid not null references tr_riders(id) on delete cascade,
  plan text not null check (plan in ('Special education', 'Section 504')),
  wheelchair boolean not null default false,
  restraint text check (restraint in ('Car seat', 'Safety vest', 'Other restraint')),
  aide boolean not null default false,
  door_to_door boolean not null default false,
  note_enc bytea,                                                   -- encrypted with the student records key
  plan_date date not null,                                          -- the date of the plan the person read
  starts_on date not null, ends_on date, end_reason text,
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(), ended_by uuid references people(id),
  sample boolean not null default false,
  check (wheelchair or restraint is not null or aide or door_to_door or note_enc is not null)
);
create table tr_run_aides (
  id uuid primary key default gen_random_uuid(), run uuid not null references tr_runs(id) on delete cascade,
  person uuid not null references people(id), starts_on date not null, ends_on date,
  named_by uuid references people(id), named_at timestamptz not null default now(), sample boolean not null default false
);
create sequence if not exists tr_incident_seq start 1;
create table tr_incidents (
  id uuid primary key default gen_random_uuid(),
  number text not null default 'TI-' || nextval('tr_incident_seq'),
  occurred_at timestamptz not null, run uuid references tr_runs(id), vehicle uuid references tr_vehicles(id),
  campus uuid references records(id),                              -- the run's campus
  kind text not null check (kind in ('Student behavior', 'Injury', 'Medical', 'Collision', 'Equipment', 'Other')),
  what_enc bytea not null, location text,
  status text not null default 'Open' check (status in ('Open', 'Referred', 'Closed')),
  reported_by uuid references people(id), reported_at timestamptz not null default now(),
  closed_by uuid references people(id), closed_at timestamptz, close_note text, sample boolean not null default false,
  check (run is not null or vehicle is not null)
);
create table tr_incident_students (
  incident uuid not null references tr_incidents(id) on delete cascade, student uuid not null references students(id),
  primary key (incident, student)
);
create table tr_incident_referrals (
  id uuid primary key default gen_random_uuid(), incident uuid not null references tr_incidents(id) on delete cascade,
  campus uuid not null references records(id), filed_by uuid references people(id), filed_at timestamptz,
  discipline uuid references discipline_incidents(id)
);
create table tr_collisions (
  incident uuid primary key references tr_incidents(id) on delete cascade, vehicle uuid not null references tr_vehicles(id),
  bus_type text not null,                                           -- the vehicle's kind when it happened
  belts text check (belts in ('Lap and shoulder (three-point)', 'Lap only', 'None')),
  students int check (students between 0 and 120), adults int check (adults between 0 and 40),
  completed_by uuid references people(id), completed_at timestamptz
);
create table tr_collision_injuries (
  id uuid primary key default gen_random_uuid(), collision uuid not null references tr_collisions(incident) on delete cascade,
  who text not null check (who in ('Student', 'Adult')), injury text not null check (length(trim(injury)) between 2 and 60),
  belt text not null check (belt in ('Yes', 'No', 'Not known'))
);
create table tr_drills (
  id uuid primary key default gen_random_uuid(), day date not null, run uuid not null references tr_runs(id),
  vehicle uuid references tr_vehicles(id), riders int not null check (riders between 0 and 120), note text,
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(), sample boolean not null default false
);
select _org_table(t) from unnest(array['tr_rider_needs', 'tr_run_aides', 'tr_incidents', 'tr_incident_students', 'tr_incident_referrals',
                                       'tr_collisions', 'tr_collision_injuries', 'tr_drills']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_rider_needs', 'tr_run_aides', 'tr_incidents', 'tr_incident_students', 'tr_incident_referrals',
                                                 'tr_collisions', 'tr_collision_injuries', 'tr_drills']::regclass[]) t;
revoke select on tr_rider_needs, tr_run_aides, tr_incidents, tr_incident_students, tr_incident_referrals, tr_collisions, tr_collision_injuries, tr_drills from authenticated;
create unique index tr_rider_needs_open on tr_rider_needs (rider) where ends_on is null;
create unique index tr_run_aides_open on tr_run_aides (run) where ends_on is null;
create unique index tr_incidents_number on tr_incidents (org_id, number);
create unique index tr_incident_referrals_one on tr_incident_referrals (incident, campus);
create index tr_incidents_at on tr_incidents (occurred_at);
create index tr_drills_day on tr_drills (day);

-- ------------------------------------------------------------------ helpers
-- The runs the signed-in person serves on a day: a run whose route they drive that day, or where they are the aide.
create or replace function _tr_my_runs(p_day date) returns table (run uuid, as_aide boolean)
language sql stable security definer set search_path = public as $$
  select n.id, false from tr_runs n join tr_routes r on r.id = n.route
   where n.active and r.active and _tr_me_driver() is not null and _tr_driver_of(r.id, p_day) = _tr_me_driver()
  union
  select a.run, true from tr_run_aides a join tr_runs n on n.id = a.run
   where n.active and a.person = current_person_id() and a.starts_on <= p_day and (a.ends_on is null or a.ends_on >= p_day)
     and not exists (select 1 from tr_runs n2 join tr_routes r2 on r2.id = n2.route where n2.id = a.run and _tr_me_driver() is not null and _tr_driver_of(r2.id, p_day) = _tr_me_driver())
$$;
create or replace function _tr_serves_run(p_run uuid, p_day date) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from _tr_my_runs(p_day) m where m.run = p_run)
$$;
-- The riders on a run that day.
create or replace function _tr_run_riders(p_run uuid, p_day date) returns setof uuid language sql stable security definer set search_path = public as $$
  select distinct x.rider from tr_assignments x where x.run = p_run and x.starts_on <= p_day and (x.ends_on is null or x.ends_on >= p_day)
$$;
create or replace function _tr_aide_of(p_run uuid, p_day date) returns uuid language sql stable security definer set search_path = public as $$
  select a.person from tr_run_aides a where a.run = p_run and a.starts_on <= p_day and (a.ends_on is null or a.ends_on >= p_day) order by a.starts_on desc limit 1
$$;
-- Student Records' rider share (0152) also takes a list of students, so a screen that needs a few names asks for those
-- few, and the share's log line counts what was handed over. Without the list it answers as before.
create or replace function _share_transport_riders(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', s.campus,
           'pickup_adults', (select coalesce(jsonb_agg(g.full_name), '[]') from student_guardians sg join guardians g on g.id = sg.guardian
                              where sg.student = s.id and sg.active and sg.pickup),
           'address', (select case when sg.address_confidential then null else g.address end from student_guardians sg join guardians g on g.id = sg.guardian
                        where sg.student = s.id and sg.active and sg.is_primary limit 1))), '[]')
    from students s where s.status = 'enrolled' and (p_args ->> 'campus' is null or s.campus = (p_args ->> 'campus')::uuid)
     and (jsonb_typeof(p_args -> 'students') is distinct from 'array' or s.id::text in (select jsonb_array_elements_text(p_args -> 'students')))
$$;
revoke all on function _share_transport_riders(jsonb) from public, anon, authenticated;

-- Names from Student Records' share with Transportation, for the students given, and only those.
create or replace function _tr_student_names(p_students uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare sh jsonb; out_ jsonb := '{}';
begin
  if coalesce(cardinality(p_students), 0) = 0 then return out_; end if;
  sh := student_share('transportation.riders', jsonb_build_object('students', to_jsonb(p_students)));
  if (sh ->> 'allowed')::boolean then
    select coalesce(jsonb_object_agg(x ->> 'student', x ->> 'name'), '{}') into out_ from jsonb_array_elements(sh -> 'rows') x where (x ->> 'student')::uuid = any (p_students);
  end if;
  return out_;
end $$;
create or replace function _tr_decrypt(p_cipher bytea, p_student uuid, p_field text) returns text language plpgsql security definer set search_path = public as $$
begin
  if p_cipher is null then return null; end if;
  insert into sensitive_access_log (person, student, action, field) values (current_person_id(), p_student, 'decrypt', p_field);
  return extensions.pgp_sym_decrypt(p_cipher, _sis_key());
end $$;
create or replace function _tr_need_json(n tr_rider_needs) returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object('id', n.id, 'rider', n.rider, 'plan', n.plan, 'wheelchair', n.wheelchair, 'restraint', n.restraint, 'aide', n.aide,
                            'door_to_door', n.door_to_door, 'has_note', n.note_enc is not null, 'plan_date', n.plan_date, 'starts_on', n.starts_on)
$$;

-- ------------------------------------------------------------------ what a plan requires of the ride
create or replace function tr_record_need(p_rider uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.special.manage', 'transportation'); act text := 'transportation.special.manage';
  r tr_riders; plan_ text := p ->> 'plan'; prog text; pd date; wc boolean := coalesce(_tr_bool(p ->> 'wheelchair'), false);
  rs text := nullif(trim(coalesce(p ->> 'restraint', '')), ''); ai boolean := coalesce(_tr_bool(p ->> 'aide'), false);
  dd boolean := coalesce(_tr_bool(p ->> 'door_to_door'), false); note_ text := nullif(trim(coalesce(p ->> 'note', '')), ''); enc bytea; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from tr_riders where id = p_rider;
  if not found then return refuse(act, 'No such rider.'); end if;
  prog := case plan_ when 'Special education' then 'special_education' when 'Section 504' then 'section_504' end;
  if prog is null then return refuse(act, 'Say which plan this comes from: Special education or Section 504.'); end if;
  if not exists (select 1 from program_cases c where c.student = r.student and c.program = prog and c.status in ('Plan', 'Active')) then
    return refuse(act, format('Student Records shows no %s plan in force for this student. Ask the case manager to bring the plan up to date there first.', lower(plan_))); end if;
  begin pd := (p ->> 'plan_date')::date; exception when others then pd := null; end;
  if pd is null or pd > _tr_today() then return refuse(act, 'Give the date of the plan you read, today or before.'); end if;
  if rs is not null and rs not in ('Car seat', 'Safety vest', 'Other restraint') then return refuse(act, 'A restraint is a car seat, a safety vest or another restraint the plan names.'); end if;
  if not (wc or rs is not null or ai or dd or note_ is not null) then return refuse(act, 'Say what the plan requires of the ride: a wheelchair spot, a restraint, an aide, door-to-door service or a note.'); end if;
  if note_ is not null and length(note_) > 1000 then return refuse(act, 'Keep the note to what the driver and aide need, under 1,000 characters.'); end if;
  begin enc := sis_encrypt(note_);
  exception when others then
    if sqlerrm = 'sis_key_missing' then return refuse(act, 'Encryption key not set. This record can''t be saved until the System Architect sets it.'); end if;
    raise;
  end;
  update tr_rider_needs set ends_on = _tr_today(), end_reason = 'Replaced by a newer plan', ended_by = current_person_id() where rider = r.id and ends_on is null;
  insert into tr_rider_needs (rider, plan, wheelchair, restraint, aide, door_to_door, note_enc, plan_date, starts_on, recorded_by)
    values (r.id, plan_, wc, rs, ai, dd, enc, pd, _tr_today(), current_person_id()) returning id into id_;
  perform write_audit(act, 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

create or replace function tr_end_need(p_rider uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.special.manage', 'transportation'); act text := 'transportation.special.manage'; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse(act, 'Say why the record ends, in a few words someone could read later.'); end if;
  update tr_rider_needs set ends_on = _tr_today(), end_reason = trim(p_reason), ended_by = current_person_id() where rider = p_rider and ends_on is null returning id into id_;
  if id_ is null then return refuse(act, 'This rider has no open record.'); end if;
  perform write_audit(act, 'Allowed', id_::text);
  return a || jsonb_build_object('id', id_);
end $$;

-- Opens the record and its note, with a reason that is written down.
create or replace function tr_need_reveal(p_rider uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare act text := 'transportation.special.manage'; n tr_rider_needs; r tr_riders; d date := _tr_today(); serves boolean;
begin
  select * into r from tr_riders where id = p_rider;
  select * into n from tr_rider_needs where rider = p_rider and ends_on is null;
  serves := r.id is not null and exists (select 1 from tr_assignments x where x.rider = r.id and x.starts_on <= d and (x.ends_on is null or x.ends_on >= d) and _tr_serves_run(x.run, d));
  if not (_tr_can(act) or serves) then return refuse(act, 'Opening what a plan requires of the ride is for Transportation office staff, and for the driver and aide of the rider''s run today.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 then return refuse(act, 'Say why you are opening this record, in a few words someone could read later.'); end if;
  if n.id is null then return refuse(act, 'This rider has no open record.'); end if;
  insert into tr_reveals (rider, person, reason, what) values (r.id, current_person_id(), trim(p_reason), 'Plan-required transportation');
  -- The driver and aide get what to do, not which kind of plan the student has.
  return jsonb_build_object('allowed', true) || case when _tr_can(act) then _tr_need_json(n) else _tr_need_json(n) - 'plan' - 'plan_date' end
         || jsonb_build_object('note', _tr_decrypt(n.note_enc, r.student, 'tr_rider_needs.note'));
end $$;

-- Who rides a run today, by name: for the driver and aide of the run, and Transportation office staff, to say who was
-- involved in an incident. Names only: nothing a plan requires.
create or replace function tr_run_riders(p_run uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare d date := _tr_today(); names jsonb; studs uuid[];
begin
  if not (_tr_serves_run(p_run, d) or _tr_can('transportation.incident.manage')) then
    return refuse('transportation.incident.manage', 'Who rides a run opens for the driver and the aide of the run today, and the Transportation office.'); end if;
  select array_agg(distinct r.student) into studs from tr_riders r where r.id in (select _tr_run_riders(p_run, d));
  names := _tr_student_names(coalesce(studs, '{}'));
  return jsonb_build_object('allowed', true, 'run', p_run,
    'riders', (select coalesce(jsonb_agg(jsonb_build_object('student', x, 'name', coalesce(names ->> x::text, 'Name not shared')) order by names ->> x::text), '[]') from unnest(coalesce(studs, '{}')) x));
end $$;

-- The driver or aide of a run, today: what its riders need, each opening written down. The note stays closed here.
create or replace function tr_my_run_needs(p_run uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare d date := _tr_today(); out_ jsonb; ids uuid[]; names jsonb;
begin
  if not _tr_serves_run(p_run, d) then return refuse('transportation.special.manage', 'This opens for the driver and the aide of the run today.'); end if;
  select array_agg(n.rider) into ids from tr_rider_needs n where n.ends_on is null and n.rider in (select _tr_run_riders(p_run, d));
  insert into tr_reveals (rider, person, reason, what) select x, current_person_id(), 'Serving on today''s run', 'Plan-required transportation' from unnest(coalesce(ids, '{}')) x;
  names := _tr_student_names((select array_agg(r.student) from tr_riders r where r.id = any (coalesce(ids, '{}'))));
  select coalesce(jsonb_agg(_tr_need_json(n) - 'plan' || jsonb_build_object('name', names ->> r.student::text) order by names ->> r.student::text), '[]') into out_
    from tr_rider_needs n join tr_riders r on r.id = n.rider where n.id is not null and n.ends_on is null and n.rider = any (coalesce(ids, '{}'));
  return jsonb_build_object('allowed', true, 'run', p_run, 'riders', out_);
end $$;

-- Names the aide of a run from a day. A null person ends the run's aide.
create or replace function tr_set_run_aide(p_run uuid, p_person uuid, p_from date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.special.manage', 'transportation'); act text := 'transportation.special.manage'; d date := coalesce(p_from, _tr_today()); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from tr_runs where id = p_run and active) then return refuse(act, 'No such run.'); end if;
  if p_person is not null and not exists (select 1 from people p join role_assignments ra on ra.person_id = p.id
                                           where p.id = p_person and p.active and ra.department_id = 'transportation' and assignment_active(ra)) then
    return refuse(act, 'An aide is someone who works in the Transportation department. Human Resource adds a person to the department first.'); end if;
  if d < _tr_today() then return refuse(act, 'An aide is named from today or a later day.'); end if;
  -- Whoever was named for the day or later gives way, so a run has one aide on any day.
  update tr_run_aides set ends_on = d - 1 where run = p_run and (ends_on is null or ends_on >= d);
  delete from tr_run_aides where run = p_run and ends_on < starts_on;
  if p_person is not null then
    insert into tr_run_aides (run, person, starts_on, named_by) values (p_run, p_person, d, current_person_id()) returning id into id_;
  end if;
  perform write_audit(act, 'Allowed', p_run::text);
  return a || jsonb_build_object('id', id_);
end $$;

-- The Special transportation screen: who has an open record, and what each run lacks, in counts. Nothing a plan requires
-- is in it: that opens one rider at a time, with a reason.
create or replace function tr_special() returns jsonb language plpgsql security definer set search_path = public as $$
declare d date := _tr_today(); names jsonb;
begin
  if not _tr_can('transportation.special.manage') then return refuse('transportation.special.manage', 'Special transportation is for Transportation office staff.'); end if;
  names := _tr_student_names((select array_agg(r.student) from tr_riders r join tr_rider_needs n on n.rider = r.id and n.ends_on is null));
  return jsonb_build_object('allowed', true, 'day', d,
    'restraints', jsonb_build_array('Car seat', 'Safety vest', 'Other restraint'), 'plans', jsonb_build_array('Special education', 'Section 504'),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title) order by p.full_name), '[]')
                 from people p where p.active and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'transportation' and assignment_active(ra))),
    'all_runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'aide', _tr_person(_tr_aide_of(n.id, d))) order by n.name), '[]') from tr_runs n where n.active),
    'riders', (select coalesce(jsonb_agg(jsonb_build_object('rider', r.id, 'name', names ->> r.student::text, 'campus_name', _tr_campus_name(r.campus), 'sample', n.sample,
                 'since', n.starts_on, 'runs', (select coalesce(jsonb_agg(distinct x.name), '[]') from tr_runs x where x.id in (select a.run from tr_assignments a where a.rider = r.id and a.starts_on <= d and (a.ends_on is null or a.ends_on >= d))))
                 order by names ->> r.student::text), '[]')
                 from tr_rider_needs n join tr_riders r on r.id = n.rider where n.ends_on is null),
    'runs', (select coalesce(jsonb_agg(q.j order by q.name), '[]') from (
        select n.name, jsonb_build_object('id', n.id, 'name', n.name, 'route', rt.name, 'bus', v.number, 'aide', _tr_person(_tr_aide_of(n.id, d)), 'aide_id', _tr_aide_of(n.id, d),
          'checks', (select coalesce(jsonb_agg(ck), '[]') from unnest(array[
            case when c.wc = 0 then null
                 when v.id is null then jsonb_build_object('label', 'Wheelchair spots', 'tone', 'bad', 'detail', format('%s rider%s on this run need%s a wheelchair spot, and the route has no bus.', c.wc, case when c.wc = 1 then '' else 's' end, case when c.wc = 1 then 's' else '' end))
                 when v.wheelchair_positions < c.wc then jsonb_build_object('label', 'Wheelchair spots', 'tone', 'bad', 'detail', format('%s rider%s on this run need%s a wheelchair spot, and bus %s has %s.', c.wc, case when c.wc = 1 then '' else 's' end, case when c.wc = 1 then 's' else '' end, v.number, case when v.wheelchair_positions = 0 then 'none' else v.wheelchair_positions::text end))
                 else jsonb_build_object('label', 'Wheelchair spots', 'tone', 'ok', 'detail', format('Bus %s has %s for the %s rider%s who need%s one.', v.number, v.wheelchair_positions, c.wc, case when c.wc = 1 then '' else 's' end, case when c.wc = 1 then 's' else '' end)) end,
            case when c.ai = 0 then null
                 when _tr_aide_of(n.id, d) is null then jsonb_build_object('label', 'Aide', 'tone', 'warn', 'detail', format('No aide is named on this run, and %s rider%s on it need%s one.', c.ai, case when c.ai = 1 then '' else 's' end, case when c.ai = 1 then 's' else '' end))
                 else jsonb_build_object('label', 'Aide', 'tone', 'ok', 'detail', format('%s is the aide.', _tr_person(_tr_aide_of(n.id, d)))) end,
            case when c.rs = 0 then null else jsonb_build_object('label', 'Restraints', 'tone', 'warn', 'detail', format('%s rider%s on this run need%s a car seat, vest or other restraint. Check the bus carries it.', c.rs, case when c.rs = 1 then '' else 's' end, case when c.rs = 1 then 's' else '' end)) end,
            case when c.dd = 0 then null else jsonb_build_object('label', 'Door-to-door', 'tone', 'ok', 'detail', format('%s rider%s on this run %s picked up and dropped off at home.', c.dd, case when c.dd = 1 then '' else 's' end, case when c.dd = 1 then 'is' else 'are' end)) end
          ]) ck where ck is not null)) j
          from tr_runs n join tr_routes rt on rt.id = n.route left join tr_vehicles v on v.id = rt.vehicle
          cross join lateral (select count(*) filter (where e.wheelchair) wc, count(*) filter (where e.aide) ai, count(*) filter (where e.restraint is not null) rs,
                                     count(*) filter (where e.door_to_door) dd, count(*) total
                                from tr_rider_needs e where e.ends_on is null and e.rider in (select _tr_run_riders(n.id, d))) c
         where n.active and c.total > 0) q));
end $$;

-- ------------------------------------------------------------------ My bus, for the driver and now the aide
-- Each run the person serves today, with how many of its riders have needs from a plan. Which riders, and what, opens
-- with tr_my_run_needs. An aide who drives no bus sees their runs and no inspection.
create or replace function tr_my_bus() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := _tr_me_driver(); d date := _tr_today();
begin
  if me is null and not exists (select 1 from _tr_my_runs(d)) then
    return jsonb_build_object('allowed', false, 'reason', 'My bus is for a driver or aide named in Transportation.'); end if;
  return jsonb_build_object('allowed', true, 'day', d, 'school_day', is_school_day(d, null), 'driver', me is not null,
    'check', case when me is not null then _tr_driver_check(me, d) end,
    'buses', (select coalesce(jsonb_agg(jsonb_build_object('route', b.route, 'route_name', b.route_name, 'covering', b.covering, 'vehicle', b.vehicle, 'number', b.number, 'status', b.status,
                 'odometer', _tr_last_odometer(b.vehicle),
                 'done', (select coalesce(jsonb_object_agg(i.kind, i.result), '{}') from (select distinct on (kind) kind, result from tr_inspections
                            where vehicle = b.vehicle and day = d order by kind, submitted_at desc) i)) order by b.number), '[]') from _tr_my_buses(d) b),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'direction', n.direction, 'as_aide', m.as_aide,
                 'riders', (select count(*) from _tr_run_riders(n.id, d)),
                 'needs', (select count(*) from tr_rider_needs e where e.ends_on is null and e.rider in (select _tr_run_riders(n.id, d))))
               order by n.direction desc, n.name), '[]') from _tr_my_runs(d) m join tr_runs n on n.id = m.run),
    'checklist', jsonb_build_object(
      'Pre-trip', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'label', i.label, 'critical', i.critical) order by i.sort, i.label), '[]') from tr_inspection_items i where i.kind = 'Pre-trip' and i.active),
      'Post-trip', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'label', i.label, 'critical', i.critical) order by i.sort, i.label), '[]') from tr_inspection_items i where i.kind = 'Post-trip' and i.active)));
end $$;

-- ------------------------------------------------------------------ incidents
create or replace function _tr_incident_reader(i tr_incidents) returns text language sql stable security definer set search_path = public as $$
  select case when _tr_can('transportation.incident.manage') then 'office'
              when exists (select 1 from tr_incident_referrals f where f.incident = i.id and _sis_campus_ok(f.campus, 'sis.discipline.manage')) then 'campus'
              when i.reported_by = current_person_id() then 'reporter' end
$$;

-- Reported by the run's driver or aide, or by Transportation. p: run or vehicle, kind, what, at, where, students (ids).
create or replace function tr_report_incident(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare act text := 'transportation.incident.report'; office boolean := _tr_can('transportation.incident.manage'); me uuid := current_person_id();
  run_ tr_runs; veh uuid; at_ timestamptz; d date; kind_ text := p ->> 'kind'; what_ text := trim(coalesce(p ->> 'what', '')); enc bytea;
  studs uuid[]; id_ uuid; num_ text; v tr_vehicles; ev bigint;
begin
  begin at_ := (p ->> 'at')::timestamptz; exception when others then at_ := null; end;
  if at_ is null or at_ > now() + interval '5 minutes' then return refuse(act, 'Say when it happened. It happened already.'); end if;
  if at_ < now() - interval '1 year' then return refuse(act, 'An incident is reported within a year of when it happened.'); end if;
  d := (at_ at time zone _tr_tz())::date;
  if p ->> 'run' is not null then
    select * into run_ from tr_runs where id::text = p ->> 'run';
    if run_.id is null then return refuse(act, 'No such run.'); end if;
    veh := (select vehicle from tr_routes where id = run_.route);
  end if;
  if p ->> 'vehicle' is not null then
    if not exists (select 1 from tr_vehicles where id::text = p ->> 'vehicle') then return refuse(act, 'No such vehicle.'); end if;
    if veh is not null and veh::text <> p ->> 'vehicle' then return refuse(act, 'That bus is not the run''s bus.'); end if;
    veh := (p ->> 'vehicle')::uuid;
  end if;
  if run_.id is null and veh is null then return refuse(act, 'Say which run or bus it happened on.'); end if;
  if not office and not (case when run_.id is not null then _tr_serves_run(run_.id, d)
                              else exists (select 1 from _tr_my_buses(d) b where b.vehicle = veh) end) then
    return refuse(act, 'A bus incident is reported by the run''s driver or aide, or by Transportation office staff.'); end if;
  if kind_ is null or kind_ not in ('Student behavior', 'Injury', 'Medical', 'Collision', 'Equipment', 'Other') then
    return refuse(act, 'An incident is a student behavior, an injury, a medical event, a collision, equipment or other.'); end if;
  if length(what_) < 10 then return refuse(act, 'Say what happened, in a sentence someone could read later.'); end if;
  if length(what_) > 4000 then return refuse(act, 'Keep what happened under 4,000 characters.'); end if;
  if kind_ = 'Collision' and veh is null then return refuse(act, 'A collision is on a bus. This run has no bus.'); end if;
  if p ? 'students' and jsonb_typeof(p -> 'students') <> 'array' then return refuse(act, 'Students are a list.'); end if;
  select array_agg(distinct x::uuid) into studs from jsonb_array_elements_text(coalesce(p -> 'students', '[]')) x where x ~ '^[0-9a-f-]{36}$';
  if jsonb_array_length(coalesce(p -> 'students', '[]')) <> coalesce(array_length(studs, 1), 0) then return refuse(act, 'Name each student once.'); end if;
  if studs is not null then
    if not office and (run_.id is null or exists (select 1 from unnest(studs) s where not exists (
          select 1 from tr_riders r where r.student = s and r.id in (select _tr_run_riders(run_.id, d))))) then
      return refuse(act, 'Name only riders on this run. Transportation office staff name any rider.'); end if;
    if office and exists (select 1 from unnest(studs) s where not exists (select 1 from tr_riders r where r.student = s)) then
      return refuse(act, 'Name only students who ride with Transportation.'); end if;
  end if;
  begin enc := sis_encrypt(what_);
  exception when others then
    if sqlerrm = 'sis_key_missing' then return refuse(act, 'Encryption key not set. An incident can''t be saved until the System Architect sets it.'); end if;
    raise;
  end;
  insert into tr_incidents (occurred_at, run, vehicle, campus, kind, what_enc, location, status, reported_by)
    values (at_, run_.id, veh, run_.campus, kind_, enc, nullif(trim(coalesce(p ->> 'where', '')), ''),
            case when kind_ = 'Student behavior' and studs is not null then 'Referred' else 'Open' end, me)
    returning id, number into id_, num_;
  insert into tr_incident_students (incident, student) select id_, s from unnest(coalesce(studs, '{}')) s;
  if kind_ = 'Student behavior' and studs is not null then
    insert into tr_incident_referrals (incident, campus) select distinct id_, st.campus from students st where st.id = any (studs) and st.campus is not null;
  end if;
  if kind_ = 'Collision' then
    select * into v from tr_vehicles where id = veh;
    insert into tr_collisions (incident, vehicle, bus_type, belts) values (id_, veh, v.kind, case when v.three_point_belts then 'Lap and shoulder (three-point)' end);
  end if;
  if studs is not null then
    ev := _publish('transportation.incident.reported', jsonb_build_object('incident', id_, 'kind', kind_, 'at', at_,
            'students', (select jsonb_agg(jsonb_build_object('student', st.id, 'campus', st.campus)) from students st where st.id = any (studs))), null);
  end if;
  perform write_audit(act, 'Allowed', id_::text);
  return jsonb_build_object('allowed', true, 'id', id_, 'number', num_);
end $$;

create or replace function _tr_collision_json(p_incident uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('bus_type', c.bus_type, 'belts', c.belts, 'students', c.students, 'adults', c.adults, 'complete', c.completed_at is not null,
    'injuries', (select coalesce(jsonb_agg(jsonb_build_object('who', j.who, 'injury', j.injury, 'belt', j.belt) order by j.who desc, j.injury), '[]') from tr_collision_injuries j where j.collision = c.incident))
    from tr_collisions c where c.incident = p_incident
$$;

-- The incidents a person may see: every one for Transportation office staff; for others, those they reported and those
-- waiting at a campus where they handle discipline. Never what happened or who.
create or replace function tr_incidents() returns jsonb language plpgsql security definer set search_path = public as $$
declare office boolean := _tr_can('transportation.incident.manage'); d date := _tr_today(); mine uuid[] := array(select run from _tr_my_runs(_tr_today()));
begin
  return jsonb_build_object('allowed', true, 'office', office,
    'kinds', jsonb_build_array('Student behavior', 'Injury', 'Medical', 'Collision', 'Equipment', 'Other'),
    'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'name', n.name, 'bus', v.number) order by n.name), '[]')
               from tr_runs n join tr_routes rt on rt.id = n.route left join tr_vehicles v on v.id = rt.vehicle
              where n.active and (office or n.id = any (mine))),
    'buses', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'number', v.number) order by v.number), '[]') from tr_vehicles v
               where v.status <> 'Retired' and (office or exists (select 1 from _tr_my_buses(d) b where b.vehicle = v.id))),
    'incidents', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'number', i.number, 'at', i.occurred_at, 'kind', i.kind, 'status', i.status, 'sample', i.sample,
                    'run', (select name from tr_runs where id = i.run), 'bus', (select number from tr_vehicles where id = i.vehicle),
                    'students', (select count(*) from tr_incident_students s where s.incident = i.id),
                    'to_file', (select count(*) from tr_incident_referrals f where f.incident = i.id and f.filed_at is null
                                   and (office or _sis_campus_ok(f.campus, 'sis.discipline.manage'))),
                    'collision', (select case when c.completed_at is null then 'To complete' else 'Complete' end from tr_collisions c where c.incident = i.id))
                  order by i.occurred_at desc), '[]')
                  from tr_incidents i where i.occurred_at > now() - interval '1 year' and _tr_incident_reader(i) is not null));
end $$;

-- One incident, opened: what happened and who. Opening it is logged against each student.
create or replace function tr_incident(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare i tr_incidents; who text; what_ text; first_ uuid; names jsonb;
begin
  select * into i from tr_incidents where id = p_id;
  who := case when i.id is not null then _tr_incident_reader(i) end;
  if who is null then return refuse('transportation.incident.manage', 'This incident opens for Transportation office staff, the person who reported it, and the campus it was sent to.'); end if;
  for first_ in select student from tr_incident_students where incident = i.id loop
    insert into sensitive_access_log (person, student, action, field) values (current_person_id(), first_, 'decrypt', 'tr_incidents.what');
  end loop;
  what_ := extensions.pgp_sym_decrypt(i.what_enc, _sis_key());
  if who = 'office' then names := _tr_student_names((select array_agg(student) from tr_incident_students where incident = i.id)); end if;
  return jsonb_build_object('allowed', true, 'id', i.id, 'number', i.number, 'at', i.occurred_at, 'kind', i.kind, 'status', i.status, 'what', what_, 'where', i.location,
    'run', (select name from tr_runs where id = i.run), 'bus', (select number from tr_vehicles where id = i.vehicle), 'campus_name', _tr_campus_name(i.campus),
    'reported_by', _tr_person(i.reported_by), 'closed_note', i.close_note,
    'students', (select coalesce(jsonb_agg(jsonb_build_object('student', s.student,
                   'name', case when who = 'office' then names ->> s.student::text
                                when who = 'reporter' or _sis_campus_ok(st.campus, 'sis.discipline.manage') then st.first_name || ' ' || st.last_name
                                else 'A student at another campus' end) order by st.last_name, st.first_name), '[]')
                   from tr_incident_students s join students st on st.id = s.student where s.incident = i.id),
    'referrals', (select coalesce(jsonb_agg(jsonb_build_object('campus', f.campus, 'campus_name', _tr_campus_name(f.campus), 'filed', f.filed_at is not null,
                    'filed_by', _tr_person(f.filed_by), 'mine', _sis_campus_ok(f.campus, 'sis.discipline.manage'))), '[]') from tr_incident_referrals f where f.incident = i.id),
    'behaviors', case when exists (select 1 from tr_incident_referrals f where f.incident = i.id and f.filed_at is null and _sis_campus_ok(f.campus, 'sis.discipline.manage'))
                      then (select coalesce(jsonb_agg(jsonb_build_object('code', c.code, 'label', c.label) order by c.label), '[]') from discipline_codes c where c.kind = 'behavior') end,
    'collision', _tr_collision_json(i.id),
    'can', jsonb_build_object('close', who = 'office' and i.status <> 'Closed', 'collision', who = 'office' and exists (select 1 from tr_collisions c where c.incident = i.id)));
end $$;

-- Files a behavior incident in Student Records, at the campus of the person filing, with the behavior they pick.
create or replace function tr_file_referral(p_incident uuid, p_behavior text) returns jsonb language plpgsql security definer set search_path = public as $$
declare act text := 'sis.discipline.report'; i tr_incidents; f tr_incident_referrals; studs jsonb; r jsonb; bus_ text;
begin
  select * into i from tr_incidents where id = p_incident;
  -- Locked, so two clicks at once file it once: the second waits, then finds it filed.
  select * into f from tr_incident_referrals x where x.incident = i.id and x.filed_at is null and _sis_campus_ok(x.campus, 'sis.discipline.manage') limit 1 for update;
  if f.id is null then return refuse(act, 'Nothing from this bus incident waits to be filed at a campus where you handle discipline.'); end if;
  if not exists (select 1 from discipline_codes where kind = 'behavior' and code = p_behavior) then return refuse(act, 'Pick a behavior from the district''s list.'); end if;
  select jsonb_agg(jsonb_build_object('student', s.student)) into studs from tr_incident_students s join students st on st.id = s.student where s.incident = i.id and st.campus = f.campus;
  if studs is null then return refuse(act, 'No student named in this incident is enrolled at that campus now.'); end if;
  select number into bus_ from tr_vehicles where id = i.vehicle;
  r := report_incident(f.campus, i.occurred_at, p_behavior, _tr_decrypt(i.what_enc, (studs #>> '{0,student}')::uuid, 'tr_incidents.what'), studs,
                       concat_ws(', ', 'Bus ' || bus_, i.location));
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  update tr_incident_referrals set filed_by = current_person_id(), filed_at = now(), discipline = (r ->> 'id')::uuid where id = f.id and filed_at is null;
  if not found then raise exception 'tr_referral_already_filed'; end if;  -- undoes the Student Records incident just made
  return jsonb_build_object('allowed', true, 'discipline', r ->> 'id');
end $$;

create or replace function tr_record_collision(p_incident uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.incident.manage', 'transportation'); act text := 'transportation.incident.manage';
  c tr_collisions; b text := p ->> 'belts'; ns int := _tr_int(p ->> 'students'); na int := _tr_int(p ->> 'adults'); inj jsonb := coalesce(p -> 'injuries', '[]');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from tr_collisions where incident = p_incident;
  if c.incident is null then return refuse(act, 'This incident is not a collision.'); end if;
  if b is null or b not in ('Lap and shoulder (three-point)', 'Lap only', 'None') then return refuse(act, 'Say whether the bus had seat belts and which kind: lap and shoulder (three-point), lap only, or none.'); end if;
  if ns is null or ns not between 0 and 120 or na is null or na not between 0 and 40 then return refuse(act, 'Count the students (0 to 120) and the adults (0 to 40) involved.'); end if;
  if jsonb_typeof(inj) <> 'array' then return refuse(act, 'Injuries are a list.'); end if;
  if exists (select 1 from jsonb_array_elements(inj) x where coalesce(x ->> 'who', '') not in ('Student', 'Adult')
               or length(trim(coalesce(x ->> 'injury', ''))) not between 2 and 60 or coalesce(x ->> 'belt', '') not in ('Yes', 'No', 'Not known')) then
    return refuse(act, 'For each injury, say whether it was a student or an adult, the kind of injury in a few words, and whether a belt was worn: yes, no or not known. No names.'); end if;
  if (select count(*) from jsonb_array_elements(inj) x where x ->> 'who' = 'Student') > ns or (select count(*) from jsonb_array_elements(inj) x where x ->> 'who' = 'Adult') > na then
    return refuse(act, 'More people are injured than were involved. Check the counts.'); end if;
  update tr_collisions set belts = b, students = ns, adults = na, completed_by = current_person_id(), completed_at = now() where incident = c.incident;
  delete from tr_collision_injuries where collision = c.incident;
  insert into tr_collision_injuries (collision, who, injury, belt) select c.incident, x ->> 'who', trim(x ->> 'injury'), x ->> 'belt' from jsonb_array_elements(inj) x;
  perform write_audit(act, 'Allowed', c.incident::text);
  return a;
end $$;

-- What Education Code 34.015 asks, for each collision between two days. A worksheet: the agency's form and due date were not read.
create or replace function tr_collision_report(p_from date, p_to date) returns jsonb language plpgsql security definer set search_path = public as $$
declare act text := 'transportation.incident.manage';
begin
  if not _tr_can(act) then return refuse(act, 'The collision worksheet is for Transportation office staff.'); end if;
  if p_from is null or p_to is null or p_to < p_from then return refuse(act, 'Pick the first and last day.'); end if;
  return jsonb_build_object('allowed', true, 'from', p_from, 'to', p_to, 'state', 'Pause and confirm',
    'asks', (select asks from tr_requirements where code = 'report.collisions'),
    'note', 'Education Code 34.015 asks for these facts each year. The agency''s form and when it is due were not read: confirm both before you file. The stack files nothing.',
    'collisions', (select coalesce(jsonb_agg(jsonb_build_object('number', i.number, 'day', (i.occurred_at at time zone _tr_tz())::date, 'bus', v.number) || _tr_collision_json(i.id)
                     order by i.occurred_at), '[]')
                     from tr_incidents i join tr_collisions c on c.incident = i.id join tr_vehicles v on v.id = c.vehicle
                    where (i.occurred_at at time zone _tr_tz())::date between p_from and p_to));
end $$;

create or replace function tr_close_incident(p_id uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.incident.manage', 'transportation'); act text := 'transportation.incident.manage'; i tr_incidents;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from tr_incidents where id = p_id;
  if i.id is null then return refuse(act, 'No such incident.'); end if;
  if i.status = 'Closed' then return refuse(act, 'This incident is already closed.'); end if;
  if length(trim(coalesce(p_note, ''))) < 10 then return refuse(act, 'Say why it is closed, in a few words someone could read later.'); end if;
  update tr_incidents set status = 'Closed', closed_by = current_person_id(), closed_at = now(), close_note = trim(p_note) where id = p_id;
  perform write_audit(act, 'Allowed', p_id::text);
  return a;
end $$;

-- ------------------------------------------------------------------ evacuation drills: the district's own record
create or replace function tr_record_drill(p_day date, p_run uuid, p_riders int, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare act text := 'transportation.special.manage'; n tr_runs; id_ uuid;
begin
  select * into n from tr_runs where id = p_run;
  if n.id is null then return refuse(act, 'No such run.'); end if;
  if p_day is null or p_day > _tr_today() then return refuse(act, 'A drill is recorded once it has happened.'); end if;
  if p_day < _tr_today() - 365 then return refuse(act, 'A drill is recorded within a year.'); end if;
  if not (_tr_can(act) or _tr_serves_run(p_run, p_day)) then return refuse(act, 'A drill is recorded by the run''s driver or aide that day, or by Transportation office staff.'); end if;
  if p_riders is null or p_riders not between 0 and 120 then return refuse(act, 'Count the riders who took part, 0 to 120.'); end if;
  insert into tr_drills (day, run, vehicle, riders, note, recorded_by)
    values (p_day, p_run, (select vehicle from tr_routes where id = n.route), p_riders, nullif(trim(coalesce(p_note, '')), ''), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

create or replace function tr_drills() returns jsonb language plpgsql security definer set search_path = public as $$
declare office boolean := _tr_can('transportation.special.manage');
begin
  return jsonb_build_object('allowed', true, 'office', office,
    'rule', 'The rule for bus evacuation drills (Education Code 34.0021) was not read: it was not on the official page. This is the district''s own record, and the district decides how often.',
    'drills', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'day', x.day, 'run', n.name, 'bus', v.number, 'riders', x.riders, 'note', x.note, 'by', _tr_person(x.recorded_by), 'sample', x.sample)
                 order by x.day desc, n.name), '[]')
                 from tr_drills x join tr_runs n on n.id = x.run left join tr_vehicles v on v.id = x.vehicle
                where x.day > _tr_today() - 365 and (office or x.recorded_by = current_person_id())),
    'runs_without', case when office then (select coalesce(jsonb_agg(n.name order by n.name), '[]') from tr_runs n
                      where n.active and not exists (select 1 from tr_drills x where x.run = n.id and x.day > _tr_today() - 365)) end);
end $$;

-- ------------------------------------------------------------------ the campus's list
create or replace function transportation_incident_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select 'tr-incident:' || i.id || ':' || f.campus, 'File the bus incident ' || i.number || ' in Student Records',
         format('%s, %s', _tr_campus_name(f.campus), to_char(i.occurred_at at time zone _tr_tz(), 'Mon FMDD, FMHH12:MI AM')),
         (i.occurred_at at time zone _tr_tz())::date, '#/transportation/incidents'
    from tr_incident_referrals f join tr_incidents i on i.id = f.incident
   where f.filed_at is null and _sis_campus_ok(f.campus, 'sis.discipline.manage')
$$;
revoke all on function transportation_incident_todo(jsonb) from public, anon, authenticated;
select _register_provider('todo', 'transportation.incidents', 'transportation', 'transportation_incident_todo(jsonb)', 'Bus incidents to file at a campus');

-- The two locked fields here go on the list the key change re-encrypts (0212, last set in 0229).
create or replace function _sis_encrypted_columns() returns table (tbl text, col text) language sql immutable set search_path = public as $$
  values ('discipline_incidents', 'narrative_enc'), ('discipline_students', 'statement_enc'), ('discipline_actions', 'notes_enc'),
         ('restraint_log', 'description_enc'), ('program_cases', 'referral_reason_enc'), ('program_events', 'notes_enc'),
         ('program_plans', 'present_levels_enc'), ('program_plans', 'meeting_notes_enc'),
         ('plan_goals', 'area_enc'), ('plan_goals', 'goal_enc'), ('plan_goals', 'measure_enc'), ('plan_goals', 'baseline_enc'),
         ('plan_goal_progress', 'note_enc'), ('plan_services', 'service_enc'), ('plan_accommodations', 'text_enc'),
         ('ai_personal_keys', 'key_cipher'), ('sig_seal_identities', 'key_cipher'), ('ai_district_keys', 'key_cipher'),
         ('tr_rider_needs', 'note_enc'), ('tr_incidents', 'what_enc')
$$;
revoke all on function _sis_encrypted_columns() from public, anon, authenticated;

revoke all on function _tr_my_runs(date), _tr_serves_run(uuid, date), _tr_run_riders(uuid, date), _tr_aide_of(uuid, date), _tr_student_names(uuid[]),
  _tr_decrypt(bytea, uuid, text), _tr_need_json(tr_rider_needs), _tr_incident_reader(tr_incidents), _tr_collision_json(uuid) from public, anon, authenticated;

select _hand_functions_to_app();
