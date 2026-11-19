// Finance stack: budget, ledger, AP queue, three-way match, approvals, payment runs.
// Server functions: supabase/migrations/0003_procurement_finance_facilities.sql
import { call, rows } from '../shared.js';

export function finance(sb) {
  return {
    setBudget: (accountKey, amount, { isGrant = false, fiscalYear = null } = {}) =>
      call(sb, 'set_budget', { p_account_key: accountKey, p_amount: amount, p_is_grant: isGrant, p_fy: fiscalYear }),
    available: (accountId, fiscalYear = null) => call(sb, 'budget_available', { p_account: accountId, p_fy: fiscalYear }),

    /** Enter an invoice. Runs the duplicate check and the three-way match. Returns { id, status, note }. */
    enterInvoice: ({ vendorKey, invoiceNo, invoiceDate, amount, tax = 0, po = null, category = null, accountKey = null }) =>
      call(sb, 'enter_invoice', { p_vendor_key: vendorKey, p_invoice_no: invoiceNo, p_invoice_date: invoiceDate,
        p_amount: amount, p_tax: tax, p_po: po, p_category: category, p_account_key: accountKey }),
    codeInvoice: (id, category, accountKey) =>
      call(sb, 'code_invoice', { p_invoice: id, p_category: category, p_account_key: accountKey }),
    /** how: 'pay_po_price' | 'accept_variance' | 'not_duplicate' | 'hold' */
    resolveInvoice: (id, how, note = null) => {
      if (!['pay_po_price', 'accept_variance', 'not_duplicate', 'hold'].includes(how)) throw new Error(`Unknown resolution: ${how}`);
      return call(sb, 'resolve_invoice', { p_invoice: id, p_how: how, p_note: note });
    },
    approveInvoice: id => call(sb, 'approve_invoice', { p_invoice: id }),
    createPaymentRun: (runDate = null) => call(sb, 'create_payment_run', runDate ? { p_run_date: runDate } : {}),
    releasePaymentRun: id => call(sb, 'release_payment_run', { p_run: id }),

    apQueue: (status = null) => rows(sb.from('invoices').select('*').order('received'), { status }),
    paymentRuns: () => rows(sb.from('payment_runs').select('*').order('run_date', { ascending: false })),
    ledger: accountId => rows(sb.from('ledger').select('*').order('id'), { account: accountId }),
  };
}
