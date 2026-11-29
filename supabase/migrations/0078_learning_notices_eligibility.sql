-- Teaching and Learning Stack, phase 3: progress notices with parent signatures (TEC §28.022) and the
-- extracurricular eligibility watch (TEC §33.081). docs/design/lms.md.
--
-- TEC §28.022 (verified):
--   (a)(1) the board's policy provides for a conference between parents and teachers;
--   (a)(2) written notice to a parent at least once every 12 weeks of the student's performance in each class or subject;
--   (a)(3) written notice at least once every three weeks, or during the fourth week of each nine-week grading period,
--          of performance in a foundation curriculum subject (§28.002(a)(1)) if performance is consistently
--          unsatisfactory, as determined by the district;
--   (b) the notices provide for the parent's signature and are returned to the district;
--   (c) the policy does not apply to a student who is 18 or older and lives apart from their parents, is married, or
--       has had the disabilities of minority removed for general purposes (the campus decides; the system never assumes);
--   (d) "parent" includes a guardian, conservator or other person with lawful control;
--   (e) a district using an electronic platform may accept electronic signatures if it keeps a record verifying the
--       parent's acknowledgment, and must offer the option of a handwritten signature.
-- TEC §33.081(c) (verified): a grade below 70 in an academic class (other than a course under (d-1)) at the end of a
--   grade evaluation period suspends extracurricular participation for at least three school weeks. People decide
--   eligibility; this only finds the students to review. No end date is computed.
-- Retention of signed notices: no series found in the knowledge base. UNVERIFIED — LEGAL REVIEW REQUIRED.

-- ===========================================================================
-- 1. Course flags and district choices
-- ===========================================================================
alter table courses add column if not exists foundation boolean not null default false;   -- ELA/reading, math, science, social studies (§28.002(a)(1))
alter table courses add column if not exists uil_exempt boolean not null default false;   -- a course the district identifies under §33.081(d-1)
alter table courses add column if not exists academic boolean not null default true;      -- counts for §33.081 eligibility

drop function if exists save_course(text, text, text, text[], numeric);
create or replace function save_course(p_code text, p_title text, p_subject text default null, p_grades text[] default '{}', p_credit numeric default null,
  p_foundation boolean default null, p_uil_exempt boolean default null, p_academic boolean default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if not has_capability(current_person_id(), 'learning.content.manage') then
    return refuse('learning.course.save', 'Curriculum and Instruction manages the course catalog.', p_code);
  end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'A course needs a number and a title.'); end if;
  insert into courses (code, title, subject, grade_levels, credit, foundation, uil_exempt, academic)
  values (trim(p_code), trim(p_title), p_subject, coalesce(p_grades, '{}'), p_credit, coalesce(p_foundation, false), coalesce(p_uil_exempt, false), coalesce(p_academic, true))
  on conflict (org_id, code) do update set title = excluded.title, subject = excluded.subject, grade_levels = excluded.grade_levels, credit = excluded.credit,
    foundation = coalesce(p_foundation, courses.foundation), uil_exempt = coalesce(p_uil_exempt, courses.uil_exempt), academic = coalesce(p_academic, courses.academic)
  returning id into cid;
  perform write_audit('learning.course.save', 'Allowed', p_code);
  return jsonb_build_object('allowed', true, 'id', cid);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value, options)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.mn, s.mx, s.op
  from organizations o, (values
  ('lms_unsatisfactory_average', '70'::jsonb, 'TEC §28.022(a)(3): "consistently unsatisfactory, as determined by the district."',
   'Average that triggers a progress notice', 'A student below this average in a foundation subject gets a progress notice for the parent to sign.', 'number', 0::numeric, 100::numeric, null::jsonb),
  ('lms_notice_schedule', '"every_3_weeks"', 'TEC §28.022(a)(3): at least once every three weeks, or during the fourth week of each nine-week grading period.',
   'Progress notice schedule', 'every_3_weeks or fourth_week_of_nine_weeks, as the board''s policy says.', 'text', null, null, '["every_3_weeks", "fourth_week_of_nine_weeks"]'::jsonb),
  ('lms_notice_return_days', '5', 'District practice. TEC §28.022(b) requires the notice be returned; the law sets no number of days.',
   'Days for a parent to sign and return a notice', 'After this many days an unsigned notice shows as overdue for the teacher and principal.', 'number', 1, 30, null),
  ('lms_notice_esign', 'true', 'TEC §28.022(e): electronic signatures with a verifying record; the handwritten option is always offered.',
   'Accept electronic signatures on progress notices', 'Parents can always sign on paper instead.', 'boolean', null, null, null)
  ) s(k, v, b, l, d, t, mn, mx, op)
