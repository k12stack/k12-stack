// One work order and everything on it (0360): the updates and messages, the plan, labor, parts from any place, vendor work,
// and what the job cost. Opened from the list, and by the person who asked for the work from My requests. The server says
// what each person sees and may do (work_order_job); this words and draws it.
import { districtIso } from './today.js';
import { track, repairSteps } from './progress.js';
import { main, sb, rpc, act, bind, esc, money, num, day, when, ago, pill, status, table, head, opts, formData, formDialog, openDialog, toast, problem } from './ui.js';

const PRIORITIES = ['Low', 'Medium', 'High', 'Emergency'], STATUSES = ['Open', 'Dispatched', 'In progress', 'On hold', 'Completed'];
export const prioPill = p => pill(p, p === 'Emergency' ? 'bad' : p === 'High' ? 'warn' : '');
const list = v => Array.isArray(v) ? v : [];
/** 75 minutes as "1 h 15 min". */
export const hoursText = m => { const h = Math.floor(m / 60), r = Math.round(m % 60); return [h ? `${num(h)} h` : '', r || !h ? `${r} min` : ''].filter(Boolean).join(' '); };
/** "1.5" or "1:30" as 90 minutes; null when it is neither. */
export const minutesFrom = t => { const s = String(t || '').trim(), c = s.match(/^(\d{1,2}):([0-5]\d)$/);
  if (c) return +c[1] * 60 + +c[2];
  return /^\d{0,2}(\.\d+)?$/.test(s) && +s > 0 && +s <= 24 ? Math.round(+s * 60) : null; };
/** What a job cost, in one line. */
export const costText = c => `${money(c.total, true)}: labor ${money(c.labor, true)}, parts ${money(c.parts, true)}, vendors ${money(c.vendor, true)}`;

export const updatesHtml = j => `<h3>Updates and messages</h3>${list(j.updates).length ? `<ul class="plain">${j.updates.map(u => `<li><b>${esc(u.kind === 'Step' ? u.body : `${u.mine ? 'You' : u.by || 'Maintenance'}${u.kind === 'Reopened' ? ' reopened it' : ''}`)}</b>
    <span class="small muted">${when(u.at)}</span>${u.kind === 'Step' ? '' : `<div>${esc(u.body)}</div>`}</li>`).join('')}</ul>` : '<p class="muted">Nothing yet.</p>'}
  ${j.may_reply ? `<form id="reply" class="row"><label class="full">Write a message<input name="m" required maxlength="2000" placeholder="${j.asked_by_me ? 'A question, or something Maintenance should know' : 'The person who asked gets this'}"></label><button class="ghost">Send</button></form>` : ''}
  ${j.may_reopen ? `<form id="reopen" class="row"><label class="full">Not fixed? Say what is still wrong<input name="r" required minlength="3" maxlength="1000"></label><button class="ghost">Reopen</button></form>
    <p class="small muted">It can be reopened until ${day(j.reopen_until)}.</p>` : ''}`;

const planHtml = j => !j.may_plan ? (j.scheduled_for ? `<p>Scheduled for ${when(j.scheduled_for)}.</p>` : '') : `<h3>When, and what it waits on</h3>${j.scheduled_for ? `<p>Scheduled for ${when(j.scheduled_for)}.</p>` : ''}
  <form id="plan" class="grid2"><label>Scheduled for<input type="datetime-local" name="w"></label><label>Waiting on<select name="o"><option value="">(no change)</option>${opts(j.waits, j.waiting_on)}${j.waiting_on ? '<option value="Nothing">Nothing, it can go ahead</option>' : ''}</select></label>
  <div class="full formactions"><button class="ghost">Save the plan</button></div></form><p class="small muted">The person who asked is told each time.</p>`;

