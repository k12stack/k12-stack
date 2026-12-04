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

## Data
Not built yet: CM-02 adds `comm_messages`, `comm_audiences`, `comm_deliveries`.

## Events
Publishes `communications.message.sent`, `communications.delivery.failed` (CM-03).

## Settings
Category `Communications` (CM-03).

## Tests
`stacks/communications/tests/`.
