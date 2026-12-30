# Backlog

Work that is worth doing and is not in the current work order. One line each. Nothing here is approved to build: an item moves into a work order first.

## Core
- Help desk, guides, directory and links (0358, 0359) follow-ons: a ticket by email (needs a mail service that receives; the owner chooses); a read-only feed of extensions from the phone system; tickets and guides for families and students, in Spanish too; pictures in a guide and a date to look at it again; office main numbers; staff news and a forms library.
- A person left out of the directory (0359) is still in the name lists other screens read (`people`: name, title, work email). Give name pickers a server function, then close the table to staff.
- Hand-offs (0355) follow-on: charging parts and supplies to the department that used them. The cost is on the work order or ticket; whether the ledger moves it is a district's choice.
- Speed (0353) follow-ons: Human Resource › People a page at a time (3 MB for 5,000 staff today); measure 80,000 students, and the hosted database.
- SR-04 First state collections (finance budget and actual, staff, payroll): need R-01, TEA's data standards. UNVERIFIED — LEGAL REVIEW REQUIRED until supplied.
- SR-05 Reporting calendar from R-01's submission timeline; until then a district-entered due date per collection, once a collection exists.
- Retention series for a sealed state submission (report_runs, report_files): UNVERIFIED — LEGAL REVIEW REQUIRED.
- Forms (0376) follow-ons, one line each, not built:
  - A public form for people with no account; payments on a form; a file from a family (the portal has no upload).
  - A signature step after a form's yes, through Core signatures.
  - A trip in Transportation that names its permission slip, by `core.form.answered`.
  - Forms in Spanish beside the English; ready-made forms to start from; a yearly consent that starts again each school year.
  - A form that opens on a later day tells people that day (today it shows then, and Remind sends the message).
  - Taking an answer out of the count when the adult who gave it loses school decisions (today a court order on file is marked beside it).
  - Someone else approving for a person who is away; a results chart; a retention series for answers (counsel first).
