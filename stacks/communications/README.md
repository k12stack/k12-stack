# Communications

The Communications Stack (`communications`), live since 0148. Work order
`docs/work-orders/2026-12-03-money-and-people-loop.md`, Phase B.

## Rules
- Two layers. Core's notification service (`notify()`, CM-01) is what every stack uses to tell one person something.
  This stack sends a message to an **audience** and holds its approvals, delivery report and history.
- The drafter never approves. Texts go only to a number with recorded consent (C-01; until it is supplied, no texts).
- Audiences come from the stack that owns the people (Core for staff, Student Records for guardians) through the Core
  provider registry (decision 0003). This stack never reads a student table.

- Who may (0302): Communications' own staff change any draft and see the names in an audience; a drafter changes their
  own message; everyone else with the draft authority drafts only to people they may send to and sees counts only.
  Alert templates and saved audiences are Communications' own.

- Reaching people (0817). Staff: in the app, by email, and on a phone or browser that turned notices on, by their own choices. Families: by
  email, and on a phone or browser that turned notices on. A message's notice says only that one is waiting and keeps quiet hours. An
  emergency alert shows its own title, waits for no quiet hours, goes out first and is never held by the day's email limit.
- Replies go to `comm_reply_to`. Blank: no reply address, and the email says replies are not read.
- What happened (0817): Sent (it left for the person's mail service, phone or browser), Waiting, or Not sent and why. Never "delivered" or
  "read": neither is known. A family is only "A family member" in the report.
- Send later (0816): it leaves within five minutes of its time. More than a day late, or refused, it is a draft again with the reason, and its
  writer is told. A message to a class is read as its writer's class, so it also arrives when someone else approves it or the timer sends it.
- Languages: a second person approves a version after reading both texts side by side. An alert carries its Spanish and is approved with it.
- Who it goes to is picked from a list the server makes (0818). A student is found by name only by someone who may see that campus's students.
- Numbers (0817): a phone number typed without dashes stays. Social Security, card and account numbers are masked.
- Off: texts and calls (C-01), iPhone alerts while the app is closed (push keys).

## Data (0147, 0148)
`comm_messages`, `comm_message_versions` (one per language), `comm_deliveries`, `comm_audiences`, `alert_templates`.
Guardians' language lives in Student Records (`guardians.language`).

## Functions
`draft_message`, `submit_message`, `approve_message`, `cancel_message`, `save_message_version`,
`approve_message_version`, `preview_audience`, `save_comm_audience`, `save_alert_template`, `approve_alert_template`,
`send_alert`, `comm_overview`, `my_family_messages`, `comm_choices`, `comm_messages_board`, `comm_message_report`,
`remove_comm_audience`. Timer: `comm_send_due` (docs/timed-jobs.md). Import kinds `comm_audiences`, `alert_templates`.

## Events
Publishes `communications.message.sent`, `communications.delivery.failed`.

## Settings
Category `Communications`: `comm_approval_over`, `comm_alert_senders`, `comm_languages`, `comm_reply_to`.

## Tests
`stacks/communications/tests/`, `core/tests/message_access_demo.test.sql` (who may, 0302), `core/tests/timed_jobs.test.sql`
(every timer, two districts), `supabase/functions/_shared/mail.test.mjs` (what the sender decides).
