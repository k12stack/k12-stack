# Transportation

The Transportation Stack (`transportation`; module `transportation`; department Transportation). Work order
`docs/work-orders/2026-12-12-transportation.md`; design `docs/design/transportation.md`; sources
`docs/knowledge-base/transportation/`. Phase 1 (0237) is the rules, read. Phase 2 (0238) is the foundation and makes
the stack live. Phase 3 (0239) is the map: stops and runs drawn, a stop moved by dragging, every edit a version with
undo. Phase 4 (0240) is distance and eligibility: a built-in estimate, the board's hazardous-area policy and its
areas as shapes, the landmark each campus is measured to, and a check card for each rider. Phase 5 (0241) is
scenarios: a proposed set of runs kept apart from what is in force, compared, driven as a dry run, published a
campus or a tier at a time, and rolled back if it has to be. Its routing worker (0242) is a program the district runs
on its own server that measures a draft's runs on real roads; it receives points and counts, never a name. Phase 6
(0243) is live: where each bus is, each run's state against its stop times, a late run told to Transportation once,
planned against actual, and the parent's bus card in the family portal. The built-in simulator drives the runs until
a district connects Zonar. Phase 7 (0244) is drivers and the fleet: whether a driver may be put on a route, read from
Human Resource's records; cover for a driver who is off; pre-trip and post-trip inspections as to-dos in the driver's
App, a failed item opening a repair in Work Order; odometer and fuel readings. Phase 8 (0245) is trips: a field or
activity trip asked for by staff, priced from the district's own rates, given buses and drivers, approved, and
recorded after. Phase 9 (0246) is special transportation and incidents: what a rider's plan requires of the ride, kept
locked and opened one rider at a time; aides named on runs; incidents on a bus, a behavior incident sent to the
student's campus for discipline; the collision facts Education Code 34.015 asks; and the district's drill log. Phase 10 (0247) is State reports:
worksheets for the Route Services and Operations reports worked out from the year's records, cost per mile and per
rider marked to check, and reminders for the due dates a person confirmed. The system does not file. Phase 11 (0248)
is K12 Stack's assistant and the records schedule: "where is bus 14", "who rides a stop" and "what if bus 14 is out"
answered for the office, and each kind of transportation record filed under the State's records schedule. After the
phases (`docs/work-orders/2026-12-24-transportation-real-roads.md`): the slow screens of a large district (0760), a road
map in the district's own database that measures home to campus (0761), an address book that places homes and stops
(0762), and each route's day written turn by turn (0763).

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
- **An estimate never decides** (0240, design rule 4). The built-in estimate is a straight line from the home point
  to the campus's point, times `transportation_estimate_factor` (1.3 by default). The server works it out; a person
  cannot type one, and cannot type a routing engine's answer. Two or more miles is not confirmed with no distance, with an estimate,
  or with a measurement under two miles. Not eligible, the answer that leaves a student without a ride, is not
  confirmed on an estimate either; at a measured two miles or more it can be confirmed (the reason can be something
  other than distance) and the card asks a person to look. District choice does not rest on a distance. A typed
  distance has two decimal places at most and is kept as typed: 1.996 is refused, not rounded up to 2.
- **A hazardous area is one the district drew from its board's policy** (0240, principle 5). `tr_hazard_policies`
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
- **The road map measures inside the database** (0761, design rule 6). A district's roads are loaded by its own
  computer (`tr_worker_roads`, the `routing-worker` door) and put in use by a person (`tr_use_road_map`).
  `tr_measure_homes` works out the shortest way along public roads from the campus's landmark to the road nearest each
  home, a campus at a time, and keeps the miles, the road at the campus and how far the home is from a road, never a
  point. No home is sent anywhere. A private road is on the map and no way runs along it. A home by a private road, too
  far from any road or with no way is left to a person with the reason, and so is a distance within
  `transportation_close_miles` of two. A moved home, landmark or road map makes the distance stale until it is measured again.
- **A road distance decides nothing** (0761). `tr_record_measured` records Two or more miles for the riders of a campus
  whose distance says so and who have no answer yet, and `tr_confirm_measured` lets a second person confirm them
  together, never the ones they recorded. The record says "Measured on the road map", with whose map and its date.
- **An address becomes a point in the district's own address book** (0762, decision T2). `tr_place_homes` reads each
  rider's address from the share at that moment and keeps the point, how it was found and a mark of the address, not
  the address. A house number between two known ones is placed between them and marked for a person to look at. A point
  a person entered is never replaced. `tr_homes_to_look` names the riders to look at and why, and never where a home is.
  `tr_find_place` finds an address or a corner for a stop.
