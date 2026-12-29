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
