// Cleanliness inspections (0255): the Maintenance screen that answers "how clean are my schools". A supervisor walks a
// campus and gives each area one of five levels, 1 the cleanest. The server decides who may read and record
// (cleanliness_scorecard, cleanliness_walks, record_cleanliness_inspection); this words its answers and draws them.
// The five levels are APPA's custodial appearance levels; the targets follow the federal Planning Guide for
// Maintaining School Facilities (NCES 2003-347, chapter 5). A district renames levels and areas in "Set up".
import { main, rpc, act, bind, esc, num, day, pill, bar, table, kpis, head, card, opts, formData, openDialog, closeDialog, toast, toRows } from './ui.js';

const SAMPLE = pill('Sample data', 'warn');
const short = n => String(n || '').replace(' (demo)', '');

// ---------- words and numbers (pure, tested in app/tests/facilities-cleanliness.test.mjs) ----------
/** An average level to one decimal: 2 stays "2", 2.5 stays "2.5", 2.33 becomes "2.3". */
export const fmtLevel = a => a == null || a === '' ? '' : String(Math.round(Number(a) * 10) / 10);
/** The name of the level an average rounds to. A half rounds to the worse level, as the server does. */
export const levelName = (a, levels) => a == null ? '' : (levels || []).find(l => l.level === Math.min(5, Math.max(1, Math.round(Number(a)))))?.name || '';
/** Lower is cleaner, so a campus improved when its average went down. Under a tenth of a level is no change. */
export const change = c => {
  if (c.average == null || c.prior_average == null) return null;
  const d = Math.round((Number(c.average) - Number(c.prior_average)) * 10) / 10;
  return d <= -0.1 ? { tone: 'ok', text: `Cleaner by ${fmtLevel(-d)}` } : d >= 0.1 ? { tone: 'bad', text: `Worse by ${fmtLevel(d)}` } : { tone: '', text: 'No change' };
};
/** When a campus was last walked and whether it is due again. */
export const dueText = (c, interval) => c.last_day == null ? 'Never inspected'
  : c.due ? `${num(c.days_since)} days ago, due every ${interval}` : c.days_since === 0 ? 'Today' : c.days_since === 1 ? 'Yesterday' : `${num(c.days_since)} days ago`;
/** One campus's average for each month shown, null where it was not walked that month. */
export const monthRow = (id, months, trend) => months.map(m => trend.find(t => t.location === id && t.month === m) || null);
/** "2026-11" as "Nov". */
export const monthLabel = m => new Date(m + '-15T12:00:00').toLocaleDateString('en-US', { month: 'short' });
/** A rating in words: "Restrooms (Second floor): level 3, Casual inattention. Target 2." */
export const ratingText = (r, levels) => `${r.area}${r.place ? ` (${r.place})` : ''}: level ${r.level}, ${levelName(r.level, levels)}. Target ${r.target}.`;

/** The form's fields as the ratings the server takes. Fields are lvl:N, place:N and note:N, with area:N naming the
 *  area; a row left at "Not checked" is not sent. */
export function ratingsFromForm(f) {
  return Object.keys(f).filter(k => k.startsWith('lvl:') && f[k]).map(k => {
    const n = k.slice(4), r = { area: f['area:' + n], level: Number(f[k]) };
    if ((f['place:' + n] || '').trim()) r.place = f['place:' + n].trim();
    if ((f['note:' + n] || '').trim()) r.note = f['note:' + n].trim();
    return r;
  });
}
/** Set up's area rows as the setting: { "Restrooms": 2 }. Blank names are dropped; a name given twice keeps the last. */
export function areasFromForm(f) {
  const out = {};
  Object.keys(f).filter(k => k.startsWith('aname:')).forEach(k => { const name = (f[k] || '').trim(); if (name) out[name] = Number(f['atarget:' + k.slice(6)]) || 3; });
  return out;
}
/** A key the phone or the browser sends with a walk, so a retry after a dropped connection is the same inspection. */
export const clientRef = () => 'web-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 8);

const levelCell = (a, name, tone) => a == null ? '<span class="muted">Not inspected</span>'
  : `<span class="score sm ${tone || ''}">${esc(fmtLevel(a))}</span> <span class="small">${esc(name || '')}</span>`;
const metCell = x => x.rated ? `${num(x.met)} of ${num(x.rated)} ${bar(x.met, x.rated, 101)}` : '';

