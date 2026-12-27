// Business and Finance › Contract review (0311): a contract is checked before anyone signs it. Anyone on staff sends one
// in and sees their own; Purchasing answers what is open and clears it; only the exact file that was cleared can go out
// for signature. Every check shows its state, the words it found, the law or policy it rests on and the day it was read.
// It supports the district's counsel and Purchasing and does not replace them, and says so here.
import { $, main, esc, money, day, when, rpc, act, bind, toast, pill, table, kpis, head, card, tabs, formDialog, openDialog, sb, trouble } from '../ui.js';

const base = '#/business_office/contract-review';
const param = k => new URLSearchParams(location.hash.split('?')[1] || '').get(k);
const TONE = { Found: 'ok', 'None found': 'ok', Missing: 'bad', Problem: 'bad', 'A person decides': 'warn', 'Not confirmed': 'warn', 'Does not apply': '',
  'In review': 'warn', 'Sent back': 'bad', Cleared: 'ok', Withdrawn: '', Confirmed: 'ok', Retired: '' };
const mark = s => pill(s, TONE[s] ?? '');
const AREAS = ['Is it complete?', 'Is it accurate?', 'Purchasing rules', 'Texas law', 'Federal money', 'Your district\'s rules', 'Good practice'];
let tab = 'Contracts', show = 'Needs a decision';

const scan = async (id = null) => { const m = await import('../doc-scan.js');
  if (!id) return m.scanDocument({ demo: !!document.querySelector('.topbar .demo') });
  openDialog('Send the corrected copy', `<label class="docdrop"><input type="file" id="newcopy" accept=".pdf,.docx,image/*"><b>Choose the new file</b><span class="muted">A PDF is needed before it can be cleared.</span></label><p class="docwait" role="status" hidden></p>`, d =>
    d.querySelector('#newcopy').addEventListener('change', async e => { const w = d.querySelector('.docwait');
      try { const { readDocument } = await import('../doc-read.js'); w.hidden = false; await m.contractForm(await m.whileMoving(heard => readDocument(e.target.files[0], t => { heard(); w.textContent = t + '…'; }), m.LIMIT.quiet, m.LIMIT.words), id); }
      catch (x) { toast(x.kind === 'refused' ? x.message : "Couldn't read that file. Nothing was sent. Choose it again, or save it as a PDF first.", 'bad'); w.hidden = true; e.target.value = ''; } }));
};

async function list() {
  const r = await rpc('contract_reviews_list'), n = s => r.reviews.filter(x => x.status === s).length;
  main().innerHTML = head('Contract review', 'Send a contract in before anyone signs it. K12 Stack checks it for blanks and mismatches, purchasing rules, Texas law, federal money and your district\'s own rules. It supports your counsel and Purchasing and does not replace them.',
      '<button class="primary" id="send">Send a contract</button>') + tabs(['Contracts', 'What it checks'], tab) +
    kpis([{ label: 'In review', value: String(n('In review')), tone: n('In review') ? 'warn' : '' }, { label: 'Sent back', value: String(n('Sent back')), tone: n('Sent back') ? 'bad' : '' }, { label: 'Cleared for signature', value: String(n('Cleared')) }]) +
    (r.required ? '' : '<div class="notice">Your district has turned off the hold on signatures, so a contract can be sent for signature without a review (Settings).</div>') +
    table(r.reviews, [{ h: 'Contract', html: x => `<a href="${base}?r=${esc(x.id)}"><b>${esc(x.title)}</b></a><div class="muted small">${esc(x.id)}${x.version > 1 ? `, copy ${x.version}` : ''} · ${esc(x.type)}</div>` },
      { h: 'Vendor', k: 'vendor' }, { h: 'Amount', num: true, v: x => money(x.amount) }, { h: 'Sent by', html: x => `${esc(x.sent_by)}<div class="muted small">${day(x.sent_at)}</div>` },
      { h: 'Status', html: x => mark(x.status) + (x.open ? `<div class="small">${x.open} to decide</div>` : '') }, { h: 'Next', k: 'next' }],
      { empty: 'No contracts here yet. Send one in, or scan it from the phone.' });
  bind('#send', 'click', () => scan()); wireTabs();
}
const wireTabs = () => bind('.tabs button', 'click', (e, b) => { tab = b.dataset.tab; screen(); });

