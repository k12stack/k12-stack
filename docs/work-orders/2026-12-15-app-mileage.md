# Work order: mileage the iPhone app tracks

Opened 2026-12-15 at the owner's direction. His words:

> Each user should be able to have an option to track mileage. The location on their phone should be sharable with
> the app and they should have their home set to a location so the system knows when they leave their home or base.
> At the end of each day to-do card should pop up to approve daily mileage if any is tracked for that day.

One pull request. Nothing merges, reaches a database or goes to TestFlight without the owner's word.

## How it is met inside K12 Stack's rules

Mileage is already claimed through Finance's travel module (0133): an expense report with Mileage lines at the
district's `travel_mileage_rate`, approved by the traveler's supervisor or Accounts Payable, which then creates the
reimbursement invoice. The phone builds on that and adds no new approval path.

- **The person's choice.** Tracking is off until the person turns it on in the app's Settings. They set their own
  home and base by standing there and tapping "Use where I am now". Turning it off stops the measuring; "Delete my
  trips", signing out or changing district deletes everything mileage kept on the phone.
- **The route stays on the phone.** The phone measures each drive (start, end, miles, and whether it began or ended
  at home or base). Readings are used to grow the open trip and then thrown away; no route is kept. The trips are in
  one file in the app's own storage, protected by the phone's passcode and left out of backups. Approved days are
  dropped after 45 days.
- **No outside service sees a place or a trip.** The owner's rule (Dec 15): personal information going out is filtered.
  Home, base and trips are personal information, so the mileage code calls no outside service at all: no map is
  drawn (a map would fetch Apple's tiles around the person's home), no address lookup, no network of its own.
  `app/tests/ios.test.mjs` fails if any of that is added. The only thing sent is the approved day's date, miles and
  description, to the district's own K12 Stack server.
- **The end-of-day card.** At 5:00 PM (the person can change it), or half an hour after a later trip, a reminder says
  how many trips and miles were tracked, never where. The day also shows on the home screen's "Waiting on you" card,
  and the card opens by itself when the app is opened. The card is the same decision card every to-do uses (0224):
  the checks tick in, then a recommendation with its evidence under (i), then Approve, Hold or Decline.
  - **Approve** sends the day's date, its miles and a short description to `log_tracked_mileage` (0230). The day
    becomes one Mileage line on the person's own draft report for that month, which the server opens the first time.
    Approving the same day again replaces its line until the report is sent.
  - **Hold** keeps the day on the list. Nothing is sent.
  - **Decline** deletes the day's trips from the phone. Nothing is sent.
  - A trip can be marked Personal first. It stays on the phone and is not claimed.
- **Sending the month.** The Mileage screen shows the month's report and sends it to the supervisor with Finance's own
  `submit_expense_report`, after a confirmation. From there it is the web's existing flow.
- **Who sees what.** The phone shows only the person's own trips. On the server, a tracked mileage line is an ordinary
  expense line: the person, the supervisors up their reporting line and Finance staff can read it, as with every
  travel report (0133). Nobody else can, and no location is stored.

## District choices (Settings, owned by the CFO)

| Setting | What it decides | Empty |
|---|---|---|
| `travel_mileage_rate` | Dollars a mile (0133) | Nothing can be claimed |
| `travel_mileage_account` | The account tracked mileage is charged to (0230) | Nothing can be claimed |
| `travel_mileage_counts_commute` | Whether driving straight between home and base counts (0230) | It doesn't count |

Every district starts at the owner's $0.75 a mile (0232, below); the demo district uses it with a demo staff travel
account. A new district never inherits them:
when its settings are copied from the demo's, the account arrives empty and the rate arrives as the $0.75 default
(0230's trigger, changed in 0232), while a demo sandbox copy keeps both.

## For HR, counsel and Finance to confirm before a real district turns it on

- The district's travel policy (DEE(LOCAL)) for the mileage rate, the account, and whether commuting or driving from
  home to a site other than the base counts. The phone leaves out only trips straight between home and base.
- Notice to staff that the app can read location when they turn mileage on, in the district's own words (the app's
  permission text and Settings say it in plain words, and the person can turn it off at any time).
- Whether an approved day needs anything more than the person's approval on the phone before the supervisor's
  approval of the month's report.

## App Store

- The app now declares the location background mode and asks for "Always" location with the reason above.
  App Review looks closely at background location: the review notes should say it is used only for opt-in work
  mileage and show where to turn it on.
- Mileage sends no location. Sharing with a supervisor (part 2) does send the last position to the district's own
  server, so the privacy manifest now declares Precise Location, linked to the person, for app functionality, not
  tracking. The owner answers the App Store privacy label to match when he submits.

