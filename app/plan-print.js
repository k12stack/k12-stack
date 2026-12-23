// An improvement plan on paper, and as a sheet (0523). It loads when someone presses Print or Download on a plan, and it uses
// only what the plan screen already read, so it shows nothing the person could not see. A plan that is not approved says so on
// every copy, because a draft decides nothing.
import { esc, day, money, num } from './ui.js';
import { saveSheet } from './sheet.js';

const val = (v, unit) => v == null ? '' : num(v) + (unit === '%' ? '%' : unit ? ' ' + unit : '');
const slug = s => String(s || 'plan').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60);
export const unitOf = p => p.kind === 'District' ? 'District' : p.unit_name;
export const standingLine = p => p.status === 'Approved' ? `Approved on ${day(p.approved_at)}. Version ${p.version}.`
  : p.status === 'Superseded' ? `Version ${p.version}, approved on ${day(p.approved_at)} and since replaced by a newer version.` : `${p.status}. This plan is not approved.`;

export function planPage(p) {   // the whole page as text, so a test can read it
  const line = (k, v) => v ? `<span><b>${esc(k)}</b> ${esc(v)}</span>` : '';
  const strategy = s => `<li><p>${esc(s.description)}</p><p class="m">${[line('Responsible:', s.owner_name), line('When:', s.starts_on || s.ends_on ? `${day(s.starts_on)} to ${day(s.ends_on)}` : ''), line('Watched by:', s.monitoring),
    line('Resources:', (s.funding || []).map(f => `${f.source}, ${money(f.planned)} planned for ${f.fiscal_year}`).join('; '))].filter(Boolean).join(' ')}</p></li>`;
  const objective = o => `<h4>${esc(o.statement)}</h4><p class="m">${[line('Start:', val(o.baseline, o.unit)), line('Target:', val(o.target, o.unit)), line('By:', day(o.due_on)), line('Measured by:', o.measure), line('For:', o.population)].filter(Boolean).join(' ')}</p>
    ${(o.strategies || []).length ? `<ol>${o.strategies.map(strategy).join('')}</ol>` : '<p class="m">No strategy yet.</p>'}`;
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${esc(p.title)}</title><style>
    body{font:14px/1.5 system-ui,sans-serif;margin:2rem auto;max-width:52rem;color:black;padding:0 1rem}h1{font-size:24px;margin:0 0 4px}h2{font-size:18px;margin:24px 0 6px;border-bottom:1px solid gray;padding-bottom:3px}
    h3{font-size:16px;margin:18px 0 4px}h4{font-size:14px;margin:12px 0 2px}p{margin:4px 0}.m{color:dimgray;font-size:13px}.m span{margin-right:14px}li{margin:6px 0;break-inside:avoid}h3,h4{break-after:avoid}.draft{border:2px solid black;padding:6px 10px;font-weight:700}</style></head><body>
    <h1>${esc(p.title)}</h1><p>${esc(p.kind === 'District' ? 'District plan' : `${p.kind} plan for ${p.unit_name}`)}, ${esc(p.school_year)}</p>
    <p class="${p.status === 'Approved' || p.status === 'Superseded' ? 'm' : 'draft'}">${esc(standingLine(p))}</p>${p.board_action ? `<p class="m">Board action: ${esc(p.board_action)}, ${esc(day(p.board_action_on))}.</p>` : ''}${p.sample ? '<p class="draft">Sample data for the demo.</p>' : ''}
    ${(p.needs || []).length ? `<h2>What the data shows</h2><ul>${p.needs.map(n => `<li><b>${esc(n.category)}${n.kind === 'Strength' ? ' (a strength)' : ''}.</b> ${esc(n.statement)} <span class="m">Source: ${esc(n.data_source)}</span></li>`).join('')}</ul>` : ''}
    <h2>Goals</h2>${(p.goals || []).map((g, i) => `<h3>Goal ${i + 1}. ${esc(g.title)}</h3>${g.description ? `<p>${esc(g.description)}</p>` : ''}${(g.objectives || []).map(objective).join('') || '<p class="m">No objective yet.</p>'}`).join('') || '<p>No goals yet.</p>'}
    ${p.sha256 ? `<p class="m">Fingerprint of the approved plan: ${esc(p.sha256)}</p>` : ''}</body></html>`;
}
export function printPlan(p) {
  const w = window.open('', '_blank'); if (!w) return false;
  w.document.write(planPage(p)); w.document.close(); w.focus(); setTimeout(() => w.print(), 300);
  return true;
}
// One row for each strategy, in the Improvement plan sheet's own words, with the money planned behind it
export const planRows = p => [['school_year', 'plan_for', 'goal', 'objective', 'measure', 'population', 'unit', 'baseline', 'target', 'due_on', 'strategy', 'responsible', 'starts_on', 'ends_on', 'monitoring', 'planned', 'sources', 'plan_status'],
  ...(p.goals || []).flatMap(g => (g.objectives?.length ? g.objectives : [{}]).flatMap(o => (o.strategies?.length ? o.strategies : [{}]).map(s =>
    [p.school_year, unitOf(p), g.title, o.statement, o.measure, o.population, o.unit, o.baseline, o.target, o.due_on, s.description, s.owner_name, s.starts_on, s.ends_on, s.monitoring, s.planned || '', (s.funding || []).map(f => f.source).join('; '), p.status])))];
export const downloadPlan = p => saveSheet(`${slug(p.title)}.csv`, planRows(p));

export const moneyRows = lines => [['plan', 'strategy', 'source', 'fiscal_year', 'planned', 'account_key', 'grant_ref', 'note'], ...lines.map(l => [l.plan_title, l.strategy, l.source, l.fiscal_year, l.planned, l.account_key, l.grant_ref, l.note])];
// The Results for the plan sheet, with everything but the date and the value filled in
export const resultRows = rows => [['school_year', 'plan_for', 'objective', 'measured_on', 'value', 'note'], ...rows.map(r => [r.school_year, r.unit_name, r.statement, '', '', ''])];
