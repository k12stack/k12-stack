// The budget as a book (0841): one page to print or save as a PDF, a spreadsheet with a sheet for each part, the district's public
// page, and the monthly page of pictures for the Board. Every figure comes from the server's answer; nothing is worked out twice.
import { esc, day, money, num, pct } from './ui.js';

const change = (n, l) => +l === 0 ? (+n === 0 ? 'No change' : 'New') : +n === +l ? 'No change' : `${n > l ? 'Up' : 'Down'} ${Math.abs(100 * (n - l) / Math.abs(l)).toFixed(1).replace(/\.0$/, '')}%`;
const usd = n => money(n);
const slug = s => String(s || 'budget').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60);
const CSS = `body{font:14px/1.55 system-ui,sans-serif;margin:2rem auto;max-width:56rem;color:black;padding:0 1rem}h1{font-size:30px;margin:0 0 4px;line-height:1.2}h2{font-size:20px;margin:28px 0 6px;border-bottom:1px solid gray;padding-bottom:3px;break-after:avoid}h3{font-size:15px;margin:16px 0 4px;break-after:avoid}
p{margin:6px 0;max-width:46rem}.m{color:dimgray;font-size:13px}table{border-collapse:collapse;width:100%;font-size:13px}th,td{text-align:left;padding:5px 8px;border-bottom:1px solid lightgray;vertical-align:top}th{border-bottom:1px solid black}.n{text-align:right;font-variant-numeric:tabular-nums;white-space:nowrap}tr{break-inside:avoid}tfoot td{font-weight:700;border-top:1px solid black}
.big{display:flex;flex-wrap:wrap;gap:24px;margin:16px 0}.big div{min-width:9rem}.big b{display:block;font-size:24px}.big span{color:dimgray;font-size:13px}.draft{border:2px solid black;padding:6px 10px;font-weight:700}.bars{display:grid;grid-template-columns:minmax(9rem,16rem) 1fr auto;gap:5px 10px;align-items:center;font-size:13px;margin:10px 0}.bars i{display:block;height:13px;background:steelblue;print-color-adjust:exact;-webkit-print-color-adjust:exact}.bars i.over{background:firebrick}.bars i.was{background:lightsteelblue;height:6px;margin-top:2px}
.cols{display:grid;grid-template-columns:repeat(12,1fr);gap:6px;align-items:end;height:130px;margin:10px 0 0}.cols div{display:flex;flex-direction:column;justify-content:flex-end;height:100%;text-align:center;font-size:11px}.cols i{display:block;background:steelblue;print-color-adjust:exact;-webkit-print-color-adjust:exact}nav li{margin:2px 0}`;
export const page = (title, body, one = false) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${esc(title)}</title><style>${CSS}${one ? '@page{margin:12mm}body{font-size:12px;margin:0 auto}h1{font-size:22px}h2{font-size:15px;margin:12px 0 4px}.big{margin:8px 0;gap:18px}.big b{font-size:19px}td,th{padding:3px 6px}' : ''}</style></head><body>${body}</body></html>`;

/** One bar for next year, with a thin one under it for this year. */
const bars = (rows, name = r => r.name) => { const most = Math.max(1, ...rows.flatMap(r => [+r.next, +r.last])); const w = n => (100 * Math.max(0, n) / most).toFixed(1);
  return `<div class="bars">${rows.map(r => `<span>${esc(name(r))}</span><span aria-hidden="true"><i style="width:${w(r.next)}%"></i><i class="was" style="width:${w(r.last)}%"></i></span><span class="n">${usd(r.next)}</span>`).join('')}</div>`; };
const compare = (head, rows, b, past = false) => { const sum = k => rows.reduce((t, r) => t + +(r[k] || 0), 0);
  return `<table><thead><tr><th scope="col">${esc(head)}</th>${past ? `<th scope="col" class="n">Spent, FY ${esc(b.past_year)}</th>` : ''}<th scope="col" class="n">Budget, FY ${b.fiscal_year - 1}</th><th scope="col" class="n">Budget, FY ${esc(b.fiscal_year)}</th><th scope="col" class="n">Change</th></tr></thead><tbody>${
    rows.map(r => `<tr><td>${r.code ? `<span class="m">${esc(r.code)}</span> ` : ''}${esc(r.name)}</td>${past ? `<td class="n">${r.past == null ? '' : usd(r.past)}</td>` : ''}<td class="n">${usd(r.last)}</td><td class="n">${usd(r.next)}</td><td class="n">${change(r.next, r.last)}</td></tr>`).join('')}</tbody><tfoot><tr><td>In all</td>${past ? `<td class="n">${usd(sum('past'))}</td>` : ''}<td class="n">${usd(sum('last'))}</td><td class="n">${usd(sum('next'))}</td><td class="n">${change(sum('next'), sum('last'))}</td></tr></tfoot></table>`; };
const paras = t => String(t).split(/\n{2,}|\n/).filter(x => x.trim()).map(x => `<p>${esc(x)}</p>`).join('');
export const standing = b => b.kind === 'Adopted' ? `The Board adopted this budget on ${day(b.adopted_on)}${b.board_action ? ` (${b.board_action})` : ''}.` : b.kind === 'Proposed' ? 'This is the proposed budget. The Board has not adopted it.' : 'This is a working budget. It decides nothing, and its figures will change.';

/** The parts of the book that have something in them, each with its own heading. */
export function parts(b) {
  const inn = +b.money_in, out = +b.money_out, staff = b.staff || [], S = k => staff.reduce((t, s) => t + +s[k], 0);
  return [
    (b.opening || b.changes) && ['opening', 'From the district', `${b.opening ? paras(b.opening) : ''}${b.changes ? `<h3>What changed and why</h3>${paras(b.changes)}` : ''}`],
    ['glance', 'The budget at a glance', `<div class="big">${inn ? `<div><b>${usd(inn)}</b><span>coming in</span></div>` : ''}<div><b>${usd(out)}</b><span>going out</span></div>${inn ? `<div><b>${usd(Math.abs(inn - out))}</b><span>${inn >= out ? 'left over' : 'more going out than coming in'}</span></div>` : ''}${staff.length ? `<div><b>${num(S('filled') + S('vacant') + S('new'))}</b><span>positions</span></div>` : ''}</div>
      <p>Spending is ${change(out, b.last_out).toLowerCase() === 'no change' ? 'the same as' : `${change(out, b.last_out).toLowerCase()} from`} the budget for the year before, ${usd(b.last_out)}.${inn ? '' : ' Revenue has not been entered in this version, so only spending is shown.'}</p>`],
    b.revenue.length && ['revenue', 'Where the money comes from', bars(b.revenue) + compare('Source', b.revenue, b)],
    b.functions.length && ['functions', 'What the money does', `<p class="m">By function, the way the State's accounting guide groups what schools do.</p>${bars(b.functions)}${compare('Function', b.functions, b, !!b.past_year)}`],
    b.objects.length && ['objects', 'What the money buys', bars(b.objects) + compare('Kind of cost', b.objects, b)],
    b.places.length && ['places', 'Campuses and departments', compare('Campus or department', b.places, b)],
    b.funds.length && ['funds', 'Funds', `<p class="m">Some money can only be used for one thing, so it is kept in a fund of its own.</p><table><thead><tr><th scope="col">Fund</th><th scope="col" class="n">Coming in</th><th scope="col" class="n">Going out</th><th scope="col" class="n">Going out, FY ${b.fiscal_year - 1}</th></tr></thead><tbody>${b.funds.map(f => `<tr><td><span class="m">${esc(f.code)}</span> ${esc(f.name)}</td><td class="n">${usd(f.in)}</td><td class="n">${usd(f.out)}</td><td class="n">${usd(f.last_out)}</td></tr>`).join('')}</tbody></table>`],
    staff.length && ['staff', 'Positions', `<table><thead><tr><th scope="col">What they do</th><th scope="col" class="n">Filled</th><th scope="col" class="n">Vacant</th><th scope="col" class="n">New</th><th scope="col" class="n">Full-time equal</th></tr></thead><tbody>${staff.map(s => `<tr><td><span class="m">${esc(s.code)}</span> ${esc(s.name)}</td><td class="n">${num(s.filled)}</td><td class="n">${num(s.vacant)}</td><td class="n">${num(s.new)}</td><td class="n">${(+s.fte).toFixed(2)}</td></tr>`).join('')}</tbody><tfoot><tr><td>In all</td><td class="n">${num(S('filled'))}</td><td class="n">${num(S('vacant'))}</td><td class="n">${num(S('new'))}</td><td class="n">${S('fte').toFixed(2)}</td></tr></tfoot></table>`],
  ].filter(Boolean);
}
export const bookBody = b => { const ps = parts(b); return `<h1>${esc(b.district)}<br>Budget for fiscal year ${b.fiscal_year - 1} to ${String(b.fiscal_year).slice(2)}</h1><p class="m">${esc(day(b.starts))} to ${esc(day(b.ends))}</p><p class="${b.kind === 'Adopted' ? 'm' : 'draft'}">${esc(standing(b))}</p>
  <nav aria-label="Contents"><h3>In this book</h3><ol>${ps.map(([id, t]) => `<li><a href="#${id}">${esc(t)}</a></li>`).join('')}</ol></nav>${ps.map(([id, t, h]) => `<section id="${id}"><h2>${esc(t)}</h2>${h}</section>`).join('')}
  <p class="m">Dark bars are fiscal year ${esc(b.fiscal_year)}. The thin bar under each is the year before.</p>`; };
