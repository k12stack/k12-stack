// Reading a document on the person's own device (app/doc-read.js): what it is by its bytes, the words in Office files and
// PDFs, tax ids and account numbers covered, and the files that are turned away.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { deflateRawSync } from 'node:zlib';
import { sniff, cover, unzip, readOffice, pageLines, readDocument } from '../doc-read.js';

const root = new URL('../../', import.meta.url);
const bytes = p => new Uint8Array(readFileSync(new URL(p, root)));
const enc = s => new TextEncoder().encode(s);

/** A zip in memory. size lets a part lie about how large it is. */
function zip(parts, { lie = {}, locked = false } = {}) {
  const out = [], dir = []; let at = 0;
  const n16 = n => [n & 255, n >> 8 & 255], n32 = n => [n & 255, n >>> 8 & 255, n >>> 16 & 255, n >>> 24 & 255];
  for (const [name, text] of Object.entries(parts)) {
    const raw = enc(text), z = deflateRawSync(raw), nm = enc(name), size = lie[name] ?? raw.length;
    const mid = [...n16(20), ...n16(locked ? 1 : 0), ...n16(8), ...n32(0), ...n32(0), ...n32(z.length), ...n32(size), ...n16(nm.length), ...n16(0)];
    const local = [0x50, 0x4b, 3, 4, ...mid, ...nm, ...z];
    dir.push(0x50, 0x4b, 1, 2, ...n16(20), ...mid, ...n16(0), ...n16(0), ...n16(0), ...n32(0), ...n32(at), ...nm);
    out.push(...local); at += local.length;
  }
  const count = Object.keys(parts).length;
  return new Uint8Array([...out, ...dir, 0x50, 0x4b, 5, 6, 0, 0, 0, 0, ...n16(count), ...n16(count), ...n32(dir.length), ...n32(at), 0, 0]);
}
const W = b => `<?xml version="1.0"?><w:document xmlns:w="x"><w:body>${b}</w:body></w:document>`;

test('what a file is comes from its bytes, not its name', () => {
  assert.equal(sniff(bytes('app/samples/sample-invoice.pdf'), 'photo.png'), 'pdf');
  assert.equal(sniff(bytes('app/samples/sample-receipt.png'), 'x.pdf'), 'png');
  assert.equal(sniff(bytes('app/samples/sample-contract-draft.docx')), 'zip');
  assert.equal(sniff(enc('<html><script>alert(1)</script>'), 'a.pdf'), null);
  assert.throws(() => sniff(new Uint8Array([0xD0, 0xCF, 0x11, 0xE0, 0, 0, 0, 0]), 'a.docx'), /password/);
  assert.throws(() => sniff(new Uint8Array([0xD0, 0xCF, 0x11, 0xE0, 0, 0, 0, 0]), 'a.doc'), /older Office file/);
});

test('tax ids, card numbers and bank accounts are covered; order numbers, dates and prices are not', () => {
  const t = cover('SSN 123-45-6789, EIN 12-3456789, card 4111 1111 1111 1111, Routing No: 111000025, account # 000123456789, PO-2304 on 12/04/2026 for $41,000.00, call 713-555-0100');
  assert.doesNotMatch(t, /6789|4111|111000025|000123/);
  assert.match(t, /PO-2304 on 12\/04\/2026 for \$41,000\.00, call 713-555-0100/);
  // The same patterns the server and the phone use
  const sql = readFileSync(new URL('supabase/migrations/0311_contract_review.sql', root), 'utf8');
  for (const p of ['[0-9]{3}-[0-9]{2}-[0-9]{4}', '[0-9]{2}-[0-9]{7}', '([0-9]{4}[ -]?){3}[0-9]{1,4}', '(routing|account|aba)']) assert.ok(sql.includes(p), p);
});

test('a Word file: paragraphs, table rows, tracked changes and comments', async () => {
  const r = await readOffice(bytes('app/samples/sample-contract-draft.docx'));
  assert.equal(r.ext, 'docx'); assert.equal(r.pages.tracked, 1);
  assert.match(r.text, /^SOFTWARE SUBSCRIPTION AGREEMENT\nThis Agreement is between Lone Star School Supply/);
  const t = await readOffice(zip({ 'word/document.xml': W('<w:p><w:r><w:t>A &amp; B &#36;5</w:t></w:r></w:p><w:tbl><w:tr><w:tc><w:p><w:r><w:t>Qty</w:t></w:r></w:p></w:tc><w:tc><w:p><w:r><w:t>4</w:t></w:r></w:p></w:tc></w:tr></w:tbl><w:p><w:del w:id="1"><w:r><w:delText>gone</w:delText></w:r></w:del></w:p>'),
    'word/comments.xml': '<w:comments><w:comment w:id="0"/><w:comment w:id="1"/></w:comments>' }));
  assert.equal(t.text.split('\n')[0], 'A & B $5'); assert.match(t.text, /Qty\s+4/); assert.doesNotMatch(t.text, /gone/);
  assert.deepEqual([t.pages.tracked, t.pages.comments], [1, 2]);
});

