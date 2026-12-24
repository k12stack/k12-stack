/** Today where the person is, as 2026-12-23. new Date().toISOString() gives the day in London, which from 6 PM in Texas is tomorrow. */
export const todayIso = (add = 0) => { const d = new Date(); d.setDate(d.getDate() + add); return d.toLocaleDateString('en-CA'); };
