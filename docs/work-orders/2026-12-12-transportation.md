# Work order: the Transportation Stack

Opened 2026-12-12 by the owner ("start transportation stack"). Written to `docs/stack-playbook.md`: session 1
(research and this game plan) is done; the build is for a lesser model, one phase per pull request, audited before
the stack goes live. Design: `docs/design/transportation.md`. Research: `docs/knowledge-base/transportation/`.

**For the executor.** Read CLAUDE.md, this file, the design note and only the files your phase touches. Follow
`stacks/README.md` › Adding a stack. Copy the Planning and Funding Stack's shape (`0214`, `0221`,
`app/pages/planning.js`, `app/pages/grants.js`, `stacks/planning/tests/`): tables with `_org_table` and
`_legal_hold_guard_on`, every write a `security definer` function that calls `authorize()` and `refuse()`, screens that
read functions only, `_hand_functions_to_app()` last. Table prefix `tr_`. Events start `transportation.`. Build one
phase, run "Before a pull request", open the pull request and stop. Never merge or apply. Never invent a rule, rate,
deadline or citation: if the knowledge base says NOT READ, the screen says "Pause and confirm".

| # | Phase | What ships | State |
|---|---|---|---|
| 0 | Research and game plan | The knowledge base, the design note, this order | Done (2026-12-12) |
| 1 | The rules, read | **Stronger model.** Educ. Code ch. 34 and 48.151, 19 TAC 61.1016, the TEA handbook (as guidance), Trans. Code and 37 TAC ch. 14 on drivers and buses, on the official pages, recorded with the day read. Global `tr_sources` and `tr_requirements` (the `pf_sources` pattern), added to the list in `core/tests/orgs.test.sql`. The geocoder and Google terms read for decisions T2 and T5 | Built 2026-12-13 (0227, not applied): 20 sources, 58 items, `stacks/transportation/tests/rules.test.sql`. What was not read is listed in the knowledge base, section 5 |
| 2 | Foundation | Departments and authority rules; vehicles, depots, drivers (people from HR, no copy), tiers from campus bell times; riders from Student Records by event; eligibility categories with source and "Pause and confirm"; stops, runs, routes built by hand; assignments; Overview, Riders, Drivers, Fleet as lists; import kinds for vehicles, stops and runs; a synthetic district with made-up points; the stack goes live | Built 2026-12-13 (0228, not applied): 12 tables, `stacks/transportation/tests/foundation.test.sql`, `app/pages/transportation.js`, `supabase/seed/demo_transportation.sql`. Not built in this phase, on purpose: the rider's campus reading a home point (T7), bell times read from campuses (Transportation enters them), the two categories that need restricted records (phase 9), route versions and undo (phase 3), settings and notifications. The screen checks were written and not run where this was built (no browser there). After 0228 is applied, the demo seeds are loaded once more (`load-demo`, the owner's yes): until then the demo district has no Transportation department, so a new district that picks the stack gets no role rules copied |
| 3 | Maps | MapLibre in `app/vendor/`, loaded only by map screens (the first-load budget does not move); the tile provider setting; Stops and routes on a map with drag to move, version and undo; rider points masked until revealed; the content-policy change for the tile host (decision T1) | Built 2026-12-13 (0229, not applied): `tr_versions`, `tr_map`, `tr_move_stop`, `tr_undo`, two settings, `app/maps.js`, the Map screen, MapLibre 6.22.0 and pmtiles 4.5.0 in `app/vendor/`, `stacks/transportation/tests/maps.test.sql`, `app/tests/maps.test.mjs`. T1 took its default (the district's own map file in the project's storage), so the content policy did not change; the browser reads a map file only from this site or the district's own project, because the policy allows other hosts for other features. Reviewed once by a fresh reader; its three important findings are fixed, the smaller ones are in the backlog. The first-load budget did not move (84 bytes are left under the 153 KB cap). Not done: a street map file for the demo (the map shows a plain ground until one is in storage); the Map screen and the map itself have run nowhere, because no test browser installs here, and first run on GitHub when a pull request opens; route and run header fields are not versioned (phase 5) |
| 4 | Distance and eligibility | The provider interface (`builtin`, `osrm`, `valhalla`, `google`); home-to-campus distance with how it was measured; hazardous areas as shapes tied to the board's adopted policy document (principle 5); eligibility check cards; nothing decided on an estimate | Built 2026-12-13 (0230, not applied): `tr_hazard_policies`, `tr_hazard_areas`, `tr_campus_points`, the built-in estimate (straight line times a district factor, worked out by the server, never typed, never enough to confirm), `tr_eligibility_check` and the check card on Riders, hazardous areas and campus landmarks on the Map screen, three settings, `stacks/transportation/tests/distance.test.sql`. Of the provider interface only `builtin` exists: `osrm` and `valhalla` need the routing worker of phase 5, and `google` is not built (decision T5). A Hazardous area answer now needs an area drawn from a confirmed policy; phase 2 took a typed sentence. Areas are typed as corners, not drawn by clicking. The adopted document is named by where it is kept, not stored. The demo seed was rewritten so sample homes, areas and distances agree. Reviewed once by a fresh reader; its two critical and four important findings are fixed (a change to an area or taking an end date off reopens a confirmed policy; Not eligible is not confirmed on an estimate; a typed distance is not rounded up; each move of a campus landmark is in the audit log; the screens say confirmed, not counts), the smaller ones are in the backlog. Not run anywhere: the check card and the Map screen's new cards (no test browser here) |
| 5 | Scenarios and optimisation | Scenarios with compare; the `builtin` optimiser; the routing worker (container, enrollment, jobs without names) with `vroom`; dry run, staged publish, rollback; the publish check card; parent and driver notices drafted, sent by a person | Not started |
| 6 | Live | The GPS provider interface; the simulator; the `zonar` connector (server only, Vault, read-only account); Dispatch with planned against actual; late-bus notifications through Core; the parent's card; ridership events where a provider has them | Not started |
| 7 | Drivers and fleet | Pre-trip and post-trip inspections as App to-dos; a failed item raises `transportation.inspection.failed` for Work Order; credential and training expiry from HR as checks on assignment; coverage for an absent driver; mileage and fuel readings | Not started |
| 8 | Trips | Field and activity trip requests from any campus (an assistant process: "I need a bus for a field trip"), approval path, vehicle and driver conflicts, cost estimate, the event Business and Finance hears | Not started |
| 9 | Special transportation and incidents | Plan-required transportation as restricted records (equipment, aide, door-to-door), read only by those who serve the rider; incidents and referrals to Student Records by id; evacuation training log; collision record with what Educ. Code 34.015 asks once read | Not started. Needs phase 1 and counsel on records |
| 10 | State reports and cost | Worksheets for the Route Services and Operations reports from the year's records, each number opening its runs and riders; cost per mile and per rider; reminders for dates a person confirmed. The system does not file | Not started. Needs the handbook read in phase 1 |
| 11 | Assistant, review, release | "Where is bus 14", "who rides stop 212", what-if questions answered from the asker's own access; isolation and access tests; retention classes once verified; the customer review as a transportation director | Not started |

