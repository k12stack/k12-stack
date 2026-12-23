-- 0405 Is this student already here? (docs/work-orders/2026-12-23-student-record.md) Student Records, module `student`.
--
-- A registration is compared with every student in the district before anyone approves it. The person deciding says it is someone
-- new, or picks the student it really is, and that student is enrolled again with their history. Pairs already in the records are
-- listed until someone says they are two different people. Records are never merged here: that needs a person and a plan.

create table students_differ (                      -- two students someone has looked at and says are not the same person
  id     uuid primary key default gen_random_uuid(),
  a      uuid not null references students(id), b uuid not null references students(id), check (a < b),
  set_by uuid references people(id), set_at timestamptz not null default now()
);
select _org_table('students_differ'); select _legal_hold_guard_on('students_differ'::regclass);
create unique index students_differ_one on students_differ (org_id, a, b);
revoke all on students_differ from authenticated, anon;

-- A name with its accents, spaces and marks taken off, so José and JOSE, O'Neil and ONeil, De La Cruz and Delacruz are one spelling
create or replace function _plain_name(p text) returns text language sql immutable set search_path = public as $$
  select regexp_replace(translate(lower(coalesce(p, '')), 'áàâäãåéèêëíìîïóòôöõúùûüñçý', 'aaaaaaeeeeiiiiooooouuuuncy'), '[^a-z0-9]', '', 'g')
$$;
create index students_birth on students (org_id, birth_date);
create index students_plain on students (org_id, _plain_name(last_name), _plain_name(first_name));

-- How alike: 'Same name and birth date', or why it is worth a look. Null when it isn't.
create or replace function _same_person(p_first text, p_last text, p_born date, q_first text, q_last text, q_born date) returns text language sql immutable set search_path = public as $$
  select case
    when p_born = q_born and _plain_name(p_last) = _plain_name(q_last) and _plain_name(p_first) = _plain_name(q_first) then 'Same name and birth date'
    when p_born = q_born and _plain_name(p_last) = _plain_name(q_last) and left(_plain_name(p_first), 3) = left(_plain_name(q_first), 3) then 'Same birth date and last name, and the first names start alike'
    when p_born = q_born and _plain_name(p_last) = _plain_name(q_first) and _plain_name(p_first) = _plain_name(q_last) then 'Same birth date, first and last name swapped'
    when p_born = q_born and _plain_name(p_first) = _plain_name(q_first) and (position(_plain_name(p_last) in _plain_name(q_last)) > 0 or position(_plain_name(q_last) in _plain_name(p_last)) > 0) then 'Same birth date and first name, and one last name is inside the other'
    when _plain_name(p_last) = _plain_name(q_last) and _plain_name(p_first) = _plain_name(q_first) and p_born <> q_born
         and (abs(p_born - q_born) <= 1 or (to_char(p_born, 'MMDD') = to_char(q_born, 'MMDD') and abs(extract(year from p_born) - extract(year from q_born)) = 1)
              or (extract(year from p_born) = extract(year from q_born) and extract(month from p_born) = extract(day from q_born) and extract(day from p_born) = extract(month from q_born)))
      then 'Same name, and the birth dates differ by a slip of the pen' end
$$;

-- Everyone in the district a name and birth date could be. Someone at a campus that isn't yours shows as there, without the record.
create or replace function _who_else(p_first text, p_last text, p_born date, p_not uuid default null) returns table (id uuid, why text) language sql stable security definer set search_path = public as $$
  select s.id, _same_person(p_first, p_last, p_born, s.first_name, s.last_name, s.birth_date) from students s
   where (s.birth_date = p_born or (_plain_name(s.last_name) = _plain_name(p_last) and _plain_name(s.first_name) = _plain_name(p_first)))
     and s.id is distinct from p_not and _same_person(p_first, p_last, p_born, s.first_name, s.last_name, s.birth_date) is not null
$$;

