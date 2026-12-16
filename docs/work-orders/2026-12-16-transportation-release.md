# Transportation: the director's review and the release (2026-12-16)

All eleven phases of `docs/work-orders/2026-12-12-transportation.md` are built on the branch
`transportation/2-rules-and-foundation`. Nothing is merged, applied or deployed. This page is the owner's review
script, playing the district's Director of Transportation (decision T8), and the list of what the release would do.

## Part 1: the director's review (in the demo district, after the release)

Sign in on the demo's sign-in page as **Director of Transportation** (Lena Okafor, made up). Each step says what to
look for. None of these screens has run in a browser yet, so this is also their first run.

1. **Overview.** One run has more riders than seats, one route has no driver, and riders wait for a reason they ride.
   Each opens the screen where it is fixed.
2. **What the rules ask.** Every Texas and federal source with the day it was read; the ones that could not be read
   say NOT READ, and their items say Pause and confirm. Nothing says the district meets a rule.
3. **Riders.** Open one rider's eligibility card: the distance, how it was measured, the category and what it rests
   on. Opening a rider's home asks for a reason and writes it down (Student Records shows the opening).
4. **Map** and **Stops and routes.** Move a stop by dragging it, then undo it from the history.
5. **Scenarios.** Open the sample scenario, compare it with what is in force, and open a stage's check card. Do not
   publish: a publish moves riders and drafts notices.
6. **Live buses.** In the demo the buses move only when someone looks; the readings say they are simulated. Late
   runs are marked. A parent's card shows only their own child's bus.
7. **Drivers and fleet.** A driver with an expired credential is kept off a route (the default you can change). Open a
   failed inspection: it opened a repair in Work Order.
8. **Trips.** Ask for a field trip bus from a campus login, price it, then approve it as the director.
9. **Special transportation and incidents.** A plan-required ride opens one rider at a time with a reason. Report an
   incident as a driver (Ruth Castillo), then see the referral reach the campus.
10. **State reports.** Route services and Operations worksheets with what is still missing marked Pause and confirm;
    the Due dates tab; the new **Records kept** tab: each kind of record, its series on the State's schedule, how many
    are filed, and the ones a person classifies.
11. **The assistant** (the K12 Stack app, signed in as the director). Keep Live buses open on the web while you ask:
    in the demo, readings come only while someone has the live map open. Ask "where is bus 101", "who rides Sample Oak
    Street at 1st" and "what if bus 102 is out". The answers carry no rider's name and no stop in the bus answer, and
    "what if" changes nothing. Ask the same as a driver: nothing is offered.
12. **As a driver** (Ruth Castillo): My bus shows today's runs, the inspection to-do and the run's needs for that day
    only.

Note anything that reads wrong, is missing, or would not survive a real director's week. Those become the fixes
before districts see it.

## Part 2: what the release would do

**Merge.** The branch `transportation/2-rules-and-foundation` into `main`: 27 commits (22 of work, 5 merges), 101 files, about 22,600 lines.
It contains PR 212's commit (the research and game plan), so PR 212 closes with it. It merges with `main` cleanly as
of 2026-12-16 (main's newer work is the iPhone app only). No pull request is open for the branch yet. PR 219 (demo
court order duplicates) and PR 228 (the outbound screen, migration 0231) are separate and untouched. The merge runs the
repository's long database test once.

**Apply** migrations 0237 to 0248, in order, to the live database:

| Migration | What it adds |
|---|---|
| 0237 | The rules read (global `tr_sources`, `tr_requirements`) |
| 0238 | Foundation: department and authority rules, vehicles, drivers, riders, stops, routes, runs; the Transportation Stack turns from "coming soon" to live in the stack catalog |
| 0239 | Maps, versions and undo |
| 0240 | Distance, hazardous areas, eligibility checks |
| 0241, 0242 | Scenarios, publish, rollback; the routing worker's tables and door (no worker runs) |
| 0243 | Live buses: GPS provider, simulator (demo and sandbox only), late runs, the parent's card |
| 0244 | Drivers and fleet, inspections, readings |
| 0245 | Trips and their approval |
| 0246 | Special transportation, incidents, collisions, drills |
| 0247 | State report worksheets and due dates |
| 0248 | The assistant's three questions, records kept, GPS readings held during a legal hold on Transportation's records |

Every new district table sits behind the wall between districts; the three global tables (`tr_sources`,
`tr_requirements`, `tr_retention_map`) hold the rules and the records schedule, not district data. No district's
existing data changes. No district has
Transportation turned on until its admin turns it on.

**Change on the live site.**
- The web app gets the Transportation screens; the stack catalog shows Transportation as live.
- The demo district gets Transportation only with a **demo reload**, which is not additions only: it also ends open
  demo sessions and rebuilds the demo's sample data, as every reload does.
- The assistant offers the three bus questions to Transportation office staff and chiefs in districts that turn the
  stack on. No AI service sees them (rule R7).

**Not deployed by this release** (each its own decision): the edge function `zonar-pull` (a district's Zonar
account, read-only, kept in Vault) and the routing worker's container. Without them, distances are straight-line
estimates marked as such and live buses run only on the simulator in the demo.

**Decisions that stay open** (defaults as built, each the owner's or the district's to change): an expired or
missing credential keeps a driver off a route; an uncleared background check shows but does not block; a campus
principal approves their own staff's trips; an approved trip does not yet hold budget money; field trip miles count
as cocurricular; hazardous-area miles and the 10 percent limit are not built. GPS readings follow no series on the
State's schedule: the district sets their period under GR1000-50, and the 30-day setting stands until then. GPS
readings are not purged while a legal hold on Transportation's records (the department, the buses or their readings)
is active in the district; a public information request's automatic hold does not keep them. For counsel: when a parent's bus card is hidden,
and who reads plan-required ride needs.