// ---------- the walks behind a number ----------
/** The walks behind a number, each with its ratings. */
export const walksHtml = (walks, sc) => walks.length ? walks.map(w => `<section class="card"><div class="cardhead"><h2>${esc(short(w.campus))}, ${esc(day(w.day))}</h2>${w.sample ? SAMPLE : ''}</div>
      <div class="facts"><div><span>Level</span>${levelCell(w.average, w.level_name, w.tone)}</div><div><span>Areas at target or better</span>${num(w.met)} of ${num(w.rated)}</div>
        <div><span>Inspector</span>${esc(w.inspector || '')}</div><div><span>Follow-up work</span>${w.follow_up ? `${esc(w.follow_up)} ${pill(w.follow_up_status || '')}` : 'None'}</div></div>
      ${w.note ? `<p class="small">${esc(w.note)}</p>` : ''}
      ${table(w.ratings || [], [{ h: 'Area', html: x => `<b>${esc(x.area)}</b>${x.place ? `<div class="small muted">${esc(x.place)}</div>` : ''}` },
        { h: 'Level', html: x => `${pill(`${x.level}, ${levelName(x.level, sc.levels)}`, x.level <= x.target ? 'ok' : x.level - x.target >= 2 ? 'bad' : 'warn')}` },
        { h: 'Target', k: 'target', num: true }, { h: 'Note', k: 'note' }], { search: false })}</section>`).join('')
    : '<div class="empty">No inspections match.</div>';

async function showWalks(title, params, sc) {
  let r; try { r = await rpc('cleanliness_walks', params); } catch (e) { return toast(e.message, 'bad'); }
  openDialog(title, walksHtml(r.walks || [], sc));
}

// ---------- record a walk ----------
function newInspection(sc, at) {
  let n = 0;
  const levelOpts = `<option value="">Not checked</option>${sc.levels.map(l => `<option value="${l.level}">${l.level}, ${esc(l.name)}</option>`).join('')}`;
  const row = a => { n += 1; return `<div class="item" style="flex-wrap: wrap"><span><b>${esc(a.area)}</b><div class="small muted">Target ${a.target}</div></span>
    <input type="hidden" name="area:${n}" value="${esc(a.area)}"><select name="lvl:${n}" aria-label="${esc(a.area)} level">${levelOpts}</select>
    <input name="place:${n}" placeholder="Which one (optional)" aria-label="${esc(a.area)} place"><input name="note:${n}" placeholder="Note (optional)" aria-label="${esc(a.area)} note">
    <button type="button" class="ghost sm" data-more="${esc(a.area)}" title="Rate another ${esc(a.area)}">Add another</button></div>`; };
  openDialog('New cleanliness inspection', `<p class="muted">Walk the campus and choose a level for each area you check. Leave the rest at Not checked.
      ${sc.followup_level ? `An area at level ${sc.followup_level} or worse opens one follow-up work order for the walk.` : ''}</p>
    <form id="cl" class="checklist"><div class="grid2"><label>Campus or building<select name="location" required><option value="">Choose</option>${
      sc.locations.map(l => `<option value="${esc(l.id)}" ${l.id === at ? 'selected' : ''}>${esc(short(l.name))}</option>`).join('')}</select></label>
      <label>Date<input type="date" name="day" value="${esc(sc.today)}" max="${esc(sc.today)}" required></label></div>
      ${sc.areas.map(row).join('')}
      <label class="full">Notes on the walk<input name="note"></label>
      <details class="small"><summary>What the five levels mean</summary>${sc.levels.map(l => `<p><b>${l.level}, ${esc(l.name)}.</b> ${esc(l.meaning)}</p>`).join('')}</details>
      <div class="formactions"><button type="button" class="ghost" id="clcancel">Cancel</button><button class="primary">Record inspection</button></div></form>`, dlg => {
    const ref = clientRef();
    dlg.querySelector('#clcancel').addEventListener('click', closeDialog);
    dlg.querySelector('#cl').addEventListener('click', e => { const b = e.target.closest('[data-more]'); if (!b) return;
      const a = sc.areas.find(x => x.area === b.dataset.more), item = b.closest('.item'); item.insertAdjacentHTML('afterend', row(a)); });
    dlg.querySelector('#cl').addEventListener('submit', e => { e.preventDefault();
      const f = formData(e.target), ratings = ratingsFromForm(f);
      if (!ratings.length) return toast('Choose a level for at least one area.', 'bad');
      act('record_cleanliness_inspection', { p_location: f.location, p_ratings: ratings, p_day: f.day || null, p_note: f.note || null, p_client_ref: ref },
        r => `Recorded at level ${fmtLevel(r.average)}, ${r.level_name}.${r.follow_up ? ` Follow-up work ${r.follow_up} is open.` : ''}`); });
  });
}

