-- 0366: attendance follow-up, warning letters and a referral file (docs/work-orders/2026-12-23-attendance-and-discipline.md).
-- Student Records Stack, module `student`.
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - the watch list counted unexcused absences, and nothing could be recorded against a student on it: no call, letter,
--     meeting or plan, nobody's name on it, and no next step;
--   - no letter could be written, approved, printed or shown to have been delivered;
--   - there was no file to put in front of the person who decides on a referral.
--
-- What is built: the district enters its counts, a list shows who reached them and what was done, a letter is drafted
-- from the district's own wording and approved by a second person, and a referral file is put together for a person to
-- read. K12 Stack never files anything with a court, and no function here sends a file anywhere.
--
-- The law: Tex. Educ. Code ch. 25 and Tex. Fam. Code ch. 65 set the counts, the notices and the steps. The official site
-- could not be opened from this build on 2026-12-23, so NO count, date or wording is written here. Every count is entered
-- by the district with where it was read, and counts nothing until a second person confirms it. For a count that comes
-- from the law, counsel's answer is recorded first. UNVERIFIED — LEGAL REVIEW REQUIRED until then.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'attendance follow-up: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort, record_class) values
  ('sis.attendance.letters', 'student_records', 'Attendance', 'Approve attendance letters and referral files',
   'Approve a letter to a parent, or a referral file, that someone else prepared, at your campuses.', true, 32, 'student')
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.attendance.letters' from unnest(array['Assistant Principal', 'Principal', 'Director']) b on conflict do nothing;
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('attendance_letter_email_on', 'false', 'A district choice. Whether an email counts as the notice Tex. Educ. Code ch. 25 asks for: UNVERIFIED — LEGAL REVIEW REQUIRED.',
   'Attendance', 'Email a parent that an attendance letter is waiting', 'boolean', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);

-- ================================================================== the district's limits, for attendance (here) and discipline (0367)
create table student_limits (
  id           uuid primary key default gen_random_uuid(),
  area         text not null check (area in ('attendance', 'discipline')),
  kind         text not null check (kind in ('mark', 'longest', 'grades', 'paper', 'due')),
               -- mark: a number of unexcused absences that asks for a step. paper: something that must exist first.
               -- longest, grades, due: discipline (0367)
  label        text not null check (length(label) between 3 and 160),
  source       text not null check (source in ('Law', 'District policy')),
  basis        text not null check (length(basis) between 2 and 300),   -- the section, or the policy and its adoption date
  url          text,
  read_on      date not null,                                           -- the day it was read at its source
  -- attendance
  absences     int check (absences > 0),
  within_days  int check (within_days > 0),                             -- calendar days; blank: this school year
  step         text,                                                    -- what the count asks for, or what a reminder is about
  -- discipline
  actions      text[] not null default '{}',                            -- action codes; none: every removal
  grades       text[] not null default '{}',                            -- none: every grade
  behaviors    text[] not null default '{}',                            -- behaviors a grade limit does not reach
  days         numeric(5, 1) check (days > 0),
  per          text check (per in ('incident', 'year')),
  effect       text check (effect in ('refuse', 'office')),
  office       text check (office in ('Principal', 'Student Services')),
  due_from     text check (due_from in ('decided', 'first day', 'last day')),
  repeats      boolean not null default false,
  -- both
  due_days     int check (due_days >= 0),
  day_kind     text check (day_kind in ('school', 'calendar')),
  status       text not null default 'Not confirmed' check (status in ('Not confirmed', 'Confirmed', 'Retired')),
  counsel      text,                                                    -- who in counsel answered, when, and where it is written
  entered_by   uuid not null references people(id),
  entered_at   timestamptz not null default now(),
  confirmed_by uuid references people(id),
  confirmed_at timestamptz,
  retire_by    uuid references people(id),
  check (status <> 'Confirmed' or (confirmed_by is not null and confirmed_by <> entered_by)),
  check (status <> 'Confirmed' or source <> 'Law' or coalesce(counsel, '') <> ''),
  check (source <> 'Law' or url ~ '^https://(statutes\.capitol\.texas\.gov|tea\.texas\.gov|texreg\.sos\.state\.tx\.us|www\.ecfr\.gov)/')
);
comment on table student_limits is 'What the district entered from the law or its own policy. Only a confirmed row counts anything or stops anything (0366, 0367).';

create table attendance_templates (
  id         uuid primary key default gen_random_uuid(),
  name       text not null, language text not null default 'en' check (language ~ '^[a-z]{2}$'),
  title      text not null, body text not null,
  basis      text,                                  -- the law or policy the wording rests on
  counsel    text,                                  -- who in counsel read it, and when; blank shows UNVERIFIED
  active     boolean not null default true,
  saved_by   uuid references people(id), saved_at timestamptz not null default now()
);
create table attendance_follow_ups (
  id         uuid primary key default gen_random_uuid(),
  student    uuid not null references students(id),
  status     text not null default 'Open' check (status in ('Open', 'Closed')),
  opened_by  uuid references people(id), opened_on date not null,
  next_step  text, next_on date, owner uuid references people(id),
  outcome    text, closed_by uuid references people(id), closed_on date
);
create table attendance_letters (
  id           uuid primary key default gen_random_uuid(),
  follow_up    uuid not null references attendance_follow_ups(id),
  student      uuid not null references students(id),
  guardian     uuid not null references guardians(id),
  template     uuid references attendance_templates(id),
  title        text not null, language text not null, body_enc bytea not null,
  unverified   boolean not null default true,       -- the wording had no counsel's answer when this was drafted
  status       text not null default 'Draft' check (status in ('Draft', 'Approved', 'Delivered', 'Withdrawn')),
  drafted_by   uuid not null references people(id), drafted_at timestamptz not null default now(),
  approved_by  uuid references people(id), approved_at timestamptz,
  sha256       text,                                -- of the text as it was approved
  sent_back_enc bytea,                              -- why an approver sent the draft back
  delivered_on date, delivered_how text, delivered_by uuid references people(id), emailed_at timestamptz,
  check (approved_by is null or approved_by <> drafted_by),
  check (status not in ('Approved', 'Delivered') or (approved_by is not null and sha256 is not null)),
  check (status <> 'Delivered' or (delivered_on is not null and delivered_how is not null))
);
create table attendance_steps (
  id         uuid primary key default gen_random_uuid(),
  follow_up  uuid not null references attendance_follow_ups(id),
  kind       text not null check (kind in ('Notice', 'Call', 'Meeting', 'Prevention plan', 'Referral review', 'Other')),
  letter     uuid references attendance_letters(id),
  done_on    date not null, note_enc bytea,
  done_by    uuid references people(id), created_at timestamptz not null default now()
);
create table attendance_packets (
  id          uuid primary key default gen_random_uuid(),
  follow_up   uuid not null references attendance_follow_ups(id),
  student     uuid not null references students(id),
  status      text not null default 'Draft' check (status in ('Draft', 'Reviewed', 'Filed by a person', 'Not filed')),
  content_enc bytea, sha256 text,                   -- frozen when it is reviewed
  prepared_by uuid not null references people(id), prepared_at timestamptz not null default now(),
  reviewed_by uuid references people(id), reviewed_at timestamptz,
  result_on   date, result_by uuid references people(id), result_note_enc bytea,
  check (reviewed_by is null or reviewed_by <> prepared_by)
);
create table attendance_packet_papers (
  id uuid primary key default gen_random_uuid(),
  packet uuid not null references attendance_packets(id), limit_id uuid not null references student_limits(id),
  dated date not null, kept_at text not null, added_by uuid references people(id), added_at timestamptz not null default now()
);
do $$ declare t text; begin
  foreach t in array array['student_limits', 'attendance_templates', 'attendance_follow_ups', 'attendance_letters', 'attendance_steps', 'attendance_packets', 'attendance_packet_papers'] loop
    perform _org_table(t::regclass); perform _legal_hold_guard_on(t::regclass);
    execute format('revoke all on %I from anon, authenticated', t);
  end loop;
