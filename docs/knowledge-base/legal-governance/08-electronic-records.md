# 08. Electronic records and secure destruction

## The law and the technical reference
| Item | Source | Status |
|---|---|---|
| Restricted records: burn, pulp or shred (paper) | LGC §§202.003(b), 202.006(b) | VERIFIED |
| How that applies to electronic media | Not stated in the text | LEGAL REVIEW REQUIRED |
| Electronic storage; source destruction only under TSLAC rules | LGC §§205.002, 205.008 | VERIFIED; TSLAC rules UNVERIFIED |
| Media sanitization methods (clear, purge, destroy; cryptographic erase) | NIST SP 800-88 Rev. 2 (Sept. 2025) | REGULATORY GUIDANCE: a technical reference, not binding law |

## Methods the district selects (`edisposal.methods_by_class`)
Approved logical deletion · cryptographic erasure · media sanitization · physical media destruction · vendor-certified destruction · other legally authorized methods.

**Never secure destruction on their own:** a normal delete command, recycle-bin removal, or loss of user access.

## Configurable requirements
Sanitization standard (`edisposal.sanitization_standard`, default NIST SP 800-88 Rev. 2) · required approval · vendor certification · destruction log · verification · backup expiry (`edisposal.backup_expiry_days`) · replication deletion · immutable backup exception (`edisposal.immutable_backup_exception`, needs counsel) · legal hold override (always on) · security incident preservation (incidents create a hold) · retention of disposition evidence (PERMANENT, GR1000-40b) · scan-then-destroy (`edisposal.scan_then_destroy`, off until the district attests compliance with TSLAC's rules).

## Data lineage
Deleting a record in one place can leave copies in backups, audit logs, exports, search indexes, AI indexes, integrations and downstream systems. The engine keeps a **lineage** for each record: every system and copy it reached (from events, exports and integration logs). The disposition plan lists every copy, the method for each, and when backups will age out. Disposition is complete only when every copy is handled. The audit log keeps the fact of destruction, not the content.

Systems covered: electronic files, database rows, email, cloud storage, replicated storage, backups, archives, mobile devices, removable storage, physical media, third-party service providers.
