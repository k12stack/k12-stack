# 00. Stage 1: repository and architecture assessment

Version 1.0.0 · Assessed 2026-11-29 against `main` at migration `0066`. No application code was changed.

## Technology stack
| Layer | What K12 Stack uses | Where |
|---|---|---|
| Database | Postgres with row-level security, run as Supabase in development and on a district server in production | `supabase/migrations/0001`–`0066` |
| Server logic | SQL server functions (`security definer`, owned by `k12_app`); Supabase Edge Functions for email, SMS, network collection and work order intake | `supabase/functions/` |
| Web app | Plain JavaScript pages, no build step | `app/`, `app/pages/<stack>.js` |
| Tests | SQL tests per stack against a throwaway database; Node tests for JS | `core/tests/`, `stacks/tests/`, `npm test` |
| Hosting | District server for real data; Vercel and Supabase for demos and pilots with synthetic data | `docs/deploy.md`, CLAUDE.md |

## Existing pieces the legal engine must reuse
| Need in the spec | What already exists | Gap |
|---|---|---|
| Tenant isolation | `org_id` on every district table, restrictive `org_wall` policy, `_org_table()`, functions owned by `k12_app` that can't bypass RLS, per-org audit chains (`docs/organizations.md`, `core/tests/orgs.test.sql`) | None. Every new district table must call `_org_table()` |
| Central settings | `settings` table: key, value, category, label, `value_type` (number, text, boolean, list, object, timezone), `owner` (architect, cfo, board, `department:<work>`), min/max, options. `set_setting()` checks the owner through `setting_problem()`, validates type and range, writes the audit log and publishes `core.setting.changed` (`0002`, `0008`) | No legal classification, citations, dependency map, impact preview, approval step, effective dating or version history |
| Authority | `authorize()` / `check_authority()`, `authority_rules`, `save_approval_rule()` (a person, a minimum role or a minimum level, optionally one department), delegations that end, "no one approves their own work" (`0002`, `0008`) | Destruction and hold actions need their own action names and approval matrix |
| Campus permissions | `campus_may(capability, target)`, campus scope and roles (`0061`) | Parent and guardian permissions don't exist yet |
| Audit | Append-only, hash-chained `audit_log` per organization; `verify_audit_chain()` | Legal configuration changes need structured before/after values, not just a detail string |
| Documents | `documents` filed once by SHA-256, with links and reuse count | No record-series classification, retention trigger or hold flag on documents |
| Records | `records` for vendors, items, contracts, account codes, assets, locations, with `trace` to events | Same: no classification |
| Events | `publish()`, subscriptions, `event_inbox`, `pg_notify` | The hold service and retention engine will subscribe to many events |
| Tasks | One task engine for PIA requests, board questions, trustee requests | Legal review queue and hold acknowledgments should use it |
| AI | Models run on the server; output is a draft (`wo_drafts`) that the database re-checks; per-person rate limits (`docs/security.md`) | No AI vendor/model registry, data-category restrictions or prompt/output retention |
| Messaging | `email-send`, `sms-send` Edge Functions with an outbox (`0053`) | Messages need retention classification and hold coverage |

## Modules that will need legal configuration
Existing: Core, Business Office (finance, purchasing, AP), Work Orders and Facilities, Facility Rentals, Project Management (capital and construction), Human Resource (including hiring), Information Technology (inventory, network, cyber), Campus (structure, staff and substitutes).
Coming soon in the catalog: Board and Governance (where records management lives, per `docs/stack-map.md`), Communications, Transportation, Energy.
Planned, not yet in the catalog: SIS, LMS and parent portal, document management, AI assistant, search and analytics, backups and integrations. The module catalog the engine uses is in [data/modules.json](data/modules.json).

## Where the engine integrates
The **Core Legal & Governance Engine** belongs in **Core**, beside authority, settings and audit, because every stack depends on it. The **Records Management** screens (inventory, disposition, holds) belong to the **Board and Governance** stack (Chief of Staff). Stacks reach the engine only through server functions and events, never by reading its tables directly.

## Security and tenant-isolation implications
1. **Two tiers of data.** The Texas baseline (rules, schedules, series, source library) is cross-district, read-only reference data maintained centrally. Each district's configuration, extensions, holds, court orders, parent permissions and audit history are district tables behind `org_wall`. Adding the baseline tables to the "outside the wall" list needs the owner's approval (CLAUDE.md).
2. **Court orders and parent permissions are highly sensitive.** They need their own capability, campus scoping, and a read log.
3. **The System Architect configures structure but never approves** (CLAUDE.md authority model). Legal settings that are district policy decisions therefore need an approver who is not the Architect.
4. **Destruction is an official action.** It goes through `authorize()` on the server like any other, with the approval matrix as its rule source.
5. **AI stays a drafter.** Every AI-facing function returns suggestions; none can call destruction, hold release or permission changes.

## Findings that shaped the design
- The settings registry is a good base but is single-valued and untyped for legal meaning. Rather than overload it, the engine adds a **legal setting definition** layer (metadata, rules, dependencies) and keeps district values versioned, with `settings` remaining the store for simple operational values.
- `set_setting()` saves immediately. Significant legal settings must instead go through **propose → impact preview → approve → effective date**.
- There is no student, guardian or SIS data model yet. The parent permission model is designed ahead of it so the SIS and LMS are built on it rather than retrofitted.
