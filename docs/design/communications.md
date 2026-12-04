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
