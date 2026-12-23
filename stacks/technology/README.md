# Information Technology Stack

Help desk, equipment, supplies, replacement plans, IT purchasing, the network command center and cybersecurity compliance. App id `technology`, database module `technology`. Built in migrations `0024`–`0042` and `0060`; screens in `app/pages/it.js`, `it-inventory.js`, `it-network.js` and `it-cyber.js`. Live since `0106` (before that only the demo seed switched it on).

## Rules
- Every official action goes through `authorize()`, and the menu hides Network and Cybersecurity from people without `technology.network.view` or `technology.cyber.view` (`capabilities`, `role_capabilities`, `person_capabilities`). Hiding is a convenience; the server check is the rule.
- IT purchasing runs Director, then Finance, then the IT purchaser, with a recommendation at each step (`recommend_requisition`). No one approves their own requisition.
- Location sharing is opt-in per person (`set_location_sharing`); technicians see nearby open tickets only from people who opted in.
- Cybersecurity requirements are checked against the law the migrations cite: Tex. Educ. Code §11.175; Gov't Code §2054.5191, §2063.103 and §2063.302; Tex. Educ. Code §32.104 and §32.1021. The coordinator must be level 3 or above (owner decision, 2026-11-29).

## Data
`it_tickets`, `it_ticket_supplies`, `it_time_entries`; equipment as shared Core `records` with detail; `it_replacement_plans` and `_lines`; the network (`net_sites`, `net_nodes`, `net_links`, `net_ups`, `net_events`, `net_samples`, and the discovery tables from `0060`); cybersecurity (`cyber_requirements`, `cyber_evidence`, `cyber_training`, `cyber_staff_training`, `cyber_incidents`, `cyber_apps`, `cyber_prohibited`, `cyber_metrics`, `cyber_audit_runs`, `cyber_settings`); `staff_locations`. Every table is behind the organization wall.

## Events
Publishes `technology.*` events for tickets, devices, orders, plans, network acknowledgements and cybersecurity changes, and uses Procurement's `procurement.stock.low` and `procurement.goods.received` to restock the depot. `docs/stack-map.md` also lists the Human Resource Stack's `people.employee.hired` for this stack (accounts). K12 Stack ends its own access after a last day (0350); a ticket for the Microsoft or Google account and equipment isn't built. The stack-to-stack table is in `docs/stack-map.md`.

## Settings
`it_labor_rate`, `it_response_hours`, `it_nearby_miles` (read through `it_setting()`), and the district's `fiscal_year_start_month`. Cybersecurity choices live in `cyber_settings`.

## Tests
`tests/technology_demo.test.sql`, on the demo district: a help desk clerk can't approve a department requisition and the refusal is logged; the wall holds; the director opens a ticket and approves.

## Used by itself (0522)
With Business and Finance off, a restock is marked `outside`: the department approves it, the district's own purchasing office checks the money and
the law and places the order, and its order number is written on the request. Receiving puts the stock on the shelf. Whoever may ask for a purchase
may write that number down, because it is not placing an order. Sheets: Technology supplies, Open tech tickets. `tests/technology_alone_demo.test.sql`.
