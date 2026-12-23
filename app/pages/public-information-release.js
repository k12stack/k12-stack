// Public Information Stack, Release (0371): the files that go out for a request, what a person marked to take out and why,
// a second person's approval, the private link that carries them to the requestor, and the ledger. The marks are made on
// the page itself (app/pir-kit.js); the record's words are read in this browser and sent nowhere.
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, toast } from '../ui.js';
import '../pir-style.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const kit = () => import('../pir-kit.js');
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/public_information/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const again = () => window.dispatchEvent(new HashChangeEvent('hashchange'));
const noRole = () => { main().innerHTML = head('Release', 'Your role does not include the Public Information Office.'); };
const TREAT = { 'As it is': 'Goes out as it is', Pictures: 'Goes out as pictures, marked parts blacked out', Withheld: 'Withheld', Undecided: 'Not decided' };
const TONE = { Draft: '', 'Waiting for approval': 'warn', Approved: 'ok', 'Pulled back': 'bad' };
const why = (e, b) => { toast(e.message || String(e), 'bad'); if (b) b.disabled = false; };
const law = r => `${esc(r.label)} <span class="small muted">(${esc(r.citation)})</span>`;
const ask = r => r?.allowed === false ? Promise.reject(new Error(r.reason)) : r;
const run = async (fn, args, said) => { const r = await ask(await rpc(fn, args)); if (said) toast(said); return r; };

// What was taken out of a file, as the ledger and the approver read it
const taken = f => [f.withheld ? `<div>The whole file: ${law(f.withheld)}</div>` : '', ...(f.marks || []).map(m => `<div>${plural(m.count, 'part', 'parts')} on page ${esc((m.pages || []).join(', '))}: ${law(m)}</div>`)].join('') || '<span class="muted">Nothing</span>';
const deliveries = (list, can) => table(list, [{ h: 'Sent', html: d => `${esc(when(d.sent_at))}<div class="small muted">by ${esc(d.sent_by || '')}</div>` }, { h: 'To', html: d => `${esc(d.to)}${d.note ? `<div class="small muted">${esc(d.note)}</div>` : ''}` },
  { h: 'Link', html: d => `${pill(d.state, d.state === 'Open' ? 'ok' : 'warn')}<div class="small muted">${d.state === 'Open' ? `works until ${esc(day(d.expires_at))}` : esc(d.end_reason || '')}</div>` },
  { h: 'Opened', html: d => `${plural(d.opens, 'time', 'times')}, ${plural(d.downloads, 'download', 'downloads')}${d.last_opened ? `<div class="small muted">last ${esc(when(d.last_opened))}</div>` : ''}` },
  { h: '', html: d => can && d.state === 'Open' ? `<button class="ghost" data-end="${esc(d.id)}">End this link</button>` : '' }], { search: false, empty: 'Nothing has been sent.' });
function wireEnds() { bind('[data-end]', 'click', (e, b) => formDialog('End this link', [{ name: 'reason', label: 'Why', required: true, full: true }], 'End it', v => act('pir_delivery_end', { p_delivery: b.dataset.end, p_reason: v.reason }, 'The link was ended.'), 'It stops working at once. A file already downloaded stays with whoever has it.')); }

