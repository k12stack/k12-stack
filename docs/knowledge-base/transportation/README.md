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

## 5. The rules (phase 1 reading, 2026-12-13)
Read on the official pages on 2026-12-13 and recorded as universal data in `tr_sources` and `tr_requirements`
(migration 0237): each source with the day read, what was read and how; each item a paraphrase of the cited text,
with what a person has to confirm where the reading was partial. **Law, agency rules, agency guidance and provider
terms are kept apart.** The section 5 table of session 1 is replaced by this one.

| Source | Standing | How it was read | What the stack takes from it |
|---|---|---|---|
| Educ. Code ch. 34 (34.001 to 34.015) | Statute | In full, official statutes site, in a browser | Vehicles by number of students (34.003), no standing (34.004), the board's system and certified drivers (34.007), child-care and grandparent stops (34.007(b)(2)), contracts (34.008), seat belts worn where fitted (34.013), the yearly collision report to TEA (34.015), the DPS safety standards and the loss of the allotment for not meeting them (34.002) |
| Educ. Code 48.151 | Statute | (a) to (n), official statutes site, in a browser | Regular eligible student: two or more miles by the shortest route on public roads, or homeless; special education student who could not attend without special transportation; hazardous and high-risk areas up to 10 percent with the board naming the areas; CTE, private, bus pass; rates set in the appropriations act |
| 19 TAC 61.1016 | Regulation | TEA's copy of the chapter, **through a summary, not word for word** | The board's hazardous area policy filed before the school year; hazardous miles by August 1; the 10 percent limit |
| TEA School Transportation Allotment Handbook (effective 2023-2024) | **Agency guidance, not law** | Sections 1 to 13, **through a summary**; section 14 and appendices not read. Sections 4.2, 4.3, 5, 6.4 to 6.8 and 10 re-read 2026-12-16 **through quoted excerpts of a stored copy** (retrieved 2026-11-05), not the agency's page | Special-program rider by the student's plan; how distance is measured; two rider counts in two months; Route Services Report August 1; Operations Report December 1 with four mileage groups; records to keep for each route |
| Trans. Code 547.701, 547.7011, 547.7012, 547.7015 | Statute | In full, official statutes site | Lamps, stop arm, warning lights, advertising, three-point belts unless the board finds the budget does not permit, the one-time seat belt report, DPS rules part of every contract |
| Trans. Code 521.022 | Statute | In full except (h)(1) | Driver: 18 or older, right licence, yearly physical, yearly record check, ten-year bar after four intoxication offenses, safety certificate, criminal history check before hiring |
| Trans. Code 545.2535, 545.426 | Statute | In full | Railroad crossing stop (15 to 50 feet), door closed, not over design capacity, no standing or sitting on the floor |
| 37 TAC ch. 14 (DPS), 14.11, 14.12, 14.14, 14.35 | Regulation | In full, Secretary of State's rules site; the point tables of 14.14 are a picture and were not read | What a district checks before hiring a driver and every twelve months; ten or more penalty points is ineligible; the three-year certificate and how it renews |

**Found in the reading, and worth the owner's eye**
- **Educ. Code 34.0021 is not on the official chapter 34 page.** Session 1's note of evacuation training rested on a
  bill text. Nothing is built on it.
- **A one-time seat belt report.** Trans. Code 547.701(f), added in 2025 (S.B. 546): a board that finds its budget
  does not permit three-point belts reports its bus counts and the cost to TEA and at a public meeting, not later
  than the end of the 2025-2026 school year; the requirement expires January 1, 2028. Recorded as an item a person
  confirms.
- **Statute and handbook differ on the CTE rate basis** as read (48.151(f): the district's extracurricular per-mile
  rate; the handbook's summary: last year's regular cost per mile). Not reconciled. The item says Pause and confirm.
- **Rates are not stored.** 48.151(c) and (g) send the reader to the General Appropriations Act, which was not read.

**NOT READ, and recorded as not read** (a source row with no day; no item rests on it): the General Appropriations
Act rates; Educ. Code 29.003 and ch. 22; Penal Code ch. 49; 42 U.S.C. 11434a and the school-of-origin rule; 49 CFR
391.41 and 391.43; federal CDL and drug and alcohol testing rules; federal law on transportation in a student's
plan; the DPS 2025 school bus specifications and 37 TAC ch. 14 subchapters A, D and E, with 14.13, 14.31 to 14.34
and 14.36; Trans. Code ch. 545 on passing a stopped bus, school bus speed limits, the driver's seat belt and
wireless devices (seen in part, section numbers not confirmed); the National School Transportation Specifications
and Procedures. **Where the stack reaches one of these, the screen says "Pause and confirm".**

## 6. Maps, routing and GPS: what is free, what is not
| Need | Open choice | Standing and limits |
|---|---|---|
| Draw the map | MapLibre GL JS (open source), served from `app/vendor/` | Renders only; needs tiles |
| Map tiles | OpenFreeMap public tiles: no key, no registration | Its own terms call the public service as-is and subject to change; for operations, self-host. Protomaps (one PMTiles file in the district's storage) is the self-hosted form. OpenStreetMap attribution is required on the map |
| Road distance and drive time | OSRM or Valhalla on OpenStreetMap data, run on the district's server | No fee. Needs a server process; a Supabase function cannot run it |
| Route optimisation ("AI routing") | VROOM (BSD-2-Clause): capacity, time windows, several depots, mixed fleets; works with OSRM, Valhalla and Openrouteservice | An optimiser, not a language model. It proposes; a person publishes |
| Addresses to points | Still the owner's decision T2; default: not built. Terms read 2026-12-13 through summaries: the U.S. Census Geocoder is public, needs no key, takes batches of up to 10,000 addresses, and its page states no terms or rate limit; the public Nominatim service allows at most one request a second, discourages bulk use and tells heavier users to run their own copy | Student addresses leave the district only by a decision recorded in settings. A district that wants Nominatim runs its own |
| Google Maps | Pay as you go by product; free monthly events per product (10,000 for Essentials, 5,000 Pro, 1,000 Enterprise) replaced the old $200 credit in March 2025 | The district's own key and bill. Service Specific Terms read 2026-12-13 through a summary of the Spanish edition (last modified October 15, 2026): Geocoding, Routes and Route Optimization content may not be used with a non-Google map (B.6.2, B.19.2, B.18.2), and geocoded coordinates may be cached 30 days (B.6.3.1). So Google's results and the open map do not mix: decision T5 stays not built. Read the English terms in force before any adapter |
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

## 9. Sources read on 2026-12-13 (phase 1)
statutes.capitol.texas.gov (Educ. Code ch. 34 and 48.151; Trans. Code 521.022, 545.2535, 545.426, 547.701 to
547.7015), in a browser; texas-sos.appianportalsgov.com (37 TAC 14.11, 14.12, 14.14, 14.35), in a browser;
tea.texas.gov (19 TAC ch. 61 subchapter AA as the agency posts it; the 2023-2024 allotment handbook; the
transportation funding page), through a tool that summarises; geocoding.geo.census.gov (API documentation),
operations.osmfoundation.org (Nominatim usage policy) and cloud.google.com (Maps Platform Service Specific Terms),
through the same tool. What each row of `tr_sources` says under "read" is the record.
