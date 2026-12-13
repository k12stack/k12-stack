# Transportation: what was learned before any design

Session 1 of `docs/stack-playbook.md`, 2026-12-12. Web sources were read through search results and fetched pages on
that day. **Standing of each item is stated.** Nothing here is a rule the system may enforce until phase 1 of the
work order reads the law itself on the official site and records it in the legal baseline.

## 1. The problem, in a district's words
A transportation department answers six questions every day: who rides, from which stop, on which bus, driven by
whom, is the bus where it should be, and what did it cost. Around those sit the yearly jobs: build routes before
school starts, re-route as students move, staff every run when drivers are short, keep drivers and buses legal,
run field and activity trips, serve students whose plans require special transportation, answer parents, and report
miles and riders to the State for funding.

## 2. The five products reviewed, and why these five
The trade press and buyer guides read today name the same leaders: Transfinder (Routefinder PLUS), Tyler
Technologies (Traversa, formerly Versatrans), Edulog and TripSpark, with BusPlanner as the focused routing choice
for smaller districts (guideflow.com, transfinder.com evaluation guide, schoolbusfleet.com, read 2026-12-12).

| Product | What it is sold as | Its family of tools |
|---|---|---|
| Transfinder Routefinder PLUS | Routing and scheduling with automated suggestions | Stopfinder (parents), Wayfinder (drivers) |
| Tyler Student Transportation (Traversa / Versatrans) | One suite: routing, GPS, fleet maintenance, activity trips, parent communication | Tyler Drive on-board tablet |
| Edulog | Routing for any district size, with driver tools | Parent Portal and Parent Portal Lite |
| BusPlanner | Routing and scheduling, suited to smaller teams | — |
| TripSpark | Routing suite named among the market leaders | NOT READ beyond the name |

Also seen and not reviewed: BusBoss, AlphaRoute, BusRight, Bytecurve, CalAmp Here Comes the Bus (parent tracking),
Zonar (telematics, inspections, ridership), Safe Fleet (video). Field-trip tools (Travel Tracker, TripMaster) were
NOT READ. **No vendor publishes its price**; listings say to contact the vendor.

## 3. What users say
Review counts on the public sites are tiny (4 for Routefinder Pro on Capterra, 11 for Versatrans on G2, 5 on
Software Advice), so these are themes to test with real transportation staff, not findings.

**Good, and to be matched**
- Purpose-built depth, and staff who "stay on top of all the daily functions" once it is learned (Capterra).
- Vendor support is the reason some districts chose or switched products (Software Advice).
- One vendor for routing, GPS, maintenance and trips is valued where it works (guideflow.com on Tyler).
- Parent apps cut phone calls when the location is right (stnonline.com).

**Bad**
- Hard to learn; simple jobs take many steps and many windows; "no undo for many things" (G2, Capterra on Versatrans).
- Charges that arrived after purchase for data updates (Software Advice on Versatrans).
- Parent apps: location and times often late or wrong, data not updating, repeated sign-outs (app-store summaries
  for Edulog Parent Portal); a district abandoned one app over reliability (stnonline.com, "Where is the bus").
- Routing, GPS and parent notification bought separately did not work together (Chesapeake, reported 2023).
- A new routing program went live without the people who adjust routes being trained on it, and produced drive
  times a map service contradicted (Palm Beach, 2015).
- A district relied on an optimisation vendor's routes for a major redesign; school was cancelled for more than a
  week (Jefferson County, Louisville, 2023, govtech.com and edweek.org). The trade press calls it the "AI routing
  debacle" and names the driver shortage as the larger cause.
- Student data re-entered by hand when the SIS and routing do not talk (vendor blog; treat as a claim).

**The operating reality behind the complaints** (Transfinder's 2026 survey as reported by School Bus Fleet): routes
are inefficient mostly because of driver shortages, fixed bell schedules and community demands, not bad planning;
58 percent of respondents review routes several times a year.

## 4. What K12 Stack can do better because of Core
- **No second copy of a student.** Riders come from Student Records by event; a move or a withdrawal re-evaluates the
  rider the same day. Custody and court-order flags already exist and gate who sees a stop.
- **One sign-in, one App.** A parent sees the stop in the portal they already use; a driver's run and inspection are
  to-dos in the App; a late bus is a Core notification (the phone shows "Transportation: Your bus is late", no name).
- **Every decision carries its checks.** Publishing routes, approving a trip, assigning a driver whose certificate
  expires: each is a check card with the rule and its source.
- **Nothing goes live in one step.** A route set is a scenario: compared, dry-run by drivers, published in stages,
  and reversible. This is the direct answer to Louisville and Palm Beach.
- **Undo.** A route edit is a version; the last one is one press away.
- **Maintenance is the Work Order Stack**, purchasing is Business and Finance, drivers' credentials are Human
  Resource. Transportation adds no second inventory, vendor or personnel file.
- **No per-student or per-bus fee, and no map bill** when the district runs the open map stack (section 6).

## 5. The rules (standing: NOT YET READ in full; phase 1 reads them)
What today's reading found, each to be confirmed on the official page before it is used:

| Source | What it appears to govern | Read today |
|---|---|---|
| Educ. Code ch. 34 (34.001 to 34.015) | Purchase of vehicles, safety standards (DPS), evacuation training (34.0021), use of buses for activities (34.010), seat belt policy (34.013), reporting of collisions (34.015) | Headings only, from DPS's reference chart; 34.013's text on a secondary site. The official page did not load |
| Educ. Code 48.151 | The transportation allotment: regular eligible students (two or more miles, measured along the shortest route on public roads, per the bill text seen), special, CTE and private routes, hazardous and high-risk areas up to 10 percent | Secondary copies and TEA's one-pager |
| 19 TAC 61.1016 | Hazardous and high-risk-of-violence funding; the board policy that must be on file | Secondary copies |
| TEA School Transportation Allotment Handbook | Eligibility, mileage, rider counts, records to keep, both reports | Contents page only. **Agency guidance, not law** |
| TEA School Transportation Funding page | Route Services Report due August 1; Operations Report due December 1; both required for funding; filed in the FSP system; templates for route descriptions and rider rosters; a Bus Accident Reporting System is listed | Fetched (stored copy) |
| Trans. Code chs. 521, 545, 547; 37 TAC ch. 14 | Driver qualification, operation of a school bus, equipment, DPS standards and driver certification | NOT READ |
| IDEA related services; McKinney-Vento; Section 504 | Transportation written into a student's plan; school-of-origin transportation | NOT READ |
| FMCSA: CDL, drug and alcohol testing, the Clearinghouse | Driver licensing and testing | NOT READ |
| National School Transportation Specifications and Procedures | Named by 34.0021 as the basis of evacuation training (per the bill text seen) | NOT READ |

TEA's one-pager gave rates (regular $1.00 a mile; special $1.13 or last year's cost per mile if less; private $0.25 a
mile capped at $816 a pupil). **Rates are set by the Legislature and change; the system stores a rate as a dated
value the district confirms, never as a constant.**