// ---------------------------------------------------------------- the files of one request
async function requestRelease(id) {
  const o = await soft(rpc('pir_release', { p_request: id }), null);
  if (!o) return noRole();
  if (o.allowed === false) { main().innerHTML = head('Release', esc(o.reason)) + `<p><a href="${here('release')}">Release</a></p>`; return; }
  if (qp().get('file')) return marker(o, qp().get('file'));
  const r = o.request, s = (o.sets || [])[0], reasons = Object.fromEntries(o.reasons.map(x => [x.key, x])), draft = s?.status === 'Draft' && o.can_manage, past = (o.sets || []).slice(1);
  const live = o.can_manage && (!s || s.status !== 'Waiting for approval');
  const unopened = s ? s.files.filter(f => f.treatment !== 'Withheld' && !f.opened_by_me) : [];
  const ledger = await soft(rpc('pir_ledger', { p_request: id }), { rows: [] });
  const marks = f => f.marks.filter(m => m.state === 'Marked');
  const out = f => { const by = {}; marks(f).forEach(m => { (by[m.reason] ||= []).push(m.page); });
    return [f.treatment === 'Withheld' && reasons[f.reason] ? `<div>The whole file: ${law(reasons[f.reason])}${f.reason_note ? `. ${esc(f.reason_note)}` : ''}</div>` : '',
      ...Object.entries(by).map(([k, p]) => `<div>${plural(p.length, 'part', 'parts')} on page ${esc([...new Set(p)].join(', '))}: ${reasons[k] ? law(reasons[k]) : 'a retired reason'}</div>`)].join('') || '<span class="muted">Nothing</span>'; };
  main().innerHTML = head(`Release: ${r.tracking_no}`, esc(r.summary), `<a class="btn" href="${here('review', { r: id })}">Review</a> <a class="btn" href="${here('requests', { r: id })}">The request</a> <a class="btn" href="${here('release')}">Release</a>`) +
    (r.sample ? `<p>${SAMPLE}</p>` : '') + `<p class="small muted">${esc(o.says)}${o.ruling ? ` ${esc(o.ruling.text)} <a href="${esc(o.ruling.url || '#')}" target="_blank" rel="noopener">${esc(o.ruling.citation)}</a>` : ''}</p>` +
    (o.not_in_a_set.length ? card('Responsive, and in no set yet', table(o.not_in_a_set, [{ h: 'Item', html: i => `<b>${esc(i.title)}</b><div class="small muted">${esc([i.kind, i.held_by].filter(Boolean).join(', '))}</div>` },
      { h: '', html: i => live ? `<button class="ghost" data-add="${esc(i.id)}" data-title="${esc(i.title)}">Add its PDF</button>` : '' }], { search: false }) + '<p class="small muted">Search finds where a record is. Save the record itself as a PDF and add it here. A video or a sound file is not handled here; record how it was answered on the request.</p>') : '') +
    card(s ? `Set ${num(s.no)}` : 'The records to go out', (s ? `<p>${pill(s.status, TONE[s.status])} ${s.submitted_by ? `<span class="small muted">Sent for approval by ${esc(s.submitted_by)}, ${esc(day(s.submitted_at))}.</span>` : ''} ${s.approved_by ? `<span class="small muted">Approved by ${esc(s.approved_by)}, ${esc(day(s.approved_at))}.</span>` : ''}</p>
        ${s.back_reason ? `<div class="notice">${s.status === 'Pulled back' ? 'Pulled back' : 'Sent back'} by ${esc(s.back_by || '')}: ${esc(s.back_reason)}</div>` : ''}${s.note && s.status !== 'Draft' ? `<p class="small">${esc(s.note)}</p>` : ''}` : '') +
      table(s?.files || [], [{ h: 'File', html: f => `<b>${esc(f.title)}</b><div class="small muted">${plural(f.pages.length, 'page', 'pages')}</div>` },
        { h: 'How it goes out', html: f => `${pill(TREAT[f.treatment], f.treatment === 'Undecided' ? 'warn' : f.treatment === 'Withheld' ? 'bad' : 'ok')}${f.treatment === 'Pictures' ? `<div class="small">${f.copy === 'ready' ? 'The copy is made' : f.copy === 'old' ? '<b>The marks changed. Make the copy again.</b>' : 'The copy is not made yet'}</div>` : ''}` },
        { h: 'Taken out', html: out },
        { h: '', html: f => [draft ? `<a class="btn" href="${here('release', { r: id, file: f.id })}">Read and mark</a>` : `<a class="btn" href="${here('release', { r: id, file: f.id })}">Read the original</a>`,
          f.treatment === 'As it is' || (f.treatment === 'Pictures' && f.copy === 'ready') ? `<button class="ghost" data-show="${esc(f.id)}">Open what goes out${s.status === 'Waiting for approval' && f.opened_by_me ? ' (opened)' : ''}</button>` : '',
          draft && f.treatment === 'Pictures' && f.copy !== 'ready' ? `<button class="primary" data-make="${esc(f.id)}">Make the copy</button>` : '',
          draft ? `<button class="ghost" data-how="${esc(f.id)}">How it goes out</button> <button class="ghost" data-off="${esc(f.id)}">Take off the set</button>` : ''].filter(Boolean).join(' ') }], { search: false, empty: 'No file yet. Add the PDF of each responsive record.' }) +
      (draft && s.gaps.length ? `<p class="small"><b>Before it can be approved:</b> ${s.gaps.map(esc).join(' ')}</p>` : '') + (s?.may_approve && unopened.length ? `<p class="small"><b>Open what goes out for each file before you approve:</b> ${esc(unopened.map(f => f.title).join(', '))}.</p>` : '') + '<p id="pirsaid" class="small" role="status" aria-live="polite"></p>',
      [live ? `<button class="ghost" id="addfile">${s && s.status !== 'Draft' ? 'Start another set' : 'Add a PDF'}</button>` : '', draft && s.files.length ? `<button class="primary" id="submit"${s.gaps.length ? ' disabled' : ''}>Send for approval</button>` : '',
        s?.status === 'Waiting for approval' && o.can_manage ? '<button class="ghost" id="takeback">Take it back</button>' : '', s?.may_approve ? `<button class="ghost" id="sendback">Send back</button> <button class="primary" id="approve"${unopened.length ? ' disabled' : ''}>Approve</button>` : '',
        s?.status === 'Approved' && o.can_release ? '<button class="ghost" id="pull">Pull back</button>' : '', s?.status === 'Approved' && o.can_deliver ? `<button class="primary" id="send">${s.deliveries.length ? 'Send a new link' : 'Send to the requestor'}</button>` : ''].filter(Boolean).join(' ')) +
    (s && (s.status === 'Approved' || s.deliveries.length) ? card('Links sent', deliveries(s.deliveries, o.can_deliver)) : '') +
    (past.length ? card('Earlier sets', table(past, [{ h: 'Set', v: x => x.no }, { h: 'Status', html: x => pill(x.status, TONE[x.status]) }, { h: 'Approved', v: x => x.approved_by ? `${x.approved_by}, ${day(x.approved_at)}` : '' }, { h: 'Files', v: x => x.files.map(f => f.title).join(', ') }, { h: 'Note', v: x => x.back_reason || '' }], { search: false })) : '') +
    (ledger.rows?.length ? card('The ledger', ledger.rows.map(w => `<h3>Set ${num(w.no)}, approved by ${esc(w.approved_by)}, ${esc(day(w.approved_at))}</h3>` + table(w.files, [{ h: 'File', v: f => f.title }, { h: 'How it went out', v: f => TREAT[f.treatment] }, { h: 'Withheld', html: taken },
        { h: 'Fingerprint', html: f => f.released_sha256 ? `<code title="${esc(f.released_sha256)}">${esc(f.released_sha256.slice(0, 12))}</code>` : '' }], { search: false }) +
        `<details><summary class="small">Everything opened, sent and downloaded (${num((w.log || []).length)})</summary>${table(w.log || [], [{ h: 'When', v: l => when(l.at) }, { h: 'What', v: l => l.kind }, { h: 'Detail', v: l => l.detail || '' }, { h: 'Who', v: l => l.by }], {})}</details>`).join('')) : '');

  const file = fid => s.files.find(f => f.id === fid), said = t => { const p = document.querySelector('#pirsaid'); if (p) p.textContent = t; };
  const add = (found, title) => formDialog('Add a PDF', [{ name: 'file', label: 'The record, as a PDF (50 MB at most)', type: 'file', accept: 'application/pdf', required: true, full: true }, { name: 'title', label: 'What to call it', value: title || '', required: true, full: true, help: 'The requestor sees this name. Leave out anyone\'s private details.' }], 'Add it', async () => {
    const d = document.querySelector('#dlgform'), f = d.elements.file.files[0], b = d.querySelector('button.primary'); if (!f) return; b.disabled = true;
    try {
      const k = await kit(), bytes = new Uint8Array(await f.arrayBuffer()); let doc;
      try { doc = await k.openPdf(bytes.slice(0)); } catch { throw new Error('This PDF could not be opened. It may be damaged or locked with a password.'); }
      const pages = await k.pagesOf(doc), st = await k.store(id, bytes);
      await act('pir_file_add', { p_request: id, p_fields: { found, title: d.elements.title.value, pages, ...st } }, 'Added. The original is sealed as it arrived.');
    } catch (e) { why(e, b); }
  }, 'The original is kept exactly as you add it. Work happens on a copy.');
  bind('[data-add]', 'click', (e, b) => add(b.dataset.add, b.dataset.title)); bind('#addfile', 'click', () => add(null, ''));
  bind('[data-how]', 'click', (e, b) => { const f = file(b.dataset.how); formDialog(f.title, [{ name: 't', label: 'How it goes out', type: 'select', required: true, value: f.treatment === 'Undecided' ? '' : f.treatment, blank: 'Choose', full: true, options: [
      { value: 'As it is', label: 'As it is: the same file, with any hidden words, comments and file details it carries' }, { value: 'Pictures', label: 'As pictures of its pages: marked parts blacked out, nothing hidden left' }, { value: 'Withheld', label: 'Not at all: withheld' }] },
      { name: 'reason', label: 'If it is withheld, the reason', type: 'select', value: f.reason || '', blank: 'Choose', full: true, options: o.reasons.map(x => ({ value: x.key, label: `${x.label} (${x.citation})` })) }, { name: 'note', label: 'Note (kept in the office, not sent)', full: true, value: f.reason_note || '' }], 'Save',
      v => act('pir_file_treat', { p_file: f.id, p_treatment: v.t, p_reason: v.t === 'Withheld' ? v.reason || null : null, p_note: v.note || null }, 'Saved.'), 'Which law allows a record to be withheld, and whether the Attorney General must be asked first, is for counsel.'); });
  bind('[data-off]', 'click', (e, b) => act('pir_file_remove', { p_file: b.dataset.off }, 'Taken off the set. The file and its marks are kept.'));
  bind('[data-show]', 'click', async (e, b) => { b.disabled = true; const tab = window.open('', '_blank'); try { const k = await kit(), a = await k.fileBytes(b.dataset.show, 'released'); k.show(tab, a.bytes, `${a.title}.pdf`); again(); } catch (x) { tab?.close(); why(x, b); } });
  bind('[data-make]', 'click', async (e, b) => { b.disabled = true; try { await makeCopy(id, file(b.dataset.make), said); again(); } catch (x) { said(''); why(x, b); } });
  bind('#submit', 'click', () => formDialog('Send for approval', [{ name: 'note', label: 'Note for the person who approves it', type: 'textarea', full: true }], 'Send', v => act('pir_set_submit', { p_set: s.id, p_note: v.note || null }, 'Sent. A second person opens each file and decides.')));
  bind('#takeback', 'click', () => act('pir_set_take_back', { p_set: s.id }, 'It is a draft again.'));
  bind('#sendback', 'click', () => formDialog('Send back', [{ name: 'note', label: 'What needs to change', type: 'textarea', required: true, full: true }], 'Send back', v => act('pir_set_decide', { p_set: s.id, p_approve: false, p_note: v.note }, 'Sent back.')));
  bind('#approve', 'click', () => formDialog('Approve this set', [], 'Approve', () => act('pir_set_decide', { p_set: s.id, p_approve: true }, 'Approved. It can be sent.'), `${plural(s.files.filter(f => f.treatment !== 'Withheld').length, 'file goes', 'files go')} out, as you opened ${s.files.length === 1 ? 'it' : 'them'}. Your name is kept with what you approve, and it is never changed after.`));
  bind('#pull', 'click', () => formDialog('Pull this set back', [{ name: 'reason', label: 'Why', type: 'textarea', required: true, full: true }], 'Pull it back', v => act('pir_set_pull_back', { p_set: s.id, p_reason: v.reason }, x => `Pulled back.${x.downloads ? ` It had already been downloaded ${plural(x.downloads, 'time', 'times')}.` : ''}`), 'Every link to it stops at once. A file already downloaded cannot be recalled.'));
  bind('#send', 'click', () => formDialog('Send to the requestor', [{ name: 'email', label: 'Email', type: 'email', required: true, value: r.email || '', full: true }, { name: 'note', label: 'If this is not the address on the request, how the requestor gave it', full: true }], 'Send the link', v => act('pir_deliver', { p_set: s.id, p_email: v.email, p_note: v.note || null },
      x => { if (x.demo_link) setTimeout(() => demoLink(x.demo_link), 400); return x.demo_link ? 'Sent. A demo sends no email, so the link is shown to you.' : 'Sent.'; }), `A private link goes to this address and works for ${plural(o.days, 'day', 'days')}. It opens only with a code we email there. A new link ends the last one.`));
  wireEnds();
}
const demoLink = url => formDialog('The link the requestor would get', [], 'Open it as the requestor', () => { const h = url.slice(url.indexOf('#')); window.open(`${location.origin}/${h}`, '_blank', 'noopener'); document.querySelector('#dlgcancel')?.click(); }, 'A demo district sends no email. In a real district only the requestor gets this link, and it asks for a code sent to the same address.');

