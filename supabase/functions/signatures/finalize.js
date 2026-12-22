// Builds the sealed copy of a signed envelope: the original PDF with every field drawn in, then a certificate of
// completion (who signed, how they proved who they were, when they agreed to sign electronically, and the whole audit
// trail with its hash chain). Plain JavaScript with pdf-lib passed in, so Deno (the signatures function) and Node (the
// tests) run the same code. Layout follows SignuDoc's certificate (github.com/NYLLON-SOFTWARE/SignuDoc, MIT).

const LETTER = [612, 792];
const MARGIN = 54;

// Helvetica can only draw WinAnsi characters. Anything else becomes "?" rather than failing the seal.
export function winAnsi(s) {
  return String(s ?? '').replace(/[‘’]/g, "'").replace(/[“”]/g, '"').replace(/[–—]/g, '-')
    .replace(/•/g, '*').replace(/[^\x20-\x7E\xA0-\xFF\n]/g, '?');
}

export function when(iso, tz) {
  if (!iso) return '';
  try {
    return new Intl.DateTimeFormat('en-US', { timeZone: tz || 'America/Chicago', year: 'numeric', month: 'short', day: 'numeric',
      hour: 'numeric', minute: '2-digit', second: '2-digit', timeZoneName: 'short' }).format(new Date(iso));
  } catch { return String(iso); }
}

// A field's box in PDF points (origin bottom-left) from its fractions of the page (origin top-left).
export function box(field, pageW, pageH) {
  const w = Number(field.w) * pageW, h = Number(field.h) * pageH;
  return { x: Number(field.x) * pageW, y: pageH - Number(field.y) * pageH - h, w, h };
}

function dataUrlBytes(url) {
  const b64 = String(url).split(',')[1] || '';
  if (typeof atob === 'function') return Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  return Uint8Array.from(Buffer.from(b64, 'base64'));
}

function wrap(text, font, size, width) {
  const out = [];
  for (const para of winAnsi(text).split('\n')) {
    let line = '';
    for (const word of para.split(/\s+/)) {
      const next = line ? line + ' ' + word : word;
      if (font.widthOfTextAtSize(next, size) <= width) { line = next; continue; }
      if (line) out.push(line);
      // a single word longer than the line (a hash) is cut
      let w = word;
      while (font.widthOfTextAtSize(w, size) > width && w.length > 1) {
        let n = w.length; while (n > 1 && font.widthOfTextAtSize(w.slice(0, n), size) > width) n--;
        out.push(w.slice(0, n)); w = w.slice(n);
      }
      line = w;
    }
    out.push(line);
  }
  return out;
}

