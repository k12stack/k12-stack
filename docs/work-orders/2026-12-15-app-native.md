# Work order: the iPhone app does the work itself

Opened 2026-12-15 at the owner's direction, after the first TestFlight build was on his phone. His words:

> The demo app shows all of the possible users and stacks. I just want to see the demo users. Their access should be
> defined by their role. When I am logged in and it tells me what's waiting on me it just takes me to the web. I want
> the app to be fully functional. It shouldn't have to go to the web to do the work. Also the talk portion seems
> limited. It should use Apple Intelligence to navigate the app and help understand user needs. I want to build in
> what the iPhone can do into the system. If I have a work order at a campus it should help me get there. Offer
> troubleshooting thoughts and walk the tech through closing the work order. Same concept with every action needed
> by an employee.

**Opening this pauses the voice work order** (`docs/work-orders/2026-12-13-voice.md`). Its phase 2 (the first run on
a real iPhone) is done; its phase 3 continues here.

How it is met inside K12 Stack's rules: the phone calls the stacks' own server functions as the person signed in,
so what each person sees and may do is set by their role, exactly as on the web. No new role or permission rule is
added, and the phone still reads no table.

One pull request per phase. Nothing merges, reaches a database or goes to TestFlight without the owner's word.

| # | Phase | What ships | State |
|---|---|---|---|
| 1 | Demo people and work orders | `demo_people()` (one row per person, with their job title and stack); `my_work_orders()`, `work_order_card()` and a "my work orders" to-do provider (0227); native screens for the list, one work order with directions, troubleshooting ideas, parts, a note and closing; leave requests approved or denied on the phone; the to-do list opens native screens; Apple Intelligence picks a place in the app when words do not | Built on branch `apple/native-1`. See below |
| 2 | Every other to-do kind | Native cards for the remaining to-do providers, one stack at a time, using each stack's own functions | Not started |
| 3 | What the phone adds | Photos on a work order, scanning an asset tag, a reminder when a work order is near its deadline | Not started |

## What phase 1 changes

- **The demo list.** The sign-in screen lists each demo person once, by their job title and what they do, grouped by
  the stack of their main login. It comes from `demo_people()`, a function that reads the demo list as the visitor
  (not a SECURITY DEFINER function, so nothing crosses the org wall), and the phone no longer reads the
  `demo_personas` table. Each login keeps its person's job title beside it (`person_title`, filled when the demo
  seeds write it). What a person can do once chosen is set by their role on the server.
- **Work orders.** The home screen shows the next work order with a Directions button. A technician can start it,
  ask for ideas to check, take parts from the warehouse, write or dictate a note and close it. A Facilities manager
  also sees new work orders nobody has and can assign them. Every step calls `update_work_order()` or `issue_part()`,
  which check again who may do it.
- **Directions.** Apple Maps opens with driving directions to the campus, from the campus's own map point.
- **Troubleshooting ideas.** Written by Apple Intelligence on the phone, from the work order's own words, never with
  people's names. Safety and lockout come first. They are shown as ideas, and the technician decides.
- **To-dos.** Work orders and leave requests open native screens. Other kinds still show the stack's check card on the
  phone and finish in K12 Stack on the web until phase 2.
- **Apple Intelligence.** Words are tried first. When they place nothing, the on-device model picks one place in the
  app from a fixed list. Before it is used at all, the phone asks the district with `ai_check()`; the demo district
  approves "Apple Intelligence on this device" for suggestions and drafts (`supabase/seed/demo_learning.sql`).
  Nothing that was said is sent to the check.
- **Siri.** "Take me to my next work order in K12 Stack" opens Maps, and asks about work orders are answered aloud.

## Order of shipping

1. Merge the pull request.
2. Apply 0227 to the live database. The new build lists no demo people until it is applied.
3. Reload the demo data, so the Apple Intelligence approval reaches the demo district.
4. Start the signed Codemagic build, then update the app in TestFlight.

## What was and was not tested

- The SQL is tested on a local copy of the database (`core/tests/app_native.test.sql`), with the demo loaded.
- The Swift compiles and its Core tests run on the hosted Mac in CI. Nothing in phase 1 has been run on a simulator or
  a phone yet; Apple Intelligence needs a phone that has it.