function finding(f, may) {
  const cite = f.cite ? `<p class="small muted">${f.source ? `<a href="${esc(f.source)}" target="_blank" rel="noopener">${esc(f.cite)}</a>` : esc(f.cite)}${f.read_on ? `, read ${day(f.read_on)}` : ''}${f.note ? `. ${esc(f.note)}` : ''}</p>` : '';
  return `<article class="crf" data-f="${esc(f.id)}"><h3>${esc(f.name)} ${mark(f.state)}${f.counsel && f.state !== 'None found' && f.state !== 'Does not apply' ? ' ' + pill('For counsel') : ''}</h3><p>${esc(f.says)}</p>
    ${f.found ? `<blockquote>${esc(f.found)}</blockquote>` : ''}${f.open && f.fix ? `<p><b>Next:</b> ${esc(f.fix)}</p>` : ''}${cite}
    ${f.answer ? `<p>${pill(f.answer, f.open ? 'warn' : 'ok')} ${esc(f.answer_by || '')}${f.answer_note ? `: ${esc(f.answer_note)}` : ''}</p>` : ''}
    ${may && ['Missing', 'Problem', 'A person decides'].includes(f.state) ? `<div class="formactions"><button type="button" class="ghost sm" data-ans="${esc(f.id)}">${f.answer ? 'Change the answer' : 'Answer'}</button></div>` : ''}</article>`;
}

