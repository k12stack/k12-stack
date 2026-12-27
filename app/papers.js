// UX-08: the papers behind a decision, shown and attached where the decision is made. documents_for decides what is
// shown; approving seals each paper's hash on the server; Check hashes the stored file again and compares.
import { $, esc, day, pill, table, rpc, sb, toast, fileDocument, openDialog, trouble } from './ui.js';

const sealedPill = d => d.sealed ? pill(`Sealed at ${d.sealed_step || 'approval'}`, 'ok') : pill('Not yet approved');
const rows = docs => table(docs, [
  { h: 'Paper', html: d => `<b>${esc(d.title)}</b><div class="muted small">${esc(d.on_record)} · filed ${day(d.filed_at)}</div>` },
  { h: 'Fingerprint', html: d => `<span class="small" title="${esc(d.sha256)}">${esc(d.sha256.slice(0, 12))}…</span>` },
  { h: '', html: d => sealedPill(d) },
  { h: '', html: d => d.storage_path ? `<button type="button" class="ghost sm" data-paper="${esc(d.document)}" data-path="${esc(d.storage_path)}">Check</button>` : '' }],
  { search: false, empty: 'No papers yet. Attach the quote, the invoice as received, or the contract.' });

async function check(b) {
  try {
    const { data, error } = await sb.storage.from('district-documents').createSignedUrl(b.dataset.path, 120);
    if (error) throw trouble(error);
    const bytes = await (await fetch(data.signedUrl)).arrayBuffer();
    const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))].map(x => x.toString(16).padStart(2, '0')).join('');
    const r = await rpc('check_document', { p_document: b.dataset.paper, p_sha256: hash });
    toast(r.note, r.same ? 'ok' : 'bad');
  } catch (e) { toast(e.message, 'bad'); }
}

/** Add a Papers section to the open dialog for a record, with Attach. */
export async function addPapers(kind, id, { attach = true } = {}) {
  const body = $('#dlg .dlgbody'); if (!body) return;
  let box = body.querySelector('.papers');
  if (!box) { box = document.createElement('section'); box.className = 'papers'; body.appendChild(box); }
  const docs = (await rpc('documents_for', { p_kind: kind, p_id: id }).catch(() => [])) || [];
  box.innerHTML = `<h3 class="dh">Papers</h3>${rows(docs)}` + (attach ? `<label class="pad small">Attach a paper
      <input type="file" class="paperfile" accept="image/*,application/pdf" capture="environment"></label>` : '');
  box.querySelectorAll('[data-paper]').forEach(b => b.addEventListener('click', () => check(b)));
  box.querySelector('.paperfile')?.addEventListener('change', async e => {
    const f = e.target.files?.[0]; if (!f) return;
    try { await fileDocument(f, { title: f.name, kind: 'attachment', links: [{ kind, id }] }); toast('Attached. It is sealed when this is approved.', 'ok'); await addPapers(kind, id, { attach }); }
    catch (err) { toast(err.message, 'bad'); }
  });
}

/** The papers behind a journal entry, in their own dialog. */
export async function entryPapers(entry) {
  const docs = (await rpc('documents_for_entry', { p_entry: entry }).catch(() => [])) || [];
  openDialog(`${entry}: the papers behind it`, `<p class="muted small pad">Reached through the record this entry posted from.</p>` + rows(docs));
  document.querySelectorAll('#dlg [data-paper]').forEach(b => b.addEventListener('click', () => check(b)));
}
