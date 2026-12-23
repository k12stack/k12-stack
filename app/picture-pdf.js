// A PDF that holds pictures of pages and nothing else (migration 0371): how a redacted record is made, and how it is
// checked. The browser draws each page of the original as a picture, paints the marked boxes over it in the picture
// itself, and hands the pictures here. Nothing of the original file is copied: no words, fonts, layers, comments,
// attachments, form fields or file details, because there is no place in this file for any of them.
//
// The check is strict on purpose. It takes the pictures back out, builds the file again from them alone, and compares
// every byte. A file with anything else in it, anywhere, is not the same file. The same check runs when the copy is
// made (app/pages/public-information-release.js) and on the server before each download (pir-release).
// app/picture-pdf.js is a byte-for-byte copy of this file, for the browser; app/tests/picture-pdf.test.mjs keeps them the same.

const text = s => { const b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i) & 255; return b; };
const latin = (b, from, to) => { let s = ''; for (let i = from; i < Math.min(to, b.length); i++) s += String.fromCharCode(b[i]); return s; };
const join = parts => { const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0)); let at = 0; for (const p of parts) { out.set(p, at); at += p.length; } return out; };
const num = n => String(Math.round(Number(n) * 100) / 100);

// The segments of a JPEG: only what draws the picture. Comments, camera details, profiles and thumbnails are not kept.
const DRAWS = m => m === 0xdb || m === 0xc4 || m === 0xdd || m === 0xda || (m >= 0xc0 && m <= 0xc2);
function* segments(b) {
  if (b[0] !== 0xff || b[1] !== 0xd8) throw new Error('Not a JPEG picture.');
  let at = 2;
  for (;;) {
    if (b[at] !== 0xff) throw new Error('The picture is damaged.');
    const m = b[at + 1];
    if (m === 0xd9) { yield { m, from: at, to: at + 2 }; return; }
    let to = at + 2 + ((b[at + 2] << 8) | b[at + 3]);
    if (m === 0xda) while (to < b.length && !(b[to] === 0xff && b[to + 1] !== 0 && !(b[to + 1] >= 0xd0 && b[to + 1] <= 0xd7))) to++;   // the picture's own data
    if (!(to > at + 2) || to >= b.length) throw new Error('The picture is damaged.');
    yield { m, from: at, to };
    at = to;
  }
}
/** The same picture with everything but the picture taken out. */
export function cleanJpeg(bytes) {
  const parts = [text('\xff\xd8')];
  for (const s of segments(bytes)) if (DRAWS(s.m) || s.m === 0xd9) parts.push(bytes.subarray(s.from, s.to));
  return join(parts);
}
/** { width, height } of a clean picture; throws when it holds anything but the picture. */
export function pictureSize(b) {
  let size = null, end = 0;
  for (const s of segments(b)) {
    if (!DRAWS(s.m) && s.m !== 0xd9) throw new Error('The picture carries something besides the picture.');
    if (s.m >= 0xc0 && s.m <= 0xc2) {
      if (b[s.from + 4] !== 8 || b[s.from + 9] !== 3 || size) throw new Error('Not a picture this file can hold.');
      size = { height: (b[s.from + 5] << 8) | b[s.from + 6], width: (b[s.from + 7] << 8) | b[s.from + 8] };
    }
    end = s.to;
  }
  if (!size || !size.width || !size.height || end !== b.length) throw new Error('The picture carries something besides the picture.');
  return size;
}

/** pages: [{ jpeg: Uint8Array, w, h }] with w and h in points. Returns the PDF's bytes. The same pages always give the same bytes. */
export function buildPicturePdf(pages) {
  if (!pages.length) throw new Error('A record has at least one page.');
  const parts = [], offsets = []; let at = 0;
  const put = b => { parts.push(b); at += b.length; }, say = s => put(text(s));
  const obj = (n, s) => { offsets[n] = at; say(`${n} 0 obj\n${s}`); };
  say('%PDF-1.4\n%\xe2\xe3\xcf\xd3\n');
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
  obj(2, `<< /Type /Pages /Count ${pages.length} /Kids [${pages.map((_, i) => `${3 + i * 3} 0 R`).join(' ')}] >>\nendobj\n`);
  pages.forEach((p, i) => {
    const n = 3 + i * 3, w = num(p.w), h = num(p.h), { width, height } = pictureSize(p.jpeg), draw = `q ${w} 0 0 ${h} 0 0 cm /P Do Q`;
    obj(n, `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${w} ${h}] /Resources << /XObject << /P ${n + 1} 0 R >> >> /Contents ${n + 2} 0 R >>\nendobj\n`);
    obj(n + 1, `<< /Type /XObject /Subtype /Image /Width ${width} /Height ${height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ${p.jpeg.length} >>\nstream\n`);
    put(p.jpeg); say('\nendstream\nendobj\n');
    obj(n + 2, `<< /Length ${draw.length} >>\nstream\n${draw}\nendstream\nendobj\n`);
  });
  const start = at, count = offsets.length;
  say(`xref\n0 ${count}\n0000000000 65535 f \n${offsets.slice(1).map(o => `${String(o).padStart(10, '0')} 00000 n \n`).join('')}trailer\n<< /Size ${count} /Root 1 0 R >>\nstartxref\n${start}\n%%EOF\n`);
  return join(parts);
}

/** Whether a file is only pictures of pages: { ok, pages, why }. */
export function checkPicturePdf(bytes) {
  try {
    const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes), pages = [];
    const count = Number((latin(b, 0, 200).match(/\/Count (\d{1,4}) /) || [])[1] || 0);
    if (!count) return { ok: false, pages: 0, why: 'This is not a file made of page pictures.' };
    let at = 0;
    const find = s => { const t = text(s); outer: for (let i = at; i <= b.length - t.length; i++) { for (let k = 0; k < t.length; k++) if (b[i + k] !== t[k]) continue outer; return i; } return -1; };
    for (let i = 0; i < count; i++) {
      at = find(`\n${3 + i * 3} 0 obj\n`);
      const m = at < 0 ? null : latin(b, at, at + 600).match(/^\n\d+ 0 obj\n<< \/Type \/Page [^\n]*\/MediaBox \[0 0 ([\d.]+) ([\d.]+)\][^\n]*\nendobj\n\d+ 0 obj\n<< \/Type \/XObject [^\n]*\/Length (\d+) >>\nstream\n/);
      if (!m) return { ok: false, pages: 0, why: 'This is not a file made of page pictures.' };
      const from = at + m[0].length, to = from + Number(m[3]);
      pages.push({ jpeg: b.subarray(from, to), w: Number(m[1]), h: Number(m[2]) });
      at = to;
    }
    const again = buildPicturePdf(pages);
    if (again.length !== b.length || again.some((x, i) => x !== b[i])) return { ok: false, pages: 0, why: 'The file holds something besides its page pictures.' };
    return { ok: true, pages: count, why: null };
  } catch (e) { return { ok: false, pages: 0, why: String(e.message || e) }; }
}
