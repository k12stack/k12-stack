// "How this was calculated" (UX-06): the window behind the small (i) beside a number. Loaded the first time one is pressed.
import { esc, day, money, rpc, rec, table, openDialog, closeDialog } from './ui.js';
import { part, partLine } from './parts.js';

export async function explain(b) {
  const got = await part(rpc('explain_number', { p_kind: b.dataset.explain, p_key: b.dataset.key || null })), x = got.v;
  if (got.e) return openDialog('How this was calculated', partLine(got.e), d => d.querySelector('[data-redo]').addEventListener('click', () => { closeDialog(); b.click(); }));
  if (!x) return openDialog('How this was calculated', '<p class="pad">There is nothing to explain for this number yet.</p>');
  const sum = (x.inputs || []).reduce((a, i) => a + +i.amount, 0);
  openDialog(x.label, rec({ verdict: money(x.value, true), tone: 'ok', summary: x.formula,
      reasons: (x.inputs || []).map(i => ({ ok: null, text: `${i.label}: ${money(i.amount, true)}` })) }, 'How this was calculated') +
    `<table class="tbl"><tbody>${(x.inputs || []).slice(0, 12).map(i => `<tr><td>${esc(i.label)}</td><td class="num">${money(i.amount, true)}</td></tr>`).join('')}
      ${(x.inputs || []).length > 12 ? `<tr><td class="muted">and ${(x.inputs.length - 12)} more</td><td></td></tr>` : ''}
      <tr><td><b>Total</b></td><td class="num"><b>${money(sum, true)}</b></td></tr></tbody></table>` +
    (x.records?.length ? `<h3 class="pad">The records behind it</h3>` + table(x.records, [
      { h: 'Record', html: r => `<a href="#/business_office/${esc(r.link)}">${esc(r.id)}</a>` }, { h: 'What', k: 'label' },
      { h: 'Date', v: r => day(r.date) }, { h: 'Amount', num: true, v: r => money(r.amount, true) }], { search: false, limit: 50 }) : ''));
}
