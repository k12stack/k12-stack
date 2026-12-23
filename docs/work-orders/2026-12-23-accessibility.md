# Work order: accessibility to WCAG 2.1 AA

Opened 2026-12-23, the seventh of the nine repairs (see `2026-12-22-end-access.md`). Held for the merge after End access.

Done when an automated check blocks a release, and a person has tested by keyboard and screen reader. The first half is here. The second
is a person's to do, and is not done.

## The check
`app/tests/a11y.mjs` reads each page as Chromium drew it, in light and in dark. `app/tests/smoke.mjs` runs it on every screen of every
stack and on every form and dialog it opens, and fails when it finds anything. It covers what a machine can tell:

| It looks for | WCAG |
|---|---|
| A button, link, field or picture with no name a screen reader can say | 1.1.1, 3.3.2, 4.1.2 |
| Text under 4.5 to 1 against what is behind it (3 to 1 when large) | 1.4.3 |
| A heading level skipped, a table with no headers, a label pointing at two things | 1.3.1 |
| Something that works by mouse and not by keyboard, or a tab order set by hand | 2.1.1, 2.4.3 |
| A page with no title or no language | 2.4.2, 3.1.1 |

`app/tests/design.test.mjs` also reads the source, so a new field without a name fails before a browser opens.

## Changed
- Every field has a name. Two dozen had none, among them the gradebook's class picker and the settings a district edits.
- The first Tab on a screen offers "Skip to the screen". The browser tab says which screen it is, and opening one from the menu moves the
  keyboard to its title.
- A teacher can open a grade with the keyboard. It was a click on a table cell.
- Wide tables can be scrolled from the keyboard. Column headers say they are headers. The menu says which screen is open.
- Contrast on the org chart and on the network screen's alert count in dark.
- iPhone: photos on a request and picked network rows are spoken by VoiceOver.

## Still to do
- **A person tests it**, with a keyboard, with VoiceOver on a Mac and an iPhone, and with NVDA on Windows. A machine can't say whether a
  name makes sense or an order is right. The network map is a picture to a screen reader; its devices are listed on the Devices tab.
- Files the district publishes (Board packets, letters, scans) are only as readable as what was loaded.
- UNVERIFIED — LEGAL REVIEW REQUIRED: which rule and date bind a Texas district, and whether a conformance statement is owed.
