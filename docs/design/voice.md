# Voice: asking K12 Stack through Siri

Direction from the owner, 2026-12-13. This is the part that binds the code in `ios/`. Where this file and
`docs/design/app.md` differ on something the native app does, the difference is listed under "Where this differs from
the App" and is the owner's to settle.

## What it is
A native iPhone and iPad app whose first job is voice. With the app closed, a person says "Hey Siri, ask K12 Stack"
and what they need. The app's assistant places the sentence on something a stack has published for that person, asks
only for what is missing, and gives the server's answer. A request is read back before it is sent.

## The rule that decides everything else
**The native app is only an interface**, exactly as the web App is.

- It owns no table of record, no business rule and no recommendation. It decides nothing about who may see or send
  what. Every answer, list and request is a server function, called as the signed-in person under their current
  hat, so the district wall, need-to-know and each stack's authority checks apply to voice as they do to a screen.
- **Any ask can reach anything a stack has published for the person asking. No ask reaches a table.** A new answer
  or walk-through registered by a stack works at once on the web, in the native app and through Siri, with no
  change to the app.
- The functions the app may call are the web App's own: `whoami`, `check_sign_in`, `switch_hat`, `start_demo`,
  `end_demo`, `my_work`, `my_measures`, `my_processes`, `process_step`, `my_answers`, `answer_step`. The one table
  it reads is the demo people list, as the web App does. A test fails if that list grows.
- When the app needs something the server does not have, it is built in Core or in the stack that owns it, with
  that stack's tests, and the app then reads it.

## What is kept on the phone
- The address of the district's server and its publishable key. Never a secret key: the app refuses one.
- The signed-in session, in the Keychain, for this device only. It is what lets a shortcut ask the server while the
  app is closed. Signing out removes it.
- "My room": a campus and a room the person typed, used in place of the room the district has for them (below) when that one
  is wrong or missing. It is a convenience on the phone, it grants nothing, and the request it fills in is still checked by
  the person and by the server.
- Whether amounts may be said aloud.
- Nothing else. No student, staff or money record is stored, cached or logged on the phone. Replies are not cached.

## Sign-in
- The person signs in on the district's own sign-in page, in the system's sign-in sheet, with a one-time code
  exchange (PKCE). The app never sees a password. The sheet does not share a browser session.
- After sign-in the app asks the server who this is, runs the district's own sign-in check, and picks the staff hat
  the same way the web App does. An account with no staff record sees the same sentence the web App shows.
- The demo district's people are offered where the server has them. A visitor session is not a staff account.
- With no valid session, Siri says "Open K12 Stack and sign in first."

## The server's address
In this order: the district's device management, an address the person typed or accepted from a setup link, the
address a build carries. A setup link is shown to the person and used only when they agree. Changing servers ends
the session. No address or key is committed to the repository.

## Voice
- **Any sentence.** "Ask K12 Stack" takes the person's own words. The assistant matches them by words against what
  that person's stacks publish, the same way the web App's bar does. When nothing matches it says what it can do.
- **Named shortcuts** for the common asks, so they work in one breath and do not depend on a follow-up: ask a
  question (approvals, work orders, time to resolve, cleanliness, my KPIs, contractor pay, old invoices, my leave,
  my requests, stock, a budget account), submit a work order, my room is too cold, my room is too hot, request time
  off, start a purchase request, what is waiting on me, directions to my next work order. Apple allows ten; the
  questions share one shortcut with the question as its parameter (0228, `docs/work-orders/2026-12-15-more-shortcuts.md`).
- **A work order asks which kind first.** "Submit a work order" asks whether it is maintenance or technology, then
  walks through that stack's own request.
- **Each person hears their own department.** A question is answered only by the answers the server offers that
  person, so maintenance hears maintenance work orders and technology hears technology tickets.
- **One missing detail at a time.** Siri asks the stack's own question for each fact the server still needs.
- **An unlocked phone, always.** Every shortcut requires authentication. A test fails if one does not.
- **No shortcut opens the app.**

## What Siri says aloud
A spoken answer can be overheard.
- An answer its stack marks private (a budget account, old invoices, requisitions waiting for approval) is spoken as the stack's quiet sentence, which carries no
  amount. The amounts are on the card. The person can turn on "Say amounts aloud".
- To-dos are counted aloud and never read out.
- A measure's number is on the card, and spoken only with "Say amounts aloud" on.
- Other answers (stock) are spoken in full.

## Sending
- An ask that only reads is answered at once.
- An ask that changes something is never sent on the first sentence. The stack's own checks run on the server and
  come back as the check card. Siri reads the card back and shows it, and sends only after a yes. A no, a cancel or
  silence sends nothing.
- **A work order is one short question** (owner, 2026-12-29: "Siri should say would you like me to put in the work order
  your room 204? The app knows where the teacher is and shouldn't make the process harder than it needs to be"; 0770).
  Siri says "Would you like me to put in a work order for your room 204?" and the rest is on the card. The stack writes the
  sentence, so Siri, the app and the website ask it the same way. A request already open for that room is said first.
- **"My room" is the room they are assigned, never where they are.** The stack that takes the request answers it from the
  staff directory (0359) and the published class schedule (0155, 0406), and only for the person asking. It is looked up when
  the sentence points at their room, and is not kept on the phone. Several rooms are offered to pick from, none is picked for
  them, and a room or campus they name wins. A place named without a campus ("a leak in the library ceiling") goes to the
  campus on file for them, which the question names. With none on file, or several, Siri asks.
- A check the stack stops (tone "bad") cannot be sent by voice or by press.
- If the app cannot tell whether a send arrived, it says so and does not try again by itself.
- Inside the app, a request goes on a press of Send it, or on a yes typed or dictated into the ask bar while the
  check card is showing.

## The same rule as the App
The owner settled the one difference on 2026-12-13: "The app should act like Siri and respond on a spoken yes." A
request is read back or shown first, and a yes then sends it: by Siri, in the native app, and by the web App's
microphone. A request a check has stopped is not sent on any yes.

## The cloud builds
The app is built on hosted Macs: an unsigned build and the unit tests on every pull request that touches `ios/`,
and a signed TestFlight build the owner starts by hand. No workflow starts a signed build by itself, and none
holds a secret in the repository.

## Not in this release
Approvals by voice, push notifications from Apple, widgets, maps, the camera, on-device models, Apple's Siri
preview, and languages other than English. See the work order.
