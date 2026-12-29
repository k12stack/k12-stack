// Where a sentence like "open work orders" goes: every screen of the stacks this person works in, by the names on the menus.
// It only finds an address. The screen itself asks the server who may see what. Tested in app/tests/places.test.mjs.
import { MENUS, STACK_NAMES } from '../stacks.js';

const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-'), low = s => String(s || '').toLowerCase();
const GO = /^\s*(?:please\s+|can you\s+|could you\s+|i (?:want|need) to\s+)*(open|go to|take me to|show(?: me)?|bring up|pull up|see|view|look at|find|where (?:is|are)|check)\b\s*/i;
const SMALL = new Set(['the', 'a', 'an', 'my', 'our', 'all', 'to', 'of', 'and', 'in', 'for', 'on', 'screen', 'page', 'stack', 'list', 'please', 'any', 'are', 'is']);
const stem = w => w.replace(/ies$/, 'y').replace(/(ss)$/, '$1').replace(/([^s])s$/, '$1');
const words = s => low(s).split(/[^a-z0-9]+/).filter(w => w && !SMALL.has(w)).map(stem);
/** Whether a sentence starts by asking to be taken somewhere */
export const asksToGo = t => GO.test(String(t || ''));
/** The places a sentence names, best first. ids: the stacks this person works in. may: the screens the server says they have
 *  ("stack/Screen"); left out, every screen of those stacks. [] when nothing fits. */
export function placesFor(ids, text, may = null) {
  const said = [...new Set(words(String(text || '').replace(GO, '')))]; if (!said.length) return [];
  const all = ids.flatMap(id => { const stack = STACK_NAMES[id]?.replace(/ Stack$/, ''); return !stack ? [] : [{ label: stack, link: `#/${id}`, own: words(stack), stack: [] },
    ...(MENUS[id] || []).filter(v => !['Settings', 'Import'].includes(v) && (!may || may.has(`${id}/${v}`))).map(v => ({ label: `${v}, in ${stack}`, link: `#/${id}/${slug(v)}`, own: words(v), stack: words(stack) }))]; });
  const scored = all.map((p, i) => { const own = said.filter(w => p.own.includes(w)).length, near = said.filter(w => !p.own.includes(w) && p.stack.includes(w)).length;
    return { p, i, own, n: own && own + near === said.length ? 10 + 4 * own / p.own.length + near : own && said.length > 2 ? own + own / p.own.length : 0 }; }).filter(x => x.n > 0).sort((a, b) => b.n - a.n || a.i - b.i);
  const best = scored[0]; if (!best) return [];
  return scored.filter(x => best.n < 10 ? x.own >= Math.max(2, best.own) : x.n >= 10 && best.n - x.n < 2).slice(0, 4).map(x => x.p);
}

