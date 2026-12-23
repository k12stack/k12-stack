# Work order: give people roles at a campus

Opened 2026-12-22, the second of the nine repairs (see `2026-12-22-end-access.md`). Held in the same pull request.

## What was wrong
Teachers, counselors, the front office and principals get their screens from a role at a campus. Nothing a district can use
gave one; only the demo's seed file did.

- The function that staffs a department answered "No such department." for every campus. Core › People, the staff file and
  the principal's own "Add someone to the team", on the website and in the iPhone app, all go through it.
- The org chart offered no campus, and nothing tied one to its place on Shared records.
- Job titles took the five department roles only.

So a new district could load its staff and students and still have no teacher who could open a class.

## Built (0351)

| Where | What |
|---|---|
| Core › Org chart, and the Org chart file | Add campus: its place, its name, the chief it reports to |
| Core › Job titles, and the Job titles file | A district's own titles at a campus role, such as "Grade 3 Teacher" at Teacher |
| Core › People, and the Staff file | Give a role at a campus or a department, and end one. The file takes the campus's id or its location key, and a person at two campuses gets two rows |
| Campus access (website and iPhone app) | The principal adds someone to the team and ends a role. Only titles they may give are offered |

The rule for who may is the one departments had: the System Architect, the chief over the campus, or its principal, for a
role below their own, never for themselves. No authority rule changes.

## Defaults built in, and the owner's to change
- A campus takes campus titles, and Clerk or Specialist for office staff. Manager, Assistant Director and Director are refused there.
- The first principal given a role becomes the campus's head, which is where approvals and safety work go.
- Ending a role doesn't take someone off their classes. The screen says how many are left, and the schedule changes them.
- Someone who left (0350) can't be given a role until they are hired again.

## Not built
- A hire doesn't give the role. Human Resource hires into a position; the role is a second step, because it opens screens.
- The setup screens (Core › People, Org chart, Job titles, Import) are on the website only, as all of Core's setup is.

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this pull request, website and iPhone |
| The demo | Nothing: its campuses and roles are already there, and the screens now change them |
| The wiki | "Set up a district": the campus steps, after the release |
| The website (k12stack.org) | Nothing |

Test: `core/tests/campus_roles.test.sql` signs a new district up and takes it, through what a browser can call, to a teacher
opening a class.
