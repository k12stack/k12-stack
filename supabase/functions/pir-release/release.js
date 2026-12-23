// Which file a records link may open, asked the way the person holding it would ask (public_records_file, 0371), and
// what is checked before a byte leaves. Plain JavaScript with the client passed in, so Node can test it.
import { checkPicturePdf } from '../_shared/picture-pdf.js';

export const BUCKET = 'public-records';
export async function sha256Hex(bytes) {
  return [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))].map(b => b.toString(16).padStart(2, '0')).join('');
}

/** ask(token, pass, file) calls public_records_file as the visitor; load(path) reads the bucket.
 *  Answers { status, error } or { status: 200, bytes, name }. */
export async function fileFor({ ask, load }, { token, pass, file }) {
  if (![token, pass, file].every(x => typeof x === 'string' && x.length > 0 && x.length < 300)) return { status: 400, error: 'Open the records from the link in your email.' };
  return checked(await ask(token, pass, file), load);
}
/** The same for a member of staff on the phone: ask(file, which) calls pir_file_open as the signed-in person. */
export async function staffFile({ ask, load }, { file, which }) {
  if (typeof file !== 'string' || !/^[0-9a-f-]{36}$/i.test(file) || !['original', 'released'].includes(which)) return { status: 400, error: 'Choose a file of the set.' };
  return checked(await ask(file, which), load);
}
async function checked({ data, error }, load) {
  if (error) return { status: 400, error: 'The records could not be opened. Try again.' };
  if (!data?.allowed) return { status: 403, error: data?.reason ?? 'Not allowed' };
  // the district's private store, or a demo paper served with the app
  if (!/^([0-9a-f-]{36}\/[0-9a-f-]{36}\/[0-9a-f]{64}|sample:[a-z0-9-]+)\.pdf$/.test(data.path)) return { status: 502, error: 'This file is not kept here.' };
  const bytes = await load(data.path);
  // the bytes a second person approved, and no others
  if (await sha256Hex(bytes) !== data.sha256) return { status: 502, error: 'The stored file is not the one that was approved. Tell the district.' };
  // a redacted file is only pictures of its pages: checked again here, whatever made it
  if (data.pictures && !checkPicturePdf(bytes).ok) return { status: 502, error: 'This file did not pass the last check, so it was not sent. Tell the district.' };
  return { status: 200, bytes, name: String(data.name || 'record.pdf').replace(/[^A-Za-z0-9 ._()-]/g, '_') };
}
