// Business and Finance › Bank and tax files (0607, 0608, 0615): deposits, W-2s, TRS, 941 and the state's wage report, made from released pay. Each file goes to the
// person who asked for it. Nothing is sent from here.
import { todayIso } from '../today.js';
import { main, esc, rpc, sel, bind, table, head, card, kpis, pill, day, when, toast, tabs, money, num, formDialog, openDialog, problem, noAccess, belongsTo } from '../ui.js';
import { paged } from '../paged.js';
import { makeFile, makeAgain, bankButtons, numbersDialog, filingDialog, filingFacts, step } from '../numbers.js';

const TABS = ['Direct deposit', 'TRS', 'W-2', '941', 'State wages', '1095-C', 'Numbers', 'District details'];
let tab = TABS[0], month = null, quarter = null, wages = null, year = null, hyear = null, kind = 'bank';
const $ = n => money(n, true), soft = async (p, d) => { try { return await p ?? d; } catch { return d; } };
const pad = n => String(n).padStart(2, '0'), box = () => document.querySelector('#files');
const again = () => pages['Bank and tax files']();
const FILES = [{ h: 'File', html: f => `<b>${esc(f.name)}</b><div class="small muted">${esc(f.id)}${f.again ? `. Made again: ${esc(f.again)}` : ''}</div>` }, { h: 'Records', num: true, v: f => num(f.lines) }, { h: 'Total', num: true, v: f => f.total == null ? '' : $(f.total) },
  { h: 'Left out', num: true, v: f => +f.left_out || '' }, { h: 'Made', v: f => `${f.by || ''}, ${when(f.at)}` }];
const made = (list, empty) => card('Files made', table(list, FILES, { search: false, download: false, empty }));

