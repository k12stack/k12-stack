# Repairs from the live audit of the website and the demo (0720)

An audit of k12stack.org and demo.k12stack.org on Dec 24 listed 28 faults. Each was looked for again on the live sites, and its kind was looked for in all of the code.

**What was wrong underneath**
- The screens went live ten minutes before the database files they ask for, and then the server reread its catalog. That was the 404, 500 and 503 answers, and a scan that never ended.
- A screen could not tell "the server is busy" from "your role may not", and nothing had a time limit.
- The router drew a screen only when all of its answers were in, and two changes of address could draw over each other.
- A visitor's copy of the demo moved every date forward by whole weeks, also the dates of things loaded since, so finished work was dated January.
- Times were shown on the clock of the reader's device, not the district's.

**What changed**
- `app/steady.js`: every request has a limit (20 seconds, 90 for making a copy or loading a sheet, 3 minutes for a file); a request the server turned away before it started is asked again; every failure is denied, busy, missing, said or broken, and only "denied" speaks of access. A screen that failed offers Try again, and nobody is signed out of the demo by a slow server.
- The router marks the menu, names the tab (`app/titles.js`) and clears the old screen the moment the address changes. An answer that comes late never draws over a newer screen.
- Whatever was pressed shows that it is working, on every button in every stack (`working` in `app/ui.js`). Scan a document ends with an answer, or says what went wrong, with Try again and Choose another file in the same window.
- Every time is the district's (`zone` in `app/today.js`; `whoami` sends the zone).
- 0720: dates that are over in the demo are over in a copy; `#/d/demo` opens the demo and never a practice district; the title of a rental's setup work names the day the event is on; a parent whose child has missing work is told so under Needs you; notifications start with a capital; the audit log has an index for its newest lines; the role that reads the catalog gets a minute.
- Tables name their status columns, and shares show the dollars and a bar.
- The iPhone app labels the demo's made-up systems "Sample" and no longer opens them, as the web does.

**Checks that stay**
- `scripts/contract.mjs` (CI job contract): every function, parameter, table and column that the screens and the iPhone app ask for is in the database, with a grant and a wall.
- `app/tests/journeys.mjs` (CI job journeys): eleven people press every link on their own menus, at a desk and on a phone; the server is made busy, refuses, and never answers.
- `release` waits for the database files (docs/deploy.md).

No new table or setting. No seed file changed.
