# Work order: outside tools, live class and checks

Opened 2026-12-24. Gaps 5 and 13 of the classroom comparison. Held on its own branch for the owner's merge. Everything here is off in every district and in
the demo, and nothing in it has met a real tool, a real meeting or a real video service.

Done when a student and a teacher can open a district's approved tool on the website and the iPhone, what comes back from it is checked, a class can meet by
video without its address leaking, and a locked-down test or a check for copying has a place that says plainly what it does and that it isn't connected.

## What was missing
- A student could open an outside tool on the website, never on the iPhone.
- The platform (0080) had never met even a stand-in tool. Playing one against it found the faults below.
- Nobody approved a tool. A contract was a line of text with no last day, so a tool never stopped when its contract did.
- No live class, no video on the page, and no place for a locked-down test or a check for copying.

## Faults found and fixed
- **The launch could not have worked as deployed.** It ended on a page served by the lti function, and Supabase turns a function's page into plain text unless
  the project has its own domain (https://supabase.com/docs/guides/functions/limits, read 2026-12-24). The last step now runs on `app/lti-launch.html`.
- The website said "Allow pop-ups" after every tool it opened, because of how it asked for the new tab.
- A tool could go on sending scores and reading the class list after it, or the whole connection, was turned off.
- A signed request could be used twice, an older score could replace a newer one, and a score was taken for a student who had left the class.
- Accepting a tool's score wiped the teacher's words, rubric marks and TEKS levels on that work.
- A student could open a tool through an assignment that was still a draft.
- A tool's changed key was not noticed for ten minutes, and short keys were taken.
- On the iPhone, a student's class page left out anything that was not in a unit.

## Built
**Tools (0694).** `supabase/functions/lti`, `app/lti-launch.html`, `app/outside.js`, `Outside.swift`, `OutsideViews.swift`.
- **The same doors on both.** The server makes one list for a class page, a page in it, a piece of work and a quiz, and says why a door is shut. A press asks
  again, and only that answer holds an address. On the iPhone a tool opens in Safari's own window over the app: the whole launch stays in one browser, K12
  Stack can't read what is in it, and what it kept is deleted when it closes.
- **The platform side of LTI 1.3 and Advantage.** Exact redirect addresses, a launch used once within five minutes, state handed back untouched, a public keys
  address, a new key beside the old one, signed requests used once, scores (AGS), the class list by code (NRPS) and picking an item in the tool (deep linking).
  Each step checks the tool, the contract, the grade and the campus again.
- **Picking.** What a teacher picks in a tool waits in Class tools until they put it on the class page or make it an assignment. Nothing appears by itself.
- **Scores.** A score waits for the teacher. One above the points, not final, for an excused student or in place of a grade is taken only on its own. A score
  for a student not in the class, or for someone else's tool, is refused.
- **Outside tools, one page.** The System Architect registers a tool. The curriculum office approves it: which grades and campuses, whether students may open it,
  and the contract with its last day, from Purchasing's own contracts when it is there. It shows what each tool gets, what its maker says it collects, who
  approved it and when it was last opened, with one press to stop it. A teacher sees only what is approved and can ask for one.
- **What a tool gets.** A made-up code for each person, different in every tool, and the name of the class. Names and email addresses need both the tool's own
  setting and `student_names` or `student_email` in district policy.

**Live class (0695).** A teacher makes the meeting in Zoom, Google Meet or Microsoft Teams with their school account and pastes its address. The host is checked.
Once or every week, on school days only. Students get Join from ten minutes before until it ends. Families read when it is and never get the address. It is never
in a notice, an email or the audit log, and a class update that holds one is refused. There is no account with those companies, no name is sent, who joined is
not noted, and recording is not offered.

**Videos (0695).** A YouTube or Vimeo video plays inside the page once someone presses Play here, never before. The advice beside Save (0682) asks whether its
captions were seen. On the iPhone it opens in the same window over the app. Questions inside a video come only from an outside tool.

**A locked-down test and a check for copying (0695).** Each has a page, reached from the quiz's settings or the assignment. It says what it does, what it is sent and
whether it is connected. A quiz given to a locked-down tool no longer opens here, where nothing is locked. A copying tool can't send a score at all, and its report
is advice the teacher opens in the tool.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Everything here | Off. Two keys: the System Architect, and `ai.connectors` in district policy |
| Who approves a tool | The curriculum office, never the person who registered it |
| Any change to a tool's registration, or a stop | Needs approval again |
| The contract's last day | Students can use the tool through that day and not after |
| Warning before it | 30 days (`lms_tool_warn_days`), as a to-do and on the page |
| Names and email addresses | Not sent. The tool still opens |
| Join | From 10 minutes before the start until the end |
| Videos | YouTube without its cookies until Play, and Vimeo with its "do not track" setting |
| A signing key older than a year | Shown as due for a change |

## For counsel
- Whether a made-up code and the name of a class, sent to a tool, is student information that needs a contract or notice of its own. UNVERIFIED — LEGAL REVIEW REQUIRED.
- What families must be told before their children meet by video, and whether a teacher may record in the service itself. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a copying report is a student record, and how long the tool may keep the work handed in to it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a class may show YouTube or Vimeo to young children. UNVERIFIED — LEGAL REVIEW REQUIRED.

## To switch it on
**The owner or the person who runs the server, once:**
1. Run `node scripts/lti-key.mjs`. It prints one line and keeps nothing. Put that line in the server's secrets: `supabase secrets set LTI_PRIVATE_JWK='...'`.
2. Set `LTI_ISSUER` to the function's address (`https://<project>.supabase.co/functions/v1/lti`) and `APP_URL` to the address of the website.
3. Run `supabase functions deploy lti --no-verify-jwt`. Open `<issuer>/jwks`: it shows one key, and no private part.
4. Open one made-up class with a practice tool before any real one. 1EdTech has one for members (see certification below).

**The district, for tools:**
1. Policy: in Legal settings, list `lti` under `ai.connectors` with `student_pii`. Add `student_names` or `student_email` only if a tool must have them.
2. The System Architect opens Core › Outside tools, turns on Outside learning tools with the same issuer, and presses Register a tool. The tool's maker gives the
   sign-in address, where it opens, its keys and its return addresses. Give the maker the client id and the four addresses on the page.
3. Purchasing files the contract. The curriculum office opens Teaching and Learning › Outside tools and presses Approve it.
4. A teacher adds the tool in Class tools and opens it once before students do.

**The district, for live class:** list `live_class` in the policy, turn it on in Core › Outside tools, and choose which of `zoom`, `google_meet`, `teams` teachers may use.
**For videos:** the same with `class_video` and `youtube`, `vimeo`.
**For a locked-down test or a check for copying:** register the tool as above, then press What it is for and choose which it is. See the next section first.

**To change the key**, once a year or at once if it may have leaked:
1. Make a new key. Set it as `LTI_NEXT_PRIVATE_JWK` and wait a day, so that tools have read it.
2. Move the old value to `LTI_LAST_JWK`, put the new one in `LTI_PRIVATE_JWK` and clear `LTI_NEXT_PRIVATE_JWK`. After a day, clear `LTI_LAST_JWK`.
3. If the old key leaked, skip the wait and don't keep the old one. Tools may fail for an hour or so until they read the new one.

## What these products do, from their own pages (read 2026-12-24)
- **Respondus LockDown Browser** names the systems it works with, and there is no general LTI way among them
  (https://support.respondus.com/hc/en-us/articles/4409595377179-Which-learning-management-systems-does-LockDown-Browser-integrate-with). It would not work with K12
  Stack unless Respondus adds it. 1EdTech has a published way for a testing tool to start and end a test (https://www.imsglobal.org/spec/proctoring/v1p0). It is not built.
- **Turnitin Feedback Studio** has an LTI 1.3 setup (https://guides.turnitin.com/hc/en-us/articles/21429115952653-Manually-configuring-Turnitin-Advantage-LTI-1-3-for-Feedback-Studio-in-a-production-environment).
  That page shows another learning system sending all user data. Whether it works with a code and no name is not confirmed, so ask before buying. Turnitin says itself that it does not
  check for plagiarism and leaves the decision to the teacher (https://guides.turnitin.com/hc/en-us/articles/23435833938701-Understanding-the-similarity-score).
- **Edpuzzle** describes a setup with a consumer key and shared secret (https://support.edpuzzle.com/hc/en-us/articles/360029259092-Using-Edpuzzle-With-Moodle). That is how older LTI
  works, and K12 Stack takes only 1.3. Its page does not name a version. Ask for LTI 1.3.

## What it costs
- K12 Stack: nothing. Live class and videos: nothing from K12 Stack. The district uses the Zoom, Google or Microsoft accounts it has.
- Each tool: what the district's contract with its maker says. Not found on the pages above.
- **1EdTech certification.** The steps are assess, test, submit and receive, active membership is needed to keep it, and it is renewed every year
  (https://www.1edtech.org/certification/get-certified). The cost of membership: not found on that page or on https://www.1edtech.org/about/membership/alliance/lti. K12 Stack is
  not certified, and must not say it is.

## Checked, and not
- Checked with a stand-in tool that also cheats: a launch used twice, a wrong nonce, audience, key, client and return address, another district's client id, a
  score for a student not in the class, a score above the points, an old score, and requests after the tool was stopped.
- Not checked: any real tool, 1EdTech's own tests, a real meeting or video, the browser checks (GitHub runs them), and the iPhone code, which was written without a compiler.
- A launch is not tied to the browser that pressed the button. Its hint works once, for five minutes, as a sign-in link does.
- The Spanish was not read by a person who speaks it natively.

## Left out on purpose
A tool that registers itself, a tool that makes its own gradebook columns, 1EdTech's messages for watched tests, older LTI, a separate key for each district on a shared
server, recording, taking attendance from a meeting, our own lock and our own copying check.
