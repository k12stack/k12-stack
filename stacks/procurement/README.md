# Procurement
Departments: Purchasing, Warehouse. Ported from the prototype's requisitions, contract tracker and vendor list.

## How a purchase moves
Requisition → contract check → competitive-threshold check → budget check → approval (issues the PO) → receipt → invoice match (Finance) → payment (Finance).

| Check | Result when it fails | Rule |
|---|---|---|
| Contract has ended | Stopped: contract expired | A new procurement or board renewal is needed |
| Amount over the contract's remaining not-to-exceed | Stopped: over contract limit | The board must raise the limit or the district rebids |
| No contract, and 12-month spend with the vendor would reach the board threshold | Held: procurement needed | TEC 44.031; exempt vendors (e.g. utilities) skip it |
| Over the account's available budget | Stopped: over budget (general fund) or a warning routed to Federal Programs (grant) | Budget check runs before anything is sent |

Approval uses Core `authorize('procurement.po.approve')` with the requester as creator, so no one approves their own request and approval limits apply. The approver can't also receive the order.

## Data
`vendor_profiles`, `contract_terms` (detail on Core `records`), `requisitions`, `purchase_orders`, `inventory`.
Dashboard numbers: `contract_left(contract)`, `vendor_12mo(vendor)`.

## Events
| Publishes | When |
|---|---|
| `procurement.requisition.submitted` | Every requisition, with its check result |
| `procurement.po.released` | Approval issued the PO (Finance encumbers; the vendor is emailed where the district turned that on) |
| `procurement.goods.received` | The order was received (Finance re-runs the match) |
| `procurement.goods.part_received` | Part of an order with lines came in (Finance matches what is billed for it) |
| `procurement.goods.returned` | Goods went back (Finance matches again, and asks for a credit) |
| `procurement.stock.low` | Stock fell to the reorder point after a part was issued |

| Listens for | Handler |
|---|---|
| `facilities.part.issued` | `procurement_on_part_issued`: takes the part out of stock and announces low stock |

## Client
`stacks/procurement/index.js`. Tests: `stacks/procurement/tests/procurement.test.sql`.

## Orders made of lines (0379)
Work order: `docs/work-orders/2026-12-23-order-lines.md`.
- `submit_requisition_lines`, `resubmit_requisition_lines`, `code_requisition_lines`: ask, send again and code by line. A line can be split
  between accounts of one fund. The header's amount is always the lines' total.
- `order_lines(id)`: an order or a request with its lines, deliveries, returns, bills, and what this person may do.
- `record_delivery` (0310) counts by line; `record_return` sends back. Setting `po_over_receipt`: refuse or flag.
- `change_po_lines`, `close_po_rest`: `procurement.po.change`, as for a change of amount.
- `purchase_split_note(requisition)`: other recent orders to the vendor when together they pass a limit. Setting `purchase_split_days`.
- `import_order_line`: import kind `open_order_lines`.
- For money by account use `_po_accounts`, `_po_open` and `_po_received`, never `purchase_orders.account`: on an order with lines it is
  only the account with the most on it.

Tests: `stacks/procurement/tests/order-lines.test.sql`, `core/tests/order_lines_demo.test.sql`, `app/tests/order-lines.test.mjs`.

## The order goes to the vendor (0805)
- `send_order_to_vendor(po, email, name)`: `procurement.po.send`, Clerk and above in Purchasing, on the website only. The email carries a
  private link and says nothing about what was bought. The address is kept as the vendor's order contact (`vendor_profiles.order_email`).
- `#/d/<district>/vendor/order/<token>` (`app/portal-order.js`, `public_order_open`): what a paper order shows, as it stands today, with no
  sign-in. The link works `po_link_days` (90) days; a new one ends the last. Only its hash is kept.
- `po_sends`: who sent it, when, to which address, whether it was opened, and when it could not go. `order_sends(po)` gives the words;
  the phone shows the newest.
- `po_send_on_issue`, off to start: the order goes by itself when it is issued, to the vendor's order contact.

