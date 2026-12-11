# The App: one screen for a person's work

Approved direction from the owner, 2026-12-10. This is the part of it that binds the code. The clickable prototype the
owner reviewed is the design canvas "K12 Stack app interface"; where this file and the prototype differ, this file wins.

## What it is
The App is the phone-first way into K12 Stack for a person doing their job. After sign-in it shows that person's
to-dos for their role, a dashboard of the measures they chose, their own employee file, and an assistant bar at the
bottom. The demo (`app/`, the stack launcher and every stack's screens) stays the centre: it holds every record, rule,
recommendation and connection. The website, the demo and the App follow the same manifest, tokens and words.

## The rule that decides everything else
**The App is only an interface.** It owns no table of record, no business rule and no recommendation.

- Every row it shows comes from a server function a stack or Core already answers. Every action it offers is a server
  function a stack already checks.
- When the App needs something the demo does not have, that thing is built in Core or in the stack that owns it,
  with that stack's tests, and the App then reads it. Nothing is built in the App first.
- A to-do opens the stack's own screen for that ask (`#/<stack>/<screen>`), or a compact form that calls the same
  server function. It never re-implements the decision.
- The only data the App may keep is a person's own display choices (which measures they show, their theme), and those
  live in Core behind the organization wall, not in the browser alone.

## Layout (phone 390, tablet 768, desktop 1280)
- **Header, one row:** the wordmark and a two-part switch, "My role" and "My employee file", side by side at every
  width. They never stack.
- **Everything above the first to-do takes no more than 20% of the screen.** More work on screen than headings.
- **My role** has two tabs, To-dos and Dashboard. The To-dos tab carries a red count of open to-dos and hides it at
  zero. A person with more than one hat picks it on the line under the header ("Working as"); that calls `switch_hat`.
- **My employee file** is the person's own records from the Employee and Human Resource stacks: pay stubs, leave,
  absences, training, credentials. It is the same answer `my_day()` gives the Employee Stack.
- **Assistant bar** pinned to the bottom on both sides: one text field, a microphone, and Ask. No suggestion buttons.
- **Theme:** an icon button for dark mode beside the tabs, and sign out next to it.

## To-dos
- A to-do cannot be ticked off. It leaves the list only when the ask itself is done in its stack: approved, assigned,
  submitted, confirmed. The App has no way to close one.
- Each decision shows its recommendation and what it rests on, using the stack's own answer (the `rec` and `decide`
  shapes in `app/ui.js`). Where the basis is not verified it reads "Pause and confirm".
- A to-do with several parts (three absence requests) stays until the last part is decided.
- Things a person sent (a work order, an absence request) are listed with their current status under the to-dos.

## Dashboard
- Measures are published by stacks, never computed in the App. A person chooses which ones show; a district sets the
  starting set for a role. A measure a person may not see is not offered to them.
- Every number opens the records behind it (CLAUDE.md, Conventions).

## Assistant
- It runs on the server with the signed-in person's own permissions and only drafts (docs/security.md). Anything that
  changes a record waits for the person to confirm, on the stack's server function.
- It works through named actions that stacks register. For each action the stack lists the facts it needs. When a
  person describes a need in plain words ("it's cold in here"), the assistant acknowledges it politely, works out the
  kind of request itself, asks only for what is missing, one question at a time, reads the draft back and waits for a
  yes. Facts the district already holds about the person (their campus and room) are confirmed, not asked.
- The base model is Gemma on a server the district controls (the `ollama` provider `wo-intake` already uses). A
  district may switch to another local model or a paid API, and a person may use their own key where the district
  allows it (`ai_personal_keys`). Every provider gets the same action list.
- A person's name and anything else that identifies them is withheld from what is sent to a model (the rule 0203
  applies to Elevate), and every request passes `ai_check`.
- Scope follows the switch: on My role it reads role work; in the employee file it reads that person's own pay and
  leave. Employee-file data is never used to answer a role-side question.
- Voice: the microphone turns speech into the same text a person would type; a spoken question gets a spoken reply.

## Notifications
- The count on the To-dos tab, the bell and the phone's icon badge all show the same number from the same function.
- The phone is notified through Core notifications as one more channel beside in the app, email and text.
- Lock-screen text names the stack and the ask. It never carries pay, leave or anything from an employee file.

## Look and motion
- Tokens, type and components are the design system's, as in the demo. The red count uses the `danger` token; that is
  the one place the App departs from "one brand colour", at the owner's request.
- The sign-in screen carries the "Orbit" visual the owner chose (a core with four tilted rings), on true black in
  both themes. It is one more exception to the no-animation rule, beside `/ops`, the network map and the website
  home page, and it stops under `prefers-reduced-motion`. Nothing inside the App moves.