export const costHtml = j => !j.costs ? '' : `<h3>What this job cost</h3><p><b>${esc(costText(j.costs))}</b></p>${+j.costs.unpriced_minutes ? `<p class="small">${hoursText(+j.costs.unpriced_minutes)} has no rate yet. Set the labor rates in Settings, and later hours are costed.</p>` : ''}
  <h3>Labor</h3><p class="small muted">${esc(j.labor_about)}</p>${table(list(j.labor), [{ h: 'Who', html: l => `${esc(l.person)}${l.note ? `<div class="small muted">${esc(l.note)}</div>` : ''}` }, { h: 'Day', v: l => day(l.worked_on) }, { h: 'Time', num: true, v: l => hoursText(l.minutes) },
    { h: 'Rate', num: true, html: l => l.rate == null ? 'Not set' : `${money(l.rate, true)}<div class="small muted">${esc(l.rate_from)}</div>` }, { h: 'Cost', num: true, v: l => l.cost == null ? '' : money(l.cost, true) },
    { h: '', html: l => l.may_remove ? `<button class="ghost sm" data-unlabor="${l.id}" aria-label="Take off ${esc(l.person)}'s ${hoursText(l.minutes)}">Take off</button>` : '' }], { empty: 'No hours yet.', search: false })}
  ${j.may_log ? `<form id="labor" class="grid2"><label>Hours<input name="h" required placeholder="1.5 or 1:30" inputmode="decimal"></label><label>Day<input type="date" name="d"></label>
    ${j.may_log_others ? `<label>Who<select name="p"><option value="">Me</option>${opts(list(j.team), '', t => `${t.name}${t.trade ? `, ${t.trade}` : ''}`, t => t.id)}</select></label>` : ''}<label>Note<input name="n" maxlength="300"></label>
    <div class="full formactions">${j.may_log_others ? '<button type="button" class="ghost" id="trades">Set trades</button>' : ''}<button class="ghost">Add hours</button></div></form>` : ''}`;

const partsHtml = (j, c) => `<h3>Parts used</h3>${table(list(c.parts), [{ h: 'Part', k: 'name' }, { h: 'Qty', k: 'qty', num: true }, { h: 'Cost', num: true, v: p => money(p.qty * p.unit_cost, true) }, { h: 'When', v: p => when(p.at) }], { empty: 'No parts used yet.', search: false })}
  ${list(j.stock).length ? `<form class="row" id="part"><label>Use a part<select name="i">${j.stock.map(s => `<option value="${esc(`${s.item}|${s.place_key}`)}">${esc(`${s.name}: ${s.place}, ${num(s.on_hand)} on hand`)}</option>`).join('')}</select></label>
    <label>Qty<input name="q" type="number" value="1" min="1" style="min-width:70px"></label><button class="ghost">Use it</button></form>` : ''}`;

export const vendorHtml = j => !j.vendor_jobs || (!j.vendor_jobs.length && !j.may_send_vendor) ? '' : `<h3>Vendor work</h3>${j.vendor_jobs.map(v => `<div class="card"><p><b>${esc(v.vendor)}</b> ${status(v.status)} <span class="small muted">${esc(v.po || v.contract)} · sent ${day(v.sent_at)}</span></p><p>${esc(v.what)}</p>
    ${list(v.invoices).map(i => `<p>Invoice ${esc(i.invoice_no || i.invoice)}: <b>${money(i.amount, true)}</b> <span class="small muted">approved by Accounts Payable ${day(i.approved_at)}</span></p>`).join('') || '<p class="small muted">Its invoice shows here once Accounts Payable approves it. Nothing is paid from here.</p>'}
    ${list(v.unmatched).map(i => `<p>Invoice ${esc(i.invoice_no || i.invoice)}, ${money(i.amount, true)}, has no work order. <button class="ghost sm" data-match="${i.id}" data-job="${v.id}">It was for this one</button></p>`).join('')}
    <details><summary class="small">Job sheet to give the vendor</summary><pre class="pre">${esc(v.sheet)}</pre><button class="ghost sm" data-copy="${v.id}">Copy it</button></details>
    ${v.may_close ? `<p><button class="ghost sm" data-vdone="${v.id}">The vendor is done</button> <button class="ghost sm" data-vstop="${v.id}">Cancel this vendor job</button></p>` : ''}</div>`).join('')}
  ${j.may_send_vendor ? '<p><button class="ghost" id="tovendor">Send it to a vendor</button></p>' : ''}`;