- **A description is written, then checked** (0763). `tr_write_directions` drives the route's day on the road map, from
  where the bus is parked and back, and writes each turn with its miles to the tenth. A changed way is a new version
  and the earlier one is kept and filed (SD3500-06). It says when the route or the map changed since. A person says how
  it was checked (`tr_accept_directions`) before its miles become the route's daily miles on the State worksheet.
- **A scenario is never published in one step** (0241, design rule 1). `tr_create_scenario` copies every run in
  use, its stops and where each rider boards. Edits to the copy (`tr_scenario_save_run`, `tr_scenario_set_stops`,
  `tr_scenario_move_stop`, `tr_scenario_place_rider`) change nothing in force. `tr_scenario_compare` sets it beside
  what is in force: riders moved, riders left without a seat, runs changed, added and closed, buses, miles and the
  longest run. In its Dry run, drivers drive each changed run and a person writes down how it went
  (`tr_record_dry_run`); a change after a dry run asks for another. A Manager or above then publishes one campus or
  one tier (`tr_publish`), after `tr_publish_check` shows every check. A check that stops cannot be overridden:
  no bus for a run, a changed run not driven or driven with a problem, a rider who would be left on a closed run or
  at a stop their run no longer makes. A publish takes effect the day it is made: each rider it moves gets a new
  assignment from that day, and each run whose stops change gets a version (0239) named for the scenario.
- **Live positions are read, kept a short time, and say nothing of a rider** (0243). Positions come from the built-in
  simulator (the default: `transportation_gps_provider` Simulator; it drives only a demo district or a sandbox, never
  a real district, so no family or office screen there can show a made-up bus) or from Zonar (`zonar-pull`, read-only account,
  user name and password encrypted in `connection_tokens`). One provider at a time. A reading ahead of the clock by
  more than ten minutes, or older than the days kept, is refused. Positions are deleted after
  `transportation_position_days` (default 30); stop visits and late runs are kept. Lateness is worked out when a
  reading arrives (there is no timer in the database): a run is late at `transportation_late_minutes` (default 10)
  behind its stop times. A stop is reached when the bus comes within `transportation_arrive_meters` of it, ahead of the
  furthest stop reached and no more than ten minutes before its time; earlier stops are then passed. A bus that comes
  to the school (a run to school) or its depot (a run from school) has passed every stop left, so the run is done.
  The first time a run is late on a day, a real feed tells the Transportation office once
  (event `transportation.run.late`, notification topic `transportation.run_late`); the simulator marks its late runs
  simulated and tells no one. A Specialist marks a late run seen, with a note (`tr_acknowledge_late`); that sends
  nothing. Families are emailed only when `transportation_family_late_email` is on (default off, the district's
  choice): once a run and day, to the guardians of riders whose stop the bus has not reached, saying the bus number,
  the minutes and the last report time, never a stop or a name, and only to a guardian who may see that child's card.
  A sandbox sends none.
- **The parent's card follows Student Records' rules** (0243). `tr_family_bus` answers only a signed-in guardian, for
  their own child, when the link is active and verified, the parent may receive information, the guardian is not a
  restricted contact, no court order about possession or pickup names them (reviewed with a limit, or not yet
  reviewed), no order restricts their contact, and no other guardian's address is kept confidential. Each opening is
  logged in `disclosure_log` (area transportation), as the rest of the portal is. It shows the stop, time, bus, whether the run is late, when the bus reached the stop, and the bus's
  point only while it is within `transportation_parent_bus_meters` (default 800) of the stop. Counsel should confirm
  this rule, including the confidential address rule, before a district turns the card on for families.
- **Road routing proposes; a person applies and publishes** (0242, design rules 4 and 6). A Manager or above adds a
  routing worker with a one-time setup code (`tr_create_worker_enrollment`, one hour, one use, kept only as a hash)
  and can remove it (`tr_revoke_worker`). A Specialist asks for road routing of one campus and direction in a draft
  (`tr_request_routing`). The job holds the campus's point, each stop's point with how many board there, and each
  bus's seats and bell, numbered from one: no name, no rider, no home and no id. What each number means stays in the
  database beside the job. The worker reads jobs and answers through the `routing-worker` door only
  (`tr_worker_jobs`, `tr_worker_answer`, for the service account alone). An answer is checked against its job (each
  stop once, no bus over its seats, a drive for every leg) and a wrong one is marked failed with the reason. A
  person applies an answer to the draft (`tr_apply_routing`): stops in the worker's order, times worked back from the
  bell with the district's minutes at a stop, the run marked "Routing worker" with estimated times, and its road
  miles kept with the stop order they were measured for. If the scenario changed after the request, the answer is
  refused as out of date. A job taken and not answered in 15 minutes goes to another worker. Compare still sets
  straight-line estimates beside each other.
