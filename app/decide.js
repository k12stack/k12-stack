// The window where somebody decides: the facts, a recommendation, what it rests on, and each choice.
import { esc, pill, rec, openDialog, closeDialog, decidesWith } from './ui.js';

/** A decision with its reasons on screen: the facts, a recommendation, what it rests on, and each choice.
 *  facts [[label, html]] · rec {verdict, tone, summary, reasons} · basis [{kind, cite, text, note, verified}] ·
 *  options [{label, what, when, primary, run}]. A basis line with verified === null turns the recommendation into
 *  "Pause and confirm": nobody is asked to rely on a source that has not been checked. */
export function decide(title, { facts = [], rec: r, basis = [], options = [] }) {
  const lines = basis.filter(Boolean);
  const unchecked = lines.filter(b => b.verified === null);
  const shown = unchecked.length ? { verdict: 'Pause and confirm', tone: 'warn',
    summary: `This rests on ${unchecked.map(b => b.cite).join(' and ')}, which has not been checked against the source yet. Confirm it before deciding.`, reasons: r?.reasons } : r;
  const mark = b => b.verified === null ? pill('Not yet checked', 'warn') : b.verified === 'district' ? pill('District setting')
    : b.verified === 'built-in' ? pill('Built in') : `<span class="muted small">Checked ${esc(b.verified)}</span>`;
  openDialog(title, `<dl class="facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl>
    ${rec(shown)}
    ${lines.length ? `<h3 class="dh">What this decision rests on</h3><ul class="basis">${lines.map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)} ${mark(b)}</div>
      <div class="small">${esc(b.text)}${b.note ? ` <span class="muted">${esc(b.note)}</span>` : ''}</div></li>`).join('')}</ul>` : ''}
    <h3 class="dh">Your choices</h3><table class="choices"><tbody>${options.map((o, i) => `<tr><td><button type="button" class="${o.primary ? 'primary' : 'ghost'} sm" data-opt="${i}">${esc(o.label)}</button></td>
      <td><div>${esc(o.what)}</div>${o.when ? `<div class="small muted">Choose it when: ${esc(o.when)}</div>` : ''}</td></tr>`).join('')}
      <tr><td><button type="button" class="ghost sm" id="dlgcancel">Decide later</button></td><td><div>Nothing changes. It stays in the list.</div></td></tr></tbody></table>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelectorAll('[data-opt]').forEach(b => b.addEventListener('click', () => options[+b.dataset.opt].run()));
  });
}
decidesWith(decide);
