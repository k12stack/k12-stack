-- 0363: grievances from parents, students and the public, heard level by level up to the Board
-- (docs/work-orders/2026-12-23-board-papers-policy-grievances.md).
--
-- What was wrong, each seen on a copy of the demo before this file:
--   - only an employee could file a grievance (file_grievance takes a staff record), so a parent had no way to file one;
--   - an employee's grievance went to their supervisor even when it named that supervisor (_er_level_decider never looks);
--   - an employee grievance appealed to the Board stopped at a task in Human Resource. Board and Governance never heard;
--   - nothing kept a list of grievances for the State, and no screen said what would be asked.
--
-- Where the day counts come from. S.B. 12, 89th Legislature, Regular Session, added Chapter 26A to the Education Code. Its
-- enrolled text (capitol.texas.gov/tlodocs/89R/billtext/pdf/SB00012F.pdf) was read on 2026-12-23: §26A.001 the levels, who
-- may hear, recusal, the record; §26A.002 the days. The codified chapter at statutes.capitol.texas.gov would not open, so
-- whether it reads the same today is UNVERIFIED — LEGAL REVIEW REQUIRED, and so is whether "days" can mean anything but
-- calendar days, which is how they are counted here. The counts are district settings with the Act's numbers as their
-- limits: never fewer days for the person filing, never more for the district.
-- The first state report: TEA letter "New Grievance Data Reporting Requirement" (tea.texas.gov/taa-letters), read
-- 2026-12-23: grievances filed June 1, 2026 to May 31, 2027, due June 17, 2027 with the PEIMS Summer Submission.
--
-- What holds:
--   - taking grievances on the public page is off until the district turns it on;
--   - no one named in a grievance, and no one who filed it, hears it or decides it; the check is here, not on a screen;
--   - a grievance is private: the person hearing it, Board Services Managers, counsel and the superintendent. The public,
--     other staff and the people it names see nothing. Notices carry its number and no words from it;
--   - what is written stays written. The record of a grievance only grows;
--   - a late grievance is marked late and never turned away: the Act asks for a decision on the merits;
--   - the state report is a draft for a person to review. Nothing is sent.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'grievances: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into authority_rules (action, role_min, level_min, note, org_id, department)
select 'governance.grievance.manage', 'Manager', null, 'Board Services Manager and above, never someone it names: name who hears a grievance, enter one filed on paper, and record the Board''s decision', o.id,
       (select id from org_units u where u.org_id = o.id and u.id = 'board_services')
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'governance.grievance.manage');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, v.key, v.value::jsonb, v.basis, 'Governance', v.label, v.descr, v.kind, 'department:board_services', v.lo, v.hi
  from organizations o, (values
  ('grievance_intake', 'false', 'The district''s Board grievance policy. S.B. 12, 89th Leg., R.S. (Educ. Code §26A.003) asks for a way to file on the district''s website. LEGAL REVIEW REQUIRED before it is turned on.', 'Take grievances on the district''s public page',
     'Off until the district turns it on. Parents, students and the public then file and follow a grievance with an email they confirm.', 'boolean', null, null),
  ('grievance_central_level', 'false', 'S.B. 12 (Educ. Code §26A.001(b)(2)): only if the Board''s grievance policy provides for it.', 'Add a central office level between the campus and the superintendent', 'Off: campus, superintendent, Board.', 'boolean', null, null),
  ('grievance_file_days', '60', 'S.B. 12, 89th Leg., R.S. (Educ. Code §26A.002(1)(A)(i)), enrolled text read 2026-12-23: at least 60 days from when the person knew, or had reason to know.', 'Days to file a grievance', 'Counted in calendar days. A later one is marked late and still heard.', 'number', 60, 365),
  ('grievance_informal_days', '90', 'S.B. 12 (Educ. Code §26A.002(1)(A)(ii)), read 2026-12-23: 90 days when the person first tried to settle it informally.', 'Days to file after trying to settle it informally', null, 'number', 90, 365),
  ('grievance_informal_told_days', '30', 'S.B. 12 (Educ. Code §26A.002(1)(A)(ii)), read 2026-12-23: or 30 days from when the district told them how to file, whichever is later.', 'Days to file after being told how', null, 'number', 30, 365),
  ('grievance_appeal_days', '20', 'S.B. 12 (Educ. Code §26A.002(1)(B)), read 2026-12-23: at least 20 days after the decision.', 'Days to appeal a decision', null, 'number', 20, 365),
  ('grievance_hearing_days', '10', 'S.B. 12 (Educ. Code §26A.002(2)(A)), read 2026-12-23: a hearing not later than the 10th day after it was filed or appealed.', 'Days to hold the hearing', null, 'number', 1, 10),
  ('grievance_decision_days', '20', 'S.B. 12 (Educ. Code §26A.002(2)(B)), read 2026-12-23: a written decision not later than the 20th day after the hearing.', 'Days to give the written decision', null, 'number', 1, 20),
  ('grievance_board_meet_days', '60', 'S.B. 12 (Educ. Code §26A.002(3)(A)), read 2026-12-23: the Board meets on it not later than the 60th day after the decision before it.', 'Days for the Board to take it up', null, 'number', 1, 60),
  ('grievance_board_decide_days', '30', 'S.B. 12 (Educ. Code §26A.002(3)(B)), read 2026-12-23: the Board decides not later than the 30th day after that meeting.', 'Days for the Board to decide', null, 'number', 1, 30)
  ) v(key, value, basis, label, descr, kind, lo, hi) on conflict do nothing;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('governance.grievance_new', 'governance', 'A grievance was filed, or needs someone to hear it', false, '{inapp,email}', 'Grievance {case}: {what}', 'Open it to see what is next. This notice leaves out what it says on purpose.', '#/governance/grievances?r={id}'),
  ('governance.grievance_hear', 'governance', 'A grievance is yours to hear', true, '{inapp,email}', 'Grievance {case} is yours to hear', 'The hearing is due by {due}. If it names you, or you are close to it, say so and it goes to someone else.', '#/campus/grievances?r={id}')
on conflict (topic) do nothing;

create table grievances (
  id uuid primary key default gen_random_uuid(),
  case_no text not null, filer_kind text not null check (filer_kind in ('Parent or guardian', 'Student', 'Employee', 'Community member')),
  filer_name text, filer_email text, filer_phone text, student_name text, campus text,
  knew_on date, informal boolean not null default false, told_on date, file_by date, late boolean not null default false,
  title text not null, summary text, relief text, about text, about_head boolean not null default false,
  named uuid[] not null default '{}', named_trustees uuid[] not null default '{}', wants_open text check (wants_open in ('Open', 'Closed')),
  filed_on date not null, filed_via text not null check (filed_via in ('Website', 'Office', 'Human Resource')), entered_by uuid references people(id), source_ref text,
  level text not null, status text not null default 'Open' check (status in ('Open', 'Decided', 'Closed', 'Withdrawn')), appeal_by date, closed_on date,
  sample boolean not null default false, created_at timestamptz not null default now()
);
create table grievance_steps (
  id uuid primary key default gen_random_uuid(),
  grievance uuid not null references grievances(id) on delete cascade, no int not null, level text not null, hearer uuid references people(id),
  opened_on date not null, late boolean not null default false, hearing_due date, hearing_at timestamptz, hearing_place text, heard_on date, present text, notes text, decision_due date,
  outcome text check (outcome in ('Granted', 'Partly granted', 'Denied', 'Settled by agreement', 'Sent back')), decision text, relief text, corrective text,
  heard_by text check (heard_by in ('Board', 'Committee')), members uuid[] not null default '{}', recorded_how text, decided_on date, decided_by uuid references people(id)
);
create table grievance_entries (
  id uuid primary key default gen_random_uuid(),
  grievance uuid not null references grievances(id) on delete cascade, kind text not null, body text, shared boolean not null default false,
  by_person uuid references people(id), by_filer boolean not null default false, at timestamptz not null default now()
);
create table grievance_files (
  id uuid primary key default gen_random_uuid(),
  grievance uuid not null references grievances(id) on delete cascade, title text not null, sha256 text not null, path text not null, shared boolean not null default false,
  by_person uuid references people(id), by_filer boolean not null default false, at timestamptz not null default now()
);
select _org_table(t) from unnest(array['grievances', 'grievance_steps', 'grievance_entries', 'grievance_files']::regclass[]) t;
create unique index grievances_no on grievances (org_id, case_no);
create unique index grievances_source on grievances (org_id, source_ref) where source_ref is not null;
create index grievances_filer on grievances (org_id, filer_email);
create unique index grievance_steps_no on grievance_steps (org_id, grievance, no);
create index grievance_steps_hearer on grievance_steps (hearer) where decided_on is null;
create index grievance_entries_case on grievance_entries (grievance, at);
create index grievance_files_case on grievance_files (grievance);
select _legal_hold_guard_on(t) from unnest(array['grievances', 'grievance_steps', 'grievance_entries', 'grievance_files']::regclass[]) t;

-- The record only grows. (Deleting a whole demo copy still works: its organization is already gone by then.)
create function _grievance_record_fixed() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if not exists (select 1 from organizations where id = old.org_id) or not exists (select 1 from grievances where id = old.grievance) then return old; end if;
    raise exception 'The record of a grievance is kept as it was written.';
  end if;
  raise exception 'The record of a grievance is kept as it was written.';
end $$;
create trigger grievance_entries_fixed before update or delete on grievance_entries for each row execute function _grievance_record_fixed();
create function _grievance_decision_fixed() returns trigger language plpgsql set search_path = public as $$
begin
  if old.decided_on is not null then raise exception 'A written decision is kept as it was given. An appeal, or sending it back, starts a new step.'; end if;
  return new;
end $$;
create trigger grievance_steps_fixed before update on grievance_steps for each row execute function _grievance_decision_fixed();

-- ================================================================== Who it names
-- Staff whose full name is written in the words. A name of one word is too little to go on.
create function _people_named(p_words text) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(id), '{}') from people
   where active and level between 1 and 5 and position(' ' in trim(coalesce(_hire_strip(full_name), ''))) > 0
     and lower(coalesce(p_words, '')) ~ ('(^|[^a-z])' || regexp_replace(lower(regexp_replace(_hire_strip(full_name), '^(dr|mr|mrs|ms)\.?\s+', '', 'i')), '([.*+?^${}()|\[\]\\])', '\\\1', 'g') || '($|[^a-z])')
$$;
-- The last name alone is a reason to stop and look, not a match
create function _maybe_named(p_person uuid, p_words text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and length(regexp_replace(_hire_strip(full_name), '^.*\s', '')) >= 3
    and lower(coalesce(p_words, '')) ~ ('(^|[^a-z])' || regexp_replace(lower(regexp_replace(_hire_strip(full_name), '^.*\s', '')), '[^a-z'']', '', 'g') || '($|[^a-z])'))
