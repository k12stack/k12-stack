# Information Technology Stack

Help desk, equipment, supplies, replacement plans, IT purchasing, the network command center and cybersecurity compliance. App id `technology`, database module `technology`. Built in migrations `0024`–`0042` and `0060`; screens in `app/pages/it.js`, `it-inventory.js`, `it-network.js` (with `it-network-map.js` and `it-network-discover.js`) and `it-cyber.js`. Live since `0106` (before that only the demo seed switched it on).

## Rules
- Every official action goes through `authorize()`, and the menu hides Network and Cybersecurity from people without `technology.network.view` or `technology.cyber.view` (`capabilities`, `role_capabilities`, `person_capabilities`). Hiding is a convenience; the server check is the rule.
- IT purchasing runs Director, then Finance, then the IT purchaser, with a recommendation at each step (`recommend_requisition`). No one approves their own requisition.
- Location sharing is opt-in per person (`set_location_sharing`); technicians see nearby open tickets only from people who opted in.
- Cybersecurity requirements are checked against the law the migrations cite: Tex. Educ. Code §11.175; Gov't Code §2054.5191, §2063.103 and §2063.302; Tex. Educ. Code §32.104 and §32.1021. The coordinator must be level 3 or above (owner decision, 2026-11-29).

- A person sees the tickets they sent and replies to them (0358). Notes, costs and supplies stay with IT. Only IT's side writes a note.
- Links to the district's other systems (`district_links`, 0359) are https only, kept by a manager here, and shown on the App's home.

- Check-out (0378): a device, a tagged copy or a number of one title, out to one student. The campus office does it for its own campuses (`sis.checkout.manage`, `student_campus_scope`); Technology only for the campuses someone else named for the person (`technology.checkout.manage`, `checkout_campuses`). `_checkout_ok(campus)` is the one check, and every student's name comes through it. Nothing is charged: `checkout_losses` keeps a proposed amount. A count changes no record, and whoever counted can't close it.

- A technician hears when a ticket is given to them and once when it is past due; the supervisor hears `it_late_supervisor_hours` later, and the head of the department at once when
  nobody has it (0810, `_daily_technology_notices`, called by the hourly sweep in working hours). Never the ticket's own words. A ticket waiting on the person who asked is left out. `it_notices_on` turns it off.
- Every open ticket is in the list: `it_tickets_page` searches (title, details, replies, fix, tag, name), filters and pages on the server (0786). The clock is when a ticket is due to be fixed.
- When a ticket is due is counted in support hours (0826): working days on the district's calendar (`_it_work_day`; a holiday is out, Monday to Friday where there is no calendar), between `it_day_starts` and `it_day_ends`. `_it_add_hours` is the one clock. Waiting on the person who sent it stops it (`waiting_since`, `paused_minutes`, the `it_ticket_pause` trigger) and their answer adds the time back. A ticket Human Resources opened keeps its day. Screens say Due.
- A ticket takes up to six photos (0824), by the path work order photos use: the same private bucket, `<org>/<ticket>/<sha256>.<ext>`, made smaller on the device. Only the people who may open the ticket see them.
- A loaner goes out on a ticket (0825, `it_loaners`): to the person who sent it, or to the student who has the device, and then it is a check-out like any other. Closing the ticket makes it due back that day; it comes off the list only when somebody says it is back. A damage record opens a repair ticket in one press, and the ticket never names the student.
- Nothing gives out a ticket by itself until a manager writes a rule (0827, `it_ticket_rules`): a kind, a campus or both, to a person, a role, or anyone. The closest rule wins, and a rule never moves an open ticket.
- A tag already on file is refused by `save_device`. `change_device` changes, moves, retires (with a reason; not while a student has it) or puts back a device, and the audit log keeps what changed, from what. Equipment lists what is in use and has a purchase date; `it_find_devices` finds the rest. Screens find a device on the server as its tag is typed.
- The network is a list, not a monitor (0786). The district's collector finds devices; a person puts its campuses on the map (`net_save_sites`), gives a found device a campus and kind (`net_place_discovered`) and adds it, and it stays "Not checked", because nothing asks whether it is up. `_net_watched()` is what the screens read before they show health, uptime or alerts; the demo's sample network is the only one that moves (`net_tick`). A battery unit the collector finds has a row in Power with what it reported; its size and battery date are typed in (`net_save_ups`).
- Cybersecurity says "Nothing entered yet" where nothing is on record, never Met, and a safeguard number over four months old is At risk. The page covers the requirements K12 Stack tracks, not every one there is.

