// Student Records Stack: the SIS screens (work order docs/work-orders/2026-12-04-sis.md). Each screen reads one
// server function and never a student table: restricted fields arrive masked, and a reveal is a logged act.
import { main, esc, day, when, rpc, act, bind, toast, pill, status, table, kpis, head, card, formDialog, openDialog, closeDialog } from '../ui.js';

export const list = v => Array.isArray(v) ? v : (typeof v === 'string' ? JSON.parse(v || '[]') : []);
export const CLASS = { directory: ['Directory', ''], education: ['Education record', ''], restricted: ['Restricted', 'warn'], high: ['Highly restricted', 'bad'] };
export const cls = c => pill((CLASS[c] || [c])[0], (CLASS[c] || [])[1]);
// One overview call per screen; a refusal or an error becomes the page's notice.
export async function load(title, fn, params = {}) {
  try { const r = await rpc(fn, params); if (!r || r.allowed === false) { main().innerHTML = head(title) + `<div class="notice">${esc(r?.reason || 'This screen isn\'t part of your role.')}</div>`; return null; } return r; }
  catch (e) { main().innerHTML = head(title) + `<div class="notice">${esc(e.message)}</div>`; return null; }
}
// Asks why, reveals one value once, and shows it in a dialog. The server logs it.
export function reveal(tbl, col, row, label) {
  formDialog(`Show ${label}`, [{ name: 'reason', label: 'Why do you need it?', required: true, full: true, help: 'Kept with the access log.' }], 'Show', async f => {
    try { const r = await rpc('reveal_student_field', { p_tbl: tbl, p_col: col, p_row: row, p_reason: f.reason });
      if (r.allowed === false) return toast(r.reason, 'bad');
      openDialog(r.label, `<p class="big"><b>${esc(r.value ?? 'Nothing on file')}</b></p><p class="small muted">Shown once. This was logged.</p><p class="formactions"><button class="primary" id="rvx">Done</button></p>`,
        d => d.querySelector('#rvx').addEventListener('click', closeDialog));
    } catch (e) { toast(e.message, 'bad'); }
  }, 'Masked fields are shown one at a time, to people whose role needs them.');
}
const csv = rows => { const k = Object.keys(rows[0] || {}); const q = v => `"${String(v ?? '').replace(/"/g, '""')}"`;
  return [k.join(','), ...rows.map(r => k.map(c => q(Array.isArray(r[c]) ? r[c].join('; ') : r[c])).join(','))].join('\n'); };
function save(name, text) { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([text], { type: 'text/csv' })); a.download = name; a.click(); }

