// The bus card of the family portal (Transportation phase 6, 0243). The server decides who may see it and what it holds
// (tr_family_bus): a parent sees their own child's stop, time and bus, whether it runs late, and whether the bus is near
// the stop. This only draws that answer in words; the bus's point is not written out.
import { zone } from './today.js';
import { esc, pill } from './ui.js';
// "Mon, Jan 4" from a day alone, whatever the browser's own clock
const dayName = d => new Date(d + 'T12:00Z').toLocaleDateString('en-US', { timeZone: 'UTC', weekday: 'short', month: 'short', day: 'numeric' });

const clock = t => { const m = /^(\d{1,2}):(\d{2})/.exec(String(t || '')); if (!m) return esc(t || '');
  const h = Number(m[1]); return `${h % 12 || 12}:${m[2]} ${h < 12 ? 'AM' : 'PM'}`; };
const heard = at => { const d = new Date(at); return isNaN(d) ? '' : d.toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' }); };

const where = r => {
  if (r.reached) return `The bus reached your stop at ${clock(r.reached)}.`;
  if (r.near) return `The bus is near your stop${heard(r.near.at) ? `, as of ${heard(r.near.at)}` : ''}.`;
  return esc(r.near_note || '');
};
const how = r => r.state === 'Late' ? pill('Late', 'bad') : r.state === 'On time' ? pill('On time', 'ok') : r.state === 'No signal' ? pill('No recent position', 'warn') : '';

export function familyBus(r) {
  if (!r || r.allowed === false) return `<p class="small">${esc(r?.reason || 'Bus information is not available.')}</p>`;
  const rides = r.rides || [];
  // What changed, and the next school day's plan when it isn't today's (0814)
  const more = (r.changed_on ? `<p class="small">The stop, the time or the bus changed on ${esc(dayName(r.changed_on))}.</p>` : '') +
    (r.next ? `<p><b>Starting ${esc(dayName(r.next.day))}</b></p>` + (r.next.rides || []).map(x => `<p><b>${esc(x.direction)}</b>: Bus ${esc(x.bus || 'not assigned yet')} at ${esc(x.stop)}, ${esc(x.time)}.</p>`).join('') : '');
  if (!rides.length) return '<p class="small">No bus ride is on record for today.</p>' + more;
  return rides.map(x => `<div class="gradeclass"><p><b>${esc(x.direction)}</b>: Bus ${esc(x.bus || 'not assigned yet')} at ${esc(x.stop)}, ${esc(x.time)}. ${how(x)}</p>
    <p class="small">${where(x)}${x.state === 'Late' ? ` The bus is running about ${Number(x.minutes_late) || 0} minutes late.` : ''}</p></div>`).join('') + more +
    '<p class="small muted">Times come from the bus as it drives. For anything else about the ride, call the Transportation office.</p>';
}
