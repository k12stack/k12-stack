# The App: one screen for a person's work

Approved direction from the owner, 2026-12-10. This is the part of it that binds the code. The clickable prototype the
owner reviewed is the design canvas "K12 Stack app interface"; where this file and the prototype differ, this file wins.

## What it is
The App is the phone-first way into K12 Stack for a person doing their job. After sign-in it shows that person's
to-dos for their role, a dashboard of the measures they chose, their own employee file, and an assistant bar at the
bottom. The demo (`app/`, the stack launcher and every stack's screens) stays the centre: it holds every record, rule,
recommendation and connection. The website, the demo and the App follow the same manifest, tokens and words.

**The demo opens on people, not stacks (owner, 2026-12-22).** The first page asks "Whose day do you want to see?" and
lists each demo person once, by the kind of work they do (`app/front.js`, `app/roles.js`). Choosing one signs in as that
person and opens the App: their to-dos, then "Stacks", which opens each stack they use as the same person. The
list of stacks is still there, one link away, at `#/all`. The phone app's sign-in lists the same people in the same groups,
with the same search (`DemoPeople.swift`).

**Change user is in Settings (owner, 2026-12-22).** The demo reopens as the last person a visitor chose, on the web and on
the phone, so Settings has Change user, which opens that same list. On the web Settings is beside the theme button on
the App and on every stack's screens (`app/settings.js`), and it goes to `#/`; on the phone it is in Settings
(`ChangeUserView`). The visitor keeps the same private copy. Start over, beside it,
throws that copy away after asking; the web's top bar has it as well where there is room. Change user shows only in the demo: a district's own account is never
offered it, and `start_demo` refuses one.

**Stacks, not areas (owner, 2026-12-22).** The phone's home screen lists what a person can open under Stacks, closed until
they tap it: Stacks, then each stack, then its screens. The names are the website's (`AppAreas.swift` against
`stacks/manifest.js`). The App on the web lists the same stacks under the to-dos, folded when there are more than eight.

**Everyday staff start on five choices (owner, 2026-12-24).** Teachers, coaches, counselors, campus offices, custodians, aides,
substitutes, drivers and technicians open on Today, Requests, My time & pay, My work, and Directory & tools. Today has one-tap
requests, then what needs them, what waits on someone else, and what finished in the last two weeks. Everything else they have
is under All tools: a menu is focus, never a lock, and the server still checks every read and write. Specialists, managers,
principals, chiefs and the System Architect keep the full menus, with the daily screens first. Who is who, and the one switch
that turns this off, are in `app/tiers.js`.

**Who has this now (owner, 2026-12-24).** Every request a person sends shows its steps, the person or office that has it, when
it was sent and when it last moved (`my_request_tracker`, 0740; `app/progress.js`; `RequestTracker.swift`). Each stack answers
for its own requests, as a provider of kind `request`.

**When something doesn't load (owner, 2026-12-24).** A server that is slow or down is never said as a refusal: "We're having
trouble loading this right now. Your access hasn't changed. Try again in a moment." A refusal names the office to ask.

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
- **Everything above the first to-do takes no more than 20% of the screen.** More work on screen than headings. For everyday
  staff the one-tap requests come first instead, and the first to-do follows them.
- **My role** has two tabs, To-dos and Dashboard. The To-dos tab carries a red count of open to-dos and hides it at
  zero. A person with more than one hat picks it on the line under the header ("Working as"); that calls `switch_hat`.
- **My employee file** is the person's own records from the Employee and Human Resource stacks: pay stubs, leave,
  absences, training, credentials. It is the same answer `my_day()` gives the Employee Stack.
- **Under the to-dos:** Help and people (My tickets, How-to guides, Directory; 0358, 0359), then Other systems, the links Technology
  keeps for this person (`my_links`), then the person's stacks. A link opens the other system's own page and is sent nothing.
- **Assistant bar** pinned to the bottom on both sides: one text field, a microphone, and Ask. Under the field, up to four quick
  requests (on a phone, once the field is in use), and matches as the person types, from the server's own list of their screens.
- **Theme:** an icon button for dark mode beside the tabs, and Settings next to it, which holds Change user (in the demo) and sign out.

## To-dos
- A to-do cannot be ticked off. It leaves the list only when the ask itself is done in its stack: approved, assigned,
  submitted, confirmed. The App has no way to close one.
- Each decision shows its recommendation and what it rests on, using the stack's own answer (the `rec` and `decide`
  shapes in `app/ui.js`). Where the basis is not verified it reads "Pause and confirm".