- **A publish can be rolled back** (`tr_roll_back`, with a written reason that is kept). The runs go back to what
  stood before, and the riders the publish moved go back. A rider someone moved by hand since the publish stays
  where that person put them, and the rollback counts them. A rollback that would leave a rider without a seat is
  refused.
- **The planner proposes; a person publishes** (design rule 2). `tr_scenario_optimise` is the built-in planner. It
  writes only into a draft, for one campus and one direction: which run makes which stop, in what order, with a
  time. It joins stops into runs by the savings method, from straight lines times the district's factor, and turns
  miles into minutes at a district speed, so its miles and times are estimates and every screen says so. They are
  not road miles or drive times. Riders move only together with their stop, so nobody changes stop. It counts every
  bus as the smallest one on those runs, takes up to 150 stops, and refuses when the riders do not fit or a stop has
  no point; it does not guess. Road miles need a routing worker, which is not connected.
- **A scenario shows how many, never who** (design rule 6). `tr_scenario` lists the riders at each stop as a count.
  The events `transportation.scenario.published` and `transportation.scenario.rolled_back` carry ids and counts.
- **The system sends no notice.** `tr_draft_notices` writes a draft for families (the campus and the day; no stop,
  time or child) and one for each route's driver (stops, times and counts; no rider). A person copies a draft,
  sends it their own way, and marks it sent with how (`tr_mark_notice_sent`). A notice marked sent is not edited.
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
- **The map carries no rider** (0239). `tr_map` returns depots, stops with a boarding count, runs as straight lines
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
- **What the rules ask is data** (0237): `tr_sources`, `tr_requirements`. Nine sources were not read and say so.
  Nothing rests on them. No attorney has reviewed any reading.

## Authority (department Transportation)
`transportation.view` Specialist and above, and chiefs and the superintendent (level 4). Reading is not leave to open a
rider's home or stop: that takes `transportation.rider.reveal`, which the chief Transportation reports to also holds,
as the chain of command gives it everywhere. No one confirms a category they recorded themselves. `transportation.fleet.manage`, `transportation.route.manage`, `transportation.rider.reveal`,
`transportation.eligibility.record`, `transportation.scenario.manage` (build a scenario, run the planner, record a
dry run, draft a notice): Specialist. `transportation.driver.manage`, `transportation.eligibility.confirm`,
`transportation.scenario.publish` (publish a stage, roll one back): Manager. `transportation.special.manage` (what a
plan requires of the ride, aides, drills) and `transportation.incident.manage` (every incident, collision facts,
closing): Specialist (0246).

## After it is applied
Load the demo seeds once more after 0238, 0239 and 0240 (`scripts/load-demo.sh`, by the owner's yes: a reload is not
additions only). The transportation seed runs once per district: where an earlier build of it has already been
loaded, it adds nothing, so phase 4's sample policy, area and campus landmarks arrive only with a first load. The
seed places each sample home to fit its category and records the distances from the same geometry the check card
uses, so every sample card agrees with its record. The reload also writes the demo's map history (ten changes, one sample move of a stop). A street
background for the demo is a separate step: a map file built for the demo's area and placed in the project's
storage, then the two settings. Until then the demo map shows stops and runs on a plain ground. The seed makes the demo district's Transportation department and ties the role rules to it. A new district
copies its role rules from the demo district, so until the reload a district that picks this stack gets none.
The sample scenario of phase 5 is its own block in the seed with its own run-once check, so a reload adds it to a
district that already has the earlier sample data. It is in its dry run and nothing in it is published.