export async function buildSealedPdf(PDFLib, srcBytes, input, { beforeSave } = {}) {
  const { PDFDocument, StandardFonts, rgb } = PDFLib;
  const doc = await PDFDocument.load(srcBytes, { updateMetadata: false });
  const font = await doc.embedFont(StandardFonts.Helvetica);
  const bold = await doc.embedFont(StandardFonts.HelveticaBold);
  const ink = rgb(0.05, 0.1, 0.25), grey = rgb(0.4, 0.42, 0.46), line = rgb(0.82, 0.84, 0.88);
  const people = Object.fromEntries((input.recipients || []).map(r => [r.id, r]));
  const images = new Map();
  const png = async url => { if (!images.has(url)) images.set(url, await doc.embedPng(dataUrlBytes(url))); return images.get(url); };
  const pages = doc.getPages();

  // 1. Every field, where it was placed
  for (const f of input.fields || []) {
    const page = pages[f.page - 1];
    if (!page) continue;
    const { width: pw, height: ph } = page.getSize();
    const b = box(f, pw, ph), who = people[f.recipient] || {};
    if (f.kind === 'Signature' || f.kind === 'Initials') {
      const url = f.kind === 'Signature' ? who.signature_png : who.initials_png;
      if (!url) continue;
      const img = await png(url);
      const s = Math.min(b.w / img.width, b.h / img.height);
      page.drawImage(img, { x: b.x + (b.w - img.width * s) / 2, y: b.y + (b.h - img.height * s) / 2, width: img.width * s, height: img.height * s });
    } else if (f.value) {
      const text = f.kind === 'Checkbox' ? 'X' : winAnsi(f.value);
      let size = Math.max(6, Math.min(12, b.h * 0.7));
      while (size > 6 && font.widthOfTextAtSize(text, size) > b.w) size -= 0.5;
      page.drawText(text, { x: b.x + (f.kind === 'Checkbox' ? (b.w - font.widthOfTextAtSize(text, size)) / 2 : 1), y: b.y + (b.h - size) / 2 + size * 0.22, size, font, color: ink });
    }
  }
  // a small line on every page saying the document was signed through K12 Stack, with the envelope's id
  for (const p of pages) p.drawText(winAnsi(`Signed electronically through K12 Stack. Envelope ${input.id}`), { x: 18, y: 8, size: 6, font, color: grey });

  // 2. The certificate of completion
  let page, y;
  const newPage = () => { page = doc.addPage(LETTER); y = LETTER[1] - MARGIN; };
  const need = h => { if (y - h < MARGIN) newPage(); };
  const text = (s, { size = 10, f = font, color = ink, x = MARGIN, width = LETTER[0] - MARGIN * 2, gap = 3 } = {}) => {
    for (const l of wrap(s, f, size, width)) { need(size + gap); page.drawText(l, { x, y: y - size, size, font: f, color }); y -= size + gap; }
  };
  const rule = () => { need(10); page.drawLine({ start: { x: MARGIN, y: y - 4 }, end: { x: LETTER[0] - MARGIN, y: y - 4 }, thickness: 0.6, color: line }); y -= 12; };
  const pair = (k, v) => {
    const lines = wrap(v ?? '', font, 9.5, LETTER[0] - MARGIN * 2 - 150);
    need(lines.length * 12.5 + 2);
    page.drawText(winAnsi(k), { x: MARGIN, y: y - 9.5, size: 9.5, font: bold, color: grey });
    lines.forEach((l, i) => page.drawText(l, { x: MARGIN + 150, y: y - 9.5 - i * 12.5, size: 9.5, font, color: ink }));
    y -= lines.length * 12.5 + 2;
  };

  newPage();
  text('Certificate of completion', { size: 20, f: bold });
  text(input.district || '', { size: 11, color: grey, gap: 10 });
  rule();
  pair('Document', input.title);
  pair('Envelope', input.id);
  pair('Original file', `${input.file?.name || 'document.pdf'}, ${(input.file?.pages || []).length} page(s)`);
  pair('Original SHA-256', input.file?.sha256 || '');
  pair('Sent by', [input.from?.name, input.from?.email].filter(Boolean).join(', '));
  pair('Sent', when(input.sent_at, input.tz));
  pair('Completed', when(input.completed_at, input.tz));
  if (input.seal) pair('Digital seal', `Sealed by ${input.seal.subject}. Certificate SHA-256 ${input.seal.fingerprint}. Your PDF reader checks the seal: it shows whether anything changed after sealing.`);
  pair('Audit trail', input.chain_ok ? `Intact: ${(input.events || []).length} entries, each holding the hash of the one before it.` : 'WARNING: the audit trail did not check out when this copy was made.');
  y -= 8;

  text('Signers', { size: 13, f: bold, gap: 6 });
  for (const r of (input.recipients || []).filter(r => r.role === 'Signer')) {
    rule();
    const top = y;
    text(`${r.name}${r.title ? ` (${r.title})` : ''}`, { size: 11, f: bold, width: 320 });
    text(r.email, { size: 9.5, color: grey, width: 320, gap: 6 });
    if (r.signature_png && y > top - 42) y = top - 42;
    pair('Signing step', String(r.step));
    pair('Identity check', { Link: 'The emailed link', 'Access code': 'Emailed link and an access code given by the sender', 'Email code': 'Emailed link and a one-time code sent to the same address', 'Sign-in': 'Emailed link and the district account sign-in' }[r.verify] || r.verify);
    pair('Agreed to sign electronically', `${when(r.consent_at, input.tz)} (disclosure SHA-256 ${r.consent_sha256 || ''})`);
    pair('Opened', when(r.viewed_at, input.tz));
    pair('Signed', `${when(r.signed_at, input.tz)}, ${r.method || ''} signature`);
    pair('From', [r.ip, r.agent].filter(Boolean).join(' · ') || 'not recorded');
    if (r.signature_png) {
      const img = await png(r.signature_png);
      const s = Math.min(150 / img.width, 34 / img.height);
      page.drawRectangle({ x: LETTER[0] - MARGIN - 160, y: top - 36, width: 160, height: 40, borderColor: line, borderWidth: 0.6 });
      page.drawImage(img, { x: LETTER[0] - MARGIN - 155, y: top - 33, width: img.width * s, height: img.height * s });
    }
    y -= 4;
  }
  const copies = (input.recipients || []).filter(r => r.role === 'Copy');
  if (copies.length) { y -= 6; text('Received a copy', { size: 13, f: bold, gap: 6 }); for (const r of copies) text(`${r.name}, ${r.email}`, { size: 9.5 }); }

  y -= 10;
  text('Audit trail', { size: 13, f: bold, gap: 6 });
  rule();
  for (const e of input.events || []) {
    text(`${e.seq}. ${when(e.at, input.tz)} - ${e.event}${e.by ? ` - ${e.by}` : ''}`, { size: 9, f: bold, gap: 2 });
    if (e.detail) text(e.detail, { size: 8.5, x: MARGIN + 14, width: LETTER[0] - MARGIN * 2 - 14, gap: 2 });
    text(`hash ${e.hash}${e.ip ? `   ip ${e.ip}` : ''}`, { size: 7, color: grey, x: MARGIN + 14, width: LETTER[0] - MARGIN * 2 - 14, gap: 5 });
  }
  y -= 8;
  rule();
  text(`Check this copy: the district records the SHA-256 fingerprint of this file when it is sealed. Anyone can drop a copy on ${input.verify_url} to confirm it is exactly the file the district produced; the file never leaves their device. Electronic signatures: Texas Business and Commerce Code chapter 322 (Uniform Electronic Transactions Act) and 15 U.S.C. 7001. This certificate is not legal advice.`, { size: 8.5, color: grey });

  doc.setTitle(winAnsi(`${input.title} (signed)`));
  doc.setProducer('K12 Stack Signatures');
  doc.setCreator('K12 Stack');
  doc.setModificationDate(input.completed_at ? new Date(input.completed_at) : new Date());
  if (beforeSave) beforeSave(doc);
  return await doc.save({ useObjectStreams: false });
}

/** A stored PDF is named by its SHA-256, which is what the record, the contract review and the signers rely on. The browser
 *  chose that name, so the bytes are checked against it before anyone reads or signs them. A demo paper has no such name. */
export async function sameFile(path, bytes) {
  const want = String(path).match(/([0-9a-f]{64})\.pdf$/)?.[1];
  if (want && await sha256Hex(bytes) !== want) throw new Error('The stored file is not the one this envelope was made for. Void it and send the right file.');
  return bytes;
}

export async function sha256Hex(bytes) {
  const d = await crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(d)].map(b => b.toString(16).padStart(2, '0')).join('');
}
