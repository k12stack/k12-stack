# Gaps and counsel review

What this knowledge base does not yet establish, and what a district's counsel and Records Management Officer must review before relying on it. Updated 2026-11-29.

## Legal research gaps (to close in the next verification pass)
| # | Gap | Why it matters | Where it's used |
|---|---|---|---|
| G1 | **Owner decision, 2026-12-02: not pursued.** K12 Stack follows the schedules as TSLAC publishes them (web and Word editions, compared with each other in 1.2.0). Comparing them with the figures adopted at 13 TAC §§7.131 and 7.126 is not planned. This is a decision about scope, not a verification: the rows' `binding_text_check` still says the rule figure was not compared | The adopted figure is the binding text; a district that needs that assurance takes it from its records management officer or counsel | All structured data |
| G2 | **Closed 2026-12-02 for abridged text**: every abridged cell was completed from TSLAC's Word editions (CHANGELOG 1.2.0). Still open: the 16 rows marked REQUIRES REVIEW because one retention cell covers several sub-items | A person must read which sub-item applies before a rule is configured | data/, section 03 |
| G3 | Local Schedule **TX** series | Needed by districts that assess or collect taxes | Section 02 |
| G4 | **13 TAC Chapter 7** electronic records and microfilm rules | Required before any "scan, then destroy paper" feature | Sections 04, 06, 08 |
| G5 | **LGC Chapter 204** (microfilm) | Same | Section 08 |
| G6 | **FERPA** (34 CFR Part 99). *Partly closed 2026-11-29:* §§99.3 and 99.4 VERIFIED (see [legal-governance 01](../legal-governance/01-legal-framework.md)). Still open: §99.5 transfer at 18, §99.31 dependents, §99.37 directory information, full §99.32 | Student records, parent portal | Sections 01, 07; docs/design/lms-family-access.md |
| G7 | **IDEA** destruction-of-information rule. *Closed 2026-11-29:* 34 CFR §300.624 VERIFIED (legal-governance 01) | Special education disposition notice | Sections 01, 06 |
| G8 | **2 CFR Part 200** record retention section and its current number | Grant records; SD cites an outdated section | Section 01 |
| G9 | **Penal Code §37.10** | Felony exposure for records tampering | Section 01 |
| G10 | **Gov't Code Chapter 552** exceptions, third-party notice, charges, AG previous determinations on FERPA redaction | Disclosure workflow | Section 07 |
| G11 | TEC and TAC sections Schedule SD cites in its remarks | Underlying requirements | Section 01 |
| G12 | Texas **Family Code** conservatorship provisions. *Mostly closed 2026-11-29:* §§153.012, 153.073, 153.074, 153.132 VERIFIED (legal-governance 01). Joint managing conservatorship still open | Parent portal custody rules | docs/design/lms-family-access.md |
| G13 | Texas student data privacy law (for example Education Code Chapter 32) and COPPA | AI tools and vendor contracts | Section 10 |
| G14 | Penalties and case law on spoliation; when the duty to preserve begins | Hold triggers | Section 05 |
| G15 | Section headings for GR Part 4 rows from GR1075-15 onward and GR5750 (not captured) | Navigation only | data/ |
| G16 | Whether TSLAC has adopted or proposed new SD, GR or TX editions after the late-2025 comment period | Schedule currency | Section 02 |
| G17 | TASB policy codes for records management (Tier 3) | How districts adopt programs | Section 09 |

## Items requiring district counsel review
These need a lawyer's judgment for each district, even after the research gaps are closed.
1. **Which schedules the district has adopted** (SD and GR always; TX, PS, EL, PW as applicable) and the date of its declaration of compliance.
2. **AV periods.** The district must set a length for each AV series it wants the system to manage.
3. **District extensions** beyond TSLAC minimums.
4. **Who may authorize destruction**, place holds and release holds.
5. **Hold triggers**: when a demand letter, complaint, investigation or incident is enough to start a hold.
6. **Electronic destruction methods** that satisfy LGC §202.003(b) for confidential records.
7. **Email, chat and text classification defaults**, including whether auto-delete is acceptable for transitory and routine series.
8. **Personal devices and personal AI accounts** under Gov't Code §§552.002(a-2) and 552.004(b).
9. **AI records**: our readings in section 10 that prompts, outputs and summaries fall under particular series.
10. **FERPA redaction** without an Attorney General ruling.
11. **Parent portal custody rules** (see docs/design/lms-family-access.md): who counts as a parent, what a court order on file changes, and what happens at the student's 18th birthday.
12. **Vendor contracts**: return, export, holds and certified destruction terms.
