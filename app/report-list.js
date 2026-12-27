// Lists you shape, and reports (0604). One component for both: search, filters, sort by any column, choose the columns, add up,
// group, save it for next time or for everyone, and download it. The server reads, sorts and counts (run_report), as the person
// asking, so a list never holds a row they could not open.
import './lists-style.js';
import { esc, day, money, num, rpc, status, toast, formDialog, dl, district, always } from './ui.js';
import { partFailed } from './parts.js';
import { fiscalYear } from './today.js';
import { saveCsv } from './download.js';

let known, knownBy;   // the sources this person may read, asked for once, and again when someone else signs in or changes job
export const sources = () => { if (knownBy !== district.who) { known = null; knownBy = district.who; } return known ||= always(() => rpc('report_sources')).then(r => r.sources).catch(e => { known = null; throw e; }); };
const WHEN = [['today', 'today'], ['last_7_days', 'the last 7 days'], ['last_30_days', 'the last 30 days'], ['this_month', 'this month'], ['last_month', 'last month'], ['this_year', 'this fiscal year'], ['last_year', 'last fiscal year']];
const OPS = { text: [['has', 'has'], ['is', 'is'], ['starts', 'starts with'], ['not', 'is not'], ['from', 'is from'], ['to', 'is up to'], ['blank', 'is blank'], ['not_blank', 'is not blank']],
  money: [['from', 'is at least'], ['to', 'is at most'], ['is', 'is'], ['not', 'is not']], date: [['in', 'is in'], ['from', 'is on or after'], ['to', 'is on or before'], ['is', 'is on'], ['blank', 'is blank'], ['not_blank', 'is not blank']], yes: [['is', 'is']] };
OPS.number = OPS.money; OPS.status = OPS.text;
export const cell = (v, t) => v == null || v === '' ? '' : t === 'money' ? money(v, true) : t === 'date' ? day(v) : t === 'yes' ? (v ? 'Yes' : 'No') : t === 'number' ? String(+v) : String(v);
const FY = { this_year: 'this fiscal year', next_year: 'next fiscal year', last_year: 'last fiscal year' };   // said in words, a saved list means the same thing next year
const OWN = new Set(['invoice_accounts', 'order_accounts', 'request_accounts', 'accounts', 'invoices', 'orders', 'requests', 'journal', 'ledger', 'budget', 'receipts']);   // sources whose account opens its own page
const html = (v, t) => t === 'status' && v ? status(v) : esc(cell(v, t));