## 6. Maps, routing and GPS: what is free, what is not
| Need | Open choice | Standing and limits |
|---|---|---|
| Draw the map | MapLibre GL JS (open source), served from `app/vendor/` | Renders only; needs tiles |
| Map tiles | OpenFreeMap public tiles: no key, no registration | Its own terms call the public service as-is and subject to change; for operations, self-host. Protomaps (one PMTiles file in the district's storage) is the self-hosted form. OpenStreetMap attribution is required on the map |
| Road distance and drive time | OSRM or Valhalla on OpenStreetMap data, run on the district's server | No fee. Needs a server process; a Supabase function cannot run it |
| Route optimisation ("AI routing") | VROOM (BSD-2-Clause): capacity, time windows, several depots, mixed fleets; works with OSRM, Valhalla and Openrouteservice | An optimiser, not a language model. It proposes; a person publishes |
| Addresses to points | UNDECIDED (owner decision T2). Candidates not read today: the U.S. Census Geocoder, a self-hosted Nominatim or Pelias | Student addresses leave the district only by a decision recorded in settings |
| Google Maps | Pay as you go by product; free monthly events per product (10,000 for Essentials, 5,000 Pro, 1,000 Enterprise) replaced the old $200 credit in March 2025 | The district's own key and bill. Its terms on showing Google results on a non-Google map and on storing results were NOT READ; read before building the adapter |
| Bus location | Zonar's API (formerly OMI): HTTPS requests to Ground Traffic Control returning XML, JSON or CSV; `showposition` with `current` (all assets now), `path` and `pathsummary` (history); Z Pass ridership events are listed in the API portal | Credentials travel in the request's query string, so the call is made only from the server and the account is a read-only one. Rate limits NOT READ |

**AI routing, said plainly.** What vendors call AI routing is mostly an optimisation solver. K12 Stack uses an open
solver for the arithmetic and the assistant for the words: explaining why a scenario is better, drafting the parent
notice, answering "what if the bell moves ten minutes". The solver never publishes and the assistant never decides.

## 7. Data rules that follow from the above
- A student's home point, stop and plan-required transportation are student records: restricted fields in
  `sis_fields` terms, masked by default, shown on a map only to transportation staff and the campus, never in an event.
- A bus's live position is shown to a parent only near their child's stop and only to a guardian Student Records
  allows; every vendor reviewed does a version of this.
- **The demo never holds a real district's feed.** The Zonar connector is built against a simulator. A real feed
  belongs on a district's own server, turned on by that district.

## 8. Sources read on 2026-12-12
guideflow.com (two buyer guides); softwareadvice.com and capterra.com category and product pages; g2.com
(Versatrans, Routefinder Pro); transfinder.com (evaluation guide, survey post); schoolbusfleet.com (survey report,
"10 options"); stnonline.com ("Where is the bus", back-to-school column); govtech.com and edweek.org (Louisville);
news reports on Chesapeake, Columbus, Palm Beach and Prince George's County; app-store and review-summary pages
for Edulog Parent Portal, Stopfinder, Here Comes the Bus; tea.texas.gov (transportation funding page, one-pager,
handbook contents); dps.texas.gov (Education Code reference chart); law.cornell.edu and justia (19 TAC 61.1016);
findlaw and public.law (Educ. Code 34.013, 48.151); capitol.texas.gov bill texts (HB 3190 of the 80th, others);
lbb.texas.gov primers; support.zonarsystems.net (API introduction, Export a Path, Path Summary, glossary, API
portal); developers.google.com (pricing overview and FAQ); openfreemap.org, protomaps.com, MapLibre guides;
VROOM's README; the OpenStreetMap wiki on OSRM and routing.
