# Changelog

## 1.9.0 — 2026-12-09 (baseline TX-2026.12.1)
**Educator appraisal.** Migration `0190_legal_baseline_tx_2026_12_1.sql`. `TX-2026.12.0` is superseded and its rows stay as they were.
- **Added: 57 rules, educator appraisal** (`R-TX-APR-101` to `R-TX-APR-157`), from `data/appraisal_procedures.py`. Read in full on 2026-12-09: 19 TAC chapter 150 subchapters AA (150.1001-150.1008, 150.1001 as amended effective October 4, 2026), BB (150.1021-150.1028) and DD (150.1041-150.1043), from TEA's copies of the rules in effect; Education Code 21.351, 21.352, 21.3521, 21.353, 21.354, 21.3541, 21.355 and 21.356, at statutes.capitol.texas.gov through a browser, with their history lines. All 57 are VERIFIED. Each carries a `procedure` the Elevate Stack reads through the `elv_rules` view (0191). The rules proposed in the Texas Register on December 4, 2026 are not in it: proposed rules require nothing.
- **Working days.** Subchapter AA counts working days and does not define them. The rules say so in their notes; the Elevate Stack counts the district's own calendar (its decision D14).
- **Changed: the modules of six records rules** (`R-TX-REC-001`, `-002`, `-005`, `-007`, `-008`, `-009`) and of the settings that apply to every module, which now name the new Elevate module. Nothing else about them changed.
- **80 rules and all 56 settings carried forward unchanged.** No rule was dropped.
- **Sources.** `SRC-TX-TAC-150` and `SRC-TX-EDC-21H` are new.
- **Module** `elevate` added.
- **`pir_rules`** (0175) read every rule with a procedure; 0191 narrows it to rules that apply to the Public Information module, so chapter 552's register is what it was.
- **`scripts/build_legal_baseline.py`**: each version's header lines and note are written once in `VERSIONS`, so `0176` is byte-for-byte what it was.
- `core/tests/legal_baseline.test.sql` checks the supersession, that no rule was dropped, that no carried rule changed beyond its modules, and the 57 added rules.

**Review.** An AI agent read the rules and statutes and drafted these rules, on the owner's instruction to complete the Elevate Stack (2026-12-09); the pull request is the person's review that `14-legal-review-and-verification.md` asks for. No attorney has reviewed the readings.

## 1.8.0 — 2026-12-07 (baseline TX-2026.12.0)
**The first new baseline version.** Migration `0176_legal_baseline_tx_2026_12_0.sql`. `TX-2026.11.0` is superseded and its rows stay as they were.
- **Added: 46 rules, the procedures of Gov't Code chapter 552** (`R-TX-PIA-101` to `R-TX-PIA-146`), from `data/pia_procedures.py`. Subchapters D to K, §552.0031 and §662.003 were read in full at statutes.capitol.texas.gov on 2026-12-07. 42 are VERIFIED; 4 are UNVERIFIED and say what was not read (what a request to clarify does to the district's periods, the exceptions, the Attorney General's cost rules, case law). They cite nothing and count nothing, and they appear in the legal review queue.
- **Changed: `R-TX-PIA-004`** (§552.301(a)–(b)). The section was read in full, so the rule is restated from the whole of both subsections and its note that §552.302 was "not read" is replaced. It keeps its id and its history.
- **Changed: the modules of six records rules** (`R-TX-REC-001`, `-002`, `-005`, `-007`, `-008`, `-009`) and of eight settings, which apply to every module and so now name the new Public Information module. Nothing else about them changed.
- **33 rules and all 56 settings carried forward unchanged.** No rule was dropped. A district's approved values are keyed by setting, not by version, and are untouched.
- **A rule can carry a `procedure`** (`schemas/legal-rule.schema.json`): its key, its count and unit, the event it counts from, and the effective date of the last amendment its section's history shows. The Public Information Stack reads these through the `pir_rules` view (migration 0175). No day count is written anywhere else.
- **Sources.** `SRC-TX-GOV-552` lists what was read on each day. `SRC-TX-GOV-662` is new. Four items are added to "not yet read".
- **Module** `public_information` added.
- **How a version is published now** (`scripts/build_legal_baseline.py`): each version has a frozen copy of the registries under `data/published/<version>/`, and its migration is built only from that copy. `--publish` freezes the live registries; `--check` fails if a migration is out of date or if the live registries differ from the newest published copy. `0068` is byte-for-byte what it was.
- `core/tests/legal_baseline.test.sql` checks the supersession, that no rule was dropped, and exactly which carried rule changed.