// ---------- photos on the work order (0235), the same ones the phone shows ----------
export const photosHtml = (p, urls = {}, what = 'work order') => !p?.allowed ? '' : `<h3>Photos</h3>${list(p.photos).length ? `<div class="wophotos">${p.photos.map(x => { const said = `Photo added ${when(x.at)}${x.mine ? ' by you' : ''}`;
    return `<figure>${urls[x.path] ? (/\.heic$/i.test(x.path) ? `<a href="${esc(urls[x.path])}" target="_blank" rel="noopener">Open the photo</a>` : `<a href="${esc(urls[x.path])}" target="_blank" rel="noopener"><img src="${esc(urls[x.path])}" alt="${esc(said)}" loading="lazy"></a>`) : `<span class="small">This photo didn’t load. Open the ${what} again.</span>`}<figcaption class="small muted">${esc(said)}</figcaption></figure>`; }).join('')}</div>` : '<p class="muted">No photos yet.</p>'}
  ${p.may_add && list(p.photos).length < p.most ? `<label class="full">Add a photo<input type="file" id="addphoto" accept="image/*"></label><p class="small muted">It is made smaller first, and where and when it was taken is left out. Up to ${num(p.most)}.</p>` : ''}`;
/** The photos on a work order, or on a tech ticket (0824), in the dialog's #wophotos. */
export async function showPhotos(id, d) {
  const tech = /^IT-/.test(id), what = tech ? 'ticket' : 'work order';
  const box = d.querySelector('#wophotos'); if (!box) return;
  let p; try { p = await rpc(tech ? 'it_ticket_photos' : 'work_order_photos', { p_id: id }); } catch { box.innerHTML = `<p class="small muted">The photos didn’t load. Open the ${what} again.</p>`; return; }
  const urls = {};
  await Promise.all(list(p?.photos).map(async x => { try { const { data } = await sb.storage.from('work-order-photos').createSignedUrl(x.path, 600); if (data?.signedUrl) urls[x.path] = data.signedUrl; } catch { /* its place says so */ } }));
  box.innerHTML = photosHtml(p, urls, what);
  box.querySelector('#addphoto')?.addEventListener('change', async e => {
    const file = e.target.files?.[0]; if (!file) return;
    e.target.disabled = true;
    const done = await (await import('./photo-up.js')).addPhoto(id, file, 'The photo didn’t go through. Try again.');
    toast(done === true ? 'Photo added' : done, done === true ? 'ok' : 'bad');
    showPhotos(id, d);
  });
}

// ---------- the job's steps (0820), as they were when it opened ----------
export const stepsHtml = c => { const k = c.checklist, offer = list(c.procedures), steps = list(k?.steps);
  return !k && !offer.length ? '' : `<h3>Steps</h3>${!k ? '' : `<p class="small"><b>${esc(k.title)}</b>: ${k.left ? `${num(k.left)} of ${num(steps.length)} left` : 'every step is answered'}.</p>
    ${list(k.safety).length ? `<div class="notice"><b>Safety first.</b><ul class="plain">${k.safety.map(s => `<li>${esc(s)}</li>`).join('')}</ul></div>` : ''}<ol class="wosteps">${steps.map(s => `<li>${k.may_answer
      ? `<label class="inline"><input type="checkbox" data-step="${s.n}" ${s.state === 'Done' ? 'checked' : ''}> ${esc(s.text)}</label> <button type="button" class="linkbtn small" data-skip="${s.n}" data-is="${esc(s.state || '')}" aria-label="${s.state === 'Does not apply' ? 'It does apply' : 'Does not apply'}: ${esc(s.text)}">${s.state === 'Does not apply' ? 'It does apply' : 'Does not apply'}</button>`
      : esc(s.text)}${s.state ? ` ${s.state === 'Done' ? '' : pill('Does not apply')} <span class="small muted">${k.may_answer ? '' : s.state === 'Done' ? 'Done, ' : ''}${esc(s.by || '')} ${when(s.at)}</span>` : k.may_answer ? '' : ' <span class="small muted">Not answered</span>'}</li>`).join('')}</ol>`}
  ${offer.length ? `<form id="putsteps" class="row"><label>${k ? 'Use another procedure' : 'Put a procedure\'s steps on it'}<select name="p">${opts(offer, '', p => p.title, p => p.id)}</select></label><button class="ghost">${k ? 'Change' : 'Add steps'}</button></form>` : ''}`; };
