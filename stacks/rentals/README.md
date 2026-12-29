# Facility Rentals
Department: Facility Rentals (community use). Ported from FacilityLink. Board policy GKD (LOCAL), nonschool use of facilities.

## How a booking moves
Renter registers → staff verify the organization (insurance, rate class) → renter requests a date or a series → staff approve or deny with a reason → Facilities gets setup work with the heating and cooling times on it → staff record payment → after the event, staff close it out and Finance approves what goes back.

## Renters
Outside groups sign up with Supabase Auth and call `register_renter`. They get a renter account, not a staff record, so no staff data is visible to them. They see their own organization, its bookings, payments and comments, the venue list and equipment catalog, and other bookings only as busy times (`venue_availability`). Organizations start Pending; nothing is approved until staff verify them.

## Game tickets
0280. Handing out tickets can take an email. When an event moves, is cancelled or is on again, each address with a ticket that still works gets one email (0813, `rental_ticket_notices_on`).

## Checks on every requested date
| Check | Rule |
|---|---|
| Notice | At least `rental_min_notice_days` (7) ahead; staff may book any time |
| Capacity | Attendance at or under the venue's capacity |
| Length | 16 hours at most per booking |
| District use first | No overlap with a blackout (testing days, school events) for that venue, campus or the district |
| No double booking | No overlap with an approved booking; enforced in the database (exclusion constraint) |
| Layout and equipment | From `settings.rental_layouts` and `rental_equipment` |

A series (weekly, every two weeks, monthly, up to 52) creates the dates that pass and reports the rest with the reason.

## Approval and money
- **Approve** (Specialist+): organization Verified, insurance current through the event date, and the date still clear.
- **Quote** (`rental_quote`, same formula everywhere): hourly rate by rate class (District partner, Nonprofit, Commercial) × hours + equipment + layout (tables $3, chairs $0.50) + custodial (event hours + 1) + deposit. FacilityLink's rates are the defaults; set your own per venue.
- **Waivers** (Director+): fees only, never the deposit, and only with a stated public purpose (Tex. Const. art. III, sec. 52).
- **Payments** (rentals staff): check, ACH, cash, purchase order or a card through a payment processor. Only a reference is stored; anything that looks like a card number is refused.
- **Close-out** (`close_out_rental`, 0373; Requests, To close out): how the space was left, extra hours at the booking's own rate, and damage, which is described. What is left of what the renter paid is proposed to Finance, and anything over it stays owed. Rentals never pays.

## Hand-offs
| Publishes | Who acts |
|---|---|
| `rentals.reservation.approved` | Facilities opens Low-priority "Event setup" work due an hour before, with the heating and cooling times for the venue's zone, an hour before to the end, in its words (0783). Someone sets them by hand. `hvac_schedule` keeps the same times for a building system; nothing reads it yet |
| `rentals.reservation.cancelled` | Facilities cancels the HVAC run and closes the setup work |
| `rentals.payment.received` | Finance posts rental revenue to `settings.rental_revenue_account` |
| `rentals.reservation.completed` | Finance drafts the deposit's return, or a credit, for a second person, and bills what is still owed. Its answer comes back as `finance.rental_refund.decided` |
| `rentals.reservation.refund_due` | A booking that was paid and then cancelled: Finance drafts what Rentals proposed, and a second person decides it (0783) |
| `rentals.reservation.requested` / `.denied`, `rentals.org.registered` / `.verified` | Trace and notices |

## Emails to the renter (0804)
| When | What it says |
|---|---|
| A request comes in (one email for a whole series) | Every date taken, the place, the estimated total, and that it isn't approved yet |
| Approved | The date, the place, what is due and by when |
| Turned down, or cancelled | The date and place, and the reason. Cancelled after paying: that the district still decides what goes back |
| A balance is due | Once, `rental_balance_days` (7) before the event, one email for all of a renter's bookings (`_daily_rental_notices`) |
| Closed out | The final amount and what is still owed. When money goes back, the email waits for Accounts Payable's yes, and gives that amount |

It goes to the person who asked, then to the organization's contact. `rental_notices` holds one row a notice, so none goes twice; staff read on Requests and To close out that it went, or that no address is on file (`rental_told_list`). Nothing goes for a date already past, except the closing out. `rental_notices_on` turns them all off.

## Changing a blackout, and money on a cancelled booking (0783)
- `change_blackout(id, first, last, reason, campus)` and `remove_blackout(id)`: whole days on the district's own clock, for whoever may save one. A blackout for one venue stays with it. A running blackout stays on the Calendar, on each day it covers.
- `propose_cancel_refund(id, amount, reason)`: Rentals staff say how much of what was paid goes back. What is kept becomes the booking's final amount. Nothing is posted until Accounts Payable approves, and whoever proposed it can't. What was billed and never paid stays open in Receivables for Finance to settle, as before.
- Not built: a published cancellation schedule (so many days ahead, so much back). Staff type the amount.

## Not ported from FacilityLink
The browser-side AI chat and "revenue intelligence", the demo calendar and the role picker (anyone could choose "admin"). Screens come with step 5. Sending HVAC times to WebCTRL needs a BACnet or WebCTRL API connector on the district server.

## Client and tests
`stacks/rentals/index.js` (with `parseCSV` and `parseICS` for staff bulk imports). Tests: `stacks/rentals/tests/rentals.test.sql`, `stacks/rentals/tests/rental_notices.test.sql`, `stacks/tests/rentals.test.mjs`.
