// What a young child turns in from the picture view (0692): a photo of the page, a drawing, or up to a minute of their voice.
// They have no account, so they can't store a file themselves: this looks at the bytes, takes everything out of a picture but
// the picture (a phone writes where it was taken into a photo), and stores it only where the database says. Plain JavaScript with
// the clients passed in, so Node can test it.
export const BUCKET = 'learning-files';
export const MOST = { photo: 6 * 1048576, drawing: 6 * 1048576, voice: 3 * 1048576 };
const PLACE = /^[0-9a-f-]{36}\/[0-9a-f-]{36}\/(work\/[0-9a-f-]{36}\/[0-9a-f-]{36}|shared)\/[0-9a-f]{64}\.[a-z0-9]{3,4}$/;
const TYPES = { jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png', webp: 'image/webp', gif: 'image/gif', wav: 'audio/wav', m4a: 'audio/mp4' };
const at = (b, o, s) => [...s].every((c, i) => b[o + i] === c.charCodeAt(0));

export async function sha256Hex(bytes) { return [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))].map(b => b.toString(16).padStart(2, '0')).join(''); }
/** What the bytes are, by the bytes, whatever anyone says they are. */
export function what(b) {
  if (b.length < 12) return null;
  if (b[0] === 0xFF && b[1] === 0xD8 && b[2] === 0xFF) return 'jpg';
  if (b[0] === 0x89 && at(b, 1, 'PNG\r\n\x1a\n')) return 'png';
  if (at(b, 0, 'RIFF') && at(b, 8, 'WAVE')) return 'wav';
  if (at(b, 4, 'ftyp')) return 'm4a';
  return null;
}
const join = parts => { const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0)); let o = 0; for (const p of parts) { out.set(p, o); o += p.length; } return out; };
/** A photo with nothing in it but the photo: no place, no time, no phone, no words. Null when it can't be read. */
export function cleanJpeg(b) {
  const out = [b.subarray(0, 2)]; let i = 2;
  while (i + 4 <= b.length) {
    if (b[i] !== 0xFF) return null;
    const m = b[i + 1]; if (m === 0xFF) { i++; continue; }
    const len = (b[i + 2] << 8) | b[i + 3]; if (len < 2 || i + 2 + len > b.length) return null;
    // 0xE0 is the plain header and 0xEE says how the colors are kept; every other note, and a comment, goes
    if (!((m >= 0xE1 && m <= 0xEF && m !== 0xEE) || m === 0xFE)) out.push(b.subarray(i, i + 2 + len));
    i += 2 + len;
    if (m === 0xDA) {                                   // the picture itself, to its end; anything after the end is dropped
      let e = i; while (e + 1 < b.length && !(b[e] === 0xFF && b[e + 1] === 0xD9)) e++;
      if (e + 1 >= b.length) return null;
      out.push(b.subarray(i, e + 2)); return join(out);
    }
  }
  return null;
}
const PNG_KEEP = new Set(['IHDR', 'PLTE', 'IDAT', 'IEND', 'tRNS', 'sRGB', 'gAMA', 'cHRM', 'pHYs']);
export function cleanPng(b) {
  const out = [b.subarray(0, 8)]; let i = 8;
  while (i + 12 <= b.length) {
    const len = ((b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3]) >>> 0, name = String.fromCharCode(...b.subarray(i + 4, i + 8));
    if (i + 12 + len > b.length) return null;
    if (PNG_KEEP.has(name)) out.push(b.subarray(i, i + 12 + len));
    i += 12 + len; if (name === 'IEND') return join(out);
  }
  return null;
}
function read(data) { try { return Uint8Array.from(atob(data), c => c.charCodeAt(0)); } catch { return null; } }
const no = (status, error, more = {}) => ({ status, body: { allowed: false, reason: error, ...more } });
const FAIL = 'That didn\'t work. Try again.';

