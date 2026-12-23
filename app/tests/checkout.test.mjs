// The check-out screens (app/pages/checkout.js, app/family-items.js, 0378) drawn from the demo district's answers: every
// button and field has a name a screen reader can say, nothing from a record is markup, and every number opens its rows.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { CHECKOUT } from './checkout-fixtures.js';

const src = readFileSync(new URL('../pages/checkout.js', import.meta.url), 'utf8');
const sql = readdirSync(new URL('../../supabase/migrations/', import.meta.url)).map(f => readFileSync(new URL('../../supabase/migrations/' + f, import.meta.url), 'utf8')).join('\n');

test('every call the screen makes is a function the database has', () => {
  const calls = new Set([...src.matchAll(/(?:call|send|rpc)\('([a-z_]+)'/g)].map(m => m[1]));
  assert.ok(calls.size >= 15, [...calls].join());
  for (const c of calls) assert.match(sql, new RegExp(`create (or replace )?function ${c}\\(`), c);
});
test('every row button names its row, and every field has a label', () => {
  for (const b of src.match(/<button[^`]*?data-(student|cin|loss|back|count|rm|take|dam|copies|title|price|on|off)="[^>]*>/g) || []) assert.match(b, /aria-label=/, b);
  for (const i of src.match(/<(input|select|textarea)\b[^>]*>/g)) assert.ok(/aria-label=/.test(i) || new RegExp(`<label[^>]*>[^<]*${i.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}`).test(src), i);
});
test('the family card shows items, no amount, and escapes names', async () => {
  const { itemsCard } = await import('../family-items.js');
  const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const answer = structuredClone(CHECKOUT.my_student_items); answer.students[0].items[1].name = '<img src=x>'; answer.students[0].lost = [{ kind: 'Lost', name: 'Math book', on: '2026-12-20' }];
  const box = {}; await itemsCard(box, { rpc: async () => answer, esc, day: d => d, pill: t => t });
  assert.match(box.innerHTML, /Chromebook 0506/); assert.match(box.innerHTML, /recorded as lost/);
  assert.doesNotMatch(box.innerHTML, /<img|undefined|null|\$/);
  const none = {}; await itemsCard(none, { rpc: async () => ({ allowed: true, students: [] }), esc, day: d => d, pill: t => t });
  assert.equal(none.innerHTML, undefined);
});
