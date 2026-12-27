// Core › Backups, below the backups (0368): a full copy of the district's records, which one person asks for, a second
// approves and a third receives; and the reporting copy, counts and amounts for a reporting tool. Loaded with that screen.
import { esc, rpc, act, toast, pill, table, card, formDialog, openDialog, bind, when, num, day } from './ui.js';
import { partLine } from './parts.js';
import { withCode, actWithCode } from './mfa.js';

const TONE = { Waiting: 'warn', 'Being made': 'warn', Ready: 'ok', Failed: 'bad', Refused: 'bad' };
const words = s => { const t = String(s).replace(/_/g, ' '); return t[0].toUpperCase() + t.slice(1); };

export async function copies(el) {
  if (!el) return;
  const again = () => copies(el);
  const [c, r] = await Promise.all([rpc('district_copies_overview').catch(e => ({ problem: e })), rpc('reporting_copy_overview').catch(e => ({ problem: e }))]);
  if (!el.isConnected) return;
  el.innerHTML = (c.problem ? '' : fullCopy(c)) + (r.problem ? '' : reporting(r)) + ([c, r].some(x => x.problem && x.problem.kind !== 'denied') ? partLine([c, r].map(x => x.problem).find(x => x && x.kind !== 'denied')) : '');
  el.querySelector('[data-redo]')?.addEventListener('click', again);
  const find = b => c.copies.find(x => x.id === b.closest('[data-id]').dataset.id);
  const on = (q, f) => bind(q, 'click', (e, b) => f(b), el);
  on('#askcopy', () => formDialog('Ask for a full copy', [
      { name: 'reason', label: 'Why the district needs it', type: 'textarea', required: true, full: true },
      { name: 'to', label: 'Who receives it', type: 'select', required: true, options: c.receivers.map(p => ({ value: p.id, label: `${p.name}, ${p.title || 'staff'}` })) },
      { name: 'where', label: 'Where it will be kept', required: true, placeholder: 'The district\'s own server, encrypted' }], 'Ask',
    f => actWithCode(() => rpc('request_district_copy', { p_reason: f.reason, p_receiver: f.to, p_going_to: f.where }), x => `Asked. ${num(x.rows)} rows in ${num(x.tables)} tables wait for a second person's yes.`, again),
    'You can\'t receive it yourself: the System Architect never reads records. Someone else approves, and neither of you downloads it.'));
  on('[data-what]', b => contents(find(b), c));
  on('[data-yes]', b => { const x = find(b); if (!confirm(`Approve a full copy of the district's records for ${x.receiver}? It holds every table, student and employee records included.`)) return;
    actWithCode(() => rpc('decide_district_copy', { p_copy: x.id, p_approve: true }), 'Approved. It is made within the hour.', again); });
  on('[data-no]', b => formDialog('Refuse the full copy', [{ name: 'n', label: 'Why', type: 'textarea', required: true, full: true }], 'Refuse',
    f => actWithCode(() => rpc('decide_district_copy', { p_copy: find(b).id, p_approve: false, p_note: f.n }), 'Refused.', again)));
  on('[data-back]', b => rpc('withdraw_district_copy', { p_copy: find(b).id }).then(() => { toast('Withdrawn', 'ok'); again(); }, e => toast(e.message, 'bad')));
  on('[data-get]', async b => { try {
    const { callFunction } = await import('./cloud.js');
    const got = await withCode(async () => { try { const x = await callFunction('district-backup', '?do=copy-download', { copy: find(b).id }); if (x?.allowed === false) throw new Error(x.reason); return x; } catch (e) { throw new Error(e.detail?.reason || e.message); } });
    Object.assign(document.createElement('a'), { href: got.url, download: got.name, rel: 'noopener' }).click();
    openDialog('Check the download', `<p><b>${esc(got.name)}</b> is downloading. The link works for one minute. Its SHA-256 fingerprint must be:</p><p><code>${esc(got.sha256)}</code></p>
      <p>It opens only with one of the district's backup key files: <code>node scripts/copy-open.mjs ${esc(got.name)} KEY.json --out FOLDER</code>. Once opened, the files are no longer sealed. Keep them where the district keeps its records.</p>`);
  } catch (e) { toast(e.message, 'bad'); } });
  on('#repon', () => { const to = !r.on;
    if (to && !confirm('Turn on the reporting copy? Its views then hold counts and amounts. Nothing can read them until the district sets up a way in.')) return;
    act('set_setting', { p_key: 'reporting_copy_on', p_value: to }, to ? 'The reporting copy is on' : 'The reporting copy is off and empty').then(again); });
  on('[data-view]', async b => { try { const v = r.views.find(x => x.name === b.dataset.view), got = await rpc('reporting_copy_overview', { p_view: v.name });
    openDialog(words(v.name), `<p>${esc(v.what)}</p>` + table(got.rows || [], v.columns.map(k => ({ h: words(k), num: typeof got.rows?.[0]?.[k] === 'number', v: x => k === 'month' ? day(x[k]) : k === 'hidden' ? (x[k] ? 'Small group' : '') : x[k] ?? '' })), { search: false, download: false, empty: r.on ? 'Nothing recorded yet.' : 'Empty while the reporting copy is off.' }));
  } catch (e) { toast(e.message, 'bad'); } });
}