- Signatures (0204) follow-ons, one line each, not built:
  - The seal certificate from a public certificate authority, or one the district brings (upload a P12), so readers trust it without a step; a strict PAdES profile (ETSI.CAdES.detached, signing-certificate attribute, a timestamp and long-term validation data, as SignuDoc's pdf-ltv).
  - Templates and one-to-many (0843) left out: making a template on the phone, a sheet of names from the phone, templates shared with one department only, and families as a group to send to (their consent rules and Spanish wording come first).
  - Rotated pages and PDFs whose crop box differs from the media box: fields are placed and stamped on the unrotated media box today.
  - Fonts beyond WinAnsi on the sealed copy (names in Chinese, Greek, Cyrillic): today they print as "?" (the signature image is unaffected).
  - Post-quantum seal: the district's document seal (0206) is an RSA 2048 signature, which a future quantum computer could forge. Add an ML-DSA (FIPS 204) signature beside it once PDF readers and signing libraries support one, and keep the hash chain and SHA-256 fingerprints as the long-term proof meanwhile (docs/security.md, Post-quantum readiness).
  - More records with Send for signature: a PDF investment report signed by the officers (today they sign in the app, Gov't Code 2256.023), board minutes, restraint reports (Transportation, not built), staff policy acknowledgments.
  - Attach a document already filed with the record (from `documents`) instead of uploading the PDF again.
  - A default retention series for a signed copy that has no source record: UNVERIFIED — LEGAL REVIEW REQUIRED.
  - Add Tex. Bus. & Com. Code ch. 322 and 15 U.S.C. 7001 to the legal baseline by GOVERNANCE.md (15 U.S.C. § 7001 is on the known-gaps list until then; the inventory does not read Bus. & Com. Code citations yet).
- Owner decision: deploy `wo-intake`, `lti`, `mcp` and `canva` with their secrets, or leave them off; if off, their screens should say "Not connected in this demo" instead of failing.

- Outbound gate (0271) follow-ons, one line each, not built:
  - Settings screen for a district's own model server (ai_internal_server_save/status/remove exist; no screen calls them yet).
  - Catch a first or last name on its own, and names of people outside the district with uncommon first names (today: the district's own people, common first names with a surname, and a title or "student" before a name).
  - Work order help chat on the district's own model server (today it reaches only OpenAI or Anthropic).
  - Run the AGCM site's model calls through the same gate when it moves into this repository.

- Students and families (0550 to 0553) follow-ons, not built: a payment company, refunds and posting to the ledger; a Report button on a message and deleting an
  account in the app (App Store); files and Spanish translation in messages; staff who are also parents opening their children's pages from Settings; push notices.

## Business and Finance
- Records: a default retention series per kind of finance record (bank statements and reconciliations GR1025-28, receipts GR1025-27a, journals GR1025-30c and 30d, payables GR1025-26a), attested by the district's records management officer, so `classify_record` does not have to be run one record at a time. The series texts are in the baseline since 0115.
- Year-end accrual: show accrued orders as the old year's spending on the Budget screen too. Today the budget subledger records the expense when the invoice is approved; budget to actual, which reads the journal, is already right.
- Chart of accounts: check each object code against the state's list, and load the organization codes and Appendix B matrices, now that FASRG Version 20 is in the source pack (`business-finance-sources/FASRG-20/SOURCE.md`). Today only the first digit of an object is checked, which is how the demo carried rent under 5744.
- Bank reconciliation: when an unmatched line repeats one already matched on the same statement, say so on its own instead of "nothing in the ledger looks like this" (the demo seeds the reason as a note).
- ACH and positive pay files (BF-10b): wait for the district's bank file specification and a known-good sample (V-19 in the source pack). Whether any column ever holds a whole account or routing number is decided there, as its own reviewed change, with the owner.
- `invoice_upload_form()` (0250) picks the invoice it names as already entered with `limit 1` and no order, so when two
  share a number (one marked a possible duplicate) either may be named. Order it, the one that isn't a duplicate first.

- Kahua, Forecast5 and Kronos gaps (the plan of 2026-12-22), not built:
  - Counsel first: whether and how a district may take sealed bids electronically (0481 is off by default); the terms a contractor (0462)
    and a bidder accept, and how long their records are kept; whether trimming a State file for comparison fits the State's rule on partial copies (0454).
  - Read the State's rule on long-range facility plans at its official source, then check the parts 0470 lists.
  - A district's own forms, once stacks share one approval engine; student analytics when a pilot asks; an export to outside dashboards with personal details removed.
  - A 3D model viewer. Today a project keeps a link to the contractor's own.
  - `core/tests/push.test.sql` fails if it runs in the one minute before midnight, Central (quiet hours of 00:00 to 23:59).

- Contract review (0311) follow-ons, one line each, not built:
  - Read the agency rules (Texas Ethics Commission on Form 1295, TEA, Workers' Compensation), FASRG Module 5 and the federal acquisition threshold, and add what they require.
  - Confirm with counsel or the grant office whether the Executive Order 11246 clause (2 CFR 200 Appendix II(C)) is still required, then change its row from Not confirmed.
  - Hold a construction change order for review before signature, as a contract is held today.
  - Read the sections again after the 2027 legislative session.
  - Decide whether a PDF sent from the general Signatures screen, with no record behind it, should say whether it is a contract.
- Scan a document (0310) follow-ons, not built: older `.doc` and `.xls` files, and languages other than English when reading a photo on the website.

## Work Order
- Work orders for a whole district (0360, 0361) follow-ons, not built: one invoice over several jobs, and an invoice voided after it was
  attached; documents and retention for the asbestos and pest registers; sending the yearly asbestos notice; internal event requests; recurring
  grounds and custodial routes, and custodial staffing; vehicle service by miles; bringing in old work orders;
  boiler, elevator, water and backflow certificates.
- Upkeep, inspections and the help desk (0820 to 0828), left for later: upkeep that comes due by a meter reading; a ticket or a work order by email (needs a mail service that receives); device facts from the district's own management service (waits on its accounts); a loaner that is lost by a student is recorded on Check-out.
- Counsel: the four rules marked UNVERIFIED in `building_rules`, and the pest rules against the Texas Administrative Code itself.
- Put 40 CFR 763.84, 763.85, 763.92, 763.93 and 763.95, and 4 TAC 7.146, 7.201, 7.202 and 7.204, into the legal baseline by GOVERNANCE.md.

## Facility Rental
- Paying online, and the renter's insurance certificate as a file.
- Emails to renters (0804), left for later: a comment from staff on a booking, a changed booking, and a way for the renter to say which ones they want.
- Counsel: how long a deposit may be held (0373).
- District events on the same calendar as rentals.

## Project Management

## Human Resource
- From the CHRO review (docs/work-orders/2026-12-03-hr-chro-review.md), not built:
- Counsel confirms the TEC 22A.051 and 22A.052 deadlines and which misconduct keeps seven business days; until then the rule is marked LEGAL REVIEW REQUIRED.
- Counsel confirms what form satisfies the TEC 22A.055 affidavit; then track the form on file.
- FMLA workweeks for part-time schedules (workdays are divided by five today), and the 50-employees-within-75-miles test.
- TEC 21.0032 phase-in years for foundation subjects other than K-5 reading and mathematics, from a verified source.
- Contract season (0572): counsel confirms the last day for a nonrenewal notice, how it is given, the last day to resign without consent, and whether a typed name signs a contract. Continuing contracts, and the district's own contract as a file, are later.
- `complete_onboarding_item` should refuse the registry item the way it refuses clearance and credential.
- Pay plans (0571): the State's minimum for the next school year when TEA publishes it; what a raise does to benefits. Service records (0570): counsel compares the printed record with the State's form.
- Hiring (0782), left for later: a posting that says its pay is hourly or daily in a field of its own instead of the pay note; the Required training screen in a district that runs the Employee Stack without Human Resource.
- New hires (0870 to 0875), left for later: the State's new hire file, once its layout can be opened; the government's own Form I-9 beside ours, to print and compare; Supplement A
  signed here; a keep time for each kind of personnel document, which is the district's to set; an offer, a hire and a posting made on the phone. Counsel first: `docs/counsel/new-hires-section.md`.
- Hiring desk (0574): text messages to applicants, and one interview day for many of them.
- Benefits, TRS and retire-rehire. District-added leave types (bereavement, sick leave bank, state sick leave).
- Time and pay (0320 to 0323), left for later: counsel confirms the comp time agreement form and any limits for grant-paid staff; approving extra
  duty could hold the budget money (today it only checks there is room); Finance could draft the correcting entry when a confirmed grant time
  record differs from the charge; shift swaps, open shifts and schedules built for a team; a wall-mounted time clock's own connector (punches
  come in by file today); meal breaks taken off automatically (not built on purpose: pay follows the punches).
- PEIMS/TSDS staff reporting. The medical file (kept apart from the personnel file, 0873), and the employee's choice to withhold a home address.
- Turnover on the overview (time to fill and vacancies are on the Hiring desk). Voluntary EEO and veteran information on applications (counsel first).
- Owner decision: "Human Resource Stack" or "Human Resources Stack"; the home page says 22 employees and the demo 27; demo personas named "Demo HR Director" beside real-sounding names.

## Employee
- The substitute events are named `student.sub.*`, from before the split. Rename to the Employee Stack's module, with a migration that moves subscriptions.

## Teaching and Learning

## Student Records

## Elevate
- A dimension-to-dimension crosswalk between T-TESS and T-TESS 2, only from one TEA publishes.
- The final T-TESS 2 rubric as a new library version when TEA publishes it; confirm the pilot's dimension count (eleven found, twelve described).
- A Texas school attorney's review of the appraisal-law readings (decision P4); until then the screens say they are not legal advice.

## Information Technology
- A new hire's account and equipment, and a leaver's, are a ticket for Technology (0355); creating or closing the Microsoft or Google account itself is still done by hand.

## Sign-in
- One sign-in in two districts: `current_org()` picks a person's staff district first, so someone who works in one district and has a child in another
  sees no students in the family portal. The trustee portal already names its district on every call; the family and student ones don't.

## Energy Management

## Transportation
- The Map screen (0239) has run in no browser: no test browser installs where it was built. Its first run is the
  screens check on GitHub. Read the screenshot `transportation-map` there before the owner relies on it.
- A street background for the demo: build a map file for the demo's area, place it in the project's storage, set the
  two settings (owner's yes; a live change). Until then the map is stops and runs on a plain ground.
- Map, smaller things from the review of phase 3: the rider's home map opens as one pin unless a stop is near (fit
  it to the home and the rider's stop); the map keeps its colours when the theme changes while it is open; the map
  boxes carry a label with no role and the stop panel does not announce itself to a screen reader; "Show" does
  nothing while a pin is down; a pin off screen is not brought into view; the map file's header is read again on
  each redraw, with no time limit; no check yet for the import leaving a version or for the legal-hold refusal.
- Versions cover a stop and a run's stops. A route's and a run's own fields (name, vehicle, driver, tier) are not
  versioned yet. A publish (0241) keeps what a run's name, route and tier were, for its own rollback only.
- Scenarios (0241), left for later: a publish dated ahead (today a publish takes effect the day it is made, and the
  planned day is only said in the notices); scenario runs drawn on the map beside what is in force; placing one
  rider by hand from the screen (`tr_scenario_place_rider` exists and is tested; no screen calls it, because picking
  a rider there would list names); the built-in planner does not add or close runs, move a rider to another stop,
  or use each bus's own seats (it counts every bus as the smallest); an import kind for a scenario. The Scenarios
  tab has run in no browser: its first run is the screens check on GitHub.
- Drivers and the fleet (0244), left for later: read the inspection rules (49 CFR 396.11 and .13 apply to some
  buses, and the Texas handbook) and offer a starting checklist with its sources; whether a background check not on
  file as cleared should block a route (the owner's decision); the check runs only when a route's driver changes, so
  a driver whose credential lapses stays on the route and shows as Not ready on Drivers until someone acts; a driver
  is listed to cover by readiness today, and the server checks the day; the App's own inspection screen (the to-do
  opens My bus on the web); a driver sees the office screens on the menu (the server refuses them); a Vehicle or
  Fleet category for Work Order; `tr_driver_check` is called by no screen yet. The Drivers, Fleet and My bus screens
  have run in no browser.
- Trips (0245), left for later: whether an approved trip sets its estimate aside in the campus budget (Business
  and Finance would hear `transportation.trip.approved`; the owner's decision); a contract for another group's use of
  a bus (Educ. Code 34.010); driver trip pay from `transportation.trip.completed`; permission slips and a trip's
  rider list; the trip's own rates by bus kind. The Trips screen has run in no browser. From the review: the assistant's preview
  accepts negative counts and miles (sending refuses them) and ignores a return day; assigning a bus turns any guard's
  refusal into "would stop the trip"; two people booking one bus at the same moment can both succeed; a waiting
  request holding a bus blocks edits to an approved trip with it; the kept estimate is not refreshed when buses change
  after approval; trip numbers are one sequence for every district; the screen shows times in the browser's time zone;
  no test yet for a second district, level 4 approval or a principal who asked for the trip.
- Special transportation and incidents (0246), left for later: counsel to confirm who reads what a plan requires of
  the ride (Educ. Code 29.003 and FERPA not read in full); the agency's collision form and its due date (34.015);
  how often drills are held (34.0021, not on the official page); school of origin; parent notice of an incident;
  photos on an incident; a district's own incident kinds; a demo login for the aide. The screens have run in no browser.
  From the review: a permission check before "no such run" on reports and drills; plain refusals for a bad student id,
  a legal hold and two saves at once; incident events readable by all Transportation staff (kind included); referral
  dead ends (two campuses, a student who moved, a closed incident, status after filing); a reporter who also handles
  discipline; a narrative naming another campus's student; late reports using today's riders and bus; wording on a
  "Plan" status and the drill pill; the demo's need and incident rider; one incident number sequence; drills unaudited.
- Live buses (0243), left for later: check the Zonar request and answer against Zonar's own documentation and a
  read-only test account before any district reads Zonar; deploy `zonar-pull` and schedule its `/scheduled` route
  (the owner's decision); ridership from Z Pass; a late-bus push notification to families; counsel to confirm the
  parent card's rule before a district turns it on; the Live buses tab and the parent card have run in no browser
  (their first run is the screens check on GitHub); a run from school ends at its depot, untested; from the review:
  two first-late readings at once can race on the late-run insert, readings out of order are taken as they come,
  the tab's refresh timer could stack, and sandbox copies carry the live tables' rows.
- Road routing (0242), left for later: run the worker against a real VROOM and OSRM and check its reading of the
  engine's answer against VROOM's documentation; deploy the `routing-worker` door (the owner's decision); time and
  distance tables for the built-in planner; road distance for eligibility (it would send a home's point out of the
  database, which design rule 6 does not allow without a new decision); time windows, ride-time limits, tier
  turn-around and traffic; compare on road miles when both sides have them.
- Distance and eligibility (0240), left for later: store the adopted hazardous-area policy as a file (today the
  record says where it is kept); draw an area by clicking on the map (corners are typed, latitude then longitude);
  keep a history of an area's shape and of a campus landmark (a change replaces the last one); work out
  hazardous-area miles and the ten percent limit (`hazard.mileage`, `hazard.limit`; left out of phase 10, whose handbook excerpt says hazardous-area service is reported with two-or-more-mile service); distance along roads
  from a routing worker (phase 5), after which the provider setting gains choices; when a policy ends or an area is
  taken out of use, the riders confirmed on it are counted for a person to review, but their answers are not reopened by the system.
- Smaller things from the review of phase 4, not fixed: the card's fix text is the same whether a policy is
  unconfirmed, ended or its area out of use; a shape of three identical points, a bow-tie, or one crossing the 180th
  meridian is accepted (none is a Texas case); the adoption date has no bounds; taking a campus landmark off does
  not answer a legal hold with its reason; an edited sample area keeps its sample mark; a failed read of the check
  card always says the role lacks permission; the record form keeps the old area selected when the category is
  changed; "A Manager or above" and two statute citations are written into card text; policies, areas and campus
  landmarks have no import kind; the check card can be opened without a logged reason and shows the estimate to two
  decimals, and `tr_riders()` shows a recorded distance to everyone who can open Transportation.
- The check card and the Map screen's hazardous-area and landmark cards (0240) have run in no browser. Their first
  run is the screens check on GitHub.
- `tr_riders()` still lists "From a routing engine" among its measures (0238). No screen reads that list now (the
  record form reads the check card's list) and the server refuses a typed routing answer. Drop it when `tr_riders`
  is next recreated.
- The shared test runner (`core/tests/run.sh`) now fails a file when psql itself reports an error, for example a
  `\gset` that returned no row and stopped the file early. Before 0240 such a file was reported as passed.
- The first load is 84 bytes under its 153 KB cap after the Map and Settings menu entries. The next menu entry needs
  the cap moved or the manifest's menus loaded with the stack.

## Board and Governance
- Records: track whether the district has adopted its TSLAC retention schedules (and filed what TSLAC asks for). Owner decision 2026-12-02: districts are expected to have them adopted, it is not a Business and Finance concern, and if it is built it is built here.

## Communications
- Texts for messages and alerts: need C-01 (47 U.S.C. 227, the FCC ruling on school texts, the district's directory information policy). UNVERIFIED — LEGAL REVIEW REQUIRED.
- The family portal card for `my_family_messages()` (CM-05): the function exists; the portal does not show it yet.
- Owner check: a guardian with a confidential address still receives messages (only the address is withheld). Confirm, or ask for the stricter reading.

## District AI Assistant
- Assistant: suggest the vendor from the contract that covers an item and the account from the person's department budget, instead of asking for both.
- Assistant: answer "how many" questions in words from `my_measures()`; more processes (facility rental request, IT ticket, records request) as each stack registers one.
- The App's assistant bar is the first surface for this stack (`docs/work-orders/2026-12-10-app.md`, phase 4); the stack itself stays coming soon until that phase is built.
- Check cards, stack by stack: name each check and add what corrects it (`name`, `fix` on every reason a `rec` carries), starting with Business and Finance's requisition and payment decisions.
- App follow-ons, not in its work order: a notification history beyond the bell's list; benefits and tax-form pages in the employee file; on-server speech to text for a district server.
- App follow-ons from 0225: check cards (`review` providers) for the four new to-do sources (finance approvals, tickets, appraisal steps, directives and priorities); demo employee records for the 49 demo staff who have none, so their employee file is not empty (it changes Human Resource and Payroll demo totals, so it is its own piece of work); a district setting naming the starting measures for each role (owner decision D8); "Ask anything" from the bar (role-home work order, task 5; needs a design first); measuring the Elevate to-do source on the hosted database.
- Voice follow-ons, not in its work order (`docs/work-orders/2026-12-13-voice.md`): ClassLink and Clever sign-in on the phone; a stock answer for "is there enough of one item"; Apple's Siri preview route for asks with no app name, when it is open to districts; screenshots of the native app from a simulator in CI; the employee file, dashboard and to-do check cards as native screens; Spanish for the spoken replies.
- More-shortcuts follow-ons (`docs/work-orders/2026-12-15-more-shortcuts.md`): Apple's Siri preview (tool intents) for the owner's phone on internal TestFlight once the build machines have Xcode 27.3; asking maintenance or technology when a free sentence fits both ("the projector is broken").
- Native app follow-ons, not in phase 1 of its work order (`docs/work-orders/2026-12-15-app-native.md`): native screens for the other to-do kinds (phase 2); asset tag scanning and deadline reminders (phase 3).

## Website
- BF-24 follow-on (PFIA): training register and the renewal-training exception, needs Gov't Code ch. 2256 text (V-05) and TEA's current affidavit guidance.
- BF-24 follow-on (PFIA): deposit collateral monitoring, needs Gov't Code ch. 2257 text and the district's depository contract.
- BF-24 follow-on (PFIA): a statutory rule catalogue by section, the independent auditor's annual review rule, and holdings import templates, needs V-05.
- BF-32 Financial rating indicators (School FIRST): not built; needs V-13 (the current worksheet).
- BF-31 follow-on: the AFR data feed file, needs V-02.
- MG-01 follow-on: an import template for another system's export (Skyward, Munis, Ascender and others), only from a real sample file supplied in `MG/`.
- MG-02 follow-on: compare the old system's budget report by line once a sample is supplied; today the old trial balance template carries an optional budget per account.

## Payroll
- PY-05, PY-06 follow-on (0257 loaded the official rates): load each new year by migration (`docs/knowledge-base/business-finance-sources/payroll-rates-update.md`; TRS 2027-28 by Sept 1, 2027, Pub 15-T 2028 by Jan 1, 2028); a separate flag for a deduction that lowers income-tax wages but not Medicare wages (a 403(b)); the pre-April-1986 Medicare exception; the TRS statutory minimum (needs TEA's minimum salary schedule), a new member's first 90 days, grant pay and retiree surcharges; entering a paper W-4.
- PY-03: set each earnings and deduction code's taxable and TRS flags from P-01 and P-03.
- Time and pay (0321): the XDUTY, SUB, LEAVE and COMP earning codes start with no tax or TRS flags in a real district; a run that uses one is stopped
  until Payroll sets them (the demo sets its own).
- PY-07: deduct withholding orders by their limits and priority, needs P-06. Today they are recorded and block the run, and no function ends an order, so in a demo an order recorded with no end date blocks every later run that pays that person until the sandbox is reset.
- Final pay (0324): a person's unused leave is not paid out when they leave (the district's policy decides), an overpayment is shown but not recovered, and a last day entered wrong can't be corrected (HR has no action for it).
- PY-11 screens: load and compare the old system's register, sign the cut-over and turn releases on. The functions exist (`compare_pay_run`, `sign_payroll_cutover`); the chief over Payroll has no screen for them yet.
- PY-08: direct deposit file, needs the bank's layout (V-19). Today every paycheck is a numbered check.
- PY-10: TRS monthly report, the quarterly federal worksheet, W-2 data and file, the state wage report as reporting collections, needs P-03, P-04, P-05. Today a totals worksheet only.
- PY-11: an import layout for another payroll system's register, only from a real sample (P-07).
- HR side: an event that says whether a person is a TRS member (today Payroll records it, `set_trs_membership`).
- Payroll liabilities are tracked in `payroll_liabilities`; paying them to the IRS, TRS and vendors as Accounts Payable invoices is not built.

## Rostering and sync
- ClassLink's OpenID Connect issuer: confirm from ClassLink's own documentation or the district's partner settings before enabling `custom:classlink`.
- SFTP file drops for sync (ID-06): not built.
- More sync domains beyond vendors (staff, positions, students): each needs its owning stack's `sync_import` provider and the read-only guard on its own write functions.
- Rosters as a sync domain with undo: today a roster pull is applied through `oneroster_import` and cannot be undone.
- An import layout for a named vendor's export (Skyward, Ascender, Munis and others), only from a real sample in `MG/`.
- Website screenshots: `public/screens/teaching-and-learning.jpg` and `student-records.jpg` in k12stack/WEB still show one student per class and six students. Recapture both from the demo once the class rosters are loaded.
- Opening balances and bank reconciliation: the demo statement now opens at the cash brought over. Check the same holds for a district's first imported statement (its opening balance should be asked for when cash was brought over).

- SIS safeguards: decide whether Registrar, Case Manager, Diagnostician and Nurse become catalog roles (decision 0004, S5). Today they are per-person capabilities.
- SIS safeguards: rotate the student field encryption key (re-encrypt every highly restricted column under a new key, with a dry run).
- SIS safeguards: second sign-in factor before a reveal, an export approval or emergency access, once Core sign-in offers step-up to staff.
- SIS safeguards: mask the students import and the family portal's own reads the same way (they go through server functions today, but are not in `sis_fields`).
- SIS: state reporting feeds (PEIMS/TEDS attendance, enrollment, discipline, special programs) through the Core reporting service, once R-01 and S-01 are supplied. Nothing is registered as a report feed yet.
- SIS: transfers from other districts, yearly renewal, transfers a law requires, and what a move means for sports (0374; counsel first).
- SIS: TREx transfer file for records requests (S-02) and the Academic Achievement Record transcript format (S-03).
- SIS: classify SIS tables by records series (`classify_record`) once the knowledge base maps student records series; legal-hold guards are on, retention is not.
- SIS: family portal views for the schedule and for a special programs plan (needs a parent-rights portal area for each; 0073 has none).
- SIS: read the attendance and truancy numbers (Tex. Educ. Code ch. 25, Tex. Fam. Code ch. 65) and the discipline limits (ch. 37) on the official site, have counsel confirm them, and offer them as entries to confirm. 0366 and 0367 hold what a district enters; none is built in.
- SIS: the attendance rule for class credit, and the committee that decides (Tex. Educ. Code ch. 25: UNVERIFIED — LEGAL REVIEW REQUIRED).
- SIS: hearings, appeals, alternative placement and expulsion; the review for a student with a disability before a long removal (Tex. Educ. Code ch. 37).
- SIS: a suspension marks the student's attendance.
- SIS: a teacher's "Post grades" and "Take roll" buttons inside Teaching and Learning's own class page; today both are on Student Records screens.
- SIS: immunisations and health records (a nurse's screen); not in this work order. Fees are built (0552).
- SIS: the student lists behind Enrollment, Scheduling, Report cards, Discipline and Special programs still send every enrolled student to the form (typed into on the website, 0604); a search on the server would send a few. It touches seven readers and as many iPhone forms.
- SIS: counsel on a parent's refusal in special programs: 0784 reads a refusal while a reevaluation waits as ending the reevaluation, and any other on an active case as consent withdrawn. When a case closes, the bus office still ends what it recorded for the ride by hand.
- SIS: goal progress reports to parents on the report card cycle, and a signature captured in the family portal rather than recorded by staff.
- SIS: import kinds for grading periods and program deadline clocks (migration from an old SIS). Earlier enrollments, grades and absences: 0407; the master schedule and course requests: 0408.
- Energy: natural gas and water interval detectors beyond overnight use (flow that never reaches zero, a sudden step).
- Energy: a meter replacement screen (close one meter, open the next, keep the history joined); today the columns exist and only Import fills them.
- Energy: the "Run the checks now" button for a visitor's sandbox is the only sweep there; the hourly job skips sandboxes on purpose.
- Energy: dial readings (a meter read once a month by hand, where use is this reading less the last). Interval use and bills load today (0373).
- Energy: bills by email (a district mailbox that files each attachment and calls `receive_bill_document`); today a person uploads.
- Energy: when Business and Finance pays or denies the requisition, show that on the bill (listen for the procurement and finance events).
- Energy: a tariff register (rate schedules with their charges), so a demand finding can carry a dollar figure and a bill can be recomputed.
- Energy gateway: prove the BACnet/IP adapter on a real controller at a pilot; add segmentation, BBMD foreign-device registration and change-of-value subscriptions.
- Energy gateway: Modbus RTU and BACnet MS/TP over serial, OPC UA, TLS to an MQTT broker, and adapters for vendor cloud APIs a pilot district actually has.
- Energy gateway: publish the container image from CI (as netscan-image.yml does for the network collector); the owner decides when.
- Energy: deploy the `energy-gateway` edge function to the dev project; it is in the repository and not deployed.
- Energy: thin out `point_readings` and `meter_readings` after a district-set period (roll 15-minute data up to hourly); needs a retention decision first.
- Energy: fetch daily temperatures from a public source on a schedule (the owner picks the source; the National Weather Service publishes one free of charge) instead of loading them by file.
- Energy: regression baselines (use against heating and cooling degree days with a change point) for savings verification; the year-over-year comparison is the stand-in.
- Energy: a year-end cost forecast by building (actual to date plus each remaining month's forecast) beside the full-year budget.

- Governance: let a Manager in any department draft an agenda item for their own department (today Board Services drafts; other stacks reach the Board by event).
- Governance: richer event payloads from Capital Projects and Purchasing (title, vendor name, funding source), so a proposed item starts with more than an id and an amount.
- Governance: read and verify the remaining requirements (budget hearing, tax rate, investment policy, trustee training, minutes online, the rest of §551.043 and §551.056, the closed-meeting exceptions) and move each from legal review to verified.
- Governance: contract renewals as obligations by event, when Business and Finance announces a contract nearing its end date.
- Governance: a drag handle to reorder items within a section (today drag moves between sections; order within a section follows placement).
- Governance: Business and Finance's handler for `governance.item.approved` (raise the contract limit, release the held PO, stamp the board action on the award or change order); the event is now published with its source.
- Governance: retention class for minutes, recordings and certified agendas through `classify_record`, from the records knowledge base, before any of them can be disposed of.
- Governance: amendments to a motion as their own linked entries (today a note on the motion).
- Governance: policy section titles (a district-entered list), cross-references between policies, and linking an agenda item to the policies it cites (today a text field).
- Governance: first and second readings of a policy revision as steps (today the item is placed on each meeting by hand).
- Governance: adopting a brand-new policy through the Board (today a new policy is filed after adoption); retiring a policy by a recorded motion.
- Governance: a policy as a file to download on the public page; today the text is on the page (0362).
- Governance: the State's own file for grievances, once the agency publishes its format; today the count is a draft on screen (0363).
- Governance: the five business days' notice to the person who filed, of added information the Board will rely on (S.B. 12, 89th Leg.); counsel first (0363).
- Records: map the student records schedule series by series before any student record can be marked or destroyed; counsel first (0364).
- Records: a screen for the audio and video schedule's periods (0364).
- Records: in a private demo copy, translate the record ids inside a public information hold's scope, as `record_id` columns now are (0364).
- Governance: other stacks reading the adopted policy behind a district rule (principle 5) from `governance.policy.adopted` instead of their own attested copy.
- Governance: the worker that sends open-meeting audio to a transcription provider through `governance_transcription_gate` (decision G4 first).
- Governance: uploading a recording as a document (today a recording is a link) with a size limit; and fingerprinting very large closed-session files in the browser (today the person pastes the fingerprint).
- Governance: read §551.103(b) and §551.104(c) (who may open a closed record, and when) and the item list in §551.128(b-1), then decide what to enforce; today only the two-year minimum, the purpose and the log are built.
- Governance: a retention class for recordings and closed records through `classify_record`; and for packets, trustee questions and training records.
- Energy: the setpoint detector (0165) looks only at school hours in the last 36 hours, so it is silent from Saturday night until about 10 am Monday and never sees Friday on a Monday morning. Decide whether it should look back to the last school day.
- Core: `link_family_account` (0075) and the student link (0077) take the email from the sign-in token without checking that the provider confirmed it (`email_confirmed_at`), as staff (0143) and trustee (0171) links do. Harden both the same way.
- Governance: the trustees import kind (`board_members`) has no oath date column, and the district's own training list has no import kind; add both (a sign-in email stays a Manager's entry, not an import).
- Governance: monitoring a named source automatically (a feed or a page), each hit landing as a recorded change that still needs a person to verify it; policy checks against other policies, the org chart and actual practice; a district's own added sources; an import kind for past changes.
- Governance: the AI agent from the directive (drafted briefings and agenda text behind `ai_check`, autonomy levels, provider settings); reminders and escalation to departments for items not ready; a printable meeting briefing; a district-set time for the morning notice.
- Governance: the trustee's conflict-of-interest affidavit and the public forum (Gov't Code §551.006) in the trustee portal; trustee training required by the Education Code (read and verify first); printing a packet.
- Other stacks' first-load CSS. Governance's styles (`app/gov.css`) and the IT inventory's (`app/it.css`, 2026-12-09) now load with their screens; move the next stack's out before the first-load files reach the 150 KB budget again.
- Public Information, Release (0371): read Gov't Code ch. 552 subch. C and enter each exception as a baseline rule with counsel, so the software can offer more than education records; a letter with a partial release that names what was withheld; paper copies and payment.
- Public Information, Release (0371): marks on a turned page on the phone; reading the words in a scanned page (Tesseract is already served) so details can be suggested there; a redacted copy a screen reader can read; a file that is not a PDF; the district's own people's names among the suggestions (`ai_names_in_text` is for the service only).
- Public Information: a public library of released records, and an import kind for the reasons counsel enters.
- Public Information: an import kind for past requests (a district's log from before the stack), each marked as entered late.
- Public Information: `demo_public_information.sql` writes sample requests directly; when intake can carry a past received time without a late-entry reason for seeds, load them through `pir_intake`.
- Public Information: read the enrolled text of H.B. 4219, H.B. 4214 and H.B. 4310 (89th Leg.) and give each rule an effective date per subsection; read the Attorney General's cost rules and the 2026 handbook; have a Texas school attorney review every reading (decision P8).
- Public Information: count the dates for contracting information held by a contractor (§552.371), a catastrophe suspension (§552.2325), records returned by a temporary custodian (§552.233(d)) and personnel-time limits (§552.275); track the yearly notice of addresses to the Attorney General (§552.234(e)).
- Public Information: offer the postmark date (`pir_postmark_received`, §552.301(a-1)) on the intake form; attach the letter sent to each recorded step.
- Governance: a trustee's own right of access (Gov't Code §§552.401–552.407, added 2025) is not a public information request; give it a place in the trustee portal.
- Public Information: let a department attach the records it found to its certification (arrives with discovery and review); an import kind for standing "where to look" notes per department.
- Public Information: each stack registers a `records_search` provider for its own records (work orders, purchase orders, contracts, agendas and the rest); today only the titles of filed documents are searched from Discovery.
- Public Information: prove the Microsoft 365 connector against a live tenant in a pilot (permissions, `$search` under Mail.ReadBasic.All, the region for file search, paging past 1,000); then the Google Workspace connector (decision P4).
- Public Information: scheduled connector health checks and a notification topic when one fails; an import kind for the places a person searches (`pir_sources`); search inside the contents of filed documents.
- Public Information: run the drafting service against a real local model and measure it on sample requests; a district's own flag words (`pir_review_cues` is the software's starter list); deciding many found items at once; applying a decision to an item's copies.
- Public Information: a simulated search made before a connector was pointed at a live tenant still shows as that source's search on a sample request; tie a search to the connection it ran on.
- Core: show a stack's own link on a task assignment, so a records search in Core's task list opens Department work.
- Core: screens that still read tables directly (184 relations across the page files) should read server functions, as Student Records and Elevate do, so a screen and its read rule cannot drift apart.
- Core: the first-load budget went to 152 KB for the Planning and Funding entry in the manifest (2026-12-11, owner to confirm). Move Energy's list and tile styles out of `app/styles.css` (about 1.2 KB; `.exc` is also used by the ledger screen and `.tiles` by the network map, so they need a shared home or their own copies) to get back under 151.
- Core: the first-load budget went to 153 KB for the Transportation entry in the manifest (2026-12-13, owner to confirm). The same move of Energy's styles gets back under 152; the manifest's menus could also load with the stack instead of with the first page.
- Core: the first-load budget went to 154 KB for Cleanliness on the Work Order Stack's menu (2026-12-17, owner to confirm; the total stood 10 bytes under 153 KB). The same two moves get it back.
- Planning and Funding: put Educ. Code 11.251 to 11.253 into the legal baseline by the knowledge base's procedure and take them off the known-gaps list (decision P9); read ESEA 1112 to 1118 and 2 CFR part 200 word for word from the official sources before grants and compliance (decision P8); name the retention series (decision P7).
- Planning and Funding: a `menuRoles` function so a principal's menu shows only what a campus uses; state compensatory education documentation; translation of a public plan; ready lists for programs other than Title I, Part A; moving files in from an older evidence system.
- Planning and Funding (0842), left for later: tying one purchase or one entry on a shared account to a strategy, which would need a mark on the requisition.
- Grants (0357), left for later: entries for indirect cost (the rate is stored, and the request worksheet says it is not included); ranking campuses for allocations; closeout checks against spending; the grant office confirms the use of the account code's year digit for an award year.

## Stack candidates (owner asked 2026-12-12: what else replaces a recurring subscription)
One line each; none is built or promised. Each becomes a work order only when the owner opens one.
- Child Nutrition: meal applications and eligibility, point of sale, menus and production records, inventory and commodity orders, claims. Federal and state rules read first.
- Safety and Security (built: plans, drills, doors, audits, threat team records, reunification, 0260 to 0287): visitor sign-in and an anonymous tip line are not built.
- Safety on the phone: the door register, who may walk the doors, past weeks and a missed week's reason, the twice-yearly maintenance check, and a problem sent to Maintenance again or marked not a deficiency are on the website only.
- Substitute and absence management as its own surface: the sub pool, job offers by text, fill rates (parts exist in Human Resource and Employee).
- Online registration and annual updates into Student Records, using Core's forms where they fit (0376).
- Special programs casework: referrals, ARD and 504 meeting records, service logs, progress reports, intervention (MTSS) plans. Highly restricted data; needs counsel.
- Network (0786): nothing asks a real district's devices whether they are up. A poller beside the collector (ping and SNMP every few minutes, writing `net_nodes`, `net_links`, `net_ups` and `net_events` through its own function) would make health, alerts and uptime true; mind the free plan's disk. Uplinks between two devices found in the same first scan aren't drawn until a later scan; network gear has no purchase date to type in, so discovered gear isn't in the replacement plan.
- Check-out: a signed agreement by the student and a parent before a device goes home (Core › Signatures is built; the wording is counsel's) (0378).
- Check-out: family fees for lost and damaged items. `technology.item.lost` and `.damaged` carry the proposed amount; what a district may charge, waive or hold needs counsel first (0378).
- Check-out: a read-only feed of last sign-in and health from the district's device management service, matched by serial number; and locking a lost device stays in that service (0378).
- Check-out: items lent to staff, and moving a tag to another campus from the count screen (today on Equipment, or by sheet) (0378).
- Check-out: the state allotment balance and orders for instructional materials; read the State's rules first (0378).
- Library: a catalog to search, the Board's approval of new titles, a parent's limits on titles, and challenges. Titles can be lent from Check-out, which is not a library catalog; counsel first (0378).
- Facility condition and capital planning: condition assessments, deficiencies, life-cycle costs, bond program planning feeding Project Management.
- Notices (0812 to 0815), left for later: emailing a ticket itself to its holder; telling a coach, not only the family, that a form runs out; telling a family when their child is taken off every bus; the requestor's emails in Spanish.
- Athletics and activities: game schedules, officials, gate receipts into activity funds, injuries and return to play (rosters and physicals on file are built, 0374).
- Fine arts and clubs: member lists, the parent's consent (wording from counsel), and instruments and uniforms in and out.
- Fees and payments: a family wallet for fees, fines, meals and tickets (needs a payment processor and an owning entity).
- Records management: retention schedules, disposition approvals and the destruction log, on the Texas records knowledge base.
- Policy and contract library: adopted policies with versions and attestations (principle 5), contracts with renewal dates.
- Assessment data and early warning: local assessment results, state results as files, attendance and grades into one early-warning view.
- Training (0834, 0835), left for later: the list of trainings Texas requires, who takes each and how often, waits on counsel; whether a session's hours count toward renewing a certificate, and sending them there; a reminder the day before a session; asking for a sub from the session; course files from other systems.
- Walkthrough forms (0833), left for later: counsel on how long an answered form is kept and whether it is part of the appraisal record; choosing a form when a visit is first written down on the website (it is chosen on the visit's page).
- Class work and grades (0830 to 0832), left for later: moving many dates at once on a master course's drafts; a set of grading categories by campus or grade level (the district has one set).
- Volunteer and visitor management: applications, approvals, hours.
- Before and after school care: enrollment, attendance, billing.
- The district website and mass notification (Communications sends; it does not host a site).
- Transportation assistant and records (0248), left for later: more questions (a driver's runs, a trip's bus);
  filing a route under SD3500-06 when a version supersedes it; a written period for GPS readings under GR1000-50 (the
  district's). From the phase 11 review: the bus-out answer leaves out a trip already under way; the spoken times use
  a 24-hour clock; the No-signal sentence does not say the readings are simulated; the stop answer's per-run counts
  read as adding up to more than the total (say "rides" per run); the back-fill dates records by UTC where the trigger
  uses the district's time zone; an assignment entered with a future end date is filed at once, and a completed
  trip's return date edited later is not refiled; the Records kept tab's "Filed" column could read "Classified";
  `tr_records_kept()` returns nothing rather than a refusal for a driver; tests for a direct ask with another
  district's stop id and for a sandbox copy by a returning visitor.
- Transportation State reports (0247), left for later: hazardous-area miles and the ten percent limit; regular and
  special miles split per vehicle rather than suggested from route descriptions; a district's own rounding where the
  State's system rounds; the first-load budget has 10 bytes left after the State reports menu entry (two comments in
  `app/app.js` were shortened to make room). The share-log check in `stacks/transportation/tests/special.test.sql`
  orders `sensitive_access_log` by its uuid id, which is random; `reports.test.sql` compares against the ids from
  before instead, and special's check should do the same. From the phase 10 review: field trips taken over
  the summer count as route-related miles, since trips are read by school year and the odometer by its window; setting
  a vehicle's type or program, recording or removing a count, removing a waiver day and saving bus passes write no audit
  line or set-by; the demo marks its buses Regular as confirmed; the fleet table counts suggested types as settled; the
  to-do title has no year; bus passes and mileage entries can be replaced but not deleted. The worksheet reads a
  district of about 200 routes in about 2 seconds, most of it the per-route rider checks.
- Where backups go (0725): SFTP and SharePoint document libraries as further kinds of place; stored files above 40 MB in a
  district backup (stream them, or one file per bucket); a signed backup-computer installer for Windows; drop 0289's
  backup_storage tables and its two old functions once every server has 0725; iPhone notification when a place's copy fails.
- Backups and MFA (0288, 0289): passkeys as a second factor once Supabase Auth offers them; Storage files (documents, photos) in the full copy (the district export has its own folder since 0725); a consistent snapshot for the district export; a people list the iPhone app can use to start an MFA reset; L6 step-up (fresh code on every `system.%` action, 20-minute sessions) from CLAUDE.md's authority table, using `_mfa_fresh`; a click-through list behind the MFA counts on Core › Security.
- Nightly full copy (2026-12-21): the hosted project's address is written into eight migrations' scheduled jobs and
  functions (`agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/...`), so a restore onto a new project has to rewrite it
  (docs/runbooks/restore-full-backup.md, step 3); read it from one setting instead. A database role for the copy that
  can only read, in place of the `postgres` login in `BACKUP_DB_URL`. A real-project restore drill that runs by itself
  (today the nightly drill checks the sealed copy, and a person restores into a new project each quarter).
- Downloads (0368, 0375): a district's own choice of which cleared screens may be downloaded.
- Reporting copy (0368): a way in for a reporting tool (docs/reporting-copy.md says what it must hold to); compare with last year on each view.
- Capital assets (0369): what the State's accounting guide and GASB ask (V-10 not supplied): the entry for a disposal, depreciation from earlier years, and which
  statements each entry belongs in. A count of a whole campus from one list.
- Old checks (0370): letters to owners and the State's report file, once counsel confirms Texas Property Code chapters 72 to 76.
- Rentals (0783): a cancellation schedule the district publishes, so the refund amount is worked out instead of typed.
- Purchasing with lines (0379): an order across two funds; lines for a construction project's requisition and for a scanned quote; picking a stocked item for a line; restock orders billed in parts; sharing freight or a discount over lines; cancelling a whole order.
- Accounts Payable: an order with one amount leaves what was not billed set aside when its invoice is paid for less (`release_payment_run`, 0003). Orders with lines let it go. Decide whether the old kind should too.
- Goal dashboards (0380 to 0384), left for later: setting many targets from a file; payments corrected, beside days to
  pay; meals served, once a food service stack exists; a person choosing to share a number with their supervisor; a
  first-month set of learning goals for new hires; the same page as a one-page report for the Board; a short question
  each month on whether the page helps or adds stress.
- Office files (0606 to 0610), left for later: a Roth 457(b) on the W-2 (box 12 EE needs a record the file does not make); one paycheck split between
  accounts; TRS's adjustment records (25, 45, 27), a break in a new member's first 90 days, school nutrition's method and a surcharge shared with another
  district; copies of W-2s and 1099s for the people themselves; a bank's reply file (returns and changes).
- Office at size (0600 to 0610), left for later: Grants takes 5 seconds and Year end 4 at 6,000 accounts; the phone's order and budget lists are built whole
  on the server before they are cut to 200; the phone's adjustment form still lists everyone paid.
- Accounts Payable: the demo's payables differ from its approved invoices by $33,793.81 at month end; cause not looked into (main has it too).
- Everyday grading (0590 to 0593), left for later: a step that waits for more than one thing; choosing students by a rule (below 70% on the check); counsel on points off for lateness, on recordings and people who can't hear them, and on how long recordings and drawings are kept; a drawing in a printed or downloaded copy of the work; App Store privacy answers for audio before the app is offered outside TestFlight.
- District tests and master courses (0680, 0681), left for later: a question in two parts; a different form of the test for each class; comparing two tests or two years; a printed test with an answer sheet; giving a test to one named class instead of a whole campus; showing the teacher the district's version beside their own before they take it back; a master course that starts from another master; counsel on the size of a hidden group and on how long common test results are kept.
- Group work and Falling behind (0684, 0685), left for later: counsel on the notice for the last day class work was opened, and on other children's work in a student's record; a set of groups kept for a class instead of taken from an earlier assignment; each student's own note to the teacher about the group's work; the leader's list for a whole large campus at once.
- Bank files (0613): the record of what each file held (number_file_items) keeps the live ids, so in a visitor's practice copy a second file does not know what an older sample file held. Sample files only.
- ~~Timed jobs that go through every district did nothing (found Dec 24).~~ Done: 0808 and 0816. All twelve run in each district, a failure in one does not stop the next, and docs/timed-jobs.md says what each sends.
- Communications (0816 to 0818), left off on purpose: texts to families (counsel question C-01, an outside account and money); recorded or spoken calls (the same); iPhone alerts while the app is closed (needs the owner's push keys); more than 300 emails a day (a paid email plan, then raise `email_daily_limit`). Left for later: a place or time filled in as an alert is sent; an alert held for a person's quiet hours by text (0146 still waits); bounces reported back by the mail service, so Sent can become Not sent; an off switch for each of the four lists that have none (docs/timed-jobs.md); names in a delivery report for someone who may open the student's record.
- Payroll: days docked while someone was on a salary stay open after they move to hourly pay (0612); nothing says so. Decide whether the last salaried check takes them or a person settles it.
- Benefits and the 1095-C (0617, 0618), left for later: spreading a year's premium over fewer checks for people paid ten months; files to an insurance carrier; measuring hours over a period for people whose hours vary; the W-2 pay method for the 1095-C; taking deductions on 24 of 26 checks.
- Vendors (0619, 0620), left for later: a vendor sending its own new price list for Purchasing to accept; a vendor saying an order is on its way; sending the order itself to the vendor's system (cXML OrderRequest; 0805 sends a link by email); a column for each vendor's order contact on the Vendors import sheet; the vendor pressing that it got the order; a quote asked for and answered on the vendor's page; one trip to a vendor's website with a real vendor.
- Deleting a visitor's demo copy (found Dec 24): 7 seconds locally and up to 2 minutes on the small live server, because each of the copy's 97 people and 587 events is looked for in every table that points at one, and most of those columns have no index. Deleting table by table would take most of it away. Nothing more is planned here: one shared demo is to replace the copies (Thomas, Dec 24).
- The live database (412 MB on Dec 24, plan limit 500): 86 MB for the shared demo and empty tables, about 8 MB for each visitor's copy, 62 MB for Postgres's own lists, 83 MB for the log of timed jobs until 0721.
- Notices for people (0808 to 0811), left for later: texts to substitutes (the path is there, no provider is set); the sub office told when everyone who can take a job has it and nobody has accepted; a list of past due training on My team, behind the supervisor's weekly notice; a trustee's phone notice in the iPhone app (the website's browser has it); notices sent to the iPhone itself while the app is closed (it shows them in My notices when opened).
