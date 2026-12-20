// The Wallet pass's words and files (0280): a QR code with the ticket's serial, the event's words, every file's SHA-1
// in the manifest, a zip Wallet can read, and no pass at all until the district sets up its certificate.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { ICONS, base64, crc32, manifest, passFiles, passJson, setupProblem, zip } from './pass.js';

const data = { serial: 'ABCDEFGHJKLM', holder: 'Garcia family', kind: 'Comp', district: 'Demo ISD',
  event: { title: 'Varsity football vs. Riverside', venue: 'Stadium, home side', campus_name: 'Fairview High School',
    starts_at: '2026-12-20T19:00:00-06:00', price: 8, note: 'Clear bag rule at every gate.', address: '100 Main St' } };
const ids = { passTypeId: 'pass.org.k12stack.ticket', teamId: 'ABCDE12345' };

test('the pass shows the event, the holder and a QR code of the serial', () => {
  const j = passJson(data, ids);
  assert.equal(j.formatVersion, 1);
  assert.equal(j.passTypeIdentifier, ids.passTypeId);
  assert.equal(j.teamIdentifier, ids.teamId);
  assert.equal(j.serialNumber, 'ABCDEFGHJKLM');
  assert.deepEqual(j.barcodes, [{ format: 'PKBarcodeFormatQR', message: 'ABCDEFGHJKLM', messageEncoding: 'iso-8859-1', altText: 'ABCDEFGHJKLM' }]);
  assert.equal(j.eventTicket.primaryFields[0].value, 'Varsity football vs. Riverside');
  assert.equal(j.eventTicket.auxiliaryFields[1].value, 'Garcia family');
  assert.equal(j.relevantDate, '2026-12-20T19:00:00-06:00', 'it shows on the Lock Screen near game time');
  assert.match(j.eventTicket.backFields.find((f) => f.key === 'kind').value, /^No charge \(gate price \$8\.00\)$/);
  assert.ok(!JSON.stringify(j).match(/student/i), 'a pass names only its holder');
});

test('the manifest holds every file\'s SHA-1', async () => {
  const files = passFiles(passJson(data, ids));
  assert.deepEqual(Object.keys(files).sort(), ['icon.png', 'icon@2x.png', 'icon@3x.png', 'pass.json']);
  const m = await manifest(files);
  for (const [name, bytes] of Object.entries(files)) assert.equal(m[name], createHash('sha1').update(bytes).digest('hex'), name);
  assert.ok(files['icon.png'].slice(0, 8).every((b, i) => b === [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a][i]), 'the icon is a PNG');
  assert.ok(Object.keys(ICONS).includes('icon.png'), 'Wallet requires icon.png');
});

test('the zip has each file stored with its size and CRC', () => {
  assert.equal(crc32(new TextEncoder().encode('123456789')), 0xcbf43926);
  const files = { 'a.txt': new TextEncoder().encode('hello'), 'b.txt': new Uint8Array([1, 2, 3]) };
  const z = zip(files), v = new DataView(z.buffer);
  assert.equal(v.getUint32(0, true), 0x04034b50);
  const end = z.length - 22;
  assert.equal(v.getUint32(end, true), 0x06054b50);
  assert.equal(v.getUint16(end + 10, true), 2, 'two files in the directory');
  assert.equal(v.getUint32(14, true), crc32(files['a.txt']));
  assert.equal(Buffer.from(base64(z), 'base64').length, z.length);
});

test('no pass is made until the district sets up its certificate', () => {
  assert.match(setupProblem(() => ''), /not set up for this district yet/);
  assert.equal(setupProblem((k) => `value of ${k}`), null);
});
