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

**At the merge**
1. Apply 0721, 0730 and 0731. The first shared demo opens within a minute. Every private copy ends at once and is deleted over the next minutes, for good.
2. Run Load demo district. It replaces the original's sample rows for good and keeps its settings.
3. Add the owner's sign-in to `ops.demo_keepers` on the server.
4. Signed iPhone build. An older app keeps working: its Start over takes the visitor back to the list of people.

**Checks:** core/tests/shared_demo_demo, shared_demo_nights_demo, shared_demo_words_demo, sandbox_full_demo (every seed file; nothing the samples say is refused), demo-words.test.mjs (the same rules as outbound.js), load-from-empty in the database checks, app/tests/smoke.mjs, SharedDemoTests.
