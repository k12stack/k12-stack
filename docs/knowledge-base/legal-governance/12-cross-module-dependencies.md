# 12. Cross-module dependencies and impact analysis

## The dependency registry
`data/dependency-registry.json` is generated from the settings registry and the rules. For every setting it lists: dependent settings, settings that depend on it, affected modules, affected workflows, governing rules, required validation, potential conflicts, required approvals, migration behavior and rollback behavior. It is one reusable structure, not warnings written into each screen.

## Example impacts
| Setting changed | Modules the preview flags |
|---|---|
| Student record retention (extension on SD3300-04) | SIS, parent portal, document management, search and analytics, AI assistant, backups, governance |
| AV disposition period | Document management, messaging, work orders, projects, HR, SIS, reporting |
| Legal hold triggers | Every module |
| Confidentiality classes | Core permissions, search, exports, AI, integrations, document management, parent portal, SIS |
| Personal device policy | Authentication and devices, messaging, technology |
| AI data restrictions | AI assistant, integrations, search and analytics |
| Parent educational-record access | Parent portal, SIS, LMS |
| Court order address redaction | Parent portal, SIS, transportation, messaging |
| Electronic destruction standard | Document management, backups, technology, integrations |

Series-level settings (local extensions, AV interpretations) are scoped to the modules that actually hold those series, so a change to student health retention doesn't warn the work order module. Scenario test `test_student_record_retention_change` checks this.

## Before a significant change is saved
The impact preview (`schemas/impact-preview.schema.json`) shows:
1. What is changing (old and new value).
2. Why it matters.
3. The legal or regulatory authority (rule IDs).
4. Mandatory, discretionary or unresolved.
5. Affected modules and workflows.
6. Affected existing records and users, with counts that click through.
7. Whether historical records are affected.
8. Additional approvals required.
9. Whether migration or remediation is needed.
10. Conflicts, and whether the change is blocked.

Example: a district changes student record retention. The preview lists existing student records affected, records already scheduled for disposition, parent portal implications, SIS integrations, AI indexes and search, backups and archives, active holds on those records, reports and audit logs, and whether the change can apply retroactively (`records.retroactive_change_policy`).

Existing expiration dates never change silently. A change is **prospective** unless an approved migration says otherwise (SG-09).

## Change lifecycle
Draft → impact preview → approvals → scheduled effective date → effective → (superseded or rolled back). Each step is in the audit chain with before and after values. Rollback restores the prior version and re-evaluates affected records; it never destroys anything.
