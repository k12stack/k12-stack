// Stack client tests (no database). Run: node --test stacks/tests/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { procurement } from '../procurement/index.js';
import { finance } from '../finance/index.js';
import { facilities } from '../facilities/index.js';

function fake() {
  const calls = [];
  return { calls, rpc: async (fn, params) => { calls.push({ fn, params }); return { data: { allowed: true }, error: null }; } };
}

test('submitRequisition sends the server parameter names', async () => {
  const sb = fake();
  await procurement(sb).submitRequisition({ title: 'Filters', department: 'maintenance', accountKey: 'SUP', vendorKey: 'V-1', amount: 120 });
  assert.deepEqual(sb.calls[0], { fn: 'submit_requisition',
    params: { p_title: 'Filters', p_department: 'maintenance', p_account_key: 'SUP', p_vendor_key: 'V-1', p_amount: 120 } });
});

test('enterInvoice defaults tax to zero and leaves PO empty for non-PO invoices', async () => {
  const sb = fake();
  await finance(sb).enterInvoice({ vendorKey: 'V-BAYOU', invoiceNo: 'BLG-1', invoiceDate: '2026-11-05', amount: 6750, category: 'Legal services', accountKey: 'LEGAL' });
  assert.equal(sb.calls[0].params.p_tax, 0);
  assert.equal(sb.calls[0].params.p_po, null);
});

test('resolveInvoice and updateWorkOrder reject unknown values before calling the server', () => {
  const sb = fake();
  assert.throws(() => finance(sb).resolveInvoice('AP-1', 'pay_anyway'), /Unknown resolution/);
  assert.throws(() => facilities(sb).updateWorkOrder('WO-1', { status: 'Done' }), /Status must be/);
  assert.equal(sb.calls.length, 0);
});

test('issuePart maps to issue_part', async () => {
  const sb = fake();
  await facilities(sb).issuePart('WO-1040', 'P-FILTER', 'WH-MAIN', 2);
  assert.deepEqual(sb.calls[0], { fn: 'issue_part', params: { p_work_order: 'WO-1040', p_item_key: 'P-FILTER', p_location_key: 'WH-MAIN', p_qty: 2 } });
});

test('createWorkOrder passes the offline retry key and checks priority', async () => {
  const sb = fake();
  await facilities(sb).createWorkOrder({ title: 'Leak', locationKey: 'RBE', priority: 'High', category: 'Plumbing', clientRef: 'tablet7-0001' });
  assert.equal(sb.calls[0].fn, 'create_work_order');
  assert.equal(sb.calls[0].params.p_client_ref, 'tablet7-0001');
  assert.throws(() => facilities(sb).createWorkOrder({ title: 'x', priority: 'Urgent' }), /Priority must be/);
});

test('draftFromSpeech goes through the server function, never straight to a model', async () => {
  const invoked = [];
  const sb = { functions: { invoke: async (name, opts) => { invoked.push({ name, opts }); return { data: { id: 'd1' }, error: null }; } } };
  const d = await facilities(sb).draftFromSpeech('AC out in room 5');
  assert.deepEqual(invoked[0], { name: 'wo-intake', opts: { body: { transcript: 'AC out in room 5' } } });
  assert.equal(d.id, 'd1');
});

test('capital requestPurchase goes through the project-line check', async () => {
  const { capital } = await import('../capital/index.js');
  const sb = fake();
  await capital(sb).requestPurchase({ project: 'CP-100', costCode: '01-100', fund: '2023-A', title: 'Testing', accountKey: 'BOND-A', vendorKey: 'V-1', amount: 20000 });
  assert.equal(sb.calls[0].fn, 'submit_capital_requisition');
  assert.equal(sb.calls[0].params.p_cost_code, '01-100');
});
