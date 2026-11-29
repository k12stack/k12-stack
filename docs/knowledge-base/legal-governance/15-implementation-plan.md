# 15. Stage 4: product implementation plan

The database layers of all seven phases are built (migrations `0067`–`0074`). The Legal & Compliance screens are next. Everything else is not built yet. It follows CLAUDE.md: numbered migrations, `org_id` and `org_wall` on every district table, writes only through server functions owned by `k12_app`, `authorize()` for official actions, events for cross-stack effects, settings with owners, bulk-loadable configuration, and AI that only drafts.

## Database changes
### Central reference tables (cross-district, read-only to districts)
Adding these to the "tables outside the wall" list needs the owner's approval (docs/organizations.md).

| Table | Contents |
|---|---|
| `legal_baselines` | One row per published baseline (`TX-2026.11.0`), with status and effective date |
| `legal_sources` | The source library |
| `legal_rules` | Rules per baseline (`legal-rule.schema.json`) |
| `legal_conflicts` | Known conflicts (CF-001…) |
| `legal_setting_defs` | Setting definitions (`setting-definition.schema.json`) |
| `legal_setting_deps` | Dependency registry |
| `retention_schedules`, `retention_series` | Schedule editions and series (from the records knowledge base) |
| `parent_permission_categories` | The 14 categories |

Loaded by a seed script from the JSON in `data/`, never hand-edited in the database.

### District tables (behind `org_wall`; each gets `_org_table()`)
| Table | Purpose |
|---|---|
| `legal_config_versions` | One row per configuration version: baseline version, status, effective date, change reason, impact preview id |
| `legal_config_values` | Value per setting per version, decided by, decision reference, policy document hash, legal review status, next review |
| `legal_config_approvals` | Approvals for a version |
| `adopted_schedules` | Schedule, edition, adoption date, board reference, local amendments, effective date, last compliance check |
| `av_interpretations` | Six required fields per AV series |
| `retention_extensions` | Series, extra years, departments, authority |
| `record_classifications` | (record table, record id, series, trigger dates). Many rows per record allowed: multi-classification |
| `record_lineage` | (record, system, copy id, kind) for every copy |
| `legal_holds`, `legal_hold_scope`, `legal_hold_notices` | Holds, scope dimensions, notices and acknowledgments |
| `disposition_requests`, `disposition_items`, `disposition_approvals`, `disposition_log` | Requests, gate results, approvals, PERMANENT append-only log |
| `court_orders`, `court_order_effects` | Order documents (hash, review status, dates) and per-guardian, per-permission effects |
| `guardian_links`, `guardian_permissions` | Guardian identity per student and the permission matrix |
| `family_invitations` | Primary caregiver invitations (docs/design/lms-family-access.md) |
| `ai_vendors`, `ai_models`, `ai_use_log` | Approved AI vendors and models; every AI request with data categories and outcome |
| `legal_review_items` | The legal review queue (uses the task engine) |

## Server functions (APIs)
All `security definer`, owned by `k12_app`, revoked from `public` and `anon`, granted to `authenticated` only as screens need.

| Function | Does | Authority |
|---|---|---|
| `legal_rule(id)`, `legal_rules_for(module, series)` | Read baseline rules with citations | Staff |
| `legal_setting(key)` | Current value, definition, status, dependencies | Staff |
| `propose_legal_change(key, value, reason)` | Creates a draft version and returns the impact preview | Setting owner |
| `legal_impact_preview(key, value)` | The preview alone | Setting owner |
| `approve_legal_change(version)` | Records an approval; on the last one schedules the effective date | Approvers in the definition; never the proposer; never the System Architect |
| `rollback_legal_change(version)` | Restores the prior version | Same approvers |
| `classify_record(table, id, series[], triggers)` | Adds classifications | Custodian |
| `retention_status(table, id)` | Computed state per series, with reasons | Staff with access |
| `place_hold(matter, scope)`, `acknowledge_hold(id)`, `release_hold(id)` | Hold lifecycle; release recalculates eligibility only | Per `holds.*` |
| `hold_applies(table, id)` | Used by every module before any deletion | Internal |
| `eligible_for_disposition(series, before)` | Builds lists; never destroys | RMO, custodians, AI (read-only) |
| `request_destruction(items[])`, `approve_destruction(req)`, `execute_destruction(req)` | Runs the six gates every time; execution follows the disposition plan | Approval matrix through `authorize()` |
| `upload_court_order(student, file)`, `review_court_order(id, effects[])` | Upload stores the document and marks affected permissions LEGAL REVIEW REQUIRED; review applies effects | Campus roles with the court-order capability |
| `guardian_permissions(student, guardian)` | The matrix with basis per category | Campus; the guardian (own only) |
| `ai_request(...)` wrapper | Checks vendor, model, data categories and forbidden actions before any model call | Internal |