create or replace function registration_matches(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r registrations; scope uuid[] := _office_scope(current_person_id());
begin
  select * into r from registrations where id = p_id;
  if r.id is null or not _sis_campus_ok(r.campus, 'sis.enroll.manage') then return jsonb_build_object('allowed', false, 'reason', 'That registration isn''t at your campuses.'); end if;
  if r.kind <> 'new' then return jsonb_build_object('allowed', true, 'matches', '[]'::jsonb); end if;
  return jsonb_build_object('allowed', true, 'matches', (select coalesce(jsonb_agg(_one_of(s, scope) || jsonb_build_object('left_on', case when s.campus = any (scope) then s.withdrawn_on end, 'why', w.why, 'can_use', s.status <> 'enrolled') order by w.why = 'Same name and birth date' desc, s.last_name, s.first_name), '[]')
    from _who_else(r.first_name, r.last_name, r.birth_date) w join students s on s.id = w.id));
end $$;

-- Approving a new registration now needs an answer when someone here looks like the same person: p_new says they are not, and
-- p_same names the student it is, who is enrolled again under their own number with their history.
drop function decide_registration(uuid, boolean, text);
create function decide_registration(p_id uuid, p_approve boolean, p_note text default null, p_same uuid default null, p_new boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r registrations; me uuid := current_person_id(); sid uuid; gid uuid; y school_years; miss int; start_ date; was students; alike int := 0;
begin
  select * into r from registrations where id = p_id for update;
  if not found or not _sis_campus_ok(r.campus, 'sis.enroll.manage') then return refuse('sis.registration.decide', 'Deciding registrations at that campus isn''t part of your role.', p_id::text); end if;
  if r.status <> 'Submitted' then return jsonb_build_object('allowed', false, 'reason', 'Only a submitted registration can be decided.'); end if;
  if r.created_by = me then return refuse('sis.registration.decide', 'You entered this registration. Someone else decides it.', p_id::text); end if;
  if not p_approve then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why. The family is told the reason.'); end if;
    update registrations set status = 'Denied', decided_by = me, decided_at = now(), decision_note = trim(p_note) where id = p_id;
    perform write_audit('sis.registration.decide', 'Allowed', format('%s denied', p_id));
    return jsonb_build_object('allowed', true, 'status', 'Denied');
  end if;
  if r.kind = 'new' then
    if p_same is not null then
      if not exists (select 1 from _who_else(r.first_name, r.last_name, r.birth_date) w where w.id = p_same) then return jsonb_build_object('allowed', false, 'reason', 'That student doesn''t match this registration.'); end if;
      select * into was from students where id = p_same for update;
      if was.status = 'enrolled' then return jsonb_build_object('allowed', false, 'reason', 'That student is enrolled now. Transfer them, and deny this registration.'); end if;
    elsif not coalesce(p_new, false) then
      select count(*) into alike from _who_else(r.first_name, r.last_name, r.birth_date);
      if alike > 0 then return jsonb_build_object('allowed', false, 'look', true, 'reason', format('%s student%s here could be the same person. Look first, then say it is someone new or pick the student.', alike, case when alike = 1 then '' else 's' end)); end if;
    end if;
  end if;
  select count(*) into miss from registration_documents d join registration_requirements q on q.id = d.requirement where d.registration = p_id and q.required and d.status = 'Missing';
  if miss > 0 and (not coalesce((_setting('sis_enroll_with_missing_documents') #>> '{}')::boolean, true) or coalesce(trim(p_note), '') = '') then
    return jsonb_build_object('allowed', false, 'reason', format('%s required document%s still missing. %s', miss, case when miss = 1 then ' is' else 's are' end,
      case when coalesce((_setting('sis_enroll_with_missing_documents') #>> '{}')::boolean, true) then 'To enroll anyway, add a note saying why.' else 'This district doesn''t enroll until they are in.' end));
  end if;
  select * into y from school_years where id = r.year;
  if r.kind = 'new' then
    if was.id is not null then sid := was.id;
    else
      insert into students (local_id, first_name, last_name, birth_date, grade, campus, created_by)
        values (_next_student_number(), r.first_name, r.last_name, r.birth_date, r.grade, r.campus, me) returning id into sid;
      insert into students_differ (a, b, set_by) select least(sid, w.id), greatest(sid, w.id), me from _who_else(r.first_name, r.last_name, r.birth_date, sid) w on conflict do nothing;
    end if;
    gid := coalesce(r.guardian, (select id from guardians where lower(email) = r.adult_email limit 1));
    if gid is null and r.adult_name is not null then
      insert into guardians (full_name, email, phone, address) values (r.adult_name, r.adult_email, r.adult_phone, r.address) returning id into gid;
    end if;
    if gid is not null then
      -- A student who is coming back keeps the adults on their record. This adult joins them, to be verified like any other.
      insert into student_guardians (student, guardian, relationship, is_primary) values (sid, gid, r.relationship, was.id is null) on conflict do nothing;
    end if;
    start_ := greatest(least(current_date, y.ends_on), y.starts_on);
    perform _enroll(sid, r.campus, r.grade, start_, null);
  else
    sid := r.student;
    -- The parent confirmed these, so the adult's record takes them.
    update guardians set phone = coalesce(r.adult_phone, phone), address = coalesce(r.address, address) where id = r.guardian;
  end if;
  update registrations set status = 'Approved', student = sid, guardian = coalesce(gid, guardian), decided_by = me, decided_at = now(), decision_note = nullif(trim(p_note), '') where id = p_id;
  perform _publish('student.registration.approved', jsonb_build_object('registration', p_id, 'student', sid, 'campus', r.campus, 'kind', r.kind), null);
  perform write_audit('sis.registration.decide', 'Allowed', format('%s approved%s%s', p_id, case when was.id is not null then ' as a returning student ' || was.id else '' end, case when miss > 0 then format(' with %s document(s) missing', miss) else '' end));
  return jsonb_build_object('allowed', true, 'status', 'Approved', 'student', sid, 'came_back', was.id is not null);
end $$;

-- Pairs already in the records, where you cover at least one of them
create or replace function same_students() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := _office_scope(me);
begin
  if not has_capability(me, 'sis.enroll.manage') then return jsonb_build_object('allowed', false, 'reason', 'Enrollment isn''t part of your role.'); end if;
  -- Two narrow lists instead of every student against every other: same birth date, and same name
  return (with st as materialized (select id, org_id, campus, birth_date, first_name, last_name, _plain_name(last_name) l, _plain_name(first_name) f from students),
    near as (select a.id a, b.id b from st a join st b on b.birth_date = a.birth_date and b.org_id = a.org_id and b.id > a.id and (left(b.l, 3) = left(a.l, 3) or b.f = a.f or b.l = a.f)
             union select a.id, b.id from st a join st b on b.l = a.l and b.f = a.f and b.org_id = a.org_id and b.id > a.id),
    pairs as (select a.id a, b.id b, a.l nm, _same_person(a.first_name, a.last_name, a.birth_date, b.first_name, b.last_name, b.birth_date) why
                from near n join st a on a.id = n.a join st b on b.id = n.b where a.campus = any (scope) or b.campus = any (scope)),
    open_ as (select * from pairs p where why is not null and not exists (select 1 from students_differ d where d.a = p.a and d.b = p.b))
    select jsonb_build_object('allowed', true, 'count', (select count(*) from open_), 'pairs', (select coalesce(jsonb_agg(jsonb_build_object('why', o.why, 'a', _one_of(sa, scope), 'b', _one_of(sb, scope)) order by o.why <> 'Same name and birth date', o.nm), '[]')
      from (select * from open_ order by why <> 'Same name and birth date', nm limit 200) o join students sa on sa.id = o.a join students sb on sb.id = o.b)));
end $$;
create or replace function _one_of(s students, p_scope uuid[]) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', s.id, 'status', case when s.status = 'enrolled' or s.campus = any (p_scope) then s.status else 'not enrolled' end, 'campus', (select name from records where id = s.campus), 'mine', coalesce(s.campus = any (p_scope), false))
         || case when s.campus = any (p_scope) then jsonb_build_object('name', s.last_name || ', ' || s.first_name, 'number', s.local_id, 'grade', s.grade) else '{}' end
$$;
create or replace function mark_students_differ(p_a uuid, p_b uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not (_student_staff(p_a, 'sis.enroll.manage') or _student_staff(p_b, 'sis.enroll.manage')) then return refuse('sis.student.differ', 'Those students aren''t at your campuses.', p_a::text); end if;
  if p_a = p_b or (select count(*) from students where id in (p_a, p_b)) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Pick two students.'); end if;
  insert into students_differ (a, b, set_by) values (least(p_a, p_b), greatest(p_a, p_b), current_person_id()) on conflict do nothing;
  perform write_audit('sis.student.differ', 'Allowed', format('%s and %s', p_a, p_b));
  return jsonb_build_object('allowed', true);
end $$;

revoke all on function _plain_name(text), _same_person(text, text, date, text, text, date), _who_else(text, text, date, uuid), _one_of(students, uuid[]) from public, anon, authenticated;
select _hand_functions_to_app();
