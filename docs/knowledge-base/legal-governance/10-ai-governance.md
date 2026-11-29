# 10. AI governance and AI-generated records

## District configuration
Approved vendors · approved models · approved accounts · approved use cases · prohibited data categories · student, special education, employee and confidential legal information restrictions · vendor data retention · training and reuse permissions · data residency · audit logging · prompt retention · output retention · human review · AI content classification · AI access to district systems · external connector permissions (Microsoft 365, Google, Canva, Claude and others). All are in `settings-registry.json` under `ai.*`.

Defaults favor safety: no vendor is approved until the district lists it; special education, court orders, student health, privileged legal material and Social Security numbers are prohibited; student information goes only to a district-hosted model; vendors may not train on district data.

## Is AI content a record?
No statute read addresses AI by name. The engine applies the general definitions (LGC §201.003; Gov't Code §552.002), so the answer depends on the content. Rule `R-TX-AI-001` is **LEGAL REVIEW REQUIRED** because this is an interpretation.

Neither "every prompt is a public record" nor "no prompt is" is supportable (SG-06). Classification uses these factors (`ai.record_classification_policy`):
purpose · content · official business function · whether it documents a decision · whether it was adopted or distributed · whether it supports an official transaction · whether it contains protected information.

Unclassified AI content is kept until a person classifies it.

## What AI may and may not do
| AI may assist with | AI may never on its own |
|---|---|
| Record classification suggestions | Authorize destruction |
| Retention recommendations | Release a legal hold |
| Finding possible duplicates | Override a retention rule |
| Finding potentially expired records | Change a confidentiality class without authorized review |
| Identifying possible holds | Alter parental access rights |
| Summarizing applicable policies | Decide that protected information may be disclosed |
| Explaining legal requirements | |

## Every AI recommendation must include
Rule IDs, source citations, a confidence indicator, and a clear label of **verified rule** or **interpretation**. The reference model rejects recommendations missing any of these (`validate_ai_recommendation`).

## Open items
COPPA (16 CFR Part 312) and Texas student data privacy (Educ. Code Ch. 32) are UNVERIFIED. Student-facing AI stays off for under-13 users and student data stays off for outside vendors until they are reviewed.