const fullCopy = c => card('A full copy of the district\'s records', `<p>For a district that is moving to another system, or that must hand its records over. One sealed file for each table, with a list of what is in it.
    The System Architect asks, a second person approves, and a third receives it. The Superintendent is always one of them. It opens only with a backup key file the district keeps offline.</p>
    ${c.has_key ? '' : `<p>${pill('Needs a backup key', 'warn')} Add a backup key above and have a second person approve it. Until then a copy can be asked for and not made.</p>`}
    ${c.can_ask ? '<div class="row"><button class="primary" id="askcopy">Ask for a full copy</button></div>' : ''}` +
  table(c.copies, [{ h: 'Asked for', html: x => `<div data-id="${esc(x.id)}"><b>${esc(x.requested_by)}</b> ${esc(when(x.requested_at))}<div class="small">${esc(x.reason)}</div></div>` },
    { h: 'For', html: x => `${esc(x.receiver)}<div class="small muted">${esc(x.going_to)}</div>` },
    { h: 'What is in it', html: x => `<span data-id="${esc(x.id)}"><button class="ghost sm" data-what>${num(x.contents.length)} tables, ${num(x.rows)} rows</button></span>` },
    { h: 'Status', html: x => `${pill(x.state, TONE[x.state] || '')}${x.decided_by ? `<div class="small muted">${esc(x.decided_by)}, ${esc(when(x.decided_at))}</div>` : ''}${x.note || x.error ? `<div class="small">${esc(x.note || x.error)}</div>` : ''}${
      x.state === 'Ready' ? `<div class="small muted">Deleted from the server ${esc(when(x.expires_at))}</div>` : ''}` },
    { h: '', html: x => `<span data-id="${esc(x.id)}">${x.can_decide ? '<button class="primary sm" data-yes>Approve</button> <button class="ghost sm" data-no>Refuse</button>' : ''}${
      x.can_withdraw ? '<button class="ghost sm" data-back>Withdraw</button>' : ''}${x.can_download ? '<button class="primary sm" data-get>Download</button>' : ''}</span>` }],
    { search: false, download: false, empty: 'No one has asked for a full copy.' }));

function contents(x, c) {
  const kids = x.contents.filter(t => t.students);
  openDialog('What would be in the copy', `<p><b>${num(x.contents.length)}</b> tables and <b>${num(x.rows)}</b> rows, counted when it was asked for. <b>${num(kids.length)}</b> of the tables point at a student or a family.</p>
    <p class="small muted">Never in it: ${esc(c.never_in_it)}</p>` + table(x.contents, [{ h: 'Table', v: t => words(t.table) }, { h: 'Rows', num: true, v: t => num(t.rows) },
      { h: 'Students', html: t => t.students ? pill('Points at a student', 'warn') : '' }, { h: 'Left out', v: t => (t.left_out || []).map(words).join(', ') }], { download: false }));
}

const reporting = r => card('Reporting copy', `<p>Counts and amounts by campus, month and department, for a reporting tool the district already owns. No names and no student or employee records. A count of students or staff below ${num(r.least)} is left blank.</p>
    <p>${pill(r.on ? 'On' : 'Off', r.on ? 'ok' : '')} ${r.on ? 'The views hold figures. Nothing outside K12 Stack can read them until the district sets up a way in (docs/reporting-copy.md).' : 'Every view is empty until the System Architect turns it on.'}
      ${r.may_change ? `<button class="ghost sm" id="repon">${r.on ? 'Turn it off' : 'Turn it on'}</button>` : ''}</p>` +
  table(r.views, [{ h: 'View', html: v => `<b>${esc(words(v.name))}</b><div class="small">${esc(v.what || '')}</div>` }, { h: 'Columns', v: v => v.columns.map(words).join(', ') },
    ...(r.may_read ? [{ h: '', html: v => `<button class="ghost sm" data-view="${esc(v.name)}" aria-label="See ${esc(words(v.name))}">See it</button>` }] : [])], { search: false, download: false }));
