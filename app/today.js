/** Today where the person is, as 2026-12-23. new Date().toISOString() gives the day in London, which from 6 PM in Texas is tomorrow. */
export const todayIso = (add = 0) => { const d = new Date(); d.setDate(d.getDate() + add); return d.toLocaleDateString('en-CA'); };

// The month a district's fiscal year starts in (Finance rules, fiscal_year_start_month), set once somebody is signed in. July until then.
export const fiscal = { month: 7 };
/** The fiscal year a day falls in, named by the year it ends in, as the database's fiscal_year() does. */
export const fiscalYear = (iso = todayIso()) => { const [y, m] = iso.split('-').map(Number); return m < fiscal.month ? y : y + 1; };
/** The first day of a fiscal year, and its last. */
export const fiscalStart = fy => `${fy - 1}-${String(fiscal.month).padStart(2, '0')}-01`;
export const fiscalEnd = fy => { const [y, m] = fiscalStart(fy + 1).split('-').map(Number); return new Date(Date.UTC(y, m - 1, 0)).toISOString().slice(0, 10); };
