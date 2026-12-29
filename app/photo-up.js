// A photo sent with a maintenance request (0235). The picture is redrawn smaller in the browser first, which also leaves out
// where and when it was taken; then it goes to the district's own private store, where the server names the place and checks
// who may add it.
import { sb, rpc } from './ui.js';

const MOST = 2000;   // pixels on the long side: enough to see a cracked pipe, small enough for school Wi-Fi
export async function smaller(file) {
  const pic = await createImageBitmap(file, { imageOrientation: 'from-image' }), k = Math.min(1, MOST / Math.max(pic.width, pic.height));
  const c = document.createElement('canvas'); c.width = Math.round(pic.width * k); c.height = Math.round(pic.height * k);
  const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); g.drawImage(pic, 0, 0, c.width, c.height); pic.close?.();
  const out = await new Promise(done => c.toBlob(done, 'image/jpeg', 0.85));
  if (!out) throw new Error('no picture');
  return out;
}
const sha256 = async blob => [...new Uint8Array(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');

/** Adds one photo to a work order. true when it is there; otherwise a sentence that says what to do. */
export async function addPhoto(id, file, lost = 'The photo didn\'t go through. Your request did.') {
  let jpg; try { jpg = await smaller(file); } catch { return 'That file isn\'t a picture we can read. Choose a photo.'; }
  try {
    const sha = await sha256(jpg), at = await rpc('work_order_photo_path', { p_id: id, p_sha256: sha, p_ext: 'jpg' });
    if (!at?.allowed) return at?.reason || 'The photo couldn\'t be added.';
    const { error } = await sb.storage.from(at.bucket).upload(at.path, jpg, { contentType: 'image/jpeg', upsert: false });
    if (error && !/exists|duplicate/i.test(error.message || '')) throw error;
    const r = await rpc('add_work_order_photo', { p_id: id, p_path: at.path, p_sha256: sha, p_bytes: jpg.size });
    return r?.allowed ? true : r?.reason || 'The photo couldn\'t be added.';
  } catch { return lost; }
}