async function wireSteps(id, d) {
  const box = d.querySelector('#wosteps'); if (!box) return;
  const send = async (fn, args) => { try { await rpc(fn, args); box.innerHTML = stepsHtml(await rpc('work_order_card', { p_id: id })); wireSteps(id, d); } catch (e) { toast(e.message, 'bad'); } };
  box.querySelectorAll('[data-step]').forEach(b => b.addEventListener('change', () => send('set_work_order_step', { p_id: id, p_step: +b.dataset.step, p_state: b.checked ? 'Done' : 'Not done' })));
  box.querySelectorAll('[data-skip]').forEach(b => b.addEventListener('click', () => send('set_work_order_step', { p_id: id, p_step: +b.dataset.skip, p_state: b.dataset.is === 'Does not apply' ? 'Not done' : 'Does not apply' })));
  box.querySelector('#putsteps')?.addEventListener('submit', e => { e.preventDefault(); send('put_work_order_steps', { p_id: id, p_procedure: formData(e.target).p }); });
}

export const notesHtml = j => list(j.building_notes).map(n => `<div class="notice"><b>${esc(n.kind)}.</b> ${esc(n.words)}</div>`).join('');

/** Two requests for one problem (0828), and where a manager adds people or joins one. */
export const joinedHtml = j => `${j.joined_into ? `<div class="notice">This request was joined with ${esc(j.joined_into)}, the same problem.</div>` : ''}${list(j.joined).length ? `<p class="small">Joined to it: ${j.joined.map(x => `${esc(x.id)}, ${esc(x.title)}${x.by ? ` (${esc(x.by)})` : ''}`).join('; ')}.</p>` : ''}${j.may_give_out ? `<p class="small"><a href="#/work_orders/give-out-work?ref=${encodeURIComponent(j.id)}">Add people, or join it with another request</a></p>` : ''}`;

/** The whole dialog for Maintenance: c is work_order_card (the request), j is work_order_job (what is on it). */
export const jobHtml = (c, j) => `<div class="facts"><div><span>Status</span>${status(c.status)}${j.waiting_on ? `<small>Waiting on ${esc(j.waiting_on.toLowerCase())}</small>` : ''}</div><div><span>Priority</span>${prioPill(c.priority)}</div>
    <div><span>Deadline</span>${c.sla ? status(c.sla) : ''} <small>${c.due_at ? when(c.due_at) : ''}</small></div><div><span>Where</span>${esc(j.place)}${c.room ? ' · ' + esc(c.room) : ''}</div>
    <div><span>Asset</span>${c.asset ? `<a href="#/work_orders/assets-and-pm?ref=${encodeURIComponent(c.asset.key)}">${esc(c.asset.name)}</a>` : '—'}</div><div><span>Kind</span>${esc([c.kind, c.category].filter(Boolean).join(' · '))}</div><div><span>Assigned</span>${esc(c.assignee || 'Not dispatched')}${list(j.crew).length ? `<small>With ${esc(j.crew.join(', '))}</small>` : ''}</div>
    <div><span>Asked for by</span>${esc(j.requester || c.requested_by || '—')} · ${ago(c.created_at)}</div>${j.reopened ? `<div><span>Reopened</span>${num(j.reopened)}</div>` : ''}</div>
  ${joinedHtml(j)}${notesHtml(j)}${c.detail ? `<p>${esc(c.detail)}</p>` : ''}${c.note ? `<p class="muted">Latest note: ${esc(c.note)}</p>` : ''}<div id="wosteps">${stepsHtml(c)}</div><div id="wophotos"></div>
  ${c.may_update ? `<h3>Update</h3><form class="grid2" id="upd"><label>Status<select name="s">${opts(STATUSES, c.status)}</select></label>${c.may_assign ? `<label>Priority<select name="p">${opts(PRIORITIES, c.priority)}</select></label>
    <label>Assign to<select name="a"><option value="">(no change)</option>${opts(list(j.team), '', t => `${t.name}${t.title ? `, ${t.title}` : ''}`, t => t.id)}</select></label>` : ''}
    <label>Estimated cost<input name="e" type="number" step="1" min="0"></label><label class="full">Note<input name="n" placeholder="What was done or found"></label>
    <div class="full formactions"><button class="primary">Save update</button></div></form>` : ''}
  ${updatesHtml(j)}${planHtml(j)}${partsHtml(j, c)}${costHtml(j)}${vendorHtml(j)}`;

