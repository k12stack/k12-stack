# A second read of the office code before it merges (PR 324)

Three readers who did not write it went over 0600 to 0611, each on a scratch database, and proved each fault with made-up
numbers. No real district is live, so no real money or number was touched.

- **Serious:** two pay runs for one payday could both be released (0612; `main` has this one too). A vendor's bank file could
  pay the old account after the new one was verified on the older form (0613). A Manager of any department could download
  vendors' full bank and tax numbers (0613).
- **0612, payroll:** also early hourly rates, back pay, withheld money, voids, summer pay and reissues.
- **0613, payables and files:** also second bank files, 1099 parts, twins, later-dated accounts, notes that held full numbers;
  retainage pressed twice; a bill on hold and its twin; a paycheck voided after it went out in a bank file.
- **0614, lists and dates:** `2026-12-24-second-read-lists.md`.
- **Tests:** `stacks/payroll/tests/second_read.test.sql`, `stacks/finance/tests/second_read.test.sql`,
  `stacks/finance/tests/lists_second_read.test.sql`, `core/tests/lists_second_read_demo.test.sql`, `core/tests/district_day.test.sql`.
- **The same three patterns looked for elsewhere:** vendor payments, reimbursements (paid on the vendor path), staff direct
  deposit, cards, activity funds, debt, rental refunds, pay applications.
- **One test followed the calendar:** `core/tests/answers_ops_demo.test.sql` failed in the last week of December, when the
  sample fall drills come due. It now follows the list of duties.
- No iPhone file changed. New tables: `payroll_past_pay`, `number_file_items`.
