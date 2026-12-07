# Core Legal & Governance Engine

The foundation for K12 Stack's configurable legal and records-governance system. Texas public school districts are the first baseline. A district configures its own legal, records, privacy, access and operational requirements here, without code changes, and sees what every change affects before it takes effect.

**This is product architecture and research, not legal advice.** It keeps what the law requires, what guidance says, what the district decided, and what is still uncertain visibly separate.

Version 1.8.0 · Texas baseline `TX-2026.12.0` (supersedes `TX-2026.11.0`) · Last verified 2026-12-07

## What's here
| Part | What it is |
|---|---|
| [00 Architecture assessment](00-architecture-assessment.md) | Stage 1: what K12 Stack already has and where the engine fits |
| [01](01-legal-framework.md)–[14](14-legal-review-and-verification.md) | Stage 2: the knowledge base, one section per domain |
| [15 Implementation plan](15-implementation-plan.md) | Stage 4: database, server functions, modules, admin UI, tenant isolation, phased roadmap |
| [16 Scenario tests](16-scenario-tests.md) | Stage 5: 47 district scenarios run against the model, and what they showed |
| [data/](data/) | Stage 3: Texas baseline rules, settings registry, dependency registry, modules, parent permission categories, safeguards (built by `data/build_registries.py`) |
| [schemas/](schemas/) | JSON Schemas for rules, settings, district configuration, holds, court orders, parent permissions, destruction requests, impact previews |
| [sources/](sources/) | Source library: every source, its tier, what was read, and its status |
| [templates/](templates/) | District configuration template, AV interpretation record, court order review form, hold notice |
| [reference-model/](reference-model/) | An executable specification of the engine (Python, no dependencies beyond `jsonschema` for validation) and its scenario tests |
| [CHANGELOG.md](CHANGELOG.md) | History |

Retention series, schedule editions and the Texas records statutes are in the companion [Texas records management knowledge base](../texas-records-management/README.md). This engine builds on it rather than repeating it.

## The six kinds of requirement
Every rule and setting is labeled with one of these, and the label is shown wherever the setting appears.

| Category | Meaning | Can the district change it? |
|---|---|---|
| Mandatory legal requirement | Set by statute or regulation | No |
| Regulatory requirement | Set by official agency rule or guidance | No, except as the guidance allows |
| District policy decision | Set by the board or an authorized district decision | Yes, with the named approver |
| Configurable operational practice | How the district runs things | Yes |
| Recommended safeguard | K12 Stack's protective default | Yes, with a warning |
| Unresolved legal interpretation | The law leaves room; counsel decides | Yes, only with legal review |

## Verification statuses
VERIFIED · REGULATORY GUIDANCE · DISTRICT CONFIGURATION · LEGAL REVIEW REQUIRED · UNVERIFIED · SUPERSEDED. Definitions and the verification procedure are in [14](14-legal-review-and-verification.md). An UNVERIFIED rule is never enforced as law; it stays visible so the question isn't lost.

## How to rebuild and test
```
python3 docs/knowledge-base/legal-governance/data/build_registries.py        # rebuild registries
python3 docs/knowledge-base/legal-governance/data/build_registries.py --check
python3 docs/knowledge-base/legal-governance/reference-model/validate.py    # schemas + cross-references
cd docs/knowledge-base/legal-governance/reference-model && python3 -m unittest test_scenarios -v
```

## Non-negotiable safeguards
The 15 safeguards in [data/platform-safeguards.json](data/platform-safeguards.json) are architecture, not settings. The two that matter most: **no AI and no scheduled job ever authorizes destruction or releases a hold**, and **a legal hold always overrides routine disposition**.
