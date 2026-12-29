import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ALERT_KINDS, inOrder, replyLine, senderFor, tagFor } from './mail.js';

const from = { hiring: 'careers@k12stack.org', subs: 'subs@k12stack.org', notices: 'notices@k12stack.org' };

test('Hiring and substitute mail keep their addresses; every other email is a district notice', () => {
  assert.equal(senderFor('candidate_update', from), from.hiring);
  assert.equal(senderFor('reference_request', from), from.hiring);
  assert.equal(senderFor('sub_offer', from), from.subs);
  for (const k of ['communications:message', 'communications:alert', 'notification:core.notice', 'family:absence', 'rentals:balance', undefined]) assert.equal(senderFor(k, from), from.notices);
});

test('With no notice address set, notices come from the hiring address as before', () => {
  assert.equal(senderFor('communications:message', { ...from, notices: '' }), from.hiring);
});

test('The footer asks for a reply only when somebody gets it', () => {
  assert.match(replyLine('office@district.example'), /^Reply to this email/);
  for (const none of ['', '  ', null, undefined]) assert.equal(replyLine(none), 'Replies to this email are not read.');
});

test('A kind is made into a tag the mail service takes', () => {
  assert.equal(tagFor('notification:communications.alert'), 'notification_communications_alert');
  assert.equal(tagFor('sub_offer'), 'sub_offer');
  assert.equal(tagFor(null), 'other');
});

test('Alerts go before older mail', () => {
  assert.deepEqual(inOrder([{ id: 'a' }], [{ id: 1 }, { id: 2 }], 2).map(e => e.id), ['a', 1]);
  assert.deepEqual(inOrder(null, [{ id: 1 }], 5).map(e => e.id), [1]);
});

test('email-send uses these, still screens every message, and asks for the alerts first', () => {
  const src = readFileSync(new URL('../email-send/index.ts', import.meta.url), 'utf8');
  assert.match(src, /senderFor\(e\.kind, FROM\)/);
  assert.match(src, /value: tagFor\(e\.kind\)/);
  assert.match(src, /replyLine\(e\.reply_to\)/);
  assert.match(src, /screenDelivery\(\{ subject: e\.subject, body: e\.body/);
  assert.match(src, /\{ purpose: "delivery", screened: s \}/);
  assert.ok(src.indexOf('.in("kind", ALERT_KINDS)') > 0 && src.indexOf('.in("kind", ALERT_KINDS)') < src.indexOf('.not("kind", "in"'));
  // the database's list of alert kinds is the same one
  const sql = readFileSync(new URL('../../migrations/0817_messages_that_arrive.sql', import.meta.url), 'utf8');
  for (const k of ALERT_KINDS) assert.ok(sql.includes(`'${k}'`), k);
});