/** o: { source, screen, columns, sort, base (filters always on), show: [{ value, label, filters }], actions: row => html, open: { k: row => void }, ready: (box, rows), builder, spec, empty } */
export async function reportList(host, o) {
  if (!host) return null;
  let src; try { src = (await sources()).find(s => s.source === (o.spec?.source || o.source)); } catch (e) { partFailed(host, e, () => reportList(host, o)); if (e.kind === 'denied') host.innerHTML = `<div class="empty">${esc(e.message)}</div>`; return null; }
  if (!src) { host.innerHTML = '<div class="empty">You can\'t open this list.</div>'; return null; }
  const by = Object.fromEntries(src.columns.map(c => [c.k, c])), SIZE = 50;
  const fresh = () => ({ source: src.source, columns: o.columns || src.columns.filter(c => c.d).map(c => c.k), filters: [], group: [], sort: o.sort || null });
  let spec = { ...fresh(), ...structuredClone(o.spec || {}) }, show = o.show?.[0]?.value, q = o.q || '', offset = 0, turn = 0, wait, saved = [];
  const whole = () => [...(o.base || []), ...(o.show?.find(s => s.value === show)?.filters || []), ...spec.filters];   // the filters on now, the screen's own and the chip's among them
  const chips = v => { show = v; els('[data-show]').forEach(x => { x.classList.toggle('on', x.dataset.show === v); x.setAttribute('aria-pressed', x.dataset.show === v); }); };
  const asked = () => ({ ...spec, q, sums: true, filters: whole() });
  const el = s => host.querySelector(s), els = s => [...host.querySelectorAll(s)];

  host.innerHTML = `${o.show ? `<div class="chips" role="group" aria-label="Show">${o.show.map(s => `<button type="button" class="chip${s.value === show ? ' on' : ''}" aria-pressed="${s.value === show}" data-show="${esc(s.value)}">${esc(s.label)}</button>`).join('')}</div>` : ''}
    <div class="tbar" role="search"><label class="tq"><span class="tsr">Search ${esc(src.name.toLowerCase())}</span><input type="search" data-rq value="${esc(q)}" placeholder="Search ${esc(src.name.toLowerCase())}"></label>
      ${o.screen ? '<label class="tf"><span class="tsr">Saved list</span><select data-rsaved aria-label="Saved list"></select></label>' : ''}
      <button type="button" class="ghost sm" data-rshape aria-expanded="${!!o.builder}">Filters and columns</button><span class="tcount small muted" data-rn aria-live="polite"></span>
      ${dl.on && !src.private ? '<button type="button" class="ghost sm" data-rdl>Download</button>' : ''}</div>
    <div class="shape" data-shape ${o.builder ? '' : 'hidden'}></div><div data-rrows aria-busy="true"></div>
    <p class="formactions" data-rnav hidden><button type="button" class="ghost sm" data-rp="-1">Earlier rows</button> <button type="button" class="ghost sm" data-rp="1">More rows</button></p>`;

  function shape() {
    const f = (x, i) => { const c = by[x.k] || src.columns[0], ops = OPS[c.t], none = x.op === 'blank' || x.op === 'not_blank';
      return `<div class="frow" data-i="${i}"><select data-fk aria-label="Column">${src.columns.map(y => `<option value="${y.k}" ${y.k === c.k ? 'selected' : ''}>${esc(y.label)}</option>`).join('')}</select>
        <select data-fo aria-label="How">${ops.map(([v, l]) => `<option value="${v}" ${v === x.op ? 'selected' : ''}>${l}</option>`).join('')}</select>
        ${none ? '' : c.t === 'yes' ? `<select data-fv aria-label="Value"><option value="true" ${x.v !== 'false' ? 'selected' : ''}>Yes</option><option value="false" ${x.v === 'false' ? 'selected' : ''}>No</option></select>`
          : c.k === 'fiscal_year' ? `<select data-fv aria-label="Year">${[...new Set([...Object.keys(FY), ...[1, 0, -1, -2, -3, -4].map(n => String(fiscalYear() + n)), String(x.v || 'this_year')])].map(v => `<option value="${esc(v)}" ${v === String(x.v || 'this_year') ? 'selected' : ''}>${esc(FY[v] || v)}</option>`).join('')}</select>`
          : c.t === 'date' && x.op === 'in' ? `<select data-fv aria-label="When">${WHEN.map(([v, l]) => `<option value="${v}" ${v === x.v ? 'selected' : ''}>${l}</option>`).join('')}</select>`
          : `<input data-fv aria-label="Value" type="${c.t === 'date' ? 'date' : 'text'}" ${c.t === 'money' || c.t === 'number' ? 'inputmode="decimal"' : ''} value="${esc(x.v ?? '')}">`}
        <button type="button" class="ghost sm" data-fx aria-label="Remove this filter">Remove</button></div>`; };
    const grouped = spec.group.length > 0;
    el('[data-shape]').innerHTML = `<div><b>Only rows where</b>${spec.filters.map(f).join('') || '<p class="small muted">No filter yet. Every row is shown.</p>'}<button type="button" class="ghost sm" data-fadd>Add a filter</button></div>
      <div><b>Add up by</b> <span class="small muted">Shows one row for each, with the totals.</span><div class="pickcols">${src.columns.filter(c => c.t !== 'money').map(c => `<label><input type="checkbox" data-grp="${c.k}" ${spec.group.includes(c.k) ? 'checked' : ''}> ${esc(c.label)}</label>`).join('')}</div></div>
      <div><b>${grouped ? 'Amounts to add up' : 'Columns'}</b><div class="pickcols">${src.columns.filter(c => !grouped || c.t === 'money').map(c => `<label><input type="checkbox" data-col="${c.k}" ${spec.columns.includes(c.k) ? 'checked' : ''}> ${esc(c.label)}</label>`).join('')}</div></div>
      <p class="formactions"><button type="button" class="ghost sm" data-rreset>Start over</button> <button type="button" class="primary sm" data-rsave>Save this ${o.screen ? 'list' : 'report'}</button></p>`;
    els('.frow').forEach(r => { const x = spec.filters[+r.dataset.i];
      r.querySelector('[data-fk]').addEventListener('change', e => { x.k = e.target.value; x.op = OPS[by[x.k].t][0][0]; x.v = by[x.k].t === 'date' || x.k === 'fiscal_year' ? 'this_year' : by[x.k].t === 'yes' ? 'true' : ''; shape(); again(); });
      r.querySelector('[data-fo]').addEventListener('change', e => { x.op = e.target.value; if (by[x.k].t === 'date') x.v = x.op === 'in' ? 'this_year' : ''; shape(); again(); });
      const v = r.querySelector('[data-fv]'); v?.addEventListener(v.localName === 'select' || v.type === 'date' ? 'change' : 'input', e => { x.v = e.target.value; again(300); });
      r.querySelector('[data-fx]').addEventListener('click', () => { spec.filters.splice(+r.dataset.i, 1); shape(); again(); }); });
    el('[data-fadd]').addEventListener('click', () => { const c = src.columns.find(y => y.t === 'status') || src.columns[0]; spec.filters.push({ k: c.k, op: OPS[c.t][0][0], v: '' }); shape(); });
    els('[data-grp]').forEach(b => b.addEventListener('change', () => { const was = spec.group.length; spec.group = b.checked ? [...spec.group, b.dataset.grp].slice(0, 4) : spec.group.filter(k => k !== b.dataset.grp); spec.sort = null;
      if (!was && spec.group.length) spec.columns = src.columns.filter(c => c.t === 'money' && c.d).map(c => c.k); if (was && !spec.group.length) spec.columns = fresh().columns; shape(); again(); }));
    els('[data-col]').forEach(b => b.addEventListener('change', () => { spec.columns = src.columns.map(c => c.k).filter(k => k === b.dataset.col ? b.checked : spec.columns.includes(k)); if (!spec.columns.length && !spec.group.length) { spec.columns = [b.dataset.col]; b.checked = true; } again(); }));
    el('[data-rreset]').addEventListener('click', () => { spec = fresh(); if (el('[data-rsaved]')) el('[data-rsaved]').value = ''; if (o.show) chips(o.show[0].value); shape(); again(); });
    el('[data-rsave]').addEventListener('click', save);
  }
  const mineNow = () => saved.find(r => r.id === (el('[data-rsaved]')?.value || o.id) && r.mine);
  function save() {
    const m = mineNow();
    formDialog(`Save this ${o.screen ? 'list' : 'report'}`, [{ name: 'n', label: 'Name', required: true, value: m?.name || '', full: true, placeholder: 'Bills over $10,000 waiting on me' }, { name: 'd', label: 'What it is for (optional)', value: m?.note || '', full: true },
      { name: 's', label: 'Who sees it', type: 'select', value: m?.shared ? 'all' : 'me', options: [{ value: 'me', label: 'Only me' }, { value: 'all', label: 'Everyone in the business office' }] },
      ...(m ? [{ name: 'c', label: 'Save as', type: 'select', options: [{ value: 'same', label: `Change "${m.name}"` }, { value: 'new', label: 'A new one' }] }] : [])], 'Save', async d => {
      try { const r = await rpc('save_report', { p_name: d.n, p_spec: { ...spec, filters: whole() }, p_screen: o.screen || null, p_shared: d.s === 'all', p_note: d.d || null, p_id: m && d.c === 'same' ? m.id : null });
        document.querySelector('#dlg').close(); toast('Saved.', 'ok'); o.id = r.id; await listSaved(r.id); o.saved?.(r.id); } catch (e) { toast(e.message, 'bad'); }
    }, 'A shared list shares the question, not the rows: each person sees only what they could already open.');
  }
  async function listSaved(pick = '') {
    const box = el('[data-rsaved]'); if (!box && !o.id) return;
    saved = (await rpc('my_reports').catch(() => ({ reports: [] }))).reports;
    if (!box) return;
    const here = saved.filter(r => r.screen === o.screen);
    box.innerHTML = `<option value="">All of them</option>${here.map(r => `<option value="${esc(r.id)}" ${r.id === pick ? 'selected' : ''}>${esc(r.name)}${r.mine ? '' : ` (${esc(r.by)})`}</option>`).join('')}`;
    box.closest('label').hidden = !here.length;
  }

  async function draw() {
    const mine = ++turn, box = el('[data-rrows]'); box.setAttribute('aria-busy', 'true');
    let r; try { r = await rpc('run_report', { p_spec: asked(), p_offset: offset, p_limit: SIZE }); } catch (e) { if (mine === turn) { partFailed(box, e, draw); if (e.kind === 'denied') box.innerHTML = `<div class="empty">${esc(e.message)}</div>`; box.removeAttribute('aria-busy'); } return; }
    if (mine !== turn || !host.isConnected) return;
    const cols = r.columns, sort = spec.sort || {}, acts = !r.grouped && o.actions, opens = { ...(r.rows[0] && 'account' in r.rows[0] && OWN.has(src.source) ? { account: x => import('./account-card.js').then(m => m.openAccount(x.account)) } : {}), ...(r.grouped ? {} : o.open) };
    box.innerHTML = !r.rows.length ? `<div class="empty">${q || spec.filters.length ? 'No match. Change the search or a filter.' : esc(o.empty || 'Nothing here yet.')}</div>` : `<div class="tablewrap" tabindex="0" role="region" aria-label="${esc(src.name)}"><table><thead><tr>${cols.map(c =>
        `<th scope="col" class="${c.t === 'money' || c.t === 'number' ? 'num' : ''}" aria-sort="${sort.k === c.k ? (sort.desc ? 'descending' : 'ascending') : 'none'}"><button type="button" class="thsort" data-sort="${c.k}">${esc(c.label)}</button></th>`).join('')}${acts ? '<td></td>' : ''}</tr></thead>
      <tbody>${r.rows.map((x, n) => `<tr>${cols.map(c => { const v = html(x[c.k], c.t); return `<td class="${c.t === 'money' || c.t === 'number' ? 'num' : ''}">${v && opens[c.k] ? `<button type="button" class="linkbtn" data-open="${c.k}" data-n="${n}">${v}</button>` : v}</td>`; }).join('')}${acts ? `<td>${o.actions(x)}</td>` : ''}</tr>`).join('')}</tbody>
      ${r.total > 1 && Object.values(r.sums || {}).some(v => v != null) ? `<tfoot><tr>${cols.map((c, i) => `<td class="${c.t === 'money' || c.t === 'number' ? 'num' : ''}">${r.sums[c.k] != null ? `<b>${esc(cell(r.sums[c.k], c.t))}</b>` : i === 0 ? `<b>Total${spec.source === 'payments' && !spec.group?.length ? ', without voided' : ''}</b>` : ''}</td>`).join('')}${acts ? '<td></td>' : ''}</tr></tfoot>` : ''}</table></div>`;
    box.removeAttribute('aria-busy');
    if (r.note) box.insertAdjacentHTML('beforeend', `<p class="small muted">${esc(r.note)}</p>`);
    el('[data-rn]').textContent = r.total ? `${num(offset + 1)} to ${num(offset + r.rows.length)} of ${num(r.total)}` : '';
    el('[data-rnav]').hidden = r.total <= SIZE; el('[data-rp="-1"]').disabled = !offset; el('[data-rp="1"]').disabled = offset + r.rows.length >= r.total;
    box.querySelectorAll('[data-sort]').forEach(b => b.addEventListener('click', () => { const k = b.dataset.sort, c = by[k], down = !c || c.t === 'money' || c.t === 'date' || c.t === 'number'; spec.sort = spec.sort?.k === k ? { k, desc: !spec.sort.desc } : { k, desc: down }; again(); }));
    box.querySelectorAll('[data-open]').forEach(b => b.addEventListener('click', () => opens[b.dataset.open](r.rows[+b.dataset.n])));
    o.ready?.(box, r.rows, api);
  }
  const again = (ms = 0) => { clearTimeout(wait); offset = 0; wait = setTimeout(draw, ms); };
  async function save_csv(btn) {
    btn.disabled = true;
    try { const rows = []; let r, at = 0;
      do { r = await rpc('run_report', { p_spec: { ...asked(), sums: false }, p_offset: at, p_limit: 5000 }); rows.push(...r.rows); at += 5000; } while (rows.length < r.total && r.rows.length && at < 100000);
      if (!rows.length) return toast('No rows match, so there is nothing to download.', 'bad');
      if (rows.length < r.total) toast(`The file holds the first ${num(rows.length)} of ${num(r.total)} rows. Add a filter, such as a year or a fund, and download the rest in parts.`, 'bad');
      await saveCsv(o.name || o.screen || 'Reports', r.columns.map(c => c.label), rows.map(x => r.columns.map(c => c.t === 'yes' ? cell(x[c.k], 'yes') : x[c.k] ?? '')), o.screen || 'Reports');
    } catch (e) { toast(e.message, 'bad'); } finally { btn.disabled = false; }
  }
  el('[data-rq]').addEventListener('input', e => { q = e.target.value.trim(); again(250); });
  el('[data-rshape]').addEventListener('click', e => { const s = el('[data-shape]'); s.hidden = !s.hidden; e.target.setAttribute('aria-expanded', String(!s.hidden)); if (!s.hidden) shape(); });
  el('[data-rdl]')?.addEventListener('click', e => save_csv(e.target));
  el('[data-rsaved]')?.addEventListener('change', e => { const r = saved.find(x => x.id === e.target.value); spec = r ? { ...fresh(), ...structuredClone(r.spec) } : fresh(); if (o.show) chips(r ? null : o.show[0].value); if (!el('[data-shape]').hidden) shape(); again(); });
  els('[data-rp]').forEach(b => b.addEventListener('click', () => { offset = Math.max(0, offset + SIZE * +b.dataset.rp); draw(); host.scrollIntoView?.({ block: 'nearest' }); }));
  els('[data-show]').forEach(b => b.addEventListener('click', () => { chips(b.dataset.show); again(); }));
  const api = { reload: draw, spec: () => spec };
  if (o.builder) shape();
  listSaved(o.id || '');
  await draw();
  return api;
}
