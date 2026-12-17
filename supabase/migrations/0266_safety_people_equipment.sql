-- 0266 Safety and Security Stack, phase 6: people and equipment (docs/work-orders/2026-12-17-safety.md).
--
-- What this is: how each campus is covered in regular school hours (an armed officer, or a good cause exception the
-- board renews each year), the mental health training count against the rule's shares, the district's public
-- information officer, school marshal regulations and meetings with the sheriff, and an equipment register with a
-- test log: silent panic alerts, radios, key boxes, breaching tools, ballistic shields, bleeding control stations,
-- AEDs, opioid antagonists and 9-1-1 location data.
--
-- Rules of this phase:
--   * Counts, not names. Coverage records how many officers and of what kind, never who. Training records how many
--     employees are in scope and how many finished, never who.
--   * A good cause exception asks Board and Governance for its yearly renewal by an event that carries ids only.
--   * The panic alert register and test log are the design's default (decision S5): the stack does not alert anyone.
--   * A failed equipment test opens a deficiency (0262) that is fixed and re-checked like any other.
--   * How often equipment is tested is the district's own practice, a setting, not a rule.

-- ------------------------------------------------------------------ authority
insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, x.l, x.n, o.id from organizations o, (values
  ('safety.people.manage',    'Manager', null::int, 'Safety and Security Manager and above record campus coverage, good cause exceptions, training counts, the public information officer, marshal regulations and sheriff meetings'),
  ('safety.equipment.manage', 'Specialist', null, 'Safety and Security Specialist and above keep the equipment register. A principal or assistant principal does the same for their own campus'),
  ('safety.equipment.test',   'Clerk', null, 'Safety and Security Clerk and above record equipment tests. A principal or assistant principal does the same for their own campus')) x(a, r, l, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a and r.role_min is not distinct from x.r and r.level_min is not distinct from x.l);
update authority_rules set department = 'safety' where action like 'safety.%' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'safety');

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, 'safety_equipment_test_days', '90', 'The district''s own practice. No source read sets how often equipment is tested.',
  'Safety and Security', 'Days between equipment tests', 'How long after its last test a piece of equipment shows as due. An item can carry its own number.',
  'number', 'department:safety', 7, 400 from organizations o
on conflict (org_id, key) do nothing;

alter table ss_deficiencies drop constraint ss_deficiencies_source_check;
alter table ss_deficiencies add constraint ss_deficiencies_source_check
  check (source in ('Weekly inspection', 'Maintenance check', 'Staff report', 'Drill', 'Audit finding', 'Equipment test'));

-- ------------------------------------------------------------------ tables
create table ss_coverage (                                         -- one row per campus per school year
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  year text not null,
  how text not null check (how in ('Armed officer present', 'Good cause exception')),
  officer_kind text check (officer_kind in ('District police officer', 'School resource officer', 'Contracted peace officer', 'School marshal', 'Mixed')),
  officers int check (officers between 0 and 50),                  -- how many, never who
  alternative_standard text check (length(alternative_standard) <= 1000),   -- the board's written alternative, in a line, or where it is kept
  board_claimed_on date,                                           -- the day the board claimed or renewed the exception this year
  event bigint,
  note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check (how <> 'Good cause exception' or length(trim(coalesce(alternative_standard, ''))) >= 10)
);
create table ss_training_counts (                                  -- mental health training (19 TAC 153.1015)
  id uuid primary key default gen_random_uuid(),
  year text not null,
  as_of date not null,
  in_scope int not null check (in_scope between 0 and 100000),     -- employees who regularly work with students
  trained int not null check (trained between 0 and 100000),
  kept_at text check (length(kept_at) <= 300),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  check (trained <= in_scope)
);
create table ss_people_log (                                       -- district-level people duties, by date
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Public information officer appointed', 'Public information officer certified', 'Public information officer continuing education',
                                      'Marshal regulations adopted', 'Sheriff meeting attended')),
  on_day date not null,
  person uuid references people(id),                               -- the officer, or who attended
  note text check (length(note) <= 500),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table ss_equipment (
  id uuid primary key default gen_random_uuid(),
  campus uuid not null references records(id),
  kind text not null check (kind in ('Silent panic alert', 'Radio', 'Key box', 'Breaching tool', 'Ballistic shield', 'Bleeding control station', 'AED',
                                      'Opioid antagonist', '9-1-1 location data', 'Other')),
  label text check (length(label) <= 100),                         -- "Other": what it is
  location text not null check (length(trim(location)) between 2 and 200),   -- room or area
  tag text check (length(tag) <= 60),
  installed_on date, expires_on date,                              -- expires: a kit, pads, a medicine
  test_days int check (test_days between 7 and 400),               -- null: the district's setting
  status text not null default 'In service' check (status in ('In service', 'Out of service', 'Removed')),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(),
  updated_by uuid references people(id), updated_at timestamptz,
  check (kind <> 'Other' or length(trim(coalesce(label, ''))) >= 2)
);
create table ss_equipment_tests (
  id uuid primary key default gen_random_uuid(),
  equipment uuid not null references ss_equipment(id),
  tested_on date not null,
  passed boolean not null,
  note text check (length(note) <= 500),
  deficiency uuid references ss_deficiencies(id),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['ss_coverage', 'ss_training_counts', 'ss_people_log', 'ss_equipment', 'ss_equipment_tests']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['ss_coverage', 'ss_training_counts', 'ss_people_log', 'ss_equipment', 'ss_equipment_tests']::regclass[]) t;