Tests: `stacks/procurement/tests/orders_to_vendors.test.sql`, `app/tests/order-to-vendor.test.mjs`.

## Vendor paperwork (BF-11, 0117)
- `vendor_compliance`: each vendor's W-9, insurance certificate, conflict of interest disclosure and certificate of
  interested parties, with status, expiry, who recorded it and who verified it. Tax id: last four digits only.
- `save_vendor_compliance(...)`, `verify_vendor_compliance(vendor_key, kind)`: `procurement.vendor.compliance`,
  Specialist and above in Purchasing; the person who recorded an item cannot verify it.
- `vendor_compliance_gaps(vendor)`, `payment_run_compliance(run)`. Settings `vendor_compliance_required`,
  `vendor_compliance_holds_payment`. Import kind `vendor_compliance`.
- The two disclosures cite the sections read on December 22, 2026 (0311, 0783): Tex. Local Gov't Code § 176.006 and Tex. Gov't Code § 2252.908. The IRS instructions for the W-9 have not been read, so that item still says "Pause and confirm".

## Scan a document and Contract review (0310, 0311)
Design: `docs/design/document-intake.md`. Sources: `docs/knowledge-base/contract-review/`.
- `recognize_document(text, name, sha256, kind)`: what a document looks like, why, and what this person can do with it.
  Pattern matching in the database, nothing kept, nothing sent to an AI.
- `delivery_form`, `record_delivery`, `po_deliveries`: receive an order in whole or in part from a packing slip, and add
  what arrived to `inventory`. The rule that an approver cannot receive their own order holds here too.
- `submit_receipt`, `attach_card_receipt`, `file_vendor_paper`, `keep_document`: a receipt, a card receipt, a paper for a
  vendor's file, anything else.
- `submit_contract_review`, `answer_contract_finding`, `clear_contract_review`, `send_back_contract`: the review before a
  signature. `procurement.contract.review` is Specialist and above in Purchasing, `procurement.contract.rules` is Manager
  and above, and nobody clears a contract they sent in.
- `contract_rules` (state and federal, the same for every district) and `contract_local_rules` (a district's own, import
  kind `contract_rules`, confirmed by a second person).
- `signature_send` refuses a contract whose exact file has not been cleared, unless the district turned off
  `contract_review_required`.

Tests: `core/tests/recognize_documents_demo.test.sql`, `core/tests/contract_review_demo.test.sql`.

## Sealed bids sent electronically (0481)
Off for every district until it turns on `electronic_bids` with its own `bidder_terms`. Whether a district may take sealed bids this
way, and how it has to, is for its attorney; nothing in the code says that it may.
- **Sealed:** what a firm sends is in `bid_sealed` and `bid_sealed_files`. No role reads them, no function returns them to staff, and
  `_backup_excluded` keeps them out of a district's backup. Before the opening staff are not told how many bids came in, or
  which firms tried, and the record of who sent what is written only at the opening. A backup made after the opening has the opened bids (`bid_opened`).
- **On time:** `_bid_gate` asks the server's clock. A late try is refused, kept in `bid_late`, and in the audit log from the opening. A deadline only moves later.
- **Opened by two people:** `start_bid_opening`, then `open_bids` by someone else within half an hour. Amounts go to `bid_opened`
  and, for a firm matched to a vendor, to `solicitation_responses`, which keeps its own reading rules (0223). A bid
  typed in and a bid sent here never replace each other, and a firm once matched stays matched.
- **A firm:** `#/d/<district>/bids`, website only. It registers with a confirmed email, accepts the terms, takes the package (each file
  taken is on record), asks questions every firm sees answered, and has to take every addendum before it sends a bid.
- **Not covered:** a person who runs the database itself can read any table, and the nightly full copy (encrypted) holds sealed bids too. A bond or a form a firm uploads is not checked.
- Purchasing works on the website; the phone shows the same screen to read.

Tests: `core/tests/sealed_bids_demo.test.sql`.