end $$;
create unique index attendance_follow_ups_open on attendance_follow_ups (org_id, student) where status = 'Open';
create index on attendance_follow_ups (student); create index on attendance_steps (follow_up); create index on attendance_letters (follow_up);
create index on attendance_letters (guardian); create index on attendance_letters (org_id, status); create index on attendance_packets (follow_up);
create index on student_limits (org_id, area, status);
create unique index attendance_packet_papers_once on attendance_packet_papers (org_id, packet, limit_id);
create unique index attendance_templates_name on attendance_templates (org_id, lower(name), language) where active;

insert into sis_fields (tbl, col, class, label, mask) values
  ('attendance_steps', 'note_enc', 'high', 'Attendance follow-up note', 'hidden'),
  ('attendance_letters', 'body_enc', 'high', 'Letter to a parent about attendance', 'hidden'),
  ('attendance_letters', 'sent_back_enc', 'high', 'Why a letter was sent back', 'hidden'),
  ('attendance_packets', 'result_note_enc', 'high', 'What happened to a referral file', 'hidden'),
  ('attendance_packets', 'content_enc', 'high', 'Referral file', 'hidden');
do $$ begin
  -- the list of encrypted columns: a rewrite with a new cipher (0212) reaches these too
  perform pg_temp.swap('_sis_encrypted_columns()', $x$values ('discipline_incidents', 'narrative_enc'),$x$,
    $x$values ('attendance_steps', 'note_enc'), ('attendance_letters', 'body_enc'), ('attendance_letters', 'sent_back_enc'), ('attendance_packets', 'content_enc'), ('attendance_packets', 'result_note_enc'), ('discipline_incidents', 'narrative_enc'),$x$);
end $$;

-- ================================================================== entering and confirming a limit
create function _no_sis_key() returns text language plpgsql stable security definer set search_path = public as $$
begin
  perform _sis_key(); return null;
exception when others then
  if sqlerrm = 'sis_key_missing' then return 'Encryption key not set. This can''t be saved until the System Architect sets it.'; end if;
  raise;
end $$;
create function _str(p jsonb, p_key text) returns text language sql immutable set search_path = public as $$ select nullif(trim(p ->> p_key), '') $$;
create function _codes_in(p jsonb) returns text[] language sql immutable set search_path = public as $$
  select coalesce(array_agg(distinct x), '{}') from (select trim(v) x from jsonb_array_elements_text(case jsonb_typeof(p) when 'array' then p else '[]' end) v) q where x <> ''
$$;
create function _n_days(p_n numeric, p_kind text default null) returns text language sql immutable set search_path = public as $$
  select concat_ws(' ', trim_scale(p_n)::text, p_kind, case when p_n = 1 then 'day' else 'days' end)
$$;
create function _limit_reach(l student_limits) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select string_agg(label, ', ' order by label) from discipline_codes c where c.kind = 'action' and c.code = any (l.actions)), 'Any removal')
    || case when l.grades <> '{}' then format(' in grade %s', array_to_string(l.grades, ', ')) else '' end
$$;
-- A limit in words, the same on the website, the phone and a refusal
create function _limit_words(l student_limits) returns text language sql stable security definer set search_path = public as $$
  select case l.kind
    when 'mark' then format('%s unexcused %s %s: %s', l.absences, case when l.absences = 1 then 'absence' else 'absences' end, case when l.within_days is null then 'this school year' else 'in ' || _n_days(l.within_days) end, lower(l.step))
      || case when l.due_days is not null then ' within ' || _n_days(l.due_days, l.day_kind) else '' end
    when 'longest' then format('%s: no more than %s %s', _limit_reach(l), _n_days(l.days), case l.per when 'year' then 'in the school year' else 'for one incident' end)
    when 'grades' then format('%s is limited', _limit_reach(l))
      || case when l.behaviors <> '{}' then format(', except for %s', (select string_agg(lower(label), ', ' order by label) from discipline_codes c where c.kind = 'behavior' and c.code = any (l.behaviors))) else '' end
    when 'paper' then format('Must exist first: %s', l.label)
    else format('%s, %s after %s', l.label, _n_days(l.due_days, l.day_kind), case l.due_from when 'decided' then 'the decision' else 'the ' || l.due_from end)
      || case when l.repeats then ', and again while the removal lasts' else '' end end
$$;
create function _limits_json(p_area text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'label', l.label, 'words', _limit_words(l), 'source', l.source, 'basis', l.basis, 'url', l.url, 'read_on', l.read_on,
      'effect', l.effect, 'office', l.office, 'status', l.status, 'counsel', l.counsel, 'mine', l.entered_by = current_person_id(),
      'entered_by', (select full_name from people where id = l.entered_by), 'confirmed_by', (select full_name from people where id = l.confirmed_by), 'confirmed_on', l.confirmed_at::date,
      'coming_out', l.retire_by is not null, 'mark', case when l.status = 'Confirmed' then null else 'UNVERIFIED — LEGAL REVIEW REQUIRED' end)
    order by l.kind, l.absences, l.label), '[]')
    from student_limits l where l.area = p_area and l.status <> 'Retired'
$$;
create function _may_enter_limits() returns boolean language sql stable security definer set search_path = public as $$
  select has_capability(current_person_id(), 'sis.calendar.manage')
$$;