function wireTalk(d, j) {
  d.querySelector('#reply')?.addEventListener('submit', e => { e.preventDefault(); act('reply_work_order', { p_id: j.id, p_body: formData(e.target).m }, 'Sent'); });
  d.querySelector('#reopen')?.addEventListener('submit', e => { e.preventDefault(); act('reopen_work_order', { p_id: j.id, p_reason: formData(e.target).r }, `${j.id} is open again, and Maintenance has been told`); });
}

export async function openJob(id) {
  let c, j;
  try { [c, j] = await Promise.all([rpc('work_order_card', { p_id: id }), rpc('work_order_job', { p_id: id })]); } catch (e) { toast(e.message, 'bad'); return; }
  openDialog(`${c.id} · ${c.title}`, jobHtml(c, j), d => {
    wireTalk(d, j); showPhotos(id, d); wireSteps(id, d);
    const on = (sel, fn) => d.querySelector(sel)?.addEventListener('submit', e => { e.preventDefault(); fn(formData(e.target)); });
    on('#upd', f => act('update_work_order', { p_id: id, p_status: f.s !== c.status ? f.s : null, p_assign_to: f.a || null, p_note: f.n || null, p_priority: f.p && f.p !== c.priority ? f.p : null, p_estimated_cost: f.e ? +f.e : null }, 'Work order updated'));
    on('#plan', f => act('plan_work_order', { p_id: id, p_scheduled_for: f.w ? districtIso(f.w) : null, p_waiting_on: f.o && f.o !== j.waiting_on ? f.o : null }, 'Planned, and the person who asked has been told'));
    on('#part', f => { const [item, place] = f.i.split('|'); act('issue_part', { p_work_order: id, p_item_key: item, p_location_key: place, p_qty: +f.q }, 'Part used; stock and job cost updated'); });
    on('#labor', f => { const m = minutesFrom(f.h); if (!m) return toast('Enter hours like 1.5 or 1:30, up to 24.', 'bad');
      act('log_work_order_labor', { p_id: id, p_minutes: m, p_worked_on: f.d || null, p_person: f.p || null, p_note: f.n || null, p_client_ref: crypto.randomUUID() }, 'Hours added'); });
    bind('[data-unlabor]', 'click', (e, b) => act('remove_work_order_labor', { p_labor: b.dataset.unlabor }, 'Taken off'), d);
    bind('[data-match]', 'click', (e, b) => act('match_vendor_invoice', { p_invoice: b.dataset.match, p_job: b.dataset.job }, 'The invoice is on this work order'), d);
    bind('[data-copy]', 'click', async (e, b) => { await navigator.clipboard?.writeText(j.vendor_jobs.find(v => v.id === b.dataset.copy).sheet); toast('Copied', 'ok'); }, d);
    bind('[data-vdone]', 'click', (e, b) => act('close_vendor_job', { p_job: b.dataset.vdone, p_status: 'Done', p_note: null }, 'The vendor is done'), d);
    bind('[data-vstop]', 'click', (e, b) => act('close_vendor_job', { p_job: b.dataset.vstop, p_status: 'Cancelled', p_note: null }, 'Cancelled'), d);
    bind('#tovendor', 'click', () => toVendor(j), d);
    bind('#trades', 'click', () => setTrade(j), d);
  });
}
function setTrade(j) {
  formDialog('Set a person\'s trade', [{ name: 'p', label: 'Who', type: 'select', options: j.team.map(t => ({ value: t.id, label: `${t.name}${t.trade ? ` (now ${t.trade})` : ''}` })) },
    { name: 't', label: 'Trade', type: 'select', blank: 'None: use the district\'s rate', options: j.trades }], 'Save', f => act('set_person_trade', { p_person: f.p, p_trade: f.t || null }, 'Saved'),
    'Their next hours use the trade\'s rate from Settings. It is a rate for the work, never their pay.');
}
function toVendor(j) {
  const o = list(j.vendor_choices?.orders), k = list(j.vendor_choices?.contracts);
  if (!o.length && !k.length) return toast('Maintenance has no open purchase order or contract. Ask Purchasing for one first.', 'bad');
  formDialog('Send this work to a vendor', [{ name: 'u', label: 'Under which order or contract', type: 'select', full: true, options: [...o.map(x => ({ value: 'po|' + x.po, label: `${x.po}: ${x.vendor}, ${money(x.amount)}${x.title ? `, ${x.title}` : ''}` })), ...k.map(x => ({ value: 'k|' + x.key, label: `Contract ${x.key}: ${x.vendor}, ${x.what}` }))] },
    { name: 'w', label: 'What the vendor should do', type: 'textarea', full: true, required: true, value: j.title }], 'Send to vendor', f => { const [kind, key] = f.u.split('|');
    act('send_work_to_vendor', { p_id: j.id, p_po: kind === 'po' ? key : null, p_contract_key: kind === 'k' ? key : null, p_what: f.w }, 'On record. Open it to copy the job sheet for the vendor.'); },
    'K12 Stack records it and writes the job sheet. You give the sheet to the vendor. Their invoice goes to Accounts Payable as always, and its approved amount shows here.');
}

