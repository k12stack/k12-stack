# Information Technology Stack

Help desk, equipment, supplies, replacement plans, IT purchasing, the network command center and cybersecurity compliance. App id `technology`, database module `technology`. Built in migrations `0024`–`0042` and `0060`; screens in `app/pages/it.js`, `it-inventory.js`, `it-network.js` and `it-cyber.js`. Live since `0106` (before that only the demo seed switched it on).

## Rules
- Every official action goes through `authorize()`, and the menu hides Network and Cybersecurity from people without `technology.network.view` or `technology.cyber.view` (`capabilities`, `role_capabilities`, `person_capabilities`). Hiding is a convenience; the server check is the rule.
- IT purchasing runs Director, then Finance, then the IT purchaser, with a recommendation at each step (`recommend_requisition`). No one approves their own requisition.
- Location sharing is opt-in per person (`set_location_sharing`); technicians see nearby open tickets only from people who opted in.
- Cybersecurity requirements are checked against the law the migrations cite: Tex. Educ. Code §11.175; Gov't Code §2054.5191, §2063.103 and §2063.302; Tex. Educ. Code §32.104 and §32.1021. The coordinator must be level 3 or above (owner decision, 2026-11-29).

- A person sees the tickets they sent and replies to them (0358). Notes, costs and supplies stay with IT. Only IT's side writes a note.
- Links to the district's other systems (`district_links`, 0359) are https only, kept by a manager here, and shown on the App's home.

- Check-out (0378): a device, a tagged copy or a number of one title, out to one student. The campus office does it for its own campuses (`sis.checkout.manage`, `student_campus_scope`); Technology only for the campuses someone else named for the person (`technology.checkout.manage`, `checkout_campuses`). `_checkout_ok(campus)` is the one check, and every student's name comes through it. Nothing is charged: `checkout_losses` keeps a proposed amount. A count changes no record, and whoever counted can't close it.

- Every open ticket is in the list: `it_tickets_page` searches (title, details, replies, fix, tag, name), filters and pages on the server (0786). The clock is when a ticket is due to be fixed; answering the person doesn't stop it.
- A tag already on file is refused by `save_device`. `change_device` changes, moves, retires (with a reason; not while a student has it) or puts back a device, and the audit log keeps what changed, from what. Equipment lists what is in use and has a purchase date; `it_find_devices` finds the rest. Screens find a device on the server as its tag is typed.

## Data
`checkouts` (one open row for each device or copy out), `material_titles`, `material_stock`, `material_copies`, `checkout_prices`, `checkout_losses`, `checkout_returns`, `checkout_counts` and `_count_lines`: no browser role reads them. `it_ticket_replies` is the talk on a ticket. `it_tickets`, `it_ticket_supplies`, `it_time_entries`; equipment as shared Core `records` with detail; `it_replacement_plans` and `_lines`; the network (`net_sites`, `net_nodes`, `net_links`, `net_ups`, `net_events`, `net_samples`, and the discovery tables from `0060`); cybersecurity (`cyber_requirements`, `cyber_evidence`, `cyber_training`, `cyber_staff_training`, `cyber_incidents`, `cyber_apps`, `cyber_prohibited`, `cyber_metrics`, `cyber_audit_runs`, `cyber_settings`); `staff_locations`. Every table is behind the organization wall.

## Events
Publishes `technology.*` events for tickets (`technology.ticket.replied` when either side writes), devices, orders, plans, network acknowledgements and cybersecurity changes, and uses Procurement's `procurement.stock.low` and `procurement.goods.received` to restock the depot. `docs/stack-map.md` also lists the Human Resource Stack's `people.employee.hired` for this stack (accounts). K12 Stack ends its own access after a last day (0350); a ticket for the Microsoft or Google account and equipment isn't built. The stack-to-stack table is in `docs/stack-map.md`.

Check-out publishes `technology.item.*`, `technology.returns.listed` and `technology.count.closed`, and hears Student Records' `student.enrollment.ended` and `.started` (`technology_on_student`).

## Settings
`checkout_accessories` and `checkout_family_view` (0378). `it_labor_rate`, `it_response_hours`, `it_nearby_miles` (read through `it_setting()`), and the district's `fiscal_year_start_month`. Cybersecurity choices live in `cyber_settings`.

## Tests
`core/tests/student_checkout_demo.test.sql`: check-out as the campus office, Technology, a parent and the superintendent, and everyone who is refused.

`tests/help_desk_demo.test.sql`: a ticket from sent to closed with everyone it tells, and guides from written to found.

`tests/technology_demo.test.sql`, on the demo district: a help desk clerk can't approve a department requisition and the refusal is logged; the wall holds; the director opens a ticket and approves.

## Used by itself (0522)
With Business and Finance off, a restock is marked `outside`: the department approves it, the district's own purchasing office checks the money and
the law and places the order, and its order number is written on the request. Receiving puts the stock on the shelf. Whoever may ask for a purchase
may write that number down, because it is not placing an order. Sheets: Technology supplies, Open tech tickets. `tests/technology_alone_demo.test.sql`.