create function save_student_limit(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l student_limits; no text := null; id_ uuid; words text;
begin
  if not _may_enter_limits() then return refuse('sis.limit.save', 'Student Services enters the district''s limits.', p ->> 'label'); end if;
  begin
    l.area := _str(p, 'area'); l.kind := _str(p, 'kind'); l.label := _str(p, 'label'); l.source := _str(p, 'source'); l.basis := _str(p, 'basis'); l.url := _str(p, 'url');
    l.read_on := _str(p, 'read_on')::date; l.absences := _str(p, 'absences')::int; l.within_days := _str(p, 'within_days')::int; l.step := _str(p, 'step');
    l.actions := _codes_in(p -> 'actions'); l.grades := _codes_in(p -> 'grades'); l.behaviors := _codes_in(p -> 'behaviors');
    l.days := _str(p, 'days')::numeric; l.per := _str(p, 'per'); l.effect := _str(p, 'effect'); l.office := _str(p, 'office'); l.due_from := _str(p, 'due_from');
    l.repeats := coalesce((p ->> 'repeats')::boolean, false); l.due_days := _str(p, 'due_days')::int; l.day_kind := coalesce(_str(p, 'day_kind'), case when l.due_days is not null then 'school' end);
  exception when others then return jsonb_build_object('allowed', false, 'reason', 'A number or a date can''t be read. Check them.'); end;
  if l.label is null and l.kind = 'mark' then l.label := format('%s absences', l.absences); end if;
  no := case
    when l.area is null or l.area not in ('attendance', 'discipline') or l.kind is null
      or not (l.area = 'attendance' and l.kind in ('mark', 'paper') or l.area = 'discipline' and l.kind in ('longest', 'grades', 'paper', 'due')) then 'Choose what kind of limit it is.'
    when length(coalesce(l.label, '')) not between 3 and 160 then 'Give it a short name.'
    when l.source is null or l.source not in ('Law', 'District policy') then 'Say whether it comes from the law or from district policy.'
    when length(coalesce(l.basis, '')) not between 2 and 300 then 'Say where it is written: the section, or the policy and the day it was adopted.'
    when l.read_on is null or l.read_on > _access_today() then 'Give the day you read it there. It can''t be in the future.'
    when l.source = 'Law' and coalesce(l.url, '') !~ '^https://(statutes\.capitol\.texas\.gov|tea\.texas\.gov|texreg\.sos\.state\.tx\.us|www\.ecfr\.gov)/'
      then 'For the law, give the official page you read, such as https://statutes.capitol.texas.gov/...'
    when l.kind = 'mark' and (coalesce(l.absences, 0) < 1 or coalesce(l.within_days, 1) < 1) then 'How many unexcused absences, and in how many days?'
    when l.kind = 'mark' and (l.step is null or l.step not in ('Notice', 'Call', 'Meeting', 'Prevention plan', 'Referral review')) then 'Choose the step it asks for.'
    when l.kind = 'longest' and (coalesce(l.days, 0) <= 0 or l.per is null or l.per not in ('incident', 'year')) then 'How many days at most, for one incident or in the school year?'
    when l.kind = 'grades' and cardinality(l.grades) = 0 then 'Which grades does it limit?'
    when l.kind in ('longest', 'grades') and (l.effect is null or l.effect not in ('refuse', 'office')) then 'Past the limit, is it refused, or does an office decide?'
    when l.effect = 'office' and (l.office is null or l.office not in ('Principal', 'Student Services')) then 'Which office decides?'
    when l.kind = 'due' and (l.due_days is null or l.due_days < 0 or l.due_from is null or l.due_from not in ('decided', 'first day', 'last day')) then 'How many days, counted from what?'
    when l.kind = 'due' and (l.step is null or l.step not in ('Conference', 'Notice to the parent', 'Review', 'Other')) then 'Choose what the reminder is for.'
    when l.repeats and coalesce(l.due_days, 0) < 1 then 'A reminder that comes back needs at least one day between.'
    when l.day_kind is not null and l.day_kind not in ('school', 'calendar') then 'Count in school days or calendar days.'
    when l.within_days > 400 or l.due_days > 400 or l.absences > 200 or l.days > 400 then 'That number is too large.'
    when exists (select 1 from unnest(l.actions) x where not exists (select 1 from discipline_codes c where c.kind = 'action' and c.code = x)) then 'One of those actions isn''t in the district''s list.'
    when exists (select 1 from unnest(l.behaviors) x where not exists (select 1 from discipline_codes c where c.kind = 'behavior' and c.code = x)) then 'One of those behaviors isn''t in the district''s list.' end;
  if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  if l.effect is distinct from 'office' then l.office := null; end if;
  -- a change is a new entry: the confirmed one stays in force until it is taken out
  insert into student_limits (area, kind, label, source, basis, url, read_on, absences, within_days, step, actions, grades, behaviors, days, per, effect, office, due_from, repeats, due_days, day_kind, entered_by)
    values (l.area, l.kind, l.label, l.source, l.basis, l.url, l.read_on, l.absences, l.within_days, l.step, l.actions, l.grades, l.behaviors, l.days, l.per, l.effect, l.office, l.due_from, l.repeats, l.due_days, l.day_kind, current_person_id())
    returning id into id_;
  select _limit_words(x) into words from student_limits x where x.id = id_;
  perform write_audit('sis.limit.save', 'Allowed', words);
  return jsonb_build_object('allowed', true, 'id', id_, 'words', words, 'note', 'It counts nothing yet. Someone else reads it at its source and confirms it.');
end $$;

-- p_decision: Confirmed or Retired. Putting one in force and taking one out both take two people.
create function decide_student_limit(p_id uuid, p_decision text, p_counsel text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l student_limits; me uuid := current_person_id(); lawyer boolean := _holds_legal_role(me, 'legal_counsel');
begin
  if not (_may_enter_limits() or lawyer) then return refuse('sis.limit.decide', 'Student Services or the district''s counsel confirms a limit.', p_id::text); end if;
  select * into l from student_limits where id = p_id and status <> 'Retired' for update;
  if not found or p_decision is null or p_decision not in ('Confirmed', 'Retired') then return jsonb_build_object('allowed', false, 'reason', 'That limit is not on the list.'); end if;
  if p_decision = 'Retired' then
    if l.status = 'Confirmed' and coalesce(l.retire_by, me) = me then
      update student_limits set retire_by = me where id = p_id;
      perform write_audit('sis.limit.decide', 'Allowed', 'Asked to take out: ' || _limit_words(l));
      return jsonb_build_object('allowed', true, 'status', 'Confirmed', 'note', 'Someone else agrees before it comes out. Until then it stays in force.');
    end if;
    update student_limits set status = 'Retired', retire_by = me where id = p_id;
    perform write_audit('sis.limit.decide', 'Allowed', 'Taken out: ' || _limit_words(l));
    return jsonb_build_object('allowed', true, 'status', 'Retired', 'note', 'It is off the list.');
  end if;
  if l.status = 'Confirmed' then
    update student_limits set retire_by = null where id = p_id;
    return jsonb_build_object('allowed', true, 'status', 'Confirmed', 'note', 'It stays in force.');
  end if;
  if l.entered_by = me then return refuse('sis.limit.decide', 'You entered this one. Someone else confirms it.', p_id::text); end if;
  if l.source = 'Law' and not lawyer and length(coalesce(trim(p_counsel), '')) < 5 then
    return jsonb_build_object('allowed', false, 'reason', 'This one comes from the law. Say who in counsel confirmed it, when, and where their answer is kept.'); end if;
  update student_limits set status = 'Confirmed', confirmed_by = me, confirmed_at = now(), retire_by = null,
      counsel = coalesce(nullif(left(trim(p_counsel), 300), ''), case when lawyer then format('%s, %s', (select full_name from people where id = me), _access_today()) end)
   where id = p_id;
  perform write_audit('sis.limit.decide', 'Allowed', 'Confirmed: ' || _limit_words(l));
  return jsonb_build_object('allowed', true, 'status', 'Confirmed', 'note', 'It is in force now.');
end $$;

-- ================================================================== who reached a count
create function _year_start() returns date language sql stable security definer set search_path = public as $$
  select coalesce((select starts_on from school_years where status = 'Current'), _access_today() - 365)
$$;
-- The official record, as _daily_code reads it, for many students at once: the office's entry, or else the official period
create function _unexcused_days(p_students uuid[], p_from date) returns table (student uuid, day date)
language sql stable security definer set search_path = public as $$
  select a.student, a.day from attendance a join attendance_codes k on k.code = a.code and k.kind = 'absent' and not k.excused
   where a.class is null and a.student = any (p_students) and a.day >= p_from
  union
  select a.student, a.day from attendance a join classes c on c.id = a.class and c.period = nullif(_setting('sis_attendance_official_period') #>> '{}', '')
    join attendance_codes k on k.code = a.code and k.kind = 'absent' and not k.excused
   where a.student = any (p_students) and a.day >= p_from
     and not exists (select 1 from attendance o where o.student = a.student and o.day = a.day and o.class is null)
$$;
-- Each confirmed count a student reached this school year, the day it was reached, and the day the step it asks for was done
create function _marks_reached(p_students uuid[]) returns table (student uuid, limit_id uuid, words text, step text, reached_on date, due_on date, answered_on date)
language sql stable security definer set search_path = public as $$
  with d as (select * from _unexcused_days(p_students, _year_start())),
       m as (select * from student_limits l where l.area = 'attendance' and l.kind = 'mark' and l.status = 'Confirmed'),
       w as (select d.student, m.id, d.day, lag(d.day, m.absences - 1) over (partition by d.student, m.id order by d.day) as first_ from d cross join m),
       r as (select w.student, m.id, m.step, m.due_days, m.day_kind, min(w.day) as reached from w join m on m.id = w.id
              where w.first_ is not null and (m.within_days is null or w.first_ > w.day - m.within_days) group by w.student, m.id, m.step, m.due_days, m.day_kind)
  select r.student, r.id, (select _limit_words(l) from student_limits l where l.id = r.id), r.step, r.reached,
         case when r.due_days is null then null when r.due_days = 0 then r.reached when r.day_kind = 'calendar' then r.reached + r.due_days
              else _add_school_days(r.reached, r.due_days, null) end,
         (select min(s.done_on) from attendance_steps s join attendance_follow_ups f on f.id = s.follow_up where f.student = r.student and s.kind = r.step and s.done_on >= r.reached)
    from r
$$;

-- Adults a letter may go to: verified, and allowed to receive information after every court order is read (0073)
create function _letter_adults(p_student uuid) returns table (guardian uuid, full_name text, relationship text, language text, confidential boolean)
language sql stable security definer set search_path = public as $$
  select g.id, g.full_name, sg.relationship, g.language,
         sg.address_confidential or exists (select 1 from court_orders o where o.student = p_student and o.review_status <> 'superseded' and g.id = any (o.redact_address_of))
    from student_guardians sg join guardians g on g.id = sg.guardian
   where sg.student = p_student and sg.active and sg.identity_verified
     and coalesce((_parent_permissions(p_student, g.id) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false)
     and not exists (select 1 from student_restricted_contacts c where c.student = p_student and c.active and lower(c.email) = lower(g.email))
   order by sg.is_primary desc, g.full_name
$$;

create function _open_follow_up(p_student uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  select id into id_ from attendance_follow_ups where student = p_student and status = 'Open';
  if id_ is null then
    insert into attendance_follow_ups (student, opened_by, opened_on, owner) values (p_student, current_person_id(), _access_today(), current_person_id())
      on conflict (org_id, student) where status = 'Open' do update set status = 'Open' returning id into id_;
  end if;
  return id_;
end $$;
create function _add_attendance_step(p_follow_up uuid, p_kind text, p_on date, p_note text, p_letter uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare id_ uuid;
begin
  insert into attendance_steps (follow_up, kind, letter, done_on, note_enc, done_by)
    values (p_follow_up, p_kind, p_letter, p_on, sis_encrypt(nullif(trim(p_note), '')), current_person_id()) returning id into id_;
  return id_;
end $$;

-- ================================================================== the steps
create function record_attendance_step(p_student uuid, p_kind text, p_on date, p_note text, p_next_step text default null, p_next_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f uuid; no text;
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.step', 'Attendance follow-up for that student isn''t part of your role.', p_student::text); end if;
  if p_kind is null or p_kind not in ('Notice', 'Call', 'Meeting', 'Prevention plan', 'Referral review', 'Other') then return jsonb_build_object('allowed', false, 'reason', 'Choose what was done.'); end if;
  if p_on is null or p_on > _access_today() or p_on < _year_start() then return jsonb_build_object('allowed', false, 'reason', 'Give the day it was done, this school year and not in the future.'); end if;
  if length(coalesce(trim(p_note), '')) < 5 then return jsonb_build_object('allowed', false, 'reason', case when p_kind = 'Prevention plan' then 'Write what was agreed: what the school does, what the family does, and how you will know it worked.' else 'Say what happened, in a sentence.' end); end if;
  if p_next_on is not null and p_next_on < _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The next step can''t be in the past.'); end if;
  if p_next_on is not null and nullif(trim(p_next_step), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say what the next step is.'); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  f := _open_follow_up(p_student);
  perform _add_attendance_step(f, p_kind, p_on, p_note);
  update attendance_follow_ups set next_step = nullif(left(trim(p_next_step), 160), ''), next_on = p_next_on, owner = current_person_id() where id = f;
  perform write_audit('sis.attendance.step', 'Allowed', format('%s %s', p_student, p_kind));
  return jsonb_build_object('allowed', true, 'follow_up', f);
end $$;

create function close_attendance_follow_up(p_student uuid, p_outcome text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f attendance_follow_ups;
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.close', 'Attendance follow-up for that student isn''t part of your role.', p_student::text); end if;
  select * into f from attendance_follow_ups where student = p_student and status = 'Open' for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Nothing is open for that student.'); end if;
  if p_outcome is null or p_outcome not in ('Attendance improved', 'Absences were excused', 'Left the district', 'Referred by the district', 'Other') then return jsonb_build_object('allowed', false, 'reason', 'Choose how it ended.'); end if;
  if exists (select 1 from _marks_reached(array[p_student]) m where m.answered_on is null) then
    return jsonb_build_object('allowed', false, 'reason', 'A count this student reached has no step recorded yet. Record it first.'); end if;
  if exists (select 1 from attendance_letters where follow_up = f.id and status in ('Draft', 'Approved')) then
    return jsonb_build_object('allowed', false, 'reason', 'A letter is still a draft or not delivered. Finish it or withdraw it first.'); end if;
  if exists (select 1 from attendance_packets where follow_up = f.id and status = 'Reviewed') then
    return jsonb_build_object('allowed', false, 'reason', 'A reviewed referral file has no answer yet. Record what the district decided first.'); end if;
  -- a file nobody reviewed goes no further
  update attendance_packets set status = 'Not filed', result_on = _access_today(), result_by = current_person_id() where follow_up = f.id and status = 'Draft';
  update attendance_follow_ups set status = 'Closed', outcome = p_outcome, closed_by = current_person_id(), closed_on = _access_today(), next_step = null, next_on = null where id = f.id;
  perform write_audit('sis.attendance.close', 'Allowed', format('%s %s', p_student, p_outcome));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== letters
create function save_attendance_template(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid := _str(p, 'id')::uuid; bad text; lang text := lower(coalesce(_str(p, 'language'), 'en')); lawyer text := _str(p, 'counsel'); t attendance_templates; reworded boolean := false;
begin
  if not _may_enter_limits() then return refuse('sis.attendance.template', 'Student Services writes the district''s letters.', p ->> 'name'); end if;
  if p ->> 'active' = 'false' and id_ is not null then
    update attendance_templates set active = false, saved_by = current_person_id(), saved_at = now() where id = id_;
    return jsonb_build_object('allowed', found, 'reason', case when not found then 'That letter is not on the list.' end);
  end if;
  if _str(p, 'name') is null or _str(p, 'title') is null or length(coalesce(_str(p, 'body'), '')) < 20 or lang !~ '^[a-z]{2}$' then
    return jsonb_build_object('allowed', false, 'reason', 'A letter needs a name, a title, its wording and a two-letter language such as en or es.'); end if;
  select string_agg(distinct m[1], ', ') into bad from regexp_matches(p ->> 'title' || ' ' || (p ->> 'body'), '\{([^}]*)\}', 'g') m
   where m[1] not in ('student', 'grade', 'campus', 'parent', 'date', 'absences', 'days', 'district');
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', format('These blanks aren''t known: %s. Use {parent}, {student}, {grade}, {campus}, {district}, {date}, {absences} and {days}.', bad)); end if;
  if id_ is null then select id into id_ from attendance_templates where active and lower(name) = lower(_str(p, 'name')) and language = lang; end if;
  if id_ is null then
    insert into attendance_templates (name, language, title, body, basis, counsel, saved_by) values (_str(p, 'name'), lang, _str(p, 'title'), trim(p ->> 'body'), _str(p, 'basis'), lawyer, current_person_id()) returning id into id_;
  else
    -- counsel's answer was about the old words, so new words start without one
    select * into t from attendance_templates where id = id_ and active for update;
    if lawyer = t.counsel and (t.title, t.body) is distinct from (_str(p, 'title'), trim(p ->> 'body')) then lawyer := null; reworded := true; end if;
    update attendance_templates set name = _str(p, 'name'), language = lang, title = _str(p, 'title'), body = trim(p ->> 'body'), basis = _str(p, 'basis'), counsel = lawyer, saved_by = current_person_id(), saved_at = now()
     where id = id_ and active;
    if not found then return jsonb_build_object('allowed', false, 'reason', 'That letter is not on the list.'); end if;
  end if;
  perform write_audit('sis.attendance.template', 'Allowed', _str(p, 'name'));
  return jsonb_build_object('allowed', true, 'id', id_, 'note', case when reworded then 'Saved. Counsel read the old words, so that answer came off. Until counsel has read the new ones, each letter says UNVERIFIED — LEGAL REVIEW REQUIRED to the person approving it.' when lawyer is null then 'Saved. Until counsel has read the wording, each letter says UNVERIFIED — LEGAL REVIEW REQUIRED to the person approving it.' else 'Saved.' end);
exception when unique_violation then return jsonb_build_object('allowed', false, 'reason', 'Another letter already has that name and language.');
end $$;

create function draft_attendance_letter(p_student uuid, p_guardian uuid, p_template uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t attendance_templates; s students; g record; f uuid; id_ uuid; no text; blanks jsonb; days date[];
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.letter', 'Letters for that student aren''t part of your role.', p_student::text); end if;
  select * into t from attendance_templates where id = p_template and active;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Choose one of the district''s letters. Student Services writes them.'); end if;
  select * into g from _letter_adults(p_student) a where a.guardian = p_guardian;
  if not found then return refuse('sis.attendance.letter', 'That adult can''t receive this student''s information: they aren''t verified, or a court order or restriction says so.', p_student::text); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  select * into s from students where id = p_student;
  select array_agg(u.day order by u.day) into days from _unexcused_days(array[p_student], _year_start()) u;
  blanks := jsonb_build_object('student', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', (select name from records where id = s.campus), 'parent', g.full_name,
    'date', to_char(_access_today(), case when t.language = 'es' then 'DD/MM/YYYY' else 'FMMonth FMDD, YYYY' end), 'absences', coalesce(cardinality(days), 0),
    'days', (select string_agg(to_char(d, case when t.language = 'es' then 'DD/MM/YYYY' else 'FMMon FMDD, YYYY' end), '; ' order by d) from unnest(days) d),
    'district', (select name from organizations where id = current_org()));
  f := _open_follow_up(p_student);
  insert into attendance_letters (follow_up, student, guardian, template, title, language, body_enc, unverified, drafted_by)
    values (f, p_student, p_guardian, t.id, _fill(t.title, blanks), t.language, sis_encrypt(_fill(t.body, blanks)), t.counsel is null, current_person_id()) returning id into id_;
  perform write_audit('sis.attendance.letter', 'Allowed', format('drafted %s', id_));
  return jsonb_build_object('allowed', true, 'id', id_, 'note', 'Drafted. Read it, then someone else approves it.');
end $$;

create function _letter_staff(p_letter uuid, p_cap text) returns attendance_letters language plpgsql stable security definer set search_path = public as $$
declare l attendance_letters;
begin
  select * into l from attendance_letters where id = p_letter;
  if l.id is null or not _student_staff(l.student, p_cap) then return null; end if;
  return l;
end $$;

-- One letter, whole, to read, edit or print. Opening it is logged. A confidential address is never printed.
create function attendance_letter(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l attendance_letters := _letter_staff(p_id, 'sis.attendance.manage'); a record; me uuid := current_person_id();
begin
  if l.id is null then return refuse('sis.attendance.letter.open', 'That letter isn''t yours to open.', p_id::text); end if;
  select * into a from _letter_adults(l.student) x where x.guardian = l.guardian;
  return jsonb_build_object('allowed', true, 'id', l.id, 'status', l.status, 'title', l.title, 'language', l.language, 'body', sis_open(l.body_enc, l.student, 'attendance_letters.body_enc', 'sis.attendance.manage'),
    'unverified', l.unverified, 'student', (select first_name || ' ' || last_name from students where id = l.student), 'campus', (select r.name from students s join records r on r.id = s.campus where s.id = l.student),
    'district', (select name from organizations where id = current_org()), 'parent', (select full_name from guardians where id = l.guardian),
    'may_receive', a.guardian is not null,
    'address', case when a.guardian is not null and not a.confidential then (select nullif(trim(address), '') from guardians where id = l.guardian) end,
    'address_note', case when a.guardian is null then 'This adult may no longer receive this student''s information. Don''t send it.'
                         when a.confidential then 'This address is confidential by court order, so it is not shown or printed. Ask whoever handles court orders at the campus how to deliver it.'
                         when (select nullif(trim(address), '') from guardians where id = l.guardian) is null then 'No address on file.' end,
    'drafted_by', (select full_name from people where id = l.drafted_by), 'drafted_at', l.drafted_at, 'approved_by', (select full_name from people where id = l.approved_by), 'approved_at', l.approved_at,
    'sent_back', sis_open(l.sent_back_enc, l.student, 'attendance_letters.sent_back_enc', 'sis.attendance.manage'), 'delivered_on', l.delivered_on, 'delivered_how', l.delivered_how, 'emailed_at', l.emailed_at, 'mine', l.drafted_by = me,
    'can_edit', l.status = 'Draft', 'can_approve', l.status = 'Draft' and l.drafted_by <> me and has_capability(me, 'sis.attendance.letters'),
    'email_on', coalesce((_setting('attendance_letter_email_on') #>> '{}')::boolean, false));
end $$;

create function save_attendance_letter(p_id uuid, p_title text, p_body text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l attendance_letters := _letter_staff(p_id, 'sis.attendance.manage'); no text;
begin
  if l.id is null then return refuse('sis.attendance.letter', 'That letter isn''t yours to change.', p_id::text); end if;
  if l.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It was already approved. Withdraw it and draft another to change the words.'); end if;
  if nullif(trim(p_title), '') is null or length(coalesce(trim(p_body), '')) < 20 then return jsonb_build_object('allowed', false, 'reason', 'A letter needs a title and its wording.'); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  -- whoever writes the last words can't be the one who approves them, and words counsel didn't read say so again
  update attendance_letters set unverified = unverified or title <> left(trim(p_title), 200) or extensions.pgp_sym_decrypt(body_enc, _sis_key()) <> trim(p_body),
      title = left(trim(p_title), 200), body_enc = sis_encrypt(trim(p_body)), drafted_by = current_person_id(), drafted_at = now(), sent_back_enc = null where id = p_id;
  perform write_audit('sis.attendance.letter', 'Allowed', format('edited %s', p_id));
  return jsonb_build_object('allowed', true);
end $$;

-- p_decision: Approved, Sent back or Withdrawn
create function decide_attendance_letter(p_id uuid, p_decision text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l attendance_letters := _letter_staff(p_id, 'sis.attendance.manage'); me uuid := current_person_id(); no text;
begin
  if l.id is null then return refuse('sis.attendance.letter.decide', 'That letter isn''t yours to decide.', p_id::text); end if;
  select * into l from attendance_letters where id = p_id for update;
  if p_decision = 'Withdrawn' then
    if l.status not in ('Draft', 'Approved') then return jsonb_build_object('allowed', false, 'reason', 'It was already delivered or withdrawn.'); end if;
    update attendance_letters set status = 'Withdrawn' where id = p_id;
    perform write_audit('sis.attendance.letter.decide', 'Allowed', format('withdrew %s', p_id));
    return jsonb_build_object('allowed', true);
  end if;
  if not has_capability(me, 'sis.attendance.letters') then return refuse('sis.attendance.letter.decide', 'A campus administrator or Student Services approves a letter.', p_id::text); end if;
  if l.drafted_by = me then return refuse('sis.attendance.letter.decide', 'You wrote this one. Someone else approves it.', p_id::text); end if;
  if l.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It isn''t a draft any more.'); end if;
  if p_decision = 'Sent back' then
    if nullif(trim(p_note), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say what to change.'); end if;
    no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
    update attendance_letters set sent_back_enc = sis_encrypt(left(trim(p_note), 300)) where id = p_id;
    perform write_audit('sis.attendance.letter.decide', 'Allowed', format('sent back %s', p_id));
    return jsonb_build_object('allowed', true);
  end if;
  if p_decision is distinct from 'Approved' then return jsonb_build_object('allowed', false, 'reason', 'Approve it, send it back, or withdraw it.'); end if;
  if not exists (select 1 from _letter_adults(l.student) a where a.guardian = l.guardian) then
    return refuse('sis.attendance.letter.decide', 'That adult can''t receive this student''s information now. Withdraw the letter.', p_id::text); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  update attendance_letters set status = 'Approved', approved_by = me, approved_at = now(), sent_back_enc = null,
      sha256 = encode(sha256(convert_to(title || E'\n' || extensions.pgp_sym_decrypt(body_enc, _sis_key()), 'UTF8')), 'hex') where id = p_id;
  perform write_audit('sis.attendance.letter.decide', 'Allowed', format('approved %s', p_id));
  return jsonb_build_object('allowed', true, 'note', 'Approved. Print it, then record how and when it was delivered.');
end $$;

create function record_letter_delivery(p_id uuid, p_how text, p_on date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l attendance_letters := _letter_staff(p_id, 'sis.attendance.manage'); d date := coalesce(p_on, _access_today());
begin
  if l.id is null then return refuse('sis.attendance.letter.deliver', 'That letter isn''t yours to deliver.', p_id::text); end if;
  select * into l from attendance_letters where id = p_id for update;
  if l.status <> 'Approved' then return jsonb_build_object('allowed', false, 'reason', case when l.status = 'Delivered' then 'Its delivery is already recorded.' else 'Someone approves the letter before it goes out.' end); end if;
  if p_how is null or p_how not in ('Handed to the parent', 'Mail', 'Certified mail', 'Sent home with the student') then return jsonb_build_object('allowed', false, 'reason', 'Choose how it was delivered.'); end if;
  if d > _access_today() or d < (l.approved_at at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'It went out on or after the day it was approved, and not in the future.'); end if;
  if not exists (select 1 from _letter_adults(l.student) a where a.guardian = l.guardian) then
    return refuse('sis.attendance.letter.deliver', 'That adult can''t receive this student''s information now. Withdraw the letter.', p_id::text); end if;
  update attendance_letters set status = 'Delivered', delivered_on = d, delivered_how = p_how, delivered_by = current_person_id() where id = p_id;
  perform _add_attendance_step(l.follow_up, 'Notice', d, format('Letter "%s": %s', l.title, lower(p_how)), l.id);
  perform write_audit('sis.attendance.letter.deliver', 'Allowed', format('%s %s', p_id, p_how));
  return jsonb_build_object('allowed', true, 'note', 'Recorded, and added to what was done for this student.');
end $$;

-- The email says only that a letter is waiting. It names no student. The letter itself is read after signing in.
create function email_attendance_letter(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l attendance_letters := _letter_staff(p_id, 'sis.attendance.manage'); g record; site text; queued uuid;
begin
  if l.id is null then return refuse('sis.attendance.letter.email', 'That letter isn''t yours to send.', p_id::text); end if;
  if not coalesce((_setting('attendance_letter_email_on') #>> '{}')::boolean, false) then
    return refuse('sis.attendance.letter.email', 'Emailing parents about attendance letters is off. Student Services turns it on in Settings › Attendance.', p_id::text); end if;
  select * into l from attendance_letters where id = p_id for update;
  if l.status not in ('Approved', 'Delivered') or l.emailed_at is not null then return jsonb_build_object('allowed', false, 'reason', case when l.emailed_at is not null then 'That email already went.' else 'Someone approves the letter before it goes out.' end); end if;
  select y.* into g from _letter_adults(l.student) a join guardians y on y.id = a.guardian where a.guardian = l.guardian;
  if not found then return refuse('sis.attendance.letter.email', 'That adult can''t receive this student''s information now. Withdraw the letter.', p_id::text); end if;
  site := rtrim(coalesce(nullif(_setting('portal_base_url') #>> '{}', ''), 'https://app.k12stack.org'), '/') || '/#/family';
  queued := _queue_email('family:attendance_letter', null, g.email, g.full_name,
    case when g.language = 'es' then 'Una carta de la escuela sobre la asistencia' else 'A letter from the school about attendance' end,
    case when g.language = 'es' then 'La escuela tiene una carta para usted sobre la asistencia de un estudiante a su cargo. Inicie sesión y abra Asistencia para leerla.'
         else 'The school has a letter for you about the attendance of a student in your care. Sign in and open Attendance to read it.' end,
    site, case when g.language = 'es' then 'Abrir K12 Stack' else 'Open K12 Stack' end);
  if queued is null then return jsonb_build_object('allowed', false, 'reason', 'There is no email address on file that works. Print the letter instead.'); end if;
  update attendance_letters set emailed_at = now(), status = 'Delivered', delivered_on = coalesce(delivered_on, _access_today()), delivered_how = coalesce(delivered_how, 'Email'), delivered_by = coalesce(delivered_by, current_person_id()) where id = p_id;
  if l.status = 'Approved' then perform _add_attendance_step(l.follow_up, 'Notice', _access_today(), format('Letter "%s": email', l.title), l.id); end if;
  perform write_audit('sis.attendance.letter.email', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'note', 'The email is on its way. It names no student.');
end $$;

-- ================================================================== the referral file
create function _packet_content(p_packet uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('student', s.first_name || ' ' || s.last_name, 'student_number', s.local_id, 'grade', s.grade, 'campus', (select name from records where id = s.campus), 'as_of', _access_today(),
    'absences', (select coalesce(jsonb_agg(u.day order by u.day), '[]') from _unexcused_days(array[s.id], _year_start()) u),
    'counts', (select coalesce(jsonb_agg(jsonb_build_object('words', m.words, 'reached_on', m.reached_on, 'answered_on', m.answered_on, 'basis', (select basis from student_limits l where l.id = m.limit_id)) order by m.reached_on), '[]') from _marks_reached(array[s.id]) m),
    'steps', (select coalesce(jsonb_agg(jsonb_build_object('kind', x.kind, 'on', x.done_on, 'by', (select full_name from people where id = x.done_by),
        'note', extensions.pgp_sym_decrypt(x.note_enc, _sis_key())) order by x.done_on, x.created_at), '[]') from attendance_steps x where x.follow_up = p.follow_up),
    'letters', (select coalesce(jsonb_agg(jsonb_build_object('title', l.title, 'to', (select full_name from guardians where id = l.guardian), 'approved_on', l.approved_at::date, 'delivered_on', l.delivered_on, 'how', l.delivered_how, 'sha256', l.sha256) order by l.approved_at), '[]')
        from attendance_letters l where l.follow_up = p.follow_up and l.status = 'Delivered'),
    'papers', (select coalesce(jsonb_agg(jsonb_build_object('limit', q.id, 'label', q.label, 'basis', q.basis, 'dated', y.dated, 'kept_at', y.kept_at) order by q.label), '[]')
        from student_limits q left join attendance_packet_papers y on y.limit_id = q.id and y.packet = p.id where q.area = 'attendance' and q.kind = 'paper' and (q.status = 'Confirmed' or y.id is not null)))
    from attendance_packets p join students s on s.id = p.student where p.id = p_packet
$$;
create function _packet_staff(p_packet uuid) returns attendance_packets language plpgsql stable security definer set search_path = public as $$
declare p attendance_packets;
begin
  select * into p from attendance_packets where id = p_packet;
  if p.id is null or not _student_staff(p.student, 'sis.attendance.manage') then return null; end if;
  return p;
end $$;

create function prepare_attendance_packet(p_student uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f uuid; id_ uuid;
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.packet', 'A referral file for that student isn''t part of your role.', p_student::text); end if;
  select id into f from attendance_follow_ups where student = p_student and status = 'Open';
  if f is null or not exists (select 1 from attendance_steps where follow_up = f) then return jsonb_build_object('allowed', false, 'reason', 'Record what was tried first. A file with no steps in it has nothing to show.'); end if;
  select id into id_ from attendance_packets where follow_up = f and status in ('Draft', 'Reviewed');
  if id_ is null then insert into attendance_packets (follow_up, student, prepared_by) values (f, p_student, current_person_id()) returning id into id_; end if;
  perform write_audit('sis.attendance.packet', 'Allowed', format('prepared %s', id_));
  return jsonb_build_object('allowed', true, 'id', id_, 'note', 'Put together. Someone else reads it. K12 Stack never files it.');
end $$;

create function attendance_packet(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p attendance_packets := _packet_staff(p_id); me uuid := current_person_id();
begin
  if p.id is null then return refuse('sis.attendance.packet.open', 'That file isn''t yours to open.', p_id::text); end if;
  insert into sensitive_access_log (person, student, action, field) values (me, p.student, 'decrypt', 'attendance_packets.content_enc');
  return jsonb_build_object('allowed', true, 'id', p.id, 'status', p.status, 'prepared_by', (select full_name from people where id = p.prepared_by), 'prepared_at', p.prepared_at,
    'reviewed_by', (select full_name from people where id = p.reviewed_by), 'reviewed_at', p.reviewed_at, 'result_on', p.result_on, 'result_note', sis_open(p.result_note_enc, p.student, 'attendance_packets.result_note_enc', 'sis.attendance.manage'), 'sha256', p.sha256,
    'mine', p.prepared_by = me, 'can_review', p.status = 'Draft' and p.prepared_by <> me and has_capability(me, 'sis.attendance.letters'),
    'content', case when p.content_enc is null then _packet_content(p.id) else extensions.pgp_sym_decrypt(p.content_enc, _sis_key())::jsonb end,
    'warning', 'What a referral must contain, who may make one and by when are in Tex. Educ. Code ch. 25 and Tex. Fam. Code ch. 65: UNVERIFIED — LEGAL REVIEW REQUIRED. K12 Stack does not file this. A person does, after counsel or the campus agrees.');
end $$;

create function add_packet_paper(p_packet uuid, p_limit uuid, p_dated date, p_kept_at text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p attendance_packets := _packet_staff(p_packet);
begin
  if p.id is null then return refuse('sis.attendance.packet', 'That file isn''t yours to change.', p_packet::text); end if;
  if p.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It was already reviewed.'); end if;
  if not exists (select 1 from student_limits where id = p_limit and area = 'attendance' and kind = 'paper' and status = 'Confirmed') then return jsonb_build_object('allowed', false, 'reason', 'Choose a paper from the district''s list.'); end if;
  if p_dated is null or p_dated > _access_today() or length(coalesce(trim(p_kept_at), '')) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Give the day on the paper and where it is kept.'); end if;
  insert into attendance_packet_papers (packet, limit_id, dated, kept_at, added_by) values (p_packet, p_limit, p_dated, left(trim(p_kept_at), 200), current_person_id())
    on conflict (org_id, packet, limit_id) do update set dated = excluded.dated, kept_at = excluded.kept_at, added_by = excluded.added_by, added_at = now();
  return jsonb_build_object('allowed', true);
end $$;

create function review_attendance_packet(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p attendance_packets := _packet_staff(p_id); c jsonb; missing text; no text;
begin
  if p.id is null or not has_capability(current_person_id(), 'sis.attendance.letters') then return refuse('sis.attendance.packet.review', 'A campus administrator or Student Services reviews a referral file.', p_id::text); end if;
  select * into p from attendance_packets where id = p_id for update;
  if p.prepared_by = current_person_id() then return refuse('sis.attendance.packet.review', 'You put this one together. Someone else reviews it.', p_id::text); end if;
  if p.status <> 'Draft' then return jsonb_build_object('allowed', false, 'reason', 'It was already reviewed.'); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  c := _packet_content(p_id);
  select string_agg(x ->> 'label', '; ') into missing from jsonb_array_elements(c -> 'papers') x where x ->> 'kept_at' is null;
  if missing is not null then return jsonb_build_object('allowed', false, 'reason', format('Still missing from the file: %s.', missing)); end if;
  -- from here on it is what the reviewer read, whatever changes later
  update attendance_packets set status = 'Reviewed', reviewed_by = current_person_id(), reviewed_at = now(), content_enc = sis_encrypt(c::text), sha256 = encode(sha256(convert_to(c::text, 'UTF8')), 'hex') where id = p_id;
  perform write_audit('sis.attendance.packet.review', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true, 'note', 'Reviewed and sealed. If the district decides to file it, a person does that outside K12 Stack and records it here.');
end $$;

create function record_packet_result(p_id uuid, p_filed boolean, p_on date, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p attendance_packets := _packet_staff(p_id); no text;
begin
  if p.id is null or not has_capability(current_person_id(), 'sis.attendance.letters') then return refuse('sis.attendance.packet.result', 'A campus administrator or Student Services records what happened to a referral file.', p_id::text); end if;
  if p.status <> 'Reviewed' then return jsonb_build_object('allowed', false, 'reason', case when p.status = 'Draft' then 'Someone reviews the file first.' else 'What happened to it is already recorded.' end); end if;
  if p_filed is null or p_on is null or p_on > _access_today() or p_on < (p.reviewed_at at time zone _tz())::date or length(coalesce(trim(p_note), '')) < 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Give the day, on or after the review, and who filed it and where, or why it wasn''t filed.'); end if;
  no := _no_sis_key(); if no is not null then return jsonb_build_object('allowed', false, 'reason', no); end if;
  update attendance_packets set status = case when p_filed then 'Filed by a person' else 'Not filed' end, result_on = p_on, result_note_enc = sis_encrypt(left(trim(p_note), 300)), result_by = current_person_id() where id = p_id;
  perform _add_attendance_step(p.follow_up, 'Referral review', p_on, case when p_filed then 'Filed by a person: ' else 'Not filed: ' end || trim(p_note));
  perform write_audit('sis.attendance.packet.result', 'Allowed', format('%s %s', p_id, case when p_filed then 'filed by a person' else 'not filed' end));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== the screens
create function attendance_follow_up() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; kids uuid[]; today date := _access_today();
begin
  if not has_capability(me, 'sis.attendance.manage') then return jsonb_build_object('allowed', false, 'reason', 'The campus attendance office works this list.'); end if;
  scope := student_campus_scope(me);
  select array_agg(id) into kids from students where status = 'enrolled' and campus = any (scope);
  return jsonb_build_object('allowed', true, 'today', today, 'can_rules', _may_enter_limits(), 'can_approve', has_capability(me, 'sis.attendance.letters'),
    'email_on', coalesce((_setting('attendance_letter_email_on') #>> '{}')::boolean, false), 'school_year_from', _year_start(),
    'limits', _limits_json('attendance'), 'in_force', (select count(*) from student_limits where area = 'attendance' and kind = 'mark' and status = 'Confirmed'),
    'templates', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'language', t.language, 'title', t.title, 'body', t.body, 'basis', t.basis, 'counsel', t.counsel) order by t.name, t.language), '[]') from attendance_templates t where t.active),
    'students', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'name', s.last_name || ', ' || s.first_name) order by s.last_name, s.first_name), '[]') from students s where s.id = any (kids)),
    'list', (with m as (select * from _marks_reached(kids)),
                  n as (select student, count(*) n, max(day) last from _unexcused_days(kids, _year_start()) group by student),
                  f as (select * from attendance_follow_ups where status = 'Open' and student = any (kids)),
                  who as (select student from m where m.answered_on is null union select student from f)
             select coalesce(jsonb_agg(jsonb_build_object('student', s.id, 'name', s.last_name || ', ' || s.first_name, 'grade', s.grade, 'campus', (select name from records where id = s.campus),
                 'unexcused', coalesce(n.n, 0), 'last', n.last, 'started', f.id is not null, 'owner', (select full_name from people where id = f.owner),
                 'reached', (select coalesce(jsonb_agg(jsonb_build_object('words', m.words, 'step', m.step, 'on', m.reached_on, 'due', m.due_on, 'answered_on', m.answered_on) order by m.reached_on), '[]') from m where m.student = s.id),
                 'done', (select coalesce(jsonb_agg(jsonb_build_object('kind', x.kind, 'on', x.done_on, 'by', (select full_name from people where id = x.done_by)) order by x.done_on desc, x.created_at desc), '[]') from attendance_steps x where x.follow_up = f.id),
                 'next', coalesce(nx.step, f.next_step), 'next_on', coalesce(nx.due_on, f.next_on), 'late', coalesce(least(nx.due_on, f.next_on) < today, false))
               order by coalesce(least(nx.due_on, f.next_on), 'infinity'::date), (nx.step is null), s.last_name, s.first_name), '[]')
               from who join students s on s.id = who.student left join n on n.student = s.id left join f on f.student = s.id
               left join lateral (select m.step, m.due_on from m where m.student = s.id and m.answered_on is null order by m.due_on nulls last, m.reached_on limit 1) nx on true),
    'letters', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'student', s.first_name || ' ' || s.last_name, 'to', (select full_name from guardians where id = l.guardian), 'status', case when l.sent_back_enc is not null then 'Sent back' else l.status end,
                 'by', (select full_name from people where id = l.drafted_by), 'mine', l.drafted_by = me, 'on', coalesce(l.approved_at, l.drafted_at)) order by l.drafted_at), '[]')
                 from attendance_letters l join students s on s.id = l.student where l.status in ('Draft', 'Approved') and l.student = any (kids)),
    'packets', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'student', s.first_name || ' ' || s.last_name, 'status', p.status, 'by', (select full_name from people where id = p.prepared_by), 'mine', p.prepared_by = me, 'on', p.prepared_at) order by p.prepared_at), '[]')
                 from attendance_packets p join students s on s.id = p.student where p.status in ('Draft', 'Reviewed') and p.student = any (kids)));
end $$;

create function attendance_follow_up_student(p_student uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s students;
begin
  if not _student_staff(p_student, 'sis.attendance.manage') then return refuse('sis.attendance.follow_up.open', 'Attendance follow-up for that student isn''t part of your role.', p_student::text); end if;
  select * into s from students where id = p_student;
  return jsonb_build_object('allowed', true, 'student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'campus', (select name from records where id = s.campus),
    'open', exists (select 1 from attendance_follow_ups where student = s.id and status = 'Open'),
    'absences', (select coalesce(jsonb_agg(u.day order by u.day desc), '[]') from _unexcused_days(array[s.id], _year_start()) u),
    'reached', (select coalesce(jsonb_agg(jsonb_build_object('words', m.words, 'step', m.step, 'on', m.reached_on, 'due', m.due_on, 'answered_on', m.answered_on) order by m.reached_on), '[]') from _marks_reached(array[s.id]) m),
    'steps', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'on', x.done_on, 'by', (select full_name from people where id = x.done_by), 'closed', f.status = 'Closed',
        'note', sis_open(x.note_enc, s.id, 'attendance_steps.note_enc', 'sis.attendance.manage')) order by x.done_on desc, x.created_at desc), '[]') from attendance_steps x join attendance_follow_ups f on f.id = x.follow_up where f.student = s.id),
    'letters', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'to', (select full_name from guardians where id = l.guardian), 'status', case when l.sent_back_enc is not null then 'Sent back' else l.status end, 'delivered_on', l.delivered_on, 'how', l.delivered_how) order by l.drafted_at desc), '[]')
        from attendance_letters l where l.student = s.id),
    'packets', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'status', p.status, 'on', p.prepared_at) order by p.prepared_at desc), '[]') from attendance_packets p where p.student = s.id),
    'adults', (select coalesce(jsonb_agg(jsonb_build_object('id', a.guardian, 'name', a.full_name, 'relationship', replace(a.relationship, '_', ' '), 'language', a.language, 'confidential', a.confidential)), '[]') from _letter_adults(s.id) a),
    'templates', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'name', t.name, 'language', t.language) order by t.name, t.language), '[]') from attendance_templates t where t.active),
    'no_adults', case when not exists (select 1 from _letter_adults(s.id)) then 'No adult on file may receive this student''s information. The student may be 18, no adult may be verified, or a court order may say so. Ask Student Services.' end);
end $$;

-- What a parent sees gains the letters addressed to that parent and nobody else
do $$ begin
  perform pg_temp.swap('family_attendance(uuid)', $x$from absence_notes where student = p_student and created_at > now() - interval '120 days'));$x$,
    $x$from absence_notes where student = p_student and created_at > now() - interval '120 days'),
    'letters', (select coalesce(jsonb_agg(jsonb_build_object('title', l.title, 'on', l.delivered_on, 'body', extensions.pgp_sym_decrypt(l.body_enc, _sis_key())) order by l.delivered_on desc), '[]')
                  from attendance_letters l where l.student = p_student and l.guardian = current_guardian_id() and l.status = 'Delivered'));$x$);