const draw = {
  'Direct deposit'(o) {
    box().innerHTML = card('Released pay runs', table(o.runs, [{ h: 'Run', html: r => `<b>${esc(r.id)}</b> <span class="muted small">${esc(r.group || '')}</span>` }, { h: 'Pay date', v: r => day(r.date) }, { h: 'By deposit', num: true, v: r => num(r.deposits) }, { h: 'Amount', num: true, v: r => $(r.amount) },
        { h: 'By check', num: true, v: r => num(r.checks) }, { h: 'Bank file', html: r => r.made ? `${+r.unsent ? pill(`${num(r.unsent)} not in it`, 'warn') : pill('Made', 'ok')} <span class="small muted">${when(r.made)}</span>` : +r.deposits ? pill('Not made', 'warn') : '' },
        { h: '', html: r => bankButtons(r, 'bank') }],
        { search: false, download: false, empty: 'No released runs yet. Release a pay run and its deposits show here.' }) +
        `<p class="small muted pad">Pay goes by deposit once a person's bank account is verified. Everyone else gets a numbered check.${+o.untested ? ` <button class="linkbtn" id="test">Test ${num(o.untested)} new ${+o.untested === 1 ? 'account' : 'accounts'} with a zero-dollar file</button>, at least three banking days before the first pay.` : ''}</p>`) +
      made(o.files.filter(f => /deposit/i.test(f.kind)), 'None yet.');
    bind('[data-bank]', 'click', (e, b) => makeFile('make_bank_file', { p_source: b.dataset.bank }, 'The bank file'));
    bind('[data-bankall]', 'click', (e, b) => makeAgain('make_bank_file', { p_source: b.dataset.bankall }, 'the bank file'));
    bind('#test', 'click', () => makeFile('make_bank_file', { p_source: 'test' }, 'The test file'));
  },
  async 'TRS'() {
    const now = new Date(), list = [...Array(12)].map((_, i) => { const d = new Date(now.getFullYear(), now.getMonth() - i, 1); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-01`; }); month ||= list[0];
    const v = await rpc('trs_month', { p_month: month }), s = v.sums, label = m => new Date(`${m}T12:00:00`).toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
    box().innerHTML = `<p class="formactions"><label class="small">Month <select id="mo">${list.map(m => `<option value="${m}" ${m === month ? 'selected' : ''}>${label(m)}</option>`).join('')}</select></label> <span class="grow"></span>
        <button class="primary" data-trs="RP">Payroll report</button> <button data-trs="ED">People and jobs</button> <button data-trs="ER">Retirees</button> <button class="ghost" id="paste">Paste TRS details</button></p>` +
      kpis([{ label: 'Members paid', value: num(v.people) }, { label: 'Owed to TRS', value: $(s.owed) }, { label: 'Missing something', value: num(v.gaps), tone: +v.gaps ? 'warn' : 'ok' }, { label: 'Working retirees', value: num(v.retirees) }]) +
      (+v.waiting ? `<div class="notice">${num(v.waiting)} ${+v.waiting === 1 ? 'run' : 'runs'} in ${label(month)} ${+v.waiting === 1 ? 'is' : 'are'} not released yet, so this is not the whole month.</div>` : '') +
      card('What the month comes to', table([['Member contribution', s.member, 'Withheld from pay'], ['TRS-Care, member', s.member_care, 'Withheld from pay'], ['TRS-Care, district', s.re_care, ''], ['District share', s.employer, 'Up to the state minimum salary where the job has one'], ['Statutory minimum', s.statutory, 'On pay above the state minimum'],
        ['New members, first 90 days', s.new_member, 'The district pays the state\'s share'], ['Grant pay', s.grant_share, `On ${$(s.grant_pay)} paid from grants`], ['TRS-Care on grant pay', s.grant_care, ''], ['Retiree surcharge, pension', s.pension_sur, ''], ['Retiree surcharge, TRS-Care', s.care_sur, '']].filter(r => +r[1] || r[2].startsWith('Withheld')),
        [{ h: 'Contribution', v: r => r[0] }, { h: 'Amount', num: true, v: r => $(r[1]) }, { h: '', html: r => `<span class="small muted">${esc(r[2])}</span>` }], { search: false })) +
      card('Each person', '<div class="pad" id="tp"></div>') + made(v.files, 'None for this month yet.') +
      '<p class="small muted">Changes to a month already reported are keyed in TRS\'s own site. Shares follow TRS of Texas\'s published examples; a break in a new member\'s first 90 days, school nutrition\'s method and a surcharge shared with another district are not figured here.</p>';
    bind('#mo', 'change', e => { month = e.target.value; draw.TRS(); });
    bind('[data-trs]', 'click', (e, b) => makeFile('make_trs_file', { p_report: b.dataset.trs, p_month: month }, { RP: 'The TRS payroll report', ED: 'The TRS people report', ER: 'The TRS retiree report' }[b.dataset.trs]));
    bind('#paste', 'click', pasteTrs);
    const list_ = paged(document.querySelector('#tp'), { placeholder: 'Find a person', show: [{ value: 'gaps', label: 'Missing something' }, { value: 'all', label: 'Everyone' }], first: +v.gaps ? 'gaps' : 'all', empty: 'No one here.',
      load: ({ q, offset, show }) => rpc('trs_month', { p_month: month, p_q: q || null, p_only_gaps: show === 'gaps', p_offset: offset }),
      cols: [{ h: 'Person', html: r => `<button type="button" class="linkbtn" data-tp="${esc(r.person)}">${esc(r.name)}</button>${r.gap ? `<div class="small">${pill('Missing', 'warn')} ${esc(r.gap)}</div>` : ''}` }, { h: 'TRS pay', num: true, v: r => $(r.retiree ? r.gross : r.eligible) }, { h: 'Member', num: true, v: r => $(r.member) },
        { h: 'District', num: true, v: r => $(+r.re_care + +r.employer + +r.new_member + +r.statutory + +r.grant_share + +r.grant_care + +r.pension_sur + +r.care_sur) }, { h: 'Days', num: true, v: r => +r.days || (r.zero_reason ? `0 (${r.zero_reason})` : '0') }, { h: 'Hours', num: true, v: r => +r.hours_worked || (+r.hours_scheduled ? `${r.hours_scheduled} a week` : '') }],
      ready: (el, r) => el.querySelectorAll('[data-tp]').forEach(b => b.addEventListener('click', () => trsPerson(r.rows.find(x => x.person === b.dataset.tp), () => list_.reload()))) });
  },
  async 'W-2'() {
    const ys = [0, 1].map(n => +todayIso().slice(0, 4) - n).filter(y => y >= 2026); year ||= ys[0];
    const [v, ded, o] = [await rpc('w2_check', { p_year: +year }), await soft(sel('deduction_codes', 'code,name,side,w2_box', q => q.order('code')), []), last]; const s = v.sums;
    const BOX = [['', 'Not on the W-2'], ['D', '12 D, 401(k)'], ['E', '12 E, 403(b)'], ['F', '12 F, 408(k)(6)'], ['G', '12 G, 457(b)'], ['H', '12 H, 501(c)(18)'], ['W', '12 W, health savings'], ['AA', '12 AA, Roth 401(k)'], ['BB', '12 BB, Roth 403(b)'], ['DD', '12 DD, cost of health cover'], ['10', '10, dependent care']];
    box().innerHTML = tabs(ys.map(String), String(year), 'data-y') + kpis([{ label: 'People paid', value: num(s.people) }, { label: 'Box 1, wages', value: $(s.wages) }, { label: 'Box 2, federal tax', value: $(s.fit) }, { label: 'Box 5, Medicare wages', value: $(s.med_wages) }]) +
      card('Where each deduction goes on the W-2', table(ded, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Paid by', v: d => d.side === 'employer' ? 'The district' : 'The employee' },
        { h: 'W-2 box', html: d => `<select data-w2="${esc(d.code)}" aria-label="W-2 box for ${esc(d.name)}">${BOX.map(([k, l]) => `<option value="${k}" ${k === (d.w2_box || '') ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>` }], { search: false, download: false, empty: 'No deduction codes yet.' }) + '<p class="small muted pad">Roth 457(b), box 12 EE, needs a record this file does not make yet. Key those in on Social Security\'s site.</p>') +
      `<p class="formactions"><button class="primary" id="w2">Make the ${esc(year)} W-2 file</button></p><p class="small muted">Due to Social Security by the end of January. Test it in AccuWage, then upload it to Business Services Online yourself. Social Security's site and your forms vendor print the paper copies.</p><div id="w2copies"></div>` + made(o.files.filter(f => f.kind === 'W-2'), 'None yet.');
    bind('[data-y]', 'click', (e, b) => { year = b.dataset.y; draw['W-2'](); });
    bind('[data-w2]', 'change', async e => { const r = await step(() => rpc('set_deduction_w2', { p_code: e.target.dataset.w2, p_box: e.target.value }), 'Saved.'); if (!r) draw['W-2'](); });
    bind('#w2', 'click', () => makeFile('make_w2_file', { p_year: +year }, 'The W-2 file'));
    (await import('../payroll-law.js')).w2Copies(document.querySelector('#w2copies'), year);
  },
  async '941'() {
    const d = new Date(), q0 = Math.floor(d.getMonth() / 3), qs = [...Array(5)].map((_, i) => { const n = d.getFullYear() * 4 + q0 - i; return `${Math.floor(n / 4)} Q${n % 4 + 1}`; }); quarter ||= qs[1];
    const [y, q] = quarter.split(' Q').map(Number), v = await rpc('form_941', { p_year: y, p_quarter: q });
    box().innerHTML = tabs(qs, quarter, 'data-q') + (+v.waiting ? `<div class="notice">${num(v.waiting)} ${+v.waiting === 1 ? 'run' : 'runs'} in this quarter ${+v.waiting === 1 ? 'is' : 'are'} not released yet.</div>` : '') +
      card(`Form 941, ${esc(quarter)}: due ${day(v.due)}`, table(v.lines, [{ h: 'Line', v: l => l[0] }, { h: 'What it reports', v: l => l[1] }, { h: 'Wages or people', num: true, v: l => l[2] == null ? '' : l[0] === '1' ? num(l[2]) : $(l[2]) }, { h: 'Tax or pay', num: true, v: l => l[3] == null ? '' : $(l[3]) }], { search: false }) + `<p class="small muted pad">${esc(v.note)} Read from the ${esc(v.source)}.</p>`) +
      card('Tax owed for each pay day, for Schedule B', table(v.days, [{ h: 'Pay day', v: x => day(x.day) }, { h: 'Tax', num: true, v: x => $(x.amount) }], { search: false, empty: 'No released pay in this quarter.' }));
    bind('[data-q]', 'click', (e, b) => { quarter = b.dataset.q; draw['941'](); });
  },
  async '1095-C'() {
    const now = new Date().getFullYear(), ys = [now, now - 1, now - 2].filter(y => y >= 2025); hyear = ys.includes(+hyear) ? hyear : ys[1] ?? ys[0];
    const v = await rpc('health_form_file', { p_year: +hyear });
    if (v.allowed === false) throw new Error(v.reason);
    box().innerHTML = tabs(ys.map(String), String(hyear), 'data-y') + (v.finished ? '' : `<div class="notice">Human Resources hasn't finished the ${esc(String(hyear))} figures. They do it under Health coverage forms, after the year ends.</div>`) +
      (v.changed ? '<div class="notice">Some forms were corrected after the last file was made. Make it again, and send the corrections.</div>' : '') +
      kpis([{ label: 'Forms', value: num(v.forms) }, { label: 'Corrected', value: num(v.corrected) }, { label: 'No verified number', value: num(v.gaps.length), tone: v.gaps.length ? 'warn' : 'ok' }]) +
      `<p class="formactions"><button class="primary" id="mk" ${v.finished ? '' : 'disabled'}>Make the ${esc(String(hyear))} file</button></p>` +
      card('Still needs a number', table(v.gaps, [{ h: 'Person', k: 'name' }, { h: 'What is missing', k: 'why' }], { search: false, download: false, empty: 'Everyone with a form has a verified number.' })) +
      made(last.files.filter(f => f.kind === '1095-C'), 'None yet.') +
      '<p class="small muted">One row for each form: the three lines for every month, and who was covered if the district insures the plan itself. Your filing service turns it into the forms and files them with the IRS.</p>';
    bind('[data-y]', 'click', (e, b) => { hyear = b.dataset.y; draw['1095-C'](); });
    bind('#mk', 'click', () => makeFile('make_1095c_file', { p_year: +hyear }, 'The 1095-C file'));
  },
  async 'State wages'() {
    const d = new Date(), q0 = Math.floor(d.getMonth() / 3), qs = [...Array(5)].map((_, i) => { const n = d.getFullYear() * 4 + q0 - i; return `${Math.floor(n / 4)} Q${n % 4 + 1}`; }); wages ||= qs[1];
    const [y, q] = wages.split(' Q').map(Number), at = { p_year: y, p_quarter: q }, v = await rpc('wage_report', { p_year: y, p_quarter: q }), s = v.sums, w = v.filing;
    if (v.allowed === false) throw new Error(v.reason);
    const say = [v.open && 'This quarter is not over, so these are the figures so far.', +v.waiting && `${num(v.waiting)} pay ${+v.waiting === 1 ? 'run' : 'runs'} in it ${+v.waiting === 1 ? 'is' : 'are'} not released yet.`, v.before && 'The old system paid people earlier in this year. If it paid them in this quarter too, that pay is not here.',
      v.changed && `Pay in this quarter changed after file ${v.changed.id} was made: it held ${num(v.changed.people)} people and ${$(v.changed.was)}. Correct the report on the state's own site.`].filter(Boolean);
    box().innerHTML = tabs(qs, wages, 'data-q') + say.map(t => `<div class="notice">${esc(t)}</div>`).join('') +
      kpis([{ label: 'People paid', value: num(s.people) }, { label: 'Wages paid', value: $(s.wages) }, { label: `Taxable, first ${$(v.base)} a year`, value: $(s.taxable) }, v.tax == null ? { label: 'Due', value: day(v.due) } : { label: `Tax, due ${day(v.due)}`, value: $(v.tax) }, { label: 'Missing something', value: num(v.gaps), tone: +v.gaps ? 'warn' : 'ok' }]) +
      `<p class="formactions"><button class="primary" id="mk" ${v.open ? 'disabled' : ''}>Make the ${esc(wages)} file</button></p>` +
      card('Each person', '<div class="pad" id="wp"></div>') +
      card('On the job on the 12th', table([1, 2, 3].map(n => ({ m: new Date(y, q * 3 - 4 + n, 1).toLocaleDateString('en-US', { month: 'long' }), n: s[`m${n}`] })), [{ h: 'Month', k: 'm' }, { h: 'People', num: true, v: r => num(r.n) }], { search: false, download: false })) +
      card('How the district files it', `<div class="pad">${w ? `<dl class="facts">${[['Employer account', w.account], ['The district', w.pays], ...(+w.rate ? [['Rate', `${+(w.rate * 100).toFixed(3)}%`]] : []), ['Layout', w.layout === 'TxUS' ? 'The state\'s new system, TxUS' : 'QuickFile'], ['County code', w.county], ['Work outside that county', num(w.outside_county)], ['Kind of employer', w.naics]].map(([a, b]) => `<div><dt>${esc(a)}</dt><dd>${esc(b)}</dd></div>`).join('')}</dl>` : '<p class="muted">Not set yet.</p>'}
        ${v.chief ? `<p class="formactions"><button id="wf">${w ? 'Change' : 'Enter it'}</button></p>` : '<p class="small muted">The chief over Payroll sets this.</p>'}</div>`) +
      made(last.files.filter(f => f.kind === 'State wages'), 'None yet.') +
      `<p class="small muted">Wages count on the day they are paid, before anything is taken out, as the Texas Workforce Commission says.${+v.not_wages ? ` ${$(v.not_wages)} paid back to people, like mileage, is not wages.` : ''} The state's older layout does not say plainly which column holds the wages or how to write the quarter, so load the first file with someone who has done it before.</p>`;
    bind('[data-q]', 'click', (e, b) => { wages = b.dataset.q; draw['State wages'](); });
    bind('#mk', 'click', () => makeFile('make_wage_file', at, 'The state wage report'));
    bind('#wf', 'click', () => wageFiling(w || {}));
    paged(document.querySelector('#wp'), { placeholder: 'Find a person', show: [{ value: 'gaps', label: 'Missing something' }, { value: 'all', label: 'Everyone' }, { value: 'off', label: 'Left off' }], first: +v.gaps ? 'gaps' : 'all', empty: 'No one here.',
      load: ({ q: find, offset, show }) => rpc('wage_report', { p_year: y, p_quarter: q, p_q: find || null, p_show: show, p_offset: offset }),
      cols: [{ h: 'Person', html: r => `${esc(r.name)} <span class="muted small">${esc(r.employee_id || '')}</span>${r.gap ? `<div class="small">${pill('Missing', 'warn')} ${esc(r.gap)}</div>` : r.off_why ? `<div class="small">${pill('Left off')} ${esc(r.off_why)}</div>` : ''}` }, { h: 'Wages', num: true, v: r => $(r.wages) }, { h: 'Taxable', num: true, v: r => $(r.taxable) }, { h: 'On the 12th', v: r => [r.m1, r.m2, r.m3].map(x => x ? 'Yes' : 'No').join(', ') },
        { h: '', html: r => `<button class="ghost sm" data-off="${esc(r.person)}">${r.off_why ? 'Put back' : 'Leave off'}</button>` }],
      ready: (el, r) => el.querySelectorAll('[data-off]').forEach(b => b.addEventListener('click', () => { const x = r.rows.find(z => z.person === b.dataset.off), save = why => step(() => rpc('leave_off_wage_report', { p_person: x.person, p_year: y, p_quarter: q, p_reason: why }), why ? 'Left off, with the reason.' : 'Back on the report.').then(ok => ok && (document.querySelector('#dlg')?.close(), draw['State wages']()));
        if (x.off_why) return save(null);
        formDialog(`Leave ${x.name} off the state's report`, [{ name: 'why', label: 'The rule that leaves them off', required: true, full: true }], 'Leave them off', f => save(f.why), 'Most pay belongs on it. Ask counsel which work the state does not cover, like a trustee\'s. They stay off from this quarter on, until someone puts them back.'); })) });
  },
  'Numbers'(o) {
    const K = { bank: 'Bank account', tax: 'Social Security number', facts: 'Name and address' };
    box().innerHTML = `<div class="tabs">${Object.entries(K).map(([k, l]) => `<button class="${k === kind ? 'on' : ''}" aria-pressed="${k === kind}" data-k="${k}">${l}</button>`).join('')}</div>` + card('Who still needs one', '<div class="pad" id="ms"></div>') +
      '<p class="small muted">Employees add their own under My HR. One person enters a number, another verifies it. No screen, report or download ever shows a whole number.</p>';
    bind('[data-k]', 'click', (e, b) => { kind = b.dataset.k; draw.Numbers(o); });
    paged(document.querySelector('#ms'), { placeholder: 'Find a person', empty: 'Everyone has one.', load: async ({ q, offset }) => { const r = await rpc('numbers_missing', { p_side: 'person', p_kind: kind, p_q: q || null, p_offset: offset }); if (r.allowed === false) throw new Error(r.reason); return r; },
      cols: [{ h: 'Person', k: 'name' }, { h: 'Employee ID', k: 'code' }, { h: 'Missing', html: r => pill(r.state, 'warn') }, { h: '', html: r => `<button class="ghost sm" data-n="${esc(r.key)}" data-nm="${esc(r.name)}">Open</button>` }],
      ready: el => el.querySelectorAll('[data-n]').forEach(b => b.addEventListener('click', () => numbersDialog('person', b.dataset.n, b.dataset.nm))) });
  },
  'District details'(o) {
    box().innerHTML = card('The district, as the bank and the agencies know it', `<div class="pad">${filingFacts(o.filing)}${o.chief ? `<p class="formactions"><button class="primary" id="fd">${o.filing ? 'Change' : 'Enter them'}</button></p>` : '<p class="small muted">The chief over Finance or Payroll changes these.</p>'}</div>`);
    bind('#fd', 'click', () => filingDialog(o.filing, o.mode));
  },
};
let last = null;