// ---------- set up: the district's names, areas and targets ----------
function setUp(sc) {
  const rows = [...sc.areas, { area: '', target: 3 }, { area: '', target: 3 }, { area: '', target: 3 }];
  openDialog('Set up cleanliness inspections', `<p class="muted">The five levels are APPA's custodial appearance levels, 1 the cleanest. Rename them to the words your district uses; there are always five.
      Areas are the places a supervisor checks on a walk, each with the level it should meet. Inspections already recorded keep the targets that stood that day.</p>
    <form id="clset"><h3>Level names</h3>${sc.levels.map(l => `<div class="grid2"><label>Level ${l.level}<input name="lname:${l.level}" value="${esc(l.name)}" required></label>
      <label>What it looks like<input name="lmean:${l.level}" value="${esc(l.meaning)}" required></label></div>`).join('')}
      <h3>Areas and targets</h3>${rows.map((a, i) => `<div class="grid2"><label>${a.area ? 'Area' : 'New area'}<input name="aname:${i}" value="${esc(a.area)}" ${a.area ? '' : 'placeholder="Leave blank to skip"'}></label>
      <label>Target level<select name="atarget:${i}">${opts(['1', '2', '3', '4', '5'], String(a.target), x => `${x}, ${levelName(x, sc.levels)}`)}</select></label></div>`).join('')}
      <p class="small muted">Clear an area's name to remove it from new inspections.</p>
      <h3>Rules</h3><div class="grid2"><label>Inspect each campus every (days)<input type="number" name="days" min="1" max="365" value="${esc(sc.interval_days)}" required></label>
      <label>Open follow-up work at<select name="follow"><option value="0" ${sc.followup_level ? '' : 'selected'}>Never</option>${[1, 2, 3, 4, 5].map(x => `<option value="${x}" ${x === sc.followup_level ? 'selected' : ''}>Level ${x} or worse</option>`).join('')}</select></label></div>
      <div class="formactions"><button type="button" class="ghost" id="clsetcancel">Cancel</button><button class="primary">Save</button></div></form>`, dlg => {
    dlg.querySelector('#clsetcancel').addEventListener('click', closeDialog);
    dlg.querySelector('#clset').addEventListener('submit', async e => { e.preventDefault();
      const f = formData(e.target), areas = areasFromForm(f);
      if (!Object.keys(areas).length) return toast('Keep at least one area.', 'bad');
      const want = [['cleanliness_levels', sc.levels.map(l => f['lname:' + l.level].trim()), sc.levels.map(l => l.name)],
        ['cleanliness_level_meanings', sc.levels.map(l => f['lmean:' + l.level].trim()), sc.levels.map(l => l.meaning)],
        ['cleanliness_areas', areas, Object.fromEntries(sc.areas.map(a => [a.area, a.target]))],
        ['cleanliness_inspection_days', Number(f.days), sc.interval_days], ['cleanliness_followup_level', Number(f.follow), sc.followup_level || 0]]
        .filter(([, now, was]) => JSON.stringify(now) !== JSON.stringify(was));
      if (!want.length) { closeDialog(); return toast('Nothing changed.'); }
      try { for (const [key, value] of want.slice(0, -1)) await rpc('set_setting', { p_key: key, p_value: value }); } catch (err) { return toast(err.message, 'bad'); }
      const [key, value] = want[want.length - 1];
      act('set_setting', { p_key: key, p_value: value }, 'Saved');
    });
  });
}

