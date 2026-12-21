-- 0285: the Energy Management Stack's website screens on the phone (batch 3 of the native rebuild, 2026-12-21).
-- Command center, Equipment, Accounts and meters, Bills, and Budget and forecast, each rebuilt for the phone. Every one
-- reads the same server function as the website (energy_command_center, energy_equipment_overview,
-- energy_accounts_overview, energy_bills_overview, energy_budget_overview, meter_profile, point_history), which
-- checks energy.view; every change is the stack's own function, which checks the person's authority again.
--
-- Kept on the website on purpose, and said so on the phone:
--   * Entering a bill, keying a received document, its lines, the second person's review and "Send for payment":
--     these make a bill ready to be paid or send it to Business and Finance as a requisition (Accounts Payable steps).
--   * "Add a gateway": the setup code is a device credential shown once.
--   * Loading a paste of meter readings: a bulk paste, kept with the website's import tools.
-- On the phone: acknowledging and closing exceptions, running the checks, naming points, adding equipment, a
-- connection, a provider, a building, an account or a meter, removing a gateway, setting a weather station, setting a
-- building's monthly utility budget (energy.budget.set: an Energy staff planning number, no money moves), and sending
-- a photo or PDF of a bill to wait for keying (it is filed once, and keying it is still a person's step on the website).

-- A bill's photo or PDF from the phone: the file is already in the district's document bucket (document_upload_path);
-- it is filed once as a document and waits on the Bills screen to be keyed. Nothing is entered, approved or paid.
create or replace function energy_app_bill_upload(p_doc jsonb, p_file_name text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('energy.data.enter', 'energy'); d jsonb; name_ text := nullif(left(trim(coalesce(p_file_name, '')), 200), '');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_doc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a photo or PDF of the bill. Then send it again.'); end if;
  d := _uploaded_doc(p_doc, coalesce(name_, 'Utility bill'), 'utility_bill', '[]'::jsonb);
  if d is null or not coalesce((d ->> 'allowed')::boolean, false) then
    return coalesce(d, jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'));
  end if;
  return receive_bill_document((d ->> 'id')::uuid, coalesce(name_, 'Utility bill'), 'upload');
end $$;
grant execute on function energy_app_bill_upload(jsonb, text) to authenticated;
revoke execute on function energy_app_bill_upload(jsonb, text) from public, anon;

-- The screens, shown the way the website's menu shows them (0281).
select _register_app_screen('energy', 'Command center', 'Energy', 'Energy command center', 'bolt.circle', '_app_menu_may(text,text)', 10);
select _register_app_screen('energy', 'Equipment', 'Energy', 'Equipment', 'fan', '_app_menu_may(text,text)', 20);
select _register_app_screen('energy', 'Accounts and meters', 'Energy', 'Accounts and meters', 'gauge.with.dots.needle.50percent', '_app_menu_may(text,text)', 30);
select _register_app_screen('energy', 'Bills', 'Energy', 'Utility bills', 'doc.text.magnifyingglass', '_app_menu_may(text,text)', 40);
select _register_app_screen('energy', 'Budget and forecast', 'Energy', 'Budget and forecast', 'chart.line.uptrend.xyaxis', '_app_menu_may(text,text)', 50);

select _hand_functions_to_app();
