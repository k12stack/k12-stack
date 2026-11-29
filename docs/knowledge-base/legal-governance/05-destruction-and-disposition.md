# 05. Destruction authority and approval workflow

## The six mandatory gates
No destruction proceeds unless the engine confirms all of these. If any is missing it blocks and says why.

| Gate | Check | Source |
|---|---|---|
| 1. Classified | Every part of the record has a series | LGC §202.001(a) |
| 2. Rule exists | The series' schedule is adopted, the series is VERIFIED, and its period is computable (or a district rule covers it) | R-TX-REC-004, -005, -014 |
| 3. Expired | Trigger date known and the full period (plus any extension) has run, for every series on the record | LGC §203.042 |
| 4. No hold | No active hold covers the record | LGC §202.002; SD introduction |
| 5. Approvals | Required roles approved; no self-approval; dual approval if set; no AI approver | `disposition.approval_matrix`; SG-03 |
| 6. No other restriction | Pending PIA request; special education parent notice (34 CFR §300.624; SD3250-02); unscheduled-record notice to TSLAC (LGC §202.001(a)(3)) | various |

An AI agent can be the one that *finds* eligible records. It can never be the requester of record, an approver, or the executor (SG-03).

## Configurable authority
Settings: who may identify eligible records, initiate, verify the series, verify expiration, confirm no hold, and approve (`disposition.approval_matrix`); `disposition.require_rmo`, `require_department_head`, `require_superintendent`, `require_legal_categories`, `automation_allowed` (default **never**), `dual_approval`, `certificate_required`.

## Example approval matrix (not a legal requirement)
| Record category | Initiator | Reviewer | Final authorization |
|---|---|---|---|
| Routine administrative records | Department custodian | RMO | Configurable district authority |
| Student records | Authorized custodian | RMO | Configurable district authority |
| Financial records | Finance custodian | RMO | Configurable district authority |
| Legal or investigation records | Department or legal | Legal counsel | Authorized legal/district authority |
| Records under a hold | No routine disposition | Legal counsel | Hold release plus normal disposition authorization |

## How it runs in K12 Stack
1. A scheduled job (or AI) builds an **eligibility list** by series. Nothing is destroyed.
2. A custodian opens a **destruction request** from the list (`schemas/destruction-request.schema.json`). The engine runs the six gates on every record and shows the results.
3. Approvers sign in order. Each approval goes through `authorize()` on the server.
4. On final approval the engine generates a **disposition plan** across every copy ([08](08-electronic-records.md)) and the method for each.
5. Execution is recorded in the disposition log and a certificate if required. Disposition records are PERMANENT (GR1000-40b). The log records what was destroyed, never the content.

Destroy-by series (SD3575-11 criminal history, SD3350-03 law enforcement notifications) generate tasks with a deadline. They still pass gates 4 and 5.