create unique index ss_coverage_campus_year on ss_coverage (org_id, campus, year);
create index on ss_equipment (campus, kind); create index on ss_equipment_tests (equipment, tested_on); create index on ss_people_log (kind, on_day);
revoke select on ss_coverage, ss_training_counts, ss_people_log, ss_equipment, ss_equipment_tests from authenticated;

-- ------------------------------------------------------------------ helpers
create or replace function _ss_campus_actions() returns text[] language sql immutable set search_path = public as $$
  select array['safety.view', 'safety.calendar.complete', 'safety.door.manage', 'safety.inspection.record', 'safety.deficiency.work', 'safety.drill.record',
               'safety.plan.manage', 'safety.finding.work', 'safety.equipment.manage', 'safety.equipment.test']
$$;
-- The share of employees the rule asks to have finished, for the school year that starts on p_start.
-- Half before 2026-27, three quarters before 2027-28, all before 2028-29 (read from an unofficial copy; confirm).
create or replace function _ss_training_target(p_year text) returns int language sql immutable set search_path = public as $$
  select case when p_year < '2026-27' then null when p_year = '2026-27' then 50 when p_year = '2027-28' then 75 else 100 end
$$;
create or replace function _ss_equipment_label(e ss_equipment) returns text language sql stable set search_path = public as $$
  select concat_ws(', ', case when e.kind = 'Other' then e.label else e.kind end, e.location, nullif(e.tag, ''))
$$;
create or replace function _ss_equipment_state(e ss_equipment) returns text language sql stable security definer set search_path = public as $$
  select case
    when e.status <> 'In service' then e.status
    when e.expires_on is not null and e.expires_on < _ss_today() then 'Expired'
    when (select not t.passed from ss_equipment_tests t where t.equipment = e.id order by t.tested_on desc, t.created_at desc limit 1) then 'Failed its last test'
    when not exists (select 1 from ss_equipment_tests t where t.equipment = e.id) then 'Never tested'
    when (select max(t.tested_on) from ss_equipment_tests t where t.equipment = e.id)
         + coalesce(e.test_days, coalesce(setting_num('safety_equipment_test_days'), 90)::int) < _ss_today() then 'Test due'
    when e.expires_on is not null and e.expires_on < _ss_today() + 30 then 'Expires soon'
    else 'Ready' end
$$;
revoke all on function _ss_equipment_label(ss_equipment), _ss_equipment_state(ss_equipment) from public, anon, authenticated;