test('an Excel file: a row a line, money and days as they show', async () => {
  const r = await readOffice(bytes('app/samples/sample-packing-slip.xlsx'));
  assert.equal(r.ext, 'xlsx'); assert.match(r.text, /^Lone Star Technology Supply\nPACKING SLIP/); assert.match(r.text, /T-HDMI\tHDMI cable, 10 ft\t60\t40\t20/);
  const x = await readOffice(zip({ 'xl/sharedStrings.xml': '<sst><si><t>Total</t></si></sst>', 'xl/styles.xml': '<styleSheet><numFmts><numFmt numFmtId="164" formatCode="&quot;$&quot;#,##0.00"/></numFmts><cellXfs><xf numFmtId="0"/><xf numFmtId="164"/><xf numFmtId="14"/></cellXfs></styleSheet>',
    'xl/worksheets/sheet1.xml': '<worksheet><sheetData><row><c t="s"><v>0</v></c><c s="1"><v>1234.5</v></c><c s="2"><v>46358</v></c></row></sheetData></worksheet>' }));
  assert.equal(x.text, 'Total\t$1,234.50\t2026-12-02');
});

test('a PowerPoint file, slide by slide in order', async () => {
  const s = n => `<p:sld><a:p><a:r><a:t>Slide ${n}</a:t></a:r></a:p></p:sld>`;
  const r = await readOffice(zip({ 'ppt/slides/slide10.xml': s(10), 'ppt/slides/slide2.xml': s(2), 'ppt/slides/slide1.xml': s(1) }));
  assert.equal(r.text, 'Slide 1\nSlide 2\nSlide 10'); assert.equal(r.pages.count, 3);
});

test('a hostile Office file is turned away', async () => {
  const doc = { 'word/document.xml': W('<w:p/>') };
  await assert.rejects(readOffice(zip({ ...doc, 'word/vbaProject.bin': 'x' })), /macros/);
  await assert.rejects(readOffice(zip({ ...doc, '[Content_Types].xml': '<Types><Override ContentType="application/vnd.ms-word.document.macroEnabled.main+xml"/></Types>' })), /macros/);
  await assert.rejects(readOffice(zip({ 'word/document.xml': '<!DOCTYPE x [<!ENTITY a "aaaa">]><w:document/>' })), /could not be read/);
  await assert.rejects(readOffice(zip(doc, { locked: true })), /password/);
  await assert.rejects(readOffice(zip({ 'word/document.xml': W('a'.repeat(5000)) }, { lie: { 'word/document.xml': 100 } })), /could not be read/, 'a part never unpacks past what it declared');
  await assert.rejects(readOffice(zip(doc, { lie: { 'word/document.xml': 50 * 1024 * 1024 } })), /unpacks to more/);
  await assert.rejects(readOffice(zip({ 'readme.txt': 'x' })), /takes a PDF/);
  assert.throws(() => unzip(enc('PK nothing here')), /could not be read/);
  await assert.rejects(readDocument(new File(['hello'], 'a.pdf')), /takes a PDF/);
  await assert.rejects(readDocument(new File([], 'a.pdf')), /empty/);
});

test('a PDF page keeps its rows, whatever order the file wrote them in', () => {
  const i = (str, x, y, width = str.length * 5) => ({ str, width, transform: [10, 0, 0, 10, x, y] });
  assert.equal(pageLines([i('$41,000.00', 450, 500), i('Total', 330, 500.6, 25), i('Due', 358, 500, 18), i('INVOICE', 66, 700)]), 'INVOICE\nTotal Due   $41,000.00');
});

test('the text recognizer in app/vendor is the published one, unchanged', () => {
  const table = readFileSync(new URL('app/vendor/README.md', root), 'utf8');
  for (const f of readdirSync(new URL('app/vendor/tesseract-6.0.1/', root))) {
    const sum = createHash('sha256').update(bytes('app/vendor/tesseract-6.0.1/' + f)).digest('hex');
    assert.ok(table.includes('`tesseract-6.0.1/' + f + '`') && table.includes('`' + sum + '`'), `${f} matches its row in app/vendor/README.md`);
  }
});

test('the demo contracts are the sample files, word for word', async () => {
  const seed = readFileSync(new URL('supabase/seed/demo_contracts.sql', root), 'utf8');
  for (const f of ['sample-contract.pdf', 'sample-contract-draft.docx']) assert.ok(seed.includes(createHash('sha256').update(bytes('app/samples/' + f)).digest('hex')), `${f} changed: rebuild supabase/seed/demo_contracts.sql`);
  assert.ok(seed.includes((await readOffice(bytes('app/samples/sample-contract-draft.docx'))).text));
});

test('nothing here sends a document to anyone', () => {
  for (const f of ['app/doc-read.js', 'app/doc-scan.js']) {
    const s = readFileSync(new URL(f, root), 'utf8');
    assert.doesNotMatch(s, /https?:\/\//, `${f} names no outside address`);
    assert.doesNotMatch(s, /ai_check|functions\.invoke/, `${f} calls no AI`);
  }
  assert.doesNotMatch(readFileSync(new URL('app/doc-read.js', root), 'utf8'), /xlsx-0\.18\.5/, 'the spreadsheet library never opens a file from outside');
});