function wageFiling(w) {
  const o = (value, label = value) => ({ value, label });
  formDialog('How the district files the state wage report', [{ name: 'account', label: 'State employer account', required: true, value: w.account || '', placeholder: 'Nine digits' }, { name: 'pays', label: 'For unemployment, the district', type: 'select', value: w.pays || 'Reimburses the state', options: [o('Reimburses the state'), o('Pays the tax')] },
    { name: 'rate', label: 'Tax rate this year, percent', value: +w.rate ? +(w.rate * 100).toFixed(3) : '', help: 'Only if it pays the tax. It is on the rate notice.' }, { name: 'layout', label: 'Layout the state takes now', type: 'select', value: w.layout || 'QuickFile', options: [o('QuickFile'), o('TxUS', 'TxUS, once the state opens it')] },
    { name: 'county', label: 'County code', required: true, value: w.county || '', maxlength: 3, help: 'Three digits, for the county where most staff work.' }, { name: 'outside_county', label: 'Staff who work outside that county', type: 'number', min: 0, value: w.outside_county ?? 0 }, { name: 'naics', label: 'Kind of employer', required: true, value: w.naics || '611110', maxlength: 6, help: '611110 is elementary and secondary schools.' }],
    'Save', async f => { if (await step(() => rpc('save_wage_filing', { p: f }), 'Saved.')) { document.querySelector('#dlg')?.close(); draw['State wages'](); } }, 'Copy them from the state\'s letters. The district\'s name, EIN and address come from District details.');
}