export const bookPage = b => page(`${b.district} budget ${b.fiscal_year}`, bookBody(b));

/** The Board's one page: where the money stands at the end of a month. */
export function picturePage(p) {
  const top = p.functions.slice(0, 12), most = Math.max(1, ...p.months.map(m => +m.spent)), mon = d => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short' }), title = new Date(p.month + 'T12:00:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
  return page(`${p.district} money, ${title}`, `<h1>${esc(p.district)}: where the money stands, ${esc(title)}</h1><p class="m">Fiscal year ${esc(p.fiscal_year)}, through ${esc(day(p.through))}. ${esc(p.year_share)} percent of the year is over.</p>
    <div class="big"><div><b>${usd(p.spent)}</b><span>spent, ${pct(p.spent, p.budget)}% of the budget</span></div><div><b>${usd(p.held)}</b><span>on order</span></div><div><b>${usd(p.left)}</b><span>left of ${usd(p.budget)}</span></div><div><b>${usd(p.came_in || 0)}</b><span>came in this year</span></div>${p.spent_last_year == null ? '' : `<div><b>${usd(p.spent_last_year)}</b><span>spent by this time last year</span></div>`}</div>
    <h2>Spent each month</h2><div class="cols">${p.months.map(m => `<div><span>${esc(+m.spent ? compact(m.spent) : '0')}</span><i style="height:${(80 * Math.max(0, m.spent) / most).toFixed(1)}px"></i>${esc(mon(m.month))}</div>`).join('')}</div>
    <h2>How much of each budget is used</h2><div class="bars">${top.map(f => `<span>${esc(f.name)}</span><span aria-hidden="true"><i class="${f.used == null || +f.used > 100 ? 'over' : ''}" style="width:${Math.min(100, f.used ?? 100)}%"></i></span><span class="n">${f.used == null ? 'No budget' : `${esc(f.used)}%${+f.used > 100 ? ', over' : ''}`} of ${usd(f.budget)}</span>`).join('')}</div>
    <h2>Cash in the bank</h2><table><tbody>${p.cash.map(c => `<tr><td>${esc(c.name)}</td><td class="n">${usd(c.balance)}</td></tr>`).join('') || '<tr><td>No bank account yet.</td></tr>'}</tbody></table>
    <p class="m">From posted entries. Used counts what is spent and what is on order.</p>`, true);
}
const compact = n => (+n).toLocaleString('en-US', { style: 'currency', currency: 'USD', notation: 'compact', maximumFractionDigits: 1 });