**Review.** An AI agent read the statute and drafted these rules. The owner chose to publish them as a baseline version on 2026-12-07; the pull request is the person's review that `14-legal-review-and-verification.md` asks for. No attorney has reviewed the readings.

## 1.7.0 — 2026-11-29
**Phase 7 database**: migration `0074_legal_compliance.sql`.
- **One baseline per jurisdiction.** `district_jurisdictions` records each district's state (no row means US-TX). `current_legal_baseline()` with no argument follows it, so rules, setting definitions and defaults come from the district's own baseline. Retention schedules carry a jurisdiction, and a district reads only its own jurisdiction's schedules and series, so a Texas series can't be applied elsewhere. The Superintendent sets the jurisdiction with a board reference, only to a jurisdiction with a current baseline, and not after records or legal settings use the current one.
- **Legal review queue** (spec 14) built from the baseline: rules that are LEGAL REVIEW REQUIRED or UNVERIFIED, conflicts that escalate, settings that need counsel, plus court orders awaiting review and 18th-birthday reviews. `assign_legal_review` opens a `legal_review` task on the one task engine. `answer_legal_review` (legal counsel or the privacy officer, with a cited memo) records the district's answer and closes the task. It never changes the rule's status or any setting. `legal_review_analytics` gives open and answered counts, the oldest open item and the median days to an answer, by kind and by assignee.
- **Compliance dashboard.** `legal_compliance_summary` returns 16 tiles (legal review, configuration, holds, disposition, parent rights, AI, devices, baseline). Each has a count, words, its basis, and `legal_dashboard_items(key)` for the records behind it. Counts show open work; no tile ever says "compliant", and an empty one says "Nothing open". The Superintendent, chiefs and legal role holders can see it; the System Architect and trustees can't.
- Event `core.legal_baseline.changed`; task kind `legal_review`.
- `core/tests/legal_compliance.test.sql`: 43 checks. It uses a **synthetic** "US-ZZ" baseline, labeled as test data and not law, to prove that two districts on different baselines run side by side.

