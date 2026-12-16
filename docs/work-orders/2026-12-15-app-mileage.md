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

The demo district uses a made-up $0.70 a mile and a demo staff travel account. A new district never inherits them:
when its settings are copied from the demo's, the rate and the account arrive empty (0230's trigger), while a demo
sandbox copy keeps them.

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
- No location is sent to the developer or the district, so the App Store privacy label does not change for location.
  The owner should confirm the label when he submits.

## Not yet done

- It has not run on a phone. The trip detection (driving speed, parked for five minutes, two minutes at home or base)
  needs a few real days of driving to tune.
- The day's description is the same for every day ("Driving for work (3 trips, tracked on iPhone)"). The person can't
  edit it on the phone yet; the web's expense report can.
