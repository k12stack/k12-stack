// The menu a person sees in a stack (work order 2026-12-10, tasks 3 and 3a). Focus only: the server checks every
// read and write, so these tests are about what is shown, never about what is allowed.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { stackMenu, holdings, needsOf, noticeClass } from '../menu.js';
import M from '../../stacks/manifest.js';
import RULES from '../menu-rules.js';

const menu = ['Overview', 'Work orders', 'Assets and PM', 'Parts', 'Signatures', 'Settings', 'Import'];
const needs = { 'Assets and PM': 'part:staff', 'Parts': ['part:staff', 'part:work:purchasing'], 'Settings': 'part:manager', 'Import': 'part:staff' };

test('a requester from another office sees the screens the stack leaves open', () => {
  const m = stackMenu({ menu, needs, holds: holdings([], ['work:human_resources']) });
  assert.deepEqual(m.menu, ['Overview', 'Work orders', 'Signatures']);
  assert.equal(m.reader, false);
});

test('a technician sees the staff screens, and a manager also sees Settings', () => {
  assert.deepEqual(stackMenu({ menu, needs, holds: holdings([], ['staff', 'work:maintenance']) }).menu,
    ['Overview', 'Work orders', 'Assets and PM', 'Parts', 'Signatures', 'Import']);
  assert.deepEqual(stackMenu({ menu, needs, holds: holdings([], ['manager', 'staff', 'work:maintenance']) }).menu, menu);
});

test('a screen that lists several parts opens to any one of them', () => {
  assert.ok(stackMenu({ menu, needs, holds: holdings([], ['work:purchasing']) }).menu.includes('Parts'));
});

test('a capability still opens its screen, as before', () => {
  const m = stackMenu({ menu: ['Overview', 'Network'], needs: { Network: 'technology.network.view' }, holds: holdings(['technology.network.view'], []) });
  assert.deepEqual(m.menu, ['Overview', 'Network']);
  assert.deepEqual(stackMenu({ menu: ['Overview', 'Network'], needs: { Network: 'technology.network.view' }, holds: holdings([], ['staff']) }).menu, ['Overview']);
});

test('a stack that names its own roles keeps them apart from the parts', () => {
  const m = stackMenu({ menu: ['My growth', 'Office'], needs: { Office: 'role:office' }, holds: holdings([], ['staff'], ['office']) });
  assert.deepEqual(m.menu, ['My growth', 'Office']);
  assert.deepEqual(stackMenu({ menu: ['My growth', 'Office'], needs: { Office: 'role:office' }, holds: holdings([], ['staff'], []) }).menu, ['My growth']);
});

test('when the server cannot say what part a person plays, no part hides a screen', () => {
  // The app can be released before the database function exists; the menu then stays as it was.
  for (const unknown of [null, undefined, { allowed: true, id: 'X-1' }])
    assert.deepEqual(stackMenu({ menu, needs, holds: holdings([], unknown) }).menu, menu);
  // A capability is still asked for
  assert.deepEqual(stackMenu({ menu: ['Overview', 'Network'], needs: { Network: 'technology.network.view' }, holds: holdings([], null) }).menu, ['Overview']);
});

test('the superintendent gets a short menu, with every screen one step away', () => {
  const holds = holdings([], ['reader']);
  const short = stackMenu({ menu, needs, brief: ['Overview', 'Work orders'], holds });
  assert.deepEqual(short.menu, ['Overview', 'Work orders']);
  assert.equal(short.reader, true);
  assert.equal(short.short, true);
  assert.equal(short.hidden, 5);
  const all = stackMenu({ menu, needs, brief: ['Overview', 'Work orders'], holds, all: true });
  assert.deepEqual(all.menu, menu, 'no part is asked of a reader: every screen is there');
  assert.equal(all.short, false);
  assert.equal(all.hidden, 0);
});

