# One shared demo that starts over every night (0730, 0731)

**Held.** Goes in with the next merge, on the owner's own typed yes. Built on 0721.

**Asked for** (owner, Dec 24): "I don't even know if I want each district to be able to start their own sandbox. All changes should just stay and the database should just reset nightly. Consider that to lighten the workload." Then "Build it".

**Before:** each visitor got a private copy of the demo district, about 29,500 rows. The server kept making them and deleting them all day, and deleting one took about as long as it is allowed.

**After:** one demo for everybody. Changes stay for the day and it starts over at 3 AM Central. docs/organizations.md, "The shared demo", says how it works.

**What a visitor notices**
- The demo opens without waiting for a copy. They see what others changed today.
- The top bar says "Shared demo, starts over at 3 AM Central". Start over is gone; Change user stays.
- A real name, phone number, email or address is refused with a sentence that says what to use instead.
- A person whom another visitor switched off is "away from the demo today".
- Their own practice district is still theirs, and is deleted the same night, not after 7 days.

**What changed for the owner:** a "Start the demo over" button on the website's list of people and in the phone's Settings, for a sign-in listed on the server.

**Also fixed**
- Sample dates that ran three weeks ahead: samples are loaded from empty, all on one day, and move by the calendar in Central time.
- In a private copy a visitor could make K12 Stack send a real phone notification, or a text to a number they typed. The shared demo queues none.
- Two sample files that found an order and an invoice by a number now find them by name.

**Measured** on a full copy of the schema and samples, on a server limited to 512 MB of memory
- Starting over: 2 seconds with a free processor, 5 with a quarter of one, 31 with a twentieth. 29,475 rows.
- Deleting an old copy: 0.3 seconds, 1 second, and in five-second pieces at a twentieth. The old one-statement way: 5 seconds with a free processor, about 115 on the live server.
- Disk, one night: up to 20 MB read, 10 MB of tables and about 30 MB of log written, the old one's deletion included. Supabase's free plan allows 5 MB a second all day after its bursts, so a night is seconds of it. Copying only what visitors changed would need a record of every change in 700 tables, and would save less than that record costs.
- Memory of its own: 60 to 78 MB, where making a private copy took 150 of the server's 500 each time. A visitor's connection takes about 30.
- Size: each copy adds about 8 MB. With 20 old copies deleted and the tables tidied, a test database went from 312 to 227 MB; the rest is free room inside it that new rows use first.
- Stopped by force partway through a start: the demo that was open came back, and the next start worked.
- Loading the samples from empty: about 15 seconds with a free processor.

**At the merge**, in this order. Nothing else heavy runs beside any of these.
1. See that no old delete is running, that screens are quick and that the server has not restarted in the last 15 minutes.
2. Apply migrations: 0721, 0730 and 0731 together, database first. 0721 empties the log of timed jobs down to its last three days. The same workflow then moves the website's code to this commit.
3. The first shared demo opens by itself within a minute or two. Private copies stay as they are until it has, and end in the same step. If it can't open, nothing ends and nothing is deleted.
4. Open the shared demo and look. Then the old copies are deleted for good, one at a time: five seconds of a minute at most, never while a request has run four seconds, while the processor is short or in the first 15 minutes after a restart. About half an hour.
5. When they are gone and screens are quick, run Load demo district. It replaces the original's sample rows for good, keeps its settings, and ends practice districts.
6. Add the owner's sign-in to `ops.demo_keepers` on the server.
7. The website (k12stack/web 65 with 64) and the wiki, the same day. Then the signed iPhone build. An older app keeps working: its Start over takes the visitor back to the list of people.

**If something goes wrong after the old copies are gone**
- No copy is needed to go back. Every demo, old way or new, is made from the original demo district, which stays.
- A night that fails leaves the day before's demo open. Stop the job `demo-tend` and it stays open, not starting over.
- If a load of samples fails, nothing has changed.
- All the way back to private copies: one database file that undoes 0730 and 0731, with the website's code from before. It was tested by opening the shared demo, going back and running the old demo's own tests.

**Checks:** core/tests/shared_demo_demo, shared_demo_nights_demo, shared_demo_words_demo, sandbox_full_demo (every seed file; nothing the samples say is refused), demo-words.test.mjs (the same rules as outbound.js), load-from-empty in the database checks, app/tests/smoke.mjs, SharedDemoTests.
