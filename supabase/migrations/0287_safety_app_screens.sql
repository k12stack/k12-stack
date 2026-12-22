-- 0287: the rest of Safety and Security on the phone (batch 3 of the native rebuild plan, 2026-12-21). Calendar,
-- Drills, Plans, Committee, Audits and findings, People, Equipment, Threat teams, Events, Incidents, Evidence and
-- What the rules ask open in the app as native screens. Thomas, Dec 19: "I never want anything to be available on
-- the web and not the app." Each screen calls the same ss_ functions the website calls (0261 to 0269), which check
-- again who may read or change what and keep the read log. The threat process log and the reunification roster open
-- only by a grant given by name, as on the website; nothing from them goes to Siri, Spotlight, a widget or a notice.
--
-- The one new reader is the list of people the website's pickers offer (team members, an event's incident commander,
-- a finding's owner, the person on an appointment). The website reads the people table for it; the phone cannot, so
-- this returns the same names to the same people: staff who may open Safety and Security.

create or replace function ss_app_people() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or coalesce(current_level(), 0) < 1 or not _ss_sees_any() then
    return jsonb_build_object('allowed', false,
      'reason', 'The list of staff opens for Safety and Security staff and each campus''s principals. Ask the Safety and Security Director if you need it.');
  end if;
  return jsonb_build_object('allowed', true,
    'people', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name)
                          from (select id, full_name from people where active and level between 1 and 5
                                 order by full_name limit 3000) p), '[]'));
end $$;
revoke all on function ss_app_people() from public, anon;
grant execute on function ss_app_people() to authenticated;

-- ---------------------------------------------------------------- the phone's screens
-- The website's menu opens these to everyone Safety and Security opens for: the department and each campus's leads
-- (menu-rules.js gives them no needs). _ss_sees_any() (0275) is that rule, so it decides here; the People screen has
-- the menu's need (the stack's staff), so it follows the website's menu (_app_menu_may, 0281).
select _register_app_screen('safety', 'Calendar', 'Safety and Security', 'Safety calendar', 'calendar', '_ss_sees_any()', 15);
select _register_app_screen('safety', 'Drills', 'Safety and Security', 'Drills', 'figure.walk.motion', '_ss_sees_any()', 21);
select _register_app_screen('safety', 'Plans', 'Safety and Security', 'Emergency plans', 'doc.text', '_ss_sees_any()', 22);
select _register_app_screen('safety', 'Committee', 'Safety and Security', 'Safety committee', 'person.3', '_ss_sees_any()', 23);
select _register_app_screen('safety', 'Audits and findings', 'Safety and Security', 'Audits and findings', 'checklist.checked', '_ss_sees_any()', 24);
select _register_app_screen('safety', 'People', 'Safety and Security', 'Officers and training', 'person.badge.shield.checkmark', '_app_menu_may(text,text)', 25);
select _register_app_screen('safety', 'Equipment', 'Safety and Security', 'Safety equipment', 'flashlight.on.fill', '_ss_sees_any()', 26);
select _register_app_screen('safety', 'Threat teams', 'Safety and Security', 'Threat teams', 'person.2.circle', '_ss_sees_any()', 27);
select _register_app_screen('safety', 'Events', 'Safety and Security', 'Events', 'sportscourt', '_ss_sees_any()', 28);
select _register_app_screen('safety', 'Incidents', 'Safety and Security', 'Incidents', 'exclamationmark.bubble', '_ss_sees_any()', 29);
select _register_app_screen('safety', 'Evidence', 'Safety and Security', 'Evidence and reports', 'folder', '_ss_sees_any()', 31);
select _register_app_screen('safety', 'What the rules ask', 'Safety and Security', 'What the rules ask', 'book.closed', '_ss_sees_any()', 40);

select _hand_functions_to_app();
