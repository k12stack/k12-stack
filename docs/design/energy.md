# Energy Management: design

Binding parts of the design. Work order `docs/work-orders/2026-12-05-energy.md`, decisions
`docs/decisions/0005-energy.md`, stack README `stacks/energy/README.md`.

## Shape
- **Hierarchy.** District › campus (a Core location record) › building (`energy_sites`) › utility account › meter ›
  submeter › equipment (phase 3). A meter can serve several buildings by share; a building can have several meters.
- **Exceptions are the product.** Every detector writes to one table, `energy_exceptions`, with a title, a plain
  description, a likely cause, a next step, severity, an estimated monthly cost, a confidence and its evidence. The
  command center is that table, ranked. A new detector in any phase adds a `kind`, not a screen.
- **One open exception per kind and subject** (the bill, else the meter, else the account). Running the checks again
  refreshes it. A person closes it with a note; the same problem is not raised again for 7 days.
- **Priority** = (0.5 money + 0.3 severity + 0.2 age) × (0.5 + 0.5 confidence) × 100. Money saturates at an estimated
  $2,000 a month; age at 14 days.

## Data quality
- A reading is `measured` or `estimated` (the utility's own flag). There is no third state for "we filled it in".
- A load of readings with any bad row is refused whole.
- A missing hour is a missing row. Charts shade it. Sums over a window say what they cover.

## Safety boundaries
- No function in the module writes outside the database. Phase 3's gateway is read only.
- The agent (phase 5) calls the same server functions a Specialist does, under its own staff record, and every one of
  them runs `authorize()`. A requisition it drafts is submitted by a person. A kill switch setting stops the agent's
  actions; detectors and the command center keep running, because they never depended on it.
- Keys for model providers live in the server's secret store and are used only by server functions.

## Other stacks
- Business and Finance: a provider can name the vendor it is paid as, and an account the code it is paid from. Bills
  become requisitions through Business and Finance's own `submit_requisition`, by a person (phase 2).
- Work Order: an exception drafts a work order through `create_work_order` (phase 6).
- Student Records: the school calendar arrives by event (phase 6).
- Core: documents, notifications (`energy.exception` for High and Critical items, to the department head), audit.
