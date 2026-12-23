# Work order: end access when someone leaves

Opened 2026-12-22 at the owner's direction, from a review of what a district needs before it can rely on K12 Stack: "can we
work on the gap list?" This is the first of nine repairs. It is held in one pull request with the others and nothing
merges, reaches a database or reloads the demo without the owner's word.

## What was wrong
Each was reproduced on a copy of the demo district before the work started.

| Fault | What it meant |
|---|---|
| A separation changed Human Resource's status and nothing else | A person who left could still sign in, approve and change records |
| Delegations from someone who left still counted | Someone else could go on approving in their name |
| Notices and emails still went to them | District mail about students and staff to someone who had left |
| Two staff records on one sign-in were turned off one at a time | The second one stayed open |
| One status meant both "gave notice" and "gone" | A person working out their notice couldn't clock in, and their position opened early |
| Saving a person or loading the staff file turned them back on | An ended account could come back by accident |

## Phases

| Phase | What | State |
|---|---|---|
| 1 | Access ends by itself, End access now, pause, notice and the last day, rehire | Built (0350) |
| 2 | Hand-over of open work: approvals, tasks and papers waiting for the person; a Technology ticket for their Microsoft or Google account and equipment; a checklist | Not started |
| 3 | A former employee's way to their own pay stubs and forms | Not started. Until then Human Resources gives them out |

## Defaults built in, and the owner's to change

| Question | Built | Where to change it |
|---|---|---|
| When does access end? | Midnight at the end of the last day, in the district's time zone | Setting `access_ends_hour`, noon to midnight |
| Who may record notice, end or pause access? | Whoever may record a separation today: a Manager or above in Human Resources, and the chief over it. Never for themselves | The authority rule `people.employee.terminate` |
| Is a pause its own step? | Yes, and it is never called a dismissal | |
| What does a former employee see? | Nothing. They are told when their access ended and whom to ask | Phase 3 |
| A System Architect who leaves | A district keeps at least two, so a planned last day waits until another is named. A dismissal or a pause ends their System Architect access at once | Decided by the owner on Dec 22; built in 0354 (`2026-12-22-two-architects.md`) |

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this pull request: Positions, My HR and sign-in, on the website and the iPhone app |
| The demo | In this pull request: `demo_leaving.sql`. Two people on notice, three who left. One demo reload after the merge |
| The wiki | A page, "When someone leaves", after the release |
| The website (k12stack.org) | A line on the Human Resource page after the release: access ends by itself after the last day |

Database: migration 0350. Numbers 0341 to 0349 are left free for the other open work.

## For counsel
UNVERIFIED, LEGAL REVIEW REQUIRED: that pausing a contract employee's access during an investigation is not itself a suspension
or a dismissal under TEC chapter 21; and that a planned resignation during an investigation starts the report in TEC
22A.051(d)(1) on the day notice is given, which is how it is built.

## Not tested
On a real phone. The hourly job on the live project.
