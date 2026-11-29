# 05. Legal holds and preservation

Version 1.0.0 · Last verified 2026-11-29

## What the law requires
| Requirement | Authority | Status |
|---|---|---|
| A record known by the custodian to be **in litigation** may not be destroyed until the litigation is settled. | LGC §202.002(a) | VERIFIED |
| A record **subject to a Public Information Act request** may not be destroyed until the request is resolved. | LGC §202.002(b) | VERIFIED |
| A record may not be destroyed while any **litigation, claim, negotiation, audit, public information request, administrative review, or other action** involving it is initiated or pending, including when its retention period expires during the action. Destruction waits until the action is complete and all issues are resolved. | Schedule SD introduction (13 TAC §7.131) | VERIFIED |
| Federal grant records must be kept until a pending audit questioning an expenditure or student eligibility is settled. | Schedule SD, Retention Note b | VERIFIED |
| When, exactly, the duty to preserve begins (reasonable anticipation of litigation) and the consequences of spoliation in Texas courts. | Case law | UNVERIFIED — LEGAL REVIEW REQUIRED |

## Hold triggers in a school district
These events start a hold. The left column is the law's category; the right is how it shows up.

| Category | District examples | Typical series affected |
|---|---|---|
| Litigation | Lawsuit served; demand letter; notice of claim | Any records about the matter, GR1000-31 |
| Claims | Insurance claim; workers' compensation claim; accident claim | GR1000-46, GR1050-32, SD3300-01, GR1000-20 |
| Audits | Annual financial audit; federal program monitoring; TEA investigation | GR1025-01e, grant series, SD3425-01b |
| Public information requests | Any PIA request | Responsive records; GR1000-34 |
| Investigations | Title IX, employee misconduct, police, CPS reports | Personnel, discipline, video, email |
| Student incidents | Bus incident; injury; restraint; bullying | SD3500-09b, SD3250-03, SD3300-01, SD3350-01 |
| Employee matters | Grievance; EEOC charge; nonrenewal hearing | GR1050-20, GR1050-16c, SD3575-05f |
| Special education disputes | Due process hearing; state complaint; mediation | SD3250-02, SD3250-03, IEP communications |

The categories are law (VERIFIED). Matching examples to categories is K12 Stack's guidance; counsel decides whether a given event triggers a hold (REQUIRES REVIEW).

## Preservation procedure (recommended practice)
1. **Identify the matter.** Legal, the RMO or the public information officer opens a hold with a matter name, description, date range, people and systems involved.
2. **Scope it.** List custodians, departments, record series, systems (email, Teams, Google, K12 Stack modules, devices) and the date range.
3. **Notify.** Send each custodian a written hold notice. Record that they received and acknowledged it.
4. **Suspend disposition.** Every record in scope is excluded from destruction, whatever its retention period. Automated purge, mailbox auto-delete and video overwrite stop for the scope.
5. **Preserve in place or collect.** Prefer platform holds (eDiscovery, Vault) over copying. Collect with a chain of custody when counsel asks.
6. **Review periodically.** Re-send notices, add new custodians, check acknowledgments.
7. **Document everything.** The hold, notices, acknowledgments, scope changes and release are records themselves.

## Release procedure (recommended practice)
1. Counsel or the RMO confirms in writing that the matter and all issues from it are resolved (SD introduction: "completion of the action and the resolution of all issues").
2. Check for overlapping holds on the same records. A record stays held while any hold covers it.
3. Release the hold and notify custodians.
4. Records return to normal retention. Records whose periods expired during the hold become eligible for disposition review, not for automatic destruction. See [06](06-records-disposition.md).

## Product rules for K12 Stack
- A hold blocks destruction at the database, not only in the screen.
- Holds can be scoped by person, student, department, series, system, date range or matter.
- Only roles named in district policy can place or release a hold. Placing and releasing are logged in the audit chain.
- AI can suggest that an event may need a hold. It cannot place or release one.