// ---------- Instant search on the ask bar (Dec 24): what a person can ask for and every screen they have, found as they type,
// by the words people really use. It searches only the lists it is given: the server's own list of this person's screens
// (my_app_areas) and requests (my_processes), so a word never leads to a screen that is closed to them.
const SAY = [   // everyday words, and what they mean: ask:<a request>, go:<a place on this page>, or stack/Screen
  ['pay stub|pay stubs|paystub|paycheck|payslip|payday|paid|salary|wages|w2|w-2|direct deposit|pay', 'go:pay', 'campus/My day'],
  ['sick|sick day|sick days|leave|leave balance|pto|vacation|day off|time off|personal day|absence|out tomorrow|bereavement|jury duty', 'ask:people.absence', 'go:pay', 'campus/Absences'],
  ['sub|subs|substitute|substitutes|coverage', 'ask:people.absence', 'campus/Subs', 'campus/Sub jobs', 'hr/Substitutes'],
  ['work order|work orders|repair|repairs|fix|broken|leak|maintenance|lights|air conditioning|ac|heat|hot|cold|door|toilet|custodian', 'ask:facilities.request', 'work_orders/Work orders', 'campus/My requests'],
  ['ticket|tickets|help desk|helpdesk|it|computer|laptop|chromebook|printer|projector|wifi|wi-fi|internet|password|tech|technology', 'ask:technology.request', 'campus/My tickets', 'technology/Tickets'],
  ['bus|buses|trip|trips|field trip|charter|transportation|driver', 'ask:transportation.trip', 'transportation/Trips', 'transportation/My bus'],
  ['appraisal|appraisals|evaluation|t-tess|ttess|observation|walkthrough|coaching|growth|goals', 'elevate/My appraisal', 'elevate/Growth plan', 'elevate/Visits', 'elevate/Overview'],
  ['buy|order|purchase|requisition|supplies|po', 'ask:procurement.requisition', 'business_office/Requisitions', 'technology/Purchasing'],
  ['clock in|clock out|time clock|timesheet|timesheets|hours|overtime|comp time|extra duty', 'campus/My HR', 'hr/My HR', 'go:pay'],
  ['attendance|roll|absent|tardy', 'student_records/Attendance'],
  ['grades|gradebook|grading', 'learning/Gradebook', 'learning/Grade work'],
  ['class|classes|roster|lesson', 'learning/My classes', 'learning/Course pages'],
  ['phone number|email address|staff list|coworker|who is|directory|extension', 'campus/Directory'],
  ['training|professional development|pd|course|certificate|session|workshop|transcript|credit hours', 'campus/Training', 'campus/My courses'],
  ['insurance|benefits|health plan|enrollment', 'campus/My benefits'],
  ['policy|policies|handbook|rules', 'campus/District policies'],
  ['form|forms|paperwork', 'campus/Forms'], ['how do i|guide|guides|help', 'campus/How-to guides'],
  ['my request|my requests|status|where is my|waiting', 'go:requests', 'campus/My requests'],
  ['to do|to-do|todo|today|tasks|due', 'go:today'], ['numbers|dashboard|measures|goals', 'go:numbers'],
  ['job|jobs|apply|transfer|opening', 'hr/Jobs', 'campus/My job'], ['safety|unsafe|hazard', 'safety/Report a problem'], ['tools|apps|other systems|links|all tools', 'go:tools'],
];
/** Everything this person can find. asks: [{ do, name, words }] what they may ask for; goes: places on this page; areas: my_app_areas(). */
export function index({ asks = [], goes = [], areas = [] }) {
  const out = [], seen = new Set(), put = e => { if (!seen.has(e.id)) { seen.add(e.id); out.push(e); } };
  for (const a of asks) put({ id: a.do, name: a.name, hint: 'Ask for it', words: a.words || [] });
  for (const g of goes) put({ id: g.do, name: g.name, hint: g.hint || 'On this page', words: g.words || [] });
  for (const a of areas) for (const s of a.screens || []) put({ id: `${s.stack}/${s.screen}`, name: s.title || s.screen, hint: a.area, link: `#/${s.stack}/${slug(s.screen)}`, words: [a.area] });
  return out;
}
const meant = said => SAY.map(([w, ...to]) => ({ to, n: Math.max(0, ...w.split('|').map(x => x === said ? 100 : said.length > 1 && (` ${said} `).includes(` ${x} `) ? 60 + x.length : said.length > 2 && x.startsWith(said) ? 40 : 0)) })).filter(x => x.n);
/** The best matches for what is in the box so far, at most `most`. [] when nothing fits. */
export function search(all, text, most = 6) {
  const said = low(text).replace(GO, '').replace(/[^a-z0-9 -]+/g, ' ').replace(/\s+/g, ' ').trim(); if (said.length < 2) return [];
  const by = new Map(all.map(e => [e.id, e])), score = new Map(), add = (e, n) => { if (e && n > (score.get(e) || 0)) score.set(e, n); };
  for (const { to, n } of meant(said)) to.forEach((id, i) => add(by.get(id), n - i));
  const parts = said.split(' ').filter(w => !SMALL.has(w));
  for (const e of all) { const name = low(e.name), own = name.split(/[^a-z0-9]+/).filter(Boolean), more = low(e.words.join(' ')).split(/[^a-z0-9]+/).filter(Boolean);
    if (name === said) add(e, 110); else if (name.startsWith(said)) add(e, 90); else if (said.length > 2 && name.includes(said)) add(e, 70);
    else if (parts.length) { const hit = parts.filter(p => own.some(w => w.startsWith(p) || stem(w) === stem(p))).length, near = parts.filter(p => p.length > 2 && more.some(w => w.startsWith(p))).length;
      if (hit === parts.length) add(e, 60); else if (hit && hit + near === parts.length) add(e, 55); else if (near === parts.length) add(e, 30); } }
  return [...score].sort((a, b) => b[1] - a[1] || all.indexOf(a[0]) - all.indexOf(b[0])).slice(0, most).map(x => x[0]);
}
/** When nothing fits: the two or three things closest to it, by the letters they share, then what people ask for most. */
export function closest(all, text, most = 3) {
  const two = s => { const t = ` ${low(s).replace(/[^a-z0-9]+/g, ' ').trim()} `, out = new Set(); for (let i = 0; i < t.length - 1; i++) out.add(t.slice(i, i + 2)); return out; };
  const said = two(text), like = e => { const own = two(e.name); let n = 0; for (const x of said) if (own.has(x)) n++; return n / Math.sqrt(own.size * said.size || 1); };
  const near = all.map(e => [e, like(e)]).filter(x => x[1] >= 0.45).sort((a, b) => b[1] - a[1]).map(x => x[0]);
  return [...new Set([...near, ...all.filter(e => e.id.startsWith('ask:')), ...all])].slice(0, most);
}
