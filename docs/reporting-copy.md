# The reporting copy (0368)

Ten read-only views in the database schema `reporting`, for a reporting tool the district already owns. They hold counts and amounts by
campus, month and department. They are live: each reads today's records when it is asked. Every view is empty until the System Architect
turns on `reporting_copy_on`, in Settings or on Core › Backups.

| View | One row for each |
|---|---|
| `work_orders_by_month` | campus, month, priority and state, with the average days to finish |
| `students_by_campus` | campus and grade: students enrolled today |
| `attendance_by_month` | campus, month and kind of mark |
| `staff_by_department` | department: people working in it today |
| `spending_by_month` | month, fund, function and object. Pay and benefits are one line for the whole district |
| `purchase_orders_by_month` | month, department and state |
| `utilities_by_month` | month and kind of utility |
| `technology_tickets_by_month` | campus, month, kind and priority |
| `rentals_by_month` | campus, month and state |
| `capital_projects` | project number, phase, campus, dates, budget and spending |

## What keeps people out of it
- No name, id, address or note is in any view, and no words that a person typed.
- A count of students or staff under `reporting_small_group` (10, never under 5) is blank, with `hidden` true. Where one small grade could
  be worked out from the campus's total, more of its grades are hidden. A month of attendance is hidden whole.
- Each view reads one district, behind the district's wall. No signed-in person, visitor or server key may read the views. The
  Superintendent, the CTO and the Director of IT see up to 100 rows of each on Core › Backups.

What it doesn't stop: someone who reads the views every day can see a count go up by one. A tool that keeps old answers should be the
district's own.

## Before anything outside may read it
No key, account or address is made here. Whoever builds one has to hold to this:

1. **Never give out a database account on a server that more than one district shares.** The district is chosen by a session setting
   (`k12.org`), and anyone with a database account can change their own. On a district's own server there is one district, so an account
   that may read only the `reporting` schema is safe there.
2. On a shared server, answer through a server function that sets the district from the key, and never from what the caller sends.
3. Grant only `usage` on the schema, `select` on the views, and `execute` on `_reporting_on()`, `_reporting_least()` and
   `_reporting_ticket_kind(text)`.
4. The setting stays the switch: off means empty for everyone.

A new view goes through the same review, and `core/tests/downloads_and_copies_demo.test.sql` tries to get a name out of each one.
