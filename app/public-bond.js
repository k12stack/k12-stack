// The public bond dashboard (#/public/<district>): totals only, off unless the district turns it on. Loaded when it is opened,
// so it is not part of what every visitor downloads first.
import { zone } from './today.js';
import { $, esc, rpc, table, card, kpis, big } from './ui.js';

export async function publicDashboard() {
  document.body.className = 'public';
  let d;
  // #/public/<district>: that district's page. #/public alone: the visitor's own district, or the demo
  const of = location.hash.match(/^#\/public\/([a-z0-9-]+)/)?.[1];
  try { d = await rpc('public_bond_dashboard', of ? { p_org: of } : {}); } catch (e) { if (!['said', 'denied'].includes(e.kind)) throw e; d = { enabled: false, error: e.message }; }
  if (!d.enabled) { $('#app').innerHTML = `<div class="pubwrap"><h1>Bond program dashboard</h1><div class="notice">This district hasn’t published its bond dashboard.</div></div>`; return; }
  const sum = k => d.propositions.reduce((a, p) => a + +p[k], 0);
  const PH = ['Planning', 'Design', 'Procurement', 'Construction', 'Closeout', 'Complete'];
  $('#app').innerHTML = `<header class="pubhead"><div class="pubwrap"><div class="eyebrow">${esc(d.district || '')} · Public bond dashboard</div>
      <h1>Where the bond money is going</h1><p>Updated ${new Date(d.as_of).toLocaleString('en-US', { timeZone: zone.tz, dateStyle: 'medium', timeStyle: 'short' })} from the district’s project records. Totals only.</p></div></header>
    <div class="pubwrap">${kpis([{ label: 'Approved by voters', value: big(sum('authorized')) }, { label: 'Bonds sold', value: big(sum('sold')) }, { label: 'Budgeted to projects', value: big(sum('budgeted')) },
        { label: 'Under contract', value: big(sum('committed')) }, { label: 'Spent', value: big(sum('spent')), tone: 'ok' }, { label: 'Projects', value: d.projects.length }])}
      ${card('By proposition', table(d.propositions, [{ h: 'Proposition', html: p => `<b>${esc(p.name)}</b>` }, { h: 'Approved by voters', num: true, v: p => big(p.authorized) },
        { h: 'Sold', num: true, v: p => big(p.sold) }, { h: 'Budgeted', num: true, v: p => big(p.budgeted) }, { h: 'Spent', num: true, v: p => big(p.spent) },
        { h: 'Spent of approved', html: p => `<div class="bar"><span style="width:${Math.min(100, Math.round(p.spent / p.authorized * 100))}%"></span></div>` }]))}
      ${card('Projects', table(d.projects, [{ h: 'Project', html: p => `<b>${esc(p.name)}</b><div class="small muted">${esc(String(p.campus || '').replace(' (demo)', ''))} · ${esc(p.delivery_method)}</div>` },
        { h: 'Phase', html: p => `<div class="ministeps">${PH.map((x, i) => `<i class="${i < PH.indexOf(p.phase) ? 'done' : x === p.phase ? 'on' : ''}" title="${x}"></i>`).join('')}</div><span class="small">${esc(p.phase)}</span>` },
        { h: 'Budget', num: true, v: p => big(p.budget) }, { h: 'Change orders', num: true, v: p => big(p.change_orders) }, { h: 'Spent', num: true, v: p => big(p.spent) },
        { h: 'Spent of budget', html: p => `<div class="bar"><span style="width:${Math.min(100, Math.round((p.spent || 0) / (p.budget || 1) * 100))}%"></span></div>` },
        { h: 'Substantial completion', v: p => p.substantial_completion ? new Date(p.substantial_completion + 'T12:00').toLocaleDateString('en-US', { month: 'short', year: 'numeric' }) : '' }]))}
      <p class="muted small">Published under the district’s commitment to a transparent construction program. Detailed records are available through a public information request (Gov’t Code ch. 552).</p></div>`;
}
