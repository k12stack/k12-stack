// A stack of like things done in one press (0605): tick them, see the total, press once. The server checks each one exactly as it
// would by itself, and says which it left and why.
import './lists-style.js';
import { esc, money, num, table, openDialog, closeDialog, toast, redraw } from './ui.js';

/** cols are table columns; amount: row => number; run: async ids => { done, left: [{ id, reason }] }; said: result => words. */
export function stack({ title, note = '', rows, cols, amount = null, button, run, said, after = redraw, empty = 'Nothing is waiting.', ready = null }) {
  if (!rows.length) return toast(empty, 'bad');
  const by = Object.fromEntries(rows.map(r => [r.id, r]));
  openDialog(title, `${note ? `<p class="muted">${note}</p>` : ''}<p class="formactions"><button type="button" class="ghost sm" data-all>Tick all ${num(rows.length)}</button> <button type="button" class="ghost sm" data-none>Clear</button></p>
    ${table(rows, [{ h: '', html: r => `<input type="checkbox" data-pick="${esc(r.id)}" aria-label="Choose ${esc(r.id)}">` }, ...cols], { limit: 500, search: false, download: false })}
    <div class="formactions"><b data-sum aria-live="polite"></b><button type="button" class="ghost" id="dlgcancel">Cancel</button><button type="button" class="primary" data-go disabled>${esc(button)}</button></div>`, d => {
    const boxes = [...d.querySelectorAll('[data-pick]')], go = d.querySelector('[data-go]'), ids = () => boxes.filter(b => b.checked).map(b => b.dataset.pick);
    const say = () => { const c = ids(); go.disabled = !c.length; d.querySelector('[data-sum]').textContent = c.length ? `${num(c.length)} chosen${amount ? `, ${money(c.reduce((t, i) => t + (+amount(by[i]) || 0), 0), true)}` : ''}` : ''; };
    boxes.forEach(b => b.addEventListener('change', say)); ready?.(d, by);
    d.querySelector('[data-all]').addEventListener('click', () => { boxes.forEach(b => { b.checked = true; }); say(); });
    d.querySelector('[data-none]').addEventListener('click', () => { boxes.forEach(b => { b.checked = false; }); say(); });
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    go.addEventListener('click', async () => { go.disabled = true; go.textContent = 'Working';
      try { const r = await run(ids()), left = r.left || [];
        toast(said(r), left.length ? 'bad' : 'ok'); closeDialog(); await after();
        if (left.length) openDialog(`${num(r.done)} done, ${num(left.length)} left`, table(left, [{ h: '', html: x => `<b>${esc(x.name || x.id)}</b>` }, { h: 'Why', k: 'reason' }], { search: false, download: false }));
      } catch (e) { toast(e.message, 'bad'); go.disabled = false; go.textContent = button; } });
  });
}