end $$;

-- ================================================================== the to-do list, on the website and the phone. No student is named.
create function student_attendance_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; n int; d date;
begin
  if not has_capability(me, 'sis.attendance.manage') then return; end if;
  select count(*), min(f.next_on) into n, d from attendance_follow_ups f where f.status = 'Open' and f.owner = me and f.next_on <= _access_today() + 3;
  if n > 0 then return query select 'attendance-next', format('Attendance follow-up: %s to do', n), 'The next step you set for a student is due. Open Attendance to see who.', d, '#/student_records/attendance'; end if;
  select count(*) into n from attendance_letters l where l.status = 'Draft' and l.sent_back_enc is not null and l.drafted_by = me;
  if n > 0 then return query select 'attendance-sent-back', format('Attendance letters sent back to you: %s', n), 'Someone asked for a change. Open Attendance to read what.', null::date, '#/student_records/attendance'; end if;
  if not has_capability(me, 'sis.attendance.letters') or not exists (select 1 from attendance_letters where status = 'Draft') and not exists (select 1 from attendance_packets where status = 'Draft') then return; end if;
  scope := student_campus_scope(me);
  select (select count(*) from attendance_letters l join students s on s.id = l.student where l.status = 'Draft' and l.sent_back_enc is null and l.drafted_by <> me and s.campus = any (scope))
       + (select count(*) from attendance_packets p join students s on s.id = p.student where p.status = 'Draft' and p.prepared_by <> me and s.campus = any (scope)) into n;
  if n > 0 then return query select 'attendance-approve', format('Attendance letters and files to approve: %s', n), 'Someone else wrote them. Open Attendance to read each one.', null::date, '#/student_records/attendance'; end if;
