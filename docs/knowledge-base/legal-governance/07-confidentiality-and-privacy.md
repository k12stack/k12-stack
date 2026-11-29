# 07. Confidentiality and privacy

## Classes (`privacy.confidentiality_classes`)
Default order, lowest to highest: public, internal, confidential, FERPA, special education, legal privileged, court order. A record's class controls search visibility, exports, AI processing, integrations, disclosure workflows and destruction method.

| Rule | Source | Status |
|---|---|---|
| Education records are released under the PIA only as FERPA allows; student records are confidential | Gov't Code §§552.026, 552.114 | VERIFIED |
| Restricted records are destroyed only by burning, pulping or shredding (paper) | LGC §202.003(b) | VERIFIED |
| A court may order a conservator's residence removed before release to another conservator | Fam. Code §153.012 | VERIFIED |
| Disclosures of education records are recorded | 34 CFR §99.32; Schedule SD3225-02 | LEGAL REVIEW REQUIRED (section partly read) |
| Directory information opt-outs | 34 CFR §99.37 | UNVERIFIED |
| Texas student data privacy for vendors | Educ. Code Ch. 32, Subch. D | UNVERIFIED |
| Breach notification | LGC §205.010 (via Bus. & Com. Code §521.053) | VERIFIED (§521.053 not read) |

## Behavior
- Changing a record's class is a reviewed action, never automatic and never by AI.
- Raising a class takes effect at once. Lowering a class needs approval and an impact preview (search, exports, AI indexes and integrations already holding the data).
- User preferences can't lower what a user may see or share (SG-08).
- Every view of an education record by someone other than the student's parents and school officials is written to the disclosure log.
