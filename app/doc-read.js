// Reads the words in a file a person picked, on their own device: a PDF, a Word, Excel or PowerPoint file, a photo or a
// scan. Nothing is sent anywhere to be read. The phone does the same (ios K12StackCore OfficeText, DocumentReader), so a
// file reads the same way in both places. Used by app/doc-scan.js.
//
// The file came from someone else, so nothing in it is trusted. What it is comes from its first bytes, not its name;
// Office files are unpacked by the small reader below within fixed limits (never by the spreadsheet library the Import
// screen uses for a district's own files); a file with macros or a password is refused; and the words are only words.
//
// Libraries load only when a file needs them: pdf.js for a PDF, and the text recognizer (tesseract.js, about 7 MB, kept
// by the browser after the first time) for a photo or a scanned page. Both are served from app/vendor.

export const ACCEPT = '.pdf,.docx,.xlsx,.pptx,image/*,application/pdf,application/vnd.openxmlformats-officedocument.wordprocessingml.document,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet,application/vnd.openxmlformats-officedocument.presentationml.presentation';
export const TYPES = { pdf: 'application/pdf', png: 'image/png', jpg: 'image/jpeg', heic: 'image/heic', webp: 'image/webp',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  pptx: 'application/vnd.openxmlformats-officedocument.presentationml.presentation' };
const MOST_BYTES = 10 * 1024 * 1024;      // the district bucket's limit
const MOST_UNPACKED = 40 * 1024 * 1024, MOST_ENTRIES = 2000, MOST_SCANNED = 15;

// The words say what to do with the file. One that only looks damaged may still be attached by hand (doc-scan.js), so it isn't refused for good
const refuse = m => { throw Object.assign(new Error(m), m === DAMAGED ? {} : { kind: 'refused' }); };
const NOT_TAKEN = 'K12 Stack takes a PDF, a photo, or a Word, Excel or PowerPoint file. Save this one as a PDF and send that.';
const DAMAGED = 'That file could not be read. Open it, save it again, and try once more.';

/** What a file is, by its first bytes. */
export function sniff(b, name = '') {
  const at = (i, s) => [...s].every((c, n) => b[i + n] === c.charCodeAt(0));
  for (let i = 0; i < Math.min(b.length - 4, 1024); i++) if (at(i, '%PDF-')) return 'pdf';
  if (b[0] === 0x89 && at(1, 'PNG')) return 'png';
  if (b[0] === 0xFF && b[1] === 0xD8 && b[2] === 0xFF) return 'jpg';
  if (at(0, 'RIFF') && at(8, 'WEBP')) return 'webp';
  if (at(4, 'ftyp') && ['heic', 'heix', 'hevc', 'mif1', 'msf1', 'heim'].some(k => at(8, k))) return 'heic';
  if (b[0] === 0xD0 && b[1] === 0xCF && b[2] === 0x11 && b[3] === 0xE0) refuse(/\.(docx|xlsx|pptx)$/i.test(name)
    ? 'That file has a password. Save a copy without one, or save it as a PDF.' : 'That is an older Office file. Save it as a PDF, or as .docx, .xlsx or .pptx.');
  if (at(0, 'PK')) return 'zip';
  return null;
}

/** Tax ids, card numbers and bank account numbers, covered before the words leave this page. The server covers the same
 *  ones again before it keeps a contract's words (_contract_words, 0311). */
