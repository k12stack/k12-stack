# 14. Legal review and verification

## Statuses
| Status | Meaning | Enforced as law? |
|---|---|---|
| VERIFIED | Supported by a current primary legal or regulatory source that was read | Yes |
| REGULATORY GUIDANCE | Supported by official interpretation or guidance (including technical standards) | As guidance; the setting says so |
| DISTRICT CONFIGURATION | Determined by local policy or an authorized district decision | As district policy |
| LEGAL REVIEW REQUIRED | Interpretation or applicability needs district counsel | No. The engine escalates or blocks |
| UNVERIFIED | Not enough authoritative support | No. Kept visible only |
| SUPERSEDED | Replaced by a newer authority | No. Kept for history |

## Verification procedure (spec §13)
For each rule: locate the primary source · confirm the current text · identify the section or series · record the exact URL · record the revision or effective date · explain it in plain language · say what is mandatory and what is discretionary · list exceptions · list district decisions required · list open questions · list cross-module effects · assign a status. Preferred sources: Texas Legislature Online, TSLAC, Texas Attorney General, TEA, U.S. Department of Education, U.S. Department of Justice, eCFR, U.S. Code, NIST. Secondary sources may supplement but are never the only authority.

Never invent a citation, series number, period or interpretation. When the source is unclear, record the question and create a configuration variable for it.

## Change control
- Baseline changes: edit `data/build_registries.py` (rules) or the records knowledge base's source tables (series), rebuild, run `validate.py` and the scenario tests, and log the change in [CHANGELOG.md](CHANGELOG.md). Superseded rules keep their record with `superseded_date`; nothing is deleted. Once a baseline version has run anywhere it is never edited: give the change a new version in `build_registries.py`, freeze it with `scripts/build_legal_baseline.py --publish`, and add a new numbered migration that supersedes the version before (first done for `TX-2026.12.0`, migration 0176).
- District changes: through the change lifecycle in [12](12-cross-module-dependencies.md#change-lifecycle).

## Legal review queue (the open questions)
These are the items the engine keeps visible as LEGAL REVIEW REQUIRED or UNVERIFIED:

| # | Question | Rules / settings |
|---|---|---|
| Q1 | Does a court order denying possession of or access to a child end that parent's education-record access? (FERPA §99.4 vs. Educ. Code §26.002) | CF-001, R-TX-EDC-001 |
| Q2 | What happens to parent access at 18, including dependents? (§§99.5, 99.31 not read) | R-US-FERPA-003, `parents.age18_transfer` |
| Q3 | Exact disclosure-log requirements and exceptions | R-US-FERPA-004 |
| Q4 | Joint managing conservators' education decision rights | R-TX-FAM-003 |
| Q5 | Which electronic methods satisfy LGC §202.003(b) | R-TX-REC-010, `edisposal.methods_by_class` |
| Q6 | Whether the district's scanning program meets TSLAC's rules | R-TX-REC-013, `edisposal.scan_then_destroy` |
| Q7 | Immutable backups that outlive destruction | `edisposal.immutable_backup_exception` |
| Q8 | Which events beyond litigation, PIA and audit trigger holds, and when anticipation of litigation creates a duty | `holds.triggers` |
| Q9 | Remote wipe of personal devices | `devices.remote_wipe` |
| Q10 | Whether particular AI prompts, outputs and summaries are records | R-TX-AI-001 |
| Q11 | COPPA and Texas student data privacy for AI and vendors | R-US-COPPA-001, R-TX-PRIV-001 |
| Q12 | Destroy-by series under an active hold | CF-003 |

Plus the records knowledge base's [gaps and counsel review list](../texas-records-management/GAPS-AND-COUNSEL-REVIEW.md).
