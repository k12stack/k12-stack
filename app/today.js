// The district's time zone (its setting, sent by whoami). Every time on a screen is the district's, wherever the reader is:
// a 6 PM booking is at 6 PM for somebody looking from California, or from a browser whose clock is set to London.
export const zone = { tz: 'America/Chicago' };
/** Today in the district, as 2026-12-23. new Date().toISOString() gives the day in London, which from 6 PM in Texas is tomorrow. */
export const todayIso = (add = 0) => { const d = new Date(); d.setDate(d.getDate() + add); return d.toLocaleDateString('en-CA', { timeZone: zone.tz }); };
/** The moment a day and an hour typed on a form mean in the district ('2027-01-11', '18:00'), as an ISO time. */
export function districtTime(d, t = '00:00') {
  const want = Date.parse(`${d}T${t.length === 5 ? t + ':00' : t}Z`); let at = want;
  for (let i = 0; i < 2; i++) { const p = Object.fromEntries(new Intl.DateTimeFormat('en-US', { timeZone: zone.tz, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' }).formatToParts(at).map(x => [x.type, x.value]));
    at += want - Date.parse(`${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}:${p.second}Z`); }
  return new Date(at).toISOString();
}
/** What a date and time box holds ('2027-01-11T18:00'), as the moment it is in the district; anything else as the time it is. */
export const districtIso = v => { const m = /^(\d{4}-\d\d-\d\d)T(\d\d:\d\d(?::\d\d)?)$/.exec(v); return m ? districtTime(m[1], m[2]) : new Date(v).toISOString(); };
// Every district day a time range covers, from the first day asked for on; a year at most. The end itself is not in it.
export function daysOf(starts, ends, from) {
  if (!starts || !ends) return [];
  const on = ms => new Date(ms).toLocaleDateString('en-CA', { timeZone: zone.tz }), last = on(new Date(ends).getTime() - 1000), out = [];
  let d = on(new Date(starts).getTime()); if (from && d < from) d = from;
  while (d <= last && out.length < 366) { out.push(d); const n = new Date(d + 'T12:00Z'); n.setUTCDate(n.getUTCDate() + 1); d = n.toISOString().slice(0, 10); }
  return out;
}
/** Now in the district, for a date and time box. */
export const nowBox = () => { const p = new Date().toLocaleString('sv-SE', { timeZone: zone.tz }); return p.slice(0, 16).replace(' ', 'T'); };

// The month a district's fiscal year starts in (Finance rules, fiscal_year_start_month), set once somebody is signed in. July until then.
export const fiscal = { month: 7 };
/** The fiscal year a day falls in, named by the year it ends in, as the database's fiscal_year() does. */
export const fiscalYear = (iso = todayIso()) => { const [y, m] = iso.split('-').map(Number); return m < fiscal.month ? y : y + 1; };
/** The first day of a fiscal year, and its last. */
export const fiscalStart = fy => `${fy - 1}-${String(fiscal.month).padStart(2, '0')}-01`;
export const fiscalEnd = fy => { const [y, m] = fiscalStart(fy + 1).split('-').map(Number); return new Date(Date.UTC(y, m - 1, 0)).toISOString().slice(0, 10); };
