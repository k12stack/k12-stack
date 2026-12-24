import { rpc, sb, trouble } from './ui.js';

/** File a document through the documents service (UX-07): hash it in the browser, store the bytes in the district's
 *  own folder, and record it once by its hash, linked to the records it supports. Returns file_document's answer. */
export async function fileDocument(file, { title, kind, links = [] }) {
  const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
  const path = await rpc('document_upload_path', { p_sha256: hash, p_ext: (file.name.split('.').pop() || '').slice(0, 5) });
  if (!path) throw new Error('This file couldn’t be stored. Only district staff can file documents.');
  const { error } = await sb.storage.from('district-documents').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw trouble(error);   // the same file twice is the same document
  return rpc('file_document', { p_title: title, p_kind: kind, p_sha256: hash, p_storage_path: path, p_links: links });
}