on conflict do nothing;

-- ===========================================================================
-- 2. Progress notices
-- ===========================================================================
create table progress_notices (
  id              uuid primary key default gen_random_uuid(),
  notice_no       int not null,
  kind            text not null check (kind in ('unsatisfactory', 'twelve_week')),   -- §28.022(a)(3) / (a)(2)
  student         uuid not null references students(id),
  class           uuid references classes(id),                                       -- the class, for (a)(3)
  campus          uuid references records(id),
  as_of           date not null default current_date,
  average         numeric(5,1),
  snapshot        jsonb not null default '{}',     -- what the notice says: averages, missing work, the threshold
  teacher_comment text,
  status          text not null default 'draft' check (status in ('draft', 'sent', 'acknowledged', 'exempt')),
  drafted_by      uuid references people(id),      -- null: drafted by the system for a person to review
  sent_by         uuid references people(id),
  sent_at         timestamptz,
  ack_method      text check (ack_method in ('electronic', 'handwritten')),
  ack_guardian    uuid references guardians(id),
  ack_at          timestamptz,
  ack_record      jsonb,                           -- §28.022(e): the record verifying the acknowledgment
  ack_received_by uuid references people(id),      -- handwritten: who received the paper
  ack_document_sha256 text check (ack_document_sha256 is null or ack_document_sha256 ~ '^[0-9a-f]{64}$'),
  parent_comment  text,
  conference_requested boolean not null default false,   -- §28.022(a)(1)
  exempt_reason   text,
  exempt_by       uuid references people(id),
  created_at      timestamptz not null default now()
);
select _org_table('progress_notices');
create unique index progress_notices_no on progress_notices (org_id, notice_no);
select _legal_hold_guard_on('progress_notices');

create table eligibility_reviews (
  id          uuid primary key default gen_random_uuid(),
  student     uuid not null references students(id),
  session     uuid not null references academic_sessions(id),   -- the grading period
  status      text not null check (status in ('ineligible', 'eligible')),
  classes     jsonb not null default '[]',      -- the classes and averages that were reviewed
  note        text,
  decided_by  uuid not null references people(id),
  decided_at  timestamptz not null default now()
);
select _org_table('eligibility_reviews');
create unique index eligibility_reviews_one on eligibility_reviews (org_id, student, session);
select _legal_hold_guard_on('eligibility_reviews');

