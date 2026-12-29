// The signature screens (0204, 0787), read as written: what is on the page is what is sent, a field can be placed, moved and
// resized without a mouse, and a signer can change a signature or initials without typing the rest again.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = f => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
const staff = read('pages/signatures.js'), signer = read('sign.js'), kit = read('sigkit.js'), css = read('sig.css');

test('Send saves changed recipients before it asks, and stops when they can\'t be saved', () => {
  const send = staff.slice(staff.indexOf("bind('#send'"));
  const save = send.indexOf('await saveRecips()'), ask = send.indexOf("decide('Send for signature'"), go = send.indexOf("act('signature_send'");
  assert.ok(save > 0 && save < ask && ask < go);
  assert.match(send.slice(0, ask), /catch \(x\) \{ return toast\(`Not sent\. /);
  assert.match(send.slice(ask, go), /esc\(r\.name\)\}, \$\{esc\(r\.email\)/);   // the question shows where each link goes
});
test('a field is placed, moved, resized, named and removed from the keyboard, and resized by its corner', () => {
  assert.match(staff, /id="placeit">Place it</);
  assert.match(staff, /ev\.shiftKey \? size\(.*: move\(/);
  for (const key of ['Delete', 'Enter', 'ArrowLeft', 'ArrowDown']) assert.ok(staff.includes(key), key);
  assert.match(staff, /class="rs" aria-hidden="true"/);
  assert.match(css, /\.rs\b[^}]*cursor:\s*nwse-resize/);
});
test('a signer who presses a filled signature is asked again, and what they typed in other boxes stays', () => {
  assert.match(signer, /again: !!state\[key\]/);
  assert.match(kit, /\$\{again \? 'Change' : 'Add'\} your/);
  const press = signer.slice(signer.indexOf('const got = await adopt('), signer.indexOf('const got = await adopt(') + 900);
  assert.doesNotMatch(press, /render\(|location\.|state = /);   // only the boxes of that kind are drawn again
});

// Templates, one to many, and a signer put right after sending (0843)
import { namesFrom, templateCards } from '../signature-templates.js';
const tpl = read('signature-templates.js');
test('a sheet of names is read whatever its columns are called, and says which column is missing', () => {
  const rows = [{ 'First Name': 'Ana', 'Last Name': 'Ruiz', 'Work Email': 'ana@x.example' }, { 'First Name': 'Luis', 'Last Name': '', 'Work Email': '' }];
  assert.deepEqual(namesFrom(rows), { list: [{ name: 'Ana Ruiz', email: 'ana@x.example' }, { name: 'Luis', email: '' }], missing: null });
  assert.deepEqual(namesFrom([{ Employee: '4', 'Employee Name': 'Ana Ruiz', Contact: 'ana@x.example' }]).list, [{ name: 'Ana Ruiz', email: 'ana@x.example' }]);
  assert.equal(namesFrom([{ Name: 'Ana', Phone: '5' }]).missing, 'email');
  assert.equal(namesFrom([{ Email: 'ana@x.example' }]).missing, 'name');
});
test('the lists show who signs by role, and a send to many as one line', () => {
  const t = { id: 't1', name: 'Device <agreement>', file: { name: 'd.pdf', pages: 1 }, roles: [{ name: 'Employee', role: 'Signer' }, { name: 'Principal', role: 'Signer', person_name: 'Pat' }], from: 'Dana', mine: true, shared: true };
  const html = templateCards({ allowed: true, may_many: true, templates: [t], sends: [{ id: 'b1', title: 'Device', for_whom: 'Teacher', signed: 1, people: 3, waiting: 2, state: 'Sending', from: 'Dana', at: '2026-12-10' }] }, '#/core/signatures');
  assert.match(html, /Device &lt;agreement&gt;/); assert.match(html, /Principal: Pat/); assert.match(html, /1 of 3/); assert.match(html, /\?b=b1/);
  assert.doesNotMatch(templateCards({ allowed: true, may_many: false, templates: [t], sends: [] }, ''), /Send to many/);
});
test('sending to many asks for a look at the list first, and a second press can\'t send twice', () => {
  assert.match(tpl, /look: true/); assert.match(tpl, /<button class="primary" disabled>Send</);
  const many = tpl.slice(tpl.indexOf('async function sendToMany'), tpl.indexOf('export async function batchPage'));
  assert.match(many, /key = newKey\(\)/); assert.match(many, /form\.addEventListener\('input', stale\)/);   // anything changed asks for a new look
  assert.match(tpl.slice(tpl.indexOf('export async function useTemplate'), tpl.indexOf('async function sendToMany')), /send, key \}/);
});
test('a signer who has signed or declined has no button to change them', () => {
  assert.match(staff, /r\.signature_png \? [\s\S]{0,120}: e\.mine && e\.status === 'Sent' && r\.status !== 'Declined' \? `<button class="ghost sm" data-fix/);
});
