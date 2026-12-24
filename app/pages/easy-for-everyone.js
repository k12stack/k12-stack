// Teaching and Learning: Easy for everyone (0682). What a machine can find in a class that would stop someone who listens, or
// can't hear, or reads on a phone: a teacher's own classes, and counts by campus. The server describes it once for both apps.
import { sharedPage } from '../shared-screen.js';
import { lookAtPdf } from '../easy-check.js';

let busy = false;
/** PDFs nobody has opened yet are opened here, a few at a time, to see whether they have words. Then the list is read again. */
async function look(j, { redraw }) {
  const some = (j.look || []).slice(0, 8); if (!some.length || busy) return;
  busy = true; let any = 0;
  for (const f of some) try { await lookAtPdf(f); any++; } catch { /* it stays on the list */ }
  busy = false; if (any) redraw();
}
export default { 'Easy for everyone': sharedPage('learning', 'Easy for everyone', { wire: look }) };