create or replace function _notice_threshold() returns numeric language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::numeric from settings where key = 'lms_unsatisfactory_average'), 70)
$$;
create or replace function _notice_return_days() returns int language sql stable set search_path = public as $$
  select coalesce((select (value #>> '{}')::int from settings where key = 'lms_notice_return_days'), 5)
$$;
-- The parents who receive notices: verified, with "receive information" access under the permission engine (0073)
create or replace function _notice_parents(p_student uuid) returns table (guardian uuid, full_name text, email text)
language sql stable security definer set search_path = public as $$
  select g.id, g.full_name, g.email from student_guardians sg join guardians g on g.id = sg.guardian
   where sg.student = p_student and sg.active and sg.identity_verified
     and coalesce((_parent_permissions(p_student, g.id) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false)
$$;
create or replace function _notice_staff(p_notice progress_notices) returns boolean language sql stable security definer set search_path = public as $$
  select (p_notice.class is not null and _teaches(p_notice.class))
      or (has_capability(current_person_id(), 'learning.schedule.manage') and p_notice.campus = any (campus_scope(current_person_id())))
      or (has_capability(current_person_id(), 'learning.campus.view') and p_notice.campus = any (campus_scope(current_person_id())))
$$;
create or replace function _next_notice_no() returns int language sql set search_path = public as $$
  select coalesce(max(notice_no), 0) + 1 from progress_notices
$$;

-- Students in a teacher's foundation classes who are below the district's threshold and have no notice in the last
-- 18 days (a three-week cycle, with room for a short week). Only entered grades count (ungraded work never does).
create or replace function _notices_needed(p_classes uuid[]) returns table (class uuid, student uuid, average numeric)
language sql stable security definer set search_path = public as $$
  select c.id, e.student, _class_average(c.id, e.student, false)
    from classes c join courses co on co.id = c.course and co.foundation
    join class_enrollments e on e.class = c.id and (e.ends_on is null or e.ends_on >= current_date)
   where c.id = any (p_classes)
     and _class_average(c.id, e.student, false) < _notice_threshold()
     and not exists (select 1 from progress_notices n where n.class = c.id and n.student = e.student and n.kind = 'unsatisfactory'
                       and n.created_at > now() - interval '18 days')
$$;

-- The teacher drafts notices for everyone who needs one in a class; nothing goes out until the teacher sends it.
create or replace function draft_progress_notices(p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); r record; n int := 0; c classes;
begin
  select * into c from classes where id = p_class;
  if c.id is null or not _teaches(p_class) then return refuse('learning.notice.draft', 'Only the class''s teachers draft its progress notices.', p_class::text); end if;
  if not (select foundation from courses where id = c.course) then
    return jsonb_build_object('allowed', false, 'reason', 'Three-week notices are for foundation subjects: English language arts and reading, math, science and social studies (TEC §28.002(a)(1)).');
  end if;
  for r in select * from _notices_needed(array[p_class]) loop
    insert into progress_notices (notice_no, kind, student, class, campus, average, snapshot, drafted_by)
    values (_next_notice_no(), 'unsatisfactory', r.student, p_class, c.campus, r.average,
      jsonb_build_object('class', c.name, 'threshold', _notice_threshold(),
        'teacher', (select full_name from people where id = me),
        'missing', (select coalesce(jsonb_agg(w.title order by w.due_at), '[]') from _student_work(r.student, false) w where w.class = p_class and w.state = 'missing'),
        'basis', 'TEC §28.022(a)(3): notice of consistently unsatisfactory performance in a foundation subject, as determined by the district.'),
      me);
    n := n + 1;
  end loop;
  return jsonb_build_object('allowed', true, 'drafted', n);
end $$;

-- The campus office drafts the 12-week notice of performance in every class (§28.022(a)(2))
create or replace function draft_twelve_week_notices(p_campus_key text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); loc uuid; s record; n int := 0;
begin
  select id into loc from records where kind = 'location' and key = p_campus_key;
  if loc is null or not (has_capability(me, 'learning.schedule.manage') and loc = any (campus_scope(me))) then
    return refuse('learning.notice.draft', 'The campus office drafts 12-week notices for its own campus.', p_campus_key);
  end if;
  for s in select distinct e.student from class_enrollments e join classes c on c.id = e.class and c.campus = loc and c.status = 'active'
            where (e.ends_on is null or e.ends_on >= current_date)
              and not exists (select 1 from progress_notices x where x.student = e.student and x.kind = 'twelve_week' and x.created_at > now() - interval '60 days') loop
    insert into progress_notices (notice_no, kind, student, campus, snapshot, drafted_by)
    values (_next_notice_no(), 'twelve_week', s.student, loc, jsonb_build_object(
      'classes', (select coalesce(jsonb_agg(jsonb_build_object('class', c.name, 'average', _class_average(c.id, s.student, false),
                    'teacher', (select string_agg(p.full_name, ', ') from class_staff t join people p on p.id = t.person where t.class = c.id and t.role = 'teacher'))
                    order by c.period nulls last, c.name), '[]')
                  from class_enrollments e join classes c on c.id = e.class where e.student = s.student and c.status = 'active' and (e.ends_on is null or e.ends_on >= current_date)),
      'basis', 'TEC §28.022(a)(2): notice of performance in each class at least once every 12 weeks.'), me);
    n := n + 1;
  end loop;
  return jsonb_build_object('allowed', true, 'drafted', n);
end $$;

create or replace function update_progress_notice(p_id uuid, p_comment text) returns jsonb language plpgsql security definer set search_path = public as $$
declare x progress_notices;
begin
  select * into x from progress_notices where id = p_id;
  if x.id is null or not _notice_staff(x) then return refuse('learning.notice.edit', 'Only the teacher or campus office edits this notice.', p_id::text); end if;
  if x.status <> 'draft' then return jsonb_build_object('allowed', false, 'reason', 'A notice can''t be changed once sent.'); end if;
  update progress_notices set teacher_comment = nullif(trim(p_comment), '') where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;

-- Sending: each parent with access gets an email linking to the family portal, where they sign
create or replace function send_progress_notices(p_ids uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); x progress_notices; p record; sent int := 0; noparent int := 0; st students; nid uuid;
begin
  foreach nid in array coalesce(p_ids, '{}') loop
    select * into x from progress_notices where id = nid;
    if x.id is null or not _notice_staff(x) or x.status <> 'draft' then continue; end if;
    select * into st from students where id = x.student;
    if not exists (select 1 from _notice_parents(x.student)) then noparent := noparent + 1; end if;
    update progress_notices set status = 'sent', sent_by = me, sent_at = now() where id = x.id;
    for p in select * from _notice_parents(x.student) loop
      perform _queue_email('progress_notice', null, p.email, p.full_name,
        case x.kind when 'unsatisfactory' then 'Progress notice for ' || st.first_name || ': ' || coalesce(x.snapshot ->> 'class', 'a class')
                    else '12-week progress report for ' || st.first_name end,
        format(E'Hello %s,\n\n%s Please review it and sign in the family portal%s. You can also ask for a conference with the teacher.\n\nTexas law requires the district to send this notice and ask for your signature (TEC §28.022). If you prefer to sign on paper, print it from the portal or ask the campus office for a copy.',
          coalesce(split_part(p.full_name, ' ', 1), ''),
          case x.kind when 'unsatisfactory' then format('%s''s average in %s is %s, below the district''s %s.', st.first_name, x.snapshot ->> 'class', x.average, x.snapshot ->> 'threshold')
                      else format('%s''s 12-week progress report is ready.', st.first_name) end,
          format(' within %s days', _notice_return_days())),
        _portal_link('family'), 'Review and sign', null);
    end loop;
    perform _publish('learning.notice.sent', jsonb_build_object('notice', x.id, 'kind', x.kind, 'student', x.student), null);
    sent := sent + 1;
  end loop;
  perform write_audit('learning.notice.send', 'Allowed', format('%s sent', sent));
  return jsonb_build_object('allowed', true, 'sent', sent, 'without_parent_email', noparent);
end $$;

-- §28.022(c): the campus marks a notice exempt (it never assumes)
create or replace function exempt_progress_notice(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare x progress_notices;
begin
  select * into x from progress_notices where id = p_id;
  if x.id is null or not (has_capability(current_person_id(), 'learning.schedule.manage') and x.campus = any (campus_scope(current_person_id()))) then
    return refuse('learning.notice.exempt', 'The campus office decides exemptions.', p_id::text);
  end if;
  if p_reason not in ('18_living_apart', 'married', 'minority_removed') then
    return jsonb_build_object('allowed', false, 'reason', 'TEC §28.022(c): 18 or older and living apart from parents, married, or disabilities of minority removed.');
  end if;
  if x.status = 'acknowledged' then return jsonb_build_object('allowed', false, 'reason', 'This notice is already signed.'); end if;
  update progress_notices set status = 'exempt', exempt_reason = p_reason, exempt_by = current_person_id() where id = p_id;
  perform write_audit('learning.notice.exempt', 'Allowed', format('notice %s %s', x.notice_no, p_reason));
  return jsonb_build_object('allowed', true);
end $$;

-- The parent signs electronically (§28.022(e)): the record keeps who, when, how and what they typed
create or replace function acknowledge_progress_notice(p_id uuid, p_typed_name text, p_comment text default null, p_conference boolean default false,
  p_client jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare x progress_notices; me uuid := current_guardian_id();
begin
  select * into x from progress_notices where id = p_id;
  if x.id is null or me is null or not exists (select 1 from _notice_parents(x.student) p where p.guardian = me) then
    return jsonb_build_object('allowed', false, 'reason', 'This notice isn''t yours to sign.');
  end if;
  if (select value from settings where key = 'lms_notice_esign') = 'false'::jsonb then
    return jsonb_build_object('allowed', false, 'reason', 'The district takes signatures on paper. Print the notice and return it to the campus.');
  end if;
  if x.status <> 'sent' then return jsonb_build_object('allowed', false, 'reason', 'This notice is already signed.'); end if;
  if coalesce(trim(p_typed_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Type your full name to sign.'); end if;
  update progress_notices set status = 'acknowledged', ack_method = 'electronic', ack_guardian = me, ack_at = now(),
    ack_record = jsonb_build_object('guardian', me, 'auth_user', auth.uid(), 'email', auth.jwt() ->> 'email', 'typed_name', trim(p_typed_name),
      'signed_at', now(), 'notice_hash', encode(sha256(convert_to(x.id::text || x.snapshot::text || coalesce(x.average::text, '') || x.sent_at::text, 'UTF8')), 'hex'),
      'client', coalesce(p_client, '{}')),
    parent_comment = nullif(trim(p_comment), ''), conference_requested = coalesce(p_conference, false)
   where id = p_id;
  insert into disclosure_log (student, guardian, area, basis) values (x.student, me, 'notices', 'parent rights');
  perform _publish('learning.notice.acknowledged', jsonb_build_object('notice', p_id, 'conference', coalesce(p_conference, false)), null);
  return jsonb_build_object('allowed', true);
end $$;

-- The campus records a paper signature (§28.022(b)), with the scanned page if there is one
create or replace function record_handwritten_notice(p_id uuid, p_signer text, p_sha256 text default null, p_conference boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x progress_notices;
begin
  select * into x from progress_notices where id = p_id;
  if x.id is null or not _notice_staff(x) then return refuse('learning.notice.paper', 'Only the teacher or campus office records a paper notice.', p_id::text); end if;
  if x.status <> 'sent' then return jsonb_build_object('allowed', false, 'reason', 'Only a sent, unsigned notice can be marked returned.'); end if;
  if coalesce(trim(p_signer), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Enter the name of the parent who signed.'); end if;
  update progress_notices set status = 'acknowledged', ack_method = 'handwritten', ack_at = now(), ack_received_by = current_person_id(),
    ack_document_sha256 = nullif(p_sha256, ''), ack_record = jsonb_build_object('signer', trim(p_signer), 'received_at', now()),
    conference_requested = coalesce(p_conference, false)
   where id = p_id;
  perform _publish('learning.notice.acknowledged', jsonb_build_object('notice', p_id, 'method', 'handwritten'), null);
  return jsonb_build_object('allowed', true);
end $$;

-- What the family portal shows: notices sent for this student, signed or waiting
create or replace function family_notices(p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id();
begin
  if me is null or not exists (select 1 from _notice_parents(p_student) p where p.guardian = me) then
    return jsonb_build_object('allowed', false, 'reason', 'You don''t receive notices for this student.');
  end if;
  insert into disclosure_log (student, guardian, area, basis) values (p_student, me, 'notices', 'parent rights');
  return jsonb_build_object('allowed', true, 'esign', coalesce((select (value #>> '{}')::boolean from settings where key = 'lms_notice_esign'), true),
    'return_days', _notice_return_days(),
    'notices', coalesce((select jsonb_agg(jsonb_build_object('id', n.id, 'no', n.notice_no, 'kind', n.kind, 'average', n.average, 'snapshot', n.snapshot,
        'comment', n.teacher_comment, 'status', n.status, 'sent_at', n.sent_at, 'ack_at', n.ack_at, 'ack_method', n.ack_method,
        'signed_by', case when n.ack_method = 'electronic' then n.ack_record ->> 'typed_name' else n.ack_record ->> 'signer' end)
        order by n.sent_at desc) from progress_notices n where n.student = p_student and n.status in ('sent', 'acknowledged')), '[]'));
end $$;

-- The teacher's notices: who needs one, drafts, and what is waiting for a signature
create or replace function my_progress_notices() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); mine uuid[];
begin
  mine := array(select c.id from classes c where c.status = 'active' and _teaches(c.id, me));
  return jsonb_build_object('allowed', true, 'threshold', _notice_threshold(), 'return_days', _notice_return_days(),
    'schedule', (select value #>> '{}' from settings where key = 'lms_notice_schedule'),
    'needed', coalesce((select jsonb_agg(jsonb_build_object('class', n.class, 'class_name', c.name, 'student', s.last_name || ', ' || s.first_name, 'average', n.average) order by c.name, s.last_name)
       from _notices_needed(mine) n join classes c on c.id = n.class join students s on s.id = n.student), '[]'),
    'notices', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.notice_no, 'class_name', x.snapshot ->> 'class', 'student', s.last_name || ', ' || s.first_name,
        'average', x.average, 'status', x.status, 'comment', x.teacher_comment, 'sent_at', x.sent_at, 'ack_at', x.ack_at, 'ack_method', x.ack_method,
        'conference', x.conference_requested, 'parent_comment', x.parent_comment,
        'overdue', x.status = 'sent' and x.sent_at < now() - make_interval(days => _notice_return_days())) order by x.created_at desc)
       from progress_notices x join students s on s.id = x.student where x.class = any (mine) and x.created_at > now() - interval '120 days'), '[]'));
end $$;

-- The principal's tracker: by teacher, every count opening the notices behind it
create or replace function notice_tracker(p_campus_key text default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; cls uuid[];
begin
  if not (has_capability(me, 'learning.campus.view') or has_capability(me, 'learning.schedule.manage')) then
    return jsonb_build_object('allowed', false, 'reason', 'Campus leaders and the campus office see the notice tracker.');
  end if;
  scope := campus_scope(me);
  if p_campus_key is not null then scope := array(select id from records where kind = 'location' and key = p_campus_key and id = any (scope)); end if;
  cls := array(select id from classes where status = 'active' and campus = any (scope));
  return jsonb_build_object('allowed', true, 'threshold', _notice_threshold(), 'return_days', _notice_return_days(),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name)), '[]') from records where id = any (scope)),
    'teachers', coalesce((select jsonb_agg(t order by (t ->> 'needed')::int + (t ->> 'overdue')::int desc, t ->> 'teacher') from (
      select jsonb_build_object('teacher', p.full_name, 'person', p.id,
        'needed', (select count(*) from _notices_needed(array(select c2.id from classes c2 join class_staff s2 on s2.class = c2.id where s2.person = p.id and c2.id = any (cls)))),
        'draft', count(*) filter (where x.status = 'draft'), 'sent', count(*) filter (where x.status = 'sent'),
        'overdue', count(*) filter (where x.status = 'sent' and x.sent_at < now() - make_interval(days => _notice_return_days())),
        'signed', count(*) filter (where x.status = 'acknowledged'),
        'items', coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'no', x.notice_no, 'student', (select last_name || ', ' || first_name from students where id = x.student),
                   'class_name', x.snapshot ->> 'class', 'status', x.status, 'average', x.average, 'sent_at', x.sent_at, 'ack_method', x.ack_method,
                   'overdue', x.status = 'sent' and x.sent_at < now() - make_interval(days => _notice_return_days()))) filter (where x.id is not null), '[]')) t
        from people p join class_staff s on s.person = p.id and s.role = 'teacher' and s.class = any (cls)
        left join progress_notices x on x.class = s.class and x.created_at > now() - interval '120 days'
       group by p.id, p.full_name) z), '[]'),
    'twelve_week', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'no', x.notice_no, 'student', (select last_name || ', ' || first_name from students where id = x.student),
        'status', x.status, 'sent_at', x.sent_at, 'overdue', x.status = 'sent' and x.sent_at < now() - make_interval(days => _notice_return_days())) order by x.created_at desc)
       from progress_notices x where x.kind = 'twelve_week' and x.campus = any (scope) and x.created_at > now() - interval '120 days'), '[]'));
