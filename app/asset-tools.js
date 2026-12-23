// Capital assets: the depreciation schedule (0369) and one list over Finance's tags, Technology's devices and Maintenance's
// equipment. Loaded from Capital assets, and the list also from Technology's Equipment and Maintenance's Assets.
import { $, main, esc, money, num, day, rpc, sel, act, bind, pill, table, kpis, head, card, formDialog, openDialog, toast, toRows } from './ui.js';

export const VIEWS = ['Register', 'Depreciation', 'Every list'];
export const viewLinks = on => `<div class="tabs" role="group" aria-label="Capital assets">${VIEWS.map((v, i) =>
  `<a class="btn ${v === on ? 'primary' : 'ghost'}" ${v === on ? 'aria-current="page"' : ''} href="#/business_office/capital-assets${i ? `?view=${v.toLowerCase().replace(' ', '-')}` : ''}">${v}</a>`).join(' ')}</div>`;

// ------------------------------------------------------------------ depreciation
export async function depreciation(fy) {
  const s = await rpc('depreciation_schedule', { p_fiscal_year: fy || null });
  const sum = (k, rows = s.rows) => rows.reduce((t, r) => t + +r[k], 0), run = s.run;
  main().innerHTML = head('Capital assets', `Depreciation for fiscal year ${s.fiscal_year}, ${day(s.starts)} to ${day(s.ends)}. Straight line: cost less salvage value, spread over the useful life the district set for the class.`,
      `<label>Fiscal year <input type="number" id="fy" value="${s.fiscal_year}" min="1950" max="2150"></label> ${s.can_propose && !run && s.finished && s.rows.length ? '<button class="primary" id="prop">Propose the entry</button>' : ''}`) + viewLinks('Depreciation') +
    `<p class="pad small muted">${pill('UNVERIFIED — LEGAL REVIEW REQUIRED', 'bad')} ${esc(s.note.replace('UNVERIFIED — LEGAL REVIEW REQUIRED: ', ''))} First year: ${esc(s.first_year.toLowerCase())}.</p>` +
    kpis([{ label: 'This year', value: toRows(money(sum('this_year'), true)) }, { label: 'So far, all years', value: toRows(money(sum('after'), true)) }, { label: 'Left to depreciate or keep', value: toRows(money(sum('book'), true)) },
      { label: 'Journal entry', value: run ? `<a href="#/business_office/journal">${esc(run.entry)}</a>` : 'None yet', sub: run ? `${run.status === 'Draft' ? 'waiting for someone else to post it' : 'posted'}, ${money(run.total, true)}` : s.finished ? '' : 'the year is not over' }]) +
    (s.no_class.length ? card(`No class yet (${s.no_class.length})`, table(s.no_class, [{ h: 'Tag', k: 'tag' }, { h: 'Asset', k: 'name' }, { h: 'Cost', num: true, v: r => money(r.cost, true) }, { h: 'Acquired', v: r => day(r.acquired_on) },
      { h: '', html: r => s.can_manage ? `<button class="ghost sm" data-class="${r.asset}" aria-label="Give ${esc(r.tag)} a class">Give it a class</button>` : '' }])) : '') +
    card('Schedule', table(s.rows, [{ h: 'Tag', k: 'tag' }, { h: 'Asset', html: r => `${esc(r.name)}<div class="small muted">In service ${esc(day(r.in_service_on))}</div>` }, { h: 'Class', v: r => s.classes.find(c => c.code === r.class)?.name || r.class },
      { h: 'Years', num: true, v: r => +r.life_years }, { h: 'Cost', num: true, v: r => money(r.cost, true) }, { h: 'Salvage', num: true, v: r => money(r.salvage, true) }, { h: 'Before', num: true, v: r => money(r.before, true) },
      { h: 'This year', num: true, v: r => money(r.this_year, true) }, { h: 'After', num: true, v: r => money(r.after, true) }, { h: 'Book value', num: true, v: r => money(r.book, true) },
      { h: '', html: r => s.can_manage && !run ? `<button class="ghost sm" data-class="${r.asset}" aria-label="Change the class of ${esc(r.tag)}">Change</button>` : '' }], { empty: 'Nothing on the register depreciates this year. Set the classes, then give each asset one.' }) +
      (s.rows.some(r => +r.before > +r.posted_before) ? `<p class="pad small">${pill('Not in the books', 'warn')} ${money(sum('before') - sum('posted_before'), true)} of earlier years is on this schedule and in no entry here. The accountant brings it in as an opening balance.</p>` : '')) +
    card('Asset classes', `<p class="pad small muted">The district's own. K12 Stack supplies none.</p>` + table(s.classes, [{ h: 'Class', html: c => `<b>${esc(c.name)}</b><div class="small muted">${esc(c.code)}${c.basis ? ` · ${esc(c.basis)}` : ''}</div>` },
      { h: 'Useful life', v: c => c.life_years ? `${+c.life_years} years` : 'Not depreciated' }, { h: 'Salvage', v: c => `${+c.salvage_percent}%` }, { h: 'Charged to', v: c => c.expense || '' }, { h: 'Builds up in', v: c => c.accumulated || '' },
      { h: 'Assets', num: true, v: c => num(c.assets) }, { h: '', html: c => s.can_classes ? `<button class="ghost sm" data-edit="${esc(c.code)}" aria-label="Change ${esc(c.name)}">Change</button>` : '' }], { empty: 'No classes yet. The finance chief adds them from the district\'s capitalization policy.' }) +
      (s.can_classes ? '<p class="formactions"><button class="ghost" id="newc">Add a class</button></p>' : ''));
  bind('#fy', 'change', (e, el) => { location.hash = `#/business_office/capital-assets?view=depreciation&fy=${+el.value}`; });
  bind('#prop', 'click', async () => {
    const go = async leave => { try { const r = await rpc('propose_depreciation', { p_fiscal_year: s.fiscal_year, p_leave_out: leave }); toast(`${r.entry} is a draft for ${money(r.total, true)}. Someone else posts it on the Journal.`, 'ok'); depreciation(s.fiscal_year); } catch (e) { toast(e.message, 'bad'); } };
    if (!s.no_class.length) return confirm(`Propose ${money(sum('this_year'), true)} of depreciation for fiscal year ${s.fiscal_year}? Someone else posts it.`) && go(false);
    if (confirm(`${s.no_class.length} on the register ${s.no_class.length === 1 ? 'has' : 'have'} no class. Leave ${s.no_class.length === 1 ? 'it' : 'them'} out and propose ${money(sum('this_year'), true)}?`)) go(true);
  });
  bind('[data-class]', 'click', (e, b) => { const r = s.rows.find(x => x.asset === b.dataset.class) || s.no_class.find(x => x.asset === b.dataset.class);
    formDialog(`${r.tag}: class`, [{ name: 'c', label: 'Class', type: 'select', value: r.class, options: s.classes.map(c => ({ value: c.code, label: `${c.name}${c.life_years ? `, ${+c.life_years} years` : ''}` })) },
      { name: 'd', label: 'In service', type: 'date', value: r.in_service_on || r.acquired_on }, { name: 'v', label: 'Salvage value, in dollars', type: 'number', step: '0.01', help: 'Leave it blank to use the class\'s percent.' }], 'Save',
    f => act('set_asset_depreciation', { p_asset: r.asset, p_class: f.c, p_in_service_on: f.d || null, p_salvage_value: f.v ? +f.v : null }, 'Saved')); });
  const classForm = async c => { const acc = (await sel('records', 'key,name', q => q.eq('kind', 'account_code').order('key'))).map(a => ({ value: a.key, label: `${a.key} ${a.name}` }));
    formDialog(c ? `Change ${c.name}` : 'Add an asset class', [{ name: 'k', label: 'Code', value: c?.code, required: true }, { name: 'n', label: 'Name', value: c?.name, required: true },
      { name: 'y', label: 'Useful life, in years', type: 'number', step: '0.01', value: c?.life_years, help: 'Blank means it is not depreciated, such as land.' }, { name: 's', label: 'Salvage value, percent of cost', type: 'number', step: '0.01', value: c?.salvage_percent ?? 0 },
      { name: 'e', label: 'Charged to', type: 'select', blank: 'None', options: acc, value: c?.expense }, { name: 'a', label: 'Builds up in', type: 'select', blank: 'None', options: acc, value: c?.accumulated },
      { name: 'b', label: 'Where the life comes from', value: c?.basis, full: true, placeholder: 'The district\'s capitalization policy' }], 'Save',
    f => act('save_asset_class', { p_code: f.k, p_name: f.n, p_life_years: f.y ? +f.y : null, p_salvage_percent: +f.s || 0, p_expense_key: f.e || null, p_accumulated_key: f.a || null, p_basis: f.b || null }, 'Class saved'),
    'The district\'s accountant confirms the life and both accounts.'); };
  bind('#newc', 'click', () => classForm(null));
  bind('[data-edit]', 'click', (e, b) => classForm(s.classes.find(c => c.code === b.dataset.edit)));
}