async function makeCopy(request, f, said) {
  const k = await kit(), marks = f.marks.filter(m => m.state === 'Marked').map(m => ({ ...m, x: +m.x, y: +m.y, w: +m.w, h: +m.h }));
  said?.('Opening the original'); const a = await k.fileBytes(f.id, 'original');
  const out = await k.redactedCopy(a.bytes, marks, said); said?.('Storing the copy');
  const st = await k.store(request, out, true);
  await run('pir_released_copy', { p_file: f.id, p_fields: { ...st, marks: f.marks_hash } }, 'The copy is made and checked: only pictures, no words, every mark black.');
  said?.('');
}

// ---------------------------------------------------------------- one file: read it, mark it
async function marker(o, fid) {
  const r = o.request, KIND = (await import('../pii-find.js')).KINDS;
  let s = o.sets.find(x => x.files.some(f => f.id === fid)), f = s?.files.find(x => x.id === fid);
  if (!f) { main().innerHTML = head('Release', 'That file is not in a set.') + `<p><a href="${here('release', { r: r.id })}">Release</a></p>`; return; }
  const can = o.can_manage && s.status === 'Draft', reasons = o.reasons, label = Object.fromEntries(reasons.map(x => [x.key, x.label]));
  main().innerHTML = head(f.title, `${esc(r.tracking_no)}. The original. ${can ? 'Drag over a part to mark it. Nothing is taken out until you make the copy.' : 'It is not changed here.'}`, `<a class="btn" href="${here('release', { r: r.id })}">Back to the set</a>`) + (r.sample ? `<p>${SAMPLE}</p>` : '') +
    `<div class="pirmark"><div class="pirpages" id="pirpages"><p role="status">Opening the original</p></div><aside class="pirside" aria-label="Marks">
      ${can ? card('Mark a part', `<div class="pad"><label class="full">Reason for the next marks<select id="reason">${reasons.length === 1 ? '' : '<option value="">Choose</option>'}${reasons.map(x => `<option value="${esc(x.key)}">${esc(x.label)} (${esc(x.citation)})</option>`).join('')}</select></label>
        <p class="small muted" id="says"></p><form id="find"><label class="full">Find words on every page<input name="q" autocomplete="off"></label><button class="ghost">Find</button></form>
        <label class="full">Or mark a whole page<select id="whole"><option value="">Choose a page</option>${f.pages.map((p, i) => `<option value="${i + 1}">Page ${i + 1}</option>`).join('')}</select></label></div>`) : ''}
      <div id="hints"></div><div id="marks"></div></aside></div>`;
  const host = document.querySelector('#pirpages'), says = document.querySelector('#says'), pick = document.querySelector('#reason');
  const showSays = () => { if (says) says.textContent = reasons.find(x => x.key === pick.value)?.says || 'Only reasons from the legal baseline, or entered by the district\'s counsel, are listed.'; };
  pick?.addEventListener('change', showSays); showSays();
  let k, bytes, doc, layers = [], texts = [], found = [], P;
  try { k = await kit(); P = await import('../pii-find.js'); bytes = (await k.fileBytes(fid, 'original')).bytes; doc = await k.openPdf(bytes.slice(0)); } catch (e) { host.innerHTML = `<p>${esc(e.message)}</p>`; return; }
  host.innerHTML = '';
  const pct = (el, m) => { el.style.left = m.x * 100 + '%'; el.style.top = m.y * 100 + '%'; el.style.width = m.w * 100 + '%'; el.style.height = m.h * 100 + '%'; return el; };
  const near = (a, b) => a.page === b.page && Math.min(+a.x + +a.w, +b.x + +b.w) - Math.max(+a.x, +b.x) > 0.6 * Math.min(+a.w, +b.w) && Math.min(+a.y + +a.h, +b.y + +b.h) - Math.max(+a.y, +b.y) > 0.5 * Math.min(+a.h, +b.h);
  const refresh = async () => { const n = await rpc('pir_release', { p_request: r.id }); s = n.sets.find(x => x.id === s.id) || s; f = s.files.find(x => x.id === fid) || f; paint(); };
  const mark = async list => { if (!pick.value) { toast('Choose the reason first.', 'bad'); pick.focus(); return; } try { await run('pir_mark_add', { p_file: fid, p_marks: list.map(m => ({ page: m.page, x: m.x, y: m.y, w: m.w, h: m.h, kind: m.kind || null, reason: pick.value })) }, `${plural(list.length, 'part', 'parts')} marked.`); await refresh(); } catch (e) { why(e); } };

  function paint() {
    const on = f.marks.filter(m => m.state === 'Marked'), waiting = can ? found.filter(h => !f.marks.some(m => near(m, h))) : [];
    layers.forEach((l, i) => { l.innerHTML = ''; for (const [list, cls] of [[waiting, 'pirbox hint'], [on, 'pirbox']]) for (const m of list.filter(x => x.page === i + 1)) { const d = document.createElement('div'); d.className = cls; d.dataset.k = m.id || m.key; l.append(pct(d, m)); } });
    const go = m => `<button class="linkbtn" data-go="${esc(m.id || m.key)}" data-page="${m.page}">Page ${m.page}</button>`;
    document.querySelector('#hints').innerHTML = !can ? '' : card(`Likely personal details (${num(waiting.length)})`, `<div class="pad"><p class="small muted">Found by word patterns in this browser; nothing was sent anywhere. They miss things, and a picture of words has no words to read. Read every page yourself.${texts.some(t => !t) ? ` <b>No words could be read on page ${esc(texts.map((t, i) => t ? 0 : i + 1).filter(Boolean).join(', '))}.</b>` : ''}</p>
      ${waiting.length ? `<ul class="pirlist">${waiting.map(h => `<li>${go(h)}: ${esc(KIND[h.kind] || 'Words you looked for')}, <q>${esc(h.words)}</q><br><button class="ghost" data-yes="${esc(h.key)}">Mark it<span class="tsr"> ${esc(h.words)}</span></button> <button class="ghost" data-no="${esc(h.key)}">Leave it in<span class="tsr"> ${esc(h.words)}</span></button></li>`).join('')}</ul><button class="ghost" id="allyes">Mark all ${num(waiting.length)}</button>` : '<p class="small">None waiting.</p>'}</div>`);
    document.querySelector('#marks').innerHTML = card(`Marked to take out (${num(on.length)})`, `<div class="pad">${on.length ? `<ul class="pirlist">${on.map(m => `<li>${go(m)}: ${esc(label[m.reason] || 'A retired reason')}<div class="small muted">${m.origin === 'suggested' ? `Suggested as ${esc((KIND[m.kind] || 'words').toLowerCase())}, accepted` : 'Marked'} by ${esc(m.by || '')}</div>${can ? `<button class="ghost" data-drop="${esc(m.id)}">Remove this mark</button>` : ''}</li>`).join('')}</ul>` : '<p class="small">Nothing yet.</p>'}
      ${can ? `<button class="primary" id="make"${f.copy === 'ready' && f.treatment === 'Pictures' ? ' disabled' : ''}>${f.copy === 'ready' && f.treatment === 'Pictures' ? 'The copy is made' : 'Make the released copy'}</button><p id="pirsaid" class="small" role="status" aria-live="polite"></p><p class="small muted">The copy is pictures of the pages with these parts painted black. The words under them are not in it. A person who uses a screen reader may need another form; offer one.</p>` : ''}</div>`);
    const get = key => waiting.find(h => h.key === key);
    bind('[data-go]', 'click', (e, b) => { document.querySelectorAll('.pirbox.at').forEach(x => x.classList.remove('at')); const t = document.querySelector(`.pirbox[data-k="${CSS.escape(b.dataset.go)}"]`); t?.classList.add('at'); (t || layers[+b.dataset.page - 1])?.scrollIntoView({ block: 'center' }); });
    bind('[data-yes]', 'click', (e, b) => mark([get(b.dataset.yes)])); bind('#allyes', 'click', () => mark(waiting));
    bind('[data-no]', 'click', async (e, b) => { const h = get(b.dataset.no); if (h.kind === 'words') { found = found.filter(x => x !== h); return paint(); } try { await run('pir_mark_add', { p_file: fid, p_marks: [{ page: h.page, x: h.x, y: h.y, w: h.w, h: h.h, kind: h.kind, state: 'Set aside' }] }); await refresh(); } catch (x) { why(x); } });
    bind('[data-drop]', 'click', async (e, b) => { try { await run('pir_mark_change', { p_mark: b.dataset.drop }); await refresh(); } catch (x) { why(x); } });
    bind('#make', 'click', async (e, b) => { b.disabled = true; const said = t => { const p = document.querySelector('#pirsaid'); if (p) p.textContent = t; };
      try { if (f.treatment !== 'Pictures') { await run('pir_file_treat', { p_file: fid, p_treatment: 'Pictures' }); await refresh(); } await makeCopy(r.id, f, said); await refresh(); } catch (x) { said(''); why(x, b); } });
  }

  for (let i = 1; i <= doc.numPages; i++) {
    const page = await doc.getPage(i), one = page.getViewport({ scale: 1 }), wide = Math.min(host.clientWidth || 780, 860), dpr = Math.min(window.devicePixelRatio || 1, 2), v = page.getViewport({ scale: (wide / one.width) * dpr });
    const el = document.createElement('div'); el.className = 'pirpage'; el.style.width = wide + 'px'; el.innerHTML = `<canvas role="img" aria-label="Page ${i} of ${esc(f.title)}"></canvas><div class="pirlayer${can ? ' on' : ''}"></div><span class="pirnum">Page ${i} of ${doc.numPages}</span>`; host.append(el);
    const c = el.querySelector('canvas'), l = el.querySelector('.pirlayer'); c.width = Math.floor(v.width); c.height = Math.floor(v.height); layers.push(l);
    await page.render({ canvasContext: c.getContext('2d'), viewport: v }).promise;
    const items = (await page.getTextContent()).items; texts.push(items.some(t => t.str?.trim()));
    page.k12 = { items, vp: { width: one.width, height: one.height, transform: one.transform } };
    if (can) { found.push(...P.personalBoxes(items, page.k12.vp).map((h, n) => ({ ...h, page: i, key: `s${i}-${n}` }))); drag(l, i); }
  }
  function drag(l, page) {
    let at = null, d = null; const pos = e => { const b = l.getBoundingClientRect(); return [Math.min(Math.max((e.clientX - b.left) / b.width, 0), 1), Math.min(Math.max((e.clientY - b.top) / b.height, 0), 1)]; };
    const shape = e => { const [x, y] = pos(e); return { x: Math.min(x, at[0]), y: Math.min(y, at[1]), w: Math.abs(x - at[0]), h: Math.abs(y - at[1]) }; };
    l.addEventListener('pointerdown', e => { if (e.button) return; e.preventDefault(); at = pos(e); l.setPointerCapture(e.pointerId); d = document.createElement('div'); d.className = 'pirbox new'; l.append(d); });
    l.addEventListener('pointermove', e => { if (at) pct(d, shape(e)); });
    l.addEventListener('pointercancel', () => { at = null; d?.remove(); });
    l.addEventListener('pointerup', e => { if (!at) return; const m = shape(e); at = null; d.remove(); if (m.w > 0.005 && m.h > 0.003) mark([{ page, ...m }]); });
  }
  document.querySelector('#whole')?.addEventListener('change', e => { const p = +e.target.value; e.target.value = ''; if (p) mark([{ page: p, x: 0, y: 0, w: 1, h: 1 }]); });
  document.querySelector('#find')?.addEventListener('submit', async e => { e.preventDefault(); const q = e.target.q.value, n0 = found.length; found = found.filter(h => h.kind !== 'words');
    for (let i = 1; i <= doc.numPages; i++) { const p = (await doc.getPage(i)).k12; found.push(...P.personalBoxes(p.items, p.vp, P.findWords(q)).map((h, n) => ({ ...h, page: i, key: `w${i}-${n}-${n0}` }))); }
    const n = found.filter(h => h.kind === 'words').length; toast(n ? `Found in ${plural(n, 'place', 'places')}. Mark each, or all.` : 'Not found on any page whose words can be read.', n ? '' : 'bad'); paint(); });
  paint();
}

