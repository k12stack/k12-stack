// What this browser keeps so the demo opens at once for a returning visitor: the list of demo people, and the person they
// were working as with that person's last to-dos. It is shown while the server is asked again, and the server's answer
// replaces it. Only the made-up demo district is ever kept: a district's own account, a practice district and a parent's
// or student's page keep nothing here (app/tests/demo-keep.test.mjs). Choosing another person, leaving the demo and
// starting over forget it (rpc in app/ui.js). app/door.js reads the same key.
const ME = 'k12.demo.me', PEOPLE = 'k12.demo.people';
const read = k => { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } };
const put = (k, v) => { try { const s = JSON.stringify(v); if (s.length < 3e5) localStorage.setItem(k, s); else localStorage.removeItem(k); } catch { /* storage is off or full: nothing is kept */ } };

export const madeUp = me => !!(me && me.signed_in === false && !me.email && me.persona && me.person?.demo && me.person.level < 6
  && !me.architect_until && !me.org?.practice && ['demo', 'sandbox'].includes(me.org?.kind));
export const forget = () => { try { localStorage.removeItem(ME); } catch { /* storage is off */ } };
// These change who a demo visitor is, or where, so what was kept of the last person is no longer true (rpc in app/ui.js)
const MOVES = new Set(['start_demo', 'end_demo', 'reset_sandbox', 'start_practice', 'use_practice', 'switch_hat']);
export const moves = fn => MOVES.has(fn), moved = fn => { if (moves(fn)) forget(); };
export const last = () => { const k = read(ME); return k?.uid && madeUp(k.me) ? k : null; };
export function keep(uid, me, work) {
  if (!uid || !madeUp(me)) return forget();
  put(ME, { uid, me, work: work && !work.problem ? work : null });
}
// The demo's people, the same for every visitor. The list this browser has serves at once, and the new one replaces it.
export const people = () => { const l = read(PEOPLE); return Array.isArray(l) && l.length && l.every(p => 'is_default' in p && 'description' in p) ? l : null; };
export async function demoPeople(sel, state) {
  const ask = sel('demo_personas', 'key,label,description,stack,role_label,is_default,sort,person', q => q.order('sort')).then(l => { if (l.length) put(PEOPLE, l); return l; });
  const kept = people(), use = ask.then(l => { if (l.length || !kept) state.personas = l; }, () => {});   // not a demo project: no people
  if (kept) state.personas = kept; else await use;
}