export function printPage(html) {
  const w = window.open('', '_blank'); if (!w) return false;
  w.document.write(html); w.document.close(); w.focus(); setTimeout(() => w.print(), 300); return true;
}

/** The workbook's sheets: a title, a line of headings, then rows of real numbers a person can add up. */
export function sheets(b, lines = []) {
  const two = [`FY ${b.fiscal_year} budget`, `FY ${b.fiscal_year - 1} budget`, 'Change'], n = v => v == null || v === '' ? null : +v, cmp = r => [n(r.next), n(r.last), +(r.next - r.last).toFixed(2)];
  return [
    { name: 'Summary', rows: [[`${b.district}, budget for fiscal year ${b.fiscal_year}`], [standing(b)], [], ['', ...two], ['Money in', n(b.money_in), n(b.last_in), +(b.money_in - b.last_in).toFixed(2)], ['Money out', n(b.money_out), n(b.last_out), +(b.money_out - b.last_out).toFixed(2)]] },
    { name: 'Where it comes from', rows: [['Source', ...two], ...b.revenue.map(r => [r.name, ...cmp(r)])] },
    { name: 'By function', rows: [['Function', 'Name', ...two], ...b.functions.map(r => [r.code, r.name, ...cmp(r)])] },
    { name: 'By kind of cost', rows: [['Kind of cost', ...two], ...b.objects.map(r => [r.name, ...cmp(r)])] },
    { name: 'Campuses and departments', rows: [['Organization', 'Name', ...two], ...b.places.map(r => [r.code, r.name, ...cmp(r)])] },
    { name: 'Funds', rows: [['Fund', 'Name', 'Coming in', 'Going out', `Going out, FY ${b.fiscal_year - 1}`], ...b.funds.map(r => [r.code, r.name, n(r.in), n(r.out), n(r.last_out)])] },
    { name: 'Positions', rows: [['Function', 'Name', 'Filled', 'Vacant', 'New', 'Full-time equal'], ...b.staff.map(r => [r.code, r.name, n(r.filled), n(r.vacant), n(r.new), n(r.fte)])] },
    ...(lines.length ? [{ name: 'Every line', rows: [['Account', 'Name', 'Fund', 'Function', 'Object', 'Organization', `FY ${b.fiscal_year - 1} budget`, 'Started at', 'Asked for', 'Recommended', 'Decided', 'In the budget'], ...lines.map(l => [...l.slice(0, 6).map(x => x ?? ''), ...l.slice(6).map(n)])] }] : []),
  ];
}
export const fileName = b => `${slug(b.district)}-budget-${b.fiscal_year}-${b.kind.toLowerCase()}.xlsx`;