// ---------------------------------------------------------------- the list, the ledger and the reasons
const pages = {
  async 'Release'() {
    const p = qp();
    if (p.get('r')) return requestRelease(p.get('r'));
    const o = await soft(rpc('pir_release_overview'), null);
    if (!o) return noRole();
    const f = p.get('f'), c = o.counts, led = f === 'ledger' ? await soft(rpc('pir_ledger', {}), { rows: [] }) : null;
    const is = { waiting: r => r.set?.status === 'Waiting for approval', draft: r => r.set?.status === 'Draft', send: r => r.set?.status === 'Approved' && !r.set.sent };
    const rows = o.requests.filter(is[f] || (() => true));
    main().innerHTML = head('Release', 'Records on their way out: prepared by one person, approved by another, then sent by a private link.', `<a class="btn${f === 'ledger' ? '' : ' on'}" href="${here('release')}">Requests</a> <a class="btn${f === 'ledger' ? ' on' : ''}" href="${here('release', { f: 'ledger' })}">The ledger</a>`) +
      kpis([{ label: 'Waiting for approval', value: `<a href="${here('release', { f: 'waiting' })}">${num(c.waiting)}</a>`, tone: c.waiting ? 'warn' : '', sub: 'a second person opens each file' }, { label: 'Being prepared', value: `<a href="${here('release', { f: 'draft' })}">${num(c.draft)}</a>` },
        { label: 'Approved, not sent', value: `<a href="${here('release', { f: 'send' })}">${num(c.to_send)}</a>`, tone: c.to_send ? 'warn' : '' }, { label: 'Links open now', value: `<a href="${here('release', { f: 'ledger' })}">${num(c.open_links)}</a>` }]) +
      (led ? card('What was given, and what was withheld', table(led.rows || [], [{ h: 'Request', html: w => `<a href="${here('release', { r: w.request })}"><b>${esc(w.tracking_no)}</b></a>, set ${num(w.no)}${w.sample ? ' ' + SAMPLE : ''}<div class="small muted">Approved by ${esc(w.approved_by)}, ${esc(day(w.approved_at))}</div>` },
          { h: 'Files', html: w => w.files.map(x => `<div>${esc(x.title)}</div>`).join('') }, { h: 'Withheld', html: w => w.files.filter(x => x.withheld || x.marks).map(x => `<div><b>${esc(x.title)}</b>${taken(x)}</div>`).join('') || '<span class="muted">Nothing</span>' },
          { h: 'Sent', html: w => w.status === 'Pulled back' ? `${pill('Pulled back', 'bad')}<div class="small muted">${esc(w.back_reason || '')}</div>` : w.deliveries.map(d => `<div>${esc(day(d.sent_at))} to ${esc(d.to)} ${pill(d.state, d.state === 'Open' ? 'ok' : '')}</div>`).join('') || pill('Not sent', 'warn') },
          { h: 'Opened', html: w => w.deliveries.map(d => `<div>${plural(d.opens, 'time', 'times')}, ${plural(d.downloads, 'download', 'downloads')}</div>`).join('') }], { empty: 'Nothing has been approved to go out yet.' }))
      : card('Requests', table(rows, [{ h: 'Request', html: r => `<a href="${here('release', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a>${r.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
          { h: 'Where it stands', html: r => r.set ? `${pill(r.set.status, TONE[r.set.status])} ${r.set.sent ? pill('Sent', 'ok') : ''}<div class="small muted">Set ${num(r.set.no)}, ${plural(r.set.files, 'file', 'files')}${r.set.may_approve ? '. <b>You can approve it.</b>' : ''}</div>` : '<span class="small muted">No set yet</span>' },
          { h: 'Responsive items', v: r => num(r.responsive) }], { empty: f ? 'None.' : 'No request has records ready to prepare. Items marked responsive on the Review screen appear here.' }))) +
      card('Reasons to withhold', table(o.reasons, [{ h: 'Reason', html: x => `<b>${esc(x.label)}</b>${x.sample ? ' ' + SAMPLE : ''}` }, { h: 'Law', html: x => x.url ? `<a href="${esc(x.url)}" target="_blank" rel="noopener">${esc(x.citation)}</a>` : esc(x.citation) }, { h: 'Where it comes from', html: x => `${esc(x.from)}<div class="small muted">${esc(x.says)}</div>` },
          { h: '', html: x => o.can_counsel && x.id ? `<button class="ghost" data-retire="${esc(x.id)}">Retire</button>` : '' }], { search: false, empty: 'No reason can be used yet.' }) + '<p class="small muted">The software offers only what the legal baseline holds. The other exceptions of Government Code chapter 552 were not read, so none is offered: the district\'s counsel adds a reason with its law and the decision or determination the district relies on.</p>',
        o.can_counsel ? '<button class="ghost" id="addreason">Add a reason</button>' : '');
    bind('#addreason', 'click', () => formDialog('Add a reason to withhold', [{ name: 'label', label: 'The reason, in plain words', required: true, full: true }, { name: 'citation', label: 'The law, with its section', required: true, full: true }, { name: 'authority', label: 'What lets the district withhold it', type: 'select', required: true, blank: 'Choose', options: ['Previous determination', 'Attorney General decision', 'Another law'] },
      { name: 'reference', label: 'Its number or name', required: true }], 'Add it', v => act('pir_save_withhold_reason', { p_fields: v }, 'Added. Staff can choose it now.'), 'Staff choose from this list when they take something out. Your name is kept with it.'));
    bind('[data-retire]', 'click', (e, b) => act('pir_retire_withhold_reason', { p_id: b.dataset.retire }, 'Retired. What was already approved under it stays as it was.'));
  },
};
export default pages;