-- ------------------------------------------------------------------ coverage
-- p_fields: how, officer_kind, officers, alternative_standard, board_claimed_on, note.
create or replace function ss_save_coverage(p_campus uuid, p_year text, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.people.manage', 'safety'); f jsonb := coalesce(p_fields, '{}'); x ss_coverage; id_ uuid; how_ text := nullif(trim(f ->> 'how'), '');
        yr text := coalesce(nullif(trim(p_year), ''), _ss_year_label(_ss_year_start(_ss_today()))); bd date := _ss_date(f ->> 'board_claimed_on'); item uuid; ev bigint;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_campus is null or not _ss_campus_ok(p_campus) then return refuse('safety.people.manage', 'No such campus.'); end if;
  if yr !~ '^\d{4}-\d{2}$' then return refuse('safety.people.manage', 'Give the school year, like 2026-27.'); end if;
  if how_ is null or how_ not in ('Armed officer present', 'Good cause exception') then
    return refuse('safety.people.manage', 'Say whether an armed officer is present or the board claimed a good cause exception.'); end if;
  if nullif(f ->> 'officer_kind', '') is not null and f ->> 'officer_kind' not in ('District police officer', 'School resource officer', 'Contracted peace officer', 'School marshal', 'Mixed') then
    return refuse('safety.people.manage', 'Choose the kind of officer.'); end if;
  if how_ = 'Good cause exception' and length(trim(coalesce(f ->> 'alternative_standard', ''))) < 10 then
    return refuse('safety.people.manage', 'Say what the board''s alternative standard is, or where it is kept.'); end if;
  if bd > _ss_today() then return refuse('safety.people.manage', 'Record the board''s day once it has come.'); end if;
  if _ss_int(f ->> 'officers') is not null and _ss_int(f ->> 'officers') not between 0 and 50 then return refuse('safety.people.manage', 'Give how many officers, from 0 to 50.'); end if;
  select * into x from ss_coverage where campus = p_campus and year = yr;
  if x.id is null then
    insert into ss_coverage (campus, year, how, officer_kind, officers, alternative_standard, board_claimed_on, note, created_by)
      values (p_campus, yr, how_, nullif(f ->> 'officer_kind', ''), _ss_int(f ->> 'officers'), nullif(trim(f ->> 'alternative_standard'), ''), bd,
              nullif(trim(f ->> 'note'), ''), current_person_id()) returning * into x;
  else
    update ss_coverage set how = how_, officer_kind = nullif(f ->> 'officer_kind', ''), officers = _ss_int(f ->> 'officers'),
           alternative_standard = nullif(trim(f ->> 'alternative_standard'), ''), board_claimed_on = bd, note = nullif(trim(f ->> 'note'), ''),
           updated_by = current_person_id(), updated_at = now() where id = x.id returning * into x;
  end if;
  id_ := x.id;
  perform _ss_untick('Good cause exception', id_);
  if how_ = 'Good cause exception' then
    if bd is not null then
      item := _ss_tick('people.exception', null, bd, 'Good cause exception', id_, format('The board renewed the exception for %s on %s', _ss_campus_name(p_campus), to_char(bd, 'FMMonth FMDD, YYYY')));
    elsif x.event is null then
      -- The board has not acted this year: ask Board and Governance for the renewal. Ids only.
      ev := _publish('safety.exception.renewal_due', jsonb_build_object('coverage', id_, 'campus', p_campus, 'year', yr), null);
      update ss_coverage set event = ev where id = id_;
    end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_, 'counted', item is not null, 'asked_board', ev is not null);
end $$;

