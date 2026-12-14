# Transportation

The Transportation Stack (`transportation`; module `transportation`; department Transportation). Work order
`docs/work-orders/2026-12-12-transportation.md`; design `docs/design/transportation.md`; sources
`docs/knowledge-base/transportation/`. Phase 1 (0226) is the rules, read. Phase 2 (0227) is the foundation and makes
the stack live. Phase 3 (0228) is the map: stops and runs drawn, a stop moved by dragging, every edit a version with
undo. Phase 4 (0229) is distance and eligibility: a built-in estimate, the board's hazardous-area policy and its
areas as shapes, the landmark each campus is measured to, and a check card for each rider.

Who rides, from which stop, on which run, on which bus, with which driver. Built by hand, and drawn on a map.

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
  measured, and says "Pause and confirm". A Manager or above confirms (`tr_confirm_eligibility`). Earlier answers
  are kept; one is current. **No function or screen says a rider is eligible for funding.**
- **An estimate never decides** (0229, design rule 4). The built-in estimate is a straight line from the home point
  to the campus's point, times `transportation_estimate_factor` (1.3 by default). The server works it out; a person
  cannot type one, and cannot type a routing engine's answer (no routing worker is connected, and the provider
  setting offers only the built-in estimate). Two or more miles is not confirmed with no distance, with an estimate,
  or with a measurement under two miles. Not eligible, the answer that leaves a student without a ride, is not
  confirmed on an estimate either; at a measured two miles or more it can be confirmed (the reason can be something
  other than distance) and the card asks a person to look. District choice does not rest on a distance. A typed
  distance has two decimal places at most and is kept as typed: 1.996 is refused, not rounded up to 2.
- **A hazardous area is one the district drew from its board's policy** (0229, principle 5). `tr_hazard_policies`
  holds the policy's title, the day the board adopted it, where the adopted document is kept, and an end date if it
  has one. A second person confirms the policy, and not before its adoption date. `tr_hazard_areas` holds each
  area's name, kind (hazardous traffic conditions, high risk of violence), the board's words for why, and its shape
  as corners. **The areas are part of what the second person confirmed**: adding an area, changing one, moving one
  to another policy, or taking the end date off an ended policy sends a confirmed policy back to wait for a second
  person (`_tr_policy_reopen`), and whoever made the change is not that person. Ending a policy and taking an area
  out of use take something away, so one person may. A Hazardous area answer is confirmed only when it names an area that is in use, whose policy is
  confirmed, adopted and not ended. A typed sentence is no longer enough (phase 2 allowed one). The document itself
  is not stored, the ten percent limit on hazardous-area miles is not worked out, and nothing here says an area
  counts for funding: the check card says what the record shows and which rule item it was read from.
- **Each campus is measured to one point.** Transportation can set the landmark it measures to at a campus
  (`tr_set_campus_point`, `tr_campus_points`), so every distance ends at the same place. Where none is set the point
  on the campus's own record is used; the campus's record is never changed. Each change of a landmark is written
  to the audit log with the point (`transportation.campus_point.set`), and the Map screen shows who set it and
  when, because moving it changes every estimate for that campus. The district writes its own measuring
  standard in `transportation_measuring_standard`, and the check card quotes it.
- **The check card shows the work** (`tr_eligibility_check`). For one rider: the home point is on record, the campus
  point and where it came from, the estimate and its factor, the policy behind the rider's area, whether the home
  point is inside that area (only while the area's policy is confirmed, so a redrawn shape tells no one where a home
  is before a second person has seen it), and whether the record agrees with the estimate. Opening a card is not
  logged as a reveal: it shows a distance, which the rider list already shows. Each line is passed, failed or a
  warning, with the fix. The card carries no coordinates and no address. Record and Confirm open from the card.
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
- **The map carries no rider** (0228). `tr_map` returns depots, stops with a boarding count, runs as straight lines
  between their stops in order, and the recent changes. No rider, home point or address is in it. A straight line is
  not the road the bus drives and the screen says so. A rider's home point reaches a map only inside the reveal
  dialog, after the opening is on record, and that view is not remembered.
- **Every stop and run-stop edit is a version** (`tr_versions`, design principle: undo). A trigger on `tr_stops`
  writes one for an add, a move, a rename, taking out of use and putting back; `tr_set_run_stops` writes one for a
  run's stops and times. `tr_undo` puts back what a change replaced, only while the thing is still as that change
  left it, and is itself a version that can be undone ("Redid: ..."). Undoing an added stop takes it out of use;
  nothing is deleted. One rule (`_tr_undo_refusal`) both refuses an undo and decides where the screen offers one, so
  Undo is shown only where it will work. Route and run header fields are not versioned yet (phase 5).
- **A stop is moved by picking it, dragging one pin and pressing save** (`tr_move_stop`), or by typing a point from
  the list, which is the keyboard path. The map is north up. When the map library or the device cannot draw, the
  screen says so and the lists still do everything.
