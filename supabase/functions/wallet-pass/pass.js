// The parts of an Apple Wallet pass for a game ticket (0280) that need no secret: the pass's words, its file list with
// SHA-1 hashes, and the zip that becomes the .pkpass. index.ts adds the signature with the district's pass certificate.
// Apple: a pass is a zip of pass.json, the images, manifest.json (SHA-1 of every file) and a detached PKCS #7
// signature of the manifest (developer.apple.com/documentation/walletpasses/building-a-pass).

// Plain navy squares, so a pass has the icon Wallet requires until a district adds its own artwork.
export const ICONS = {
  'icon.png': 'iVBORw0KGgoAAAANSUhEUgAAAB0AAAAdCAIAAADZ8fBYAAAAJklEQVR42mMQ0AqiBWIYNXfU3FFzR80dNXfU3FFzR80dNXdQmQsAI8LL/Gr43xIAAAAASUVORK5CYII=',
  'icon@2x.png': 'iVBORw0KGgoAAAANSUhEUgAAADoAAAA6CAIAAABu2d1/AAAARklEQVR42u3OAQkAAAgDsEcwh3HsH8Ych8ECLLNXJLq6urq6urq6urq6urq6urq6urq6urq6urq6urq6urq6urq6urq6PR57ozAaBPFJOQAAAABJRU5ErkJggg==',
  'icon@3x.png': 'iVBORw0KGgoAAAANSUhEUgAAAFcAAABXCAIAAAD+qk47AAAAgUlEQVR42u3QMQ0AAAgDsElAB3LmXwwq+JpUQTNbosCCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFiwYMGCBQsWLFh4cXfKLD17zlMrAAAAAElFTkSuQmCC',
};

const clean = (s, n = 80) => String(s ?? '').replace(/[\u0000-\u001f]/g, ' ').trim().slice(0, n);

// pass.json for one ticket. data is what ticket_pass_data returned; ids are the district's Pass Type ID and team.
export function passJson(data, { passTypeId, teamId }) {
  const e = data.event || {};
  const price = Number(e.price || 0);
  const back = [
    { key: 'rule', label: 'Entry', value: 'Each ticket lets one person in once. Staff scan the code at the gate.' },
    { key: 'kind', label: 'Ticket', value: data.kind === 'Sold' ? 'Paid' : (price > 0 ? `No charge (gate price $${price.toFixed(2)})` : 'No charge') },
  ];
  if (e.note) back.push({ key: 'note', label: 'Note', value: clean(e.note, 500) });
  if (e.address) back.push({ key: 'address', label: 'Address', value: clean(e.address, 200) });
  return {
    formatVersion: 1,
    passTypeIdentifier: passTypeId,
    teamIdentifier: teamId,
    serialNumber: data.serial,
    organizationName: clean(data.district || 'School district'),
    description: clean(`Ticket: ${e.title || 'Event'}`),
    logoText: clean(data.district || ''),
    foregroundColor: 'rgb(255, 255, 255)',
    backgroundColor: 'rgb(16, 42, 82)',
    labelColor: 'rgb(186, 205, 235)',
    relevantDate: e.starts_at,
    voided: false,
    barcodes: [{ format: 'PKBarcodeFormatQR', message: data.serial, messageEncoding: 'iso-8859-1', altText: data.serial }],
    eventTicket: {
      primaryFields: [{ key: 'event', label: 'Event', value: clean(e.title) }],
      secondaryFields: [{ key: 'venue', label: 'Where', value: clean(e.venue) }, { key: 'campus', label: 'Campus', value: clean(e.campus_name) }],
      auxiliaryFields: [{ key: 'starts', label: 'Starts', value: e.starts_at, dateStyle: 'PKDateStyleMedium', timeStyle: 'PKDateStyleShort' },
                        { key: 'holder', label: 'For', value: clean(data.holder) }],
      backFields: back,
    },
  };
}

const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');

// The files of the pass, as name -> bytes, without the manifest and signature.
export function passFiles(json) {
  const files = { 'pass.json': new TextEncoder().encode(JSON.stringify(json)) };
  for (const [name, b64] of Object.entries(ICONS)) files[name] = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  return files;
}

// manifest.json: every file's SHA-1, as Apple asks.
export async function manifest(files) {
  const out = {};
  for (const [name, bytes] of Object.entries(files)) out[name] = hex(await crypto.subtle.digest('SHA-1', bytes));
  return out;
}

const TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; }
  return t;
})();
export function crc32(bytes) {
  let c = 0xffffffff;
  for (const b of bytes) c = TABLE[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

// A zip with every file stored as it is (no compression), which Wallet reads.
export function zip(files) {
  const enc = new TextEncoder();
  const locals = [], centrals = [];
  let offset = 0;
  for (const [name, bytes] of Object.entries(files)) {
    const n = enc.encode(name), crc = crc32(bytes);
    const local = new Uint8Array(30 + n.length + bytes.length), lv = new DataView(local.buffer);
    lv.setUint32(0, 0x04034b50, true); lv.setUint16(4, 20, true); lv.setUint16(8, 0, true);
    lv.setUint32(14, crc, true); lv.setUint32(18, bytes.length, true); lv.setUint32(22, bytes.length, true);
    lv.setUint16(26, n.length, true); local.set(n, 30); local.set(bytes, 30 + n.length);
    const central = new Uint8Array(46 + n.length), cv = new DataView(central.buffer);
    cv.setUint32(0, 0x02014b50, true); cv.setUint16(4, 20, true); cv.setUint16(6, 20, true);
    cv.setUint32(16, crc, true); cv.setUint32(20, bytes.length, true); cv.setUint32(24, bytes.length, true);
    cv.setUint16(28, n.length, true); cv.setUint32(42, offset, true); central.set(n, 46);
    locals.push(local); centrals.push(central); offset += local.length;
  }
  const size = centrals.reduce((s, c) => s + c.length, 0);
  const end = new Uint8Array(22), ev = new DataView(end.buffer);
  ev.setUint32(0, 0x06054b50, true); ev.setUint16(8, centrals.length, true); ev.setUint16(10, centrals.length, true);
  ev.setUint32(12, size, true); ev.setUint32(16, offset, true);
  const out = new Uint8Array(offset + size + 22);
  let at = 0;
  for (const p of [...locals, ...centrals, end]) { out.set(p, at); at += p.length; }
  return out;
}

export function base64(bytes) {
  let s = '';
  for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

// Whether the district has set up its pass certificate, and what is missing in words for staff.
export function setupProblem(env) {
  const need = ['WALLET_PASS_TYPE_ID', 'WALLET_TEAM_ID', 'WALLET_CERT_PEM', 'WALLET_KEY_PEM', 'WALLET_WWDR_PEM'].filter((k) => !env(k));
  return need.length ? 'Wallet passes are not set up for this district yet. Show the ticket\'s code on screen until the district adds its Apple pass certificate.' : null;
}
