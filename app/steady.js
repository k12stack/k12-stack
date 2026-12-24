// What every request goes through on its way out (ui.js hands this to the Supabase client). No request waits for good,
// one the server turned away before starting it is asked again a few times, and a failure says which kind it was, so a
// screen never tells somebody their role is wrong when K12 Stack was only busy. Tested in app/tests/steady.test.mjs.
const SECONDS = { rest: 20, long: 95, file: 180 };
// Making or clearing a private copy of the demo district, loading a whole sheet, and the work of a whole office (a pay run, a
// file, a year's sign-up) take longer than a read. The database gives each its own limit, and the wait here is longer than
// that, so nobody is told to try again while a pay run is still being released. app/tests/steady.test.mjs reads the
// migrations and fails when a function that may take longer is not here.
const LONG = /\/rpc\/(start_demo|reset_sandbox|end_demo|start_practice|use_practice|create_organization|import_rows|setup_import|add_load_rows|load_sample|draft_pay_run|submit_pay_run|release_pay_run|pay_run_review|payroll_check_figures|draft_summer_pay|summer_pay_owed|trs_month|save_trs_people|form_941|w2_check|wage_report|vendor_tax_forms|run_report|approve_invoices|enter_repeating_bills|post_journal_entries|make_(?:1099|1095c|bank|trs|w2|wage)_file|plan_next_year|rehearse_next_year|start_next_year|undo_next_year|send_next_year_requests|publish_schedule|accept_plain_benefits|close_benefit_sign_up)$/;
const LONGEST = /\/rpc\/(finish_health_forms|match_in_student_system|decide_class_lists)$/;
/** How many seconds a request may take */
export function limitFor(url, seconds = SECONDS) {
  const at = String(url).split('?')[0];
  return LONGEST.test(at) || /\/(storage|functions)\/v1\//.test(at) ? seconds.file : LONG.test(at) ? seconds.long : seconds.rest;
}
// The database's front door answers these before it runs anything (no connection, or rereading its catalog after a
// release), so asking again can't do a thing twice
const NEVER_RAN = new Set(['PGRST000', 'PGRST001', 'PGRST002', 'PGRST003']);
const WAITS = [800, 2000, 4500];
const pause = ms => new Promise(r => setTimeout(r, ms));
const code = text => { try { return JSON.parse(text).code; } catch { return null; } };

export function steady(send, { seconds = SECONDS, waits = WAITS, wait = pause } = {}) {
  return async (url, init = {}) => {
    const at = String(url?.url || url), rest = at.includes('/rest/v1/'), limit = limitFor(at, seconds);
    for (let n = 0; ; n++) {
      const stop = new AbortController(); let late = false;
      const timer = setTimeout(() => { late = true; stop.abort(); }, limit * 1000), gone = () => stop.abort();
      if (init.signal?.aborted) stop.abort(); else init.signal?.addEventListener('abort', gone, { once: true });
      try {
        const r = await send(url, { ...init, signal: stop.signal });
        if (!rest) return r;
        const text = await r.text();   // the whole answer, inside the time limit
        if (r.status >= 500 && n < waits.length && NEVER_RAN.has(code(text))) { await wait(waits[n] * (0.75 + Math.random() / 2)); continue; }
        return new Response([101, 204, 205, 304].includes(r.status) ? null : text, { status: r.status, statusText: r.statusText, headers: r.headers });
      } catch (e) {
        if (late) throw Object.assign(new Error('no answer in ' + limit + ' seconds'), { name: 'TimeoutError' });
        throw e;
      } finally { clearTimeout(timer); init.signal?.removeEventListener('abort', gone); }
    }
  };
}

/** Which kind of failure this was: 'denied' (this person may not), 'busy' (no answer, too slow or down: try again),
 *  'missing' (the database doesn't have that part yet), 'said' (a stack's own words) or 'broken'. */
export function errorKind(e, status = 0) {
  const c = String(e?.code || ''), m = String(e?.message || '');
  if (c === '42501' || c === 'PGRST301' || c === 'PGRST302' || c === 'PGRST303' || status === 401 || status === 403 || /permission denied/i.test(m)) return 'denied';
  if (c === '57014' || /^(08|53|57P)/.test(c) || /^PGRST00\d$/.test(c) || [408, 425, 429, 502, 503, 504, 520, 521, 522, 523, 524, 544].includes(status)
    || /statement timeout|canceling statement|TimeoutError|AbortError|Failed to fetch|NetworkError|Load failed|network connection was lost/i.test(m)) return 'busy';
  if (/^(PGRST20[0-5]|42883|42P01|42703)$/.test(c) || status === 404) return 'missing';
  if (c.startsWith('P0') || !c && m && status < 500) return 'said';
  return 'broken';
}

const AGAIN = "Try again in a moment. If it keeps happening, tell your district's K12 Stack team.";
/** The database's and the browser's own errors in plain words; a stack's own words as they are. */
export function plainError(e, status = 0) {
  const kind = errorKind(e, status), m = String(e?.message || '');
  if (kind === 'denied') return "You don't have access to that in K12 Stack.";
  if (kind === 'busy') return /Failed to fetch|NetworkError|Load failed|network connection was lost/i.test(m) ? "K12 Stack can't be reached. Check your connection and try again." : 'K12 Stack took too long to answer. Try again in a moment.';
  if (kind === 'missing') return `This part of K12 Stack isn't ready yet. ${AGAIN}`;
  return kind === 'said' ? m : `Something went wrong in K12 Stack. ${AGAIN}`;
}
/** An error a screen can show, with its kind on it. */
export const trouble = (e, status = 0) => Object.assign(new Error(plainError(e, status)), { kind: errorKind(e, status), code: e?.code || '' });
/** Anything that isn't a request (reading a file, recognizing a page), given a limit of its own. */
export function within(promise, seconds, says) {
  let t; return Promise.race([promise, new Promise((_, no) => { t = setTimeout(() => no(Object.assign(new Error(says), { kind: 'busy' })), seconds * 1000); })]).finally(() => clearTimeout(t));
}