// ---------- the screen ----------
/** The whole screen from one answer of cleanliness_scorecard. */
export function scorecardHtml(sc) {
  const d = sc.district || {}, months = sc.months || [], any = (sc.campuses || []).some(c => c.walks > 0);
  const actions = `${sc.can_setup ? '<button class="ghost" id="clsetup">Set up</button>' : ''}${sc.can_inspect ? '<button class="primary" id="clnew">New inspection</button>' : ''}`;
  return head('Cleanliness', `How clean each campus is, from a supervisor's walk of its areas. Every area gets one of five levels, 1 the cleanest and 5 the worst. ${sc.sample ? SAMPLE : ''}`, actions) +
    kpis([{ label: 'District level', value: d.average == null ? '—' : toRows(esc(fmtLevel(d.average))), sub: d.average == null ? 'No inspections yet' : esc(d.level_name || ''), tone: d.tone || '' },
      { label: 'Campuses inspected', value: toRows(`${num(d.walked || 0)} of ${num(d.campuses || 0)}`), sub: `Since ${esc(day(sc.since))}` },
      { label: 'Areas at target or better', value: d.rated ? toRows(`${num(d.met)} of ${num(d.rated)}`) : '—', sub: 'On each campus’s latest inspection', tone: d.tone || '' },
      { label: 'Due an inspection', value: toRows(num(d.due || 0)), sub: `The district inspects every ${esc(sc.interval_days)} days`, tone: d.due ? 'warn' : 'ok' }]) +
    card('By campus', table(sc.campuses || [], [
      { h: 'Campus', html: c => `<a href="#" data-campus="${esc(c.id)}"><b>${esc(short(c.name))}</b></a>${c.zone ? `<div class="small muted">Zone ${esc(c.zone)}</div>` : ''}` },
      { h: 'Level', html: c => levelCell(c.average, c.level_name, c.tone) },
      { h: 'Since last time', html: c => { const x = change(c); return x ? pill(x.text, x.tone) : ''; } },
      ...months.map(m => ({ h: monthLabel(m), num: true, html: c => { const t = monthRow(c.id, [m], sc.trend || [])[0];
        return t ? `<a href="#" data-campus="${esc(c.id)}" data-month="${esc(m)}" title="${num(t.walks)} inspection${t.walks === 1 ? '' : 's'}">${esc(fmtLevel(t.average))}</a>` : ''; } })),
      { h: 'At target', html: metCell },
      { h: 'Lowest area', html: c => c.worst ? `${esc(c.worst.area)}${c.worst.place ? ` (${esc(c.worst.place)})` : ''}, level ${c.worst.level}` : '' },
      { h: 'Last inspected', html: c => `${c.due ? pill(c.last_day ? 'Due' : 'Never inspected', 'warn') + ' ' : ''}${c.last_day ? `<span class="small">${esc(dueText(c, sc.interval_days))}</span>` : ''}` },
      { h: 'Follow-up', v: c => c.follow_up || '' }],
      { empty: 'No campus has been inspected yet. Choose New inspection after a walk.', search: false })) +
    (any ? `<div class="cols">` + card('By area', table(sc.by_area || [], [
      { h: 'Area', html: a => `<a href="#" data-area="${esc(a.area)}"><b>${esc(a.area)}</b></a>` }, { h: 'Target', k: 'target', num: true },
      { h: 'Level', html: a => levelCell(a.average, levelName(a.average, sc.levels), a.tone) }, { h: 'At target', html: metCell },
      { h: 'Campuses', k: 'campuses', num: true }], { empty: 'No areas rated yet.', search: false })) +
      card('District by month', table((sc.district_trend || []).filter(t => t.average != null), [{ h: 'Month', v: t => new Date(t.month + '-15T12:00:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' }) },
        { h: 'Level', html: t => `<a href="#" data-month="${esc(t.month)}">${levelCell(t.average, levelName(t.average, sc.levels), '')}</a>` },
        { h: 'Campuses inspected', k: 'campuses', num: true }], { empty: 'No inspections in these months.', search: false })) + `</div>` : '') +
    card('The five levels', table(sc.levels || [], [{ h: 'Level', k: 'level', num: true }, { h: 'Name', html: l => `<b>${esc(l.name)}</b>` }, { h: 'What it looks like', k: 'meaning' }], { search: false }) +
      `<p class="muted small">The levels are APPA's five custodial appearance levels, the scale school facility departments use to say how clean a building is. The targets follow the federal Planning Guide for Maintaining School Facilities (NCES 2003-347, chapter 5): level 2 for restrooms, food service and rooms for the youngest children, level 3 elsewhere. A campus's level is the average of the areas rated on its latest inspection. ${sc.can_setup ? 'Change the names, areas and targets in Set up.' : 'The Maintenance director sets the names, areas and targets.'}</p>`);
}

export async function cleanlinessScreen() {
  const sc = await rpc('cleanliness_scorecard', { p_months: 6 });
  main().innerHTML = scorecardHtml(sc);
  bind('#clnew', 'click', () => newInspection(sc));
  bind('#clsetup', 'click', () => setUp(sc));
  const nameOf = id => short((sc.campuses || []).find(c => c.id === id)?.name || '');
  bind('[data-campus]', 'click', (e, a) => showWalks(`${nameOf(a.dataset.campus)}${a.dataset.month ? `, ${monthLabel(a.dataset.month)}` : ''}: cleanliness inspections`,
    { p_location: a.dataset.campus, p_month: a.dataset.month || null }, sc));
  bind('[data-area]', 'click', (e, a) => showWalks(`${a.dataset.area}: cleanliness inspections`, { p_area: a.dataset.area }, sc));
  bind('[data-month]:not([data-campus])', 'click', (e, a) => showWalks(`${monthLabel(a.dataset.month)}: cleanliness inspections`, { p_month: a.dataset.month }, sc));
}