end $$;
select _register_provider('todo', 'student.attendance', 'student', 'student_attendance_todo(jsonb)', 'Attendance next steps, and letters to approve');

-- the watch list's setting says where the counts live now
update sis_setting_defaults set basis = 'A district choice for when a student appears on the watch list, before any count in Attendance follow-up. The counts in Tex. Educ. Code ch. 25 are entered there: UNVERIFIED — LEGAL REVIEW REQUIRED.' where key = 'sis_attendance_watch_absences';
update settings s set basis = d.basis from sis_setting_defaults d where d.key = s.key and s.key = 'sis_attendance_watch_absences';

revoke all on function _no_sis_key(), _str(jsonb, text), _n_days(numeric, text), _codes_in(jsonb), _limit_words(student_limits), _limit_reach(student_limits), _limits_json(text), _may_enter_limits(), _year_start(), _unexcused_days(uuid[], date),
  _marks_reached(uuid[]), _letter_adults(uuid), _open_follow_up(uuid), _add_attendance_step(uuid, text, date, text, uuid), _letter_staff(uuid, text), _packet_content(uuid), _packet_staff(uuid), student_attendance_todo(jsonb) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['save_student_limit(jsonb)', 'decide_student_limit(uuid, text, text)', 'record_attendance_step(uuid, text, date, text, text, date)', 'close_attendance_follow_up(uuid, text)',
    'save_attendance_template(jsonb)', 'draft_attendance_letter(uuid, uuid, uuid)', 'attendance_letter(uuid)', 'save_attendance_letter(uuid, text, text)', 'decide_attendance_letter(uuid, text, text)',
    'record_letter_delivery(uuid, text, date)', 'email_attendance_letter(uuid)', 'prepare_attendance_packet(uuid)', 'attendance_packet(uuid)', 'add_packet_paper(uuid, uuid, date, text)',
    'review_attendance_packet(uuid)', 'record_packet_result(uuid, boolean, date, text)', 'attendance_follow_up()', 'attendance_follow_up_student(uuid)'] loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
-- These three open one student's record and write the access log as they do. They change nothing else, so the superintendent
-- may open them after the record notice, as with a discipline record (0224).
select _mark_reading('attendance_letter(uuid)');
select _mark_reading('attendance_packet(uuid)');
select _mark_reading('attendance_follow_up_student(uuid)');
select _hand_functions_to_app();
