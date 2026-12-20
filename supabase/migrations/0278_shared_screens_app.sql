-- 0278: the screens every stack shares, on the phone (batch 2 of the native rebuild plan, 2026-12-20).
-- Settings (16 stacks), Bulk import (14), Signatures (14) and the Safety and Security setup (1) open in the app the
-- way they open on the website: each stack's own settings categories and import kinds, from stacks/manifest.js, and
-- the same menu rules (app/menu-rules.js and the manifest's menuNeeds). The lists below are copied from those two
-- files; app/tests/parity.test.mjs fails if they drift apart. Menus are focus only: every read and every change is
-- checked again by the function that does it (set_setting, import_rows, the signature_ calls, the safety setup calls).

-- ------------------------------------------------------------------------------------------------ the lists
create table app_stack_settings (stack text not null, category text not null, primary key (stack, category));
create table app_stack_imports  (stack text not null, kind text not null, primary key (stack, kind));
create table app_shared_screens (
  stack  text not null,
  screen text not null check (screen in ('Settings', 'Import', 'Signatures', 'Setup')),
  area   text not null,
  needs  text[] not null default '{}',      -- part:<part> from stack_parts, or role:<role> from the stack's menuRoles; any one opens it
  sort   int not null,
  primary key (stack, screen)
);
-- Not secret: which categories and kinds a stack shows, and who its menu shows a screen to. Only migrations write.
alter table app_stack_settings enable row level security;
alter table app_stack_imports enable row level security;
alter table app_shared_screens enable row level security;
create policy app_stack_settings_read on app_stack_settings for select to authenticated using (true);
create policy app_stack_imports_read on app_stack_imports for select to authenticated using (true);
create policy app_shared_screens_read on app_shared_screens for select to authenticated using (true);
grant select on app_stack_settings, app_stack_imports, app_shared_screens to authenticated, k12_app;

insert into app_stack_settings (stack, category) values
  ('work_orders', 'Facilities'),
  ('facility_rentals', 'Facility Rentals'),
  ('projects', 'Capital'),
  ('projects', 'Capital Projects'),
  ('energy', 'Energy'),
  ('transportation', 'Transportation'),
  ('safety', 'Safety and Security'),
  ('business_office', 'Finance'),
  ('business_office', 'Payroll'),
  ('planning_funding', 'Planning and Funding'),
  ('hr', 'Human Resources'),
  ('learning', 'Teaching and Learning'),
  ('student_records', 'Parent portal'),
  ('student_records', 'Student data protection'),
  ('student_records', 'Enrollment'),
  ('student_records', 'Attendance'),
  ('student_records', 'Scheduling'),
  ('student_records', 'Grades and transcripts'),
  ('student_records', 'Discipline'),
  ('elevate', 'Elevate'),
  ('technology', 'Technology'),
  ('governance', 'Governance'),
  ('public_information', 'Public Information'),
  ('communications', 'Communications');
insert into app_stack_imports (stack, kind) values
  ('work_orders', 'assets'),
  ('work_orders', 'inspection_points'),
  ('work_orders', 'records'),
  ('facility_rentals', 'venues'),
  ('facility_rentals', 'blackouts'),
  ('facility_rentals', 'reservations'),
  ('projects', 'capital_projects'),
  ('projects', 'project_budgets'),
  ('energy', 'utility_providers'),
  ('energy', 'energy_sites'),
  ('energy', 'utility_accounts'),
  ('energy', 'utility_meters'),
  ('energy', 'utility_bills'),
  ('energy', 'energy_equipment'),
  ('energy', 'energy_budgets'),
  ('energy', 'weather_days'),
  ('transportation', 'transportation_vehicles'),
  ('transportation', 'transportation_stops'),
  ('transportation', 'transportation_runs'),
  ('safety', 'safety_doors'),
  ('business_office', 'account_codes'),
  ('business_office', 'journal_templates'),
  ('business_office', 'vendor_compliance'),
  ('business_office', 'vendor_bank_details'),
  ('business_office', 'coding_rules'),
  ('business_office', 'budget_organizations'),
  ('business_office', 'bank_accounts'),
  ('business_office', 'budgets'),
  ('business_office', 'vendors'),
  ('business_office', 'contracts'),
  ('business_office', 'inventory'),
  ('business_office', 'records'),
  ('business_office', 'open_purchase_orders'),
  ('business_office', 'open_invoices'),
  ('business_office', 'opening_balances'),
  ('business_office', 'history_summaries'),
  ('business_office', 'old_trial_balance'),
  ('business_office', 'pay_groups'),
  ('business_office', 'deduction_codes'),
  ('business_office', 'person_deductions'),
  ('business_office', 'payroll_ytd'),
  ('business_office', 'payroll_register'),
  ('planning_funding', 'planning_priorities'),
  ('planning_funding', 'planning_review_windows'),
  ('hr', 'credential_types'),
  ('hr', 'positions'),
  ('hr', 'credentials'),
  ('hr', 'clearances'),
  ('hr', 'leave_balances'),
  ('hr', 'substitutes'),
  ('hr', 'pay_stubs'),
  ('hr', 'training_requirements'),
  ('hr', 'training_records'),
  ('learning', 'courses'),
  ('learning', 'standards'),
  ('learning', 'academic_sessions'),
  ('learning', 'classes'),
  ('learning', 'enrollments'),
  ('learning', 'library_items'),
  ('student_records', 'students'),
  ('student_records', 'student_families'),
  ('student_records', 'school_calendar'),
  ('student_records', 'enrollment_codes'),
  ('student_records', 'registration_requirements'),
  ('student_records', 'attendance_codes'),
  ('student_records', 'discipline_codes'),
  ('student_records', 'graduation_requirements'),
  ('elevate', 'elevate_resources'),
  ('elevate', 'elevate_descriptors'),
  ('elevate', 'elevate_cycles'),
  ('elevate', 'elevate_assignments'),
  ('elevate', 'elevate_measures'),
  ('elevate', 'elevate_orientations'),
  ('governance', 'board_meetings'),
  ('governance', 'governance_obligations'),
  ('governance', 'board_members'),
  ('governance', 'board_policies'),
  ('communications', 'comm_audiences'),
  ('communications', 'alert_templates');
insert into app_shared_screens (stack, screen, area, needs, sort) values
  ('work_orders', 'Signatures', 'Maintenance', array[]::text[], 920),
  ('work_orders', 'Settings', 'Maintenance', array['part:manager']::text[], 900),
  ('work_orders', 'Import', 'Maintenance', array['part:staff']::text[], 910),
  ('facility_rentals', 'Signatures', 'Facility Rentals', array[]::text[], 920),
  ('facility_rentals', 'Settings', 'Facility Rentals', array['part:manager']::text[], 900),
  ('facility_rentals', 'Import', 'Facility Rentals', array['part:staff']::text[], 910),
  ('projects', 'Signatures', 'Projects', array[]::text[], 920),
  ('projects', 'Settings', 'Projects', array['part:manager']::text[], 900),
  ('projects', 'Import', 'Projects', array['part:staff']::text[], 910),
  ('energy', 'Signatures', 'Energy', array[]::text[], 920),
  ('energy', 'Settings', 'Energy', array['part:manager']::text[], 900),
  ('energy', 'Import', 'Energy', array['part:staff']::text[], 910),
  ('transportation', 'Import', 'Transportation', array['part:staff']::text[], 910),
  ('transportation', 'Settings', 'Transportation', array['part:manager']::text[], 900),
  ('safety', 'Setup', 'Safety and Security', array['part:staff']::text[], 930),
  ('safety', 'Import', 'Safety and Security', array['part:staff']::text[], 910),
  ('safety', 'Settings', 'Safety and Security', array['part:manager']::text[], 900),
  ('business_office', 'Signatures', 'Business and Finance', array[]::text[], 920),
  ('business_office', 'Settings', 'Business and Finance', array['part:manager']::text[], 900),
  ('business_office', 'Import', 'Business and Finance', array['part:staff']::text[], 910),
  ('planning_funding', 'Settings', 'Planning and Funding', array[]::text[], 900),
  ('planning_funding', 'Import', 'Planning and Funding', array[]::text[], 910),
  ('hr', 'Signatures', 'Human Resources', array[]::text[], 920),
  ('hr', 'Settings', 'Human Resources', array[]::text[], 900),
  ('hr', 'Import', 'Human Resources', array[]::text[], 910),
  ('campus', 'Signatures', 'Employee', array[]::text[], 920),
  ('learning', 'Signatures', 'Teaching and Learning', array[]::text[], 920),
  ('learning', 'Settings', 'Teaching and Learning', array[]::text[], 900),
  ('learning', 'Import', 'Teaching and Learning', array[]::text[], 910),
  ('student_records', 'Signatures', 'Student Records', array[]::text[], 920),
  ('student_records', 'Settings', 'Student Records', array[]::text[], 900),
  ('student_records', 'Import', 'Student Records', array[]::text[], 910),
  ('elevate', 'Signatures', 'Elevate', array[]::text[], 920),
  ('elevate', 'Settings', 'Elevate', array['role:office']::text[], 900),
  ('elevate', 'Import', 'Elevate', array['role:office']::text[], 910),
  ('technology', 'Signatures', 'Technology', array[]::text[], 920),
  ('technology', 'Settings', 'Technology', array[]::text[], 900),
  ('governance', 'Signatures', 'Board and Governance', array[]::text[], 920),
  ('governance', 'Settings', 'Board and Governance', array['part:manager']::text[], 900),
  ('governance', 'Import', 'Board and Governance', array['part:staff']::text[], 910),
  ('public_information', 'Signatures', 'Public Information', array[]::text[], 920),
  ('public_information', 'Settings', 'Public Information', array['part:manager']::text[], 900),
  ('communications', 'Signatures', 'Communications', array[]::text[], 920),
  ('communications', 'Settings', 'Communications', array['part:manager']::text[], 900),
  ('communications', 'Import', 'Communications', array['part:staff']::text[], 910);


-- ------------------------------------------------------------------------------------------------ who sees which
-- The website's menu rule for these four screens: the superintendent reads every screen; a screen with needs opens
-- for any one of them; a screen with none opens for the stack's own staff. Signatures is the person's own envelopes,
-- so it is open to every member of staff under the Employee Stack.
create or replace function _app_shared_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare s app_shared_screens; parts jsonb; roles jsonb := '[]'; n text;
begin
  select * into s from app_shared_screens where stack = p_stack and screen = p_screen;
  if not found or current_person_id() is null then return false; end if;
  if p_stack = 'campus' and p_screen = 'Signatures' then return _answer_staff(); end if;
  parts := coalesce(stack_parts(p_stack), '[]');
  if parts ? 'reader' then return true; end if;
  if coalesce(array_length(s.needs, 1), 0) = 0 then return parts ? 'staff'; end if;
  if p_stack = 'elevate' and exists (select 1 from unnest(s.needs) x where x like 'role:%') then roles := coalesce(elevate_roles(), '[]'); end if;
  foreach n in array s.needs loop
    if n like 'part:%' and parts ? substr(n, 6) then return true; end if;
    if n like 'role:%' and roles ? substr(n, 6) then return true; end if;
  end loop;
  return false;
end $$;
revoke all on function _app_shared_may(text, text) from public, anon, authenticated;

-- A screen's rule may now take the stack and the screen, so one rule serves every stack's shared screens.
create or replace function my_app_areas() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s app_screens; ok boolean; out jsonb := '[]'; args int; fn text;
begin
  if current_person_id() is null then return '[]'; end if;
  for s in select * from app_screens order by area, sort, title loop
    ok := true;
    if s.may is not null then
      select p.pronargs, p.proname into args, fn from pg_proc p where p.oid = s.may;
      begin
        if args = 2 then execute format('select coalesce(%I(%L, %L), false)', fn, s.stack, s.screen) into ok;
        else execute format('select coalesce(%s, false)', s.may::text) into ok; end if;
      exception when others then ok := false; end;
    end if;
    if ok then out := out || jsonb_build_array(jsonb_build_object('stack', s.stack, 'screen', s.screen, 'area', s.area,
                                                                  'title', s.title, 'symbol', s.symbol)); end if;
  end loop;
  return (select coalesce(jsonb_agg(jsonb_build_object('area', a, 'screens', x) order by a), '[]')
            from (select e ->> 'area' a, jsonb_agg(e - 'area') x from jsonb_array_elements(out) e group by e ->> 'area') g);
end $$;
grant execute on function my_app_areas() to authenticated;
revoke execute on function my_app_areas() from public, anon;

select _register_app_screen('work_orders', 'Signatures', 'Maintenance', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('work_orders', 'Settings', 'Maintenance', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('work_orders', 'Import', 'Maintenance', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('facility_rentals', 'Signatures', 'Facility Rentals', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('facility_rentals', 'Settings', 'Facility Rentals', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('facility_rentals', 'Import', 'Facility Rentals', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('projects', 'Signatures', 'Projects', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('projects', 'Settings', 'Projects', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('projects', 'Import', 'Projects', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('energy', 'Signatures', 'Energy', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('energy', 'Settings', 'Energy', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('energy', 'Import', 'Energy', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('transportation', 'Import', 'Transportation', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('transportation', 'Settings', 'Transportation', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('safety', 'Setup', 'Safety and Security', 'Safety setup', 'checklist', '_app_shared_may(text,text)', 930);
select _register_app_screen('safety', 'Import', 'Safety and Security', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('safety', 'Settings', 'Safety and Security', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('business_office', 'Signatures', 'Business and Finance', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('business_office', 'Settings', 'Business and Finance', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('business_office', 'Import', 'Business and Finance', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('planning_funding', 'Settings', 'Planning and Funding', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('planning_funding', 'Import', 'Planning and Funding', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('hr', 'Signatures', 'Human Resources', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('hr', 'Settings', 'Human Resources', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('hr', 'Import', 'Human Resources', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('campus', 'Signatures', 'Employee', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('learning', 'Signatures', 'Teaching and Learning', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('learning', 'Settings', 'Teaching and Learning', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('learning', 'Import', 'Teaching and Learning', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('student_records', 'Signatures', 'Student Records', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('student_records', 'Settings', 'Student Records', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('student_records', 'Import', 'Student Records', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('elevate', 'Signatures', 'Elevate', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('elevate', 'Settings', 'Elevate', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('elevate', 'Import', 'Elevate', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('technology', 'Signatures', 'Technology', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('technology', 'Settings', 'Technology', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('governance', 'Signatures', 'Board and Governance', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('governance', 'Settings', 'Board and Governance', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('governance', 'Import', 'Board and Governance', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);
select _register_app_screen('public_information', 'Signatures', 'Public Information', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('public_information', 'Settings', 'Public Information', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('communications', 'Signatures', 'Communications', 'Signatures', 'signature', '_app_shared_may(text,text)', 920);
select _register_app_screen('communications', 'Settings', 'Communications', 'Settings', 'gearshape', '_app_shared_may(text,text)', 900);
select _register_app_screen('communications', 'Import', 'Communications', 'Bulk import', 'square.and.arrow.down.on.square', '_app_shared_may(text,text)', 910);

-- ------------------------------------------------------------------------------------------------ Settings
-- The settings in a stack's categories, with who owns each and whether this person may change it (setting_problem,
-- the rule set_setting runs). Read by anyone on staff, as the website's settings table is.
create or replace function my_stack_settings(p_stack text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare rows jsonb;
begin
  if current_person_id() is null or coalesce(current_level(), -1) not between 1 and 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in as district staff to see settings. Ask your administrator if you should have access.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
           'key', s.key, 'label', coalesce(s.label, s.key), 'category', s.category, 'value', s.value, 'value_type', s.value_type,
           'options', s.options, 'min', s.min_value, 'max', s.max_value, 'basis', s.basis, 'description', s.description,
           'owner', case when s.owner = 'architect' then 'System Architect' when s.owner = 'cfo' then 'Finance chief'
                         when s.owner = 'board' then 'Board action'
                         when s.owner like 'department:%' then 'Director or chief of ' || coalesce(
                           (select o.name from org_units o where o.id = split_part(s.owner, ':', 2)),
                           initcap(replace(split_part(s.owner, ':', 2), '_', ' ')))
                         else coalesce(s.owner, '') end,
           'why_not', setting_problem(s.key)) order by s.category, s.key), '[]')
    into rows
    from settings s join app_stack_settings c on c.category = s.category and c.stack = p_stack;
  return jsonb_build_object('allowed', true, 'settings', rows);
end $$;
grant execute on function my_stack_settings(text) to authenticated;
revoke execute on function my_stack_settings(text) from public, anon;

-- ------------------------------------------------------------------------------------------------ Bulk import
-- The import kinds a stack loads, with their columns. import_rows checks who may load each one, row by row.
create or replace function my_import_kinds(p_stack text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or coalesce(current_level(), -1) not between 1 and 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in as district staff to load sheets. Ask your administrator if you should have access.');
  end if;
  return jsonb_build_object('allowed', true, 'kinds', (
    select coalesce(jsonb_agg(jsonb_build_object('kind', k.kind, 'title', k.title, 'description', k.description,
                                                 'who', k.who, 'columns', k.columns) order by k.sort, k.title), '[]')
      from import_kinds k join app_stack_imports i on i.kind = k.kind and i.stack = p_stack));
end $$;
grant execute on function my_import_kinds(text) to authenticated;
revoke execute on function my_import_kinds(text) from public, anon;

-- ------------------------------------------------------------------------------------------------ Safety setup
-- The people a grant can name, for the person who may name them (the website reads the staff list for the same form).
create or replace function ss_grant_people() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not _ss_can('safety.grant.manage') then return null; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('value', p.id, 'label', p.full_name) order by p.full_name), '[]')
            from people p where p.active and p.level between 1 and 5);
end $$;
grant execute on function ss_grant_people() to authenticated;
revoke execute on function ss_grant_people() from public, anon;

select _hand_functions_to_app();
