# Transportation

The Transportation Stack (`transportation`; module `transportation`; department Transportation). Work order
`docs/work-orders/2026-12-12-transportation.md`; design `docs/design/transportation.md`; sources
`docs/knowledge-base/transportation/`. Phase 1 (0226) is the rules, read. Phase 2 (0227) is the foundation and makes
the stack live.

Who rides, from which stop, on which run, on which bus, with which driver. Built by hand in this phase.

    depot -> vehicle and driver -> route (a bus's day) -> run (one bus, one direction, one bell) -> stop -> rider

## Rules
- **A rider is never a copy.** `tr_riders` holds the student's id, the campus from the enrollment event, and what is
  only transportation's. No name, grade, address or guardian is stored. Names are read from Student Records when a
  screen asks, through the share that stack controls (`student_share('transportation.riders')`, 0152). With the
  share off the screens say so, show riders without names, and `tr_sync_riders` adds no one.
- **Riders arrive by event.** `transportation_on_student` listens to `student.enrollment.started`,
  `student.enrollment.ended` and `student.court_order.reviewed`. A campus change ends the old runs ("Changed campus")
  and lists the rider for a person to look at. A reviewed court order lists the rider too. A person clears the flag
  with a note (`tr_clear_review`). `tr_sync_riders` brings in a district that turns the stack on mid-year.
- **Home and stop are restricted** (design rule 6). No list returns a home point, an address, a rider's stop or who
  may pick up. `tr_rider_reveal` opens them for one rider, for Specialist and above, with a reason of ten characters
  or more, and writes each opening to `tr_reveals`. The address is read from the share at that moment and never
  stored. The event `transportation.rider.assigned` carries ids only.
- **Eligibility waits for a person.** `tr_record_eligibility` records a category, the distance and how it was
  measured, and says "Pause and confirm". A Manager or above confirms (`tr_confirm_eligibility`). Two or more miles
  is not confirmed with no distance, with a built-in estimate, or with a measurement under two miles. A hazardous
  area needs the board policy area named; the policy itself is not in the system yet. Earlier answers are kept; one
  is current. **No function or screen says a rider is eligible for funding.**
- **Plan-required transportation and school of origin are not recorded yet.** Both are refused here. They come as
  restricted records in a later phase, after counsel.
- **A driver is a person.** `tr_drivers` points at `people`. Only a person with a role in the Transportation
  department can be named, by a Manager or above. Licences, certificates and physicals stay in Human Resource and
  are not shown; nothing here says a driver may drive. Drivers hold the Clerk role and open no office screen.
- **Bell times are entered by Transportation.** A tier is a name, a morning and an afternoon bell, and campuses.
  Campus bell schedules are not in the system; every read says so (`bells_from`).
- **More riders than seats is shown, not refused.** The run shows "Over" beside what was read (Transp. Code
  545.426, `road.door_capacity`). A person reads it.
- **One vehicle, one route. One driver, one route.** A route in use does not share its vehicle or its driver.
  A run with riders is not moved to another campus, direction or route until they are moved.
- **Screens read server functions.** `authenticated` has no select on any district `tr_` table.
- **What the rules ask is data** (0226): `tr_sources`, `tr_requirements`. Nine sources were not read and say so.
  Nothing rests on them. No attorney has reviewed any reading.

## Authority (department Transportation)
`transportation.view` Specialist and above, and chiefs and the superintendent (level 4). Reading is not leave to open a
rider's home or stop: that takes `transportation.rider.reveal`, which the chief Transportation reports to also holds,
as the chain of command gives it everywhere. No one confirms a category they recorded themselves. `transportation.fleet.manage`, `transportation.route.manage`, `transportation.rider.reveal`,
`transportation.eligibility.record`: Specialist. `transportation.driver.manage`,
`transportation.eligibility.confirm`: Manager.

## After it is applied
Load the demo seeds once more after 0227 (`scripts/load-demo.sh`, by the owner's yes: a reload is not additions
only). The seed makes the demo district's Transportation department and ties the role rules to it. A new district
copies its role rules from the demo district, so until the reload a district that picks this stack gets none.

## Data
District tables (behind the wall, legal-hold guarded): `tr_depots`, `tr_vehicles`, `tr_drivers`, `tr_tiers`,
`tr_stops`, `tr_routes`, `tr_runs`, `tr_run_stops`, `tr_riders`, `tr_eligibility`, `tr_assignments`, `tr_reveals`.
Universal tables (global, written only by migrations): `tr_sources`, `tr_requirements`.
Student and campus columns are foreign keys (`students`, `records`), so a sandbox copy renumbers them.

## Events
Published: `transportation.rider.assigned` `{rider, run, direction, on}`. Listens to `student.enrollment.started`,
`student.enrollment.ended`, `student.court_order.reviewed`. No notices yet.
Import kinds: `transportation_vehicles`, `transportation_stops`, `transportation_runs`.

## Settings
None yet. Settings is off the menu until there is one.

## Tests
`tests/rules.test.sql` (0226): the sources and items, and that nothing unread is counted.
`tests/foundation.test.sql` (0227): who opens what; depots, vehicles, drivers; tiers, stops, routes, runs; riders by
share and by event; no copied names; the reveal and its log; eligibility and its refusals; assignments, the event's
payload, capacity; campus change and court order; the three import kinds.

## Not built
Maps and dragging a stop (phase 3). Measured distance, hazardous areas tied to board policy, geocoding (phase 4).
Scenarios, versions and undo of a route edit, optimisation (phase 5). Live positions, Dispatch, the parent card
(phase 6). Inspections, credential expiry from Human Resource, "may this driver drive" (phase 7). Trips (phase 8).
Special transportation, school of origin and incidents (phase 9, after counsel). State reports and cost (phase 10).
The campus's own view of its riders (decision T7) and a separate Fleet department. The one-time seat belt report
of Transp. Code 547.701(f) is not tracked.