- **The background is the district's own file or nothing** (decision T1). `transportation_map_background` is None by
  default: stops and runs on a plain ground. With District map file, `transportation_map_file` must be a plain https
  address ending `.pmtiles` (no query, no fragment), so the content policy does not change. The browser reads the
  file only from this site or from the district's own project (`fileOk` and `own` in `app/maps.js`); a file on any
  other host is not read, whatever the setting holds, because the content policy allows other hosts for other
  features. The database checks the shape of the address and does not know the project's address. The credit a map
  file asks for is printed under the map as plain words. The map library
  (MapLibre, in `app/vendor/`) is loaded only by the Map screen and the reveal dialog, and fetches nothing else.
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
Load the demo seeds once more after 0227, 0228 and 0229 (`scripts/load-demo.sh`, by the owner's yes: a reload is not
additions only). The transportation seed runs once per district: where an earlier build of it has already been
loaded, it adds nothing, so phase 4's sample policy, area and campus landmarks arrive only with a first load. The
seed places each sample home to fit its category and records the distances from the same geometry the check card
uses, so every sample card agrees with its record. The reload also writes the demo's map history (ten changes, one sample move of a stop). A street
background for the demo is a separate step: a map file built for the demo's area and placed in the project's
storage, then the two settings. Until then the demo map shows stops and runs on a plain ground. The seed makes the demo district's Transportation department and ties the role rules to it. A new district
copies its role rules from the demo district, so until the reload a district that picks this stack gets none.

## Data
District tables (behind the wall, legal-hold guarded): `tr_depots`, `tr_vehicles`, `tr_drivers`, `tr_tiers`,
`tr_stops`, `tr_routes`, `tr_runs`, `tr_run_stops`, `tr_riders`, `tr_eligibility`, `tr_assignments`, `tr_reveals`,
`tr_versions` (0228; holds no ids inside its before and after, so a sandbox copy renumbers it), `tr_hazard_policies`,
`tr_hazard_areas`, `tr_campus_points` (0229).
Universal tables (global, written only by migrations): `tr_sources`, `tr_requirements`.
Student and campus columns are foreign keys (`students`, `records`), so a sandbox copy renumbers them.

## Events
Published: `transportation.rider.assigned` `{rider, run, direction, on}`. Listens to `student.enrollment.started`,
`student.enrollment.ended`, `student.court_order.reviewed`. No notices yet.
Import kinds: `transportation_vehicles`, `transportation_stops`, `transportation_runs`.

## Settings
Category Transportation, owned by the department (Manager and above open the screen): `transportation_map_background`
(None, District map file) and `transportation_map_file`; `transportation_distance_provider` (Built-in estimate is
the only choice until a routing worker is connected), `transportation_estimate_factor` (1 to 2, default 1.3) and
`transportation_measuring_standard` (0229).

## Tests
`tests/rules.test.sql` (0226): the sources and items, and that nothing unread is counted.
`tests/foundation.test.sql` (0227): who opens what; depots, vehicles, drivers; tiers, stops, routes, runs; riders by
share and by event; no copied names; the reveal and its log; eligibility and its refusals; assignments, the event's
payload, capacity; campus change and court order; the three import kinds.
`tests/maps.test.sql` (0228): the two settings; a version for each kind of stop edit and for a run's stops; undo, its
refusals and where it is offered; the map carries no rider; the file address rule; a second district sees nothing.
Not checked there: the import leaving a version, the legal-hold refusal on a run's stops, two people undoing at once.
`tests/distance.test.sql` (0229): the three settings; the estimate and that it cannot be typed; the policy, its
second person and its dates; areas, their shapes and taking one out of use; the campus landmark; the check card and
that it carries no point; what is and is not confirmed for each category; a second district sees nothing.
`core/tests/superintendent_reads_demo.test.sql` checks the demo: all 70 sample cards agree with their records.
`app/tests/maps.test.mjs`: typed corners, areas and campus points as shapes, the map's shapes and style, that a map file is read only from the district's own storage
or this site, the vendored files' checksums, that nothing loads the map library at first load. The Map screen itself is exercised only by `app/tests/smoke.mjs` on GitHub.

## Not built
A street background for the demo (needs a map file in storage). Runs drawn along roads and distance along roads
(a routing worker, phase 5). Geocoding (decision T2: not built). Drawing an area by clicking on the map: corners
are typed. The adopted policy as a stored file. Hazardous-area miles and the ten percent limit (phase 10). Scenarios, versions of a route's own fields,
optimisation (phase 5). Live positions, Dispatch, the parent card
(phase 6). Inspections, credential expiry from Human Resource, "may this driver drive" (phase 7). Trips (phase 8).
Special transportation, school of origin and incidents (phase 9, after counsel). State reports and cost (phase 10).
The campus's own view of its riders (decision T7) and a separate Fleet department. The one-time seat belt report
of Transp. Code 547.701(f) is not tracked.
