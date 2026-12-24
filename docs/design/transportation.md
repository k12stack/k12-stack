# Transportation Stack: design

Approved design is the owner's to give; this is the proposal from session 1 (2026-12-12). Research and sources:
`docs/knowledge-base/transportation/README.md`. Game plan: `docs/work-orders/2026-12-12-transportation.md`.

## What it is
The stack answers who rides, from where, on which bus, with which driver, where the bus is now, and what it cost,
and it produces what the State asks for funding. App id `transportation` (already in the catalog as coming soon),
module `transportation`, departments **Transportation** and **Fleet** (stack-map), suggested office: operations.

## Nouns
- **Rider**: a student from Student Records with a transportation status. Never a copy: the stack keeps the student's
  id, the eligibility decision and its reason, and the assignment.
- **Eligibility**: a category with its source (two or more miles, hazardous area, special transportation in a plan,
  school of origin, district choice, not eligible), the measured distance, how it was measured and by what, and who
  confirmed it. A distance from the built-in estimator is never enough to decide: it says "Pause and confirm".
- **Stop**, **run** (one bus, one direction, one bell), **route** (a bus's runs for the day), **tier** (a bell time
  group), **depot**.
- **Scenario**: a whole proposed set of runs. The one in force is the published scenario; every other is a draft.
- **Vehicle** and **driver**: the vehicle is the stack's; the driver is a person in Human Resource with credentials
  there. The stack keeps what is only transportation's: route knowledge, assignments, inspections.
- **Trip**: a field or activity trip request with its approval, vehicle, driver and cost.
- **Position**: where a bus's unit last reported, from a GPS provider.

## How it connects (events only)
Hears: `student.enrollment.started` / `.ended`, address and campus changes, `student.court_order.reviewed`; the
shared calendar (bell times stay the campus's; days come from `calendar_day_kind`); HR credential expiry.
Raises: `transportation.rider.assigned`, `.scenario.published`, `.run.late`, `.inspection.failed` (Work Order opens
the repair), `.trip.approved` (Business and Finance sees the cost), `.incident.reported` (Student Records, ids only).

## Maps and engines: providers behind one interface
District choices live in settings, never in code.

| Job | Demo (cloud, synthetic) | District server | Optional |
|---|---|---|---|
| Draw the map | MapLibre GL JS from `app/vendor/`, loaded only when a map screen opens | same | — |
| Tiles | a public no-key OpenStreetMap tile service (owner decision T1) | one PMTiles file for the district's area in its own storage | Google, the district's key |
| Home to campus by road, turn by turn | the demo's made-up roads, in the database (0761, 0763) | the district's own road map in its database: no home leaves it | — |
| Road distance, drive time for route planning | `builtin`: straight line times a factor, labelled an estimate | `osrm` or `valhalla` in the routing worker | `google` |
| Optimisation | `builtin`: a small savings heuristic in the server function, for the demo and very small districts | `vroom` in the routing worker | `google` |
| Addresses to points | the demo's made-up address book (0762) | the district's own address book in its database, the default until the owner decides T2 | `google`, not built |
| Bus positions | a simulator that drives the demo's runs | `zonar` (read-only account, server side, credentials in Vault) | other providers later |

The **routing worker** is a container the district runs beside its database (the net-collector and energy-gateway
pattern): it enrolls with a one-time code, reads jobs, answers with matrices and solutions, and holds no student
names: it receives points and counts.

## Rules of the stack
1. **A scenario is never published in one step.** Compare with the one in force (riders moved, ride times, miles,
   buses, drivers needed), dry run by drivers, publish by tier or campus, keep the last one to roll back to.
2. **The optimiser proposes; a person publishes.** The assistant explains and drafts; it does not decide.
3. **Every route edit is a version** with undo.
4. **Eligibility shows its measurement and its source.** Funding categories are data with the day read. No screen
   says a rider "qualifies for funding": it says what the record shows and what the handbook asks.
5. **Rates and deadlines are dated values a person confirmed.** The system reminds; it does not file. The State's
   reports are worksheets a person carries into the State's system.
6. **A student's home, stop and plan-required transportation are restricted.** Masked by default, revealed with a
   logged reason, never in an event, a notification or the routing worker's job.
7. **A parent sees their own child's stop and time, and the bus only near that stop**, and only guardians Student
   Records allows.
8. **Real GPS feeds are a district's own.** The demo uses the simulator.
9. **A driver's phone is not a navigation device while moving.** The driver's view is for before and after a run.
   A route's turn-by-turn description (0763) is a page to read and print; navigation while driving is not built.

## Screens (menus)
Overview · Riders · Stops and routes (map) · Scenarios · Dispatch (live map, coverage, late buses) · Drivers ·
Fleet · Trips · Special transportation · Incidents · State reports · What the rules ask · Settings · Import.
Parents: one card in the family portal. Drivers: to-dos in the App.

## Not in the stack
Fuel cards and parts inventory (Business and Finance, Work Order); payroll for trip hours (Payroll hears the event);
video; turn-by-turn navigation; fare payment; public transit passes beyond recording them.
