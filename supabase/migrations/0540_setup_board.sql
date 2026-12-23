-- 0540: "Start your district": what to load, who has it, what is ready (docs/design/start-your-district.md).
--
-- What each stack needs is the same for every district, so it is global and written only by migrations: stacks/start.js is
-- the source and 0541 carries it. Who is doing what in a district, and what it skipped, is the district's.
-- Schools and buildings get one sheet, `places`. Everything else points to them, and until now a campus had to be entered
-- twice, by two different people, before a second stack could use it.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'setup board: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- what every stack needs: the same for every district ----------
create table setup_stacks (app_id text primary key, want text not null, win text not null);
create table setup_items (app_id text not null references setup_stacks(app_id) on delete cascade, kind text not null, need text not null check (need in ('needs', 'better', 'later')), why text not null, sort int not null, primary key (app_id, kind));
create table setup_choices (app_id text not null references setup_stacks(app_id) on delete cascade, key text not null, recommend jsonb, say text not null, source text not null, sort int not null, primary key (app_id, key));
create table setup_screens (app_id text not null references setup_stacks(app_id) on delete cascade, screen text not null, say text not null, kind text, primary key (app_id, screen));
create table setup_edges (app_id text not null references setup_stacks(app_id) on delete cascade, sort int not null, moment text not null, needs text, goes_out text, comes_back text, then_ text, primary key (app_id, sort));
-- where a sheet's rows end up, to count what is there however it got there (a file, a screen or another stack)
create table setup_counts (kind text primary key, tbl text not null, cond text);
do $do$ declare t text; begin
  foreach t in array array['setup_stacks', 'setup_items', 'setup_choices', 'setup_screens', 'setup_edges', 'setup_counts'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy anyone_reads on %I for select to authenticated, k12_app using (true)', t);
    execute format('revoke all on %I from anon, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $do$;

insert into setup_counts (kind, tbl, cond) values
  ('places', 'records', 'kind = ''location'''), ('org_units', 'org_units', 'kind in (''department'', ''campus'')'), ('roles', 'roles', 'not is_base'), ('people', 'people', 'active and email is not null'),
  ('approval_paths', 'authority_rules', 'person_id is not null'), ('records', 'records', 'kind = ''item'''), ('assets', 'records', 'kind = ''asset'''), ('vendors', 'records', 'kind = ''vendor'''),
  ('contracts', 'records', 'kind = ''contract'''), ('account_codes', 'records', 'kind = ''account_code'''), ('bank_accounts', 'records', 'kind = ''bank_account'''), ('devices', 'records', 'kind = ''device'''),
  ('asset_classes', 'asset_classes', null), ('capital_assets', 'capital_assets', null), ('book_titles', 'material_titles', null), ('checkout_prices', 'checkout_prices', null), ('student_checkouts', 'checkouts', null), ('transfer_seats', 'transfer_seats', null),
  ('staff_guides', 'staff_guides', null), ('staff_contacts', 'staff_contacts', null), ('district_links', 'district_links', null), ('planning_plans', 'pf_plans', null), ('open_order_lines', 'requisition_lines', null),
  ('work_orders', 'work_orders', null), ('inventory', 'inventory', null), ('technology_supplies', 'inventory', null), ('inspection_points', 'inspection_points', null),
  ('venues', 'venues', null), ('blackouts', 'rental_blackouts', null), ('reservations', 'reservations', null), ('rental_groups', 'rental_orgs', null), ('rental_equipment', 'rental_equipment', null), ('rental_payments', 'rental_payments', null),
  ('capital_programs', 'capital_programs', null), ('capital_projects', 'capital_projects', null), ('project_budgets', 'project_budget', null), ('funding_sources', 'funding_sources', null), ('bond_sales', 'bond_series', null),
  ('construction_contracts', 'construction_contracts', null), ('schedule_of_values', 'sov_lines', null), ('cost_codes', 'cost_codes', null),
  ('utility_providers', 'utility_providers', null), ('energy_sites', 'energy_sites', null), ('utility_accounts', 'utility_accounts', null), ('utility_meters', 'meters', null), ('utility_bills', 'utility_bills', null),
  ('energy_equipment', 'energy_equipment', null), ('energy_budgets', 'energy_budgets', null), ('weather_days', 'weather_days', null), ('meter_readings', 'meter_readings', null),
  ('transportation_vehicles', 'tr_vehicles', null), ('transportation_stops', 'tr_stops', null), ('transportation_runs', 'tr_runs', null), ('transportation_drivers', 'tr_drivers', null), ('transportation_riders', 'tr_assignments', null), ('transportation_depots', 'tr_depots', null),
  ('safety_doors', 'ss_doors', null), ('safety_equipment', 'ss_equipment', null), ('safety_drills', 'ss_drills', null), ('safety_campuses', 'ss_campus_profile', null),
  ('budgets', 'budget_lines', null), ('budget_organizations', 'budget_organizations', null), ('coding_rules', 'coding_rules', null), ('opening_balances', 'opening_balances', null), ('open_purchase_orders', 'purchase_orders', null), ('open_invoices', 'invoices', null),
  ('journal_templates', 'journal_templates', null), ('vendor_compliance', 'vendor_compliance', null), ('pay_groups', 'pay_groups', null), ('deduction_codes', 'deduction_codes', null), ('payroll_people', 'payroll_people', null),
  ('credential_types', 'credential_types', null), ('positions', 'positions', null), ('employees', 'hr_employees', null), ('credentials', 'employee_credentials', null), ('clearances', 'background_checks', null), ('registry_checks', 'registry_checks', null),
  ('leave_balances', 'leave_ledger', null), ('substitutes', 'sub_profiles', null), ('work_calendars', 'work_calendars', null), ('absences_booked', 'absences', null), ('pay_rates', 'pay_rates', null), ('employment_contracts', 'employment_contracts', null),
  ('training_requirements', 'training_requirements', null), ('training_records', 'training_records', null), ('time_punches', 'time_punches', null), ('pay_stubs', 'pay_stubs', null),
  ('school_years', 'school_years', null), ('school_calendar', 'school_days', null), ('academic_sessions', 'academic_sessions', null), ('grading_periods', 'grading_periods', null), ('courses', 'courses', null), ('classes', 'classes', null), ('enrollments', 'class_enrollments', null),
  ('students', 'students', null), ('student_families', 'guardians', null), ('student_enrollments', 'enrollments', null), ('attendance_codes', 'attendance_codes', null), ('enrollment_codes', 'enrollment_codes', null), ('discipline_codes', 'discipline_codes', null),
  ('registration_requirements', 'registration_requirements', null), ('graduation_requirements', 'graduation_requirements', null), ('past_credits', 'transcript_entries', null), ('period_grades', 'posted_grades', null), ('attendance_history', 'attendance', null),
  ('standards', 'standards', null), ('library_items', 'curriculum_items', null),
  ('elevate_cycles', 'elv_cycles', null), ('elevate_assignments', 'elv_evaluations', null), ('elevate_appraisers', 'elv_appraisers', null), ('elevate_past_appraisals', 'elv_past_appraisals', null), ('elevate_orientations', 'elv_orientations', null), ('elevate_measures', 'elv_growth_measures', null), ('elevate_resources', 'elv_resources', null),
  ('technology_tickets', 'it_tickets', null), ('board_members', 'board_members', null), ('board_meetings', 'board_meetings', null), ('agenda_items', 'agenda_items', null), ('board_policies', 'board_policies', null), ('governance_obligations', 'governance_obligations', null),
  ('records_requests', 'pir_requests', null), ('nonbusiness_days', 'pir_nonbusiness_days', null), ('records_places', 'pir_sources', null),
  ('planning_priorities', 'pf_priorities', null), ('planning_review_windows', 'pf_review_windows', null), ('planning_lines', 'pf_plans', null), ('planning_needs', 'pf_needs', null), ('planning_money', 'pf_funding', null), ('planning_results', 'pf_measurements', null),
  ('comm_audiences', 'comm_audiences', null), ('alert_templates', 'alert_templates', null);

-- How many are there now. Counts only: whoever sets a district up sees how much is loaded, never the records.
create function _setup_have(p_kind text) returns int language plpgsql stable security definer set search_path = public as $$
declare c setup_counts; n int;
begin
  select * into c from setup_counts where kind = p_kind;
  if c.kind is null then
    select coalesce(sum(row_count - error_count), 0) into n from import_batches where kind = p_kind and status = 'Committed'; return n; end if;
  execute format('select count(*) from %I%s', c.tbl, case when c.cond is null then '' else ' where ' || c.cond end) into n;   -- both are written only by migrations
  return n;
end $$;

-- ---------- a district's own progress ----------
create table setup_tasks (
  app_id text not null, kind text not null,
  state text not null default 'To do' check (state in ('To do', 'Skipped', 'Done')),
  assigned_to uuid references people(id) on delete set null deferrable, due date, note text check (length(note) <= 500),
  updated_by uuid references people(id) on delete set null deferrable, updated_at timestamptz not null default now(),
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, app_id, kind)
);
create table setup_open (                   -- a stack its people may start using, and who said so
  app_id text not null, opened_at timestamptz not null default now(), opened_by uuid references people(id) on delete set null deferrable,
  org_id uuid not null default current_org() references organizations(id) on delete cascade, primary key (org_id, app_id)
);
select _org_table('setup_tasks');
select _org_table('setup_open');
revoke all on setup_tasks, setup_open from anon, authenticated;

create function _app_on(p_app text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from catalog_departments x join org_stacks s on s.stack_id = x.stack_id and s.org_id = current_org() where x.app_id = p_app) $$;
-- Who works on a stack's setup: a System Architect or the owner, the head of its department or the chief over it, and whoever was given a sheet
create function _may_set_up_app(p_app text) returns boolean language sql stable security definer set search_path = public as $$
  select _may_set_up() or exists (select 1 from catalog_departments x where x.app_id = p_app
    and (person_rank(current_person_id(), x.department_id) >= role_rank('Director') or chief_over(current_person_id(), x.department_id))) $$;

create function setup_board() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); lead boolean := _may_set_up();
begin
  if me is null and not lead then return jsonb_build_object('allowed', false, 'reason', 'Sign in to your district first.'); end if;
  if not lead and not exists (select 1 from setup_stacks s where _app_on(s.app_id) and _may_set_up_app(s.app_id)) and not exists (select 1 from setup_tasks where assigned_to = me and state = 'To do') then
    return jsonb_build_object('allowed', false, 'reason', 'Setup is for the System Architect, the head of each department, and anyone given a sheet to load.'); end if;
  return jsonb_build_object('allowed', true, 'lead', lead,
    'district', (select value #>> '{}' from settings where key = 'district_name'),
    'practice', (select practice from organizations where id = current_org()),
    'expires_at', (select expires_at from organizations where id = current_org()),
    'people', case when lead then (select count(*) from people where active and level < 6 and email is not null) end,
    'stacks', (select coalesce(jsonb_agg(x.j order by x.sort), '[]') from (
      select c.sort, jsonb_build_object('app', c.app_id, 'name', c.name, 'want', s.want, 'win', s.win,
        'opened_at', (select opened_at from setup_open where app_id = c.app_id),
        'items', (select coalesce(jsonb_agg(jsonb_build_object('kind', i.kind, 'title', k.title, 'need', i.need, 'why', i.why, 'who', k.who, 'have', _setup_have(i.kind),
              'state', coalesce(t.state, 'To do'), 'assigned_to', p.full_name, 'mine', t.assigned_to = me, 'due', t.due, 'note', t.note) order by i.need = 'later', i.need = 'better', i.sort), '[]')
            from setup_items i join import_kinds k on k.kind = i.kind left join setup_tasks t on t.app_id = i.app_id and t.kind = i.kind left join people p on p.id = t.assigned_to
           where i.app_id = c.app_id and (_may_set_up_app(c.app_id) or t.assigned_to = me)),
        'choices', case when _may_set_up_app(c.app_id) then (select coalesce(jsonb_agg(jsonb_build_object('key', h.key, 'label', g.label, 'now', g.value, 'type', g.value_type, 'options', g.options, 'owner', g.owner, 'recommend', h.recommend, 'say', h.say, 'source', h.source,
              'decided', g.set_at is not null, 'by', (select full_name from people where id = g.set_by)) order by h.sort), '[]') from setup_choices h join settings g on g.key = h.key where h.app_id = c.app_id) else '[]' end,
        'edges', (select coalesce(jsonb_agg(jsonb_build_object('when', e.moment, 'needs', (select name from stack_catalog where app_id = e.needs), 'on', _app_on(e.needs), 'out', e.goes_out, 'back', e.comes_back) order by e.sort), '[]')
            from setup_edges e where e.app_id = c.app_id)) j
        from stack_catalog c join setup_stacks s on s.app_id = c.app_id
       where _app_on(c.app_id) and (_may_set_up_app(c.app_id) or exists (select 1 from setup_tasks t where t.app_id = c.app_id and t.assigned_to = me))) x),
    'off', case when lead then (select coalesce(jsonb_agg(jsonb_build_object('app', c.app_id, 'name', c.name, 'want', s.want, 'was_on', exists (select 1 from stacks_off f where f.app_id = c.app_id)) order by c.sort), '[]')
        from stack_catalog c join setup_stacks s on s.app_id = c.app_id where c.status = 'live' and not _app_on(c.app_id)) end,
    'helpers', case when lead then (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name, 'title', title) order by full_name), '[]') from (select * from people where active and level < 6 and email is not null order by full_name limit 500) p) end);
