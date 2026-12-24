// Bills that come every month (0605): rent, copiers, power. Set up once; each month they are ticked, the amount is checked, and all go
// in together. Each still goes through the match, the duplicate check and approval like any other bill.
import { zone } from './today.js';
import { esc, money, day, rpc, table, pill, status, openDialog, closeDialog, toast } from './ui.js';
import { splitRows } from './bill-split.js';

const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const thisMonth = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }).slice(0, 7);
let month = null;
export async function repeating(host, R, cats) {
  month ||= thisMonth();
  const r = await rpc('repeating_bills_for', { p_month: `${month}-01` }), due = r.bills.filter(b => b.due), again = () => repeating(host, R, cats), name = new Date(`${month}-15T12:00:00`).toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
  host.innerHTML = `<div class="tbar"><label class="tf"><span class="tsr">Month</span><input type="month" data-rbm value="${month}" aria-label="Month"></label><span class="tcount small muted">${due.length} to enter for ${esc(name)}</span><button type="button" class="ghost sm" data-rbnew>New repeating bill</button></div>
    ${table(r.bills, [{ h: '', html: b => b.due ? `<input type="checkbox" data-rb="${esc(b.id)}" checked aria-label="Enter ${esc(b.name)}">` : '' }, { h: 'Bill', html: b => `<button type="button" class="linkbtn" data-rbed="${esc(b.id)}">${esc(b.name)}</button><div class="muted small">${esc(b.vendor)} · ${esc(b.category)}${b.accounts.length > 1 ? ` · split between ${b.accounts.length} accounts` : ` · ${esc(b.accounts[0].account)}`}</div>` },
      { h: 'Last time', html: b => b.last ? `${money(b.last.amount, true)}<div class="muted small">${day(b.last.on)}</div>` : '' }, { h: 'This time', html: b => b.due ? `<input data-rba="${esc(b.id)}" type="number" step="0.01" min="0.01" value="${esc(b.amount)}" aria-label="Amount of ${esc(b.name)}" style="width:9em">` : money(b.amount, true) },
      { h: 'Invoice number', html: b => b.due ? `<input data-rbn="${esc(b.id)}" placeholder="${esc(b.name)} ${month}" aria-label="Invoice number of ${esc(b.name)}" style="width:11em">` : esc(b.invoice || '') },
      { h: '', html: b => b.invoice ? status(b.status) : !b.active ? pill('Off') : b.due ? pill('To enter', 'warn') : pill('Not this month') }], { search: false, download: false, limit: 500, empty: 'No repeating bills yet. Set up the rent, the copiers and the power once, and enter them together each month.' })}
    ${due.length ? '<p class="formactions"><button type="button" class="primary" data-rbgo>Enter the ticked bills</button></p>' : ''}`;
  const el = s => host.querySelector(s);
  el('[data-rbm]').addEventListener('change', e => { month = e.target.value || thisMonth(); again(); });
  el('[data-rbnew]').addEventListener('click', () => edit(null, R, cats, again));
  host.querySelectorAll('[data-rbed]').forEach(b => b.addEventListener('click', () => edit(r.bills.find(x => x.id === b.dataset.rbed), R, cats, again)));
  el('[data-rbgo]')?.addEventListener('click', async e => { const ids = [...host.querySelectorAll('[data-rb]')].filter(b => b.checked).map(b => b.dataset.rb);
    if (!ids.length) return toast('Tick at least one bill.', 'bad'); e.target.disabled = true;
    try { const x = await rpc('enter_repeating_bills', { p_month: `${month}-01`, p_bills: ids.map(id => ({ id, amount: host.querySelector(`[data-rba="${id}"]`).value, invoice_no: host.querySelector(`[data-rbn="${id}"]`).value })) }), look = x.bills.filter(b => b.status !== 'Ready for approval');
      toast(`${x.done} entered.${look.length ? ` Look at ${look.map(b => `${b.name}: ${b.status.toLowerCase()}`).join('; ')}.` : ' All are ready for approval.'}${x.left.length ? ` Left: ${x.left.map(b => `${b.name || b.id}: ${b.reason}`).join(' ')}` : ''}`, look.length || x.left.length ? 'bad' : 'ok'); await again();
    } catch (err) { toast(err.message, 'bad'); e.target.disabled = false; } });
}
function edit(b, R, cats, after) {
  openDialog(b ? b.name : 'New repeating bill', `<form id="rbform"><div class="grid2"><label>Name<input name="n" required value="${esc(b?.name || '')}" placeholder="Copier lease"></label>
    <label>Vendor<select name="v" required>${R.$list('vendor').map(v => `<option value="${esc(v.key)}" ${v.key === b?.vendor_key ? 'selected' : ''}>${esc(v.name)}</option>`).join('')}</select></label>
    <label>Kind<select name="c">${cats.map(c => `<option ${c === b?.category ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select></label><label>Day of the month<input name="day" type="number" min="1" max="31" required value="${b?.day || 1}"></label>
    <label>Last month it comes (optional)<input name="ends" type="date" value="${esc(b?.ends || '')}"></label>${b ? `<label>Status<select name="on"><option value="1" ${b.active ? 'selected' : ''}>On</option><option value="" ${b.active ? '' : 'selected'}>Off</option></select></label>` : ''}</div>
    <fieldset><legend>Months it comes</legend><div class="pickcols">${MON.map((m, i) => `<label><input type="checkbox" name="m" value="${i + 1}" ${!b || b.months.includes(i + 1) ? 'checked' : ''}> ${m}</label>`).join('')}</div></fieldset>
    <h3 class="dh">Accounts and usual amounts</h3><div id="rbsplit"></div><div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save</button></div></form>`, d => {
    const parts = splitRows(d.querySelector('#rbsplit'), R, { start: b?.accounts || [] });
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#rbform').addEventListener('submit', async e => { e.preventDefault(); const f = e.target, a = parts.read(); if (!a) return;
      try { await rpc('save_repeating_bill', { p_name: f.n.value, p_vendor_key: f.v.value, p_category: f.c.value, p_accounts: a, p_day: +f.day.value, p_months: [...d.querySelectorAll('[name="m"]')].filter(x => x.checked).map(x => +x.value), p_ends: f.ends.value || null, p_id: b?.id || null, p_active: f.on ? !!f.on.value : true }); closeDialog(); toast('Saved.', 'ok'); await after(); } catch (err) { toast(err.message, 'bad'); } });
  });
}