test('a direct link to a screen outside the short menu still opens it, in its usual place', () => {
  const m = stackMenu({ menu, needs, brief: ['Overview', 'Work orders'], holds: holdings([], ['reader']), view: 'assets-and-pm' });
  assert.deepEqual(m.menu, ['Overview', 'Work orders', 'Assets and PM']);
  assert.equal(m.short, true);
});

test('a stack with no short menu of its own shows a reader its first screens', () => {
  const m = stackMenu({ menu, needs, holds: holdings([], ['reader']) });
  assert.deepEqual(m.menu, menu.slice(0, 4));
  // A menu already short is left alone, and is not called short
  const tiny = stackMenu({ menu: ['Overview', 'Signatures'], needs: {}, holds: holdings([], ['reader']) });
  assert.deepEqual(tiny.menu, ['Overview', 'Signatures']);
  assert.equal(tiny.hidden, 0);
});

test('someone who is not a reader never gets the short menu', () => {
  const m = stackMenu({ menu, needs, brief: ['Overview'], holds: holdings([], ['chief', 'head', 'manager', 'staff']) });
  assert.deepEqual(m.menu, menu);
  assert.equal(m.reader, false);
  assert.equal(m.short, false);
});

test('a stack keeps its capability needs and adds the parts beside them', () => {
  assert.deepEqual(needsOf({ Network: 'technology.network.view' }, { needs: { Settings: 'part:manager' } }),
    { Network: 'technology.network.view', Settings: 'part:manager' });
  assert.deepEqual(needsOf(undefined, undefined), {});
  assert.deepEqual(needsOf({ Network: 'x' }, { brief: ['Overview'] }), { Network: 'x' });
});

test('noticeClass names the class of protected record a screen opens', () => {
  const stack = { notice: { Students: 'student', Discipline: 'student' } };
  assert.equal(noticeClass(stack, 'Students'), 'student');
  assert.equal(noticeClass(stack, 'Settings'), null);
  assert.equal(noticeClass({}, 'Students'), null);
  assert.equal(noticeClass(undefined, 'Students'), null);
});

// ---- the manifest and the menu rules (app/menu-rules.js), read the way the app reads them ----
const rule = s => RULES[s.id] || {};
const needs_ = s => needsOf(s.menuNeeds, rule(s));
const brief_ = s => rule(s).brief;

test('the menu rules name stacks and screens the manifest has', () => {
  for (const [id, r] of Object.entries(RULES)) {
    const s = M.stacks.find(x => x.id === id);
    assert.ok(s, `${id} is not a stack`);
    const screens = Object.values(s.menus).flat();
    for (const v of [...Object.keys(r.needs || {}), ...(r.brief || []), ...Object.keys(r.notice || {})]) assert.ok(screens.includes(v), `${id}: ${v} is not a screen of the stack`);
    for (const v of Object.keys(r.needs || {})) assert.ok(!(v in s.menuNeeds), `${id}: ${v} has a need in the manifest and in the rules`);
  }
});
const PARTS = ['reader', 'cabinet', 'counsel', 'staff', 'manager', 'head', 'chief', 'supervisor', 'hearer', 'custodian', 'lawyer', 'shopper'];
// The departments stacks are run from (catalog_departments in the database, 0098). A new one is added here.
const DEPARTMENTS = ['purchasing', 'accounts_payable', 'payroll', 'campus_services', 'communications', 'educator_effectiveness', 'energy',
  'facility_rentals', 'board_services', 'human_resources', 'curriculum_instruction', 'improvement_planning', 'federal_programs', 'construction',
  'public_information_office', 'student_services', 'technology', 'maintenance'];
const live = M.stacks.filter(s => s.status === 'live');

