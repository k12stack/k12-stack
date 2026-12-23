# Communications

The Communications Stack (`communications`, coming soon until CM-06). Work order
`docs/work-orders/2026-12-03-money-and-people-loop.md`, Phase B.

## Rules
- Two layers. Core's notification service (`notify()`, CM-01) is what every stack uses to tell one person something.
  This stack sends a message to an **audience** and holds its approvals, delivery report and history.
- The drafter never approves. Texts go only to a number with recorded consent (C-01; until it is supplied, email and
  in-app only).
- Audiences come from the stack that owns the people (Core for staff, Student Records for guardians) through the Core
  provider registry (decision 0003). This stack never reads a student table.

- Who may (0302): Communications' own staff change any draft and see the names in an audience; a drafter changes their
  own message; everyone else with the draft authority drafts only to people they may send to and sees counts only.
  Alert templates and saved audiences are Communications' own.
- Families (0303, the owner's "Limit to their campus or department"): Communications reaches every family. A principal
  or assistant principal, the chief over a campus and the Director of Campus Services reach their own campus's families,
  classes and students. Transportation's Managers and above (and the chief over it) reach bus riders' families
  (`guardians_riders`: every route, or one), and one rider's. Student Services' (and a case's own team) reach the family
  of a student with an open special program case. A teacher reaches their class's families. Other departments reach no
  families; they ask Communications. Checked at draft, count, send or schedule, approval, and again at a scheduled
  send's time. The New message form (website and phone) offers only these, from `comm_audience_choices`.
- Staff (0303, the owner's "Limit staff too"): Communications reaches all staff, any department's and any campus's. A
  department's Managers and above reach their department's staff (and a department under it); a principal or assistant
  principal their own campus's; the Director of Campus Services every campus's; a chief the departments and campuses
  they are over. Human Resources' Managers and its chief reach all staff and any campus's or department's (the owner's
  "Let HR reach all staff"; a row in the approver list a district can remove; large messages still wait for
  Communications). Nobody else has a staff audience; they ask Communications. Same checks and form as families. Emergency
  alerts are unchanged. A campus's staff is found by its key (`RBE`) or its org unit (`campus_rbe`).

## Data (0147, 0148)
`comm_messages`, `comm_message_versions` (one per language), `comm_deliveries`, `comm_audiences`, `alert_templates`.
Guardians' language lives in Student Records (`guardians.language`). Bus riders come from Transportation's
`transportation.riders` audience provider (0303).

## Functions
`draft_message`, `submit_message`, `approve_message`, `cancel_message`, `save_message_version`,
`approve_message_version`, `preview_audience`, `save_comm_audience`, `save_alert_template`, `approve_alert_template`,
`send_alert`, `comm_overview`, `comm_audience_choices`, `my_family_messages`. Import kinds `comm_audiences`, `alert_templates`.

## Events
Publishes `communications.message.sent`, `communications.delivery.failed`.

## Settings
Category `Communications`: `comm_approval_over`, `comm_alert_senders`, `comm_languages`.

## Tests
`stacks/communications/tests/`, `core/tests/message_access_demo.test.sql` (who may, 0302),
`core/tests/family_message_reach_demo.test.sql` (whose families, 0303), `core/tests/staff_message_reach_demo.test.sql` (whose staff, 0303).
