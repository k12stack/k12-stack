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
| `procurement.po.released` | Approval issued the PO (Finance encumbers) |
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

## Vendor paperwork (BF-11, 0117)
- `vendor_compliance`: each vendor's W-9, insurance certificate, conflict of interest disclosure and certificate of
  interested parties, with status, expiry, who recorded it and who verified it. Tax id: last four digits only.
- `save_vendor_compliance(...)`, `verify_vendor_compliance(vendor_key, kind)`: `procurement.vendor.compliance`,
  Specialist and above in Purchasing; the person who recorded an item cannot verify it.
- `vendor_compliance_gaps(vendor)`, `payment_run_compliance(run)`. Settings `vendor_compliance_required`,
  `vendor_compliance_holds_payment`. Import kind `vendor_compliance`.
- The law behind each item has not been read: every legal item says "Pause and confirm".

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