-- ------------------------------------------------------------------ training counts
create or replace function ss_save_training_count(p_as_of date, p_in_scope int, p_trained int, p_kept_at text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.people.manage', 'safety'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_as_of is null or p_as_of > _ss_today() then return refuse('safety.people.manage', 'Give the day the count was taken.'); end if;
  if p_in_scope is null or p_in_scope < 1 or p_trained is null or p_trained < 0 then return refuse('safety.people.manage', 'Give how many employees are in scope and how many finished.'); end if;
  if p_trained > p_in_scope then return refuse('safety.people.manage', 'More finished than are in scope. Check the two counts.'); end if;
  insert into ss_training_counts (year, as_of, in_scope, trained, kept_at, created_by)
    values (_ss_year_label(_ss_year_start(p_as_of)), p_as_of, p_in_scope, p_trained, nullif(trim(p_kept_at), ''), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_, 'share', round(100.0 * p_trained / p_in_scope));
end $$;

-- ------------------------------------------------------------------ the people log
create or replace function ss_log_people(p_kind text, p_on date, p_person uuid default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('safety.people.manage', 'safety'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_kind is null or p_kind not in ('Public information officer appointed', 'Public information officer certified', 'Public information officer continuing education',
                                      'Marshal regulations adopted', 'Sheriff meeting attended') then return refuse('safety.people.manage', 'Choose what happened.'); end if;
  if p_on is null or p_on > _ss_today() then return refuse('safety.people.manage', 'Give the day it happened.'); end if;
  if p_kind like 'Public information officer%' and p_person is null then return refuse('safety.people.manage', 'Name the public information officer.'); end if;
  if p_person is not null and not exists (select 1 from people where id = p_person and active) then return refuse('safety.people.manage', 'No such person.'); end if;
  insert into ss_people_log (kind, on_day, person, note, created_by) values (p_kind, p_on, p_person, nullif(trim(p_note), ''), current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- ------------------------------------------------------------------ equipment
-- p_fields: kind, label, location, tag, installed_on, expires_on, test_days, status.
create or replace function ss_save_equipment(p_id uuid, p_campus uuid, p_fields jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_fields, '{}'); x ss_equipment; a jsonb; camp uuid := p_campus; k text := nullif(trim(f ->> 'kind'), ''); id_ uuid; st text := coalesce(nullif(f ->> 'status', ''), 'In service');
begin
  if p_id is not null then
    select * into x from ss_equipment where id = p_id;
    if x.id is null then return refuse('safety.equipment.manage', 'No such equipment.'); end if;
    camp := x.campus; k := coalesce(k, x.kind);
  end if;
  if camp is null or not _ss_campus_ok(camp) then return refuse('safety.equipment.manage', 'No such campus.'); end if;
  a := _ss_allow('safety.equipment.manage', camp);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if k is null or k not in ('Silent panic alert', 'Radio', 'Key box', 'Breaching tool', 'Ballistic shield', 'Bleeding control station', 'AED', 'Opioid antagonist', '9-1-1 location data', 'Other') then
    return refuse('safety.equipment.manage', 'Choose what kind of equipment it is.'); end if;
  if k = 'Other' and length(trim(coalesce(f ->> 'label', ''))) < 2 then return refuse('safety.equipment.manage', 'Say what it is.'); end if;
  if length(trim(coalesce(f ->> 'location', ''))) < 2 then return refuse('safety.equipment.manage', 'Say where it is: the room or area.'); end if;
  if st not in ('In service', 'Out of service', 'Removed') then return refuse('safety.equipment.manage', 'Choose whether it is in service.'); end if;
  if _ss_int(f ->> 'test_days') is not null and _ss_int(f ->> 'test_days') not between 7 and 400 then return refuse('safety.equipment.manage', 'Give the days between tests, from 7 to 400.'); end if;
  if p_id is null then
    insert into ss_equipment (campus, kind, label, location, tag, installed_on, expires_on, test_days, status, created_by)
      values (camp, k, nullif(trim(f ->> 'label'), ''), trim(f ->> 'location'), nullif(trim(f ->> 'tag'), ''), _ss_date(f ->> 'installed_on'), _ss_date(f ->> 'expires_on'),
              _ss_int(f ->> 'test_days'), st, current_person_id()) returning id into id_;
  else
    update ss_equipment set kind = k, label = nullif(trim(f ->> 'label'), ''), location = trim(f ->> 'location'), tag = nullif(trim(f ->> 'tag'), ''),
           installed_on = _ss_date(f ->> 'installed_on'), expires_on = _ss_date(f ->> 'expires_on'), test_days = _ss_int(f ->> 'test_days'), status = st,
           updated_by = current_person_id(), updated_at = now() where id = p_id returning id into id_;
  end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;

-- A test. A failure opens a deficiency, repaired and re-checked like a door.
create or replace function ss_test_equipment(p_id uuid, p_on date, p_passed boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare x ss_equipment; a jsonb; id_ uuid; def uuid;
begin
  select * into x from ss_equipment where id = p_id;
  if x.id is null or not _ss_sees(x.campus) then return refuse('safety.equipment.test', 'No such equipment.'); end if;
  a := _ss_allow('safety.equipment.test', x.campus);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if x.status = 'Removed' then return refuse('safety.equipment.test', 'This equipment was removed.'); end if;
  if p_on is null or p_on > _ss_today() then return refuse('safety.equipment.test', 'Give the day of the test.'); end if;
  if p_passed is null then return refuse('safety.equipment.test', 'Say whether it passed.'); end if;
  if not p_passed and length(trim(coalesce(p_note, ''))) < 5 then return refuse('safety.equipment.test', 'Say what did not work.'); end if;
  if not p_passed then
    def := _ss_open_deficiency(x.campus, null, left(_ss_equipment_label(x), 100), 'Equipment test', null, 'Does not work', p_note, x.location);
  end if;
  insert into ss_equipment_tests (equipment, tested_on, passed, note, deficiency, created_by)
    values (p_id, p_on, p_passed, nullif(trim(p_note), ''), def, current_person_id()) returning id into id_;
  return jsonb_build_object('allowed', true, 'id', id_, 'deficiency', def);
end $$;

-- ------------------------------------------------------------------ Board and Governance
create or replace function governance_on_safety_exception(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb;
begin
  select payload into e from events where id = p_event;
  perform _gov_propose(p_event, 'safety_exception', e ->> 'coverage',
    format('School safety: renew the good cause exception for %s, %s', coalesce(_ss_campus_name((e ->> 'campus')::uuid), 'a campus'), e ->> 'year'), 'approval', 'Safety and Security', null,
    'The campus has no armed officer present in regular school hours under a good cause exception. TEA''s guidance says the board reviews and renews an exception each year.',
    'Review the alternative standard and renew the exception, or direct staff to place an armed officer at the campus.');
end $$;
revoke all on function governance_on_safety_exception(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('governance', 'safety.exception.renewal_due', 'Propose a board item to renew a good cause exception for an armed officer', 'governance_on_safety_exception')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ reads
-- People duties, for the department.
create or replace function ss_people() returns jsonb language plpgsql security definer set search_path = public as $$
declare yr text := _ss_year_label(_ss_year_start(_ss_today())); last ss_training_counts;
begin
  if not _ss_can('safety.view') then return null; end if;
  perform _ss_note_read('People');
  select * into last from ss_training_counts order by as_of desc, created_at desc limit 1;
  return jsonb_build_object('today', _ss_today(), 'year', yr, 'can', jsonb_build_object('manage', _ss_can('safety.people.manage')),
    'rules', jsonb_build_array(_ss_rule('people.officer'), _ss_rule('people.exception'), _ss_rule('people.mh_training'), _ss_rule('people.pio'),
      _ss_rule('people.marshals'), _ss_rule('people.sheriff')),
    'coverage', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location),
        'how', c.how, 'officer_kind', c.officer_kind, 'officers', c.officers, 'alternative_standard', c.alternative_standard,
        'board_claimed_on', c.board_claimed_on, 'note', c.note,
        'state', case when c.id is null then 'Not recorded' when c.how = 'Armed officer present' then 'Officer present'
                      when c.board_claimed_on is null then 'Board renewal due' else 'Exception renewed' end,
        'board_item', (select jsonb_build_object('status', i.status) from agenda_items i where i.source_kind = 'safety_exception' and i.source_ref = c.id::text limit 1))
        order by _ss_campus_name(u.location))
      from org_units u left join ss_coverage c on c.campus = u.location and c.year = yr where u.kind = 'campus' and _ss_campus_ok(u.location)), '[]'),
    'training', jsonb_build_object('target', _ss_training_target(yr), 'as_of', last.as_of, 'in_scope', last.in_scope, 'trained', last.trained,
      'share', case when last.in_scope > 0 then round(100.0 * last.trained / last.in_scope) end,
      'short_by', case when last.in_scope > 0 and _ss_training_target(yr) is not null then greatest(0, ceil(last.in_scope * _ss_training_target(yr) / 100.0)::int - last.trained) end,
      'history', coalesce((select jsonb_agg(jsonb_build_object('as_of', t.as_of, 'in_scope', t.in_scope, 'trained', t.trained) order by t.as_of desc) from ss_training_counts t), '[]')),
    'pio', (select jsonb_build_object('person', _ss_person(l.person), 'appointed_on', l.on_day,
        'certified_on', (select max(c.on_day) from ss_people_log c where c.kind = 'Public information officer certified' and c.person = l.person and c.on_day >= l.on_day),
        'continuing_on', (select max(c.on_day) from ss_people_log c where c.kind = 'Public information officer continuing education' and c.person = l.person),
        'certify_by', l.on_day + 365)
      from ss_people_log l where l.kind = 'Public information officer appointed' order by l.on_day desc limit 1),
    'marshal_regs_on', (select max(on_day) from ss_people_log where kind = 'Marshal regulations adopted'),
    'sheriff_meetings', coalesce((select jsonb_agg(jsonb_build_object('on', l.on_day, 'person', _ss_person(l.person), 'note', l.note) order by l.on_day desc)
      from ss_people_log l where l.kind = 'Sheriff meeting attended' and l.on_day >= _ss_year_start(_ss_today())), '[]'));
end $$;

-- The equipment register for one campus, or every campus the person sees.
create or replace function ss_equipment(p_campus uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare mine uuid[] := _ss_my_campuses();
begin
  if cardinality(mine) = 0 then return null; end if;
  if p_campus is not null and not (p_campus = any (mine)) then return null; end if;
  perform _ss_note_read('Equipment', p_campus);
  return jsonb_build_object('today', _ss_today(), 'test_days', coalesce(setting_num('safety_equipment_test_days'), 90)::int,
    'kinds', jsonb_build_array('Silent panic alert', 'Radio', 'Key box', 'Breaching tool', 'Ballistic shield', 'Bleeding control station', 'AED', 'Opioid antagonist', '9-1-1 location data', 'Other'),
    'rules', jsonb_build_array(_ss_rule('equip.panic'), _ss_rule('equip.breach')),
    'campuses', coalesce((select jsonb_agg(jsonb_build_object('campus', u.location, 'name', _ss_campus_name(u.location),
        'can', jsonb_build_object('manage', (_ss_allow('safety.equipment.manage', u.location) ->> 'allowed')::boolean, 'test', (_ss_allow('safety.equipment.test', u.location) ->> 'allowed')::boolean),
        'classrooms', (select count(*) from ss_doors d where d.campus = u.location and d.kind in ('Interior classroom', 'Exterior classroom', 'Portable') and d.in_use),
        'panic_alerts', (select count(*) from ss_equipment e where e.campus = u.location and e.kind = 'Silent panic alert' and e.status = 'In service'),
        'has_breaching_tool', exists (select 1 from ss_equipment e where e.campus = u.location and e.kind = 'Breaching tool' and e.status = 'In service'),
        'has_ballistic_shield', exists (select 1 from ss_equipment e where e.campus = u.location and e.kind = 'Ballistic shield' and e.status = 'In service'),
        'items', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'kind', e.kind, 'label', e.label, 'location', e.location, 'tag', e.tag, 'installed_on', e.installed_on,
            'expires_on', e.expires_on, 'test_days', e.test_days, 'status', e.status, 'state', _ss_equipment_state(e),
            'last_test', (select jsonb_build_object('on', t.tested_on, 'passed', t.passed, 'note', t.note, 'by', _ss_person(t.created_by), 'deficiency', t.deficiency)
                            from ss_equipment_tests t where t.equipment = e.id order by t.tested_on desc, t.created_at desc limit 1))
            order by e.kind, e.location) from ss_equipment e where e.campus = u.location and e.status <> 'Removed'), '[]'))
        order by _ss_campus_name(u.location))
      from org_units u where u.kind = 'campus' and u.location = any (mine) and (p_campus is null or u.location = p_campus)), '[]'));