end $$;

-- ===========================================================================
-- 3. The eligibility watch (TEC §33.081)
-- ===========================================================================
-- Students with an average below 70 in any academic class the district hasn't identified under (d-1). During the
-- grading period it is a watch list; after the period ends a person reviews each student and decides.
create or replace function eligibility_watch(p_session uuid default null) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; per academic_sessions;
begin
  if not has_capability(me, 'learning.campus.view') then
    return jsonb_build_object('allowed', false, 'reason', 'Campus leaders review extracurricular eligibility.');
  end if;
  scope := campus_scope(me);
  if p_session is not null then select * into per from academic_sessions where id = p_session;
  else select * into per from academic_sessions where kind = 'grading_period' and starts_on <= current_date order by starts_on desc limit 1; end if;
  perform write_audit('learning.eligibility.view', 'Allowed', coalesce(per.name, 'no grading period'));
  return jsonb_build_object('allowed', true,
    'period', case when per.id is null then null else jsonb_build_object('id', per.id, 'name', per.name, 'starts_on', per.starts_on, 'ends_on', per.ends_on,
      'ended', per.ends_on < current_date) end,
    'periods', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'ends_on', ends_on) order by starts_on), '[]') from academic_sessions where kind = 'grading_period'),
    'basis', 'TEC §33.081(c): below 70 in an academic class (other than a course under (d-1)) at the end of a grade evaluation period suspends extracurricular participation for at least three school weeks. A person reviews and decides; ungraded work never counts.',
    'students', coalesce((select jsonb_agg(x order by x ->> 'name') from (
      select jsonb_build_object('student', s.id, 'name', s.last_name || ', ' || s.first_name, 'local_id', s.local_id, 'grade', s.grade,
        'classes', jsonb_agg(jsonb_build_object('class', c.name, 'average', _class_average(c.id, s.id, false))),
        'decision', (select jsonb_build_object('status', r.status, 'note', r.note, 'decided_at', r.decided_at,
                       'by', (select full_name from people where id = r.decided_by)) from eligibility_reviews r where r.student = s.id and r.session = per.id)) x
        from students s join class_enrollments e on e.student = s.id and (e.ends_on is null or e.ends_on >= current_date)
        join classes c on c.id = e.class and c.status = 'active' and c.campus = any (scope)
        join courses co on co.id = c.course and co.academic and not co.uil_exempt
       where _class_average(c.id, s.id, false) < 70
       group by s.id, s.last_name, s.first_name, s.local_id, s.grade) y), '[]'));
