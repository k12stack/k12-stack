# 02. Texas records management baseline

The Texas statutes, TSLAC schedules and series data live in the [Texas records management knowledge base](../texas-records-management/README.md). This section says how the engine uses them.

## What the engine takes from it
| From the records knowledge base | Used by the engine as |
|---|---|
| `data/retention-series.json` (461 rows from Schedules SD and GR) | The central series catalog (`retention_series`), versioned by schedule edition |
| LGC §§201.003, 202.001–202.003, 202.006, 202.008, 203.021–203.042, 205.002–205.010; Gov't Code §§441.158, 441.169, Ch. 552 | Rules `R-TX-REC-*` and `R-TX-PIA-*` in `data/texas-baseline-rules.json` |
| Schedule SD introduction (holds, any medium, AV, SD-prevails, grant note) | Rules `R-TX-REC-009`, `-014`, `-015`, `-016` |
| Gaps and counsel review list | The legal review queue's starting items |

## Mandatory vs. discretionary
| Mandatory (the district can't change) | Discretionary (the district decides) |
|---|---|
| Retention minimums from adopted schedules | Which schedules it adopts and when |
| No destruction during litigation or a PIA request | Who approves destruction |
| Restricted paper records: burn, pulp or shred | Longer local retention |
| Unscheduled records: 10-day notice to TSLAC | AV periods |
| RMO designation and a board records program | Which events beyond litigation, PIA and audit trigger holds |
| Disposition records are permanent | Electronic destruction methods (with counsel) |

## District decisions the baseline requires
1. Adoption status, edition, date and board reference for SD, GR and (if applicable) TX and other schedules.
2. The RMO and the records program order.
3. An interpretation for every AV series the district wants managed.
4. The approval matrix for destruction.
5. Hold triggers beyond the mandatory ones.

## Why the Texas baseline is kept separate
Each state will have its own baseline (`baseline_version` such as `TX-2026.11.0`). District configuration references a baseline version but never edits it. When Texas law or a schedule changes, a new baseline version is published and each district migrates on its own approval ([03](03-retention-schedules.md#edition-changes)).