## Not yet done

- It has not run on a phone. The trip detection (driving speed, parked for five minutes, two minutes at home or base)
  needs a few real days of driving to tune.
- The day's description is the same for every day ("Driving for work (3 trips, tracked on iPhone)"). The person can't
  edit it on the phone yet; the web's expense report can.

## Part 2 (2026-12-16): the monthly request and the staff map (0232)

The owner's words, Dec 15: "Phone approval of mileage is enough for the employee to sign off and auto submit a
mileage reimbursement request each month. That req will then go through the approval process. Use the default
reimbursement rate of .75 dollaars a mile. It can be changeable in the core settings." And: "My maintenance and
directors and supervisors should be able to see their staffs location on a map for those who have the location
turned on."

### The month's request goes by itself

- Approving a day on the phone is the person's sign-off. On the 3rd of the next month (two days for a late approval of
  the last day), a cron job sends each draft mileage report that has lines for approval (`submit_tracked_mileage_all`,
  6 AM Central). It is logged as sent by itself, with the miles and the amount. A report the supervisor returned is not
  resent: the person fixes it and sends it again, on the phone or the web. The person can still send a draft early.
- The report lands on the traveler's direct supervisor's to-do list (`finance.expense_reports`), with the stack's
  checks on the decision card: whether every day was approved on the phone, whether the rate is the district's
  current one, and any day over 250 miles. Approve, Hold or Return (with a reason), on the phone or the web.
  `decide_expense_report` (0133) checks again that this person may approve it; approval makes the AP invoice.
- `travel_mileage_rate` now starts at $0.75 for every district (it was empty), still changed in Settings by Finance.
  The IRS business standard rate for 2026 is 72.5 cents a mile (IRS newsroom, "IRS sets 2026 business standard mileage
  rate at 72.5 cents per mile"); a reimbursement above it is taxable wages for the part above, so a district paying
  $0.75 should confirm with payroll how the 2.5 cents is reported.

### Sharing location with supervisors, and the map

- **Each person's choice.** A separate switch, "Share my location with my supervisor", in Settings, Location. Off until
  the person turns it on, after a confirmation that names their supervisor and says who else above them can look, the
  work hours, and that it never shows their home. They can turn it off any time; turning it off takes their last
  position back at once. While it is on, the home screen says so on every visit.
- **What is sent.** The phone's position rounded to 4 places (about 11 meters), when it moves 250 meters or every
  15 minutes, never more than every 2 minutes, during the district's work hours only. When the phone is inside the
  person's home (set in Mileage settings, kept on the phone), it sends nothing and takes the last position back. It
  uses the phone's large-move updates, not GPS, unless mileage tracking is measuring a drive.
- **What is kept.** The last position only (the existing `staff_locations` row from 0024, with a new `line_since`
  column for this choice). An hourly job drops it outside work hours, after 12 hours, or when the choice or the
  district's switch is turned off. Technology's own location sharing (0024) is unchanged and separate.
- **Who sees it.** `staff_map` shows a person only to the people above them in their own reporting line
  (`reports_to`), only while they share and only in work hours. Directors and supervisors see their staff;
  nobody else does, students, families and trustees included. Every look is logged with how many were shown.
- **The district's choices (Settings, Human Resources).** `staff_location_sharing` (on), `staff_location_start_hour`
  (7), `staff_location_end_hour` (18), `staff_location_weekends` (off).
- **The map.** Drawn by Apple Maps (MapKit) on the supervisor's phone. Apple receives the map area being viewed so it
  can send the map tiles; no names, and no other service gets a position. Nothing is geocoded.
- **PII.** A position goes to one place, the district's own K12 Stack server, through one call
  (`share_my_location`), and nowhere else. No position goes to an outside AI or other service.

### For HR and counsel to confirm before a real district turns sharing on

- The consent wording on the switch and in the confirmation, and whether the district wants its own notice to staff.
- The work hours, and whether they should follow each person's own schedule instead of one district window.
- Who may look: everyone above the person in their reporting line, or only the direct supervisor.
- Keeping only the last position, dropping it after work hours and after 12 hours, and logging each look.
- Texas law and district policy on employee location data, and any agreement with employee groups.
- Whether a district-owned phone and a personal phone are treated differently.
- That approving each day on the phone counts as the employee's signature on the month's reimbursement request, and
  the taxable part of $0.75 above the IRS rate.

### Not yet done (part 2)

- Not run on a phone. The background large-move updates send less often when the phone is still; the map shows how old
  each position is.
- The new screens are in English only, like the rest of mileage.