- A to-do with several parts (three absence requests) stays until the last part is decided.
- Things a person sent (a work order, an absence request) are listed with their current status under the to-dos.

## Check cards (owner direction, 2026-12-11)
- Opening a to-do brings up a card. It walks the person through the checks in order, says what needs review, and
  ends in a recommendation. Each check is one of three: passed (green check), needs your review (yellow yield),
  stop (red stop). Each says why. One that did not pass also says what has to happen to correct it.
- The checks resolve one after another, then the recommendation rises in: the movement of "The rules run
  themselves" on the website home page. Colour is never the only signal; each state has its own shape and word.
- The checks are the stack's own (`review` providers, 0210). The App and Core compute none. A stack with no review
  for an ask gets a card with no checks.
- The card decides nothing. Its one way forward is the stack's own screen.
- **This is the pattern for the whole demo, not only the App.** `rec()` and `decide()` in `app/ui.js` draw every
  recommendation this way, so each screen that already gives reasons now shows them as a check run. A stack improves
  its cards by naming its checks and adding the correction to each reason (`name`, `fix`).

## Dashboard
- Measures are published by stacks and put under the district's goals by Core, never computed in the App. A person starts
  with a set for their job and chooses which ones show. A measure a person may not see is not offered to them.
- Every number opens the records behind it (CLAUDE.md, Conventions).
- A person's own numbers are shown to them alone. The full design is `docs/design/goal-dashboards.md`.

## Assistant
- It runs on the server with the signed-in person's own permissions and only drafts (docs/security.md). Anything that
  changes a record waits for the person to confirm, on the stack's server function.
- It works through named actions that stacks register. For each action the stack lists the facts it needs. When a
  person describes a need in plain words ("it's cold in here"), the assistant acknowledges it politely, works out the
  kind of request itself, asks only for what is missing, one question at a time, reads the draft back and waits for a
  yes. Facts the district already holds about the person (their campus and room) are confirmed, not asked.
- **The stack owns the steps (owner direction, 2026-12-11: "not just navigation").** Anything a person can ask for is
  a `process` a stack registers with Core (0211): what it is called, the words people use for it, the facts it needs
  and the question for each, the district's own lists to choose from, its checks, and its submit. The assistant holds
  no process of its own. "It's cold in here" becomes a maintenance request; "I need to order a computer" becomes a
  requisition; the same bar handles whatever a stack registers next, with no change to the App.
