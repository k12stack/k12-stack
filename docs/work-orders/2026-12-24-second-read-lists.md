# Second read of the lists, the reports and the district's day (0614)

Someone who had not written 0604, 0610 and 0611 read them for faults. This fixes what was found.

- The chart of accounts would not open, on its own screen or as a report. A test now opens every list, sorts it by every column and adds it up by every column.
- A bill, an order or a request split across accounts was counted wholly on one. The plain list now names every account; Bills, Purchase orders and Purchase requests "by account" hold one row for each account with its own part; and a plain list filtered or added up by account, fund, function or object is answered from those.
- A long list could show a row twice and skip another. Every order now ends on something no two rows share.
- A saved list keeps the filter that was on. A fiscal year is saved as "this fiscal year", so the list means the same thing next year.
- Only someone who may build a report on a list saves or shares one there. Two of the same name are refused in words. A twenty-first filter is refused, never ignored.
- The account page's Entries tab leaves drafts out, as its months do. "Pay by account" counts released runs only.
- The phone read the time on orders, releases, closes and counts as London's, so an evening showed the next day. Receipts are not shared from the phone. A pay run says how many things there are to review, not how many it sent, and a search finds any paycheck in it.
- Pasted journal lines: the columns are decided once for the whole paste, and a comma inside quotes is part of the amount.
- The clock: orders brought over keep their day (stored as noon at home; the ones already brought over are put right once), the nightly backup keeps its hour, and an appraisal report keeps its fingerprint.
- The office screens follow the month a district's fiscal year starts in. The Financial statements exhibits and the overview say it too.

No new table, setting or demo file. Three views are new (`rep_invoice_accounts`, `rep_order_accounts`, `rep_request_accounts`), read as the person asking.
