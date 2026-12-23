// Procurement stack: vendors, contracts, requisitions, purchase orders, receiving, inventory.
// Server functions: supabase/migrations/0003_procurement_finance_facilities.sql
import { call, rows } from '../shared.js';

export function procurement(sb) {
  return {
    saveVendor: (key, name, { w9 = false, ciq = false, basis = 'None on file', exempt = false } = {}) =>
      call(sb, 'save_vendor', { p_key: key, p_name: name, p_w9: w9, p_ciq: ciq, p_basis: basis, p_exempt: exempt }),
    saveContract: (key, vendorKey, { what, method, nte, starts, ends, boardAction, spentBefore = 0 }) =>
      call(sb, 'save_contract', { p_key: key, p_vendor_key: vendorKey, p_what: what, p_method: method, p_nte: nte,
        p_starts: starts, p_ends: ends, p_board_action: boardAction, p_spent_before: spentBefore }),
    /** Runs the contract, competitive-threshold and budget checks. Returns { id, status, note }. */
    submitRequisition: ({ title, department, accountKey, vendorKey, amount }) =>
      call(sb, 'submit_requisition', { p_title: title, p_department: department, p_account_key: accountKey,
        p_vendor_key: vendorKey, p_amount: amount }),
    /** Approving issues the PO. Returns { allowed, po } or { allowed: false, reason }. */
    approveRequisition: id => call(sb, 'approve_requisition', { p_req: id }),
    receive: (po, note = null) => call(sb, 'receive_po', { p_po: po, p_note: note }),
    // Orders made of lines (0379): lines are [{ description, qty, unit, unit_price, deliver_to, account | split: [{ account, amount }] }]
    submitRequisitionLines: ({ title, department, vendorKey, lines }) =>
      call(sb, 'submit_requisition_lines', { p_title: title, p_department: department, p_vendor_key: vendorKey, p_lines: lines }),
    orderLines: id => call(sb, 'order_lines', { p_id: id }),
    receiveLines: (po, lines, note = null) => call(sb, 'record_delivery', { p_po: po, p_lines: lines, p_note: note }),
    returnLines: (po, lines, reason) => call(sb, 'record_return', { p_po: po, p_lines: lines, p_reason: reason }),
    setInventory: (itemKey, locationKey, { onHand, reorderPoint = 0, reorderQty = 0, unitCost = 0 }) =>
      call(sb, 'set_inventory', { p_item_key: itemKey, p_location_key: locationKey, p_on_hand: onHand,
        p_reorder_point: reorderPoint, p_reorder_qty: reorderQty, p_unit_cost: unitCost }),
    contractLeft: contractId => call(sb, 'contract_left', { p_contract: contractId }),

    // Reads (row-level security decides what comes back)
    requisitions: (status = null) => rows(sb.from('requisitions').select('*').order('created_at', { ascending: false }), { status }),
    purchaseOrders: (status = null) => rows(sb.from('purchase_orders').select('*').order('issued_at', { ascending: false }), { status }),
    contracts: () => rows(sb.from('contract_terms').select('*, record:records!contract_terms_contract_fkey(key, name)').order('ends')),
    inventory: () => rows(sb.from('inventory').select('*').order('on_hand')),
  };
}
