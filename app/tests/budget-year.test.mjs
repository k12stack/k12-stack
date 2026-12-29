// Next year's budget (0840): a line shows where it started, what was asked, what finance recommends and what was decided; and
// positions show every line before and after, in words, before anyone accepts.
import test from 'node:test';
import assert from 'node:assert/strict';
import { linesCard, positionSteps, runLine, waiting, lookBody } from '../budget-year.js';

const acct = () => ({ key: 'HVACP', name: 'Repair <parts>' }), P = { a: 'Pat Moss', b: 'Tess Cole', c: 'Lee Ortiz' };
const line = { account: 1, organization: '999', starting: 180000, asked: 201600, justification: 'Two units <wear out>', requested_by: 'a', requested_at: '2026-12-20T15:00:00Z', recommended: 190000, recommended_by: 'b', recommended_at: '2026-12-21T15:00:00Z', amount: 180000 };
const draw = (l, may, status = 'Open') => linesCard({ v: { status }, lines: [l], orgs: [], acct, P, may });

test('a line keeps all four figures, and the ask does not stand in for the budget', () => {
  const h = draw(line, { prepare: true, decide: true, me: 'c' });
  assert.ok(waiting(line));
  for (const x of ['$180,000.00', '$201,600.00', '$190,000.00', 'Pat Moss', 'Tess Cole', 'Waiting', 'Two units &lt;wear out&gt;']) assert.ok(h.includes(x), x);
  assert.match(h, /<b>\$180,000\.00<\/b>/);
  assert.match(h, /data-dec="HVACP"/); assert.match(h, /id="decall"/);
});
test('nobody is offered a step that would be refused', () => {
  assert.doesNotMatch(draw(line, { prepare: true, decide: true, me: 'b' }), /data-dec=/, 'who recommended it does not decide it');
  assert.doesNotMatch(draw(line, {}), /data-rec=|data-dec=|decall/);
  assert.doesNotMatch(draw(line, { prepare: true, decide: true, me: 'c' }, 'Locked'), /data-ask=|data-rec=|data-dec=/);
  assert.ok(!waiting({ ...line, decided: 190000, decided_at: '2026-12-22T15:00:00Z' }));
  assert.ok(waiting({ ...line, decided: 190000, decided_at: '2026-12-19T15:00:00Z' }), 'a new ask after the decision waits again');
  assert.match(positionSteps({ position: 'P-1', status: 'Proposed', updated_by: 'b' }, { prepare: true, decide: true, me: 'c' }), /Approve it/);
  assert.doesNotMatch(positionSteps({ position: 'P-1', status: 'Proposed', updated_by: 'c' }, { prepare: true, decide: true, me: 'c' }), /Approve it/);
});
const j = { basis: 'flat', before: 0, after: 65880, rows: [{ account: 'SAL', name: 'Teachers', filled: 1, vacant: 0, new: 0, now: 0, after: 61000, how: 'replace' }, { account: 'BEN', name: 'Benefits', filled: 0, vacant: 0, new: 0, now: 0, after: 4880, how: 'replace' }],
  no_account: { positions: 2, pay: 50000, benefits: 4000 }, new_waiting: 1, retirement_rate: 8, benefits: { each: 4800, chose: 5, guessed: 2, plans: [{ name: 'Copay', people: 5, each: 4800 }] } };
test('positions show what would change before anything does, and what is left out', () => {
  const h = lookBody(j, [{ key: 'OTHER', name: 'Other' }]);
  assert.match(h, /2 lines change: \$0\.00 now, \$65,880\.00 after\./);
  assert.match(h, /Copay, 5 people at \$4,800\.00 a year/);
  assert.match(h, /2 positions have no account, so \$54,000\.00 is not in these lines/);
  assert.match(h, /1 proposed position waits for a decision and is not counted/);
  assert.match(lookBody({ ...j, rows: j.rows.map(r => ({ ...r, how: 'leave', after: 0 })) }, []), /already matches[\s\S]*disabled/);
  assert.match(runLine({ done_at: '2026-12-22T15:00:00Z', done_by: 'b', people: { filled: 3, vacant: 1, new: 1 }, before_total: 1, after_total: 2, not_placed: 0 }, P), /by Tess Cole: 3 filled, 1 vacant, 1 new/);
});