// ------------------------------------------------------------------ one list
const where = l => `<div>${pill(l.list)} <b>${esc(l.tag || 'No tag')}</b> ${esc(l.name)} <span class="small muted">${[l.place, l.serial && `serial ${l.serial}`, l.cost != null && money(l.cost), l.status].filter(Boolean).map(esc).join(' · ')}</span></div>`;
/** The search itself, drawn into el: on its own page, and in a dialog from the other two stacks. */
export async function assetSearch(el, q = '', page = 0) {
  const SIZE = 50, r = await rpc('asset_find', { p_q: q || null, p_limit: SIZE, p_offset: page * SIZE });
  if (!el.isConnected) return;
  el.innerHTML = `<form class="filterbar" id="afq"><label class="grow">Tag, name, serial number or place<input type="search" name="q" value="${esc(q)}"></label><button class="primary">Find</button></form>` +
    table(r.rows, [{ h: 'What it is', html: x => `<b>${esc(x.lists[0].name)}</b>` }, { h: 'On whose list', html: x => x.lists.map(where).join('') }], { search: false, empty: 'Nothing matches on any of the three lists.' }) +
    `<div class="pager"><span class="small muted">${num(r.total)} found · Finance ${num(r.in_finance)}, Technology ${num(r.in_technology)}, Maintenance ${num(r.in_maintenance)}</span>
      <button type="button" class="ghost sm" id="afp" ${page ? '' : 'disabled'}>Previous</button><button type="button" class="ghost sm" id="afn" ${(page + 1) * SIZE < r.total ? '' : 'disabled'}>Next</button></div>`;
  const go = (a, b) => assetSearch(el, a, b).catch(e => toast(e.message, 'bad'));
  el.querySelector('#afq').addEventListener('submit', e => { e.preventDefault(); go(e.target.elements.q.value.trim(), 0); });
  el.querySelector('#afp').addEventListener('click', () => go(q, page - 1));
  el.querySelector('#afn').addEventListener('click', () => go(q, page + 1));
}
export const findDialog = () => openDialog('Find it on every list', '<div id="afind"><p class="muted">Loading…</p></div>', d => assetSearch(d.querySelector('#afind')).catch(e => { d.querySelector('#afind').innerHTML = `<div class="notice">${esc(e.message)}</div>`; }));

