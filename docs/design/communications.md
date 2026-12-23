# Notifications and the Communications Stack (Wave 1, Phase B)

Work order `docs/work-orders/2026-12-03-money-and-people-loop.md`.

## CM-01 Core notification service (0146)

- `notify(person, topic, data, trace)`: server functions only. Renders the district's template for the topic, writes
  the in-app row, and queues email (`_queue_email`, 0053) or a text (`sms_outbox`, 0062) by the person's choices.
- Topics are code (`notification_topics`, global): `core.notice`, `core.report_due`, `people.credential_expiring`,
  `payroll.pay_stub`. A **required** topic always reaches the in-app inbox; opting out turns off only email and text.
- Templates are the district's (`notification_templates`), seeded from each topic's default wording.
- Choices are the person's (`notification_prefs`, `save_notification_prefs`): channels per topic, quiet hours, and a
  mobile number with consent. A text goes only with consent and waits out quiet hours; email and the in-app row never
  wait. Texts are not sent until a district connects its texting provider; CM-03's texting rules need C-01.
- Sensitive numbers are masked to the last four before anything is written or queued (`_mask_numbers`, G4).
- The bell in every stack's top bar shows the unread count and opens "My notifications" and "My notification
  choices" (`app/notifications.js`).
- The senders now require the shared secret (docs/security.md › Edge Functions, owner step there).

## CM-02 to CM-06 the Communications Stack (0147, 0148; live)

