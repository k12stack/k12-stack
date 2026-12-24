// "Send for signature" on any record (Core › Signatures phase 2, migration 0206). A screen puts
//   sigStrip({ title, stack, kind, id, ref, label, recipients })    in a record's view, or
//   sigButton({ ... })                                               in a table row,
// and imports this file. Each shows where that record's envelopes stand and starts one: the draft opens in Signatures
// with the record named and the signers the screen already knows. The server decides who may send and who sees what
// (signature_start, signatures_for_record).
import { esc, rpc, toast, pill, openDialog, closeDialog, day } from './ui.js';
import { partFailed } from './parts.js';
import './sig-style.js';

const TONE = { Draft: '', Sent: 'warn', Completed: 'ok', Declined: 'bad', Voided: 'bad', Expired: 'bad' };
const here = () => `#/${(location.hash.match(/^#\/([a-z_]+)/) || [])[1] || 'core'}/signatures`;
const enc = o => esc(JSON.stringify(o));

export const sigStrip = o => `<div class="sigstrip" data-sig="${enc(o)}"><span class="small muted">Signatures…</span></div>`;
export const sigButton = o => `<button type="button" class="ghost sm" data-sigrec="${enc(o)}">${esc(o.short || 'Signatures')}</button>`;

async function start(o) {
  try {
    const r = await rpc('signature_start', { p_fields: { title: o.title, message: o.message || null, source_stack: o.stack, source_kind: o.kind, source_id: String(o.id),
      source_ref: o.ref || null, recipients: o.recipients || [] } });
    if (r.recipients_note) toast(`Draft opened. ${r.recipients_note}`, 'bad'); else if (r.reused) toast('Opened the draft already started for this record.', 'ok');
    closeDialog();
    location.hash = `${here()}?e=${r.id}`;
  } catch (e) { toast(e.message, 'bad'); }
}

async function fill(el) {
  el.dataset.wired = '1';
  let o; try { o = JSON.parse(el.dataset.sig); } catch { return; }
  let list = [];
  try { list = (await rpc('signatures_for_record', { p_stack: o.stack, p_kind: o.kind || null, p_id: String(o.id) })).envelopes || []; } catch (e) { if (e.kind !== 'denied') return partFailed(el, e, () => fill(el), 'Signatures'); }
  const open = list.find(e => e.status === 'Draft' || e.status === 'Sent');
  el.innerHTML = `<div class="sighead"><b>Signatures</b>${o.why ? ` <span class="small muted">${esc(o.why)}</span>` : ''}</div>
    ${list.length ? `<ul class="plain">${list.map(e => `<li><a href="${here()}?e=${e.id}">${esc(e.title)}</a> ${pill(e.status, TONE[e.status])}
      <span class="small muted">${e.signers ? `${e.signed} of ${e.signers} signed` : 'no signers yet'}${e.completed_at ? ` · ${day(e.completed_at)}` : ''}${e.digital_seal ? ' · digitally sealed' : e.sealed ? ' · sealed' : ''}</span></li>`).join('')}</ul>` : ''}
    <button type="button" class="${open ? 'ghost' : 'primary'} sm">${open ? (open.status === 'Draft' ? 'Finish the draft' : 'Open it') : esc(o.label || 'Send for signature')}</button>`;
  el.querySelector('button').addEventListener('click', () => open ? (closeDialog(), location.hash = `${here()}?e=${open.id}`) : start(o));
}

if (typeof document !== 'undefined' && !window.__sigsend) {
  window.__sigsend = true;
  const scan = root => root.querySelectorAll?.('.sigstrip:not([data-wired])').forEach(fill);
  new MutationObserver(ms => ms.forEach(m => m.addedNodes.forEach(n => { if (n.nodeType === 1) { if (n.matches('.sigstrip:not([data-wired])')) fill(n); scan(n); } })))
    .observe(document.body, { childList: true, subtree: true });
  scan(document);
  document.addEventListener('click', e => {
    const b = e.target.closest?.('[data-sigrec]'); if (!b) return;
    e.preventDefault();
    let o; try { o = JSON.parse(b.dataset.sigrec); } catch { return; }
    openDialog(`Signatures: ${o.title}`, sigStrip(o));
  });
}
