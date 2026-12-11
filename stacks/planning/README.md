# Planning and Funding

The Planning and Funding Stack (`planning_funding`; modules `planning` and `federal_programs`; departments Planning
and Accountability, and Federal Programs). Work order `docs/work-orders/2026-12-11-planning-funding.md`; decisions
`docs/decisions/0009-planning-funding.md`; the owner's directive `docs/design/planning-funding-directive.md`.

**Coming soon.** 0213 registers the stack, its modules and its departments. There are no tables, screens, events,
settings or tests yet, and the directive was received incomplete: see the work order before building anything here.

## Rules
- **One chain.** District priority, campus goal, performance objective, strategy, action step, assigned employee,
  funding source, budget, supporting evidence, measured outcome. A feature that breaks a link does not belong here.
- **The money stays in Business and Finance.** The award, its budget and its draws are finance records (0137). This
  stack names a grant, an account or a person by its Core record and hears about spending through events.
- **Read or not counted.** No requirement, deadline or percentage from law is in the system until its source is read
  and dated. Until then the screen says "Pause and confirm".
- **A person decides.** Drafting help only drafts, behind Core's `ai_check`, and names the data it used.

## Data
None yet.

## Events
None yet. They will be listed in `docs/stack-map.md` when they exist.

## Settings
None yet.

## Tests
None yet. `stacks/tests/contract.test.mjs` applies when the stack is live.