$$;
create function _grievance_conflict(g grievances, p_person uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when exists (select 1 from _access_records(p_person) x where x = any (g.named)) then 'It names them.'
    when exists (select 1 from people p where p.id = p_person and p.email is not null and lower(p.email) = g.filer_email) then 'They filed it.'
    when exists (select 1 from grievance_steps s where s.grievance = g.id and s.decided_by = p_person and s.outcome is distinct from 'Sent back'
                   and s.level is distinct from (select o.level from grievance_steps o where o.grievance = g.id and o.decided_on is null order by o.no desc limit 1)) then 'They decided it at an earlier level.'
    when exists (select 1 from grievance_entries e where e.grievance = g.id and e.kind = 'Stepped aside' and e.by_person = p_person) then 'They stepped aside from it.' end
$$;

-- What the caller may do with one: manage, hear, read, or nothing
create function _grievance_part(g grievances) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return null; end if;
  if exists (select 1 from _access_records(me) x where x = any (g.named)) then return case when current_level() = 5 then 'read' end; end if;
  if _gov_can('governance.grievance.manage') or _holds_legal_role(me, 'legal_counsel') then return 'manage'; end if;
  if exists (select 1 from grievance_steps s where s.grievance = g.id and s.hearer = me and s.decided_on is null) and g.status = 'Open' then return 'hear'; end if;
  if current_level() = 5 or exists (select 1 from grievance_steps s where s.grievance = g.id and s.decided_by = me) then return 'read'; end if;
  return null;
end $$;

create function _grievance_days(p_key text, p_default int) returns int
language sql stable security definer set search_path = public as $$ select coalesce((_setting(p_key) #>> '{}')::numeric::int, p_default) $$;
create function _grievance_write(p_id uuid, p_kind text, p_body text, p_shared boolean, p_filer boolean default false) returns void
language sql security definer set search_path = public as $$
  insert into grievance_entries (grievance, kind, body, shared, by_person, by_filer, at) values (p_id, p_kind, nullif(trim(p_body), ''), p_shared, case when not p_filer then current_person_id() end, p_filer, clock_timestamp())
$$;
create function _grievance_tell(g grievances, p_what text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform notify(w.id, 'governance.grievance_new', jsonb_build_object('case', g.case_no, 'what', p_what, 'id', g.id), null)
    from _who_may('governance.grievance.manage', 'board_services') w where not w.id = any (g.named) and w.id is distinct from current_person_id();
end $$;
-- To the person who filed: that something happened and where to read it. Never what.
create function _grievance_mail(g grievances, p_subject text, p_line text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if g.filer_email is null then return; end if;
  perform _queue_email('governance:grievance', null, g.filer_email, g.filer_name, format('%s: grievance %s', p_subject, g.case_no), p_line,
    _portal_base() || '/#/d/' || (select slug from organizations where id = current_org()) || '/grievance', 'Read it on the district''s page');
end $$;
create function _grievance_no() returns text
language plpgsql security definer set search_path = public as $$
declare y text := to_char(_gov_today(), 'YYYY'); n int;
begin
  perform pg_advisory_xact_lock(hashtext('grievance_no' || current_org()::text));
  select coalesce(max(split_part(case_no, '-', 3)::int), 0) + 1 into n from grievances where case_no like 'G-' || y || '-%';
  return format('G-%s-%s', y, lpad(n::text, 4, '0'));
end $$;

-- ================================================================== Levels
create function _grievance_level_after(p_level text) returns text
language sql stable security definer set search_path = public as $$
  select case when p_level = 'Campus' and coalesce((_setting('grievance_central_level') #>> '{}')::boolean, false) then 'Central office'
              when p_level in ('Campus', 'Central office') then 'Superintendent' when p_level = 'Superintendent' then 'Board' end
$$;

-- Opens a level and finds who hears it. Someone it names, who filed it, or who decided it before never does: the level above
-- takes it (§26A.001(e)), and the record says so. Where a last name only might be theirs, a person in Board Services chooses.
create function _grievance_open_level(p_id uuid, p_level text, p_from date, p_late boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare g grievances; lv text := p_level; who uuid; why text; sid uuid; due date; n int; words text; ev bigint;
begin
  select * into g from grievances where id = p_id for update;
  words := concat_ws(' ', g.title, g.summary, g.about);
  while lv <> 'Board' loop
    who := case lv when 'Campus' then (select head_person from org_units where id = g.campus and kind = 'campus')
                   when 'Superintendent' then (select id from people where level = 5 and active order by created_at limit 1) end;
    if who is null then exit; end if;
    why := case when lv = 'Campus' and g.about_head then 'It is about the person in charge.' else _grievance_conflict(g, who) end;
    if why is null and _maybe_named(who, words) then
      who := null; perform _grievance_write(g.id, 'Needs a person', format('The %s level would go to someone whose last name is in the grievance. Board Services checks who it names and chooses who hears it.', lower(lv)), false); exit;
    end if;
    exit when why is null;
    perform _grievance_write(g.id, 'Passed up', format('Not heard at the %s level: %s', lower(lv), lower(left(why, 1)) || substr(why, 2)), false);
    lv := _grievance_level_after(lv); who := null;
  end loop;
  if lv = 'Board' then who := null; end if;
  due := p_from + case when lv = 'Board' then _grievance_days('grievance_board_meet_days', 60) else _grievance_days('grievance_hearing_days', 10) end;
  select coalesce(max(no), 0) + 1 into n from grievance_steps where grievance = g.id;
  insert into grievance_steps (grievance, no, level, hearer, opened_on, late, hearing_due) values (g.id, n, lv, who, _gov_today(), p_late, due) returning id into sid;
  update grievances set level = lv, status = 'Open', appeal_by = null, closed_on = null where id = g.id returning * into g;
  if lv = 'Board' then
    ev := _publish('governance.grievance.to_board', jsonb_build_object('grievance', g.id, 'case_no', g.case_no), null);
    perform _gov_propose(ev, 'grievance', g.id::text || ':' || n, format('Appeal of grievance %s', g.case_no), 'discussion', 'Board Services', null,
      format('Grievance %s is at the Board. The Board, or a committee of at least three trustees, takes it up by %s (S.B. 12, Educ. Code §26A.002(3)).%s Put no names on the agenda. Which section allows a closed session is for a person to name.',
        g.case_no, to_char(due, 'FMMonth FMDD, YYYY'), coalesce(' The person who filed asked for ' || case g.wants_open when 'Open' then 'an open' else 'a closed' end || ' meeting.', '')), null);
    perform _grievance_tell(g, 'it is at the Board');
  elsif who is null then perform _grievance_tell(g, 'choose who hears it');
  else perform notify(who, 'governance.grievance_hear', jsonb_build_object('case', g.case_no, 'due', to_char(due, 'FMMonth FMDD'), 'id', g.id), null); end if;
  return sid;
end $$;

-- One grievance, from the public page or typed in from paper
create function _grievance_file(f jsonb, p_via text, p_email text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grievances; k text := f ->> 'filer_kind'; knew date; told date; filed date; inf boolean := coalesce((f ->> 'informal')::boolean, false); first_ text; words text; sch text := nullif(f ->> 'campus', '');
begin
  begin knew := nullif(f ->> 'knew_on', '')::date; told := nullif(f ->> 'told_on', '')::date; filed := coalesce(nullif(f ->> 'filed_on', '')::date, _gov_today());
  exception when others then return jsonb_build_object('allowed', false, 'reason', 'Write each date as a day on the calendar.'); end;
  if k is null or k not in ('Parent or guardian', 'Student', 'Community member') then return jsonb_build_object('allowed', false, 'reason', 'Say who you are. A district employee files under My HR in the staff app.'); end if;
  if length(trim(coalesce(f ->> 'name', ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Write your name.'); end if;
  if length(trim(coalesce(f ->> 'title', ''))) < 3 or length(trim(coalesce(f ->> 'summary', ''))) < 10 or length(trim(coalesce(f ->> 'relief', ''))) < 3 then
    return jsonb_build_object('allowed', false, 'reason', 'Give it a short title, say what happened, and say what you are asking for.'); end if;
  if length(f ->> 'summary') > 20000 or length(f ->> 'relief') > 5000 or length(coalesce(f ->> 'about', '')) > 500 then return jsonb_build_object('allowed', false, 'reason', 'That is longer than the form can take. Shorten it, and add the rest as a paper.'); end if;
  if knew is null or knew > filed or filed > _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'Enter the day you learned of it. It can''t be in the future.'); end if;
  if sch is not null and not exists (select 1 from org_units where id = sch and kind = 'campus') then return jsonb_build_object('allowed', false, 'reason', 'Choose a campus from the list.'); end if;
  words := concat_ws(' ', f ->> 'title', f ->> 'summary', f ->> 'about');
  first_ := case when sch is null then 'Central office' else 'Campus' end;
  insert into grievances (case_no, filer_kind, filer_name, filer_email, filer_phone, student_name, campus, knew_on, informal, told_on, file_by, title, summary, relief, about, about_head, named, named_trustees, wants_open, filed_on, filed_via, entered_by, level)
  values (_grievance_no(), k, left(trim(f ->> 'name'), 120), lower(nullif(trim(coalesce(p_email, f ->> 'email')), '')), left(nullif(trim(f ->> 'phone'), ''), 40), left(nullif(trim(f ->> 'student'), ''), 120), sch, knew, inf, told,
    case when inf then greatest(knew + _grievance_days('grievance_informal_days', 90), told + _grievance_days('grievance_informal_told_days', 30)) else knew + _grievance_days('grievance_file_days', 60) end,
    left(trim(f ->> 'title'), 160), trim(f ->> 'summary'), trim(f ->> 'relief'), nullif(trim(f ->> 'about'), ''), coalesce((f ->> 'about_head')::boolean, false), _people_named(words),
    (select coalesce(array_agg(id), '{}') from board_members where active and position(lower(_hire_strip(name)) in lower(words)) > 0),
    case when f ->> 'wants_open' in ('Open', 'Closed') then f ->> 'wants_open' end, filed, p_via, case when p_via = 'Office' then current_person_id() end, first_) returning * into g;
  update grievances set late = filed_on > file_by where id = g.id returning * into g;
  perform _grievance_write(g.id, 'Filed', format('Filed %s by a %s.%s', case p_via when 'Website' then 'on the district''s page' else 'on paper and entered by the Board office' end, lower(k),
    case when g.late then format(' It came after %s, the last day the district''s count gives. It is marked late and is still heard.', to_char(g.file_by, 'FMMonth FMDD, YYYY')) else '' end), true, p_via = 'Website');
  perform _publish('governance.grievance.filed', jsonb_build_object('grievance', g.id, 'case_no', g.case_no), null);
  perform _grievance_open_level(g.id, first_, g.filed_on);
  perform _grievance_tell(g, 'it was filed');
  perform _grievance_mail(g, 'The district has it', 'The district received your grievance. Its page shows who hears it, by when, and what is decided.');
  perform write_audit('governance.grievance.file', 'Allowed', format('%s, %s', g.case_no, p_via));
  return jsonb_build_object('allowed', true, 'id', g.id, 'case_no', g.case_no, 'late', g.late);
end $$;

-- ================================================================== The public's side
-- The visitor's confirmed email, with the district set. In a visitor's own copy of the demo, a made-up parent.
create function _grievance_visitor(p_district text) returns text
language plpgsql security definer set search_path = public as $$
declare o record; em text := lower(coalesce(auth.jwt() ->> 'email', ''));
begin
  if auth.uid() is null then return null; end if;
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return null; end if;
  if coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    if o.kind <> 'sandbox' then return null; end if;
    perform set_config('k12.org', o.id::text, true); return 'parent@families.example';
  end if;
  if em = '' or auth_user_for_email(em) is distinct from auth.uid() then return null; end if;
  perform set_config('k12.org', o.id::text, true);
  return em;
end $$;
create function _grievance_intake_open() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((_setting('grievance_intake') #>> '{}')::boolean, false) and exists (select 1 from org_stacks where stack_id = 'governance') $$;

-- How the district hears a grievance, for anyone, with no sign-in
create function public_grievance_guide(p_district text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o record;
begin
  select * into o from _hire_orgs(p_district) limit 1;
  if o.id is null then return jsonb_build_object('found', false, 'open', false); end if;
  perform set_config('k12.org', o.id::text, true);
  return jsonb_build_object('found', true, 'open', _grievance_intake_open(),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', _hire_strip(name)) order by name), '[]') from org_units where kind = 'campus'),
    'levels', jsonb_build_array(
      format('The principal hears it, or a central office administrator when it isn''t about a campus. The hearing is within %s days.', _grievance_days('grievance_hearing_days', 10)))
      || case when coalesce((_setting('grievance_central_level') #>> '{}')::boolean, false) then jsonb_build_array('A central office administrator hears an appeal from a campus.') else '[]'::jsonb end
      || jsonb_build_array('The superintendent, or someone they name, hears the next appeal.',
        format('The Board of Trustees, or a committee of at least three trustees, takes up the last appeal within %s days of the decision before it.', _grievance_days('grievance_board_meet_days', 60))),
    'days', jsonb_build_object('file', _grievance_days('grievance_file_days', 60), 'informal', _grievance_days('grievance_informal_days', 90), 'told', _grievance_days('grievance_informal_told_days', 30), 'appeal', _grievance_days('grievance_appeal_days', 20),
      'decision', _grievance_days('grievance_decision_days', 20), 'board_decide', _grievance_days('grievance_board_decide_days', 30)),
    'note', 'No one a grievance names hears it. Days are calendar days. This page describes the district''s steps and isn''t legal advice.');
end $$;

create function file_public_grievance(p_district text, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district);
begin
  if em is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email first, so only you can read it later.'); end if;
  if not _grievance_intake_open() then return jsonb_build_object('allowed', false, 'reason', 'This district doesn''t take grievances here yet. Ask its Board office how to file.'); end if;
  if (select count(*) from grievances where filer_email = em and created_at > now() - interval '1 day') >= 5 then return jsonb_build_object('allowed', false, 'reason', 'You have filed five today. Add to one of those, or call the Board office.'); end if;
  return _grievance_file(coalesce(p_fields, '{}') - 'filed_on' - 'email', 'Website', em);
end $$;

-- What the person who filed may read: the steps, the decision, and what the district shared. Never notes, names or corrective action.
create function _grievance_for_filer(g grievances) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', g.id, 'case_no', g.case_no, 'title', g.title, 'summary', g.summary, 'relief', g.relief, 'filed_on', g.filed_on, 'late', g.late, 'level', g.level,
    'status', case when g.status = 'Decided' and g.appeal_by < _gov_today() then 'Closed' else g.status end, 'appeal_by', g.appeal_by, 'can_appeal', g.status = 'Decided' and g.level <> 'Board', 'can_add', g.status = 'Open',
    'steps', (select coalesce(jsonb_agg(jsonb_build_object('no', s.no, 'level', s.level, 'who', case when s.level = 'Board' then 'The Board of Trustees' else (select coalesce(title, 'District staff') from people where id = s.hearer) end,
        'hearing_due', s.hearing_due, 'hearing_at', s.hearing_at, 'hearing_place', s.hearing_place, 'heard_on', s.heard_on, 'decision_due', s.decision_due, 'outcome', s.outcome, 'decision', s.decision, 'relief', s.relief, 'decided_on', s.decided_on) order by s.no), '[]') from grievance_steps s where s.grievance = g.id),
    'entries', (select coalesce(jsonb_agg(jsonb_build_object('kind', e.kind, 'body', e.body, 'at', e.at, 'mine', e.by_filer) order by e.at), '[]') from grievance_entries e where e.grievance = g.id and e.shared),
    'files', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'title', x.title, 'at', x.at, 'mine', x.by_filer) order by x.at), '[]') from grievance_files x where x.grievance = g.id and x.shared))
$$;
create function my_grievances(p_district text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district);
begin
  if em is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  return jsonb_build_object('allowed', true, 'open', _grievance_intake_open(), 'email', em, 'grievances', (select coalesce(jsonb_agg(_grievance_for_filer(g) order by g.created_at desc), '[]') from grievances g where g.filer_email = em and g.filed_via <> 'Human Resource'));
end $$;

create function _grievance_appeal(g grievances, p_reason text, p_on date, p_filer boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare late_ boolean; prior date;
begin
  if g.status <> 'Decided' or g.level = 'Board' then return jsonb_build_object('allowed', false, 'reason', 'There is no decision to appeal here. After the Board''s decision, ask counsel or the Texas Education Agency about an appeal to the Commissioner (Educ. Code §7.057).'); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return jsonb_build_object('allowed', false, 'reason', 'Say why the decision should change.'); end if;
  select decided_on into prior from grievance_steps where grievance = g.id order by no desc limit 1;
  late_ := p_on > g.appeal_by;
  perform _grievance_write(g.id, 'Appeal', trim(p_reason) || case when late_ then format(E'\n(It came after %s, the last day to appeal. It is marked late.)', to_char(g.appeal_by, 'FMMonth FMDD, YYYY')) else '' end, true, p_filer);
  perform _grievance_open_level(g.id, _grievance_level_after(g.level), case when _grievance_level_after(g.level) = 'Board' then prior else p_on end, late_);
  perform _publish('governance.grievance.appealed', jsonb_build_object('grievance', g.id, 'case_no', g.case_no), null);
  perform write_audit('governance.grievance.appeal', 'Allowed', g.case_no);
  return jsonb_build_object('allowed', true, 'late', late_, 'level', (select level from grievances where id = g.id));
end $$;
create function my_grievance_step(p_district text, p_id uuid, p_kind text, p_text text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district); g grievances; w uuid;
begin
  if em is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into g from grievances where id = p_id and filer_email = em and filed_via <> 'Human Resource' for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That grievance is not yours to change.'); end if;
  if length(coalesce(p_text, '')) > 20000 then return jsonb_build_object('allowed', false, 'reason', 'That is longer than the form can take.'); end if;
  if p_kind = 'Appeal' then
    return _grievance_appeal(g, p_text, _gov_today(), true);
  elsif p_kind = 'Add' then
    if g.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'It has been decided. Say it in an appeal.'); end if;
    if length(trim(coalesce(p_text, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Write what you are adding.'); end if;
    if (select count(*) from grievance_entries where grievance = g.id and by_filer and at > now() - interval '1 day') >= 20 then return jsonb_build_object('allowed', false, 'reason', 'You have added twenty notes today. Call the Board office to add more.'); end if;
    perform _grievance_write(g.id, 'Added', p_text, true, true);
    -- what is added can name someone too
    update grievances set named = (select array_agg(distinct x) from unnest(named || _people_named(p_text)) x) where id = g.id and cardinality(_people_named(p_text)) > 0 returning * into g;
    select hearer into w from grievance_steps where grievance = p_id and decided_on is null and level <> 'Board' order by no desc limit 1;
    if w is not null and w = any (g.named) then perform _grievance_replace_hearer(p_id, 'What was added names them.'); end if;
    return jsonb_build_object('allowed', true);
  elsif p_kind = 'Withdraw' then
    if g.status not in ('Open', 'Decided') then return jsonb_build_object('allowed', false, 'reason', 'It is already closed.'); end if;
    update grievances set status = 'Withdrawn', closed_on = _gov_today() where id = g.id;
    perform _grievance_write(g.id, 'Withdrawn', coalesce(nullif(trim(p_text), ''), 'The person who filed it withdrew it.'), true, true);
    update agenda_items set status = 'Withdrawn', updated_at = now() where source_kind = 'grievance' and source_ref like g.id || ':%' and status <> 'Withdrawn' and meeting is null;
    perform _grievance_tell(g, 'it was withdrawn');
    return jsonb_build_object('allowed', true);
  end if;
  return jsonb_build_object('allowed', false, 'reason', 'Choose appeal, add or withdraw.');
end $$;

-- ================================================================== Papers, in the private bucket
do $$ begin
  perform pg_temp.swap('_board_file_may_add(text,uuid)', $x$  return 'There is no such place for a file.';$x$, $x$  if p_kind = 'grievance' then
    return case when exists (select 1 from grievances g where g.id = p_ref and g.status in ('Open', 'Decided') and g.filed_via <> 'Human Resource' and _grievance_part(g) in ('manage', 'hear')) then null else 'Only the person hearing a grievance, or Board Services, adds a paper to it.' end;
  end if;
  return 'There is no such place for a file.';$x$);
  perform pg_temp.swap('_board_file_may_read(text,uuid,text)', $x$  return false;
end$x$, $x$  if p_kind = 'grievance' then
    return exists (select 1 from grievances g join grievance_files f on f.grievance = g.id and f.path = p_name where g.id = p_ref and _grievance_part(g) is not null);
  end if;
  return false;
end$x$);
  -- the person who filed it, by their confirmed email
  perform pg_temp.swap('board_file_access(text,boolean)', $x$  if p_write or part[2] <> 'closed' or$x$, $x$  if part[2] = 'grievance' and not coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) and auth_user_for_email(coalesce(auth.jwt() ->> 'email', '')) = auth.uid() then
    perform set_config('k12.org', part[1], true);
    ok := exists (select 1 from grievances g where g.id = part[3]::uuid and g.filer_email = lower(auth.jwt() ->> 'email') and g.filed_via <> 'Human Resource'
                   and case when p_write then g.status = 'Open' and (select count(*) from grievance_files f where f.grievance = g.id and f.by_filer) < 10
                            else exists (select 1 from grievance_files f where f.grievance = g.id and f.path = p_name and f.shared) end);
    perform set_config('k12.org', was, true);
    return ok;
  end if;
  if p_write or part[2] <> 'closed' or$x$);
end $$;
create function _grievance_add_file(g grievances, p_title text, p_sha256 text, p_path text, p_shared boolean, p_filer boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t text := left(trim(coalesce(p_title, '')), 200);
begin
  if t = '' then return jsonb_build_object('allowed', false, 'reason', 'Give the paper a title.'); end if;
  if coalesce(p_path, '') !~ ('^' || current_org() || '/grievance/' || g.id || '/' || lower(coalesce(p_sha256, 'x')) || '\.[a-z]{3,4}$') then return jsonb_build_object('allowed', false, 'reason', 'That file is not where this grievance''s papers are kept.'); end if;
  insert into grievance_files (grievance, title, sha256, path, shared, by_person, by_filer) values (g.id, t, lower(p_sha256), p_path, p_shared, case when not p_filer then current_person_id() end, p_filer);
  perform _grievance_write(g.id, 'Paper added', t, p_shared, p_filer);
  return jsonb_build_object('allowed', true);
end $$;
create function my_grievance_file_path(p_district text, p_id uuid, p_sha256 text, p_ext text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district); ext text := lower(trim(coalesce(p_ext, '')));
begin
  if em is null or not exists (select 1 from grievances where id = p_id and filer_email = em and status = 'Open') then return jsonb_build_object('allowed', false, 'reason', 'Papers are added while a grievance is open.'); end if;
  if em = 'parent@families.example' then return jsonb_build_object('allowed', false, 'reason', 'Papers are not stored in the demo.'); end if;
  if lower(coalesce(p_sha256, '')) !~ '^[0-9a-f]{64}$' or ext not in ('pdf', 'png', 'jpg', 'jpeg', 'docx', 'xlsx', 'pptx') then return jsonb_build_object('allowed', false, 'reason', 'Choose a PDF, a picture, or a Word, Excel or PowerPoint file.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'board-files', 'path', format('%s/grievance/%s/%s.%s', current_org(), p_id, lower(p_sha256), ext));
end $$;
create function add_my_grievance_file(p_district text, p_id uuid, p_title text, p_sha256 text, p_path text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district); g grievances;
begin
  if em is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select * into g from grievances where id = p_id and filer_email = em and status = 'Open' and filed_via <> 'Human Resource';
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Papers are added while a grievance is open.'); end if;
  if (select count(*) from grievance_files where grievance = g.id and by_filer) >= 10 then return jsonb_build_object('allowed', false, 'reason', 'Ten papers are the most you can add here. Take the rest to the Board office.'); end if;
  return _grievance_add_file(g, p_title, p_sha256, p_path, true, true);
end $$;
create function my_grievance_file(p_district text, p_file uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare em text := _grievance_visitor(p_district); f grievance_files;
begin
  if em is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your email.'); end if;
  select x.* into f from grievance_files x join grievances g on g.id = x.grievance where x.id = p_file and x.shared and g.filer_email = em;
  if f.id is null then return jsonb_build_object('allowed', false, 'reason', 'That paper is not open to you.'); end if;
  return jsonb_build_object('allowed', true, 'bucket', 'board-files', 'path', f.path, 'title', f.title, 'name', _gov_file_name(f.title, f.path), 'sha256', f.sha256);
end $$;
create function add_grievance_file(p_id uuid, p_title text, p_sha256 text, p_path text, p_shared boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grievances; why text := _board_file_may_add('grievance', p_id);
begin
  if why is not null then return refuse('governance.grievance.file', why); end if;
  select * into g from grievances where id = p_id;
  return _grievance_add_file(g, p_title, p_sha256, p_path, coalesce(p_shared, false), false);
end $$;
create function grievance_file(p_file uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f grievance_files; g grievances;
begin
  select * into f from grievance_files where id = p_file;
  select * into g from grievances where id = f.grievance;
  if f.id is null or _grievance_part(g) is null then return jsonb_build_object('allowed', false, 'reason', 'That paper is not open to you.'); end if;
  perform write_audit('governance.grievance.read_file', 'Allowed', g.case_no);
  return jsonb_build_object('allowed', true, 'bucket', 'board-files', 'path', f.path, 'title', f.title, 'name', _gov_file_name(f.title, f.path), 'sha256', f.sha256);
end $$;

-- ================================================================== The district's side
create function _grievance_mine(p_id uuid, p_parts text[], p_action text, out g grievances, out no jsonb)
language plpgsql security definer set search_path = public as $$
begin
  select * into g from grievances where id = p_id for update;
  if g.id is null or _grievance_part(g) is null then no := refuse(p_action, 'That grievance is not open to you.'); return; end if;
  if not _grievance_part(g) = any (p_parts) then no := refuse(p_action, case when p_parts = '{manage}' then 'A Manager in Board Services, or counsel, does that.' else 'The person hearing it does that, or a Manager in Board Services.' end, g.case_no); return; end if;
  if g.filed_via = 'Human Resource' then no := refuse(p_action, 'This one is kept in Human Resource. Open it there.', g.case_no); end if;
end $$;

create function enter_grievance(p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.grievance.manage', 'board_services');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  return _grievance_file(coalesce(p_fields, '{}'), 'Office', null);
end $$;

create function _grievance_replace_hearer(p_id uuid, p_why text) returns void
language plpgsql security definer set search_path = public as $$
declare g grievances; s grievance_steps;
begin
  select * into g from grievances where id = p_id;
  select * into s from grievance_steps where grievance = p_id and decided_on is null order by no desc limit 1;
  update grievance_steps set hearer = null, outcome = 'Sent back', decision = 'Passed to someone else: ' || p_why, decided_on = _gov_today() where id = s.id;
  perform _grievance_write(p_id, 'Passed up', p_why || ' The next level hears it.', false);
  perform _grievance_open_level(p_id, coalesce(_grievance_level_after(g.level), 'Board'), s.opened_on);
end $$;

create function set_grievance_named(p_id uuid, p_people uuid[], p_trustees uuid[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; g grievances; w uuid;
begin
  select * into r from _grievance_mine(p_id, '{manage}', 'governance.grievance.named');
  if r.no is not null then return r.no; end if;
  if current_person_id() = any (coalesce(p_people, '{}')) then return refuse('governance.grievance.named', 'If it names you, step aside: another Manager or counsel takes it from here.'); end if;
  update grievances set named = coalesce((select array_agg(distinct id) from people where id = any (coalesce(p_people, '{}')) and level between 1 and 5), '{}'),
         named_trustees = coalesce((select array_agg(distinct id) from board_members where id = any (coalesce(p_trustees, '{}'))), '{}') where id = p_id returning * into g;
  perform _grievance_write(p_id, 'Who it names', coalesce((select string_agg(_hire_strip(n), ', ' order by n) from (select full_name n from people where id = any (g.named) union all select name from board_members where id = any (g.named_trustees)) x), 'No one on staff or on the Board'), false);
  select hearer into w from grievance_steps where grievance = p_id and decided_on is null order by no desc limit 1;
  if g.status = 'Open' and w = any (g.named) then perform _grievance_replace_hearer(p_id, 'It names the person who was going to hear it.'); end if;
  return jsonb_build_object('allowed', true, 'named', cardinality(g.named) + cardinality(g.named_trustees));
end $$;

create function assign_grievance(p_id uuid, p_person uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; g grievances; s grievance_steps; why text; p people;
begin
  select * into r from _grievance_mine(p_id, '{manage}', 'governance.grievance.assign');
  if r.no is not null then return r.no; end if;
  g := r.g;
  if g.status <> 'Open' or g.level = 'Board' then return refuse('governance.grievance.assign', case when g.level = 'Board' then 'The Board, or a committee of at least three trustees, hears this level.' else 'It isn''t waiting to be heard.' end, g.case_no); end if;
  select * into p from people where id = p_person and active and level between 1 and 5;
  if p.id is null then return refuse('governance.grievance.assign', 'Choose someone who works here now.', g.case_no); end if;
  why := _grievance_conflict(g, p.id);
  if why is not null then return refuse('governance.grievance.assign', format('%s can''t hear it. %s', _hire_strip(p.full_name), why), g.case_no); end if;
  if g.about_head and g.level = 'Campus' and p.id = (select head_person from org_units where id = g.campus) then return refuse('governance.grievance.assign', 'The person who filed says it is about whoever is in charge there. Choose someone else.', g.case_no); end if;
  update grievance_steps set hearer = p.id where grievance = g.id and decided_on is null returning * into s;
  perform _grievance_write(g.id, 'Assigned', format('%s hears it at the %s level.', _hire_strip(p.full_name), lower(g.level)), false);
  perform notify(p.id, 'governance.grievance_hear', jsonb_build_object('case', g.case_no, 'due', to_char(s.hearing_due, 'FMMonth FMDD'), 'id', g.id), null);
  perform write_audit('governance.grievance.assign', 'Allowed', g.case_no);
  return jsonb_build_object('allowed', true, 'due', s.hearing_due);
end $$;

create function step_aside_from_grievance(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare g grievances; s grievance_steps;
begin
  select * into g from grievances where id = p_id for update;
  select * into s from grievance_steps where grievance = p_id and decided_on is null and hearer = current_person_id() order by no desc limit 1;
  if s.id is null or g.status <> 'Open' then return refuse('governance.grievance.aside', 'That grievance is not yours to hear.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 3 then return refuse('governance.grievance.aside', 'Say why, in a few words. Only Board Services and counsel read it.', g.case_no); end if;
  perform _grievance_write(g.id, 'Stepped aside', p_reason, false);
  perform _grievance_replace_hearer(g.id, 'The person assigned stepped aside.');
  perform write_audit('governance.grievance.aside', 'Allowed', g.case_no);
  return jsonb_build_object('allowed', true, 'level', (select level from grievances where id = g.id));
end $$;

create function set_grievance_hearing(p_id uuid, p_at timestamptz, p_place text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; s grievance_steps;
begin
  select * into r from _grievance_mine(p_id, '{manage,hear}', 'governance.grievance.hearing');
  if r.no is not null then return r.no; end if;
  if (r.g).status <> 'Open' then return refuse('governance.grievance.hearing', 'It isn''t waiting to be heard.'); end if;
  if p_at is null or p_at < now() - interval '1 hour' or coalesce(trim(p_place), '') = '' then return refuse('governance.grievance.hearing', 'Enter a day and hour still ahead, and the place.'); end if;
  update grievance_steps set hearing_at = p_at, hearing_place = left(trim(p_place), 200) where grievance = p_id and decided_on is null returning * into s;
  perform _grievance_write(p_id, 'Hearing set', format('%s, %s', to_char(p_at at time zone _tz(), 'FMMonth FMDD, YYYY, FMHH12:MI AM'), trim(p_place)), true);
  perform _grievance_mail(r.g, 'A hearing is set', 'The district set a day for your hearing. The day, hour and place are on its page.');
  return jsonb_build_object('allowed', true, 'late', (p_at at time zone _tz())::date > s.hearing_due, 'due', s.hearing_due);
end $$;

create function record_grievance_hearing(p_id uuid, p_held_on date, p_present text, p_notes text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; s grievance_steps;
begin
  select * into r from _grievance_mine(p_id, '{manage,hear}', 'governance.grievance.hearing');
  if r.no is not null then return r.no; end if;
  if (r.g).status <> 'Open' then return refuse('governance.grievance.hearing', 'It isn''t waiting to be heard.'); end if;
  if p_held_on is null or p_held_on > _gov_today() or p_held_on < (r.g).filed_on then return refuse('governance.grievance.hearing', 'Enter the day it was held, after it was filed and not in the future.'); end if;
  if length(trim(coalesce(p_present, ''))) < 3 or length(trim(coalesce(p_notes, ''))) < 10 then return refuse('governance.grievance.hearing', 'Say who was there and what was said. The record of the hearing goes with any appeal.'); end if;
  update grievance_steps set heard_on = p_held_on, present = trim(p_present), notes = trim(p_notes), decision_due = p_held_on + case when level = 'Board' then _grievance_days('grievance_board_decide_days', 30) else _grievance_days('grievance_decision_days', 20) end
   where grievance = p_id and decided_on is null returning * into s;
  perform _grievance_write(p_id, 'Heard', format('Held %s.', to_char(p_held_on, 'FMMonth FMDD, YYYY')), true);
  return jsonb_build_object('allowed', true, 'decision_due', s.decision_due);
end $$;

create function decide_district_grievance(p_id uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; g grievances; s grievance_steps; f jsonb := coalesce(p_fields, '{}'); me uuid := current_person_id(); out_ text := f ->> 'outcome'; mem uuid[]; final boolean; by_ date;
begin
  select * into r from _grievance_mine(p_id, '{manage,hear}', 'governance.grievance.decide');
  if r.no is not null then return r.no; end if;
  g := r.g;
  select * into s from grievance_steps where grievance = p_id and decided_on is null order by no desc limit 1;
  if g.status <> 'Open' or s.id is null then return refuse('governance.grievance.decide', 'It isn''t waiting for a decision.', g.case_no); end if;
  if _grievance_conflict(g, me) is not null then return refuse('governance.grievance.decide', 'You can''t decide this one. ' || replace(_grievance_conflict(g, me), 'They', 'You'), g.case_no); end if;
  if s.level = 'Board' then
    if _grievance_part(g) <> 'manage' then return refuse('governance.grievance.decide', 'Board Services records what the Board decided.', g.case_no); end if;
    select coalesce(array_agg(distinct x::uuid), '{}') into mem from jsonb_array_elements_text(coalesce(f -> 'members', '[]')) x where x <> '';
    if coalesce(f ->> 'heard_by', '') not in ('Board', 'Committee') then return refuse('governance.grievance.decide', 'Say whether the Board or a committee of trustees decided it.', g.case_no); end if;
    if exists (select 1 from unnest(mem) x where not exists (select 1 from board_members b where b.id = x and b.active)) then return refuse('governance.grievance.decide', 'Choose trustees who are on the Board now.', g.case_no); end if;
    if mem && g.named_trustees then return refuse('governance.grievance.decide', 'A trustee the grievance names doesn''t take part in deciding it.', g.case_no); end if;
    if g.filer_email is not null and exists (select 1 from board_members b where b.id = any (mem) and lower(b.email) = g.filer_email) then return refuse('governance.grievance.decide', 'A trustee who filed a grievance doesn''t vote on it.', g.case_no); end if;
    if cardinality(mem) < 3 then return refuse('governance.grievance.decide', 'Mark the trustees who took part. A committee has at least three (S.B. 12, Educ. Code §26A.001(d)).', g.case_no); end if;
    if coalesce(f ->> 'recorded_how', '') not in ('Audio', 'Video', 'Certified court reporter') then return refuse('governance.grievance.decide', 'Say how the meeting was recorded: audio, video, or a certified court reporter (S.B. 12, Educ. Code §26A.001(e)).', g.case_no); end if;
  elsif s.hearer is distinct from me then return refuse('governance.grievance.decide', 'The person who hears it decides it.', g.case_no); end if;
  if s.heard_on is null and coalesce(out_, '') <> 'Settled by agreement' then return refuse('governance.grievance.decide', 'Record the hearing first.', g.case_no); end if;
  if out_ is null or out_ not in ('Granted', 'Partly granted', 'Denied', 'Settled by agreement') then return refuse('governance.grievance.decide', 'Choose granted, partly granted, denied or settled by agreement.', g.case_no); end if;
  if length(trim(coalesce(f ->> 'decision', ''))) < 10 then return refuse('governance.grievance.decide', 'Write the decision and what it rests on. The person who filed reads it.', g.case_no); end if;
  if out_ in ('Granted', 'Partly granted') and coalesce(trim(f ->> 'relief'), '') = '' then return refuse('governance.grievance.decide', 'Say what the district will do.', g.case_no); end if;
  final := s.level = 'Board' or out_ in ('Granted', 'Settled by agreement');
  by_ := _gov_today() + _grievance_days('grievance_appeal_days', 20);
  update grievance_steps set outcome = out_, decision = trim(f ->> 'decision'), relief = nullif(trim(f ->> 'relief'), ''), corrective = nullif(trim(f ->> 'corrective'), ''), heard_by = case when s.level = 'Board' then f ->> 'heard_by' end,
    members = coalesce(mem, '{}'), recorded_how = case when s.level = 'Board' then f ->> 'recorded_how' end, decided_on = _gov_today(), decided_by = me where id = s.id;
  update grievances set status = case when final then 'Closed' else 'Decided' end, closed_on = case when final then _gov_today() end, appeal_by = case when not final then by_ end where id = g.id;
  perform _grievance_write(g.id, 'Decided', format('%s at the %s level.%s', out_, lower(s.level), case when final then '' else format(' An appeal is due by %s.', to_char(by_, 'FMMonth FMDD, YYYY')) end), true);
  perform _publish('governance.grievance.decided', jsonb_build_object('grievance', g.id, 'case_no', g.case_no, 'level', s.level, 'outcome', out_), null);
  perform _grievance_mail(g, 'There is a decision', 'The district gave a written decision. Its page has the whole of it, and how and by when to appeal.');
  perform write_audit('governance.grievance.decide', 'Allowed', format('%s, %s level', g.case_no, lower(s.level)));
  return jsonb_build_object('allowed', true, 'appeal_by', case when not final then by_ end);
end $$;

create function enter_grievance_appeal(p_id uuid, p_on date, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; res jsonb;
begin
  select * into r from _grievance_mine(p_id, '{manage}', 'governance.grievance.appeal');
  if r.no is not null then return r.no; end if;
  if p_on is null or p_on > _gov_today() then return refuse('governance.grievance.appeal', 'Enter the day the appeal came in.'); end if;
  res := _grievance_appeal(r.g, p_reason, p_on, false);
  return res;
end $$;

create function send_grievance_back(p_id uuid, p_reason text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record; g grievances; prior grievance_steps; s grievance_steps;
begin
  select * into r from _grievance_mine(p_id, '{manage,hear}', 'governance.grievance.back');
  if r.no is not null then return r.no; end if;
  g := r.g;
  select * into prior from grievance_steps where grievance = g.id and decided_on is not null and outcome is distinct from 'Sent back' order by no desc limit 1;
  if g.status <> 'Open' or prior.id is null then return refuse('governance.grievance.back', 'There is no lower level to send it back to.', g.case_no); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('governance.grievance.back', 'Say what the lower level is asked to do.', g.case_no); end if;
  select * into s from grievance_steps where grievance = g.id and decided_on is null order by no desc limit 1;
  update grievance_steps set outcome = 'Sent back', decision = trim(p_reason), decided_on = _gov_today(), decided_by = current_person_id() where id = s.id;
  insert into grievance_steps (grievance, no, level, hearer, opened_on, hearing_due) values (g.id, s.no + 1, prior.level, prior.hearer, _gov_today(), _gov_today() + _grievance_days('grievance_hearing_days', 10));
  update grievances set level = prior.level where id = g.id;
  perform _grievance_write(g.id, 'Sent back', format('Sent back to the %s level to fill in the record: %s', lower(prior.level), trim(p_reason)), true);
  if prior.hearer is not null then perform notify(prior.hearer, 'governance.grievance_hear', jsonb_build_object('case', g.case_no, 'due', to_char(_gov_today() + _grievance_days('grievance_hearing_days', 10), 'FMMonth FMDD'), 'id', g.id), null); end if;
  return jsonb_build_object('allowed', true, 'level', prior.level);
end $$;

create function note_grievance(p_id uuid, p_text text, p_shared boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r record;
begin
  select * into r from _grievance_mine(p_id, '{manage,hear}', 'governance.grievance.note');
  if r.no is not null then return r.no; end if;
  if length(trim(coalesce(p_text, ''))) < 3 then return refuse('governance.grievance.note', 'Write the note.'); end if;
  perform _grievance_write(p_id, case when p_shared then 'From the district' else 'Note' end, p_text, coalesce(p_shared, false));
  if p_shared then perform _grievance_mail(r.g, 'A note from the district', 'The district added a note to your grievance.'); end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== Human Resource: the same rule, and the same list
create function _er_free_decider(p_person uuid, p_level int, p_words text) returns uuid
language sql stable security definer set search_path = public as $$
  select x.id from unnest(case when p_level = 1 then array[_er_level_decider(p_person, 1), _er_level_decider(p_person, 2), (select id from people where level = 5 and active order by created_at limit 1)]
                               else array[_er_level_decider(p_person, 2), (select id from people where level = 5 and active order by created_at limit 1)] end) with ordinality x(id, o)
   where x.id is not null and x.id <> p_person and not x.id = any (_people_named(p_words)) order by o limit 1
$$;
do $$ begin
  perform pg_temp.swap('file_grievance(date,text,text,text,uuid)', $x$  dec := _er_level_decider(who, 1);
  if dec = who then dec := _er_level_decider(who, 2); end if;$x$, $x$  dec := _er_free_decider(who, 1, concat_ws(' ', p_title, p_summary));   -- never someone it names (0363)$x$);
  perform pg_temp.swap('file_grievance(date,text,text,text,uuid)', $x$jsonb_build_object('case', cid, 'level', 1)$x$, $x$jsonb_build_object('case', cid, 'level', 1, 'case_no', no, 'late', late)$x$);
  perform pg_temp.swap('appeal_grievance(uuid,text)', $x$  dec := _er_level_decider(c.person, nxt);$x$, $x$  dec := case when nxt = 2 then _er_free_decider(c.person, 2, concat_ws(' ', c.title, c.summary, p_reason)) end;$x$);
  perform pg_temp.swap('appeal_grievance(uuid,text)', $x$jsonb_build_object('case', p_id, 'level', nxt)$x$, $x$jsonb_build_object('case', p_id, 'level', nxt, 'case_no', c.case_no)$x$);
  perform pg_temp.swap('decide_grievance(uuid,text,text)', $x$  if c.status not like 'Level%' then$x$, $x$  if me = any (_people_named(concat_ws(' ', c.title, c.summary))) then return refuse('people.grievance.decide', 'It names you, so someone else decides it.', c.case_no); end if;
  if c.status not like 'Level%' then$x$);
  perform pg_temp.swap('decide_grievance(uuid,text,text)', $x$jsonb_build_object('case', p_id, 'level', c.level, 'outcome', p_outcome)$x$, $x$jsonb_build_object('case', p_id, 'level', c.level, 'outcome', p_outcome, 'case_no', c.case_no)$x$);
end $$;

-- Board and Governance keeps the number, the dates and the outcome of an employee's grievance. No name, and nothing it says.
create function governance_on_people_grievance(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare ev events; e jsonb; g grievances; on_ date; lv text; n int; out_ text;
begin
  select * into ev from events where id = p_event; e := ev.payload;
  if e ->> 'case_no' is null then e := e || jsonb_build_object('case_no', (select case_no from er_cases where id::text = e ->> 'case')); end if;
  if e ->> 'case_no' is null then return; end if;
  on_ := (ev.created_at at time zone _tz())::date; lv := case (e ->> 'level')::int when 1 then 'Level One' when 2 then 'Level Two' else 'Board' end;
  select * into g from grievances where source_ref = e ->> 'case';
  if g.id is null then
    insert into grievances (case_no, filer_kind, title, filed_on, filed_via, source_ref, level, late) values (e ->> 'case_no', 'Employee', 'Employee grievance, kept in Human Resource', on_, 'Human Resource', e ->> 'case', lv, coalesce((e ->> 'late')::boolean, false)) returning * into g;
  end if;
  select coalesce(max(no), 0) into n from grievance_steps where grievance = g.id;
  if ev.name = 'people.grievance.decided' then
    out_ := case e ->> 'outcome' when 'Granted' then 'Granted' when 'Partly granted' then 'Partly granted' else 'Denied' end;
    if not exists (select 1 from grievance_steps where grievance = g.id and decided_on is null) then insert into grievance_steps (grievance, no, level, opened_on) values (g.id, n + 1, lv, on_); end if;
    update grievance_steps set outcome = out_, decision = case when e ->> 'outcome' = 'Dismissed as untimely' then 'Dismissed as untimely in Human Resource' end, decided_on = on_ where grievance = g.id and decided_on is null;
    update grievances set status = case when lv = 'Board' or out_ = 'Granted' then 'Closed' else 'Decided' end, closed_on = case when lv = 'Board' or out_ = 'Granted' then on_ end where id = g.id;
  else
    if exists (select 1 from grievance_steps where grievance = g.id and level = lv and decided_on is null) then return; end if;
    insert into grievance_steps (grievance, no, level, opened_on) values (g.id, n + 1, lv, on_);
    update grievances set level = lv, status = 'Open', closed_on = null where id = g.id;
    if lv = 'Board' then
      perform _gov_propose(p_event, 'grievance', g.id::text || ':' || (n + 1), format('Appeal of grievance %s', g.case_no), 'discussion', 'Human Resources', null,
        format('An employee appealed grievance %s to the Board. Human Resource has the record. Put no names on the agenda. Which section allows a closed session is for a person to name.', g.case_no), null);
    end if;
  end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('governance', 'people.grievance.*', 'Keeps the number, dates and outcome of an employee grievance for the state report, and proposes an appeal to the Board', 'governance_on_people_grievance');

-- Employee grievances already on file join the list, with what their case says today
insert into grievances (org_id, case_no, filer_kind, title, filed_on, filed_via, source_ref, level, status, closed_on, late)
select c.org_id, c.case_no, 'Employee', 'Employee grievance, kept in Human Resource', c.created_at::date, 'Human Resource', c.id::text, case c.level when 1 then 'Level One' when 2 then 'Level Two' else 'Board' end,
       case when c.status = 'Closed' then 'Closed' when c.status = 'Decided' then 'Decided' else 'Open' end, c.closed_on, coalesce(c.untimely, false)
  from er_cases c where c.kind = 'Grievance';
insert into grievance_steps (org_id, grievance, no, level, opened_on, outcome, decided_on)
select g.org_id, g.id, 1, g.level, g.filed_on, case when g.status = 'Open' then null when c.outcome in ('Granted', 'Partly granted') then c.outcome else 'Denied' end, case when g.status <> 'Open' then coalesce(c.closed_on, c.created_at::date) end
  from grievances g join er_cases c on c.id::text = g.source_ref;

-- ================================================================== The draft for the State
create function grievance_state_draft(p_from date default null, p_to date default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare a date; b date; t date := _gov_today();
begin
  if not (_gov_can('governance.grievance.manage') or _holds_legal_role(current_person_id(), 'legal_counsel') or coalesce(current_level(), 0) = 5) then return jsonb_build_object('allowed', false, 'reason', 'The draft is for Board Services Managers, counsel and the superintendent.'); end if;
  a := coalesce(p_from, make_date(extract(year from t)::int - case when extract(month from t) < 6 then 1 else 0 end, 6, 1)); b := coalesce(p_to, (a + interval '1 year' - interval '1 day')::date);
  return jsonb_build_object('allowed', true, 'from', a, 'to', b, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'case_no', g.case_no, 'filer', g.filer_kind, 'filed_on', g.filed_on, 'carried', g.filed_on < a,
      'levels', (select coalesce(jsonb_agg(jsonb_build_object('level', s.level, 'outcome', s.outcome, 'on', s.decided_on) order by s.no), '[]') from grievance_steps s where s.grievance = g.id and s.outcome is distinct from 'Sent back'),
      'resolved_on', case when g.status in ('Closed', 'Withdrawn') then g.closed_on when g.status = 'Decided' and g.appeal_by < t then (select max(decided_on) from grievance_steps s where s.grievance = g.id) end,
      'corrective', (select string_agg(s.corrective, '; ' order by s.no) from grievance_steps s where s.grievance = g.id and s.corrective is not null)) order by g.filed_on, g.case_no), '[]')
    from grievances g where g.filed_on between a and b or (g.filed_on < a and g.status = 'Open')));
end $$;

-- ================================================================== To-dos, menus and screens
do $$ begin
  perform pg_temp.swap('governance_todo(jsonb)', $x$   where g.owner = current_person_id() and g.status = 'Active' and _gov_can('governance.view')$x$, $x$   where g.owner = current_person_id() and g.status = 'Active' and _gov_can('governance.view')
  union all
  select 'grievance:' || s.id, case when s.heard_on is null then 'Hear grievance ' else 'Decide grievance ' end || g.case_no,
         case when s.heard_on is not null then 'The written decision is due' when s.hearing_at is not null then 'Hearing set for ' || _gc_when(s.hearing_at) else 'Set the hearing' end,
         coalesce(s.decision_due, s.hearing_due), '#/campus/grievances?r=' || g.id
    from grievance_steps s join grievances g on g.id = s.grievance where s.hearer = current_person_id() and s.decided_on is null and g.status = 'Open'
  union all
  select 'grievance-office:' || s.id, case when g.level = 'Board' then 'Grievance ' || g.case_no || ' is at the Board' else 'Choose who hears grievance ' || g.case_no end, g.level || ' level',
         coalesce(s.decision_due, s.hearing_due), '#/governance/grievances?r=' || g.id
    from grievance_steps s join grievances g on g.id = s.grievance
   where s.hearer is null and s.decided_on is null and g.status = 'Open' and g.filed_via <> 'Human Resource' and _gov_can('governance.grievance.manage') and _grievance_part(g) = 'manage'$x$);
  perform pg_temp.swap('_stack_parts_stack_now(text)', $x$    union select 'supervisor' from me where p_stack = 'campus' and _time_leads()$x$, $x$    union select 'supervisor' from me where p_stack = 'campus' and _time_leads()
    union select 'hearer' from me where p_stack = 'campus' and exists (select 1 from grievance_steps s join grievances g on g.id = s.grievance where s.hearer = me.id and (s.decided_on is null or s.decided_on > _gov_today() - 90))$x$);
  perform pg_temp.swap('_campus_app_may(text,text)', $x$'Access', 'My team')$x$, $x$'Access', 'My team', 'Grievances')$x$);
  perform pg_temp.swap('_district_portals()', $x$      jsonb_build_object('key', 'trustee', 'name', 'Trustee portal',$x$, $x$      jsonb_build_object('key', 'grievance', 'name', 'File a grievance', 'open', _grievance_intake_open(),
        'blurb', 'Parents, students and the public: file a formal complaint, see who hears it and by when, and appeal a decision. Sign in with any email.'),
      jsonb_build_object('key', 'trustee', 'name', 'Trustee portal',$x$);
  perform pg_temp.swap('_settings_start_unanswered()', $x$('governance_closed_papers', 'false'),$x$, $x$('governance_closed_papers', 'false'), ('grievance_intake', 'false'),$x$);
end $$;

create function _grievance_state_words(g grievances, s grievance_steps) returns text
language sql stable security definer set search_path = public as $$
  select case when g.status = 'Withdrawn' then 'Withdrawn' when g.status = 'Closed' then 'Closed' || coalesce(': ' || lower(s.outcome), '')
    when g.status = 'Decided' then 'Decided: ' || lower(coalesce(s.outcome, '')) || case when g.appeal_by < _gov_today() then ', no appeal came' when g.appeal_by is not null then ', appeal by ' || _gc_day(g.appeal_by) else '' end
    when g.filed_via = 'Human Resource' then 'Open in Human Resource'
    when s.heard_on is not null then 'Decision due ' || _gc_day(s.decision_due) when s.hearing_at is not null then 'Hearing ' || _gc_when(s.hearing_at)
    when s.hearer is null and g.level <> 'Board' then 'No one is hearing it yet' else case when g.level = 'Board' then 'The Board takes it up by ' else 'Hearing due ' end || _gc_day(s.hearing_due) end
$$;
create function _grievance_overdue(g grievances, s grievance_steps) returns boolean
language sql stable security definer set search_path = public as $$
  select g.status = 'Open' and coalesce(case when s.heard_on is not null then s.decision_due else s.hearing_due end < _gov_today(), false) $$;

create function _gov_desk_grievances(p_ref text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g grievances; s grievance_steps; part text; mg boolean; me uuid := current_person_id(); acts jsonb := '[]'; staff jsonb; board jsonb; d jsonb; bad int; rows_ jsonb;
begin
  mg := _gov_can('governance.grievance.manage') or _holds_legal_role(me, 'legal_counsel');
  if p_ref = 'state' then
    d := grievance_state_draft();
    if not (d ->> 'allowed')::boolean then return d; end if;
    return jsonb_build_object('title', 'State report, a draft for review',
      'intro', format('Grievances filed from %s to %s, and any still open from before. A person checks every line. Nothing here is sent, and this is not the State''s file.', _gc_day((d ->> 'from')::date), _gc_day((d ->> 'to')::date)),
      'note', 'The first report covers grievances filed June 1, 2026 to May 31, 2027 and is due June 17, 2027, with the PEIMS Summer Submission (TEA letter on grievance data, read December 23, 2026). A district exempt under its Innovation Plan may not have to report: ask counsel.',
      'tiles', jsonb_build_array(_gc_tile('Grievances', jsonb_array_length(d -> 'rows')::text), _gc_tile('Not resolved yet', (select count(*) from jsonb_array_elements(d -> 'rows') x where x ->> 'resolved_on' is null)::text, null, 'reported again until they are')),
      'sections', jsonb_build_array(_gc_sec('Each grievance', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'case_no', 'detail', concat_ws(' · ', x ->> 'filer', 'Filed ' || _gc_day((x ->> 'filed_on')::date), case when (x ->> 'carried')::boolean then 'From an earlier period' end),
          'status', coalesce('Resolved ' || _gc_day((x ->> 'resolved_on')::date), 'Not resolved yet'), 'tone', case when x ->> 'resolved_on' is null then 'warn' else 'ok' end,
          'facts', (select coalesce(jsonb_agg(jsonb_build_array(l ->> 'level', coalesce((l ->> 'outcome') || ', ' || _gc_day((l ->> 'on')::date), 'Not decided'))), '[]') from jsonb_array_elements(x -> 'levels') l) || jsonb_build_array(jsonb_build_array('Corrective action', coalesce(x ->> 'corrective', 'None recorded')))))), '[]') from jsonb_array_elements(d -> 'rows') x),
        'No grievance was filed in this period.')));
  end if;
  if p_ref is null then
    select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.case_no || ': ' || case when z.filed_via = 'Human Resource' then 'Employee grievance' else z.title end,
        'detail', concat_ws(' · ', z.filer_kind, (select _hire_strip(name) from org_units where org_units.id = z.campus), 'Filed ' || _gc_day(z.filed_on), z.level || case when z.filed_via = 'Human Resource' then '' else ' level' end, case when z.late then 'Filed late' end, (select 'Heard by ' || _hire_strip(full_name) from people where people.id = (z.st).hearer)),
        'status', z.words, 'tone', case when z.overdue then 'bad' when z.status = 'Open' then 'warn' end, 'open', case when z.filed_via <> 'Human Resource' then jsonb_build_object('screen', 'Grievances', 'ref', z.id) end)) order by z.overdue desc, z.status <> 'Open', z.filed_on desc), '[]'), count(*) filter (where z.overdue) into rows_, bad
      from (select x.*, t as st, _grievance_state_words(x, t) words, _grievance_overdue(x, t) overdue from grievances x left join lateral (select * from grievance_steps q where q.grievance = x.id order by q.no desc limit 1) t on true
             where _grievance_part(x) is not null and x.filed_on > _gov_today() - 1100 limit 500) z;
    if not mg and jsonb_array_length(coalesce(rows_, '[]')) = 0 then return jsonb_build_object('allowed', false, 'reason', 'You are not hearing a grievance. An employee files one under My HR.'); end if;
    if mg then
      acts := jsonb_build_array(_gc_a('enter', 'Enter one filed on paper', 'enter_grievance', '{}', jsonb_build_array(
        _gc_f('kind', 'Who filed it', 'choice', true, 'Parent or guardian', jsonb_build_object('arg', 'p_fields.filer_kind', 'options', _gc_words(array['Parent or guardian', 'Student', 'Community member']))),
        _gc_f('name', 'Their name', 'text', true, null, '{"arg": "p_fields.name"}'), _gc_f('email', 'Email', 'email', false, null, '{"arg": "p_fields.email", "help": "With an email they can follow it on the district''s page."}'),
        _gc_f('phone', 'Phone', 'text', false, null, '{"arg": "p_fields.phone"}'), _gc_f('student', 'Student, if it is about one', 'text', false, null, '{"arg": "p_fields.student"}'),
        _gc_f('campus', 'Campus', 'choice', false, null, jsonb_build_object('arg', 'p_fields.campus', 'none', 'Not about a campus', 'options', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', _hire_strip(name)) order by name), '[]') from org_units where kind = 'campus'))),
        _gc_f('filed', 'Day it came in', 'date', true, null, '{"arg": "p_fields.filed_on"}'), _gc_f('knew', 'Day they learned of it', 'date', true, null, '{"arg": "p_fields.knew_on"}'),
        _gc_f('title', 'Short title', 'text', true, null, '{"arg": "p_fields.title"}'), _gc_f('summary', 'What happened', 'long', true, null, '{"arg": "p_fields.summary"}'), _gc_f('relief', 'What they ask for', 'long', true, null, '{"arg": "p_fields.relief"}'),
        _gc_f('about', 'Who it is about', 'text', false, null, '{"arg": "p_fields.about", "help": "Full names. No one named here hears it."}'),
        _gc_f('head', 'Is it about the principal or the person in charge?', 'yesno', true, 'No', '{"arg": "p_fields.about_head", "as": "bool"}')),
        '{"submit": "Enter it", "style": "primary", "done": "Entered as {case_no}."}'));
    end if;
    return jsonb_build_object('title', 'Grievances', 'private', true,
      'intro', case when mg then 'Formal complaints from parents, students and the public, level by level. Employees file in Human Resource; those show here by number only.' else 'Grievances you are hearing, or have heard.' end,
      'note', 'Private. No one a grievance names can hear it or see it here. The day counts are from S.B. 12 (Educ. Code ch. 26A), read in the enrolled act on December 23, 2026. Counsel confirms them.',
      'tiles', case when mg then jsonb_build_array(_gc_tile('Open', (select count(*) from jsonb_array_elements(rows_) x where x ->> 'tone' in ('warn', 'bad'))::text), _gc_tile('Past a due day', bad::text, case when bad > 0 then 'bad' else 'ok' end),
        _gc_tile('Public page', case when _grievance_intake_open() then 'Open' else 'Off' end, null, 'turned on under Settings'), _gc_tile('State report', 'Draft', null, 'first due June 17, 2027', '{"screen": "Grievances", "ref": "state"}')) else '[]'::jsonb end,
      'actions', acts, 'sections', jsonb_build_array(_gc_sec('Grievances', rows_, 'There are no grievances here.')));
  end if;

  if p_ref !~ '^[0-9a-f-]{36}$' then return null; end if;
  select * into g from grievances where id = p_ref::uuid;
  part := _grievance_part(g);
  if g.id is null or part is null or g.filed_via = 'Human Resource' then return null; end if;
  select * into s from grievance_steps where grievance = g.id order by no desc limit 1;
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', _hire_strip(full_name) || coalesce(', ' || title, '')) order by full_name), '[]') into staff from people where active and level between 2 and 5 and id <> all (g.named) and part = 'manage';
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', _hire_strip(name)) order by name), '[]') into board from board_members where active and id <> all (g.named_trustees);
  if g.status = 'Open' and part in ('manage', 'hear') then
    if part = 'manage' and g.level <> 'Board' then
      acts := acts || _gc_a('assign', case when s.hearer is null then 'Choose who hears it' else 'Give it to someone else' end, 'assign_grievance', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('who', 'Who hears it', 'choice', true, s.hearer::text, '{"arg": "p_person", "list": "staff", "help": "Someone with the authority to settle it. Anyone it names is left off this list."}')),
        jsonb_build_object('submit', 'Assign', 'done', 'Assigned. They are told. The hearing is due {due}.', 'style', case when s.hearer is null then 'primary' end));
    end if;
    if part = 'hear' or part = 'manage' and g.level = 'Board' then
      acts := acts || _gc_a('set', case when s.hearing_at is null then 'Set the hearing' else 'Change the hearing' end, 'set_grievance_hearing', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('at', 'Day and hour', 'datetime', true, null, '{"arg": "p_at", "as": "iso"}'), _gc_f('place', 'Place', 'text', true, s.hearing_place, '{"arg": "p_place"}')),
          jsonb_build_object('submit', 'Save', 'done', 'Set. The person who filed is told by email.', 'style', case when s.hearing_at is null and s.heard_on is null then 'primary' end, 'intro', 'Due by ' || _gc_day(s.hearing_due) || '.' || coalesce(' They asked for ' || case g.wants_open when 'Open' then 'an open' else 'a closed' end || ' hearing.', '')))
        || _gc_a('held', case when s.heard_on is null then 'Record the hearing' else 'Correct the hearing record' end, 'record_grievance_hearing', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('on', 'Day it was held', 'date', true, s.heard_on::text, '{"arg": "p_held_on"}'),
            _gc_f('who', 'Who was there', 'long', true, s.present, '{"arg": "p_present"}'), _gc_f('notes', 'What was said and shown', 'long', true, s.notes, '{"arg": "p_notes", "help": "This is the record. It goes with any appeal."}')), '{"submit": "Save", "done": "Saved. The written decision is due {decision_due}."}')
        || _gc_a('decide', case when g.level = 'Board' then 'Record the Board''s decision' else 'Give the written decision' end, 'decide_district_grievance', jsonb_build_object('p_id', g.id, 'p_fields', '{}'::jsonb), jsonb_build_array(
            _gc_f('outcome', 'Decision', 'choice', true, null, jsonb_build_object('arg', 'p_fields.outcome', 'options', _gc_words(array['Granted', 'Partly granted', 'Denied', 'Settled by agreement']))),
            _gc_f('decision', 'The decision and what it rests on', 'long', true, null, '{"arg": "p_fields.decision", "help": "The person who filed reads every word. Name the papers it rests on."}'),
            _gc_f('relief', 'What the district will do', 'long', false, null, '{"arg": "p_fields.relief", "help": "Needed when it is granted, in whole or in part. They read this too."}'),
            _gc_f('corrective', 'Corrective action, for the record', 'long', false, null, '{"arg": "p_fields.corrective", "help": "They do not see this. It is in the draft for the State, so name no one."}'))
            || case when g.level = 'Board' then jsonb_build_array(_gc_f('by', 'Who decided', 'choice', true, 'Board', '{"arg": "p_fields.heard_by", "options": [{"value": "Board", "label": "The Board"}, {"value": "Committee", "label": "A committee of trustees"}]}'),
                  _gc_f('rec', 'How the meeting was recorded', 'choice', true, null, jsonb_build_object('arg', 'p_fields.recorded_how', 'options', _gc_words(array['Audio', 'Video', 'Certified court reporter']))))
                || (select coalesce(jsonb_agg(_gc_f('m' || k, b ->> 'name' || ' took part', 'yesno', true, 'Yes', jsonb_build_object('arg', 'p_fields.members', 'as', 'flag', 'item', b ->> 'id')) order by k), '[]') from jsonb_array_elements(board) with ordinality y(b, k)) else '[]'::jsonb end,
            jsonb_build_object('submit', 'Give the decision', 'style', case when s.heard_on is not null then 'primary' end, 'confirm', 'The decision can''t be changed after this. The person who filed is told to read it.', 'done', 'Decided.',
              'disabled', case when s.heard_on is null then null end));
    end if;
    if s.no > 1 and exists (select 1 from grievance_steps x where x.grievance = g.id and x.decided_on is not null and x.outcome is distinct from 'Sent back') then
      acts := acts || _gc_a('back', 'Send it back a level', 'send_grievance_back', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('why', 'What the lower level is asked to do', 'long', true, null, '{"arg": "p_reason"}')), '{"submit": "Send it back", "done": "Sent back to the {level} level."}');
    end if;
    if s.hearer = me then
      acts := acts || _gc_a('aside', 'Step aside', 'step_aside_from_grievance', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('why', 'Why', 'long', true, null, '{"arg": "p_reason", "help": "It names you, or you are too close to it. Only Board Services and counsel read this."}')), '{"submit": "Step aside", "style": "destructive", "done": "It went to the {level} level."}');
    end if;
  end if;
  if part = 'manage' and g.status = 'Decided' and g.level <> 'Board' then
    acts := acts || _gc_a('appeal', 'Enter an appeal that came on paper', 'enter_grievance_appeal', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('on', 'Day it came in', 'date', true, null, '{"arg": "p_on"}'), _gc_f('why', 'Why they appeal', 'long', true, null, '{"arg": "p_reason"}')), '{"submit": "Enter it", "done": "It goes to the {level} level."}');
  end if;
  if part in ('manage', 'hear') and g.status in ('Open', 'Decided') then
    acts := acts || _gc_a('note', 'Add a note', 'note_grievance', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('t', 'Note', 'long', true, null, '{"arg": "p_text"}'), _gc_f('sh', 'Show it to the person who filed?', 'yesno', true, 'No', '{"arg": "p_shared", "as": "bool"}')), '{"submit": "Add", "done": "Added."}')
      || _gc_a('paper', 'Add a paper', 'add_grievance_file', jsonb_build_object('p_id', g.id), jsonb_build_array(_gc_f('title', 'Title', 'text', true, null, '{"arg": "p_title"}'), _gc_f('sh', 'Show it to the person who filed?', 'yesno', true, 'No', '{"arg": "p_shared", "as": "bool"}')),
          jsonb_build_object('kind', 'upload', 'place', jsonb_build_object('kind', 'grievance', 'ref', g.id), 'submit', 'Add', 'done', 'Added to the private record.'));
  end if;
  if part = 'manage' then
    acts := acts || _gc_a('named', 'Check who it names', 'set_grievance_named', jsonb_build_object('p_id', g.id, 'p_people', '[]'::jsonb, 'p_trustees', '[]'::jsonb),
      (select coalesce(jsonb_agg(_gc_f('p' || k, _hire_strip(p.full_name) || coalesce(', ' || p.title, ''), 'yesno', true, case when p.id = any (g.named) then 'Yes' else 'No' end, jsonb_build_object('arg', 'p_people', 'as', 'flag', 'item', p.id)) order by k), '[]')
         from (select row_number() over (order by full_name) k, full_name, title, id from people where active and level between 1 and 5 and id <> me
                and (id = any (g.named) or _maybe_named(id, concat_ws(' ', g.title, g.summary, g.about)) or id = (select head_person from org_units where org_units.id = g.campus))) p)
      || jsonb_build_array(_gc_f('more', 'Someone else it names', 'choice', false, null, '{"arg": "p_people", "as": "add", "list": "staff", "none": "No one else"}'))
      || (select coalesce(jsonb_agg(_gc_f('b' || k, 'Trustee ' || _hire_strip(b.name), 'yesno', true, case when b.id = any (g.named_trustees) then 'Yes' else 'No' end, jsonb_build_object('arg', 'p_trustees', 'as', 'flag', 'item', b.id)) order by k), '[]') from (select row_number() over (order by name) k, * from board_members where active) b),
      '{"submit": "Save", "done": "Saved. No one marked Yes can hear it.", "intro": "Anyone marked Yes can''t hear it, decide it or see it here. If the person hearing it is marked, it goes up a level."}');
  end if;
  return jsonb_build_object('title', g.case_no || ': ' || g.title, 'private', true, 'intro', _grievance_state_words(g, s) || '.',
    'note', concat_ws(' ', case when g.late then format('It came after %s, the last day by the district''s count. It is still heard; ask counsel before anyone treats it as too late.', _gc_day(g.file_by)) end, case when s.late then 'The appeal came late.' end, case when current_level() = 5 and me = any (g.named) then 'It names you. You can read it and do nothing else with it.' end),
    'tiles', jsonb_build_array(_gc_tile('Level', g.level), _gc_tile('Heard by', case when g.level = 'Board' then 'The Board' else coalesce((select _hire_strip(full_name) from people where id = s.hearer), 'No one yet') end, case when g.status = 'Open' and s.hearer is null and g.level <> 'Board' then 'warn' end))
      || case when g.status = 'Open' then jsonb_build_array(_gc_tile(case when s.heard_on is null then 'Hearing due' else 'Decision due' end, _gc_day(coalesce(s.decision_due, s.hearing_due)), case when _grievance_overdue(g, s) then 'bad' end)) else '[]'::jsonb end,
    'lists', jsonb_build_object('staff', staff), 'actions', acts,
    'sections', jsonb_build_array(
      _gc_sec('What it says', jsonb_build_array(_gc_row(jsonb_build_object('id', 'words', 'title', g.title, 'detail', concat_ws(' · ', g.filer_kind, g.filer_name, 'Filed ' || _gc_day(g.filed_on)),
        'body', g.summary || E'\n\nWhat they ask for: ' || coalesce(g.relief, ''), 'facts', jsonb_build_array(jsonb_build_array('Email', g.filer_email), jsonb_build_array('Phone', g.filer_phone), jsonb_build_array('Student', g.student_name), jsonb_build_array('Campus', (select _hire_strip(name) from org_units where id = g.campus)),
          jsonb_build_array('Learned of it', _gc_day(g.knew_on)), jsonb_build_array('Who it is about', concat_ws('. ', g.about, case when g.about_head then 'They say it is about the person in charge' end)), jsonb_build_array('Matched to', (select string_agg(n, ', ') from (select _hire_strip(full_name) n from people where id = any (g.named) union all select 'Trustee ' || _hire_strip(name) from board_members where id = any (g.named_trustees)) x))))))),
      _gc_sec('Levels', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', x.id, 'title', x.level, 'detail', concat_ws(' · ', case when x.level = 'Board' then x.heard_by else (select _hire_strip(full_name) from people where id = x.hearer) end, 'Opened ' || _gc_day(x.opened_on), 'Heard ' || _gc_day(x.heard_on)),
          'status', coalesce(x.outcome || ', ' || _gc_day(x.decided_on), 'Waiting'), 'tone', case when x.decided_on is null then 'warn' end, 'facts', jsonb_build_array(jsonb_build_array('Decision', x.decision), jsonb_build_array('What the district will do', x.relief), jsonb_build_array('Corrective action', x.corrective),
            jsonb_build_array('Who was there', x.present), jsonb_build_array('Hearing record', x.notes), jsonb_build_array('Trustees', (select string_agg(_hire_strip(name), ', ' order by name) from board_members where id = any (x.members))), jsonb_build_array('Recorded', x.recorded_how)))) order by x.no), '[]') from grievance_steps x where x.grievance = g.id)),
      _gc_sec('Papers', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', f.title, 'detail', concat_ws(' · ', case when f.by_filer then 'From the person who filed' else (select _hire_strip(full_name) from people where id = f.by_person) end, _gc_when(f.at), case when f.shared then 'They can open it' else 'District only' end),
          'actions', jsonb_build_array(_gc_a('open', 'Open the paper', 'grievance_file', jsonb_build_object('p_file', f.id), '[]', '{"kind": "paper", "done": "Opened."}')))) order by f.at), '[]') from grievance_files f where f.grievance = g.id), 'No papers.'),
      _gc_sec('The record', (select coalesce(jsonb_agg(_gc_row(jsonb_build_object('id', e.id, 'title', e.kind, 'detail', concat_ws(' · ', case when e.by_filer then 'The person who filed' else (select _hire_strip(full_name) from people where id = e.by_person) end, _gc_when(e.at), case when not e.shared then 'District only' end), 'body', e.body)) order by e.at), '[]') from grievance_entries e where e.grievance = g.id), 'Nothing yet.', '{"footer": "Entries are never changed or removed."}')));
end $$;
do $$ begin
  perform pg_temp.swap('_gov_desk(text,text,text)', $x$when 'Closed papers' then _gov_desk_closed_papers() end;$x$, $x$when 'Closed papers' then _gov_desk_closed_papers() when 'Grievances' then _gov_desk_grievances(p_ref) end;$x$);
  perform pg_temp.swap('governance_app_screen(text,text,text)', $x$  if p_screen in ('District policies', 'Closed papers') then$x$, $x$  if p_screen in ('District policies', 'Closed papers', 'Grievances') then$x$);
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'Grievances', array['part:hearer']::text[]),
  ('governance', 'Grievances', array['part:manager', 'part:counsel']::text[]);
select _register_app_screen('campus', 'Grievances', 'Employee', 'Grievances to hear', 'person.wave.2', '_campus_app_may(text,text)', 46);
select _register_app_screen('governance', 'Grievances', 'Board and Governance', 'Grievances', 'person.wave.2', '_app_menu_may(text,text)', 115);

do $$ declare f regprocedure; begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and (p.proname ~ 'grievance' and p.proname not in ('file_grievance', 'decide_grievance', 'appeal_grievance') or p.proname in ('_people_named', '_maybe_named', '_er_free_decider')) loop
    execute format('revoke all on function %s from public, anon', f);
    if f::text !~ '^(_|governance_on_)' then execute format('grant execute on function %s to authenticated', f); end if;
  end loop;
end $$;
grant execute on function public_grievance_guide(text) to anon;

select _hand_functions_to_app();