## 1.6.0 — 2026-11-29
**Phase 5 database**: migration `0073_students_guardians.sql`.
- Minimal shared records every stack will use: `students` (by campus, with birth date for the 18th-birthday review) and `guardians` (portal accounts outside the staff table). No stack keeps its own copy.
- `student_guardians`: a parent, legal guardian or person acting as a parent, verified by the campus (34 CFR §99.3), with one primary caregiver, pickup and emergency designations. Campus staff act only on students at the campuses they serve (`campus.students.view`, `campus.family.manage`).
- `parent_permissions` computes the 14 independent categories per parent (reference model defaults). A noncustodial parent keeps records access (34 CFR §99.4); pickup comes only from campus designation; records access never implies pickup or decisions; a restriction never spreads to another category.
- Court orders (`court_orders`, `court_order_effects`; Schedule SD3200-03) change nothing until reviewed by legal counsel or the privacy officer (`parents.order_review_required`), never the uploader or the System Architect, and never AI. Unreviewed or unclear effects show LEGAL REVIEW REQUIRED and keep current access. Pickup or possession limits flag CF-001. Expired orders are flagged and stop applying. Reminders before expiration use `parents.review_reminder_days`.
- Address redaction (Fam. Code §153.012): a reviewed order hides the named conservator's residence from other family members everywhere `family_contacts` is used; the campus keeps it.
- The 18th birthday: education-record, discipline, information and decision categories become LEGAL REVIEW REQUIRED and the portal stops showing them until counsel or the privacy officer resolves the review with a cited basis (`parents.age18_transfer`; UNVERIFIED exceptions are never decided in code).
- Primary caregiver invitations (owner's design): single-use, expiring links (`family_invitation_days`, default 7), hashed at rest, only for the address invited, refused without explanation for restricted addresses (the campus is alerted), scopes chosen by the caregiver, changeable and removable at any time. An accepted invitation is kept as consent (SD3225-02c, REQUIRES REVIEW). Invitations never grant or remove a legal parent's rights.
- `portal_view` checks every view and logs it to `disclosure_log` (SD3225-02a/b).
- Bulk import kinds `students` and `student_families`; demo seed `demo_students.sql`.
- A guardian's district is found from their guardian account (`current_org`, as for renters).
- `core/tests/legal_parents.test.sql`: 87 checks.

## 1.5.0 — 2026-11-29
**Phase 6 database**: migration `0072_legal_ai_devices.sql`.
- `ai_vendors` records each vendor's terms (district-hosted, zero retention, trains on data, data residency). A chief records them; the district approves vendors only through the `ai.approved_vendors` setting and its approvals.
- `ai_check` runs before any AI call and logs every answer to `ai_use_log`. It refuses: actions AI may never take (authorize destruction, place or release holds, override retention, change confidentiality or parent access, approve disclosures or legal changes, interpret court orders); vendors or uses the district hasn't approved; prohibited data categories; student information to anything but a district-hosted model; vendors that train on district data, keep it when the district requires zero retention, or store it outside the US when the district requires US-only. Trustees can't run district AI.
- `validate_ai_recommendation` requires rule ids, source citations, a confidence level and whether it is verified or an interpretation.
- `classify_ai_interaction`: a person, with a reason, decides whether an AI interaction is a record; a record needs a retention series and is classified through `classify_record`. Unclassified interactions are kept until someone decides.
- `report_device_record` answers four questions separately: is it a record, must it be kept, was the practice prohibited, is it a security or privacy issue, plus whether it must be transferred (Gov't Code §552.004(b)). Personal AI accounts are never approved district tools. `record_device_transfer` records the district copy.
- A departure checklist starts when an HR employee is marked Terminated and lists the holds naming that person; account closure waits for the hold check.
- Fix to `0070` and `0071`: tables keyed by `person` (HR employees) are now covered by holds and disposition through `_record_key_column`.
- `core/tests/legal_ai_devices.test.sql`: 44 checks.

## 1.4.0 — 2026-11-29
**Phase 4 database**: migration `0071_legal_disposition.sql`.
- Retention is computed only from VERIFIED, simple periods with a recorded trigger date, plus district extensions. AV uses the district's approved interpretation (fixed period only; others need a person); unconfigured AV, PERMANENT, compound periods and missing trigger dates are never turned into dates. Destroy-by series are flagged for a person to confirm.
- `disposition_gates` runs the gates on any record: classified, schedule adopted, rule exists, expired (every series on the record), no hold, no other restriction (special education parent notice, record still exists). `eligible_for_disposition` lists eligible records and destroys nothing.
- `request_destruction` (staff, never the System Architect) accepts only eligible records and refuses the rest with reasons. `approve_destruction` needs the roles the district's settings require (RMO, department head, superintendent, counsel for listed categories), dual approval, no self-approval, never the Architect.
- `execute_destruction` re-runs every gate (a hold placed after approval wins and the record is skipped), requires a method allowed for the request's confidentiality (a plain delete is refused), logs every copy from lineage (backups age out on the district's schedule), issues a certificate id, and writes the PERMANENT `disposition_log`, which no one can change or delete (GR1000-40b).
- `core/tests/legal_disposition.test.sql`: 43 checks.

## 1.3.0 — 2026-11-29
**Phase 3 database**: migration `0070_legal_holds.sql`.
- `record_classifications` (several series per record), `record_lineage` (every copy a record reached), `legal_holds`, `legal_hold_notices`, all behind `org_wall`.
- One hold service: `place_hold`, `extend_hold_scope`, `acknowledge_hold`, `release_hold`, `record_holds`, `hold_pia_records`; `classify_record`.
- **Holds block deletion at the database.** A `legal_hold_guard` trigger is on 14 tables: records, documents, tasks, requisitions, purchase orders, invoices, payment runs, ledger, work orders, inspections, AI work-order drafts, HR employees, job applications, email outbox. Deleting a district with active holds is refused; sandboxes are not affected.
- Hold scope: records named one by one are always covered; other dimensions (tables, series, departments, custodians, dates) intersect. A hold with no dimension covers nothing.
- Public Information Act requests open a hold automatically (LGC §202.002(b)) unless the district's `holds.triggers` setting says otherwise; responsive records join it through `hold_pia_records`.
- Release needs a role in `holds.release_authority` and a reason; never the System Architect; it destroys nothing and returns records to retention review.
- Impact previews now count classified records a retention change reaches, and how many are under hold.
- `core/tests/legal_holds.test.sql`: 40 checks. A blocked deletion rolls back its own statement, so the refusal is logged by the server function that tried, not by the trigger.

## 1.2.0 — 2026-11-29
**Phase 2 database**: migration `0069_legal_config.sql` adds four district tables behind `org_wall` (`legal_role_holders`, `legal_config_versions`, `legal_config_values`, `legal_config_approvals`) and the lifecycle functions `assign_legal_role`, `legal_impact_preview`, `propose_legal_change`, `approve_legal_change`, `reject_legal_change`, `rollback_legal_change`, `legal_value`, `legal_change_missing_roles` and `legal_settings_overview`.
- Proposers: the Superintendent, a chief, or a legal role holder; never the System Architect. Approvers: the roles each setting requires (RMO, legal counsel, board action by the Superintendent with a citation); never the proposer or the Architect; one person signs once.
- Blocked at proposal: non-modifiable settings, turning off mandatory holds, extensions on destroy-by series (CF-002), shortening retention, incomplete AV documentation, AI or the Architect as hold releasers, past effective dates, wrong types or values.
- Rollback proposes the earlier value through the same approvals; nothing changes silently.
- New events `core.legal_config.proposed` and `core.legal_config.approved` (docs/stack-map.md).
- `core/tests/legal_config.test.sql`: 54 checks, porting the reference model's impact-warning scenarios.

## 1.1.0 — 2026-11-29
**Phase 1 database** (owner approved the tables outside the wall, Nov 29, 2026): migration `0067_legal_baseline.sql` (11 global, read-only tables; `current_legal_baseline`, `legal_rule`, `legal_rules_for`, `legal_setting_def`, `retention_series_lookup`), migration `0068_legal_baseline_data.sql` generated by `scripts/build_legal_baseline.py`, test `core/tests/legal_baseline.test.sql`, allowlist in `core/tests/orgs.test.sql` and `docs/organizations.md`. `npm run test:kb` and CI now check that generated files are current and run the scenario tests.

## 1.0.0 — 2026-11-29 (baseline TX-2026.11.0)
First version of the Core Legal & Governance Engine foundation.

**Added**
- Stage 1: architecture assessment (00).
- Stage 2: knowledge base sections 01–14.
- Stage 3: 40 baseline rules, 56 setting definitions, derived dependency registry, 22-module catalog, 14 parent permission categories, 15 platform safeguards, 3 known conflicts; 8 JSON Schemas; district configuration template; source library.
- Stage 4: implementation plan (15).
- Stage 5: reference model and 47 scenario tests (16).

**Verified at source (2026-11-29)**
- 34 CFR §§99.3 (Parent, Eligible student, Disclosure), 99.4, part of 99.32; 34 CFR §300.624.
- Tex. Educ. Code §§26.002, 26.004, 26.008(a).
- Tex. Fam. Code §§153.012, 153.073, 153.074 (opening), 153.132 (items 1–10).
- NIST SP 800-88 Rev. 2 publication page (September 2025).

**Open** — the legal review queue in [14](14-legal-review-and-verification.md#legal-review-queue-the-open-questions).
