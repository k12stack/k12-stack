// The assistant bar (docs/design/app.md, Assistant). A person says what they need and it walks them through it.
// What it can do is whatever the stacks registered for this person (my_processes, Core 0211) plus where they can go.
// It asks only for what is missing, shows the stack's own checks as a check card, and submits only on the person's
// yes, through process_step, which runs the stack's own function. This file understands words. Where a small model is
// on the device (gemma.js) it reads what the words could not place: which process a sentence means, and the facts the
// words missed. Words go first and win; what the model adds is kept only where it can be checked (settle), is named on
// the check card, and changes nothing below understand() and extract().
import { rpc, esc, rec } from '../ui.js';
import { canListen, listen, speak, hush, wordsOf } from './voice.js';
import { placesFor, asksToGo, index, search, closest } from './places.js';
import { GEMMA, canRun, onPhone, allowed, load as loadModel, ready, ask, procOf } from './gemma.js';

const low = s => String(s || '').toLowerCase();
const has = (text, phrase) => new RegExp(`(^|[^a-z])${phrase.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}([^a-z]|$)`, 'i').test(text);
const cap = s => s ? s.charAt(0).toUpperCase() + s.slice(1) : s;
const MONTHS = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'], DAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
const iso = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
/** Dates a person names in plain words ("tomorrow", "Friday", "December 18"), soonest first. */
export function datesIn(text, today = new Date()) {
  const out = [], re = /\b(today|tomorrow|sunday|monday|tuesday|wednesday|thursday|friday|saturday|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+\d{1,2}|\d{4}-\d{2}-\d{2})\b/gi;
  for (const m of String(text).matchAll(re)) {
    const t = low(m[1]); let d = new Date(today.getFullYear(), today.getMonth(), today.getDate());
    if (/^\d{4}-/.test(t)) { out.push(t); continue; }
    if (t === 'tomorrow') d.setDate(d.getDate() + 1);
    else if (DAYS.includes(t)) d.setDate(d.getDate() + (((DAYS.indexOf(t) - d.getDay() + 7) % 7) || 7));
    else if (t !== 'today') { d = new Date(today.getFullYear(), MONTHS.indexOf(t.slice(0, 3)), +t.match(/\d+/)[0]); if (d < today && iso(d) !== iso(today)) d.setFullYear(d.getFullYear() + 1); }
    out.push(iso(d));
  }
  return out.sort();
}
// A question whose two choices are yes and no. The labels' own words don't count one by one, because "a sub is needed" shares
// more words with "No sub needed" and means the opposite. Nothing plain said means the question is asked (as Understand.swift).
const yesNo = cs => cs?.length === 2 && cs.some(c => low(c.value) === 'yes') && cs.some(c => low(c.value) === 'no');
/** The choice a person means: its exact label or value, a label that holds their words, or the most words in common. */
export function pick(choices, text) {
  const t = low(text).trim(); if (!t) return null;
  const exact = choices.find(c => low(c.label) === t || low(c.value) === t); if (exact) return exact;
  if (yesNo(choices)) { const said = /^(yes|yep|yeah|sure|s[ií])(?![a-zà-ÿ])/.test(t) ? 'yes' : /^(no|nope|nah)(?![a-z])/.test(t) ? 'no' : ''; return choices.find(c => low(c.value) === said) || null; }
  const words = t.split(/[^a-z0-9]+/).filter(w => w.length > 2);
  const scored = choices.map(c => ({ c, n: words.filter(w => has(c.label, w)).length })).filter(x => x.n > 0).sort((a, b) => b.n - a.n);
  return scored.length && (scored.length === 1 || scored[0].n > scored[1].n) ? scored[0].c : null;
}
/** Which registered process a sentence is about: the one whose own phrases it uses most. */
export function understand(procs, text) {
  const scored = procs.map(p => ({ p, n: (p.say || []).filter(s => has(text, s)).length })).filter(x => x.n > 0).sort((a, b) => b.n - a.n);
  return scored.length ? scored[0].p : null;
}
// "How many" questions (work order 2026-12-10, phase 6): the answer is a number a stack already publishes for this
// person (my_measures, Core 0209), said in words. Nothing is counted here.
const SMALL = new Set(['how', 'many', 'much', 'what', 'whats', 'are', 'the', 'our', 'does', 'have', 'has', 'there', 'for', 'and', 'right', 'now', 'number', 'count', 'any', 'total', 'currently', 'today', 'that', 'need', 'still', 'left', 'did', 'were', 'was', 'this', 'with']);
const stem = w => w.replace(/ies$/, 'y').replace(/s$/, '');
const wordsIn = s => low(s).split(/[^a-z0-9]+/).filter(w => w.length > 2 && !SMALL.has(w)).map(stem);
/** Whether a sentence asks for a number rather than for something to be done. */
export const asksCount = text => /\b(how many|how much|number of|count of|what(?:'s| is| are) (?:my|the|our))\b/i.test(String(text || ''));
/** The published measures a "how many" question is about. A word that is the measure's own (in its label, not in its
 *  group's name) counts most, so "emergency work orders" finds the emergency count among the work order measures.
 *  One when it is clear, up to three when it is a tie. */
export function measuresFor(items, text) {
  if (!asksCount(text)) return [];
  const words = [...new Set(wordsIn(text))];
  const scored = (items || []).map(x => { const lab = wordsIn(x.label), grp = wordsIn(x.group);
    return { x, n: 3 * words.filter(w => lab.includes(w) && !grp.includes(w)).length + words.filter(w => lab.includes(w) || grp.includes(w)).length }; }).filter(s => s.n > 0).sort((a, b) => b.n - a.n);
  return scored.filter(s => s.n === scored[0].n).slice(0, 3).map(s => s.x);
}
// Words that tell the kind of maintenance work, and a kind opening for the ones people feel. A model does this better.
const KINDS = [[/\b(cold|freezing|chilly|hot|warm|stuffy|a\/?c|air|heat|heater|thermostat)\b/i, 'HVAC'], [/leak|toilet|sink|drain|faucet|flood|water/i, 'Plumbing'], [/light|outlet|power|breaker|electric/i, 'Electrical']];
const sorry = t => /\b(cold|freezing|chilly)\b/i.test(t) ? "I'm sorry it's cold in there. " : /\b(hot|warm|stuffy)\b/i.test(t) ? "I'm sorry it's hot in there. " : /leak|flood/i.test(t) ? "I'm sorry about the leak. " : /sick|not feeling/i.test(t) ? "I'm sorry you're not feeling well. " : '';
// "My room" (0770, as Understand.swift). A sentence that points at the person's own room without naming one: "it's cold in my
// room", "in here", or only that they are cold. "The hall outside my room" is somewhere else.
const MINE = /\b(my (class)?room|my class|my office|in here)\b/i, BESIDE = /\b(next to|across from|outside( of)?|near|by|beside|above|below|behind|under|over)\s+my\s+(classroom|room|class|office)\b/i;
const FEELS = /^\s*(it'?s|it is|it feels|i'?m|i am|we'?re|we are)\s+((so|too|really|very|way|getting|still|a bit|a little|kind of|pretty)\s+)*(cold|freezing|chilly|hot|warm|stuffy)(\s+(today|again|right now|now|this morning|this afternoon))?\s*[.!]*\s*$/i;
export const saysMyRoom = text => { const t = String(text || '').replace(/[\u2018\u2019]/g, "'"); return (MINE.test(t) && !BESIDE.test(t)) || FEELS.test(t); };
/** Puts the person's own room in, where a request still needs one. flow.own: their rooms, as the stack answered. Several leave the
 *  question open with those to pick from, and a campus they named that holds none of them leaves it open too. */
export function settleRoom(flow) {
  if (flow.facts.room || !flow.own.length) return;
  const at = flow.facts.location_key, fit = flow.own.filter(r => !at || !r.location_key || r.location_key === at), places = [...new Set(fit.map(r => r.location_key))];
  flow.choices.room = fit.length > 1 ? fit : [];
  if (fit.length === 1) { flow.facts.room = fit[0].value; flow.mine = true; }
  if (!at && places.length === 1 && places[0]) { flow.facts.location_key = places[0]; flow.onFile = true; }
}
// "Room 204" and "rm B" are rooms; the "room" in "my room is cold" is not, and "in my room by the kitchen" is their room
const PLACES = "gym|cafeteria|library|front office|main office|restroom|bathroom|hallway|kitchen|auditorium|playground|parking lot|lobby|stairwell|computer lab|science lab|band hall|locker room|weight room|workroom|boiler room|(?:nurse'?s?'?|teachers?'?|staff) (?:office|lounge|room)", IN_MINE = /(^|\b(in|inside|of)\s+)my\s+(classroom|room|office)\b/i;
const roomIn = s => { const t = s.replace(/\u2019/g, "'"), mine = IN_MINE.test(t); for (const m of t.matchAll(new RegExp(`\\b(?:${PLACES}|(?:room|rm\\.?)\\s*([\\w-]+))\\b`, 'gi'))) if (m[1] ?  /\d/.test(m[1]) || /^[a-hj-z]$/i.test(m[1]) : !mine) return m[0]; return ''; };
/** The campuses a sentence names: one when it is clear, several when it could be more than one. "The middle of the hall" and "too
 *  high" name no campus; "the middle school" does. The same as campusesNamed in Understand.swift. */
export function campusesIn(text, campuses) {
  const scored = (campuses || []).map(c => { const label = low(c.label).replace(/\s*\((demo|synthetic)\)$/, '');
    const n = label.split(/[^a-z0-9]+/).filter(w => w.length > 3 && w !== 'school' && w !== 'campus' && (/^(middle|high|central|technology|main|junior|senior)$/.test(w) ? new RegExp(`\\b${w}\\s+(school|campus)\\b`, 'i').test(text) : has(text, w))).length;
    return { c, n: has(text, label) ? n + 10 : n }; }).filter(x => x.n > 0);
  const most = Math.max(0, ...scored.map(x => x.n)); return scored.filter(x => x.n === most).map(x => x.c);
}
/** The facts already in what the person said, for the facts this process asks for. */
export function extract(proc, text, choices, today = new Date()) {
  const f = {}, keys = new Set(proc.facts.map(x => x.key)), t = String(text);
  for (const x of proc.facts) {
    if (x.key === 'location_key' && keys.has('room')) { const at = campusesIn(t, choices.location_key); if (at.length === 1) f.location_key = at[0].value; }
    else if (x.kind === 'choice' && choices[x.key]?.length) { const hit = choices[x.key].filter(c => has(t, low(c.label)) || !yesNo(choices[x.key]) && low(c.label).split(/\s+/).filter(w => w.length > 3).some(w => has(t, w)));
      if (hit.length === 1) f[x.key] = hit[0].value; }
    if (x.kind === 'number') { const m = t.match(/\$\s*([\d,]+(?:\.\d+)?)|([\d,]+(?:\.\d+)?)\s*(?:dollars|bucks)/i); if (m) f[x.key] = (m[1] || m[2]).replace(/,/g, ''); }
  }
  if (keys.has('starts')) { const ds = datesIn(t, today); if (ds.length) { f.starts = ds[0]; if (ds.length > 1) f.ends = ds[ds.length - 1]; } }
  if (keys.has('room')) { const r = roomIn(t); if (r) f.room = r; }
  if (keys.has('category')) { const k = KINDS.find(([re]) => re.test(t)); if (k && choices.category?.some(c => c.value === k[1])) f.category = k[1]; }
  if (keys.has('leave_type') && !f.leave_type) { const c = pick(choices.leave_type || [], (t.match(/sick|vacation|personal|jury|bereavement/i) || [''])[0]); if (c) f.leave_type = c.value; }
  if (keys.has('title')) {
    const said = t.replace(/^\s*(please\s+)?(i\s+)?(need|want|would like)\s+(to\s+)?(order|buy|purchase|get|request|submit|put in|report)?\s*(a\s+work\s?order\s*(for|to|that|about)?)?\s*/i, '').replace(/[.!?]+$/, '').trim();
    f.title = /\b(cold|freezing|chilly)\b/i.test(t) ? 'Room is too cold' : /\b(hot|warm|stuffy)\b/i.test(t) && keys.has('room') ? 'Room is too hot' : cap(said) || undefined;
  }
  return Object.fromEntries(Object.entries(f).filter(([, v]) => v != null && v !== ''));
}
/** What a model read out of a sentence, kept only where it can be checked. A choice must be one the stack offers; a
 *  number or a room must be in what the person said. A date and the title never come from a model: dates are worked
 *  out from the calendar, and the title is the person's own words. */
export function settle(proc, args, text, choices = {}) {
  const f = {}, t = low(text), nums = (t.replace(/,/g, '').match(/\d+(?:\.\d+)?/g) || []).map(Number);
  for (const x of proc.facts) {
    const v = args?.[x.key] == null ? '' : String(args[x.key]).trim(); if (!v || x.kind === 'date' || x.key === 'title') continue;
    if (x.kind === 'choice') { const c = pick(choices[x.key] || [], v); if (c) f[x.key] = c.value; }
    else if (x.kind === 'number') { const n = Number(v.replace(/[$,]/g, '')); if (Number.isFinite(n) && nums.includes(n)) f[x.key] = String(n); }
    else if (v.length <= 80 && t.includes(low(v))) f[x.key] = v;
  }
  return f;
}

const MIC = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0"/><path d="M12 18v3"/></svg>';
const SCAN = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3"/><path d="M7 12h10"/></svg>';
/** Mount the bar. ctx: { go: [{label, words, run}] places this person can go, reload() after something was sent,
 *  voice: true only in the demo district (voice.js says why), model() after the model arrived on this device }. */
export function mountAssistant(root, ctx) {
  let procs = null, flow = null, spoken = false, agreed = false, stop = null, offered = false, gave = false;
  const mic = !!ctx.voice && canListen();
  root.innerHTML = `<div class="me-reply" id="asst-reply" aria-live="polite" hidden></div>
    <div class="me-find" id="asst-find" role="listbox" aria-label="Matches" hidden></div>
    <form class="me-ask" id="asst-form" role="search">${ctx.scan ? `<button type="button" class="ghost me-scan" id="scandoc" aria-label="Scan a document" title="Scan a document">${SCAN}<span>Scan a document</span></button>` : ''}<label class="sr" for="asst-in">Ask or say what you need</label>
      <input id="asst-in" type="text" autocomplete="off" placeholder="Say what you need" role="combobox" aria-autocomplete="list" aria-expanded="false" aria-controls="asst-find">${mic ? `<button type="button" class="ghost me-mic" id="asst-mic" aria-label="Speak" aria-pressed="false" title="Speak">${MIC}</button>` : ''}<button type="submit" class="primary">Ask</button></form>
    <div class="me-chips" id="asst-chips" role="group" aria-label="Quick requests" hidden></div>`;
  const out = root.querySelector('#asst-reply'), input = root.querySelector('#asst-in');
  const show = (said, html, aloud) => { out.hidden = false; out.innerHTML = `${said ? `<div class="small muted">You: ${esc(said)}</div>` : ''}<div class="me-said">${html}</div>`;
    out.querySelectorAll('[data-say]').forEach(b => b.addEventListener('click', () => handle(b.dataset.say)));
    out.querySelector('#asst-send')?.addEventListener('click', send);
    out.querySelector('#asst-mic-ok')?.addEventListener('click', () => { agreed = true; out.hidden = true; hear(); });
    out.querySelector('#asst-gemma-get')?.addEventListener('click', get);
    if (spoken) speak(aloud || wordsOf(out.querySelector('.me-said'))); };
  const fact = k => flow.proc.facts.find(x => x.key === k);
  const buttons = list => `<div class="me-picks">${list.slice(0, 8).map(c => `<button type="button" class="ghost sm" data-say="${esc(c.label)}">${esc(c.label)}</button>`).join('')}</div>`;

  async function load() { if (procs) return; try { procs = await ctx.procs(); } catch { /* asked again next time */ } }
  // The model on this device, for one sentence. It is asked only when it is already on the phone, and only when the
  // district's own check allows it (ai_check logs every answer). It never downloads here: that takes a press (get).
  async function model(list, t, choices) {
    if (gave || !(ready() || (await canRun() && await onPhone())) || !(await allowed())) return null;
    try { if (!ready()) { show(t, 'One moment. I am reading that on this device.'); await loadModel(); }
      const r = await ask(list, t, choices); return r && procOf(list, r.name) ? r : null; } catch { gave = true; return null; }
  }
  // The offer to put the model on this device: once a visit, only where it can run and the district allows it
  async function offer() {
    if (offered || !procs?.length) return ''; offered = true;
    if (!(await canRun()) || await onPhone() || !(await allowed('download'))) return '';
    return `<p class="small">I can understand more of what you say with a small model that runs on this device. It is a one-time download of about ${GEMMA.megabytes} MB, so Wi-Fi is best. What you say stays on this device. The model is Gemma, from Google, under the <a href="${GEMMA.terms}" target="_blank" rel="noopener">Gemma terms of use</a>.</p>
      <div class="me-cardact"><button type="button" class="ghost" id="asst-gemma-get">Download the model</button></div>`;
  }
  async function get() {
    spoken = false; show(null, 'Downloading the model. Keep this page open. <span id="asst-gemma-pct">0%</span>');
    let at = 0;
    try { await loadModel(p => { const el = out.querySelector('#asst-gemma-pct'); if (el && p >= at + 10) { at = p - p % 10; el.textContent = `${at}%`; } });
      show(null, 'The model is on this device now. Say what you need.'); ctx.model?.(); }
    catch { gave = true; show(null, 'The model did not load on this device. I will keep working without it.'); }
  }
  // The rooms the district has for this person, from the stack itself. None when it doesn't say, and then they are asked
  async function myRooms(proc) {
    if (!proc.facts.some(x => x.key === 'room' && x.mine)) return [];
    try { return (await rpc('process_step', { p_key: proc.key, p_op: 'choices', p_args: { fact: 'room' } })).answer || []; } catch { return []; }
  }
  // Their own room, where the sentence points at it, and their own campus, where it names none ("a leak in the library ceiling").
  // The question before it is sent names the campus. Someone assigned to several campuses is asked (0770)
  async function ownPlace(f, text) {
    if (!f.proc.facts.some(x => x.key === 'room')) return;
    const mine = saysMyRoom(text); if (mine && !f.facts.room && !f.own.length) f.own = await myRooms(f.proc);
    settleRoom(f);
    if (!f.facts.location_key && !campusesIn(text, f.choices.location_key).length) { const c = (f.choices.location_key || []).filter(c => c.mine); if (c.length === 1) { f.facts.location_key = c[0].value; f.onFile = true; } }
  }
  async function start(proc, text, guess) {
    const choices = {};
    for (const x of proc.facts.filter(x => x.kind === 'choice')) {
      try { choices[x.key] = (await rpc('process_step', { p_key: proc.key, p_op: 'choices', p_args: { fact: x.key } })).answer || []; } catch { choices[x.key] = []; } }
    const facts = extract(proc, text, choices);
    const f = { proc, facts, choices, own: [], mine: false }; await ownPlace(f, text);
    // What the words missed, the model may have read: asked only when something needed is still open
    const open = proc.facts.some(x => !x.optional && !facts[x.key] && x.kind !== 'date' && x.key !== 'title');
    const more = settle(proc, guess?.args || (open ? (await model([proc], text, choices))?.args : null), text, choices);
    flow = { proc, said: text, choices, facts: { ...more, ...facts }, guessed: Object.keys(more).filter(k => !(k in facts)), asking: null, own: f.own, mine: f.mine, onFile: !!f.onFile,
      lead: guess ? `I think this is what you need: ${low(proc.title)}.` : `${sorry(text)}I can help with that: ${low(proc.title)}.` };
    flow.short = guess ? flow.lead : sorry(text).trim();   // what goes before the stack's own question
    // One choice only (a person with one department) needs no question
    for (const [k, list] of Object.entries(choices)) if (list.length === 1 && !flow.facts[k] && !fact(k).optional) flow.facts[k] = list[0].value;
    await next(text);
  }
  async function next(said) {
    const lead = flow.lead ? flow.lead + ' ' : ''; flow.lead = '';
    settleRoom(flow);   // the campus they just named may settle which of their rooms it is
    const need = flow.proc.facts.find(x => !x.optional && !flow.facts[x.key]);
    if (need) { flow.asking = need.key; const list = flow.choices[need.key] || []; return show(said, `${esc(lead + need.ask)}${need.kind === 'choice' || list.length ? buttons(list) : ''}`); }
    let p; try { p = (await rpc('process_step', { p_key: flow.proc.key, p_op: 'preview', p_args: { facts: flow.facts, ...(flow.mine ? { mine: true } : {}) } })).answer; } catch (e) { return show(said, esc(e.message)); }
    const miss = (p?.missing || []).filter(k => fact(k) && !fact(k).optional);
    if (miss.length) { flow.facts = { ...p.facts }; flow.asking = miss[0];
      return show(said, `${esc(lead + fact(miss[0]).ask)}${fact(miss[0]).kind === 'choice' ? buttons(flow.choices[miss[0]] || []) : ''}`); }
    flow.facts = p.facts || flow.facts; flow.asking = null; flow.ready = p.review?.rec?.tone !== 'bad';
    const label = k => { const x = fact(k), v = flow.facts[k]; return x ? [x.label, (flow.choices[k] || []).find(c => c.value === v)?.label ?? v] : null; };
    const facts = Object.keys(flow.facts).map(label).filter(Boolean);
    const read = (flow.guessed || []).filter(k => flow.facts[k] != null && fact(k)).map(k => low(fact(k).label));
    // The stack's own one question ("Would you like me to put in a work order for your room 204?"), where it has one. That is
    // all that is said aloud: the rest is on the card
    const ask = flow.ready && p.ask ? `${lead && flow.short ? flow.short + ' ' : ''}${p.ask}` : '';
    show(said, `${esc(ask || `${lead}Here is what I have. Check it, then send it.`)}
      <dl class="facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>`).join('')}</dl>
      ${read.length ? `<p class="small">The model on this device filled in ${esc(read.join(', '))} from what you said. Check ${read.length > 1 ? 'them' : 'it'}.</p>` : ''}
      <div class="runchecks">${p.review?.rec ? rec(p.review.rec, 'Before you send') : ''}</div>
      <div class="me-cardact">${flow.ready ? '<button type="button" class="primary" id="asst-send">Send it</button>' : ''}
        <button type="button" class="ghost" data-say="change">Change something</button><button type="button" class="ghost" data-say="cancel">Cancel</button></div>
      <p class="small muted">${flow.ready ? 'Nothing is sent until you press Send it or say yes.' : 'It cannot be sent as it is. Change what stopped it, or cancel.'}</p>`, ask);
  }
  async function send() {
    if (!flow?.ready) return;
    let r; try { r = await rpc('process_step', { p_key: flow.proc.key, p_op: 'submit', p_args: { facts: flow.facts, said: flow.said } }); } catch (e) { return show(null, esc(e.message)); }
    const title = flow.proc.title, app = flow.proc.app;
    if (r && r.allowed === false && !r.id) return show(null, `It was not sent. ${esc(r.reason || r.note || '')}`);
    flow = null;
    show(null, `Done. ${esc(title)}: ${esc(r?.id ? String(r.id).slice(0, 12) : 'sent')}${r?.status ? ', ' + esc(low(r.status)) : ''}.${r?.note ? ' ' + esc(r.note) : ''} <a href="/#/${esc(app)}">Open ${esc(title.toLowerCase())} in its stack</a>`);
    ctx.reload?.();
  }
  // A count question is answered from the person's own measures, in words; the number opens its records
  async function count(t) {
    let m; try { m = await rpc('my_measures'); } catch { return false; }
    const hits = measuresFor(m?.items, t); if (!hits.length) return false;
    show(t, `From your dashboard${hits.length > 1 ? ', the closest ones' : ''}:
      <dl class="facts">${hits.map(x => `<div><dt>${esc(x.label)}</dt><dd>${esc(x.value)}</dd></div>`).join('')}</dl>
      <p class="small">${hits.map(x => x.link ? `<a href="/${esc(x.link)}">Open ${esc(low(x.label))}</a>` : '').filter(Boolean).join(' · ')}</p>`);
    return true;
  }
  async function handle(text) {
    const t = String(text || '').trim(); if (!t) return;
    input.value = ''; shut(); hush();
    show(t, '<span role="status">One moment…</span>'); busy(true);
    try { await answer(t); } catch (e) { show(t, `${esc(e.message)} <button type="button" class="ghost sm" data-say="${esc(t)}">Try again</button>`); } finally { busy(false); }
  }
  const busy = on => { const b = root.querySelector('#asst-form [type=submit]'); b.disabled = on; b.textContent = on ? 'Asking…' : 'Ask'; };
  // Screens by name ("open work orders"): one that fits opens, several are offered
  const goes = (t, list) => { if (list.length > 1) return show(t, `Which one?<div class="me-picks">${list.map(p => `<a class="btn ghost sm" href="/${esc(p.link)}">${esc(p.label)}</a>`).join('')}</div>`), true;
    if (!list.length) return false; show(t, `Opening ${esc(list[0].label)}.`); ctx.open(list[0].link); return true; };
  async function answer(t) {
    const may = !flow && await screens();
    if (!flow && asksToGo(t) && goes(t, placesFor(ctx.stacks?.() || [], t, may))) return;
    await load();
    if (flow) {
      if (/^(cancel|never ?mind|stop|forget it)\b/i.test(t)) { flow = null; return show(t, 'Okay, I dropped that. Nothing was sent.'); }
      // The request has been shown, and read aloud when it was spoken. A yes then sends it, typed or spoken, as Siri does
      // (owner decision, 2026-12-13). A request a check has stopped is not sent on any yes
      // A yes with a second thought in it ("okay but change the room") is not a yes
      if (/^(yes|yep|yeah|send|submit|ok|okay|go ahead)\b/i.test(t) && !flow.asking) return !flow.ready ? show(t, 'It cannot be sent as it is. Change what stopped it, or cancel.')
        : /\b(no|not|don'?t|change|edit|wait|cancel|but|except|instead)\b/i.test(t) ? show(t, 'Nothing was sent. Say yes to send it, change to change something, or cancel.') : send();
      if (/^(change|edit|no)\b/i.test(t) && !flow.asking) { flow.asking = '?'; return show(t, `What should I change?${buttons(flow.proc.facts.map(x => ({ label: x.label })))}`); }
      if (flow.asking === '?') { const x = flow.proc.facts.find(x => low(x.label) === low(t)) || flow.proc.facts.find(x => has(low(x.label), low(t)));
        if (!x) return show(t, `Which one?${buttons(flow.proc.facts.map(x => ({ label: x.label })))}`);
        delete flow.facts[x.key]; if (['room', 'location_key'].includes(x.key)) flow.mine = false; flow.guessed = (flow.guessed || []).filter(k => k !== x.key); flow.asking = x.key; return show(t, `${esc(x.ask)}${flow.choices[x.key]?.length ? buttons(flow.choices[x.key]) : ''}`); }
      if (flow.asking) { const x = fact(flow.asking); let v = t;
        if (x.kind === 'choice') { const c = pick(flow.choices[x.key] || [], t); if (!c) return show(t, `I did not find that one. ${esc(x.ask)}${buttons(flow.choices[x.key] || [])}`); v = c.value; }
        if (x.kind === 'number') { const m = t.replace(/,/g, '').match(/\d+(\.\d+)?/); if (!m) return show(t, `I need a number. ${esc(x.ask)}`); v = m[0]; }
        if (x.kind === 'date') { const ds = datesIn(t); if (!ds.length) return show(t, 'I did not catch a date. Try "Friday", "tomorrow" or "December 18".'); v = ds[0]; if (x.key === 'starts' && ds.length > 1) flow.facts.ends = ds[ds.length - 1]; }
        // A campus they name always wins over the one on file. One that could be several is asked
        const at = x.key === 'location_key' || !fact('room') ? [] : campusesIn(t, flow.choices.location_key);
        if (at.length === 1) flow.facts.location_key = at[0].value; else if (at.length && flow.onFile) delete flow.facts.location_key;
        if (x.key === 'location_key' || at.length) flow.onFile = false;
        if (x.key === 'room') { let c = pick(flow.choices.room || [], t); if (at.length) { if (c?.location_key !== flow.facts.location_key) c = null; v = roomIn(t) || v; } flow.mine = !!c; if (c) v = c.value;
          else if (saysMyRoom(t)) { flow.own = await myRooms(flow.proc); settleRoom(flow); return flow.facts.room || flow.choices.room?.length ? next(t) : show(t, `I don't have a room on file for you there. ${esc(x.ask)}`); } }
        // A fuller answer may carry other facts too ("Riverbend, room 204")
        const more = extract(flow.proc, t, flow.choices); delete more.title; flow.facts = { ...more, ...flow.facts, [x.key]: v };
        await ownPlace(flow, t); return next(t); }
    }
    if (!flow && asksCount(t) && await count(t)) return;
    const proc = understand(procs || [], t); if (proc) return start(proc, t);
    const place = (ctx.go || []).find(g => g.words.some(w => has(t, w))); if (place) { const msg = await place.run(t); return show(t, esc(msg || `Opened ${place.label}.`)); }
    if (goes(t, placesFor(ctx.stacks?.() || [], t, may))) return;
    // The words did not place it. The model on this device may: its answer is a guess, said as one, and checked like any other
    const guess = procs?.length ? await model(procs, t) : null; if (guess) return start(procOf(procs, guess.name), t, guess);
    const all = await finds(), hits = search(all, t, 3), near = hits.length ? hits : closest(all, t);
    show(t, `${hits.length ? 'Is it one of these?' : "I couldn't find that one. These are the closest:"}<div class="me-picks">${near.map(e => `<button type="button" class="ghost sm" data-find="${esc(e.id)}">${esc(e.name)}</button>`).join('')}</div>${await offer()}`);
    out.querySelectorAll('[data-find]').forEach(b => b.addEventListener('click', () => take(near.find(e => e.id === b.dataset.find))));
  }
  // ---------- found as they type (places.js): what this person may ask for and the screens the server says they have ----------
  const list = root.querySelector('#asst-find'), chips = root.querySelector('#asst-chips');
  let hits = [], on = -1;
  const screens = async () => { const a = await ctx.areas?.().catch(() => null); return a ? new Set(a.flatMap(x => (x.screens || []).map(s => `${s.stack}/${s.screen}`))) : null; };
  async function finds() { await load(); const a = await ctx.areas?.().catch(() => null); return index({ asks: ctx.asks?.(procs || []) || [], goes: ctx.places || [], areas: a || [] }); }
  const shut = () => { list.hidden = true; hits = []; on = -1; input.setAttribute('aria-expanded', 'false'); input.removeAttribute('aria-activedescendant'); };
  const take = e => { if (!e) return; shut(); input.value = ''; out.hidden = true; if (e.link) ctx.open(e.link); else ctx.run(e.id); };
  async function seek() {
    const t = input.value; if (flow || t.trim().length < 2) return shut();
    const all = await finds(); if (input.value !== t || flow) return;
    hits = search(all, t); const none = !hits.length && t.trim().length > 3; if (none) hits = closest(all, t);
    if (!hits.length) return shut();
    on = -1; input.removeAttribute('aria-activedescendant'); list.hidden = false; input.setAttribute('aria-expanded', 'true');
    list.innerHTML = `${none ? '<p class="small muted" role="presentation">Nothing by that name. The closest:</p>' : ''}${hits.map((e, i) => `<div role="option" id="asst-o${i}" aria-selected="false" data-i="${i}"><b>${esc(e.name)}</b><span>${esc(e.hint)}</span></div>`).join('')}`;
  }
  const mark = i => { on = i; list.querySelectorAll('[role=option]').forEach((o, n) => o.setAttribute('aria-selected', String(n === i))); if (i < 0) input.removeAttribute('aria-activedescendant'); else { input.setAttribute('aria-activedescendant', `asst-o${i}`); list.querySelector(`#asst-o${i}`)?.scrollIntoView?.({ block: 'nearest' }); } };
  input.addEventListener('input', seek);
  input.addEventListener('keydown', e => { if (list.hidden) return;
    if (e.key === 'ArrowDown') { e.preventDefault(); mark((on + 1) % hits.length); } else if (e.key === 'ArrowUp') { e.preventDefault(); mark(on <= 0 ? hits.length - 1 : on - 1); }
    else if (e.key === 'Escape') { e.preventDefault(); shut(); } else if (e.key === 'Enter' && on >= 0) { e.preventDefault(); take(hits[on]); } });
  list.addEventListener('pointerdown', e => e.preventDefault());   // the field keeps the cursor, so the list is still there for the click
  list.addEventListener('click', e => take(hits[e.target.closest('[data-i]')?.dataset.i]));
  // The chips show under the field once it is in use on a phone, and always at a desk (me.css)
  const away = () => { shut(); root.classList.remove('on'); };
  // Only the field opens them: a press on the microphone or Scan must not move the bar out from under the finger
  input.addEventListener('focus', () => root.classList.add('on'));
  root.addEventListener('focusout', e => { if (e.relatedTarget && !root.contains(e.relatedTarget)) away(); });
  document.addEventListener('pointerdown', e => { if (!root.contains(e.target)) away(); });
  // The quick requests under the field. The server's list decides which there are
  load().then(() => { const l = (ctx.asks?.(procs || []) || []).slice(0, 4); if (!l.length) return; chips.hidden = false;
    chips.innerHTML = l.map(a => `<button type="button" class="chip" data-do="${esc(a.do)}">${esc(a.chip || a.name)}</button>`).join('');
    chips.querySelectorAll('[data-do]').forEach(b => b.addEventListener('click', () => { shut(); ctx.run(b.dataset.do); })); });
  // The microphone: the words land in the field as they are heard, then are asked exactly as if typed
  const micBtn = root.querySelector('#asst-mic');
  const listening = on => { micBtn.setAttribute('aria-pressed', String(on)); micBtn.classList.toggle('on', on); input.placeholder = on ? 'Listening' : 'Say what you need'; };
  function hear() {
    hush(); listening(true);
    stop = listen({ text: words => { input.value = words; },
      end: (why, words) => { stop = null; listening(false);
        if (why === 'heard' && words) { spoken = true; return handle(words); }
        spoken = false;
        show(null, why === 'blocked' ? 'The microphone is turned off for this page. Allow it in your browser, or type what you need.'
          : why === 'silence' ? 'I did not hear anything. Press the microphone and try again, or type what you need.' : 'The microphone did not work this time. Type what you need.'); } });
  }
  micBtn?.addEventListener('click', () => {
    if (stop) return stop();
    if (agreed) return hear();
    spoken = false;
    show(null, `Before you speak: in this demo your browser turns speech into text, and it may send the sound to the browser's maker. The demo district is made up. Do not say anything real about a person.
      <div class="me-cardact"><button type="button" class="primary" id="asst-mic-ok">Turn on the microphone</button></div>
      <p class="small muted">Nothing is recorded or kept by K12 Stack. A spoken question gets a spoken reply. A request is read back first, and sent only when you press Send it or say yes.</p>`);
  });
  root.querySelector('#scandoc')?.addEventListener('click', ctx.scan);
  root.querySelector('#asst-form').addEventListener('submit', e => { e.preventDefault(); spoken = false; handle(input.value); });
  return { handle };
}