// ---------- My requests: what I asked Maintenance for, wherever I work ----------
export const requestsHtml = r => head('My requests', 'What you asked Maintenance to do, and where each one stands. Open one to write back, or to reopen it if it is not fixed.', '<button class="primary" id="newreq">Ask for work</button>') +
  table(list(r.requests), [{ h: 'Work order', html: w => `<a href="#" data-req="${esc(w.id)}"><b>${esc(w.id)}</b> ${esc(w.title)}</a>` }, { h: 'Where', html: w => `${esc(w.place)}<div class="small muted">${esc(w.room)}</div>` },
    { h: 'Where it stands', html: w => `${pill(w.stage, w.status === 'Completed' ? 'ok' : w.status === 'On hold' ? 'warn' : '')}${w.assignee && w.status !== 'Completed' ? `<div class="small muted">with ${esc(w.assignee)}</div>` : ''}` },
    { h: 'Latest', html: w => w.last ? `${esc(w.last.body)}<div class="small muted">${ago(w.last.at)}</div>` : '' }, { h: 'Asked', v: w => day(w.created_at) }], { empty: 'You have not asked for any work yet.' }) +
  `<p class="small muted">You are told in the app and by email each time a request moves. A finished one stays here 90 days${+r.reopen_days ? ` and can be reopened for ${num(r.reopen_days)}` : ''}.</p>`;
export async function requestsScreen(ask) {
  let r; try { r = await rpc('my_requests'); } catch (e) { main().innerHTML = head('My requests') + problem(e); return; }
  main().innerHTML = requestsHtml(r);
  bind('#newreq', 'click', ask);
  bind('[data-req]', 'click', async (e, a) => {
    let j; try { j = await rpc('work_order_job', { p_id: a.dataset.req }); } catch (x) { toast(x.message, 'bad'); return; }
    openDialog(`${j.id} · ${j.title}`, `${track(repairSteps(j))}<div class="facts"><div><span>Status</span>${status(j.status)}${j.waiting_on ? `<small>Waiting on ${esc(j.waiting_on.toLowerCase())}</small>` : ''}</div><div><span>Priority</span>${prioPill(j.priority)}</div><div><span>Where</span>${esc(j.place)}${j.room ? ' · ' + esc(j.room) : ''}</div>
      <div><span>With</span>${esc(j.assignee || 'Not assigned yet')}</div>${j.scheduled_for ? `<div><span>Scheduled</span>${when(j.scheduled_for)}</div>` : ''}</div>${j.detail ? `<p>${esc(j.detail)}</p>` : ''}${j.note ? `<p class="muted">Maintenance noted: ${esc(j.note)}</p>` : ''}<div id="wophotos"></div>${updatesHtml(j)}`, d => { wireTalk(d, j); showPhotos(j.id, d); });
  });
}
