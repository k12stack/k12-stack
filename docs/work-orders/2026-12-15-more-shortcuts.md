# Work order: more Siri shortcuts

Opened 2026-12-15 at the owner's direction: "I need more Siri Shortcuts. Think of anything a user might need to ask
K12stack and add the shortcut." It follows the voice release (`docs/work-orders/2026-12-13-voice.md`). The rules
that bind it are in `docs/design/voice.md`. The database part is `supabase/migrations/0228_more_answers.sql`.

One pull request. Nothing merges, reaches a database, reloads the demo or starts a build without the owner's word.

## What the owner asked for, and where each one is

| The owner's ask | Where it is answered |
|---|---|
| Submit a work order: the device asks maintenance or technology, then walks the person through it | `SubmitWorkOrderIntent`: Siri asks "Is this a maintenance or a technology work order?", then runs that stack's own request (`facilities.request`, or the new `technology.request`), reads it back and sends it after a yes |
| How many requisitions need my approval | `procurement.approvals` |
| How many work orders are in the system: IT asking gets IT work orders, maintenance asking gets maintenance | `facilities.work_orders` and `technology.tickets`. Each is offered only to the department that reads its records, so each hears its own. Someone who reads both (the superintendent) hears both |
| What's our mean time to resolution, for the current school year | `facilities.close_time` (and `technology.close_time` for technology) |
| What's the average time to close a work order | the same two answers |
| How clean are our campuses | `facilities.cleanliness` |
| List my KPIs, from the person's dashboard | `core.measures`, which reads `my_measures()`: the numbers on the person's own Home screen |
| What's waiting on me | already a shortcut (`WaitingOnMeIntent`) |
| What's the average time to pay my contractors | `capital.contractor_pay` |
| Are there any invoices over 40 days old | `finance.old_invoices` (the number of days can be named; 40 when it is not) |

Added beyond the list, because staff ask them as often: **my leave balance** (`people.leave_balance`) and **where my
requests stand** (`core.my_requests`, the person's own work orders and tickets).

## How each number is counted (choices the owner can change)

- **Open work orders**: maintenance work orders not Completed, by status, with how many are past their deadline
  (the `work_order_sla` view's "Breached") and how many were opened this school year.
- **Open technology tickets**: tickets not Resolved or Closed, with how many are past their due time.
- **Mean time to resolution**: the average time from opened to completed of the **corrective** (repair) work orders
  completed this school year. Preventive and inspection work is left out because it is scheduled, not reported.
  The answer also says how many repairs met their deadline. **Average time to close** is the same measure over every
  kind of work order. For technology, it is opened to resolved for tickets resolved this school year.
- **How clean**: the share of custodial walkthroughs (inspection templates in the Custodial category) that passed
  this school year, campus by campus, lowest first, beside the custodial work orders still open. The demo gains a
  weekly custodial walkthrough template and two walkthroughs per campus, one of which fails at Lakeview Middle.
- **Time to pay contractors**: days from the date a pay application was submitted to the date the first payment on
  its invoice was issued, for payments this school year, against the district's prompt-payment days (30 unless set).
  It also counts pay applications still waiting for payment and how long the oldest has waited.
- **Old invoices**: unpaid invoices whose invoice date is more than 40 days ago. Amounts are private: Siri says how
  many and keeps the total on the card unless the person turned on "Say amounts aloud".
- **Requisitions waiting for my approval**: the to-dos `needs_me()` already shows the person, which follow the same
  rule the Approve button runs. Private, like old invoices.
- **The school year** is the one that covers today (`calendar_year_for`). With none, nothing is counted and the
  answer says so.

## Siri's limit of ten

Apple allows an app at most ten App Shortcuts (phrases Siri knows without setup); an eleventh fails the build. The
app now has nine:

1. Ask K12 Stack (any sentence)
2. **Ask a question** (new): one shortcut whose parameter is the question, so "How many requisitions need my
   approval in K12 Stack", "What's our mean time to resolution in K12 Stack" and the rest each work in one breath.
   Check stock and Check a budget account moved in here.
3. **Submit a work order** (new): takes the place of "Report a problem", whose phrases it keeps
4. What is waiting on me
5. My room is too cold
6. My room is too hot
7. Request time off
8. Start a purchase request
9. Directions to my next work order

One place is kept free. Check stock, Check a budget account and Report a problem are still actions in the Shortcuts
app, and "Ask K12 Stack" still places any of these questions said in the person's own words.

## Apple Intelligence without shortcuts

The owner asked whether an API lets Apple Intelligence reach K12 Stack so the shortcuts are not needed. From
Apple's developer documentation (read 2026-12-15):

- Apple's **Siri AI developer preview** lets Siri take free-form requests to an app through "tool" intents and app
  entities, without a fixed phrase. It needs iOS 27.3 on an Apple Intelligence device in a supported region, and it
  runs only in Xcode development builds and internal TestFlight: external TestFlight and the App Store ignore it. A
  request in the background must still name the app.
- Apple's documentation also says that adding any tool intent makes the app's App Shortcuts unavailable to Siri
  (they stay in Spotlight and on the Action button). So it replaces these phrases rather than adding to them.
- It needs Xcode 27.3. The hosted Macs this repository builds on have 27.1 today.

So: not for the district's phones yet. It is a good follow-up for the owner's own phone on internal TestFlight once
the build machines have Xcode 27.3, and these shortcuts keep working until then.

## What was and was not tested

- `core/tests/more_answers_demo.test.sql`: every answer on the whole demo district, as demo people of each role,
  each count held to the same count made directly from the records, each one refused to the people who do not read
  its records, every one in a read-only transaction, and a technology problem reported and sent as a teacher.
- `TopicsTests` (K12StackCore): the owner's sentences placed on the right answer for maintenance, technology and
  the superintendent, and each question answered only by what the person is offered.
- `app/tests/ios.test.mjs`: at most ten App Shortcuts, every phrase names the app, and the work order asks which
  kind first.
- Not yet tried by voice on a phone. That needs the merge, the migration and demo reload, and a new TestFlight build.
