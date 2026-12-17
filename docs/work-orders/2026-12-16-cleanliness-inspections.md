# Work order: cleanliness inspections

Opened 2026-12-16 at the owner's direction: "I want inspections in the maintenance module if they are not there. It
needs to be grounded in cleanliness levels and the supervisors and up can access the inspections. They cover the
different locations that should be checked and the levels of cleanliness to choose. I need to know how clean my
schools are." The database part is `supabase/migrations/0270_cleanliness_inspections.sql`; the screen is
`app/facilities-cleanliness.js`.

One pull request. Nothing merges, reaches a database or reloads the demo without the owner's word.

## What was there, and what was missing

The Work Order Stack already had inspections (0004): pass or fail checklists on registered points such as fire
extinguishers, AEDs and playgrounds. The demo also had a weekly custodial walkthrough on that pattern, and the answer
"How clean are our campuses" (0228) read its pass rate. Three things the owner asked for were not there:

- a cleanliness **level**. Pass or fail cannot say how clean;
- the **areas** of a campus that get checked;
- access for **supervisors and up** only. Any maintenance staff member could record a checklist.

The pass or fail checklists are left as they are. They are the right tool for an extinguisher. This work adds a
second kind of inspection beside them.

## What the owner asked for, and where each one is

| The owner's ask | Where it is answered |
|---|---|
| Inspections in the maintenance module | Maintenance, **Cleanliness** (`#/work_orders/cleanliness`). **New inspection** records one walk of one campus |
| Grounded in cleanliness levels | Five levels, 1 the cleanest, from APPA's custodial appearance levels (see below). The screen explains all five |
| Supervisors and up can access the inspections | The rules `facilities.cleanliness.view` and `facilities.cleanliness.inspect`, both at Manager and above in Maintenance, plus the chief over the department. The superintendent reads. Technicians, clerks and other departments are refused by the database, and the menu does not show them the screen |
| The different locations that should be checked | Every campus, and on each one the district's list of areas (entrance, hallways, classrooms, restrooms, cafeteria and more). An area can be rated more than once on a walk with a place named, such as "Second floor, east" |
| The levels of cleanliness to choose | Each area on the form has the five levels to choose from, with "Not checked" for an area skipped |
| I need to know how clean my schools are | The Cleanliness screen: the district's level, each campus's level worst first, the months before it, each kind of area across the district, and which campuses are due a walk. Each number opens the inspections behind it. The voice answer "How clean are our campuses" now speaks the levels to those who may read them |

## The standard

The levels are the five custodial appearance levels of **APPA** (the association of educational facilities
officers), from its custodial guidelines: 1 Orderly spotlessness, 2 Ordinary tidiness, 3 Casual inattention,
4 Moderate dinginess, 5 Unkempt neglect. It is the scale school and college facilities departments most often use,
and the federal **Planning Guide for Maintaining School Facilities** (NCES 2003-347, chapter 5) applies it to
schools: Level 2 is the uppermost standard for most school cleaning and is generally kept for restrooms, special
education areas, kindergarten areas and food service areas; Level 3 is the norm for most school facilities; Level 4
is not normally acceptable in a school; Level 5 can lead to an unhealthy situation.

The names of the levels are APPA's. The sentence that explains each level on the screen is written in K12 Stack's own
words, not copied from APPA's book. A district renames or rewords them in Set up.

One thing to check: the school guide's own passage was read through a trade article that restates it, and the guide's
table of contents. The guide's page itself did not load in full when this was written.

## Choices the owner can change

Each is a setting (category Facilities) or an authority rule, so none needs a code change.

- **Who.** Manager and above in Maintenance, and the chief over it. A district whose title is "Custodial Supervisor"
  puts that title on the Manager base. To let a campus principal read their own campus, or a lead custodian record a
  walk, the rule would need a campus scope it does not have today.
- **The areas and their targets.** Ten to start: Entrance and lobby 3, Hallways and stairs 3, Classrooms 3, Early
  childhood and special education rooms 2, Restrooms 2, Cafeteria and kitchen 2, Clinic 2, Gym and locker rooms 3,
  Library 3, Offices 3. The targets follow the school guide; the clinic at 2 is this build's own choice.
- **The level that opens follow-up work.** 4. Any area rated 4 or 5 opens one custodial work order for that walk
  (High when an area is at 5), which traces back to the inspection. 0 turns this off.
- **How often.** A campus is due 30 days after its last walk. A campus due shows on the screen and in the to-dos of
  those who may inspect.
- **The colours.** Green when 85% or more of the areas on a campus's latest walk are at target or better, amber from
  65%, red below. A colour for the eye only; nothing is decided by it.
- **Campus health is unchanged.** The 0 to 100 health score does not count cleanliness. It could, as one more factor.
- **The old custodial walkthrough stays.** The demo's pass or fail walkthrough template is left in place. With
  cleanliness inspections recorded, the voice answer uses the levels; without, it falls back to the pass rate.
- **The superintendent's short menu** gains Cleanliness.
- **Two dashboard numbers are offered, not shown.** "Cleanliness level" and "Areas at cleanliness target" can be
  added to a person's Home; nobody's Home changes by itself.

## How the numbers are counted

- A walk's **level** is the plain average of the levels given on it, to two decimals, shown to one. Lower is cleaner.
- A campus's level is its **latest** walk. The months across the table average the walks in that month.
- The district's level averages each campus's latest walk. A campus never walked is left out and counted as due.
- **At target or better** counts the areas whose level is at or below the district's target for that area.
- **By area** uses each campus's latest walk, so one bad month a year ago does not colour today.

## Demo data

`supabase/seed/demo_cleanliness.sql` adds a demo login, **Custodial Supervisor** (a Manager in Maintenance), and 32
sample inspections over about six months at six campuses, each flagged as sample data and labelled so on the screen.
Lakeview Middle is the one that needs attention (a restroom at level 4, with its follow-up work order); Oak Park
Middle is due a walk; Riverbend Elementary has improved since July. The seed runs once and is safe to load again.

## What the iPhone app would need

Nothing in this pull request changes the app. For walks on a phone, the app (its own channel's work) would need:

- a native walk screen over `record_cleanliness_inspection`, a level picker per area, the same form as the web;
- its offline queue to hold a walk recorded with no signal. The function already takes a client key
  (`p_client_ref`), so a walk sent twice is recorded once;
- the to-do "due a cleanliness inspection" already arrives through `my_work()`, which the app reads.

The Siri answer "How clean are our campuses" needs no app change: it is the same answer key, now speaking levels.

## Outside calls

None. Nothing here sends data to an AI service or any outside API, so the PII filter has nothing to filter.

## Not checked

- The screen has not been opened in a browser on this branch; the repository's screen check runs on the pull
  request. `app/tests/facilities-cleanliness.test.mjs` draws the whole screen from a recorded answer.
- The school guide's own page, as said above.