async function one(id) {
  const x = await rpc('contract_review', { p_id: id }), f = x.findings || [], open = f.filter(y => y.open), facts = x.facts;
  const groups = { 'Needs a decision': open, Everything: f.filter(y => y.state !== 'Does not apply'), 'Does not apply': f.filter(y => y.state === 'Does not apply') };
  if (!groups[show]?.length && show === 'Needs a decision') show = 'Everything';
  const rows = groups[show];
  main().innerHTML = `<p><a href="${base}">Contract review</a></p>` + head(x.title, `${esc(x.vendor)} · ${money(facts.amount, true)} · ${day(facts.starts)} to ${day(facts.ends)}`,
      [x.may.replace ? '<button class="ghost" id="copy">Send the corrected copy</button>' : '', x.may.withdraw ? '<button class="ghost" id="back">Take it back</button>' : '',
       x.may.send_back ? '<button class="ghost" id="return">Send it back</button>' : '', x.may.answer ? `<button class="primary" id="clear" ${x.may.clear ? '' : 'disabled'}>Clear for signature</button>` : '',
       x.may.sign ? '<button class="primary" id="sign">Send for signature</button>' : ''].join(' ')) +
    kpis([{ label: 'Status', value: mark(x.status) }, { label: 'To decide', value: String(x.open), tone: x.open ? 'bad' : 'ok' }, { label: 'Found or clear', value: String((x.counts?.Found || 0) + (x.counts?.['None found'] || 0)) },
          { label: 'Not confirmed', value: String(x.counts?.['Not confirmed'] || 0), tone: x.counts?.['Not confirmed'] ? 'warn' : '' }]) +
    `<p class="pad">${esc(x.about)}</p>${x.why_not ? `<div class="notice">${esc(x.why_not)}</div>` : ''}${x.note ? `<div class="notice"><b>${esc(x.decided_by || '')}:</b> ${esc(x.note)}</div>` : ''}` +
    card('What was sent in', `<dl class="facts">${[['Kind', facts.type], ['How the vendor was chosen', facts.method], ['Board action', facts.board_action || 'None entered'], ['The vendor', facts.vendor_kind], ['10 or more employees', facts.employees],
        ['Federal money', facts.federal], ['Works around students', facts.students], ['Sent by', `${x.sent_by}, ${day(x.sent_at)}`]].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v || '')}</dd></div>`).join('')}</dl>
        <p class="pad"><button class="ghost sm" id="file">Open the file</button> <span class="muted small">${esc(x.file.ext.toUpperCase())}, SHA-256 ${esc(x.file.sha256.slice(0, 12))}…</span></p>`) +
    `<div class="tabs">${Object.entries(groups).map(([k, v]) => `<button class="${k === show ? 'on' : ''}" data-show="${esc(k)}">${esc(k)} (${v.length})</button>`).join('')}</div>` +
    (rows.length ? AREAS.filter(a => rows.some(y => y.area === a)).map(a => card(a, rows.filter(y => y.area === a).map(y => finding(y, x.may.answer)).join(''))).join('') : '<div class="empty">Nothing here.</div>') +
    card('What happened', `<ul class="pad">${(x.history || []).map(h => `<li>${esc(h.what)}, ${esc(h.by)}, ${when(h.at)}${h.note ? `: ${esc(h.note)}` : ''}</li>`).join('')}</ul>`);
  bind('[data-show]', 'click', (e, b) => { show = b.dataset.show; one(id); });
  bind('[data-ans]', 'click', (e, b) => { const y = f.find(z => z.id === b.dataset.ans);
    formDialog(y.name, [{ name: 'a', label: 'Your answer', type: 'select', full: true, value: y.answer || '', options: [...(y.counsel ? [] : [{ value: 'Confirmed', label: 'I checked it, and it is right' }, { value: 'Does not apply', label: 'It does not apply to this contract' }]),
        { value: 'Fix it', label: 'It has to be fixed' }, { value: 'Ask counsel', label: 'Ask counsel first' }, { value: 'Counsel answered', label: 'Counsel answered' }] },
      { name: 'n', label: 'What you checked, or why', type: 'textarea', full: true, value: y.answer_note || '' }], 'Save',
      d => act('answer_contract_finding', { p_id: id, p_finding: y.id, p_answer: d.a, p_note: d.n || null }, r => r.open ? `Saved. ${r.open} left to decide.` : 'Saved. Nothing is left to decide.'),
      `${esc(y.says)}${y.counsel ? ' This is a question of law, so counsel answers it.' : ''}`); });
  bind('#clear', 'click', () => formDialog('Clear it for signature', [{ name: 'n', label: 'Note (optional)', full: true }], 'Clear it', d => act('clear_contract_review', { p_id: id, p_note: d.n || null }, r => r.say),
    'You are saying Purchasing has read the file itself and looked at every open item. Only this exact file can then be sent for signature.'));
  bind('#return', 'click', () => formDialog('Send it back', [{ name: 'n', label: 'What needs to change', type: 'textarea', required: true, full: true, value: open.filter(y => y.answer === 'Fix it').map(y => `${y.name}: ${y.answer_note}`).join('\n') }], 'Send it back',
    d => act('send_back_contract', { p_id: id, p_note: d.n }, r => r.say)));
  bind('#back', 'click', () => formDialog('Take it back', [], 'Take it back', () => act('withdraw_contract_review', { p_id: id }, 'Taken back'), 'It leaves Purchasing\'s list. The record that it was sent in stays.'));
  bind('#copy', 'click', () => scan(id));
  bind('#file', 'click', async () => { try { window.open(await fileUrl(x.file.path), '_blank', 'noopener'); } catch (e) { toast(e.message, 'bad'); } });
  bind('#sign', 'click', () => sign(x).catch(err => toast(err.message, 'bad')));
}

/** Where to read a stored file for the next two minutes. The demo's own papers are served with the app. */
async function fileUrl(path) {
  if (path.startsWith('sample:')) return '/app/samples/' + path.slice(7);
  const { data, error } = await sb.storage.from('district-documents').createSignedUrl(path, 120);
  if (error) throw error;
  return data.signedUrl;
}

/** A draft envelope with the cleared file in it, byte for byte. The people who sign are named on the next screen. */
async function sign(x) {
  const { openPdf, pageSizes, sha256 } = await import('../sigkit.js');
  const buf = await (await fetch(await fileUrl(x.file.path))).arrayBuffer(), hash = await sha256(buf);
  if (hash !== x.file.sha256) throw new Error('The stored file is not the one that was cleared. Do not send it. Tell Purchasing.');
  const e = await rpc('signature_start', { p_fields: { title: x.title, source_stack: 'procurement', source_kind: 'contract_review', source_id: x.id, source_ref: `${base}?r=${x.id}` } });
  const path = await rpc('signature_file_path', { p_envelope: e.id, p_sha256: hash });
  if (!path) throw new Error('That draft cannot take a file.');
  const up = await sb.storage.from('signature-files').upload(path, new Blob([buf], { type: 'application/pdf' }), { contentType: 'application/pdf', upsert: false });
  if (up.error && !/exists|Duplicate/i.test(up.error.message)) throw trouble(up.error);
  await rpc('signature_document_set', { p_envelope: e.id, p_fields: { path, sha256: hash, name: `${x.title}.pdf`, bytes: buf.byteLength, pages: await pageSizes(await openPdf(buf.slice(0))) } });
  location.hash = `#/business_office/signatures?e=${e.id}`;
}

