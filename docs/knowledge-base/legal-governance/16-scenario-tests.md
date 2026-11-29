# 16. Stage 5: scenario tests

The configuration model was run against 47 synthetic district scenarios in `reference-model/test_scenarios.py`. All pass.

```
cd docs/knowledge-base/legal-governance/reference-model && python3 -m unittest test_scenarios -v
```

| Group (spec section) | Scenarios | What they prove |
|---|---|---|
| Conflicting rules (§2) | 6 | A district can't shorten a TSLAC minimum; may lengthen; an extension on a destroy-by series is blocked (CF-002); a user preference can't override confidentiality; a department setting can't override a hold; the FERPA/Texas parent-definition conflict escalates instead of resolving itself |
| Active legal holds (§6) | 6 | A hold blocks in-scope destruction; doesn't reach unrelated records; release recalculates and destroys nothing; overlapping holds keep records held; AI can't release; litigation can't be set to "no hold" |
| AV disposition (§4C) | 3 | Unconfigured AV blocks destruction; a fully documented fixed-period interpretation plus approvals allows it; missing documentation counts as unconfigured |
| Destruction gates (§5) | 10 | All six gates, including unclassified records, unadopted schedules, compound periods needing a person, PERMANENT series, AI as actor, AI as approver, dual approval, special education parent notice, and a multi-classified collection that waits for its longest series |
| Confidential electronic destruction (§7) | 2 | A plain delete in a derived system is flagged as not secure; backups age out on schedule and the disposition log is PERMANENT |
| Personal-device records (§8) | 2 | Official business in personal Gmail is a record, a prohibited practice, a privacy violation and a transfer task, all at once; personal content isn't a record |
| AI data restrictions (§9) | 5 | Forbidden actions, prohibited data, student data only to district-hosted models, unapproved vendors, recommendations without citations |
| Parent portal and court orders (§10) | 8 | A noncustodial parent keeps records access; a pickup restriction doesn't remove it (and flags CF-001); records access doesn't imply pickup or decisions; an unreviewed order changes nothing; a reviewed specific revocation affects only that permission; an order about Parent B doesn't touch Parent A; the 18th birthday triggers review; unverified identity gets nothing |
| Cross-module impact warnings (§11) | 5 | A student-retention change flags SIS, parent portal, document management, search, AI and backups but not work orders, counts only records with that series, and finds records under hold and scheduled for disposition; blocked changes say why; an edition change requires migration and counsel; AI restriction changes reach AI and integrations |

## What the tests changed
- **Impact analysis was too broad.** The first version flagged every module for any retention extension. Series-level settings are now scoped to the modules and records that actually hold the series (`test_student_record_retention_change` checks both inclusion and exclusion).
- The tests confirmed the engine refuses to compute dates from periods it can't parse, such as grade books (SD3325-02); a person has to set those rules.

## What the tests don't cover yet
Real data volumes, SQL enforcement and row-level security, concurrency between a hold being placed and a destruction executing, and the UI. Phases 2–6 of the plan port each group to SQL tests.
