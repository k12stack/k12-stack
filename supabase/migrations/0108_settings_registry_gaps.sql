-- Every setting a server function reads is in the settings registry (work order 2026-12-01, task 10).
-- core/tests/settings_registry.test.sql found two gaps.
--
-- 1. The Information Technology Stack's four settings were registered only by the demo seed (demo_it.sql), so a
--    district built from the migrations never had them: the functions silently used their built-in fallbacks and
--    nobody could see or change them. Registered here for every organization, with the seed's own wording and
--    values. (0106 fixed the same kind of gap for the stack's catalog status.)
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Technology', v.label, v.value_type, 'department:technology'
  from organizations o, (values
  ('it_response_hours', '{"Critical":4,"High":8,"Medium":24,"Low":72}'::jsonb, 'District service levels for IT tickets, by priority.', 'IT response time by priority (hours)', 'object'),
  ('it_categories', '["Device","Network","Account and access","Software","Classroom AV","Printing"]'::jsonb, 'District practice.', 'IT ticket categories', 'list'),
  ('it_nearby_miles', '2'::jsonb, 'District practice: how far to look for other open tickets near a technician.', 'Nearby ticket radius (miles)', 'number'),
  ('it_labor_rate', '32'::jsonb, 'Used for job cost when a person has no approved hourly rate in HR.', 'Default IT labor rate ($ per hour)', 'number')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

-- 2. _app_url() (0063, the address in a substitute's one-tap job link) read a setting called app_url that was never
--    registered, so it always fell back to https://app.k12stack.org. The registry already has the setting meant for
--    exactly this: portal_base_url (0075), "the address every portal link and email link starts with". _app_url()
--    now reads it, so a district on its own server sets its address once and the sub links follow.
create or replace function _app_url() returns text language sql stable security definer set search_path = public as $$
  select rtrim(coalesce(nullif(_setting('portal_base_url') #>> '{}', ''), 'https://app.k12stack.org'), '/')
$$;

select _hand_functions_to_app();
