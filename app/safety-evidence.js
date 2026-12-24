// Safety and Security Stack, phase 9 (0269): the evidence binder, the nine reports and the public verification sheet.
// As in app/safety-screens.js, the server decides and this file only words it; app/pages/safety.js asks and binds.
// Design: docs/design/safety.md. A report says what evidence is on file, what is missing and what is due. It never says
// the district meets the law. No report holds threat assessment content. A confidential report carries the district's
// stamp and a watermark naming who made it and when. The public sheet holds only what TEC 37.108(c-2) lets the public verify.
import { zone } from './today.js';
import { esc, day, num, pill, table, card, kpis, head, tabs, notYours } from './ui.js';
import { SAMPLE, ruleLine, stampLine, campusPicker } from './safety-screens.js';

export const EVIDENCE_TABS = ['Reports', 'Binder index', 'Public verification sheet'];
const btn = (attr, id, text, cls = '') => `<button ${cls ? `class="${cls}" ` : ''}data-${attr}="${esc(id ?? '')}">${esc(text)}</button>`;
const label = sample => sample ? ' ' + SAMPLE : '';
const STATE = { 'On file': 'ok', Late: 'bad', Due: 'warn', 'Not yet due': '', 'Not applicable': '' };
const state = s => pill(s || 'Due', STATE[s] ?? '');

// Words for the keys the server uses. A key not listed is turned into words ("door_weeks_missed" → "Door weeks missed").
const WORDS = { campus_name: 'Campus', on_file: 'On file', not_yet_due: 'Not yet due', not_applicable: 'Not applicable', due_on: 'Due', done_on: 'Done',
  dated_on: 'Dated', held_at: 'Kept at', kept_at: 'Kept at', found_on: 'Found', closed_on: 'Closed', fixed_on: 'Fixed', rechecked_on: 'Re-checked',
  adopted_on: 'Adopted', drawn_on: 'Drawn', last_review: 'Last review', certified_on: 'Certified', certified_by: 'Certified by', board_claimed_on: 'Board claimed',
  report_on: 'Report', started_on: 'Started', finished_on: 'Finished', board_reported_on: 'Reported to the board', center_reported_on: 'Reported to the Center',
  starts_on: 'Starts', ends_on: 'Ends', outside_hours: 'Outside school hours', closed_in_year: 'Closed this year', awaiting_recheck: 'Awaiting re-check',
  open_deficiencies: 'Open reports', true_north: 'North marked', door_numbers: 'Door numbers shown', in_main_office: 'Copy in the main office',
  allotment_used_as_allowed: 'Allotment used as the law allows', in_scope: 'In scope', state_finding: 'State finding', exceptions_due: 'Good cause exceptions due',
  closed_session: 'Closed session' };
// Ids and codes the reader has no use for. The requirement's words travel with it as "title" or "label".
const HIDE = new Set(['id', 'item', 'campus', 'requirement', 'document', 'code', 'url', 'person', 'door', 'audit', 'team', 'plan', 'deficiency', 'removed_by']);
const words = k => WORDS[k] || String(k).replace(/_/g, ' ').replace(/^./, c => c.toUpperCase());
// Name-like columns first, then the rest in the server's order.
const FIRST = ['campus_name', 'topic', 'kind', 'title', 'label', 'area', 'summary', 'state', 'status'];
const rank = k => FIRST.includes(k) ? FIRST.indexOf(k) : FIRST.length;
const isDay = v => typeof v === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(v);
const plain = v => v === true ? 'Yes' : v === false ? 'No' : isDay(v) ? day(v) : typeof v === 'number' ? num(v) : String(v);
const scalar = v => v === null || typeof v !== 'object';
const shown = ([k, v]) => !HIDE.has(k) && v !== null && v !== undefined && v !== '';
const cell = (k, v) => k === 'state' ? state(v) : esc(plain(v));

// A plain object of facts: a short list of "Label: value". A nested object of counts reads as one line.
const facts = o => {
  const rows = Object.entries(o).filter(shown).filter(([, v]) => scalar(v) || isTally(v));
  return !rows.length ? '' : `<p class="small">${rows.map(([k, v]) => `<b>${esc(words(k))}:</b> ${isTally(v) ? esc(tallyLine(v)) : cell(k, v)}`).join(' · ')}</p>`;
};
const isTally = v => v && typeof v === 'object' && !Array.isArray(v) && Object.values(v).every(x => typeof x === 'number');
const tallyLine = t => Object.entries(t).map(([k, n]) => `${num(n)} ${words(k).toLowerCase()}`).join(', ');

