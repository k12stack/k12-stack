# Stacks
One folder per stack: finance, people, procurement, facilities, rentals, capital, transportation, nutrition, technology, governance (with the Trustee Portal), student, learning, safety.

Each stack folder holds its README (rules, data, events), its client (`index.js`), and its tests (`tests/*.test.sql`). Server functions live in `supabase/migrations/`.
Which chief owns each stack, and which departments and modules belong to it: docs/stack-map.md › Who owns what.
Stacks never call each other directly; they publish and subscribe to events through Core. A subscription can name a handler function that runs in the same transaction (see `0003`).

Shared things (vendors, contracts, items, accounts, assets, locations) are Core `records`. A stack adds a detail table keyed by the record id; it never keeps its own copy.

| Stack | Status |
|---|---|
| Procurement | Ported: vendors, contracts, requisitions, POs, receiving, inventory. Part of the CFO's Finance and Business Office Stack (Purchasing department) |
| Finance | Ported: budget, ledger, AP queue, match, approvals, payment runs. Part of the CFO's Finance and Business Office Stack (Accounts Payable department). Payroll goes to the Human Resource Stack |
| Facilities | Ported: work orders with deadlines and escalation, parts, assets and preventive maintenance, inspections, campus health and FCI, AI intake drafts (from MWOS). Building automation to come |
| Facility Rentals | Ported from FacilityLink: renter accounts, venues, quotes, recurring requests, approvals with insurance checks, payments and deposits, setup work and HVAC through Facilities |
| Capital Projects | Phase 1 of the Kahua replacement: programs, funding and bond sales, projects, budgets, transfers, commitments from Procurement and actuals from Finance |
| People | Human Resource Stack phase 1 (0016): positions, work calendars and pay dates, pay rates with the mid-year annualizer and explainer, credentials with expiry alerts, clearances, onboarding, My HR. Payroll runs in Finance from HR's events |
| Others | Not yet ported |

Test fixtures shared by stack tests: `stacks/tests/fixture.sql`. Client tests: `stacks/tests/*.test.mjs`.