## Events
New: `core.legal_config.proposed`, `core.legal_config.effective`, `core.legal_config.rolled_back`, `governance.hold.placed`, `governance.hold.released`, `governance.disposition.approved`, `governance.disposition.executed`, `campus.court_order.reviewed`, `sis.student.turned_18`.
Subscribed: `governance.pia_request.received` (automatic hold), `hr.employee.separated` (departure checklist, separation triggers), `sis.student.withdrawn` (withdrawal triggers), `finance.fiscal_year.closed` (FE triggers), `technology.incident.opened` (preservation hold). Names follow `stack.thing.happened` and are added to docs/stack-map.md when built.

## Affected modules
Every module that deletes, purges, overwrites, exports or indexes data must: classify its record kinds (`records.series_classification_map`), register deletion paths with the hold service, call `hold_applies` before deleting, and record lineage for exports and integrations. First in line: Work Orders, Business Office, HR, Projects, Campus, messaging (email/SMS outbox), documents; then SIS, LMS, parent portal and transportation as they are built.

## Administration interface
A **Legal & Compliance** area in Core (structure) and Board and Governance (records work), with the navigation from the spec: Legal Framework · Jurisdiction & Regulatory Baseline · Records Retention Schedules · Record Series · AV Rules · Destruction & Disposition · Approval Authority · Legal Holds · Confidentiality & Privacy · Electronic Records · Personal Devices & Accounts · AI Governance · Parent & Guardian Rights · Court Orders · Cross-Module Dependencies · Compliance Dashboard · Audit History · Legal Review Queue · Source Library.

Every setting shows: name, current and default value, category, authority with links, plain-language explanation (with expandable legal detail), whether the district can change it, whether legal review is recommended or required, affected modules, dependencies, last modified, by whom, and approval status. Status colors never imply compliance just because a value is set; unresolved items say "Needs legal review" in words. Every count clicks through to its records (CLAUDE.md).

## Security and tenant isolation
- Baseline tables are global and read-only; district tables are walled. `core/tests/orgs.test.sql` must cover every new table.
- Court orders, guardian permissions and AI logs get dedicated capabilities and read logging.
- The System Architect configures structure only; legal decisions are approved by the roles in each setting's definition (CLAUDE.md authority model).
- `execute_destruction` requires a fresh, step-up session and re-runs all gates at execution time.
- No AI path can call `approve_*`, `execute_destruction`, `release_hold`, `review_court_order` or change a confidentiality class. Enforced by function grants, not by the UI.

## Phased roadmap
| Phase | Delivers | Exit test |
|---|---|---|
| 1. Baseline and registry | Central tables, loader from `data/`, read functions, Source Library and Legal Framework screens | Rules and settings readable with citations; validate.py passes in CI. **Database done Nov 29, 2026** (`0067`, `0068`, `core/tests/legal_baseline.test.sql`); screens to come |
| 2. District configuration lifecycle | Versioned values, propose → preview → approve → effective, audit, rollback | Scenario tests in `ImpactWarnings` pass as SQL tests. **Database done Nov 29, 2026** (`0069_legal_config.sql`, `core/tests/legal_config.test.sql`); record counts in previews arrive with phase 3 |
| 3. Classification and holds | `record_classifications`, lineage, hold service, PIA auto-holds; Work Orders, Business Office, HR, messaging integrated | `LegalHolds` scenarios pass in SQL. **Database done Nov 29, 2026** (`0070_legal_holds.sql`, `core/tests/legal_holds.test.sql`): 14 tables guarded |
| 4. Disposition | Eligibility lists, requests, gates, approval matrix, disposition plans, PERMANENT log, certificates | `DestructionGates`, `AVDisposition`, `ElectronicDestruction` pass in SQL. **Database done Nov 29, 2026** (`0071_legal_disposition.sql`, `core/tests/legal_disposition.test.sql`) |
| 5. Parent rights | Guardian links, permission matrix, court orders and review, 18th-birthday workflow, invitations. Built **with** the SIS and parent portal | `ParentPortal` scenarios pass in SQL. **Database done Nov 29, 2026** (`0073_students_guardians.sql`, `core/tests/legal_parents.test.sql`), with minimal shared student and guardian records; portal screens come with the parent portal |
| 6. Devices and AI | Device and account policy, departure checklist, AI vendor/model registry, `ai_request` wrapper, AI record classification | `PersonalDevices`, `AIRestrictions` pass. **Database done Nov 29, 2026** (`0072_legal_ai_devices.sql`, `core/tests/legal_ai_devices.test.sql`); the departure checklist starts from the HR status change directly until `hr.employee.separated` is published |
| 7. Compliance dashboard and second state | Dashboard, review queue analytics; a second state's baseline to prove separation | A district on each baseline runs side by side. **Database done Nov 29, 2026** (`0074_legal_compliance.sql`, `core/tests/legal_compliance.test.sql`), proven with a synthetic test baseline; a real second state's baseline needs its own verified research |

Each phase ports the matching reference-model tests to SQL tests under `core/tests/` or the owning stack.