- **The walk-through.** The assistant takes every fact it can from what the person said, asks for the rest one
  question at a time (offering the district's own choices as buttons), then shows the facts and runs the stack's
  checks as a check card: green check, yellow yield or red stop, why, and what corrects it. A purchase runs the same
  three checks the requisition screen runs (contract, competitive threshold under TEC 44.031(a) and CH(LOCAL), budget).
  Nothing is sent until the person presses Send it or answers yes to the check card, and a request a check has
  stopped cannot be sent from the bar.
  Send runs the stack's own function, with that function's authority checks, limits and audit trail.
- **Reporting.** A "how many" question that names one of the person's measures is answered in words, with the number a
  stack already publishes for them in `my_measures()` and a link that opens its records. Nothing is counted in the
  App. A question that names no measure opens their dashboard, where every number opens its records.
- **Gemma is part of the App (owner direction, 2026-12-11).** The model's job is understanding: which process or
  place a sentence means, and which facts are already in it. It stands behind two functions in `app/me/assistant.js`
  (`understand`, `extract`); everything after them is unchanged, and without a model the bar still works by matching
  the words each stack registered. Two places the model can run, and a district can use both:
  on the device (FunctionGemma, Gemma 3 270M tuned for function calling, in the browser, so what the person says
  never leaves the phone), and on a server the district controls (a larger Gemma through the `ollama` provider
  `wo-intake` already uses), or another local model or a paid API the district chooses, or a person's own key where
  the district allows it (`ai_personal_keys`).
- **Setup pulls the model (owner direction, 2026-12-11).** A district does not ship or copy model files. On a district
  server, setup pulls Gemma from its published source and the provider switch points at it. On the device, the App
  downloads the small model once on first use, shows the size before it starts, keeps it on the phone and works
  without it until it has arrived. Decision D2 (owner, 2026-12-12) settled both; the one on the device is built.
- **The model on the device, as built (`app/me/gemma.js`).**
  - *Which copy and which license.* The App uses `onnx-community/functiongemma-270m-it-ONNX` on Hugging Face: the
    open conversion of Google's FunctionGemma for browsers. Google's own page for the model
    (`google/functiongemma-270m-it`) asks each person to sign in and accept Google's license before a file can be
    fetched, which a phone cannot do on first use; the open copy asks for nothing (owner, 2026-12-12: "Open copy on
    the phone"). Both are under the **Gemma Terms of Use** (ai.google.dev/gemma/terms), which include Google's
    prohibited use policy. K12 Stack does not host, copy or change the model: each device fetches it from Hugging
    Face, and the offer to download names Gemma and links the terms. A district that turns it on is using Gemma
    under those terms.
  - *Size and what it needs.* The copy's smallest build is `q4f16`: 426 MB, plus a 20 MB word list, plus the 27 MB
    runtime from this site (`app/vendor/`), about 475 MB once. It runs on the device's graphics chip, so it needs a
    browser with WebGPU and half-precision numbers: a recent phone or computer. (The 290 MB in earlier notes was a
    build for Android apps that this copy does not carry.) Where it cannot run, nothing is offered and the bar
    works by word matching.
  - *Words first, model second.* The word matching still runs first and its answers win. The model is asked only
    for a sentence the words could not place, and for needed facts the words missed. Its answer is kept only where
    it can be checked (`settle`): a choice must be one the stack offers, a number or a room must be in what the
    person said, and a date or the title never comes from the model. The check card says which facts the model
    filled in, and nothing is sent without the person pressing Send it or answering yes to that card.
  - *What leaves the phone.* Nothing the person says. The model's files come down once, on the person's own
    press, after the size and the terms are shown. Every use first asks `ai_check` (vendor "Gemma on this device",
    model `functiongemma-270m-it`, use `classification_suggestions`), which logs that it was asked and what it
    answered; the sentence is not part of that question. A district allows it by adding that vendor to its
    approved list. A row under the to-dos lets the person take the model off the device.
  - *The browser policy.* Two openings in `vercel.json`: `'wasm-unsafe-eval'` in `script-src`, so the runtime (a
    WebAssembly file served by this site) may be compiled, and `https://huggingface.co https://*.hf.co` in
    `connect-src`, because Hugging Face hands the large files to its own storage hosts. No script comes from
    outside this site.
  - *Not proven yet.* The model has not been run on the bar's sentences: it cannot be run in the tests, and Google
    describes the base model as one meant to be tuned for its task. The first real run is on a phone, on the
    deployed demo. If it guesses badly, the next step is a version tuned on the processes the stacks register.
- A person's name and anything else that identifies them is withheld from what is sent to a model (the rule 0203
  applies to Elevate), and every request passes `ai_check`.
- Scope follows the switch: on My role it reads role work; in the employee file it reads that person's own pay and
  leave. Employee-file data is never used to answer a role-side question.
- Voice: the microphone turns speech into the same text a person would type; a spoken question gets a spoken reply.
  Built for the demo district only (`app/me/voice.js`): the browser's own recognition may send sound to the browser's
  maker, so a signed-in district has no microphone until transcription runs on its own server. The first press says
  so before it listens. A request made by voice is read back first, and sent when the person presses Send it or
  says yes, as Siri does (owner decision, 2026-12-13). A request a check has stopped is not sent on any yes.

## Notifications
- The count on the To-dos tab, the bell and the phone's icon badge all show the same number from the same function.
- The phone is notified through Core notifications as one more channel beside in the app, email and text.
- Lock-screen text names the stack and the ask. It never carries pay, leave or anything from an employee file.
  Built in 0222: a push is the stack's name and the topic's label, set where it is queued; the service worker
  (`app/me/sw.js`) keeps nothing on the phone.

## Look and motion
- Tokens, type and components are the design system's, as in the demo. The red count uses the `danger` token; that is
  the one place the App departs from "one brand colour", at the owner's request.
- The sign-in screen carries the "Orbit" visual the owner chose (a core with four tilted rings), on true black in
  both themes, and it stops under `prefers-reduced-motion`.
- **Motion rule, as the owner changed it on 2026-12-11:** movement belongs wherever action is required from a
  person. That is the check run, in the App and in every stack. It plays once when a card opens, never loops, and is
  off under `prefers-reduced-motion`. Everything else stays still, apart from the earlier exceptions (`/ops`, the
  network map, the website home page, the sign-in screen).