## Before a pull request (every phase)
`bash scripts/check-secrets.sh`; `node --test`; the smoke test with new checks for each new screen; `bash
core/tests/run.sh` on the phase's own test file plus `catalog_manifest`, `orgs`, `rls_everywhere`, `settings_registry`,
`api_surface`, `stack_isolation`, `admin`, `demo`, `sandbox_demo`, `sandbox_full_demo`; regenerate with
`scripts/manifest-catalog.mjs`, `manifest-docs.mjs`, `api-surface.mjs` (a database of the stub and migrations only),
`rule-inventory.mjs`, `build_templates.py`. Say in the pull request what was run and what was not.

## Done means
Each phase: its SQL test beside the code, screen checks, the lists above in step, the knowledge base updated when a
rule was read, "Not built" kept current here, and no screen that says compliant, eligible for funding or safe.

## Owner decisions
| # | Decision | Built until the owner says otherwise |
|---|---|---|
| T1 | Map tiles in the demo. A public no-key tile service means adding its address to the site's content policy and showing OpenStreetMap's attribution; its operator offers it as-is. The alternative is a PMTiles file for the demo district in the project's own storage | The PMTiles file in storage: nothing leaves the site, and it is what a district will run |
| T2 | Turning addresses into points. A public geocoder receives addresses; a self-hosted one does not | Not built. Points are entered or imported with the address until this is decided |
| T3 | Where the routing worker runs for the demo. OSRM and VROOM need a server; the free tiers in use cannot run them | The `builtin` estimator and optimiser in the demo, labelled as estimates |
| T4 | Zonar. The connector is built against a simulator. A real feed is a district's own data and needs that district's decision and its own server | Simulator only |
| T5 | Google Maps as an optional provider, on the district's key, after its terms are read | Not built |
| T6 | What a parent sees of the bus: only near the stop, and from how far | Near the stop only; the distance is a district setting |
| T7 | Who may see a rider's home point | Transportation staff and the rider's campus, masked until revealed with a reason |
| T8 | The first customer review: who plays the transportation director | The owner |

## Not in this order
Turn-by-turn navigation for drivers, on-bus video, fare payment, fuel cards, parts inventory, other states' funding
rules, and transit-pass programs beyond recording them. One line each in `docs/backlog.md` when they come up.