end $$;

-- ------------------------------------------------------------------ Today
create or replace function _ss_today_equipment(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'needs_attention', count(*) filter (where _ss_equipment_state(e) in ('Failed its last test', 'Expired', 'Out of service')),
    'tests_due', count(*) filter (where _ss_equipment_state(e) in ('Test due', 'Never tested')),
    'expiring', count(*) filter (where _ss_equipment_state(e) = 'Expires soon'))
    from ss_equipment e where e.campus = p_campus and e.status <> 'Removed'
$$;
create or replace function _ss_today_people() returns jsonb language sql stable security definer set search_path = public as $$
  with yr as (select _ss_year_label(_ss_year_start(_ss_today())) y),
       last as (select * from ss_training_counts order by as_of desc, created_at desc limit 1)
  select jsonb_build_object(
    'renewals_due', (select count(*) from ss_coverage c, yr where c.year = yr.y and c.how = 'Good cause exception' and c.board_claimed_on is null),
    'coverage_missing', (select count(*) from org_units u, yr where u.kind = 'campus' and _ss_campus_ok(u.location)
                           and not exists (select 1 from ss_coverage c where c.campus = u.location and c.year = yr.y)),
    'training_share', (select case when in_scope > 0 then round(100.0 * trained / in_scope) end from last),
    'training_target', (select _ss_training_target(y) from yr))
$$;
revoke all on function _ss_today_equipment(uuid), _ss_today_people() from public, anon, authenticated;
create or replace function _ss_today_more(p_campus uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('doors', _ss_today_doors(p_campus), 'drills', _ss_today_drills(p_campus), 'plans', _ss_today_plans(p_campus),
    'findings', _ss_today_findings(p_campus), 'equipment', _ss_today_equipment(p_campus))
$$;
create or replace function _ss_today_district_more() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('plans', _ss_today_district_plans(), 'findings', _ss_today_findings(null),
    'certified_this_year', exists (select 1 from ss_certifications c where c.year = _ss_year_label(_ss_year_start(_ss_today()))),
    'people', _ss_today_people())
$$;

select _hand_functions_to_app();
