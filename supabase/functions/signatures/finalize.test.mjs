// The sealed copy builder. Needs pdf-lib: set PDF_LIB to its entry file (e.g. /tmp/x/node_modules/pdf-lib/cjs/index.js)
// or have it installed; otherwise the PDF tests are skipped and only the pure helpers run.
import test from 'node:test';
import assert from 'node:assert/strict';
import { box, winAnsi, when, buildSealedPdf, sameFile, sha256Hex } from './finalize.js';

let PDFLib = null;
try { PDFLib = await import(process.env.PDF_LIB || 'pdf-lib'); PDFLib = PDFLib.PDFDocument ? PDFLib : PDFLib.default; } catch { PDFLib = null; }

// a 2 x 1 black PNG
const PNG = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAYAAAD0In+KAAAAEUlEQVR42mNkYPhfz8DAwMAAAA4EAQEAAJfPAAAAAElFTkSuQmCC';

test('a field box is measured from the top-left in fractions and drawn from the bottom-left in points', () => {
  assert.deepEqual(box({ x: 0.1, y: 0.8, w: 0.3, h: 0.05 }, 600, 800), { x: 60, y: 120, w: 180, h: 40 });
});

test('text Helvetica cannot draw becomes ? instead of failing the seal', () => {
  assert.equal(winAnsi('José “Pepe” — 李'), 'José "Pepe" - ?');
});

test('a stored file that is not the one its name says is never shown or sealed', async () => {
  const bytes = new TextEncoder().encode('made-up pdf'), sha = await sha256Hex(bytes);
  assert.equal(await sameFile(`org/env/${sha}.pdf`, bytes), bytes);
  assert.equal(await sameFile(`org/env/sealed-${sha}.pdf`, bytes), bytes);
  await assert.rejects(sameFile(`org/env/${'0'.repeat(64)}.pdf`, bytes), /not the one/);
});

test('times read in the district time zone', () => {
  assert.match(when('2026-12-10T18:00:00Z', 'America/Chicago'), /Dec 10, 2026.*12:00:00 PM CST/);
});

test('the sealed copy keeps every page, draws the fields and adds a certificate', { skip: !PDFLib && 'pdf-lib not installed' }, async () => {
  const src = await PDFLib.PDFDocument.create();
  src.addPage([612, 792]); src.addPage([612, 792]);
  const bytes = await src.save();
  const input = {
    id: '11111111-1111-1111-1111-111111111111', title: 'Vendor agreement', district: 'Sample ISD', tz: 'America/Chicago',
    verify_url: 'https://app.k12stack.org/#/verify/district', chain_ok: true,
    file: { name: 'agreement.pdf', sha256: 'a'.repeat(64), pages: [{ w: 612, h: 792 }, { w: 612, h: 792 }] },
    from: { name: 'Tess Torres', email: 'tess@district.example' }, sent_at: '2026-12-10T15:00:00Z', completed_at: '2026-12-10T18:00:00Z',
    recipients: [
      { id: 'r1', role: 'Signer', step: 1, name: 'Owen Park', email: 'owen@district.example', verify: 'Sign-in', consent_at: '2026-12-10T16:00:00Z',
        consent_sha256: 'b'.repeat(64), signed_at: '2026-12-10T16:01:00Z', method: 'typed', signature_png: PNG, ip: '203.0.113.9', agent: 'Test' },
      { id: 'r2', role: 'Signer', step: 2, name: 'José Vendor', email: 'vic@acme.example', verify: 'Access code', signed_at: '2026-12-10T18:00:00Z',
        method: 'drawn', signature_png: PNG, initials_png: PNG },
      { id: 'r3', role: 'Copy', step: 1, name: 'Pat', email: 'pat@district.example' }],
    fields: [
      { recipient: 'r1', kind: 'Signature', page: 2, x: 0.1, y: 0.8, w: 0.3, h: 0.06 },
      { recipient: 'r1', kind: 'Date signed', page: 2, x: 0.45, y: 0.8, w: 0.2, h: 0.04, value: '12/10/2026' },
      { recipient: 'r2', kind: 'Initials', page: 1, x: 0.85, y: 0.92, w: 0.1, h: 0.04 },
      { recipient: 'r2', kind: 'Checkbox', page: 1, x: 0.1, y: 0.1, w: 0.03, h: 0.03, value: 'X' },
      { recipient: 'r2', kind: 'Text', page: 9, x: 0.1, y: 0.1, w: 0.3, h: 0.03, value: 'not on any page' }],
    events: Array.from({ length: 40 }, (_, i) => ({ seq: i + 1, at: '2026-12-10T16:00:00Z', event: 'viewed', by: 'Owen Park', detail: 'a detail '.repeat(12), hash: 'c'.repeat(64), ip: '203.0.113.9' })),
  };
  const out = await buildSealedPdf(PDFLib, bytes, input);
  const back = await PDFLib.PDFDocument.load(out);
  assert.ok(back.getPageCount() >= 4, 'two pages of the document and at least two of certificate (40 audit entries)');
  assert.equal(back.getTitle(), 'Vendor agreement (signed)');
  assert.match(await sha256Hex(out), /^[0-9a-f]{64}$/);
  // the same input seals to the same bytes (dates come from the envelope, not the clock)
  assert.equal(await sha256Hex(await buildSealedPdf(PDFLib, bytes, input)), await sha256Hex(out));
});

