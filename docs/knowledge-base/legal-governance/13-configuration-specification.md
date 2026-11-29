# 13. Configuration specification

## Three layers
| Layer | Who owns it | Where | Changes by |
|---|---|---|---|
| **Baseline** (state + federal rules, schedules, series, sources) | K12 Stack, centrally, per state | `data/texas-baseline-rules.json`, the records knowledge base's series data | New baseline version after verification |
| **Setting definitions** (what can be configured and what it affects) | K12 Stack | `data/settings-registry.json`, `data/dependency-registry.json` | Code review |
| **District configuration** (the district's values, AV interpretations, extensions, approval matrix, holds, court orders, parent permissions) | Each district | District tables behind `org_wall` (`schemas/district-config.schema.json`) | Propose → preview → approve → effective |

One district's configuration never affects another. The baseline is shared and read-only to districts.

## Legal rule record
Schema: `schemas/legal-rule.schema.json`. Fields: rule ID · name · jurisdiction · legal domain · applicable departments · applicable modules · record series · authority type and level · citation · source IDs and URL · source revision date · last verification date · effective date · superseded date · description · legal significance · operational consequence · legal interpretation · configuration type · setting keys · default value · allowed values · required · district override · department override · legal review required · verification status · dependencies · downstream impacts · enforcement behavior · audit requirements · change history.

## Setting definition
Schema: `schemas/setting-definition.schema.json`. Each setting has a plain-language **explanation**, its **legal significance**, and its **operational consequence**, plus: category (one of six), UI section, type, default, allowed values, governing rules, owner, whether the district can modify it, legal review (none, recommended, required), affected modules, dependent settings, workflows, validation, conflicts, approvals, migration and rollback behavior, and whether a change is significant (requires a preview).

56 settings are defined, covering adopted schedules, series, AV, destruction authority, holds, electronic destruction, personal devices, AI, confidentiality and parent rights.

## Other records
Legal hold, court order, parent permission set, destruction request, impact preview: see `schemas/`.

## Validation
`reference-model/validate.py` checks every rule and setting against its schema, that every rule cites a source in the library (unless UNVERIFIED), that VERIFIED rules cite only verified sources, that LEGAL REVIEW REQUIRED rules are flagged for review, and that every module, setting and rule referenced exists. It also validates the district template.
