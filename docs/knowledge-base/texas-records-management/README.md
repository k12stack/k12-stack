# Texas school district records management knowledge base

The reference K12 Stack uses for records retention, legal holds, disposition and public information in Texas public school districts. It is written for three readers: people building K12 Stack, AI agents working in this repository, and district staff checking how the software handles their records.

**This is not legal advice.** It traces requirements to their sources and marks how sure we are of each one. District counsel and the district's Records Management Officer decide what applies to a district.

Last full verification pass: **2026-11-29**; retention series compared with TSLAC's Word editions **2026-12-02**. Chapter 552's procedures read **2026-12-07**. Knowledge base version: **1.3.0** (see [CHANGELOG.md](CHANGELOG.md)).

## Read this first
1. Retention periods on TSLAC schedules are **minimums**. A district may keep records longer. It may never keep them for less ([Local Government Code §203.042(b)](01-legal-framework.md#retention-periods)).
2. No record may be destroyed while litigation, a claim, an audit, a public information request or similar action involving it is pending ([LGC §202.002](01-legal-framework.md#limits-on-destruction); [Schedule SD introduction](02-retention-schedules.md#rules-that-apply-to-every-series)).
3. A schedule can be used to destroy records only after the district has adopted it ([TSLAC warning](02-retention-schedules.md#adoption-and-compliance)).
4. Software, including AI, may find records that look eligible for destruction. **Only an authorized person may approve destruction.** See [06-records-disposition.md](06-records-disposition.md) and [10-ai-records-governance.md](10-ai-records-governance.md).

## Status labels
Every requirement carries one of these labels. The full convention is in [GOVERNANCE.md](GOVERNANCE.md#legal-review-status-convention).

| Label | Meaning |
|---|---|
| **VERIFIED** | Confirmed against an authoritative source on the date shown. |
| **REQUIRES REVIEW** | Source identified, but applicability or interpretation needs review by the RMO or counsel. |
| **UNVERIFIED — LEGAL REVIEW REQUIRED** | Not enough evidence to state the requirement. Do not build on it. |
| **SUPERSEDED** | Replaced by a newer authoritative source. Kept for history. |

Each statement is also tagged by source tier: **Tier 1** binding law, **Tier 2** official agency guidance, **Tier 3** professional guidance, **Tier 4** secondary research. See [SOURCES.md](SOURCES.md).

## Contents
| # | Section | What's in it |
|---|---|---|
| 01 | [Legal framework](01-legal-framework.md) | Local Government Records Act (LGC Title 6, Chapters 201–205), Government Code Chapters 441 and 552, TSLAC rules, federal overlays |
| 02 | [Texas retention schedules](02-retention-schedules.md) | Schedules SD, GR, TX and others; editions; adoption; rules that apply to every series; how to read a series |
| 03 | [Records by department](03-records-by-department.md) | Series grouped under 16 district departments |
| 04 | [Electronic records](04-electronic-records.md) | Email, Teams, SharePoint, OneDrive, Google Workspace, texts, social media, video, mobile devices, ERP/SIS, cloud, AI |
| 05 | [Legal holds and preservation](05-legal-holds.md) | Holds for litigation, claims, audits, PIA requests, investigations; release |
| 06 | [Records disposition](06-records-disposition.md) | Eligibility, authorization, destruction methods, logs, unscheduled records |
| 07 | [Public information and disclosure](07-public-information.md) | PIA definitions, deadlines, FERPA interaction, redaction workflow |
| 08 | [Digitization and preservation](08-digitization-preservation.md) | Electronic storage, source-document destruction, metadata, integrity, migration |
| 09 | [District implementation](09-district-implementation.md) | RMO designation, records program, custodians, inventories, training |
| 10 | [AI records governance](10-ai-records-governance.md) | Prompts, outputs, summaries, AI-assisted decisions, human approval |
| 11 | [Product development reference](11-product-development.md) | How this knowledge base shapes K12 Stack features |
| — | [Gaps and counsel review](GAPS-AND-COUNSEL-REVIEW.md) | What is not yet verified and what district counsel must review |
| — | [Structured data](data/README.md) | 461 rows from Schedules SD and GR (431 series, 21 group headings, 9 withdrawn) as JSON and CSV |
| — | [Sources](SOURCES.md) · [Governance](GOVERNANCE.md) · [Changelog](CHANGELOG.md) | Source register, update procedures, history |

## Quick facts (all VERIFIED 2026-11-29 unless noted)
- **Schedule SD** (Records of Public School Districts), Third Edition. TSLAC lists it as effective May 23, 2018. Since December 25, 2025 it is adopted as its own rule, 13 TAC §7.131. Source: [TSLAC](https://www.tsl.texas.gov/slrm/localretention/schedule_sd); [Texas Register, Dec. 19, 2025](https://www.sos.texas.gov/texreg/archive/December192025/Adopted%20Rules/13.CULTURAL%20RESOURCES.html).
- **Schedule GR** (Records Common to All Local Governments), Revised Fifth Edition, effective April 17, 2016; now 13 TAC §7.126.
- **Schedule TX** (Records of Property Taxation), Third Edition, effective April 3, 2011; now 13 TAC §7.134.
- When SD conflicts with GR or TX, **SD prevails** (Schedule SD, Retention Note a).
- **Destroying a record unlawfully** is a Class A misdemeanor for local government officers and employees ([LGC §202.008](01-legal-framework.md#penalties)).

## For AI agents
Read the "TEXAS RECORDS MANAGEMENT KNOWLEDGE BASE" section of the repository's [CLAUDE.md](../../../CLAUDE.md) before working on anything that keeps, deletes, holds or discloses records.