export async function everyList() {
  const m = await rpc('asset_mismatches');
  main().innerHTML = head('Capital assets', 'One search over Finance\'s register, Technology\'s devices and network gear, and Maintenance\'s equipment, and what the three don\'t agree on. Nothing here changes another office\'s record.') + viewLinks('Every list') +
    card(`To settle (${m.open.length})`, table(m.open, [{ h: 'What', html: x => pill(x.kind, 'warn') }, { h: 'Details', k: 'says' },
      { h: '', html: x => m.can_settle ? `${x.kind === 'Maybe the same thing' ? `<button class="primary sm" data-link="${esc(x.key)}">It is the same thing</button> ` : ''}${x.kind === 'Not on the register' ? `<button class="primary sm" data-reg="${esc(x.key)}">Put it on the register</button> ` : ''}<button class="ghost sm" data-settle="${esc(x.key)}">Settle</button>` : '' }],
      { empty: 'The three lists agree.' }) + (m.threshold == null ? `<p class="pad small muted">Items missing from the register aren't listed until the district sets its capital asset threshold in Settings.</p>` : '')) +
    card('Find an asset', '<div id="afind"><p class="muted">Loading…</p></div>') +
    (m.settled.length ? card('Settled', table(m.settled, [{ h: 'What', k: 'kind' }, { h: 'Details', k: 'says' }, { h: 'What was found', k: 'note' }, { h: 'By', v: x => `${x.by || ''}, ${day(x.at)}` }])) : '');
  assetSearch($('#afind')).catch(e => toast(e.message, 'bad'));
  const of = (b, k) => m.open.find(x => x.key === b.dataset[k]);
  bind('[data-link]', 'click', (e, b) => { const x = of(b, 'link'); act('link_asset_record', { p_asset: x.asset, p_list: x.list, p_ref: x.ref }, 'Tied together. It is one thing on the list now'); });
  bind('[data-settle]', 'click', (e, b) => { const x = of(b, 'settle'); formDialog('Settle this', [{ name: 'n', label: 'What you found', type: 'textarea', required: true, full: true }], 'Save',
    f => act('settle_asset_mismatch', { p_key: x.key, p_note: f.n }, 'Settled'), esc(x.says)); });
  bind('[data-reg]', 'click', async (e, b) => { const x = of(b, 'reg'), [r] = await sel('records', 'key,name', q => q.eq('id', x.ref));
    if (!r) return toast('Network gear isn\'t a shared record yet. Add it to the register with a file on Import, then tie the two together here.', 'bad');
    formDialog(`Put ${r.key} on the register`, [{ name: 'c', label: 'Cost', type: 'number', step: '0.01', required: true }, { name: 'd', label: 'Acquired', type: 'date', required: true }, { name: 't', label: 'Tag', required: true, value: r.key }], 'Add',
      f => act('add_capital_asset', { p_asset_key: r.key, p_cost: +f.c, p_acquired_on: f.d, p_tag: f.t }, 'On the register')); });
}