async function rules() {
  const r = await rpc('contract_rules_list');
  const edit = (x = {}) => formDialog(x.id ? 'Change the rule' : 'Add a district rule', [
    { name: 'title', label: 'Name', value: x.title || '', required: true }, { name: 'policy', label: 'Where it is written down', value: x.policy || '', required: true, placeholder: 'CV(LOCAL)' },
    { name: 'asks', label: 'What it asks', type: 'textarea', full: true, value: x.asks || '', required: true }, { name: 'min', label: 'Starts at this amount', type: 'number', min: 0, step: '0.01', value: x.min_amount ?? 0 },
    { name: 'types', label: 'Kinds of contract, separated by semicolons (blank for all)', value: (x.types || []).join('; '), help: r.types.join('; ') },
    { name: 'phrases', label: 'Words the contract must contain, separated by semicolons', full: true, value: (x.phrases || []).join('; '), help: 'Leave it blank when a person has to answer.' },
    { name: 'fix', label: 'What to do when it is missing', full: true, value: x.fix || '' }], 'Save', d => { const split = s => s.split(';').map(t => t.trim()).filter(Boolean);
      act('save_contract_local_rule', { p_fields: { id: x.id || null, title: d.title, asks: d.asks, policy: d.policy, min_amount: d.min || 0, types: split(d.types), phrases: split(d.phrases), fix: d.fix } }, z => z.next); },
    'Someone else confirms it against the adopted policy. Until then a review shows it as not confirmed and does not check it.');
  main().innerHTML = head('Contract review', 'Every rule, where it comes from and the day it was read. A rule that could not be confirmed says so, and is never shown as passed.', r.may ? '<button class="primary" id="addrule">Add a district rule</button>' : '') + tabs(['Contracts', 'What it checks'], tab) +
    card('Your district\'s rules', table(r.local, [{ h: 'Rule', html: x => `<b>${esc(x.title)}</b><div class="small">${esc(x.asks)}</div>` }, { h: 'Policy', k: 'policy' }, { h: 'Starts at', v: x => +x.min_amount ? money(x.min_amount) : 'Any amount' },
      { h: 'Status', html: x => mark(x.status) + `<div class="muted small">${x.confirmed_by && x.status === 'Confirmed' ? `Confirmed by ${esc(x.confirmed_by)}, ${day(x.confirmed_at)}` : `Entered by ${esc(x.entered_by)}`}${x.replaces && x.status === 'Not confirmed' ? '. A change: the rule as it was stays in force until this is confirmed' : ''}${x.retire_by && x.status === 'Confirmed' ? `. ${esc(x.retire_by)} asked to take it out` : ''}</div>` },
      { h: '', html: x => !r.may || x.status === 'Retired' ? '' : `${x.status === 'Not confirmed' && !x.mine ? `<button class="primary sm" data-ok="${x.id}">Confirm</button> ` : ''}<button class="ghost sm" data-edit="${x.id}">Change</button> <button class="ghost sm" data-off="${x.id}" ${x.retire_mine ? 'disabled' : ''}>${x.retire_by && !x.retire_mine ? 'Agree to take it out' : 'Take it out'}</button>` }],
      { search: false, empty: 'No district rules yet. Add one, or load them from Import. State and federal rules below are checked either way.' })) +
    ['Texas law', 'Federal money', 'Good practice'].map(a => card(a, table(r.rules.filter(x => x.area === a), [{ h: 'Rule', html: x => `<b>${esc(x.name)}</b><div class="small">${esc(x.says)}</div>${x.note ? `<div class="muted small">${esc(x.note)}</div>` : ''}` },
      { h: 'Source', html: x => (x.source ? `<a href="${esc(x.source)}" target="_blank" rel="noopener">${esc(x.cite)}</a>` : esc(x.cite)) + (x.read_on ? `<div class="muted small">Read ${day(x.read_on)}</div>` : '') },
      { h: '', html: x => (x.standing === 'Confirmed' ? '' : mark(x.standing)) + (x.counsel ? ' ' + pill('For counsel') : '') }], { search: false }))).join('') +
    '<p class="pad muted">Not covered: court cases, attorney general opinions and agency rules were not read. K12 Stack looks for words and compares facts; your counsel decides what they mean.</p>';
  wireTabs(); bind('#addrule', 'click', () => edit());
  bind('[data-edit]', 'click', (e, b) => edit(r.local.find(x => x.id === b.dataset.edit)));
  bind('[data-ok]', 'click', (e, b) => { const x = r.local.find(z => z.id === b.dataset.ok); formDialog(`Confirm: ${x.title}`, [], 'It matches the policy', () => act('confirm_contract_local_rule', { p_id: x.id, p_decision: 'Confirmed' }, z => z.next), `${esc(x.asks)}<br><b>Open ${esc(x.policy)} and check that this is what it says.</b>`); });
  bind('[data-off]', 'click', (e, b) => act('confirm_contract_local_rule', { p_id: b.dataset.off, p_decision: 'Retired' }, z => z.next));
}

const screen = async () => { const id = param('r'); if (id) return one(id); return tab === 'Contracts' ? list() : rules(); };
export default { async 'Contract review'() {
  if (!document.getElementById('doccss')) document.head.append(Object.assign(document.createElement('link'), { id: 'doccss', rel: 'stylesheet', href: '/app/doc.css' }));
  return screen();
} };