- **A driver is checked against Human Resource, on the day it is asked** (0244). The district names which of Human
  Resource's credential types a driver must hold (`transportation_driver_credentials`; empty, nothing is checked and
  the screens say so; a new district's copy of the setting arrives empty, since the demo's codes are not its Human
  Resource's). A driver missing one, or holding one that has expired, is not put on a route
  (`tr_save_route`, only when the route's driver changes) or on a day's cover (`tr_cover_route`). One expiring within
  `transportation_credential_warning_days` (default 30), or not yet verified, is shown and does not hold the driver
  back. The credential with the latest expiry counts. Nothing is copied and no number is shown. Whether a background
  check is on file as cleared is shown, and nothing else of it; it does not block. `tr_driver_check` answers
  Transportation office staff and the driver themselves.
- **Cover for a driver who is off** (0244). Human Resource's approved absences make a route's day Absent, and a
  requested one Asked off; the leave type never leaves Human Resource. A Specialist names who covers a route on a day,
  today or ahead (`tr_cover_route`): the driver passes the same check, is not off, is not the route's own driver, does
  not cover another route that day, and has no route of their own that day unless it is covered too. A cover is read
  again each time it is shown: a covering driver since off shows Cover is off, one no longer ready Cover not ready,
  and both count as routes to cover. A cover does not come off while the route's own driver covers another route that
  day, and a driver covering a route ahead is not made the regular driver of another route for that day.
- **Inspections are the district's own checklist** (0244). No inspection rule was read in phase 1, so the checklist
  is the district's (`tr_save_inspection_item`, Pre-trip or Post-trip, critical or not) and no screen says a bus is
  safe. On a school day, the driver of each bus (through its route, or the day's cover) gets a pre-trip to-do in the
  App, and the post-trip once the pre-trip is in; none while they are off. No item starts out passed on the form. The
  driver records one of each a day for the bus (a second tap records nothing twice); office staff may record another
  after a repair. A post-trip follows the day's pre-trip. Every item is answered once, and each
  failed item says what is wrong (`tr_submit_inspection`; the driver of that bus today, or Fleet staff). A failed
  item raises `transportation.inspection.failed`; Work Order hears it and opens a repair (kind Inspection follow-up,
  High when a critical item failed, else Medium, no category, one per inspection). A failed critical item takes the
  bus out of service; a person puts it back.
- **Readings** (0244). Odometer and fuel are kept with the bus (`tr_record_reading`, and the odometer on an
  inspection). An odometer never reads less than the last reading, unless Fleet staff say why in a note. The fleet
  shows the first reading since the school year began and the last (guide.records asks for both), and fuel this year.
- **Nothing in phase 7 leaves the district** (rule R7): no check, cover, inspection or reading is sent anywhere.
- **A trip is asked for, priced, given buses, then approved** (0245). Any staff member asks for one
  (`tr_request_trip`: campus, destination, purpose, leave and return, students and adults, miles if known, a budget
  account). A Specialist puts buses and drivers on it (`tr_assign_trip`). It is checked before anyone approves:
  seats for everyone, the right vehicle, buses in service, drivers ready that day (the phase 7 check), no bus or
  driver on another trip or a route run at the same time (`transportation_trip_route_window_minutes`, default 90),
  and a cost. Approval is the requester's supervisor, or the principal of the campus the trip leaves from when the requester
  works there, or level 4 (`transportation.trip.approve`); never the requester. A trip is not decided once it has left,
  and an approved trip that has left is recorded, not cancelled. A trip is out 14 days at most. Outside Transportation,
  the card says a driver, a booking or a route stands in the way, and not who or why. An approved trip that is then changed so a check stops is
  refused.
- **The cost is the district's own rates** (0245). Per mile and per driver hour, dated, set by a Manager
  (`tr_save_trip_rate`). No rate was read in phase 1, so none is assumed and a trip with none set shows no cost. Before
  buses are named the estimate counts buses from the largest in service. For a trip out overnight it leaves driver
  time for Transportation to work out. Section 34.003(b) and (c) (use of a bus for
  another purpose, charged at cost) is quoted on the screen. Nothing is set aside in the budget: an approved trip
  raises `transportation.trip.approved` with its account and estimate, and nothing hears it yet.
- **A vehicle other than a school or motor bus carries fewer than 15 students** (0245, Educ. Code 34.003, read in
  phase 1). The check stops a trip that puts more on one.
- **After the trip** a Specialist records it as done with the miles and hours driven (`tr_complete_trip`), which
  raises `transportation.trip.completed` with each driver's hours. Pay is not worked out here.
- **Nothing in phase 8 leaves the district** (rule R7).
- **What a plan requires of the ride is its own locked record** (0246, `tr_rider_needs`). A wheelchair spot, a car
  seat, vest or other restraint, an aide, door-to-door, and a note, from a special education or Section 504 plan. It
  is recorded only when Student Records shows that plan in force (a case at Plan or Active), by a Specialist
  (`transportation.special.manage`), with the plan's date. Saving again ends the earlier record and keeps it. The
  note is encrypted with the student records key. None of it is in the rider list, the overview, a run, an event, a
  scenario or the routing worker's job. It opens one rider at a time: for Transportation office staff with a reason,
  and for the driver and aide of the rider's run that day (My bus), written down each time as "Serving on today's
  run". The note always asks a reason. Each opening is in `tr_reveals` (`what` Plan-required transportation) and
  `sensitive_access_log`. The plan itself (diagnosis, services, goals) stays in Student Records and is never read
  here. Who reads these records is for counsel to confirm (Educ. Code 29.003 and FERPA were not read in full).
- **What each run lacks** (0246): the Special transportation screen checks each run against its riders' records in
  counts only: wheelchair riders against the bus's wheelchair positions (a stop), riders needing an aide with none
  named (a look), restraints for the driver to check. An aide is a person in the Transportation department named on
  a run from a day (`tr_run_aides`); the aide sees the run on My bus, and a later naming gives way so a run has one
  aide on any day. The counts are an unlogged summary for office staff, for routing: on a run where one rider has a
  record, a count says what that rider needs. The driver and aide who open a note are not told which kind of plan it
  comes from. Names come from the rider share for just the students asked about (0246 lets that share take a list).
- **Incidents** (0246, `transportation.incident.manage` for the office). The driver or aide of a run that day, or the
  office, reports one: kind, when, where, what happened (encrypted) and up to three riders of the run, sent as ids.
  A behavior incident goes to each student's campus as a referral; a campus administrator with
  `sis.discipline.manage` files it in Discipline with a behavior code (`report_incident`), and decides there. An
  incident opens for the office, the person who reported it and the campus it was sent to; a campus sees names of
  its own students only. Each opening is in `sensitive_access_log`. `transportation.incident.reported` carries the
  incident, kind, time and each student's id and campus, and no name or text.
- **A collision** (0246, Educ. Code 34.015, read in phase 1): reporting a collision opens a record of the bus's
  kind, which the office completes with the seat belts on the bus, the students and adults involved, and each injury
  with whether a belt was worn, without names. The worksheet for a span of days says "Pause and confirm": the
  agency's form and due date were not read, and the stack files nothing.
- **The drill log** is the district's own (0246). Education Code 34.0021 was not on the official page when phase 1
  read the sources, so no rule for how often is assumed. The office sees which runs have no drill in the last year.
- **Nothing in phase 9 leaves the district** (rule R7).
- **State reports are worksheets** (0247, the TEA allotment handbook as guidance, read through quoted excerpts of a
  stored copy). `transportation.report.manage` (Specialist) enters what only a person knows: each route's service and
  daily miles from its description, the official rider counts, days a State waiver added, bus passes by month,
  non-school and other-use miles with how they were found, each vehicle's type and program, the year's due dates and
  that a report was filed. Everything else is worked out: route days are instruction days on which the route had a
  rider assigned, plus waiver days, never more than 180; average daily ridership is the highest count in each of the
  two highest months, halved; odometer miles run from the day after last year ended to the day before next year
  starts; costs are posted journal lines on function 34, objects 6100 to 6500, in the fiscal year. Anything still
  missing says "Pause and confirm", a type or program read from the vehicle or its routes says "Suggested, check",
  and cost per mile and per rider say "check before using". No State rate is stored. The worksheets show counts;
  a route's riders open by name one route at a time through the rider share, logged in Student Records.
- **Due dates** start as what the handbook names (August 1, December 1) and say "Pause and confirm" until a person
  confirms the year's date and what it rests on. A confirmed date is on the to-do list of whoever keeps the reports
  from the days before they chose until a person says it was filed in the State's system. The system never files.
- **The assistant's questions** (0248, Core's answers, 0226): "Where is bus 14", "Who rides a stop" and "What if bus
  14 is out", for those who read the live map (`transportation.view`: Transportation office staff and chiefs; a
  driver is offered none). The words are matched on the person's device and the server answers as that person in a
  read-only transaction: no AI service and nothing outside the district sees a question or an answer (rule R7). A bus
  answer gives its run, how late, stops made of stops and the last reading's time, and says when the readings come from
  the simulator; it never names a stop or gives a point, since a stop can be a family's door. A stop answer gives
  riders by run in force today, never names: those open on Riders, logged. "What if bus 14 is out" counts the runs,
  riders and trips in the next 14 days that would need another bus and lists the in-service buses with no route by
  seats; it changes nothing.
