-- Demo district: work procedures with their safety reminders, for Maintenance and IT (0277). Synthetic only; never
-- run in a real district. Each one is flagged sample. These are plain examples of the kind a district writes; a
-- real district loads its own, checked by its safety officer.
-- Shows: "How do I work on a roof safely" read out by Siri with the safety reminders first, and an IT procedure
-- that only Technology staff are offered.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from work_procedures where org_id = t) then return; end if;   -- run once

  insert into work_procedures (app, title, keywords, safety, steps, sample, org_id) values
  ('work_orders', 'Roof access',
   array['roof', 'roof hatch', 'rooftop', 'roof leak', 'gutter'],
   array['Walk slowly, because roofs can be slick.',
         'Tell your supervisor or the campus office before you go up, and when you come down.',
         'Stay at least six feet from any edge or skylight unless you are tied off.',
         'Lock the roof hatch as you leave.'],
   array['Check the weather first and stay off the roof in rain, ice or high wind.',
         'Set the ladder on firm ground and have someone hold it, or tie it off at the top.',
         'Carry tools in a bag so both hands are free on the ladder.',
         'Note anything you find in the work order before you come down.'],
   true, t),
  ('work_orders', 'Rooftop unit not cooling',
   array['rtu', 'rooftop unit', 'not cooling', 'air conditioning', 'hvac', 'too warm', 'too hot'],
   array['Lock out and tag out the unit at its disconnect before you open a panel.',
         'Follow the roof access steps, and lock the roof hatch as you leave.'],
   array['Check the thermostat setting and schedule for the room first.',
         'Check the filters and replace any that are dirty.',
         'Look at the condenser coil for debris and the belt for wear.',
         'Check for a tripped breaker, and do not reset it more than once.',
         'If it still does not cool, record what you checked and ask for a second technician.'],
   true, t),
  ('work_orders', 'Reset a tripped breaker',
   array['breaker', 'tripped', 'no power', 'electrical panel', 'outlet dead'],
   array['Stand to the side of the panel, keep one hand free, and wear your gloves.',
         'If the breaker is hot, smells burnt or trips again at once, leave it off and call your supervisor.'],
   array['Unplug or switch off what is on the circuit.',
         'Move the breaker fully to off, then back to on.',
         'Turn things back on one at a time and watch for a trip.',
         'Record the panel and circuit number in the work order.'],
   true, t),
  ('technology', 'Projector or display not showing',
   array['projector', 'display', 'no picture', 'screen blank', 'panel', 'tv'],
   array['Use a stepladder, not a chair or desk, to reach a ceiling projector.',
         'Let a projector cool for ten minutes before you touch the lamp.'],
   array['Check that the display is on and set to the right input.',
         'Reseat the video cable at both ends, or try another cable.',
         'Restart the teacher''s device with the cable connected.',
         'If the lamp light is on, record the lamp hours and request a lamp.'],
   true, t),
  ('technology', 'Work in a network closet',
   array['network closet', 'idf', 'mdf', 'switch', 'closet', 'patch panel', 'network down'],
   array['Tell the campus office you are in the closet, and keep the door propped while you work.',
         'Do not lift or move ceiling tiles marked as containing asbestos; call Maintenance first.'],
   array['Check the switch lights for the ports that are down.',
         'Trace the patch cable from the port to the room before you move anything.',
         'Record any cable you moved in the ticket.',
         'Lock the closet when you leave.'],
   true, t);
end $seed$;