## Data
`checkouts` (one open row for each device or copy out), `material_titles`, `material_stock`, `material_copies`, `checkout_prices`, `checkout_losses`, `checkout_returns`, `checkout_counts` and `_count_lines`: no browser role reads them. `it_ticket_replies` is the talk on a ticket, `it_ticket_photos` its photos, `it_loaners` what is lent on it, and `it_ticket_rules` who a new one goes to. `it_tickets`, `it_ticket_supplies`, `it_time_entries`; equipment as shared Core `records` with detail; `it_replacement_plans` and `_lines`; the network (`net_sites`, `net_nodes`, `net_links`, `net_ups`, `net_events`, `net_samples`, and the discovery tables from `0060`); cybersecurity (`cyber_requirements`, `cyber_evidence`, `cyber_training`, `cyber_staff_training`, `cyber_incidents`, `cyber_apps`, `cyber_prohibited`, `cyber_metrics`, `cyber_audit_runs`, `cyber_settings`); `staff_locations`. Every table is behind the organization wall.

## Events
Publishes `technology.*` events for tickets (`technology.ticket.replied` when either side writes), devices, orders, plans, network acknowledgements and cybersecurity changes, and uses Procurement's `procurement.stock.low` and `procurement.goods.received` to restock the depot. `docs/stack-map.md` also lists the Human Resource Stack's `people.employee.hired` for this stack (accounts). K12 Stack ends its own access after a last day (0350); a ticket for the Microsoft or Google account and equipment isn't built. The stack-to-stack table is in `docs/stack-map.md`.

Check-out publishes `technology.item.*`, `technology.returns.listed` and `technology.count.closed`, and hears Student Records' `student.enrollment.ended` and `.started` (`technology_on_student`).

## Settings
`checkout_accessories` and `checkout_family_view` (0378). `it_count_support_hours`, `it_day_starts` and `it_day_ends` (0826). `it_labor_rate`, `it_response_hours`, `it_nearby_miles` (read through `it_setting()`), and the district's `fiscal_year_start_month`. Cybersecurity choices live in `cyber_settings`.

## Tests
`core/tests/student_checkout_demo.test.sql`: check-out as the campus office, Technology, a parent and the superintendent, and everyone who is refused.

`tests/tickets_devices_demo.test.sql`: an old open ticket found among 1,200 newer ones, and a device refused, changed, retired and put back (0786). `tests/network_from_empty_demo.test.sql`: a real district's network map and cybersecurity page from nothing.

`tests/repairs_demo.test.sql`: photos, loaners, support hours and ticket rules (0824 to 0827).

`tests/help_desk_demo.test.sql`: a ticket from sent to closed with everyone it tells, and guides from written to found.

`tests/technology_demo.test.sql`, on the demo district: a help desk clerk can't approve a department requisition and the refusal is logged; the wall holds; the director opens a ticket and approves.

## Used by itself (0522)
With Business and Finance off, a restock is marked `outside`: the department approves it, the district's own purchasing office checks the money and
the law and places the order, and its order number is written on the request. Receiving puts the stock on the shelf. Whoever may ask for a purchase
may write that number down, because it is not placing an order. Sheets: Technology supplies, Open tech tickets. `tests/technology_alone_demo.test.sql`.