/** The public page (#/d/<district>/budget): the copy the finance chief published, and nothing else. */
export async function budgetPortal(d, shell) {
  const { rpc } = await import('./ui.js'), year = +(location.hash.match(/[?&]y=(\d{4})/)?.[1] || 0) || null;
  let r; try { r = await rpc('public_budget', { p_district: d.slug, p_year: year }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; r = null; }
  if (!r?.open) return shell(d, `<section class="hero"><h1>This page isn't open</h1><p>${esc(d.district)} hasn't published its budget here. <a href="#/d/${esc(d.slug)}">See every portal</a>.</p></section>`);
  const b = r.book, others = r.years.filter(y => y !== b.fiscal_year);
  if (!document.querySelector('link[data-budget]')) await new Promise(done => { const l = Object.assign(document.createElement('link'), { rel: 'stylesheet', href: '/app/budget-book.css' }); l.dataset.budget = '1'; l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
  shell(d, `<section class="hero"><p>Published ${esc(day(r.published_on))}.${others.length ? ` Other years: ${others.map(y => `<a href="#/d/${esc(d.slug)}/budget?y=${esc(y)}">${esc(y)}</a>`).join(', ')}.` : ''}</p><p><button class="primary" id="bprint">Print or save as a PDF</button> <button class="ghost" id="bsheet">Download the spreadsheet</button></p></section>
    <section class="card budgetbook">${bookBody(b).replace(/<a href="#([a-z]+)">/g, '<a href="#" data-to="$1">')}</section>`);
  document.querySelectorAll('.budgetbook [data-to]').forEach(a => a.addEventListener('click', e => { e.preventDefault(); const t = document.getElementById(a.dataset.to); t?.scrollIntoView({ block: 'start' }); t?.querySelector('h2')?.setAttribute('tabindex', '-1'); t?.querySelector('h2')?.focus(); }));
  document.querySelector('#bprint').addEventListener('click', () => printPage(bookPage(b)));
  document.querySelector('#bsheet').addEventListener('click', async () => (await import('./sheet.js')).saveBook(fileName(b), sheets(b)));
}