// A list of rows: a table of their facts, or, when each row holds its own list, a section for each.
function rows(list) {
  if (!list.length) return '<p class="muted small">None recorded.</p>';
  if (list.every(scalar)) return `<p class="small">${list.map(v => esc(plain(v))).join(', ')}</p>`;
  if (list.some(r => r && Object.values(r).some(Array.isArray))) return list.map(r => {
    const name = r.topic || r.campus_name || r.kind || r.title || '';
    return `<div style="margin:8px 0"><h4>${esc(name)}</h4>${facts(Object.fromEntries(Object.entries(r).filter(([k]) => !['topic', 'campus_name', 'kind', 'title'].includes(k) || !name)))}${
      Object.entries(r).filter(([, v]) => Array.isArray(v)).map(([k, v]) => `<p class="muted small">${esc(words(k))}</p>${rows(v)}`).join('')}</div>`;
  }).join('');
  const keys = [...new Set(list.flatMap(r => Object.keys(r || {})))]
    .filter(k => !HIDE.has(k) && k !== 'confirm' && list.some(r => r?.[k] !== null && r?.[k] !== undefined && r?.[k] !== '' && (scalar(r[k]) || isTally(r[k]))))
    .sort((a, b) => rank(a) - rank(b));
  return table(list, keys.map(k => ({ h: words(k), html: r => r?.[k] === null || r?.[k] === undefined ? '' : isTally(r[k]) ? esc(tallyLine(r[k])) : cell(k, r[k]) })),
    { search: false, empty: 'None recorded.' });
}

// One part of a report's body, by its key.
function part(k, v) {
  if (v === null || v === undefined) return '';
  if (k === 'rule') return ruleLine(v);
  if (scalar(v)) return `<p class="small"><b>${esc(words(k))}:</b> ${esc(plain(v))}</p>`;
  if (Array.isArray(v)) return card(words(k), rows(v));
  if (isTally(v)) return card(words(k), `<p class="small">${esc(tallyLine(v))}</p>`);
  const nested = Object.entries(v).filter(([, x]) => x && typeof x === 'object' && !isTally(x));
  return card(words(k), facts(v) + nested.map(([n, x]) => Array.isArray(x) ? `<p class="muted small">${esc(words(n))}</p>${rows(x)}`
    : `<p class="muted small">${esc(words(n))}</p>${facts(x)}`).join(''));
}

// ------------------------------------------------------------------------------------------------ Reports
export function reportListHtml(x, { campuses = [], campus = '', year = '' } = {}) {
  if (!x) return notYours('Reports are not yours to make.');
  const years = x.years || [], pickYear = years.length > 1 ? `<label class="small">Year <select id="ssyear">${years.map(y =>
    `<option ${y === (year || x.year) ? 'selected' : ''}>${esc(y)}</option>`).join('')}</select></label>` : `<span class="muted small">Year ${esc(x.year || '')}</span>`;
  return `<div class="actions">${campusPicker(campuses, campus)} ${pickYear}</div><p class="muted small">${esc(x.says || '')}</p>` +
    table(x.reports || [], [
      { h: 'Report', html: r => `<b>${esc(r.kind)}</b><br><span class="muted small">${esc(r.about || '')}</span>` },
      { h: 'For', v: r => r.for || '' },
      { h: 'Covers', v: r => r.campus ? 'One campus' : 'The district' },
      { h: '', html: r => btn('report', r.kind, 'Make it') }], { search: false, empty: 'No report is yours to make.' });
}

// A report as it prints: the stamp and watermark first, what it says and does not say, then its parts.
export function reportViewHtml(r) {
  if (!r) return notYours('This report is not yours to make, or it could not be made for that campus and year.');
  const mark = r.watermark ? `<p class="small" style="border:1px dashed currentColor;padding:4px 8px"><b>${esc(r.watermark)}</b></p>` : '';
  const body = r.kind === 'Public verification sheet' ? sheetBody(r.body) : Object.entries(r.body || {}).map(([k, v]) => part(k, v)).join('');
  return `<div>${mark}${stampLine(r.stamp)}` +
    head(r.kind, `${r.campus_name ? esc(r.campus_name) + ', ' : ''}${esc(r.year || '')}. For ${esc(r.for || '')}.`,
      '<button id="ssprint">Print</button> <button class="ghost" id="ssback">Back to reports</button>') +
    `<p class="muted small">${esc(r.about || '')} Made by ${esc(r.made_by || '')}${r.made_at ? ', ' + esc(new Date(r.made_at).toLocaleString('en-US', { timeZone: zone.tz, dateStyle: 'medium', timeStyle: 'short' })) : ''}.</p>` +
    `<p class="small"><i>${esc(r.says || '')}</i></p>` + body + mark + '</div>';
}

// ------------------------------------------------------------------------------------------------ Public verification sheet
const sheetBody = s => !s ? '' : `<ol>${(s.items || []).map(i => `<li><p><b>${esc(i.asks || '')}</b></p><p>${esc(i.answer || '')}</p>${
  i.detail ? `<p class="muted small">${esc(i.detail)}</p>` : ''}<p class="muted small">From ${esc(i.from || '')}</p></li>`).join('')}</ol>` +
  (s.counsel ? `<p class="muted small"><i>${esc(s.counsel)}</i></p>` : '') + ruleLine(s.rule);

