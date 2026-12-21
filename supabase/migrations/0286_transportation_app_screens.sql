-- 0286: the Transportation Stack's website screens on the phone (batch 3 of the native rebuild, 2026-12-21).
-- Overview, Riders, Stops and routes, Map, Drivers, Fleet, Trips, Special transportation, Incidents and What the rules
-- ask, each rebuilt for the phone. No new reader: every screen reads the same server function the website reads
-- (tr_overview, tr_riders, tr_routes, tr_run, tr_map, tr_hazards, tr_live, tr_drivers, tr_coverage, tr_fleet, tr_trips,
-- tr_trip, tr_trip_rates, tr_special, tr_drills, tr_incidents, tr_incident, tr_collision_report, tr_rules_overview),
-- and every change is the stack's own function, which checks the person's authority again. Riders and Special
-- transportation open student records, so the phone shows the district's record notice first (record_notice,
-- acknowledge_record_notice, 0224), as the website does (app/need-to-know.js).
--
-- Kept on the website on purpose: State reports (a report is filed in the State's own system). Nothing on these
-- screens sends money out: a trip's estimate and its rates are Transportation's planning numbers, and Finance hears of
-- each approval on its own screens.

-- Who sees each screen in the phone's Areas list. The website's menu shows every Transportation screen to the stack's
-- staff (0281), and each office screen then says "Your role does not include the Transportation office screens" to a
-- driver. On the phone a screen that would only say that is left out: the office screens need transportation.view,
-- Special transportation needs transportation.special.manage, as the screens' own functions do. Trips and Incidents
-- stay as the menu has them, since any staff member asks for a trip bus and reports an incident.
create or replace function _tr_app_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
begin
  if p_stack is distinct from 'transportation' or not _app_menu_may(p_stack, p_screen) then return false; end if;
  if p_screen in ('Trips', 'Incidents') then return true; end if;
  if p_screen = 'Special transportation' then return _tr_can('transportation.special.manage'); end if;
  return _tr_can('transportation.view');
end $$;
revoke all on function _tr_app_may(text, text) from public, anon, authenticated;

-- The screens, shown the way the website's menu shows them (0281), less the office screens a person could not open.
select _register_app_screen('transportation', 'Overview', 'Transportation', 'Transportation overview', 'bus.fill', '_tr_app_may(text,text)', 10);
select _register_app_screen('transportation', 'Riders', 'Transportation', 'Riders', 'person.2', '_tr_app_may(text,text)', 20);
select _register_app_screen('transportation', 'Stops and routes', 'Transportation', 'Stops and routes', 'point.topleft.down.to.point.bottomright.curvepath', '_tr_app_may(text,text)', 30);
select _register_app_screen('transportation', 'Map', 'Transportation', 'Transportation map', 'map', '_tr_app_may(text,text)', 40);
select _register_app_screen('transportation', 'Drivers', 'Transportation', 'Drivers', 'person.crop.rectangle.stack', '_tr_app_may(text,text)', 50);
select _register_app_screen('transportation', 'Fleet', 'Transportation', 'Fleet', 'bus.doubledecker', '_tr_app_may(text,text)', 60);
select _register_app_screen('transportation', 'Trips', 'Transportation', 'Trips', 'figure.walk.motion', '_tr_app_may(text,text)', 70);
select _register_app_screen('transportation', 'Special transportation', 'Transportation', 'Special transportation', 'figure.roll', '_tr_app_may(text,text)', 80);
select _register_app_screen('transportation', 'Incidents', 'Transportation', 'Bus incidents', 'exclamationmark.bubble', '_tr_app_may(text,text)', 90);
select _register_app_screen('transportation', 'What the rules ask', 'Transportation', 'What the rules ask', 'books.vertical', '_tr_app_may(text,text)', 100);

select _hand_functions_to_app();