end $$;

create or replace function decide_eligibility(p_student uuid, p_session uuid, p_status text, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); per academic_sessions; camp uuid;
begin
  select * into per from academic_sessions where id = p_session;
  select campus into camp from students where id = p_student;
  if per.id is null or not (has_capability(me, 'learning.campus.view') and camp = any (campus_scope(me))) then
    return refuse('learning.eligibility.decide', 'Campus leaders at the student''s campus decide eligibility.', p_student::text);
  end if;
  if per.ends_on >= current_date then return jsonb_build_object('allowed', false, 'reason', 'Eligibility is decided after the grading period ends (TEC §33.081(c)).'); end if;
  if p_status not in ('ineligible', 'eligible') then return jsonb_build_object('allowed', false, 'reason', 'Choose ineligible or eligible.'); end if;
  if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Record the basis for the decision.'); end if;
  insert into eligibility_reviews (student, session, status, classes, note, decided_by)
  values (p_student, p_session, p_status,
    (select coalesce(jsonb_agg(jsonb_build_object('class', c.name, 'average', _class_average(c.id, p_student, false))), '[]')
       from class_enrollments e join classes c on c.id = e.class where e.student = p_student and c.status = 'active'), trim(p_note), me)
  on conflict (org_id, student, session) do update set status = excluded.status, classes = excluded.classes, note = excluded.note,
    decided_by = excluded.decided_by, decided_at = now();
  perform write_audit('learning.eligibility.decide', 'Allowed', format('student %s %s %s', p_student, per.name, p_status));
  perform _publish('learning.eligibility.decided', jsonb_build_object('student', p_student, 'session', p_session, 'status', p_status), null);
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 4. Reading, import, grants
-- ===========================================================================
create policy notices_read on progress_notices for select to authenticated using (_notice_staff(progress_notices));
create policy eligibility_read on eligibility_reviews for select to authenticated using (
  has_capability(current_person_id(), 'learning.campus.view') and (select campus from students where id = student) = any (campus_scope(current_person_id())));
