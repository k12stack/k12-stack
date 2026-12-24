// The accounts a bill is paid from (0605): one, or several that add up to it. Used by a bill, its coding, and bills that repeat.
import './lists-style.js';
import { esc, money, toast } from './ui.js';
import { combo } from './pick.js';

const cents = n => Math.round((+n || 0) * 100) / 100;
/** Draws the rows in box. total: () => the bill's amount, or null where the rows make the amount. Returns read(), which answers [{ account, amount }] or null after saying what is wrong. */
export function splitRows(box, R, { start = [], total = null } = {}) {
  const list = R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} · ${a.name}` }));
  let rows = start.length ? start.map(x => ({ ...x })) : [{}];
  const say = () => { const t = total?.(), got = cents(rows.reduce((a, r) => a + (+r.amount || 0), 0)), n = box.querySelector('[data-ssum]'); if (!n) return;
    n.textContent = rows.length === 1 && total ? '' : total && t ? (got === cents(t) ? 'The shares add up.' : `${money(Math.abs(cents(t - got)), true)} ${got < t ? 'still to share out' : 'too much'}`) : got ? `Total ${money(got, true)}` : ''; };
  const draw = focus => {
    const one = rows.length === 1 && total;
    box.innerHTML = `<table class="jelines"><tbody>${rows.map((r, i) => `<tr><td><input data-sa aria-label="Account ${i + 1}"></td>${one ? '' : `<td class="num"><input data-sm type="number" step="0.01" min="0.01" placeholder="Share" aria-label="Share of account ${i + 1}" value="${esc(r.amount ?? '')}"></td><td><button type="button" class="ghost sm" data-sx aria-label="Remove account ${i + 1}">Remove</button></td>`}</tr>`).join('')}</tbody></table>
      <p class="formactions"><button type="button" class="ghost sm" data-sadd>${one ? 'Split between accounts' : 'Add an account'}</button>${one || !total ? '' : ' <button type="button" class="ghost sm" data-seven>Share evenly</button>'} <span class="small muted" data-ssum aria-live="polite"></span></p>`;
    box.querySelectorAll('tr').forEach((tr, i) => { combo(tr.querySelector('[data-sa]'), list, { value: rows[i].account || '', blank: true, took: v => { rows[i].account = v; } });
      tr.querySelector('[data-sm]')?.addEventListener('input', e => { rows[i].amount = e.target.value; say(); });
      tr.querySelector('[data-sx]')?.addEventListener('click', () => { rows.splice(i, 1); if (!rows.length) rows = [{}]; draw(); }); });
    box.querySelector('[data-sadd]').addEventListener('click', () => { const t = total?.(); if (rows.length === 1 && t && !rows[0].amount) rows[0].amount = t; const left = t ? cents(t - rows.reduce((a, r) => a + (+r.amount || 0), 0)) : 0; rows.push({ amount: left > 0 ? left : '' }); draw(rows.length - 1); });
    box.querySelector('[data-seven]')?.addEventListener('click', () => { const t = cents(total() || 0), each = Math.floor(t * 100 / rows.length) / 100; rows.forEach((r, i) => { r.amount = i ? each : cents(t - each * (rows.length - 1)); }); draw(); });
    say(); if (focus != null) box.querySelectorAll('[data-sa]')[focus]?.focus();
  };
  draw();
  return { say, read() { const t = total?.(), out = rows.length === 1 && total ? [{ account: rows[0].account, amount: cents(t) }] : rows.filter(r => r.account || +r.amount).map(r => ({ account: r.account, amount: cents(r.amount) }));
    if (!out.length || out.some(r => !r.account)) { toast('Choose the account it is paid from.', 'bad'); return null; }
    if (out.some(r => !(r.amount > 0))) { toast('Every account needs a share above zero.', 'bad'); return null; }
    if (total && cents(out.reduce((a, r) => a + r.amount, 0)) !== cents(t)) { toast('The shares do not add up to the bill yet.', 'bad'); return null; }
    return out; } };
}