test('every part a menu asks for is one the server can name', () => {
  for (const s of M.stacks) for (const [view, need] of Object.entries(needs_(s))) for (const c of [].concat(need)) {
    if (!c.startsWith('part:')) continue;
    const p = c.slice(5);
    assert.ok(PARTS.includes(p) || /^work:[a-z_]+$/.test(p), `${s.id} › ${view}: ${c}`);
    assert.notEqual(p, 'reader', `${s.id} › ${view}: a reader is never asked for a part`);
    if (p.startsWith('work:')) assert.ok(DEPARTMENTS.includes(p.slice(5)), `${s.id} › ${view}: ${c} names no department`);
  }
});

test('every live stack opens on a screen that asks for nothing, so nobody lands on an empty menu', () => {
  for (const s of live) {
    const first = stackMenu({ menu: s.menus.default, needs: needs_(s), holds: holdings([], []) }).menu;
    assert.ok(first.length, `${s.id}: someone with no part sees no screen at all`);
  }
});

test('every live stack gives the superintendent a short menu of its own screens', () => {
  for (const s of live) {
    const brief = brief_(s);
    assert.ok(Array.isArray(brief) && brief.length >= 2 && brief.length <= 6, `${s.id}: the short menu has 2 to 6 screens`);
    for (const v of brief) assert.ok(s.menus.default.includes(v), `${s.id}: ${v} is not a screen of the stack`);
    const m = stackMenu({ menu: s.menus.default, needs: needs_(s), brief, holds: holdings([], ['reader']) });
    assert.deepEqual(m.menu, s.menus.default.filter(v => brief.includes(v)));
    assert.deepEqual(stackMenu({ menu: s.menus.default, needs: needs_(s), brief, holds: holdings([], ['reader']), all: true }).menu, s.menus.default);
  }
});

test('the eight stacks without capabilities show each role its screens', () => {
  for (const id of ['work_orders', 'facility_rentals', 'projects', 'energy', 'business_office', 'governance', 'public_information', 'communications']) {
    const s = M.stacks.find(x => x.id === id);
    assert.ok(Object.keys(needs_(s)).length, `${id}: no screen asks for a part`);
    assert.ok(!('Signatures' in needs_(s)), `${id}: everyone signs`);
    const outsider = stackMenu({ menu: s.menus.default, needs: needs_(s), holds: holdings([], ['work:nowhere']) }).menu;
    assert.ok(outsider.length < s.menus.default.length, `${id}: an outsider sees every screen`);
    assert.ok(!outsider.includes('Settings') && !outsider.includes('Import'), `${id}: an outsider sees Settings or Import`);
  }
});

test('payroll screens are for the payroll office, and the ledger is not', () => {
  const s = M.stacks.find(x => x.id === 'business_office');
  const see = parts => stackMenu({ menu: s.menus.default, needs: needs_(s), holds: holdings([], parts) }).menu;
  const ap = see(['staff', 'work:accounts_payable']), pay = see(['staff', 'work:payroll']), buyer = see(['staff', 'work:purchasing']);
  for (const v of ['Payroll', 'Pay runs', 'Payroll setup']) { assert.ok(pay.includes(v), v); assert.ok(!ap.includes(v), `AP sees ${v}`); assert.ok(!buyer.includes(v), `Purchasing sees ${v}`); }
  for (const v of ['General ledger', 'Journal', 'Bank reconciliation', 'Receipts']) { assert.ok(ap.includes(v), v); assert.ok(!pay.includes(v), `Payroll sees ${v}`); }
  for (const v of ['Overview', 'Requisitions', 'Budget']) for (const m of [ap, pay, buyer, see(['work:maintenance'])]) assert.ok(m.includes(v), v);
});

test('every screen that opens a protected record names its class', () => {
  for (const s of M.stacks) for (const [view, cls] of Object.entries(rule(s).notice || {}))
    assert.ok(['student', 'health'].includes(cls), `${s.id} › ${view}: ${cls}`);
  const sr = RULES.student_records;
  for (const v of ['Students', 'Discipline', 'Special programs', 'Report cards']) assert.equal(noticeClass(sr, v), 'student', v);
  assert.equal(noticeClass(sr, 'Settings'), null);
});
