# 11. Product development reference

Version 1.0.0 · Last verified 2026-11-29

How this knowledge base should shape a future K12 Stack **Records Management** capability. Nothing here is built yet. Per docs/stack-map.md, records retention belongs to the **Board and Governance** stack (Chief of Staff), and every other stack sends it events.

## Non-negotiable rules
1. **All destructive actions require authorized human approval.** The server checks the approver list (`authorize()`), not only the screen.
2. **AI may identify potentially eligible records. It never executes destruction**, places or releases a hold, or releases public information.
3. **No retention period is invented.** Rules come from `data/retention-series.json` or from a district-adopted record that cites its source.
4. **No date is computed from an unverified or compound period.** Rows with `verification_status` other than VERIFIED, or `retention_trigger` = "compound", need a person to set the rule.
5. **Holds win.** An active hold blocks destruction for everything in its scope.
6. **District extensions only lengthen.** A district may keep records longer than TSLAC's minimum, never shorter (LGC §203.042(b)). Maximum-period series (SD3575-11, SD3350-03) are the exception and produce destroy-by tasks.
7. **Every action is logged** in the audit chain, and disposition logs are PERMANENT (GR1000-40b).

## Capabilities
| Capability | What it does | Knowledge base sections | Key rules |
|---|---|---|---|
| Records inventory | Lists what each department keeps, where, in what format, who is custodian | [09](09-district-implementation.md), [03](03-records-by-department.md) | GR1000-40c |
| Retention schedule library | Loads SD, GR (and TX when captured) from the structured data, by edition | [02](02-retention-schedules.md), [data](data/README.md) | Schedule versioning below |
| Configurable retention rules engine | Maps each record kind in each stack to a series and a trigger | [02](02-retention-schedules.md), [04](04-electronic-records.md) | Rule 4; district settings registry |
| Retention trigger calculations | Computes eligibility dates only from VERIFIED, simple periods with a known trigger date | [06](06-records-disposition.md) | AV needs a district-set length; PERMANENT never |
| Legal hold management | Open, scope, notify, acknowledge, review, release | [05](05-legal-holds.md) | LGC §202.002; SD introduction |
| Records disposition workflows | Builds eligibility lists, routes for approval, records destruction | [06](06-records-disposition.md) | Rules 1, 2, 5 |
| Destruction authorization | Approver list by department and series from district policy | [06](06-records-disposition.md#destruction-authorization) | No self-approval (CLAUDE.md) |
| Destruction logs | Append-only, hash-chained, PERMANENT | [06](06-records-disposition.md#disposition-logs) | GR1000-40b |
| Records custodian assignments | Custodian role per department and series | [09](09-district-implementation.md) | LGC §203.022 |
| Compliance dashboard | Holds, overdue reviews, AV series without district lengths, unmapped record kinds; every number clicks through | [09](09-district-implementation.md) | CLAUDE.md conventions |
| AI-powered records classification | Suggests series for documents and messages; a custodian confirms | [10](10-ai-records-governance.md) | Rule 2 |
| Source-linked retention guidance | Every screen that shows a period shows its series, source URL and status | All | Plain-language copy with citations (CLAUDE.md) |
| Schedule version management | Stores each edition; flags series whose period changed (TSLAC asterisk); never rewrites past decisions | [GOVERNANCE.md](GOVERNANCE.md) | No silent overwrite |
| District-specific policy configuration | AV lengths, extensions, approvers, adopted schedule list; enforced only after the adopted policy is uploaded and attested | [09](09-district-implementation.md) | CLAUDE.md principle 5 |

## Data model notes for a future migration
These are design notes, not a migration. Any real tables follow CLAUDE.md conventions (`org_id`, `org_wall`, server functions only, numbered migration).
- `retention_series` (catalog, cross-district, read-only; loaded from data/): schedule_code, edition, number, title, description, retention_period (verbatim), status, source_url, last_verified.
- `retention_rules` (per district): record kind → series, trigger field, district extension, district AV length, adopted policy document.
- `legal_holds` and `legal_hold_scope` (per district).
- `disposition_batches` and `disposition_items` (per district, append-only).
- Every retained record kind carries `series_number` and the trigger date column the rule names.

## Events this capability would subscribe to
Examples in the `stack.thing.happened` format: `people.employee.separated` (starts separation-based periods), `student.student.withdrawn` (withdrawal-based periods), `finance.fiscal_year.closed` (FE periods), `governance.pia_request.received` (automatic hold), `governance.hold.released`. Event names are illustrative and must be added to docs/stack-map.md when built.

## Related design: family access and custody (LMS)
The LMS parent portal will rely on SD3200-03 (custody documents) and SD3225-02 (records of requests, disclosures and consents). See docs/design/lms-family-access.md.
