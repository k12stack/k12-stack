# 08. Digitization and preservation

Version 1.0.0 · Last verified 2026-11-29

## What the law allows
| Requirement | Authority | Status |
|---|---|---|
| Any record data may be stored electronically in addition to or instead of paper, subject to Chapter 205 and TSLAC rules. | LGC §205.002 | VERIFIED |
| After electronic storage under TSLAC's rules, the source document may be destroyed or returned. The medium, hardware and software to read the data must be kept or available until the retention period of every source document expires. | LGC §205.008 | VERIFIED |
| Original paper may be disposed of before its retention period ends if it has been microfilmed or stored electronically under Chapters 204 or 205 and TSLAC rules. Actual disposal follows the district's records program. | Schedule SD introduction; LGC §202.001(a)(1) | VERIFIED |
| TSLAC's technical standards for electronic storage (formats, metadata, indexing, security, testing, migration) and for microfilm. | 13 TAC Ch. 7 | UNVERIFIED — LEGAL REVIEW REQUIRED |

**Before destroying scanned paper**, confirm the scanning program meets TSLAC's electronic records rules. Until those rules are verified in this knowledge base, K12 Stack will not offer "scan and destroy" as an automatic step.

## Scanning standards (recommended practice, Tier 4)
- Scan at a resolution that makes the smallest text legible (300 dpi is a common floor for text; higher for photographs and small print).
- Capture both sides and blank pages when they carry meaning.
- Quality-check a sample of every batch against the paper before destroying originals.
- Keep a batch log: who scanned, when, device, settings, page counts, QC results.

## Electronic storage
- One official copy per record, in a district-controlled system ([04](04-electronic-records.md#cloud-applications)).
- Storage must keep records readable for the full retention period (SD introduction). VERIFIED.
- K12 Stack files documents once by SHA-256 hash (CLAUDE.md principle 4). That hash is the integrity check for the record.

## Metadata
Minimum metadata K12 Stack should store on any record that will be retained or destroyed (recommended practice):
- series number and schedule edition;
- trigger type and trigger date (only when known);
- custodian department;
- creation date, creator, system of origin;
- confidentiality flags (FERPA, personnel, security);
- hold status and hold identifiers;
- hash and file format.

## OCR
OCR text is a finding aid (GR5800-02: until the related records are destroyed). VERIFIED (series). Recommended: keep OCR text with the image; never treat OCR text as the official record without a human check.

## Accessibility
Public-facing records and the K12 Stack screens that display them should meet WCAG 2.1 AA. The federal ADA Title II web rule and its deadlines were researched for the LMS work but were not re-verified for this knowledge base. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Authenticity and integrity
- Recommended: hash every stored file; keep the hash in the append-only audit chain; verify hashes on read and during migration.
- Changes create new versions. Prior versions keep their own retention.

## Backup and recovery
- Backups are copies for recovery, not the official record. Recommended: document the backup cycle so destroyed records age out of backups on a known schedule, and record that in the disposition log.
- Disaster preparedness and continuity plans: GR5750-07 (US). VERIFIED.

## Format migration
- Databases and processing files must stay usable until moved to a new system or their retention is met (GR5800-04, GR5800-05). Hardware, software and technical documentation are kept for the life of the records they support (GR5800-03, -06, -08). VERIFIED as series; period text abridged in capture, REQUIRES REVIEW.
- Recommended: open, documented formats (PDF/A for documents, CSV/JSON with a data dictionary for tables), a migration test before retirement, and a record of the migration in the audit chain.

## Permanent records
Permanent electronic records need a standing preservation plan: format review on a set cycle, at least two copies in separate locations, and periodic integrity checks. TSLAC's rules for permanent records (LGC §§203.048–203.050) are REQUIRES REVIEW.