revoke insert, update, delete, truncate on progress_notices, eligibility_reviews from authenticated, anon;
grant select on progress_notices, eligibility_reviews to authenticated;

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  d := replace(d, $x$perform _ok(save_course(_cell(r,'course_code'), _cell(r,'title'), _cell(r,'subject'),
        string_to_array(replace(coalesce(_cell(r,'grade_levels'), ''), ' ', ''), ','), _cell(r,'credit')::numeric));$x$,
    $x$perform _ok(save_course(_cell(r,'course_code'), _cell(r,'title'), _cell(r,'subject'),
        string_to_array(replace(coalesce(_cell(r,'grade_levels'), ''), ' ', ''), ','), _cell(r,'credit')::numeric,
        case when nullif(trim(r ->> 'foundation'), '') is null then null else _yes(r,'foundation') end,
        case when nullif(trim(r ->> 'uil_exempt'), '') is null then null else _yes(r,'uil_exempt') end,
        case when nullif(trim(r ->> 'academic'), '') is null then null else _yes(r,'academic') end));$x$);
  execute d;
end $$;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('courses', 'Courses', 'The district''s course catalog. Loads again safely: the same course number updates in place.', 'Curriculum and Instruction', '[{"name": "course_code", "required": true, "type": "text", "help": "The district''s course number.", "example": "MATH7"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Math, Grade 7"}, {"name": "subject", "required": false, "type": "text", "help": "", "example": "Mathematics"}, {"name": "grade_levels", "required": false, "type": "comma-separated", "help": "", "example": "7"}, {"name": "credit", "required": false, "type": "number", "help": "High school credit, if any.", "example": ""}, {"name": "foundation", "required": false, "type": "yes | no", "help": "English language arts and reading, math, science or social studies (TEC 28.002(a)(1)): three-week progress notices apply.", "example": "yes"}, {"name": "uil_exempt", "required": false, "type": "yes | no", "help": "A course the district identifies under TEC 33.081(d-1); not counted for no pass, no play.", "example": "no"}, {"name": "academic", "required": false, "type": "yes | no", "help": "Counts for extracurricular eligibility (TEC 33.081). Defaults to yes.", "example": "yes"}]'::jsonb, 29)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