async function protectionPage() {
  const r = await load('Data protection', 'sis_protection_overview'); if (!r) return;
  const exports = list(r.exports), shares = list(r.shares), fields = list(r.fields), log = list(r.log), kinds = list(r.kinds);
  const waiting = exports.filter(x => x.status === 'Waiting');
  main().innerHTML = head('Data protection',
      'Every student field has a class. Restricted fields are masked until someone with the role asks, with a reason. Exports state a purpose and a destination, and large or sensitive ones wait for a second person.',
      r.can_export ? '<button class="primary" id="newexport">Ask for an export</button>' : '') +
    kpis([{ label: 'Exports waiting', value: waiting.length, tone: waiting.length ? 'warn' : 'ok', sub: 'for a second person' },
          { label: 'Shares turned on', value: shares.filter(s => s.enabled).length, sub: `of ${shares.length} to other stacks` },
          { label: 'Restricted fields', value: fields.filter(f => f.class === 'restricted' || f.class === 'high').length, sub: 'masked or encrypted' },
          { label: 'Sensitive acts logged', value: log.length, sub: r.manager ? 'latest 100' : 'visible to Student Services' }]) +
    card('Exports', table(exports, [
      { h: 'What', html: x => `<b>${esc(kinds.find(k => k.kind === x.kind)?.label || x.kind)}</b><div class="small muted">${esc(x.purpose)}</div>` },
      { h: 'Students', v: x => x.count }, { h: 'Going to', v: x => x.destination },
      { h: 'Includes', html: x => list(x.classes).map(cls).join(' ') }, { h: 'Asked by', html: x => `${esc(x.who || '')}<div class="small muted">${when(x.at)}</div>` },
      { h: 'Status', html: x => status(x.status) },
      { h: '', html: x => x.status === 'Waiting' && !x.mine && r.can_approve ? `<button class="ghost sm" data-ok="${x.id}">Approve</button> <button class="ghost sm" data-no="${x.id}">Refuse</button>`
          : x.status === 'Ready' && x.mine ? `<button class="primary sm" data-dl="${x.id}">Download</button>` : '' }],
      { empty: 'No exports yet.' })) +
    card('What other stacks may read', table(shares, [
      { h: 'Share', html: s => `<b>${esc(s.label)}</b><div class="small muted">to the ${esc(s.consumer)} stack</div>` },
      { h: 'Fields', v: s => list(s.fields).join(', ') }, { h: 'Includes', html: s => list(s.classes).map(cls).join(' ') },
      { h: 'Status', html: s => pill(s.enabled ? 'On' : 'Off', s.enabled ? 'ok' : '') },
      { h: '', html: s => r.manager ? `<button class="ghost sm" data-share="${esc(s.key)}" data-on="${s.enabled ? '' : '1'}">${s.enabled ? 'Turn off' : 'Turn on'}</button>` : '' }],
      { empty: 'No shares defined.', search: false }) + '<p class="small muted">A stack never reads student tables. It gets a named share with the fewest fields it needs, and never program or disability detail.</p>') +
    card('Field classes', table(fields, [{ h: 'Field', html: f => `<b>${esc(f.label)}</b><div class="small muted">${esc(f.tbl)}.${esc(f.col)}</div>` },
      { h: 'Class', html: f => cls(f.class) },
      { h: 'On screen', v: f => ({ none: 'Shown', year: 'Year only', last4: 'Last four', initial: 'First letter', hidden: 'Hidden' })[f.mask] }], { search: false })) +
    (r.manager ? card('Access review', r.review
        ? `<p class="small">Due ${day(r.review.due)}. Anything not confirmed by then lapses.</p>` + table(list(r.review.items), [{ h: 'Person', v: i => i.name }, { h: 'Permission', v: i => i.label },
            { h: '', html: i => i.confirmed ? pill('Confirmed', 'ok') : `<button class="ghost sm" data-confirm="${i.person}|${esc(i.capability)}">Confirm</button>` }], { search: false })
        : '<p class="small">No review is open.</p><button class="ghost" id="openreview">Start an access review</button>') +
      card('Access log', table(log, [{ h: 'When', v: l => when(l.at) }, { h: 'Who', v: l => l.who }, { h: 'Did', html: l => pill(({ reveal: 'Revealed', decrypt: 'Opened', export: 'Exported', break_glass: 'Emergency access', share: 'Shared' })[l.action] || l.action, l.action === 'break_glass' ? 'bad' : '') },
        { h: 'Student', v: l => l.student || '' }, { h: 'Field', v: l => l.field || '' }, { h: 'Reason', v: l => l.reason || '' }], { empty: 'Nothing logged yet.' })) : '');
  bind('#newexport', 'click', () => formDialog('Ask for an export', [
    { name: 'kind', label: 'What', type: 'select', options: kinds.map(k => ({ value: k.kind, label: k.label })) },
    { name: 'destination', label: 'Where is it going?', required: true, placeholder: 'Printed, a vendor, a state system' },
    { name: 'purpose', label: 'What is it for?', type: 'textarea', required: true, full: true }], 'Ask', async f => {
      const x = await rpc('request_student_export', { p_kind: f.kind, p_purpose: f.purpose, p_destination: f.destination });
      if (x.allowed === false) return toast(x.reason, 'bad');
      closeDialog(); toast(x.status === 'Ready' ? `Ready. ${x.warning}` : `Waiting for a second person. ${x.warning}`, 'ok'); protectionPage();
    }, 'You get the students at your campuses. The purpose and destination are kept with the log, and each student\'s record shows the export.'));
  bind('[data-ok]', 'click', (e, b) => act('decide_student_export', { p_id: b.dataset.ok, p_approve: true }, 'Approved'));
  bind('[data-no]', 'click', (e, b) => act('decide_student_export', { p_id: b.dataset.no, p_approve: false }, 'Refused'));
  bind('[data-dl]', 'click', async (e, b) => { const x = await rpc('download_student_export', { p_id: b.dataset.dl });
    if (x.allowed === false) return toast(x.reason, 'bad'); save(`${x.kind}.csv`, csv(list(x.rows))); protectionPage(); });
  bind('[data-share]', 'click', (e, b) => act('set_student_share', { p_key: b.dataset.share, p_on: !!b.dataset.on }, 'Saved'));
  bind('#openreview', 'click', () => act('open_sis_access_review', {}, 'Review opened'));
  bind('[data-confirm]', 'click', (e, b) => { const [p, c] = b.dataset.confirm.split('|'); act('confirm_sis_access', { p_review: r.review.id, p_person: p, p_capability: c }, 'Confirmed'); });
}

const pages = { 'Data protection': protectionPage };
export default pages;
