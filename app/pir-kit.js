// Public Information › Release (0371): the page, the marks on it, and the copy that goes out. Loaded with the Release
// screen only. Everything here runs in this browser: the record's words are never sent anywhere.
//
// How a redacted copy is made so that the words are gone, not covered:
//   1. each page of the original is drawn as a picture (pdf.js), at 200 dots an inch where the browser allows;
//   2. the marked boxes are painted black in the picture itself, so the dots that were there no longer exist;
//   3. a new PDF is written that holds only those pictures (picture-pdf.js). Nothing is copied from the original file,
//      so its words, layers, comments, attachments and file details have no way in;
//   4. the new file is read back: it must be only pictures, byte for byte; pdf.js must find no words in it; and every marked
//      box must be black. If any of the three fails there is no copy.
import { openPdf, sha256 } from './sigkit.js';
import { buildPicturePdf, cleanJpeg, checkPicturePdf } from './picture-pdf.js';
import { sb, rpc, whyNot } from './ui.js';

export { openPdf, sha256 };
export const BUCKET = 'public-records', MOST = 52428800;
const DPI = 200, DOTS = 16e6;   // some browsers draw nothing past about 16.7 million dots

/** The bytes of a file on a set: from the district's private store, or a demo paper served with the app. */
export async function fileBytes(file, which) {
  const a = await rpc('pir_file_open', { p_file: file, p_which: which });
  if (!a?.allowed) throw new Error(a?.reason || 'This file could not be opened.');
  return { ...a, bytes: await storedBytes(a) };
}
export async function storedBytes(a) {
  let buf;
  if (a.sample) { const r = await fetch(`/app/samples/${encodeURIComponent(a.sample)}`); if (!r.ok) throw new Error('This demo paper could not be opened.'); buf = await r.arrayBuffer(); }
  else { const { data, error } = await sb.storage.from(a.bucket || BUCKET).download(a.path); if (error) throw new Error('This file could not be opened. Try again.'); buf = await data.arrayBuffer(); }
  if (a.sha256 && await sha256(buf.slice(0)) !== a.sha256) throw new Error('The stored file is not the one that was recorded. Don\'t release it. Tell your district admin.');
  return new Uint8Array(buf);
}
/** Each page as it is seen: [{ w, h }] in points. */
export async function pagesOf(doc) {
  const out = [];
  for (let i = 1; i <= doc.numPages; i++) { const v = (await doc.getPage(i)).getViewport({ scale: 1 }); out.push({ w: Math.round(v.width * 100) / 100, h: Math.round(v.height * 100) / 100 }); }
  return out;
}
/** Keeps a new file in the district's private store, under the request and its own fingerprint. made: a copy made here. */
export async function store(request, bytes, made = false) {
  if (bytes.length > MOST) throw new Error('This file is over 50 MB. Split the record into smaller files.');
  const hash = await sha256(bytes.slice(0).buffer), path = await rpc('pir_file_path', { p_request: request, p_sha256: hash });
  if (!path) throw new Error(whyNot('The Public Information Office prepares records to go out. Ask them if you need this.'));
  const { error } = await sb.storage.from(BUCKET).upload(path, new Blob([bytes], { type: 'application/pdf' }), { contentType: 'application/pdf', upsert: false, madeHere: made });
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file could not be stored. Try again.');
  return { sha256: hash, bytes: bytes.length };
}

// The dots a mark covers, rounded outward so no edge of a letter is left.
const box = (m, c) => { const x = Math.max(Math.floor(m.x * c.width) - 2, 0), y = Math.max(Math.floor(m.y * c.height) - 2, 0);
  return [x, y, Math.min(Math.ceil((m.x + m.w) * c.width) + 2, c.width) - x, Math.min(Math.ceil((m.y + m.h) * c.height) + 2, c.height) - y]; };
async function draw(page, scale) {
  const v = page.getViewport({ scale }), c = document.createElement('canvas'); c.width = Math.floor(v.width); c.height = Math.floor(v.height);
  const g = c.getContext('2d', { willReadFrequently: true }); g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height);
  await page.render({ canvasContext: g, viewport: v }).promise;
  return { c, g };
}
/** The released copy of an original, with every mark taken out. Throws unless the new file passes every check. */
export async function redactedCopy(bytes, marks, said = () => {}) {
  const doc = await openPdf(bytes.slice(0)), pages = [];
  try {
    for (let i = 1; i <= doc.numPages; i++) {
      said(`Drawing page ${i} of ${doc.numPages}`);
      const page = await doc.getPage(i), one = page.getViewport({ scale: 1 });
      const { c, g } = await draw(page, Math.min(DPI / 72, Math.sqrt(DOTS / (one.width * one.height))));
      g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; g.fillStyle = '#000';
      for (const m of marks.filter(x => x.page === i)) g.fillRect(...box(m, c));
      const blob = await new Promise(ok => c.toBlob(ok, 'image/jpeg', 0.82));
      if (!blob) throw new Error(`Page ${i} could not be drawn. Nothing was made.`);
      pages.push({ jpeg: cleanJpeg(new Uint8Array(await blob.arrayBuffer())), w: one.width, h: one.height });
      c.width = c.height = 0; page.cleanup?.();
    }
  } finally { doc.destroy?.(); }
  const out = buildPicturePdf(pages);
  said('Checking the new file');
  await proveClean(out, marks, pages.length);
  return out;
}
/** Reads a redacted copy back and throws unless it is only pictures, holds no words, and is black under every mark. */
export async function proveClean(bytes, marks, count) {
  const k = checkPicturePdf(bytes);
  if (!k.ok || (count && k.pages !== count)) throw new Error(`The copy did not pass its check: ${k.why || 'a page is missing'}. Nothing was made.`);
  const doc = await openPdf(bytes.slice(0));
  try {
    for (let i = 1; i <= doc.numPages; i++) {
      const page = await doc.getPage(i), mine = marks.filter(m => m.page === i);
      if ((await page.getTextContent()).items.some(t => t.str?.trim()) || (await page.getAnnotations()).length) throw new Error(`Page ${i} of the copy still holds words. Nothing was made.`);
      if (!mine.length) continue;
      const { c, g } = await draw(page, 1);
      for (const m of mine) {
        const [x, y, w, h] = [m.x * c.width, m.y * c.height, m.w * c.width, m.h * c.height], a = Math.min(w, h) > 6 ? 1.5 : 0;
        const d = g.getImageData(Math.round(x + a), Math.round(y + a), Math.max(Math.floor(w - 2 * a), 1), Math.max(Math.floor(h - 2 * a), 1)).data;
        for (let p = 0; p < d.length; p += 4) if (d[p] + d[p + 1] + d[p + 2] > 180) throw new Error(`A marked part of page ${i} is not black in the copy. Nothing was made.`);
      }
    }
  } finally { doc.destroy?.(); }
}
/** Shows bytes in the browser's own PDF viewer, in a tab the click already opened (a browser blocks one opened later). */
export function show(tab, bytes, name) {
  if (!tab) return saveAs(bytes, name || 'record.pdf');
  const url = URL.createObjectURL(new Blob([bytes], { type: 'application/pdf' }));
  tab.location.href = url; setTimeout(() => URL.revokeObjectURL(url), 60000);
}
export function saveAs(bytes, name) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([bytes], { type: 'application/pdf' })); a.download = name; document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 60000);
}
