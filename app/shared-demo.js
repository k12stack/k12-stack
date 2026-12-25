// The shared demo (0730): one made-up district that every visitor works in. It starts over at 3 AM Central. A page that is
// open then would show records that are gone, so it notices and opens again as the same person.
// Its owner can start it over at any time, from the list of people, signed in with their own account. The server decides who
// that is by the sign-in, never by the made-up person: a visitor playing the System Architect has no account and is refused.
import { sb, $, esc, rpc, toast } from './ui.js';

export const SHARED = 'Everybody shares this one demo. You see each other’s changes, and it starts over every night at 3 AM Central. Please don’t type a real person’s details.';
const FLAG = 'k12.demo.over', EVERY = 5 * 60e3;
const ask = async () => { try { return (await sb.rpc('demo_state')).data; } catch { return null; } };   // no answer: ask again later
let org = null, timer = null, last = 0, wired = false;

async function look() {
  if (!org || document.hidden) return;
  last = Date.now();
  const at = org, now = await ask();
  if (!now?.org || at !== org || now.org === at) return;
  try { sessionStorage.setItem(FLAG, '1'); } catch { /* the page still opens again */ }
  location.reload();
}
/** Call it each time the page knows who is here. A district's own account, and a practice district, are left alone. */
export function watch(me) {
  org = me?.org?.shared ? me.org.id : null;
  clearInterval(timer); if (!org) return;
  last = Date.now(); timer = setInterval(look, EVERY);
  if (!wired) { wired = true; document.addEventListener('visibilitychange', () => { if (!document.hidden && Date.now() - last > 60e3) look(); }); }
  let over; try { over = sessionStorage.getItem(FLAG); sessionStorage.removeItem(FLAG); } catch { /* storage is off */ }
  if (over) toast('The demo started over. You are the same person, and everything is as it was in the morning.', 'ok');
}

/** On the list of people, for the demo's owner alone: start it over, before showing it to somebody. */
export async function ownerPanel(into) {
  const s = await ask();
  if (!s?.may_start_over || !into?.isConnected) return;
  const when = t => new Date(t).toLocaleString('en-US', { timeZone: 'America/Chicago', weekday: 'short', hour: 'numeric', minute: '2-digit' });
  into.insertAdjacentHTML('beforeend', `<div class="notice dark" id="demoowner"><p><b>The shared demo is yours to start over.</b> <span id="demosince">It opened ${esc(when(s.opened_at))} Central.</span></p>
    <p><button type="button" class="cta" id="demoover">Start the demo over</button></p>
    <p class="small">Everybody gets a fresh one, and what visitors changed today is deleted. It takes about a minute.${s.last?.outcome === 'Failed' ? ` Last night’s did not work: ${esc(s.last.says)}. Visitors kept the demo they had.` : ''}</p></div>`);
  const b = $('#demoover');
  const wait = async () => {
    b.disabled = true; b.textContent = 'Starting over…';
    for (let n = 0; n < 60 && b.isConnected; n++) {
      await new Promise(r => setTimeout(r, 5000));
      const now = await ask();
      if (!now || now.starting_over) continue;
      b.disabled = false; b.textContent = 'Start the demo over';
      if (now.last?.outcome === 'Failed') return toast(`It did not start over: ${now.last.says}. Visitors kept the demo they had.`, 'bad');
      $('#demosince').textContent = `It opened ${when(now.opened_at)} Central.`;
      return toast('The demo started over. It is ready to show.', 'ok');
    }
    if (b.isConnected) { b.disabled = false; b.textContent = 'Start the demo over'; toast('It is taking longer than it should. Look again in a few minutes.', 'bad'); }
  };
  b.addEventListener('click', async () => {
    if (!confirm('Start the shared demo over now? Everything visitors changed today is deleted, for everybody.')) return;
    try { await rpc('start_demo_over'); } catch (e) { return toast(e.message, 'bad'); }
    await wait();
  });
  if (s.starting_over) wait();
}