export function publicSheetHtml(s, { year = '' } = {}) {
  if (!s) return notYours('The public verification sheet is not yours to open.');
  return `<p class="small">${esc(s.says || '')}</p>` +
    `<p class="muted small">School year ${esc(s.year || year || '')}. Read the answers against the records before anyone outside the district sees them.</p>` +
    `<div class="actions">${btn('report', 'Public verification sheet', 'Open it to print')}</div>` + sheetBody(s);
}

// ------------------------------------------------------------------------------------------------ Binder index
export function binderHtml(x, { campuses = [], campus = '', show = 'Filed' } = {}) {
  if (!x) return notYours('The evidence binder is not yours to open.');
  const lines = x.lines || [];
  const byTopic = (x.topics || []).map(t => [t, lines.filter(l => l.topic === t)]);
  const filed = lines.length, confidential = lines.filter(l => l.confidential).length;
  return `<div class="actions">${campusPicker(campuses, campus, 'District')} ${tabs(['Filed', 'Removed'], show, 'data-show')}${x.can_file && show === 'Filed' ? ' <button class="primary" id="ssfile">File a paper</button>' : ''}</div>` +
    stampLine(x.stamp) +
    kpis([{ label: show === 'Filed' ? 'Papers on file' : 'Papers removed', value: num(filed) }, { label: 'Marked confidential', value: num(confidential) },
      { label: 'Topics with nothing on file', value: num(byTopic.filter(([, l]) => !l.length).length), tone: byTopic.some(([, l]) => !l.length) ? 'warn' : 'ok' }]) +
    `<p class="muted small">Each line says what a paper is, the day on it and where it is kept, for ${esc(x.campus_name || 'the district')}. The paper's text is never copied here.</p>` +
    byTopic.map(([t, l]) => card(t, table(l, [
      { h: 'Paper', html: e => `<b>${esc(e.title)}</b>${e.requirement_label ? `<br><span class="muted small">${esc(e.requirement_label)}</span>` : ''}${e.note ? `<br><span class="muted small">${esc(e.note)}</span>` : ''}` },
      { h: 'Dated', v: e => day(e.dated_on) },
      { h: 'Kept at', html: e => e.document_title ? `${esc(e.document_title)} <span class="muted small">(in Documents)</span>` : esc(e.held_at || '') },
      { h: '', html: e => e.confidential ? pill('Confidential', 'warn') : pill('Public', '') },
      { h: '', html: e => show === 'Removed' ? `<span class="muted small">Removed ${esc(day(e.removed_on))} by ${esc(e.removed_by || '')}: ${esc(e.removed_reason || '')}</span>`
        : x.can_file ? btn('unfile', e.id, 'Remove') : `<span class="muted small">Filed by ${esc(e.filed_by || '')}</span>` }],
      { search: false, empty: show === 'Filed' ? 'Nothing on file for this topic.' : 'Nothing removed.' }))).join('');
}

// The fields for filing a paper. A duty sets its topic; without one, the topic is chosen.
export const FILE_FIELDS = x => [
  { name: 'requirement', label: 'Duty it answers', type: 'select', options: (x.duties || []).map(d => ({ value: d.code, label: `${d.topic}: ${d.label}` })), blank: 'Not one duty' },
  { name: 'topic', label: 'Topic, when it answers no one duty', type: 'select', options: x.topics || [], blank: 'From the duty' },
  { name: 'title', label: 'What the paper is', required: true, full: true, help: 'For example: Board minutes, March 12, item 9. Never a student\'s name.' },
  { name: 'dated_on', label: 'Day on the paper', type: 'date', value: x.today, required: true },
  { name: 'held_at', label: 'Where it is kept', full: true, help: 'For example: Safety office, binder 1, tab 2.' },
  { name: 'file', label: 'Or file the paper in Documents', type: 'file', accept: 'application/pdf,image/*', full: true,
    help: 'District staff can open Documents. For a security confidential paper, say where it is kept instead.' },
  { name: 'confidential', label: 'Security confidential', type: 'select', options: ['Yes', 'No'], value: 'Yes', help: 'Counsel question C3. The default is Yes.' },
  { name: 'note', label: 'Note', type: 'textarea', full: true }];

export function evidenceHtml({ tab = 'Reports', body = '', sample = false } = {}) {
  return head('Evidence', `The binder index, the reports monitors, the board and the superintendent ask for, and the facts the public may verify. A report shows what is on file, what is missing and what is due.${label(sample)}`) +
    tabs(EVIDENCE_TABS, tab) + body;
}
