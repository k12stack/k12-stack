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
| `procurement.stock.low` | Stock fell to the reorder point after a part was issued |

| Listens for | Handler |
|---|---|
| `facilities.part.issued` | `procurement_on_part_issued`: takes the part out of stock and announces low stock |

## Client
`stacks/procurement/index.js`. Tests: `stacks/procurement/tests/procurement.test.sql`.

## Vendor paperwork (BF-11, 0117)
- `vendor_compliance`: each vendor's W-9, insurance certificate, conflict of interest disclosure and certificate of
  interested parties, with status, expiry, who recorded it and who verified it. Tax id: last four digits only.
- `save_vendor_compliance(...)`, `verify_vendor_compliance(vendor_key, kind)`: `procurement.vendor.compliance`,
  Specialist and above in Purchasing; the person who recorded an item cannot verify it.
- `vendor_compliance_gaps(vendor)`, `payment_run_compliance(run)`. Settings `vendor_compliance_required`,
  `vendor_compliance_holds_payment`. Import kind `vendor_compliance`.
- The law behind each item has not been read: every legal item says "Pause and confirm".