revoke all on function _notice_threshold(), _notice_return_days(), _notice_parents(uuid), _next_notice_no(), _notices_needed(uuid[]) from public, anon, authenticated;
revoke all on function _notice_staff(progress_notices) from public, anon;
grant execute on function _notice_staff(progress_notices) to authenticated;   -- the read policy calls it
revoke all on function draft_progress_notices(uuid), draft_twelve_week_notices(text), update_progress_notice(uuid, text), send_progress_notices(uuid[]),
  exempt_progress_notice(uuid, text), acknowledge_progress_notice(uuid, text, text, boolean, jsonb), record_handwritten_notice(uuid, text, text, boolean),
  family_notices(uuid), my_progress_notices(), notice_tracker(text), eligibility_watch(uuid), decide_eligibility(uuid, uuid, text, text) from public, anon;
grant execute on function draft_progress_notices(uuid), draft_twelve_week_notices(text), update_progress_notice(uuid, text), send_progress_notices(uuid[]),
  exempt_progress_notice(uuid, text), acknowledge_progress_notice(uuid, text, text, boolean, jsonb), record_handwritten_notice(uuid, text, text, boolean),
  family_notices(uuid), my_progress_notices(), notice_tracker(text), eligibility_watch(uuid), decide_eligibility(uuid, uuid, text, text) to authenticated;

select _hand_functions_to_app();
