# Work order: real roads, addresses and turn by turn in Transportation

Opened 2026-12-24 by the owner, who tapped "Build roads and speed" under a comparison of this stack with the major bus
systems. The item he chose: "Prove the routing helper on Texas roads, turn addresses into points, load homes in bulk,
measure the two-mile rule, and print the turn-by-turn description", plus the slow screens of a large district. Built on
a branch and held. Merging, applying, deploying and reloading the demo each wait for his own yes.

| # | What | Where | State |
|---|---|---|---|
| 1 | The slow screens: map, compare, special transportation, stops and routes | 0760 | Built. Same answers as before, checked by comparing them whole |
| 2 | A road map in the district's own database, and home to campus by the shortest public roads | 0761 | Built |
| 3 | An address book in the district's own database; homes placed a campus at a time or from a file; a stop found by its address or corner | 0762 | Built |
| 4 | Each route's day written turn by turn, kept in versions | 0763 | Built |
| 5 | The loader for roads and addresses | `routing-worker/k12_map_loader.py` | Built and tested on made-up files |
| 6 | The road search and the routing worker against a real OSRM and VROOM | `routing-worker/prove.py` | Run on made-up roads. **Not run on Texas roads**: the computer that built this may not download the road file |
| 7 | Website and iPhone screens | `app/transportation-roads.js`, `TransportationRoads.swift`, `TransportationRoadsViews.swift` | Built. The first run of the screens is on GitHub |

## Design choices
- **A home never leaves the database** (design rule 6). Roads and addresses come in; homes do not go out. That is why
  the shortest way is worked out in Postgres and not by the routing worker, which still gets points and counts only.
- **Address lookup is the district's own by default** (decision T2). The owner has not chosen between this and an outside service.
  An outside service would receive each student's address, so it needs his decision and is not built.
- **Public roads only for the two miles.** The handbook measures by the shortest route on publicly maintained roads
  (section 6.1). A private road is on the map so a home on one can be found, but no way runs along it, and a home whose
  nearest road is private is left to a person.
- **A road map can be wrong.** A distance within a tenth of a mile of two (a setting), a home far from any road, or a
  record that no longer agrees goes to a person. A person records and a second person confirms, as before.
- **A description is a proposal.** It knows one-way roads. It does not know turn restrictions, low bridges or closures.
  A person says how it was checked before its miles go on the State worksheet's line for that route.

## Before and after
Made-up districts on one computer, `scripts/transportation-size.mjs`. Seconds. The live service stops a request at 8.

| Screen | 100 buses, before | after | 400 buses, before | after |
|---|---|---|---|---|
| Map | 2.51 | 0.07 | 33.31 | 0.17 |
| Compare a scenario | 1.21 | 0.19 | 14.23 | 0.73 |
| Special transportation | 0.86 | 0.16 | 11.07 | 1.17 |
| Stops and routes | 0.72 | 0.08 | 7.27 | 0.24 |
| Operations worksheet | not noted | 0.21 | 4.94 | 0.83 |
| Route Services worksheet | not noted | 0.20 | 4.91 | 0.78 |
| Open a scenario | 1.48 | 0.08 | 2.94 | 0.25 |
| Riders, all at once | not noted | 0.73 | 2.85 | 2.72 |
| Riders, one campus (new) | | 0.08 | | 0.09 |
| Live buses | 0.57 | 0.31 | 2.18 | 1.15 |

A district with more than 3,000 riders opens Riders one campus at a time: the whole list is 34 MB at 30,000 riders.
With 79,600 stretches of road: measuring a campus of 560 homes takes 0.33 seconds, placing them 0.25, and writing one
route's day of 52 parts 1.3. Placing and measuring stop themselves after five seconds, say how many are left, and carry on when asked again.

## What running it needs
- **Measuring, address lookup and turn by turn need no server and no paid plan.** They run in the database.
- **One computer, for a few minutes, when the map is loaded or refreshed:** the loader, Python only. The Texas road file
  comes from OpenStreetMap; address points come from the county, the 9-1-1 district or the State.
- **Automatic route planning on real roads needs a server the district controls**, running OSRM, VROOM and the routing
  worker. Nothing else depends on it.

## Space and disk use on Supabase's free plan
The owner, 2026-12-24: remember the Supabase restrictions and work around them. The free plan holds 500 MB. Measured here:

| | Space, with its indexes | Written once |
|---|---|---|
| The four migrations, empty | under 0.5 MB | 0.8 MB |
| The demo's made-up roads, addresses, distances and one description | 1.6 MB for each copy of the demo | about the same |
| The five new indexes on the slow screens, in the demo | 0.1 MB for each copy | about the same |
| Those indexes at 100 buses and 8,000 riders | 1.7 MB | |
| A large county's roads: 79,600 stretches | 25 MB. Real roads bend, so allow up to 40 | about 54 MB with the addresses |
| 318,400 addresses | 3.6 MB | |

- No scheduled job was added, and nothing keeps a log that grows. Distances and lookups are one row for each rider. A
  description is about 0.1 MB, and a new version is kept only when the way changed.
- The live database gets no Texas roads and no Texas addresses: the demo has only its small made-up grid.
- A road file over 200,000 stretches or an address file over 750,000 addresses is refused as it loads, and what had
  arrived is deleted. A map that was replaced stays until a newer one is loaded or a person removes it.
- Placing and measuring homes run when a person presses the button, a campus at a time, about half a second each.
- While every visitor has a private copy of the demo, each copy carries the 1.6 MB. The one shared demo (0730) keeps two
  copies, so it is best merged first.

## Going live, each on the owner's yes
1. Merge, and apply 0760 to 0763.
2. Deploy the `routing-worker` function: the loader calls it. It was not deployed before this.
3. Load the demo seeds once more, so the demo has its made-up roads and addresses.
4. Run `prove.py` on a Texas county, and drive a few routes, before a district relies on a distance.