- **Records kept** (0248, TSLAC Schedule SD as verified in the records knowledge base): `tr_retention_map`, written
  only by migrations, says each kind's series. Vehicles (SD3500-07a, LA), inspections and odometer or fuel readings
  (07c, 2 years), completed trips (07d), rider counts and ended assignments (04, 3 years) are filed in Core's
  classifications at their close point; routes (06, US + 3), collisions, incidents and filed reports are left to a
  person. No destruction date is set here: Core's disposition asks a person. The State reports screen has a Records
  kept tab. GPS readings follow no series; the nearest is Transitory information (GR1000-50, AV), so the district
  sets their period in writing, and until then the 30-day setting stands. While a legal hold on Transportation's
  records (the department, the vehicles or the readings) is active in a district, the purge deletes no GPS reading; a
  public information request's automatic hold names only the request and does not keep them.
## Data
District tables (behind the wall, legal-hold guarded): `tr_depots`, `tr_vehicles`, `tr_drivers`, `tr_tiers`,
`tr_stops`, `tr_routes`, `tr_runs`, `tr_run_stops`, `tr_riders`, `tr_eligibility`, `tr_assignments`, `tr_reveals`,
`tr_versions` (0239; holds no ids inside its before and after, so a sandbox copy renumbers it), `tr_hazard_policies`,
`tr_hazard_areas`, `tr_campus_points` (0240), `tr_scenarios`, `tr_scenario_runs`, `tr_scenario_stops`,
`tr_scenario_riders`, `tr_dry_runs`, `tr_publications`, `tr_publication_runs`, `tr_publication_assignments`,
`tr_notices` (0241; `tr_assignments` gains `publication`, the publish that made the assignment), `tr_workers`,
`tr_worker_enrollments`, `tr_routing_jobs` (0242; `tr_scenario_runs` gains its road miles, minutes, the stop order
they were measured for and when), `tr_gps_units`, `tr_positions`, `tr_stop_visits`, `tr_late_runs`,
`tr_gps_connections` (0243; positions are not under the legal-hold guard, visits and late runs are; since 0248 the purge waits while a hold on Transportation's records is active in the district), `tr_coverage`,
`tr_inspection_items`, `tr_inspections`, `tr_inspection_answers`, `tr_vehicle_readings` (0244), `tr_trip_rates`,
`tr_trips`, `tr_trip_vehicles` (0245), `tr_rider_needs`, `tr_run_aides`, `tr_incidents`, `tr_incident_students`,
`tr_incident_referrals`, `tr_collisions`, `tr_collision_injuries`, `tr_drills` (0246; `tr_reveals` gains `what`),
`tr_rider_counts`, `tr_report_days`, `tr_bus_passes`, `tr_mileage_entries`, `tr_report_dates` (0247; `tr_routes`
gains its report service and daily miles, `tr_vehicles` its report type and program), `tr_road_maps`, `tr_road_segments`,
`tr_road_graph`, `tr_road_measures` (0761), `tr_address_files`, `tr_address_streets`, `tr_home_lookups` (0762; a street's
addresses are one row), `tr_directions` (0763).
Universal tables (global, written only by migrations): `tr_sources`, `tr_requirements`, `tr_retention_map` (0248; read only through `tr_records_kept()`).
Student and campus columns are foreign keys (`students`, `records`), so a sandbox copy renumbers them.

## Events
Published: `transportation.rider.assigned` `{rider, run, direction, on}`; `transportation.scenario.published` and
`transportation.scenario.rolled_back` (0241: ids and counts; no rider, no stop). A publish sends one event for the
stage, not one for each rider it moves. `transportation.run.late` `{run, day, minutes}` (0243, real feeds only).
`transportation.inspection.failed` `{inspection, vehicle, kind, failed, critical}` (0244), heard by Work Order
(`facilities_on_inspection_failed`). The App's to-do list reads `transportation.inspections` (0244).
`transportation.trip.approved` `{trip, campus, account, estimate}`, `transportation.trip.cancelled` `{trip}` (only
when it had been approved) and `transportation.trip.completed` `{trip, miles, hours, drivers}` (0245); nothing hears
them yet. The App's to-do list reads `transportation.trips` (trips to put buses on, trips to approve).
`transportation.incident.reported` `{incident, kind, at, students: [{student, campus}]}` (0246, raised when a student
is named); nothing hears it yet. The App's to-do list reads `transportation.incidents` (referrals to file at a campus).
Listens to `student.enrollment.started`,
`student.enrollment.ended`, `student.court_order.reviewed`. No notice is sent by the system (0241 drafts them).
Import kinds: `transportation_vehicles`, `transportation_stops`, `transportation_runs`, `transportation_homes` (0762).

## Settings
Category Transportation, owned by the department (Manager and above open the screen): `transportation_map_background`
(None, District map file) and `transportation_map_file`; `transportation_distance_provider` (Built-in estimate is
the only choice; a road map is used once one is in use, whatever this says), `transportation_estimate_factor` (1 to 2, default 1.3) and
`transportation_measuring_standard` (0240); `transportation_estimate_speed_mph` (5 to 45, default 20) and
`transportation_bell_margin_minutes` (0 to 60, default 10), which shape only the built-in planner's times (0241);
`transportation_stop_minutes` (0 to 10, default 1), the minutes at each stop when a routing worker's drive becomes
stop times (0242). `transportation_gps_provider` (Simulator, Zonar), `transportation_late_minutes` (3 to 60, default
10), `transportation_arrive_meters` (50 to 500, default 150), `transportation_parent_bus_meters` (100 to 3000,
default 800), `transportation_family_late_email` (default off), `transportation_position_days` (1 to 365, default
30) (0243). `transportation_driver_credentials` (a list of Human Resource credential type codes, default empty) and
`transportation_credential_warning_days` (0 to 180, default 30) (0244). `transportation_trip_route_window_minutes`
(0 to 240, default 90), how close to a route's bell a trip counts as running at the same time (0245).
`transportation_close_miles` (0 to 0.5, default 0.1), how near two miles a road distance goes to a person (0761).
`transportation_depot_gap_minutes`, how long a gap between runs sends the bus back to where it is parked (0763).

## Tests
`tests/rules.test.sql` (0237): the sources and items, and that nothing unread is counted.
`tests/foundation.test.sql` (0238): who opens what; depots, vehicles, drivers; tiers, stops, routes, runs; riders by
share and by event; no copied names; the reveal and its log; eligibility and its refusals; assignments, the event's
payload, capacity; campus change and court order; the three import kinds.
`tests/maps.test.sql` (0239): the two settings; a version for each kind of stop edit and for a run's stops; undo, its
refusals and where it is offered; the map carries no rider; the file address rule; a second district sees nothing.
Not checked there: the import leaving a version, the legal-hold refusal on a run's stops, two people undoing at once.
`tests/distance.test.sql` (0240): the three settings; the estimate and that it cannot be typed; the policy, its
second person and its dates; areas, their shapes and taking one out of use; the campus landmark; the check card and
that it carries no point; what is and is not confirmed for each category; a second district sees nothing.
`tests/scenarios.test.sql` (0241): who builds and who publishes; the copy and that editing it changes nothing in
force; compare; the planner and its labels; the dry run and what resets it; each check that stops a publish; a
staged publish, its versions, assignments and event; rollback, the hand-moved rider it leaves, and its refusal;
notices and that none is sent; that a read names no rider; a second district sees nothing.
`tests/routing.test.sql` (0242): who adds, asks and applies; the setup code and its hash; that a job holds points
and counts and no name or id; the worker's door for the service account only; each check on an answer; failed,
out-of-date, cancelled and handed-on jobs; applying to a draft and the times it works out; road miles marked when
the order changes; that nothing in force moves; removing a worker.
`tests/live.test.sql` (0243): no live table is readable; the settings; no simulator in a real district; the
simulator's path, waits and late run, and that it tells no one; the run states; units and their refusals; readings taken, unknown and refused; reaching
and passing a stop; driving by a later stop early; the end of a run at the school; one notice to the office for a late run; marking it seen; the family email only when on and
only once, with no stop or name, and none to a parent an order keeps from pickup; the parent's card, each refusal and
the disclosure log; the Zonar connection's address rule; the
puller's due list and its error; deleting old positions; service functions closed to people.
`tests/fleet.test.sql` (0244): no table is readable; the settings and the subscription; the check with nothing named,
then with each state, and that no number shows; who reads a check; a route refused for a driver not ready; cover:
absent, asked off, each refusal, covered and removed; the checklist and its refusals; the driver's to-dos and My bus;
each refusal of an inspection; a passed and a failed one, the bus out of service, the event's payload and the repair
in Work Order; readings and the correction rule; the fleet, drivers and overview reads.
`app/tests/transportation-fleet.test.mjs`: what the Drivers, Fleet and My bus screens say from an answer.
`tests/trips.test.sql` (0245): no table is readable; rates and their refusals; asking, by account id or key, and each
refusal; the estimate with and without rates; each check; assigning and its refusals; double booking against a trip
and a route; approval by supervisor and by campus principal, never self, and the to-dos; the approved, cancelled and
completed events; that a principal approves only their own campus's staff; what a requester sees of a driver; the
14-day limit, an overnight estimate, and no decision or cancel once an approved trip has left.
`app/tests/transportation-trips.test.mjs`: what the Trips screen says from an answer.
`tests/special.test.sql` (0246): no table is readable; a need recorded only with a plan in force, each refusal, the
encrypted note and that no list, overview or event carries it; replacing and ending; the run checks; who opens a
record and that each opening is written down; aides and My bus for an aide; who lists a run's riders; reporting an
incident and each refusal; the referral, its to-do and filing it in Discipline; what each reader of an incident
sees; the collision facts and their refusals; the worksheet; closing; drills.
`app/tests/transportation-special.test.mjs`: what the Special transportation, Incidents and My bus screens say and send.
`tests/assistant.test.sql` (0248): the three questions, who is offered them, what each says and never names, that
asking changes nothing; the records map, each automatic filing at its close point and what is left to a person; GPS
readings kept during a hold on Transportation's records in a district and not in a sandbox or for another hold;
chained runs; nothing filed while a sandbox copy is made; a removed record's filing removed with it; every `tr_` table behind the wall, none read by a
screen, and another district's buses and stops never answered.
`tests/roads.test.sql` (0761 to 0763): who loads, uses and removes a map or a book; distances on a small made-up town
worked out by hand, one-way and private roads, close calls and stale ones; recording and confirming a campus and each
refusal; placing homes, the ones to look at, and that no list or audit line carries an address or a point; corners;
a day written, changed, replaced, checked and filed.
`routing-worker/test_map_loader.py`: reading roads and addresses in each format, streets cut at corners, one-way and private roads, and
what is sent.
`routing-worker/prove.py`: not a test. It compares the road search and the worker with a real OSRM and VROOM.
`scripts/transportation-size.mjs`: not a test. It times every screen in a made-up district of 100 or 400 buses.
`app/tests/transportation-roads.test.mjs`: what the homes, map and turn-by-turn screens say, and that none shows a point.
`supabase/functions/zonar-pull/zonar.test.mjs`: the request address, the reader's tolerance and refusal, and that an
error carries no password or address; a failed database call is recorded as a failed read.
`app/tests/transportation-live.test.mjs`: what the Live buses tab and the parent's card say from an answer.
`routing-worker/test_worker.py`: the worker program against stand-ins for K12 Stack and the engine (not a real one).
`app/tests/transportation-scenarios.test.mjs`: what the Scenarios tab says (stops with counts, the labels on an
estimate, the check card offering Publish only when the server allows it) and that the screen sends nothing.
`core/tests/superintendent_reads_demo.test.sql` checks the demo: all 70 sample cards agree with their records.
`app/tests/maps.test.mjs`: typed corners, areas and campus points as shapes, the map's shapes and style, that a map file is read only from the district's own storage
or this site, the vendored files' checksums, that nothing loads the map library at first load. The Map screen itself is exercised only by `app/tests/smoke.mjs` on GitHub.

## Not built
A street background for the demo (needs a map file in storage). The runs on the Map drawn along roads (turn by turn
draws them, one route at a time). Address lookup by an outside service (decision T2: the district's own book is the default).
Turn restrictions, low bridges and closures on the road map. Drawing an area by clicking on the map: corners
are typed. The adopted policy as a stored file. Hazardous-area miles and the ten percent limit (left out of phase 10). In scenarios: a publish dated ahead, scenario runs
drawn on the map, placing one rider by hand from the screen (the function exists), versions of a route's own
fields. Ridership from a provider's card reader (Zonar's Z Pass): not built. The Zonar request and answer formats
are written from Zonar's overview pages and not checked against its documentation or a live account. Family push
notifications for a late bus (email only). For trips: setting the estimate aside in the campus budget, a contract
for another group's use of a bus (34.010), driver trip pay, permission slips and the rider list for a trip.
School of origin. For phase 9: the agency's collision form and its due date (not read), a rule for how often drills
are held (34.0021, not read), a district's own incident kinds, photos on an incident, and parent notice of an
incident. For phase 10: the State's rates, filing anything, regular and special miles split by vehicle, and
rounding rules the State's system applies. For phase 11: questions beyond the three, a stop's name in "where is bus",
classifying routes on supersession, a series for GPS readings (the district's), driver records (HR's, SD3500-03).
The campus's own view of its riders (decision T7) and a separate Fleet department. The one-time seat belt report
of Transp. Code 547.701(f) is not tracked.
