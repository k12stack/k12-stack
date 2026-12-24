// The bar on the to-do page finds a screen by its name (live audit, Dec 24: "open work orders" used to get the same reply as nonsense)
import test from 'node:test';
import assert from 'node:assert/strict';
import { placesFor, asksToGo } from '../me/places.js';
import { MENUS, STACK_NAMES } from '../stacks.js';

const all = Object.keys(STACK_NAMES).filter(k => k !== 'core'), one = (ids, t) => placesFor(ids, t).map(p => p.link);
test('a screen is found by its own name, by its stack, and by both', () => {
  assert.ok(asksToGo('open work orders') && asksToGo('Take me to the drivers list') && !asksToGo('my room is cold'));
  assert.ok(one(all, 'open work orders').includes('#/work_orders/work-orders') || one(all, 'open work orders').includes('#/work_orders'), one(all, 'open work orders').join());
  assert.deepEqual(one(['business_office'], 'go to purchase orders').slice(0, 1), ['#/business_office/purchase-orders']);
  assert.deepEqual(one(['transportation'], 'show me the drivers'), ['#/transportation/drivers']);
  assert.ok(one(all, 'open transportation').includes('#/transportation'));
});
test('only this person\'s stacks are offered, and never more than four', () => {
  assert.deepEqual(one(['facility_rentals'], 'open purchase orders'), []);
  for (const t of ['open requests', 'open overview', 'show reports']) assert.ok(placesFor(all, t).length <= 4);
});
test('a sentence about something else goes nowhere', () => { for (const t of ['blah', "it's cold in here", 'I need a sub on Friday', 'what is the weather', '']) assert.deepEqual(one(all, t), [], t); });
test('every screen on every menu can be opened by saying its name', () => {
  const lost = []; for (const id of all) for (const v of MENUS[id] || []) { if (['Settings', 'Import'].includes(v)) continue; const l = one([id], `open ${v}`); if (!l.includes(`#/${id}/${v.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`)) lost.push(`${id}: ${v} -> ${l}`); }
  assert.deepEqual(lost, []);
});
