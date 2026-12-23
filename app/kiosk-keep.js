// Punches a kiosk keeps while it has no connection (0320). Each is encrypted with a key this browser makes and can't
// give up (Web Crypto, not extractable), and is erased once the server has it. The kiosk's own clock is sent with
// them, so a kiosk whose clock is wrong is corrected. Nothing is kept while the connection works.
const DB = 'k12-kiosk', bytes = new TextEncoder(), text = new TextDecoder();

const open = () => new Promise((ok, no) => {
  const r = indexedDB.open(DB, 1);
  r.onupgradeneeded = () => { r.result.createObjectStore('keys'); r.result.createObjectStore('punches', { keyPath: 'ref' }); };
  r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error);
});
const run = async (store, mode, fn) => {
  const db = await open();
  try { return await new Promise((ok, no) => { const t = db.transaction(store, mode); const q = fn(t.objectStore(store)); t.oncomplete = () => ok(q?.result); t.onerror = () => no(t.error); }); }
  finally { db.close(); }
};

async function key() {
  const k = await run('keys', 'readonly', s => s.get('k'));
  if (k) return k;
  const made = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  await run('keys', 'readwrite', s => s.put(made, 'k'));
  return made;
}

// punch: { employee_id, pin, badge, kind: 'In' | 'Out' }
export async function keepPunch(clock, punch, at = new Date()) {
  const ref = crypto.randomUUID(), iv = crypto.getRandomValues(new Uint8Array(12));
  const box = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await key(), bytes.encode(JSON.stringify({ ...punch, job: 'regular', ref, at: at.toISOString() })));
  await run('punches', 'readwrite', s => s.put({ ref, clock, iv, box }));
  return ref;
}
export const keptCount = async clock => ((await run('punches', 'readonly', s => s.getAll())) || []).filter(p => p.clock === clock).length;

// Sends what this kiosk kept. send(sentAt, punches) calls the server; every answered punch is erased, taken or not.
export async function sendKept(clock, send) {
  const rows = ((await run('punches', 'readonly', s => s.getAll())) || []).filter(p => p.clock === clock).slice(0, 500);
  if (!rows.length) return { sent: 0, refused: [] };
  const k = await key(), punches = [];
  for (const r of rows) punches.push(JSON.parse(text.decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: r.iv }, k, r.box))));
  const answer = await send(new Date().toISOString(), punches);
  const results = Array.isArray(answer?.results) ? answer.results : [];
  await run('punches', 'readwrite', s => { results.forEach(x => s.delete(x.ref)); });
  const byRef = Object.fromEntries(punches.map(p => [p.ref, p]));
  return { sent: results.filter(x => x.taken).length, refused: results.filter(x => !x.taken).map(x => ({ at: byRef[x.ref]?.at, reason: x.reason })) };
}
