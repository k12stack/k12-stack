# Work order: the public front door

Opened 2026-12-22, the third of the nine repairs (see `2026-12-22-end-access.md`). Held in the same pull request.

Migration 0330 let a signed-out visitor find a district again, which had been broken for every public page at once. This
repair walks each door in a real district as someone who belongs to none, and fixes what was still wrong.

| Found | Now |
|---|---|
| A district's bond page showed the demo district's numbers | The page names its district, and shows that district or nothing |
| A district could not publish its bond page: its setting was one switch, and a second one no screen turns on was the one the page read | One switch, in Settings |
| Every public page made an anonymous sign-in first. Those are limited by internet address, so a busy campus could be told its own district was "not found" | A district's pages open with no sign-in |
| A district that signed up copied the demo's answers with its settings: Board and bond pages on, a made-up address allowed to send its alerts, and choices on Social Security, state broadcasting and attendance | It starts with those unanswered. A test loads the whole demo, signs a district up beside it and compares every setting |

Checked and working: the directory, jobs and applying, Board, spending, bond, signed paper check, family, student and trustee
sign-in, and registering to rent. Test: `core/tests/front_door.test.sql` and `core/tests/new_district_demo.test.sql`.

## Not built
- One sign-in used in two districts (a teacher in one district with a child in another) opens the first district's records in
  the family portal. In `docs/backlog.md`.
- A family new to the district still can't register online. That is a larger piece in the gap list.

## The four places that move together

| Place | What it needs |
|---|---|
| The app | The public pages are web pages, like the job board. The iPhone app needs nothing |
| The demo | Nothing: its own pages are unchanged |
| The wiki | "Set up a district": turn on the pages you publish, after the release |
| The website (k12stack.org) | Nothing |

The bond page change closes the page for any district that signed up before 0352 until it turns the setting on. It was closed
for them already.
