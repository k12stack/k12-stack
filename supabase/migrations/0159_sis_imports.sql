-- 0159 SIS wave: bulk loading for what a district sets up in the SIS (docs/work-orders/2026-12-04-sis.md).
-- Calendar days off, entry and exit codes, registration documents, attendance codes, discipline behaviors and
-- actions, and graduation plan requirements. Each row goes through the same server function the screen uses, so the
-- same role check applies. Kinds are defined in scripts/import_spec.py; the rows below are copied from the generated
-- supabase/seed/import_kinds.sql.

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''school_calendar''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'school_calendar' then
      perform _ok(set_school_day((select id from school_years where name = _cell(r,'school_year')), _cell(r,'day')::date, _cell(r,'kind'),
        (select id from records where kind = 'location' and key = _cell(r,'campus_key')), _cell(r,'note')));
      return _cell(r,'day') || ' ' || _cell(r,'kind');
    when 'enrollment_codes' then
      perform _ok(save_enrollment_code(_cell(r,'kind'), _cell(r,'code'), _cell(r,'label'), _cell(r,'state_code')));
      return _cell(r,'kind') || ' code ' || _cell(r,'code');
    when 'registration_requirements' then
      perform _ok(save_registration_requirement(_cell(r,'key'), _cell(r,'label'), coalesce(_yes(r,'required'), true), coalesce(_cell(r,'applies_to'), 'new'), _cell(r,'basis')));
      return 'Registration document ' || _cell(r,'key');
    when 'attendance_codes' then
      perform _ok(save_attendance_code(_cell(r,'code'), _cell(r,'label'), _cell(r,'kind'), coalesce(_yes(r,'excused'), false), _cell(r,'state_code')));
      return 'Attendance code ' || _cell(r,'code');
    when 'discipline_codes' then
      perform _ok(save_discipline_code(_cell(r,'kind'), _cell(r,'code'), _cell(r,'label'), coalesce(_yes(r,'removal'), false), _cell(r,'state_code')));
      return 'Discipline ' || _cell(r,'kind') || ' ' || _cell(r,'code');
    when 'graduation_requirements' then
      perform _ok(save_graduation_requirement(_cell(r,'plan'), _cell(r,'subject'), _cell(r,'credits')::numeric, _cell(r,'basis')));
      return _cell(r,'plan') || ': ' || _cell(r,'subject');
    when 'student_families' then$x$);
    if position('when ''school_calendar''' in d) = 0 then raise exception '_import_row did not take the SIS kinds'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('school_calendar', 'School calendar days', 'Days that are not ordinary instruction days: holidays, staff days and closures. Build the year''s weekdays on the Enrollment screen first, then load these. A campus key makes the day apply to that campus only.', 'Student Services (Assistant Director and above)', '[{"name": "school_year", "required": true, "type": "text", "help": "The year''s name as set up on the Enrollment screen.", "example": "2026-27"}, {"name": "day", "required": true, "type": "date", "help": "", "example": "2026-11-25"}, {"name": "kind", "required": true, "type": "holiday | staff_day | closure | instruction", "help": "", "example": "holiday"}, {"name": "campus_key", "required": false, "type": "campus key", "help": "Blank = the whole district.", "example": ""}, {"name": "note", "required": false, "type": "text", "help": "", "example": "Fall break"}]'::jsonb, 56),
  ('enrollment_codes', 'Entry and exit codes', 'The district''s codes for why a student entered or left. The state code column is the district''s own mapping from the state''s published list; leave it blank until it is confirmed.', 'Student Services (Assistant Director and above)', '[{"name": "kind", "required": true, "type": "entry | exit", "help": "", "example": "exit"}, {"name": "code", "required": true, "type": "text", "help": "", "example": "X1"}, {"name": "label", "required": true, "type": "text", "help": "", "example": "Moved to another Texas district"}, {"name": "state_code", "required": false, "type": "text", "help": "From the state''s published list. Blank if not confirmed.", "example": ""}]'::jsonb, 57),
  ('registration_requirements', 'Registration documents', 'What the district asks families for at registration, with the law or local policy behind each item.', 'Student Services (Assistant Director and above)', '[{"name": "key", "required": true, "type": "text", "help": "Short key, e.g. residency.", "example": "residency"}, {"name": "label", "required": true, "type": "text", "help": "What families see.", "example": "Proof of residency"}, {"name": "required", "required": false, "type": "yes | no", "help": "Default yes.", "example": "yes"}, {"name": "applies_to", "required": false, "type": "new | returning | all", "help": "Default new.", "example": "all"}, {"name": "basis", "required": false, "type": "text", "help": "The law or policy the district cites.", "example": ""}]'::jsonb, 58),
  ('attendance_codes', 'Attendance codes', 'The district''s attendance codes. Kind says whether the student was absent, tardy, or present but out of class. The state code is the district''s own mapping; leave it blank until it is confirmed.', 'Student Services (Assistant Director and above)', '[{"name": "code", "required": true, "type": "text", "help": "", "example": "A"}, {"name": "label", "required": true, "type": "text", "help": "", "example": "Absent, unexcused"}, {"name": "kind", "required": true, "type": "absent | tardy | present", "help": "", "example": "absent"}, {"name": "excused", "required": false, "type": "yes | no", "help": "Default no.", "example": "no"}, {"name": "state_code", "required": false, "type": "text", "help": "Blank if not confirmed.", "example": ""}]'::jsonb, 59),
  ('discipline_codes', 'Discipline behaviors and actions', 'Behaviors and actions from the district''s Student Code of Conduct. Removal marks an action that takes the student out of class. The state code is the district''s own mapping; leave it blank until it is confirmed.', 'Student Services (Assistant Director and above)', '[{"name": "kind", "required": true, "type": "behavior | action", "help": "", "example": "action"}, {"name": "code", "required": true, "type": "text", "help": "", "example": "A03"}, {"name": "label", "required": true, "type": "text", "help": "", "example": "In-school suspension"}, {"name": "removal", "required": false, "type": "yes | no", "help": "Actions only. Default no.", "example": "yes"}, {"name": "state_code", "required": false, "type": "text", "help": "Blank if not confirmed.", "example": ""}]'::jsonb, 60),
  ('graduation_requirements', 'Graduation plan requirements', 'Credits required by subject for each graduation plan the district offers. Subject must match the subject on the course.', 'Student Services (Assistant Director and above)', '[{"name": "plan", "required": true, "type": "text", "help": "", "example": "District plan"}, {"name": "subject", "required": true, "type": "text", "help": "", "example": "Mathematics"}, {"name": "credits", "required": true, "type": "number", "help": "", "example": "4"}, {"name": "basis", "required": false, "type": "text", "help": "The rule or policy the district cites.", "example": ""}]'::jsonb, 61)
on conflict (kind) do update set title = excluded.title, description = excluded.description,
  who = excluded.who, columns = excluded.columns, sort = excluded.sort;

select _hand_functions_to_app();