function trsPerson(r, done) {
  return rpc('trs_person', { p_person: r.person }).then(v => { const t = v.details || {}, o = (value, label) => ({ value, label }), yn = b => b ? 'true' : 'false';
    formDialog(`${r.name}: TRS details`, [
      { name: 'position_code', label: 'Position', type: 'select', value: t.position_code || '', options: [o('', 'Choose'), o('01', '01, professional or administrative'), o('02', '02, teacher or full-time librarian'), o('03', '03, other support staff'), o('04', '04, bus driver'), o('05', '05, full-time nurse or counselor'), o('06', '06, peace officer'), o('07', '07, food service'), o('09', '09, summer school')] },
      { name: 'employment_type', label: 'Employment', type: 'select', value: t.employment_type || '', options: [o('', 'Choose'), o('F', 'Half time or more'), o('P', 'Less than half time'), o('S', 'Substitute'), o('M', 'Temporary')] },
      { name: 'starts', label: 'First day in this job', type: 'date', value: t.starts || v.starts || '' }, { name: 'hours_week', label: 'Hours a week', type: 'number', step: '0.5', value: t.hours_week ?? 40 },
      { name: 'contract_from', label: 'Contract starts', type: 'date', value: t.contract_from || '' }, { name: 'contract_to', label: 'Contract ends', type: 'date', value: t.contract_to || '' },
      { name: 'state_minimum', label: 'State minimum salary, a month', type: 'number', step: '0.01', value: t.state_minimum ?? '', help: 'Only for jobs on the state schedule: teachers, librarians, counselors, nurses and the others TRS lists. Leave empty for the rest.' },
      { name: 'first_day', label: 'First day ever as a TRS member', type: 'date', value: t.first_day || '', help: 'Only for a new member. The district pays the state\'s share for 90 days.' },
      { name: 'retired_on', label: 'Retired from TRS on', type: 'date', value: t.retired_on || '', help: 'Only for a working retiree.' },
      { name: 'over_limit', label: 'Retiree over the monthly limit', type: 'select', value: yn(t.over_limit), options: [o('false', 'No'), o('true', 'Yes, surcharges are owed')] }, { name: 'care_enrolled', label: 'Retiree has TRS-Care', type: 'select', value: yn(t.care_enrolled), options: [o('false', 'No'), o('true', 'Yes')] }], 'Save',
      async f => { const x = await step(() => rpc('save_trs_people', { p_rows: [{ ...f, person: r.person, over_limit: f.over_limit === 'true', care_enrolled: f.care_enrolled === 'true', short_week: !!t.short_week, full_time_hours: t.full_time_hours ?? '' }] })); if (!x) return;
        if (+x.left_count) return toast(x.left[0]?.why || 'It was not saved.', 'bad'); toast('Saved. Build an open run again to use it.', 'ok'); document.querySelector('#dlg')?.close(); done?.(); },
      `${r.gap ? `${esc(r.gap)} ` : ''}Numbers and the legal name are under Numbers.`); }).catch(e => toast(e.message, 'bad'));
}
const COLS = ['employee_id', 'position_code', 'employment_type', 'contract_from', 'contract_to', 'hours_week', 'state_minimum', 'first_day', 'retired_on', 'over_limit', 'care_enrolled'];
/** Rows copied from a spreadsheet, in the order the form names. A heading row is skipped. */
export function trsRows(text) {
  const date = v => { const m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(v); return m ? `${m[3]}-${pad(m[1])}-${pad(m[2])}` : v; };
  return text.split(/\r?\n/).map(l => l.split(/\t|,/).map(c => c.trim())).filter(c => c[0] && !/^employee/i.test(c[0])).map(c => Object.fromEntries(COLS.map((k, i) => [k, i > 8 ? /^(y|yes|true|1)$/i.test(c[i] || '') : k === 'state_minimum' ? (c[i] || '').replace(/[$,]/g, '') : date(c[i] || '')])));
}
function pasteTrs() {
  formDialog('Paste TRS details', [{ name: 't', label: 'Rows from a spreadsheet', type: 'textarea', rows: 10, required: true, full: true }], 'Save them', async f => { const rows = trsRows(f.t); let done = 0, left = [];
      for (let i = 0; i < rows.length; i += 2000) { const r = await step(() => rpc('save_trs_people', { p_rows: rows.slice(i, i + 2000) })); if (!r) return; done += r.done; left = left.concat(r.left); }
      openDialog('TRS details', `<p>${pill(`${num(done)} saved`, 'ok')}</p>${left.length ? table(left, [{ h: 'Row', k: 'row' }, { h: 'Why not', k: 'why' }], { search: false }) : ''}`); draw.TRS(); },
    'One person a row, in this order: employee ID, position code, employment type (F, P, S or M), contract start, contract end, hours a week, state minimum a month, first day as a member, retired on, over the limit, has TRS-Care. Leave a cell empty when it does not apply.');
}

const pages = {
  async 'Bank and tax files'() {
    const o = await soft(rpc('number_files_home', { p_side: 'payroll' }), null);
    if (!o || o.allowed === false) { noAccess('Bank and tax files', esc(o?.reason || belongsTo('Payroll'))); return; }
    last = o;
    main().innerHTML = head('Bank and tax files', 'Made from released pay, ready to upload. K12 Stack never sends them: you take each one to the bank, Social Security or TRS yourself.') +
      (o.stop ? `<div class="notice">${esc(o.stop)} The TRS and 941 figures still work.</div>` : !o.filing ? `<div class="notice">Start with the district's own details. ${o.chief ? '' : 'The chief over Finance or Payroll enters them.'}</div>` : o.mode === 'made-up' ? `<p class="small">${pill('Practice district')} Every number here is made up, and no bank or agency would take these files.</p>` : '') +
      tabs(TABS, tab) + '<div id="files"></div>';
    bind('[data-tab]', 'click', (e, b) => { tab = b.dataset.tab; again(); });
    try { await draw[tab](o); } catch (e) { box().innerHTML = problem(e); }
  },
};
export default pages;
