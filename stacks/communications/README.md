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

## Data (0147, 0148)
`comm_messages`, `comm_message_versions` (one per language), `comm_deliveries`, `comm_audiences`, `alert_templates`.
Guardians' language lives in Student Records (`guardians.language`).

## Functions
`draft_message`, `submit_message`, `approve_message`, `cancel_message`, `save_message_version`,
`approve_message_version`, `preview_audience`, `save_comm_audience`, `save_alert_template`, `approve_alert_template`,
`send_alert`, `comm_overview`, `my_family_messages`. Import kinds `comm_audiences`, `alert_templates`.

## Events
Publishes `communications.message.sent`, `communications.delivery.failed`.

## Settings
Category `Communications`: `comm_approval_over`, `comm_alert_senders`, `comm_languages`.

## Tests
`stacks/communications/tests/`, `core/tests/message_access_demo.test.sql` (who may, 0302).
