# 06. Records disposition

Version 1.0.0 · Last verified 2026-11-29

## Eligibility
A record is eligible for destruction only if **all** of these are true. Items 1–4 are VERIFIED law; item 5 is K12 Stack policy.

1. **Authority to destroy exists.** It is on the district's valid records control schedule and its period has expired, or it was stored on microfilm or electronically under LGC Chapters 204 and 205, or it is on an approved obsolete-records list (LGC §202.001(a)(1)–(2)).
2. **The district has adopted the schedule.** TSLAC periods cannot be used for destruction until adopted ([02](02-retention-schedules.md#adoption-and-compliance)).
3. **The period has actually run.** The trigger event happened (withdrawal, separation, fiscal year end, superseded…) and the full period passed. Periods are minimums (LGC §203.042(b)).
4. **No hold applies.** No litigation, claim, negotiation, audit, PIA request, administrative review or other action involves the record ([05](05-legal-holds.md)).
5. **A person approved it.** An authorized person reviewed the list and approved destruction. AI or a scheduled job may prepare the list. It may never execute destruction on its own ([10](10-ai-records-governance.md)).

## Retention expiration
- The retention period text is authoritative. K12 Stack stores it verbatim and never converts an unverified or compound period into a date ([data/README.md](data/README.md)).
- **AV** periods need a district-set period in the district's records control schedule before the system can propose destruction.
- **PERMANENT** records are never proposed for destruction.
- **Maximum periods** (SD3575-11 criminal history; SD3350-03 law enforcement notifications) produce a "must destroy by" task. Holds still apply.

## Destruction authorization
| Step | Authority | Status |
|---|---|---|
| The RMO administers disposition under the records program the board established. | LGC §§203.023, 203.026 | VERIFIED |
| Who signs a destruction authorization (custodian, RMO, department head, counsel) is set by district policy. | District records program | REQUIRES REVIEW (district-specific) |
| Special education records: notify parents or the eligible student before destruction. | Schedule SD3250-02, Retention Note b; IDEA (cited as federal regulation) | VERIFIED (schedule text); CFR text UNVERIFIED |
| Unscheduled records: notify TSLAC at least 10 days before destroying a record not on any TSLAC schedule. | LGC §202.001(a)(3); Gov't Code §441.169(3) | VERIFIED |

## Secure destruction
| Requirement | Authority | Status |
|---|---|---|
| Restricted records (confidential under Chapter 552 or other law, for example student and personnel records) may be destroyed only by burning, pulping or shredding. Extra identical copies of restricted records too. | LGC §§202.003(b), 202.006(b) | VERIFIED |
| Other records may also be landfilled or recycled, with procedures to make them unrecognizable. | LGC §202.003(a), (c) | VERIFIED |
| Electronic destruction standards (overwrite, cryptographic erasure, media destruction) under Texas law. | 13 TAC Ch. 7 / TSLAC guidance | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Recommended practice: for electronic records, delete from the primary system, purge from backups on the backup's normal cycle, and record both. Use NIST SP 800-88 media sanitization for retired devices. | Tier 4 | Recommended practice |

## Unscheduled records
A record that fits no series on any TSLAC schedule the district adopted needs either a 10-day notice to TSLAC before destruction (§202.001(a)(3)) or classification into a series. Schedule GR's transitory information series (GR1000-50) has a caution in its remarks about overuse. VERIFIED.

## Disposition logs
- **Records documenting disposition** under the records control schedule are **PERMANENT** (GR1000-40b). VERIFIED.
- Recommended log contents: series number and title, description and date range of the records, volume, system or location, retention period applied, trigger date, eligibility check results (holds, PIA requests), approver(s) and date, destruction method, who carried it out, vendor certificate if any.
- In K12 Stack the disposition log is append-only and part of the audit chain. It records **what was destroyed** without keeping the destroyed content.

## Vendor destruction documentation
- Keep the vendor contract (GR1000-25, 4 years after expiration or termination) and each certificate of destruction with the disposition log (GR1000-40b, PERMANENT). VERIFIED (series).
- Recommended: certificates name the date, method, volume and the district's batch identifier; restricted records are shredded, pulped or burned (§202.003(b)).

## Permanent record preservation
- Permanent records are never destroyed. Damaged permanent records require TSLAC's approval (Form SLR 501) before disposal (SD introduction). VERIFIED.
- TSLAC rules govern care and transfer of permanent records (LGC §§203.048–203.050). REQUIRES REVIEW (text not read).
- Electronic permanent records need a format migration plan ([08](08-digitization-preservation.md)).