end $$;

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.setup_given', 'core', 'Someone gave you a sheet to load', false, '{inapp,email}', 'Please load: {title}', '{why}{note}', '#/setup')
on conflict (topic) do nothing;

create function save_setup_task(p_app text, p_kind text, p_state text default null, p_person uuid default null, p_due date default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare i setup_items; was setup_tasks; t text;
begin
  if not _may_set_up_app(p_app) then
    if not (p_state is not null and p_person is null and exists (select 1 from setup_tasks where app_id = p_app and kind = p_kind and assigned_to = current_person_id())) then
      return refuse('core.setup.task', 'Only whoever leads this stack''s setup, or the person who was given the sheet, changes it.', p_kind); end if;
  end if;
  select * into i from setup_items where app_id = p_app and kind = p_kind;
  if i.kind is null then return refuse('core.setup.task', 'That sheet is not part of this stack.', p_kind); end if;
  if p_state is not null and p_state not in ('To do', 'Skipped', 'Done') then return jsonb_build_object('allowed', false, 'reason', 'A sheet is To do, Skipped or Done.'); end if;
  if p_person is not null and not exists (select 1 from people where id = p_person and active and level < 6 and email is not null) then return jsonb_build_object('allowed', false, 'reason', 'Give it to someone on staff who can sign in.'); end if;
  select * into was from setup_tasks where app_id = p_app and kind = p_kind;
  insert into setup_tasks (app_id, kind, state, assigned_to, due, note, updated_by) values (p_app, p_kind, coalesce(p_state, 'To do'), p_person, p_due, nullif(trim(p_note), ''), current_person_id())
    on conflict (org_id, app_id, kind) do update set state = coalesce(p_state, setup_tasks.state), assigned_to = coalesce(p_person, setup_tasks.assigned_to), due = coalesce(p_due, setup_tasks.due),
      note = coalesce(nullif(trim(p_note), ''), setup_tasks.note), updated_by = excluded.updated_by, updated_at = now();
  if p_person is not null and p_person is distinct from was.assigned_to and p_person is distinct from current_person_id() then
    select title into t from import_kinds where kind = p_kind;
    perform notify(p_person, 'core.setup_given', jsonb_build_object('title', t, 'why', i.why, 'note', coalesce(' ' || nullif(trim(p_note), ''), '')), null);
  end if;
  perform write_audit('core.setup.task', 'Allowed', format('%s %s: %s', p_app, p_kind, coalesce(p_state, 'given to someone')));
  return jsonb_build_object('allowed', true);
end $$;

-- Opening a stack to its people. What is missing is said, and a person may still open it: a small start is allowed
create function open_stack(p_app text, p_anyway boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare missing jsonb; nm text;
begin
  if not _may_set_up_app(p_app) or not _app_on(p_app) then return refuse('core.setup.open', 'Only whoever leads this stack''s setup opens it.', p_app); end if;
  select name into nm from stack_catalog where app_id = p_app;
  select jsonb_agg(k.title order by i.sort) into missing from setup_items i join import_kinds k on k.kind = i.kind left join setup_tasks t on t.app_id = i.app_id and t.kind = i.kind
   where i.app_id = p_app and i.need = 'needs' and _setup_have(i.kind) = 0 and coalesce(t.state, 'To do') <> 'Skipped';
  if missing is not null and not p_anyway then
    return jsonb_build_object('allowed', false, 'missing', missing, 'reason', format('%s still needs: %s.', nm, (select string_agg(x, ', ') from jsonb_array_elements_text(missing) x))); end if;
  insert into setup_open (app_id, opened_by) values (p_app, current_person_id()) on conflict (org_id, app_id) do update set opened_at = now(), opened_by = excluded.opened_by;
  perform write_audit('core.setup.open', 'Allowed', nm || case when missing is not null then ', with sheets missing' else '' end);
  return jsonb_build_object('allowed', true, 'name', nm);
end $$;

-- What an empty screen says, for the person looking at it
create function setup_hint(p_app text, p_screen text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('say', s.say, 'kind', s.kind, 'title', k.title, 'can_load', _may_set_up_app(p_app))
    from setup_screens s left join import_kinds k on k.kind = s.kind
   where s.app_id = p_app and lower(s.screen) = lower(p_screen) and coalesce(current_level(), -1) between 1 and 6 and (s.kind is null or _setup_have(s.kind) = 0)
$$;

-- ---------- schools and buildings: one sheet ----------
-- The name another program uses for a school: its key, name, other name, campus number, or the name without "Elementary School".
create or replace function _find_place(p text) returns uuid language plpgsql stable set search_path = public as $$
declare v uuid; n int; t text := lower(regexp_replace(trim(p), '\s+', ' ', 'g')); tail text := '\s+(elementary|elem|el|es|middle|ms|high|hs|junior high|jh|intermediate|int|primary)?\.?( school)?$';
begin
  if nullif(t, '') is null then return null; end if;
  select id into v from records where kind = 'location' and key = trim(p);
  if v is not null then return v; end if;
  -- the closest kind of match wins; a name that fits two places is nobody's, and a person says which
  with hits as (select r.id, case when lower(r.key) = t or lower(r.name) = t or exists (select 1 from jsonb_array_elements_text(case when jsonb_typeof(r.data -> 'aliases') = 'array' then r.data -> 'aliases' else '[]' end) a where lower(a) = t) then 1
        when r.data ->> 'campus_number' = t then 2 when t ~ '^[0-9]+$' and ltrim(r.data ->> 'campus_number', '0') = ltrim(t, '0') then 3
        when regexp_replace(lower(r.name), tail, '') = regexp_replace(t, tail, '') then 4 end how from records r where r.kind = 'location')
  select count(*), min(id::text)::uuid into n, v from hits where how = (select min(how) from hits);
  if n = 0 then raise exception 'There is no school or building called "%". Load it on Schools and buildings first, or use its key.', trim(p); end if;
  if n > 1 then raise exception 'More than one place is called "%". Use its key.', trim(p); end if;
  return v;
end $$;

create function save_place(p_key text, p_name text, p_kind text default 'School', p_data jsonb default '{}') returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := coalesce(current_level(), -1); k text := upper(regexp_replace(trim(coalesce(p_key, '')), '\s+', '-', 'g')); had records; rid uuid; unit text; res jsonb;
begin
  -- The System Architect sets structure, and places are structure. Everyone else enters one as any shared record
  if lvl <> 6 then
    if me is null or lvl not between 1 and 5 or not (person_rank(me) >= role_rank('Manager') or chief_over(me)) then
      return refuse('core.place.save', 'A System Architect, or a manager in a department, adds schools and buildings.', p_name); end if;
  end if;
  if k !~ '^[A-Z0-9][A-Z0-9._-]{0,30}$' then return jsonb_build_object('allowed', false, 'reason', 'Give the place a short code of letters and digits, such as RBE.'); end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Give the place its name.'); end if;
  if coalesce(p_kind, 'School') not in ('School', 'Office', 'Other') then return jsonb_build_object('allowed', false, 'reason', 'A place is a School, an Office or Other.'); end if;
  if _sync_kept_in((select domain from sync_domains where record_kind = 'location' limit 1)) is not null then return jsonb_build_object('allowed', false, 'reason', _sync_kept_in((select domain from sync_domains where record_kind = 'location' limit 1))); end if;
  select * into had from records where kind = 'location' and lower(key) = lower(k);
  if had.id is null then
    insert into records (kind, key, name, data, created_by, trace) values ('location', k, trim(p_name), jsonb_strip_nulls(p_data || jsonb_build_object('place', coalesce(p_kind, 'School'))), me,
      _publish('core.record.created', jsonb_build_object('kind', 'location', 'key', k), null)) returning id into rid;
  else
    update records set name = trim(p_name), data = data || jsonb_strip_nulls(p_data || jsonb_build_object('place', coalesce(p_kind, data ->> 'place', 'School'))), updated_by = me, updated_at = now() where id = had.id returning id into rid;
  end if;
  perform write_audit('core.place.save', 'Allowed', k);
  -- A school is also on the org chart, where its staff, students and approvals hang. That is structure: only the System Architect
  if coalesce(p_kind, 'School') = 'School' and lvl = 6 and not exists (select 1 from org_units where kind = 'campus' and location = rid) then
    unit := 'campus_' || lower(regexp_replace(k, '[^A-Za-z0-9]+', '_', 'g'));
    res := save_org_unit(unit, trim(p_name), 'campus', case when exists (select 1 from org_units where id = 'cao') then 'cao' else 'supt' end, null, k);
    if not (res ->> 'allowed')::boolean then return res; end if;
  end if;
  return jsonb_build_object('allowed', true, 'id', rid, 'on_chart', exists (select 1 from org_units where kind = 'campus' and location = rid));
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
$x$, $x$  case p_kind
  when 'places' then
    res := _ok(save_place(_cell(r,'key'), _cell(r,'name'), coalesce(_cell(r,'kind'), 'School'), jsonb_strip_nulls(jsonb_build_object('campus_number', _cell(r,'campus_number'), 'address', _cell(r,'address'), 'city', _cell(r,'city'),
             'zip', _cell(r,'zip'), 'zone', _cell(r,'zone'), 'grades', _cell(r,'grades')))));
    return _cell(r,'name') || case when coalesce(_cell(r,'kind'), 'School') = 'School' and not (res ->> 'on_chart')::boolean then ' is saved. A System Architect puts it on the org chart by loading this sheet.' else ' is saved.' end;
$x$);
end $do$;

select _hand_functions_to_app();