// ---- the digital seal (seal.js): needs node-forge and @signpdf/* too (SIGN_LIBS=<node_modules dir>)
import { makeIdentity, fingerprint, addPlaceholder, signBytes } from './seal.js';
import { createRequire } from 'node:module';
let SEAL = null;
try {
  const req = createRequire((process.env.SIGN_LIBS || process.cwd() + '/node_modules') + '/');
  SEAL = { forge: req('node-forge'), Buffer, pdflibAddPlaceholder: req('@signpdf/placeholder-pdf-lib').pdflibAddPlaceholder,
    P12Signer: req('@signpdf/signer-p12').P12Signer, SignPdf: req('@signpdf/signpdf').SignPdf };
} catch { SEAL = null; }

test('the sealed copy carries a PDF signature by the district\'s seal, over every byte but the signature itself', { skip: !(PDFLib && SEAL) && 'signing libraries not installed' }, async () => {
  const { forge } = SEAL;
  const id = makeIdentity(SEAL, { district: 'Sample ISD' });
  assert.match(id.fingerprint, /^[0-9a-f]{64}$/);
  assert.equal(fingerprint(SEAL, id.cert_pem), id.fingerprint);
  assert.equal(id.subject, 'Sample ISD document seal');
  const src = await PDFLib.PDFDocument.create(); src.addPage([612, 792]);
  const input = { id: 'e1', title: 'T', district: 'Sample ISD', tz: 'America/Chicago', verify_url: 'x', chain_ok: true, file: { name: 'a.pdf', sha256: 'a'.repeat(64), pages: [{ w: 612, h: 792 }] },
    from: { name: 'A' }, recipients: [], fields: [], events: [], seal: { subject: id.subject, fingerprint: id.fingerprint } };
  const unsigned = await buildSealedPdf(PDFLib, await src.save(), input, { beforeSave: doc => addPlaceholder(SEAL, doc, { district: 'Sample ISD' }) });
  const signed = await signBytes(SEAL, unsigned, id);
  const text = Buffer.from(signed).toString('latin1');
  const br = text.match(/\/ByteRange\s*\[\s*(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s*\]/).slice(1).map(Number);
  assert.equal(br[0], 0); assert.equal(br[2] + br[3], signed.length, 'the signature covers the whole file');
  const hex = text.slice(br[1] + 1, br[2] - 1).replace(/0+$/, '');
  const p7 = forge.pkcs7.messageFromAsn1(forge.asn1.fromDer(forge.util.hexToBytes(hex.length % 2 ? hex + '0' : hex)));
  assert.equal(forge.pki.certificateToPem(p7.certificates[0]).replace(/\r/g, ''), id.cert_pem.replace(/\r/g, ''), 'signed by the district\'s seal certificate');
  // the signed digest equals SHA-256 of the two byte ranges: the file can't change without breaking it
  const md = forge.md.sha256.create();
  md.update(Buffer.from(signed.slice(br[0], br[0] + br[1])).toString('binary')); md.update(Buffer.from(signed.slice(br[2], br[2] + br[3])).toString('binary'));
  const attrs = p7.rawCapture.authenticatedAttributes;
  const digest = attrs.map(a => forge.asn1.derToOid(a.value[0].value)).indexOf(forge.pki.oids.messageDigest);
  assert.equal(forge.util.bytesToHex(attrs[digest].value[1].value[0].value), md.digest().toHex());
  const back = await PDFLib.PDFDocument.load(signed);
  assert.equal(back.getPageCount(), 2, 'the document page and the certificate');
});
