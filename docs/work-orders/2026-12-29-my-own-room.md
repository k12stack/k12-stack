# "It's cold in my room" knows the room

The owner, Dec 29, 2026: "Siri should say would you like me to put in the work order your room 204? The app knows where the teacher is and shouldn't make the process harder than it needs to be."

Before, Siri asked "Which campus or building?" and "Which room or area?" unless the person had typed a room in the phone's settings, then read every line of the request back. Now it is one question, and one yes sends it. Nothing is sent without that yes.

> "It's cold in my room."
> "I'm sorry it's cold in there. Would you like me to put in a work order for your room 204?"

## Where the room comes from

The district already had it in two places, and nothing new is stored.

1. **The staff directory** (`staff_contacts.room`, 0359), which Human Resources and Technology keep by hand or load from a sheet. The campus is the one the person is assigned to, by role or position.
2. **The published class schedule** (`schedule_sections`, 0155 and 0406): the rooms of the teacher's own sections, this year and this term.

This is the room they are assigned. Nobody's location is read.

| What is on file | What happens |
|---|---|
| One room | It is filled in and named in the question |
| A directory room, and classes in other rooms too | The directory's room, if they also teach in it |
| The directory and the schedule disagree, or several rooms and nothing in the directory | "Which room or area?" with those rooms to pick from |
| Two campuses, and nothing says which the room is at | It isn't offered; they are asked |
| An office with no campus | The room is filled in and the building is asked |
| Nothing | Their campus is filled in, and only the room is asked |
| They name a place and no campus ("a leak in the library ceiling") | Their campus is filled in and named: "Would you like me to put in a work order for the library at Riverbend Elementary?" |
| No campus on file, or they are assigned to several | The campus is asked |
| They name a room, or another campus | What they named wins. Their own room is never put at another campus |
| They typed "My room" in the phone's settings | That room and campus, before the directory's |

A campus comes only from what they said or what is on file. "The middle of the library" and "too high" no longer name Lakeview Middle and Founders High; "the middle school" does, and is asked when there are two. A campus named later, in the answer to another question or with Change something, replaces the one on file.

## What changed

- **Server (0770):** `facilities.request` and `technology.request` answer `choices` for the room with the person's own rooms, mark each campus they are assigned to in the campus list, and return `ask`, the one question. A request open in another room of the building is now named on the card without asking for a second look; one open for the same room, or for no room, is still said first. "Freezing", "chilly" and "stuffy" are understood as well as "cold" and "hot".
- **Phone and website:** the same words point at "my room" in both, including "in here" and a plain "I'm cold". "Fix something in my room" has the room too. Both know more places by name (kitchen, auditorium, parking lot, teachers' lounge and others). "My room is cold" no longer reads "room is" as the name of a room.
- **Phones that haven't updated** ignore the new parts and keep asking.
- **Demo:** Demo Teacher's room is Room 204, in the directory and on the sample ticket.

**What it adds on the server:** no table, no row and no timed job. One index on `schedule_sections`, 16 kB while it is small and 392 kB with 30,000 sections in it. One short read when a sentence or the form points at the person's own room, and nothing otherwise.

Not done: the website has no "My room" setting of its own. Adding one means keeping it on the server, so both read it: one small table (a row only for each person who sets it, under 1 MB for 5,000 people), a function to save it and one to read it, a field on the website's settings, and the phone saving there in place of on itself. A person whose room is wrong there changes it on the request, or asks Human Resources or Technology to correct the directory.

Checks: `stacks/tests/my_own_room.test.sql`, `stacks/employee/tests/directory_demo.test.sql`, `app/tests/everyday.test.mjs`, `app/tests/everyday-journeys.mjs`, `AssistantTests.swift`.