export const cover = t => String(t || '')
  .replace(/(?<![0-9])[0-9]{3}-[0-9]{2}-[0-9]{4}(?![0-9])/g, '(covered)')
  .replace(/(?<![0-9-])[0-9]{2}-[0-9]{7}(?![0-9])/g, '(covered)')
  .replace(/(?<![0-9])([0-9]{4}[ -]?){3}[0-9]{1,4}(?![0-9])/g, '(covered)')
  .replace(/((routing|account|aba)\s*(no\.?|number|num\.?|#)?\s*:?\s*)[0-9-]{6,17}(?![0-9])/gi, '$1(covered)');

// ---------------------------------------------------------------- Office files
const u16 = (b, i) => b[i] | b[i + 1] << 8, u32 = (b, i) => (u16(b, i) | u16(b, i + 2) << 16) >>> 0;

/** A zip's parts, by its central directory. part(name) unpacks one, never past the size it declared or the shared limit. */
export function unzip(b) {
  let end = b.length - 22;
  const stop = Math.max(0, end - 65535);
  while (end >= stop && u32(b, end) !== 0x06054b50) end--;
  if (end < stop || end < 0) refuse(DAMAGED);
  const count = u16(b, end + 10), parts = new Map();
  let at = u32(b, end + 16), left = MOST_UNPACKED;
  if (!count || at >= b.length) refuse(DAMAGED);
  if (count > MOST_ENTRIES) refuse('That file holds too much for K12 Stack to read. Save it as a PDF and send that.');
  for (let i = 0; i < count; i++) {
    if (at + 46 > b.length || u32(b, at) !== 0x02014b50) refuse(DAMAGED);
    if (u16(b, at + 8) & 1) refuse('That file has a password. Save a copy without one, or save it as a PDF.');
    const n = u16(b, at + 28), next = at + 46 + n + u16(b, at + 30) + u16(b, at + 32);
    if (next > b.length) refuse(DAMAGED);
    parts.set(new TextDecoder().decode(b.subarray(at + 46, at + 46 + n)), { how: u16(b, at + 10), packed: u32(b, at + 20), size: u32(b, at + 24), at: u32(b, at + 42) });
    at = next;
  }
  return { names: [...parts.keys()], async part(name) {
    const e = parts.get(name);
    if (!e) return null;
    if (e.size > left) refuse('That file unpacks to more than K12 Stack reads. Save it as a PDF and send that.');
    left -= e.size;
    if (e.at + 30 > b.length || u32(b, e.at) !== 0x04034b50) refuse(DAMAGED);
    const from = e.at + 30 + u16(b, e.at + 26) + u16(b, e.at + 28);
    if (from + e.packed > b.length) refuse(DAMAGED);
    const raw = b.subarray(from, from + e.packed);
    if (e.how === 0) return raw;
    if (e.how !== 8) refuse(DAMAGED);
    const out = new Uint8Array(e.size); let got = 0;
    const r = new Blob([raw]).stream().pipeThrough(new DecompressionStream('deflate-raw')).getReader();
    try {
      for (;;) { const { done, value } = await r.read(); if (done) break; if (got + value.length > e.size) refuse(DAMAGED); out.set(value, got); got += value.length; }
    } catch { r.cancel().catch(() => {}); refuse(DAMAGED); }
    return got === e.size ? out : refuse(DAMAGED);
  } };
}

const ENT = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" };
const words = s => s.replace(/&(#x?[0-9a-f]+|[a-z]+);/gi, (m, e) => e[0] !== '#' ? ENT[e] ?? m
  : String.fromCodePoint(Math.min(0x10FFFF, parseInt(e[1] === 'x' ? e.slice(2) : e.slice(1), e[1] === 'x' ? 16 : 10) || 32)));
/** Walks an XML part as data. A document type, which a real Office part never has, is refused. */
function walk(bytes, { open = () => {}, close = () => {}, text = () => {} }) {
  if (!bytes) return;
  const x = new TextDecoder().decode(bytes);
  if (/<!(DOCTYPE|ENTITY)/i.test(x)) refuse(DAMAGED);
  for (const m of x.matchAll(/<!--[\s\S]*?-->|<!\[CDATA\[([\s\S]*?)\]\]>|<\?[\s\S]*?\?>|<(\/?)([\w.-]+:)?([\w.-]+)((?:"[^"]*"|'[^']*'|[^>"'])*?)(\/?)>|([^<]+)/g)) {
    if (m[7] != null) text(words(m[7])); else if (m[1] != null) text(m[1]);
    else if (m[4]) {
      if (m[2]) close(m[4]);
      else { open(m[4], k => { const a = m[5].match(new RegExp(`(?:^|\\s)(?:[\\w.-]+:)?${k}\\s*=\\s*(?:"([^"]*)"|'([^']*)')`)); return a ? words(a[1] ?? a[2]) : null; }); if (m[6]) close(m[4]); }
    }
  }
}

/** A line for each paragraph, and a table row on one line with its cells apart. */
function paragraphs(bytes) {
  let out = '', on = false, cells = 0, old = 0, tracked = 0;
  walk(bytes, {
    open(n) { if (n === 'Fallback') old++; else if (n === 't') on = true; else if (n === 'tab') out += '\t'; else if (n === 'br' || n === 'cr') out += cells ? ' ' : '\n';
      else if (n === 'tc') cells++; else if (['ins', 'del', 'moveFrom', 'moveTo'].includes(n) && !old) tracked++; },
    close(n) { if (n === 'Fallback') old--; else if (n === 't') on = false; else if (n === 'p') out += cells ? ' ' : '\n'; else if (n === 'tc') { cells--; out += '\t'; } else if (n === 'tr') out += cells ? ' ' : '\n'; },
    text(s) { if (on && !old) out += s; } });
  return { text: out.split('\n').map(l => l.trim()).filter(Boolean).join('\n'), tracked };
}

const usd = n => n.toLocaleString('en-US', { style: 'currency', currency: 'USD' });
function cellKind(code) {
  const bare = code.toLowerCase().replace(/\[\$([^\]-]*)[^\]]*\]/g, '$1').replace(/\[[^\]]*\]/g, '');
  if (bare.includes('$')) return 'money';
  const f = bare.replace(/"[^"]*"/g, '');
  return f.includes('yy') || (f.includes('d') && f.includes('m')) ? 'day' : f.includes('0.00') && !f.includes('%') && !f.includes('0.000') ? 'cents' : '';
}
const BUILT_IN = { 5: 'money', 6: 'money', 7: 'money', 8: 'money', 42: 'money', 44: 'money', 2: 'cents', 4: 'cents', 39: 'cents', 40: 'cents', 43: 'cents', 14: 'day', 15: 'day', 16: 'day', 17: 'day', 22: 'day' };
function shown(v, kind) {
  const n = Number(v);
  if (v.trim() === '' || !Number.isFinite(n) || Math.abs(n) >= 1e12) return v;
  if (kind === 'money') return usd(n);
  if (kind === 'cents') return usd(n).replace('$', '');
  if (kind === 'day' && n >= 1 && n < 80000) return new Date((Math.floor(n) - 25569) * 864e5).toISOString().slice(0, 10);
  return v;
}

async function sheets(zip, names) {
  const shared = []; let cur = '', on = false, ph = false;
  walk(await zip.part('xl/sharedStrings.xml'), { open(n) { if (n === 'si') cur = ''; else if (n === 'rPh') ph = true; else if (n === 't') on = !ph; },
    close(n) { if (n === 'si') shared.push(cur); else if (n === 'rPh') ph = false; else if (n === 't') on = false; }, text(s) { if (on) cur += s; } });
  const fmts = {}, kinds = []; let xfs = false;
  walk(await zip.part('xl/styles.xml'), { open(n, a) { if (n === 'numFmt') fmts[a('numFmtId')] = cellKind(a('formatCode') || ''); else if (n === 'cellXfs') xfs = true;
    else if (n === 'xf' && xfs) { const id = a('numFmtId'); kinds.push(fmts[id] ?? BUILT_IN[id] ?? ''); } }, close(n) { if (n === 'cellXfs') xfs = false; } });
  const lines = [];
  for (const name of names) {
    let row = [], v = '', type = '', style = 0, read = false;
    walk(await zip.part(name), {
      open(n, a) { if (n === 'row') row = []; else if (n === 'c') { v = ''; type = a('t') || ''; style = +a('s') || 0; } else if (n === 'v' || n === 't') read = true; },
      close(n) { if (n === 'v' || n === 't') read = false; else if (n === 'c') row.push(type === 's' ? shared[+v] ?? '' : type && type !== 'n' ? v : shown(v, kinds[style]));
        else if (n === 'row') { const l = row.join('\t').trim(); if (l) lines.push(l); } },
      text(s) { if (read) v += s; } });
  }
  return lines.join('\n');
}

/** An Office file, opened. One with macros in it is refused, whether its words are read or not. */
async function safeZip(b) {
  const zip = unzip(b), types = await zip.part('[Content_Types].xml');
  if (zip.names.some(n => /vbaproject\.bin$/i.test(n)) || (types && /macroenabled/i.test(new TextDecoder().decode(types)))) refuse('That file has macros in it, so K12 Stack does not take it. Save it as a PDF and send that.');
  return zip;
}
/** The words of a Word, Excel or PowerPoint file: { ext, text, pages: {count, unread, tracked, comments} }. */
export async function readOffice(b) {
  const zip = await safeZip(b);
  const numbered = p => zip.names.map(n => [n.match(new RegExp('^' + p + '(\\d+)\\.xml$'))?.[1], n]).filter(x => x[0]).sort((x, y) => x[0] - y[0]).map(x => x[1]);
  if (zip.names.includes('word/document.xml')) {
    const w = paragraphs(await zip.part('word/document.xml')); let comments = 0;
    walk(await zip.part('word/comments.xml'), { open(n) { if (n === 'comment') comments++; } });
    return { ext: 'docx', text: w.text, pages: { count: 1, unread: w.text ? 0 : 1, tracked: w.tracked, comments } };
  }
  const sh = numbered('xl/worksheets/sheet'), sl = numbered('ppt/slides/slide');
  if (sh.length) { const text = await sheets(zip, sh); return { ext: 'xlsx', text, pages: { count: sh.length, unread: text ? 0 : sh.length } }; }
  if (sl.length) { const t = []; for (const n of sl) t.push(paragraphs(await zip.part(n)).text); return { ext: 'pptx', text: t.filter(Boolean).join('\n'), pages: { count: sl.length, unread: t.filter(x => !x).length } }; }
  return refuse(NOT_TAKEN);
}

// ---------------------------------------------------------------- PDFs, photos and scans
/** The lines of a PDF page, top to bottom, from where each piece of text sits. */
export function pageLines(items) {
  const rows = [];
  for (const i of items) {
    if (!i.str || !i.str.trim()) continue;
    const x = i.transform[4], y = i.transform[5], h = Math.abs(i.transform[3]) || i.height || 10;
    const row = rows.find(r => Math.abs(r.y - y) <= Math.max(2, h * 0.35));
    (row || (rows.push({ y, bits: [] }), rows.at(-1))).bits.push({ x, end: x + (i.width || 0), s: i.str });
  }
  return rows.sort((a, b) => b.y - a.y).map(r => { let out = '', end = null;
    for (const p of r.bits.sort((a, b) => a.x - b.x)) { out += end == null ? p.s : p.x - end > 12 ? '   ' + p.s : p.x - end > 0.8 && !/\s$/.test(out) ? ' ' + p.s : p.s; end = p.end; }
    return out.trim(); }).filter(Boolean).join('\n');
}

const V = '/app/vendor/tesseract-6.0.1/';
let engine = null;
/** The text recognizer. It runs in the browser, from files this site serves. */
async function recognizer() {
  engine ||= (async () => {
    const T = (await import(V + 'tesseract.esm.min.js')).default;
    return T.createWorker('eng', 1, { workerPath: V + 'worker.min.js', corePath: V + 'tesseract-core-simd-lstm.js', langPath: V.slice(0, -1), workerBlobURL: false });
  })().catch(e => { engine = null; throw e; });
  return engine;
}
const scan = async img => (await (await recognizer()).recognize(img)).data.text.trim();

async function readPdf(b, say) {
  const { openPdf } = await import('./sigkit.js');
  let doc;
  try { doc = await openPdf(b.slice()); } catch (e) { refuse(/password/i.test(e?.name + e?.message) ? 'That PDF has a password. Save a copy without one and send that.' : DAMAGED); }
  const out = []; let unread = 0, scanned = 0;
  for (let i = 1; i <= doc.numPages; i++) {
    const page = await doc.getPage(i);
    let t = pageLines((await page.getTextContent()).items);
    if (t.replace(/\s/g, '').length < 25 && scanned < MOST_SCANNED) {
      scanned++; say(`Reading page ${i} of ${doc.numPages}`);
      const c = document.createElement('canvas'), base = page.getViewport({ scale: 1 }), vp = page.getViewport({ scale: Math.min(3, 2200 / Math.max(base.width, base.height)) });
      c.width = vp.width; c.height = vp.height;
      await page.render({ canvasContext: c.getContext('2d'), viewport: vp }).promise;
      try { t = await scan(c) || t; } catch { /* the page is counted as unread */ }
    }
    if (t.replace(/\s/g, '').length < 10) unread++;
    out.push(t);
  }
  return { ext: 'pdf', text: out.join('\n'), pages: { count: doc.numPages, unread } };
}

async function readImage(file, ext, say) {
  say('Reading the picture');
  let text = '';
  try {
    const pic = await createImageBitmap(file), k = Math.min(1, 2600 / Math.max(pic.width, pic.height)), c = document.createElement('canvas');
    c.width = pic.width * k; c.height = pic.height * k; c.getContext('2d').drawImage(pic, 0, 0, c.width, c.height);
    text = await scan(c);
  } catch { /* some browsers cannot open every picture: the person chooses what it is */ }
  return { ext, text, pages: { count: 1, unread: text.replace(/\s/g, '').length < 10 ? 1 : 0 } };
}

const bytesOf = async file => {
  if (!file?.size) refuse('That file is empty.');
  if (file.size > MOST_BYTES) refuse('That file is larger than 10 MB. Save a smaller copy and send that.');
  const b = new Uint8Array(await file.arrayBuffer()), kind = sniff(b, file.name);
  if (!kind) refuse(NOT_TAKEN);
  return { b, kind };
};
const whole = async (file, b, r) => ({ ...r, text: cover(r.text), sha256: [...new Uint8Array(await crypto.subtle.digest('SHA-256', b))].map(x => x.toString(16).padStart(2, '0')).join(''),
  name: file.name || 'document', file: new File([b], `document.${r.ext}`, { type: TYPES[r.ext] }) });

/** The file as it is, with no words read: for somebody who says themselves what it is. The same files are refused. */
export async function asItIs(file) {
  const { b, kind } = await bytesOf(file);
  let ext = kind;
  if (kind === 'zip') { const { names } = await safeZip(b); ext = names.includes('word/document.xml') ? 'docx' : names.some(n => n.startsWith('xl/worksheets/')) ? 'xlsx' : names.some(n => n.startsWith('ppt/slides/')) ? 'pptx' : refuse(NOT_TAKEN); }
  return whole(file, b, { ext, text: '', pages: { count: 1, unread: 0 } });
}

/** Read a file: { file, ext, name, sha256, text (covered), pages }. say(line) hears what is happening. */
export async function readDocument(file, say = () => {}) {
  const { b, kind } = await bytesOf(file);
  say('Reading the file');
  const r = kind === 'pdf' ? await readPdf(b, say) : kind === 'zip' ? await readOffice(b) : await readImage(file, kind, say);
  return whole(file, b, r);
}
