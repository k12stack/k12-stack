# 01. Legal framework and authority hierarchy

## Hierarchy of authority
The engine ranks every rule by where its authority comes from. A lower level can never silently override a higher one (safeguard SG-08).

| Level | Authority | Examples | `authority_type` |
|---|---|---|---|
| 1 | Federal law and regulation | FERPA (34 CFR Part 99), IDEA (34 CFR Part 300) | `federal_law`, `federal_regulation` |
| 2 | State law and regulation | Local Government Code Ch. 201–205, Gov't Code Ch. 441 and 552, Educ. Code Ch. 26, Family Code Ch. 153, 13 TAC Ch. 7 (adopted schedules) | `state_law`, `state_regulation` |
| 3 | Court orders and other legally binding directives | Custody and conservatorship orders, protective orders, subpoenas | `court_order` |
| 4 | Regulatory requirements and guidance | TSLAC notices, TEA guidance, AG rulings | `regulatory_requirement`, `regulatory_guidance` |
| 5 | Board-adopted policy | Records program order, RMO designation | `board_policy` |
| 6 | Administrative regulations and procedures | Superintendent's procedures | `administrative_regulation` |
| 7 | Department operating procedures | A department's AV period within district limits | `department_procedure` |
| 8 | Individual user preferences | Notification choices | `user_preference` |
| — | Technical standards | NIST SP 800-88 | `technical_standard` (informs methods; never outranks law or policy) |

### What the hierarchy does not do
It doesn't resolve every conflict automatically. Three outcomes are possible, and each rule's `enforcement_behavior` says which applies:
- **Block.** The lower rule is prohibited. Example: a district setting that shortens a TSLAC minimum (LGC §203.042(b)).
- **Allow within limits.** The lower rule is allowed in a defined direction. Example: a district may lengthen retention.
- **Escalate.** The two rules may genuinely conflict and a person must decide. Example: CF-001 below. The engine keeps the current state, marks it LEGAL REVIEW REQUIRED and opens a legal review task.

### The conflict-resolution mechanism
For each conflict the engine records: the rules involved and their authority levels, the operational consequence, the action (block or escalate), and who must resolve it. Known conflicts in the baseline (`data/texas-baseline-rules.json`, `known_conflicts`):

| ID | Conflict | Action |
|---|---|---|
| CF-001 | FERPA gives either parent full rights unless a document **specifically revokes** them (34 CFR §99.4). Texas Educ. Code §26.002 excludes from "parent" a person **not entitled to possession of or access to the child under a court order**. | Escalate. Keep current records access; legal review. |
| CF-002 | Districts may lengthen retention (LGC §203.042), but some series must be destroyed by a deadline (SD3575-11, SD3350-03). | Block the extension. |
| CF-003 | A destroy-by series falls under an active hold. | Escalate. The hold wins until counsel decides. |

## Sources verified for this engine (2026-11-29)
In addition to the records statutes verified in the companion knowledge base:

| Source | What it says (short) | Status |
|---|---|---|
| 34 CFR §99.3 | "Parent" includes a natural parent, a guardian, or an individual acting as a parent in the absence of a parent or guardian. An "eligible student" has reached 18 or attends postsecondary education. "Disclosure" covers access or release by any means. | VERIFIED |
| 34 CFR §99.4 | Either parent gets full FERPA rights unless the school has evidence of a court order, state statute or legally binding document that **specifically revokes** them. | VERIFIED |
| 34 CFR §99.32 | Record of requests and disclosures. Only part of the section was captured. | LEGAL REVIEW REQUIRED |
| 34 CFR §300.624 | Inform parents when special education information is no longer needed; destroy it at their request; a permanent record of name, address, phone, grades, attendance, classes, grade level and year completed may be kept. | VERIFIED |
| Tex. Educ. Code §26.002 | "Parent" includes a person standing in parental relation, but not a person whose parent-child relationship was terminated or who is not entitled to possession of or access to the child under a court order. Rights pass to a student who is 18 (with exceptions). | VERIFIED |
| Tex. Educ. Code §26.004 | A parent may access all written district records about the child, including attendance, test scores, grades, discipline, counseling, psychological, admission, health, evaluations, behavior and intervention records, and (2025 amendments) school library records. | VERIFIED |
| Tex. Educ. Code §26.008(a) | Full information on the child's school activities, and notice within one school business day after an employee first suspects a criminal offense against the child (subject to §38.004). | VERIFIED |
| Tex. Fam. Code §153.073 | Unless limited by court order, a parent conservator has at all times the rights to information on education, access to educational records, to consult school officials, to attend school activities, and to be an emergency contact, among others. The court must specify retained rights. | VERIFIED |
| Tex. Fam. Code §153.074 | Rights and duties during periods of possession. | VERIFIED (opening) |
| Tex. Fam. Code §153.132 | Unless limited by court order, a sole managing conservator has the exclusive right to make decisions about the child's education and to designate the school and enroll the child. | VERIFIED (items 1–10) |
| Tex. Fam. Code §153.012 | A court may order residence information deleted from records before release to another conservator. | VERIFIED |
| NIST SP 800-88 Rev. 2 | Guidelines for Media Sanitization, September 2025, superseding Rev. 1 (2014). Technical guidance, not law. | REGULATORY GUIDANCE (publication page only) |

Everything not yet read is in [sources/source-library.json](sources/source-library.json) under `not_yet_read`. Rules that depend on it are UNVERIFIED or LEGAL REVIEW REQUIRED.

## Legal domains
Rules are grouped into: records retention, AV retention, destruction, legal holds, secure destruction, electronic records, governance, privacy, public information, personal devices, parental rights, AI governance. Sections 02–11 cover each.