/** ask(name, args) calls the database as a visitor with no sign-in; asOurs(name, args) as this service; put(path, bytes, type) stores, remove(path) takes it away. */
export async function add({ ask, asOurs, put, remove }, b) {
  if (typeof b?.session !== 'string' || !/^[0-9a-f]{96}$/.test(b.session) || !/^[0-9a-f-]{36}$/.test(b.item ?? '') || !Object.hasOwn(MOST, b.kind ?? '')) return no(400, FAIL);
  if (typeof b.data !== 'string' || b.data.length > MOST[b.kind] * 1.4) return no(413, 'That is too big. Try again.');
  let bytes = read(b.data); const ext = bytes && what(bytes);
  if (!ext || !{ photo: ['jpg'], drawing: ['png'], voice: ['wav', 'm4a'] }[b.kind].includes(ext)) return no(400, FAIL);
  if (ext === 'jpg') bytes = cleanJpeg(bytes); if (ext === 'png') bytes = cleanPng(bytes);
  if (!bytes || bytes.length > MOST[b.kind]) return no(400, FAIL);
  const args = { p_session: b.session, p_item: b.item, p_kind: b.kind, p_ext: ext, p_sha256: await sha256Hex(bytes), p_bytes: bytes.length, p_seconds: b.kind === 'voice' ? Math.round(+b.seconds || 0) : null };
  const place = await ask('public_picture_add', args);
  if (place.error) return no(502, FAIL);
  if (!place.data?.allowed) return { status: 200, body: place.data ?? { allowed: false, reason: FAIL } };
  if (place.data.stored) return { status: 200, body: { allowed: true, id: place.data.id } };
  if (!PLACE.test(place.data.path ?? '')) return no(502, FAIL);
  const { error } = await put(place.data.path, bytes, TYPES[ext]);
  if (error && !/exists|duplicate/i.test(error.message ?? '')) return no(502, FAIL);
  const done = await asOurs('_picture_file_in', args);
  // Refused now (the session ended, or it was turned in meanwhile): what was just stored goes too, since no row names it
  if (!error && done.data && !(done.data.allowed && done.data.id)) await remove(place.data.path);
  return done.data?.allowed && done.data.id ? { status: 200, body: { allowed: true, id: done.data.id } } : done.data ? { status: 200, body: { ...done.data, allowed: false } } : no(502, FAIL);
}

/** One picture on today's work. The database says which; the bytes must be the ones it kept. */
export async function see({ ask, load }, b) {
  if (typeof b?.session !== 'string' || !/^[0-9a-f]{96}$/.test(b.session) || !/^[0-9a-f-]{36}$/.test(b.file ?? '')) return no(400, FAIL);
  const { data, error } = await ask('public_picture_file', { p_session: b.session, p_file: b.file });
  if (error) return no(502, FAIL);
  if (!data?.allowed) return { status: 200, body: data ?? { allowed: false, reason: FAIL } };
  if (!PLACE.test(data.path ?? '') || !TYPES[data.ext]?.startsWith('image/')) return no(502, FAIL);
  const bytes = await load(data.path);
  if (await sha256Hex(bytes) !== data.sha256) return no(502, FAIL);
  return { status: 200, bytes, type: TYPES[data.ext] };
}

/** Recordings past their last day in one district: the sound goes first, then the row that named it. */
export async function sweep({ asOurs, remove }, b) {
  if (!/^[0-9a-f-]{36}$/.test(b?.org ?? '')) return no(400, 'Which district?');
  const { data, error } = await asOurs('_picture_recordings_due', { p_org: b.org }); if (error) return no(502, 'The list could not be read.');
  let gone = 0;
  for (const f of Array.isArray(data) ? data : []) {
    if (!PLACE.test(f.path ?? '') || !f.path.startsWith(b.org + '/')) continue;
    const r = await remove(f.path); if (r.error) continue;
    if ((await asOurs('_picture_recording_gone', { p_org: b.org, p_file: f.id })).data === true) gone++;
  }
  return { status: 200, body: { allowed: true, gone } };
}