- **Audiences** come from the stack that owns the people, through the provider registry (decision 0003):
  `core.staff` (Core), `student.guardians` (Student Records, parent rights applied), `learning.class_students`
  (Teaching and Learning, for the class's own staff or the campus). "A class's families" is the two together. This
  stack never reads a student, guardian or class table.
- **Barred guardians** (receive_information not allowed by the parent-rights engine, identity not verified, or a
  restricted contact for that student) are in no audience. **Owner check:** the work order's card also said a
  guardian with a confidential address is never returned. That would stop a protected parent from getting school
  notices; the address is what Fam. Code §153.012 makes confidential, so the address is withheld (no audience ever
  carries one) and the guardian still receives messages. Say if you want the stricter reading.
- **Sending.** Draft → Send. Over `comm_approval_over` people (a district setting, default 25) it waits for a second
  person in Communications; the drafter never approves. A department's own Managers message its staff; Communications
  messages anyone. Messages can be scheduled and cancelled before they go (`comm_send_due` every 5 minutes).
- **Delivery report** per message (`comm_deliveries`): staff by their own choices through `notify()`; families by
  email. A failed delivery is listed with its reason and raises `communications.delivery.failed`.
- **Family languages** (CM-05): a guardian's language is Student Records' (`guardians.language`). A version in another
  language is saved (a machine draft is marked as one) and sent only after a person who did not draft it approves it;
  until then the family gets the original. A family's own history is `my_family_messages()` for the portal.
- **Emergency alerts** (CM-04): templates are written, then approved by a second person in Communications. Only the
  people named in `comm_alert_senders` send one: no approval step, no quiet hours, always in the app. Practice mode
  sends only to the sender. Every alert is audited with who sent it and how many it reached.
- **Texts are off.** C-01 (47 U.S.C. 227, the FCC ruling on school texts, the district's directory information
  policy) is not supplied: drafting with the text channel is refused with "Pause and confirm". UNVERIFIED — LEGAL
  REVIEW REQUIRED.
- **Retention** of messages and deliveries: UNVERIFIED — LEGAL REVIEW REQUIRED. They carry the legal hold guard.
- **Who may change a draft, and who sees names (0302, security fix).** The district's "draft a message" authority
  (level 2 and above, any department) was the only check on drafting, adding or approving a language version, counting
  an audience, writing an alert template and saving an audience. Since 0302:
  Communications' own staff (a role in the department, or its chief) draft to anyone, change any message not yet sent,
  approve a version someone else wrote, see the names in an audience, write alert templates and save audiences.
  The drafter of a message, and anyone its workflow names (who wrote or approved one of its versions), change it; the
  drafter may approve a version someone else wrote. Anyone else with the authority (a department director, a principal,
  a chief) drafts only to people they may send to (the same check Send makes) and gets an audience's count, never its
  names; the count is the same number, so the phone's send confirmation is unchanged. Sending, approving a message,
  cancelling and sending an alert keep their own rules. Test: `core/tests/message_access_demo.test.sql`.
- **Whose families (0560, the owner's "Limit to their campus or department", 2026-12-22).** Before, a Manager or above
  in any department (or any chief) could message any campus's families, and a class's or one student's family was open
  to level 2. Now: Communications' own staff reach every family, as before. Campus leaders (a Manager rank or above at
  a campus: the principal and assistant principals; the chief over the campus; the Director of Campus Services) reach
  their campus's families, its classes and its students. A department reaches the families it serves:
  Transportation (Managers and above, and its chief) bus riders' families, a new audience kind `guardians_riders`
  (every route, or one route: riders with a bus assignment today, from Transportation's `transportation.riders`
  provider), and one rider's; Student Services (Managers and above, its chief, and a case's manager and team) the family
  of a student with an open special program case. A class's teacher or co-teacher reaches that class's families and
  one student's in it. A chief reaches the union of what they are over. Every other department serves no families and
  asks Communications. Emergency alerts are unchanged. Checked at draft, count (preview), send or
  schedule, approval (the approver's reach), and again at a scheduled message's time (a message no Communications person
  approved goes back to a draft if its drafter may no longer reach those families). The refusal: "You can message
  families of your own campus or department. Ask the Communications department to send to other families." The
  website's and phone's New message forms list only reachable audiences, from `comm_audience_choices()`. Teaching and
  Learning's class list now also serves Communications, the campus's leaders above it, and a scheduled send (before, a
  class message Communications approved, or one sent at its time, reached nobody). Test:
  `core/tests/family_message_reach_demo.test.sql`.
- **Whose staff (0560, the owner's "Limit staff too", 2026-12-22).** Before, all staff was already Communications'
  only (a Manager or above there, or the chief over it) and a department's staff its own Managers' and chief's, but a
  campus's staff was open to any Manager or above anywhere and any chief. Now: Communications' own staff reach all
  staff, any department's and any campus's, as before (sending still needs a Manager or above there). A department's
  Managers and above reach their department's staff, and a department under it (`reports_to`). A principal or
  assistant principal reaches their own campus's staff; the Director of Campus Services every campus's. A chief reaches
  the staff of the departments and campuses they are over. Everyone else, the Superintendent included, has no staff
  audience of their own (none had one to send before) and gets no staff count. Human Resources is the one exception
  (the owner's "Let HR reach all staff", 2026-12-23): a Manager or above there, or the chief over it, reaches all
  staff and any campus's or department's, for benefits and other HR notices. It is a row in the approver list
  (`communications.message.district` for the `human_resources` department, beside Communications' own), so a district
  can remove it; a message over the approval size still waits for Communications. HR's families are unchanged (none
  of its own). Payroll, Technology, Safety and the rest message their own staff and ask Communications for all staff
  or another campus's. No program
  sends staff messages through this stack by itself (other stacks' notices go through the app's own notices).
  Emergency alerts are unchanged: a named sender (`comm_alert_senders`) still counts any audience before sending. A
  campus's staff is now found by the campus's key (`RBE`), the way the forms offer it, as well as by its org unit
  (`campus_rbe`); by key it used to find nobody (also for an alert). Checked at the same five points as families. The
  refusal: "You can message staff of your own campus or department. Ask the Communications department to send to
  other staff." Test: `core/tests/staff_message_reach_demo.test.sql`.
- Not built: the family portal screen for `my_family_messages()` (the function is there; the portal card is a
  follow-on).
