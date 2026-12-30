// What every request goes through on its way out (ui.js hands this to the Supabase client). No request waits for good,
// one the server turned away before starting it is asked again a few times, and a failure says which kind it was, so a
// screen never tells somebody their role is wrong when K12 Stack was only busy. Tested in app/tests/steady.test.mjs.
const SECONDS = { rest: 20, long: 95, file: 180 };
// The work of a whole office waits longer than the database's own limit. steady.test.mjs finds what is missing here.
const LONG = /\/rpc\/(\w+_demo|\w+_practice|reset_sandbox|create_organization|import_rows|setup_import|add_load_rows|load_sample|\w+_pay_run|pay_run_review|payroll_check_figures|\w*summer_pay\w*|trs_month|save_trs_people|form_941|w2_check|wage_report|vendor_tax_forms|run_report|approve_invoices|enter_repeating_bills|post_journal_entries|make_\w+_file|give_w2_copies|\w+_next_year\w*|publish_schedule|\w+_benefits|\w+_benefit_sign_up)$/;
const LONGEST = /\/rpc\/(finish_health_forms|match_in_student_system|decide_class_lists)$/;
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
  const c = String(e?.code || ''), m = String(e?.message || ''), service = !!(e?.__isAuthError || e?.__isStorageError) || /^(Storage|Auth)/.test(e?.name || '');
  if (service) status = +status || +e.status || +e.statusCode || 0;
  if (c === '42501' || c === 'PGRST301' || c === 'PGRST302' || c === 'PGRST303' || status === 401 || status === 403 || /permission denied/i.test(m)) return 'denied';
  if (c === '57014' || /^(08|53|57P)/.test(c) || /^PGRST00\d$/.test(c) || [408, 425, 429, 502, 503, 504, 520, 521, 522, 523, 524, 544].includes(status)
    || /statement timeout|canceling statement|TimeoutError|AbortError|Failed to fetch|NetworkError|Load failed|network connection was lost/i.test(m)) return 'busy';
  if (/^(PGRST20[0-5]|42883|42P01|42703)$/.test(c) || status === 404) return 'missing';
  if (!service && (c.startsWith('P0') || !c && m && status < 500)) return 'said';   // the sign-in and file services speak to programmers, not people
  return 'broken';
}

const ended = (e, status) => +status === 401 || /^PGRST30[123]$/.test(e?.code || '');
const AGAIN = "Try again in a moment. If it keeps happening, tell your district's K12 Stack team.";
/** The database's and the browser's own errors in plain words; a stack's own words as they are. */
export function plainError(e, status = 0) {
  const kind = errorKind(e, status), m = String(e?.message || '');
  if (ended(e, status)) return 'Your sign-in has ended. Sign in again to keep going.';
  if (kind === 'denied') return "You don't have access to that in K12 Stack.";
  if (kind === 'busy') return /Failed to fetch|NetworkError|Load failed|network connection was lost/i.test(m) ? "K12 Stack can't be reached. Check your connection and try again." : 'K12 Stack took too long to answer. Try again in a moment.';
  if (kind === 'missing') return `This part of K12 Stack isn't ready yet. ${AGAIN}`;
  return kind === 'said' ? m : `Something went wrong in K12 Stack. ${AGAIN}`;
}
/** An error a screen can show, with its kind on it. told: the words are this file's own */
export const trouble = (e, status = 0) => { const kind = errorKind(e, status); return Object.assign(new Error(plainError(e, status)), { kind, code: e?.code || '', told: kind !== 'said' && !ended(e, status) }); };

/** What a screen says when it, or a part of it, didn't load */
export const CALM = "We're having trouble loading this right now. Your access hasn't changed. Try again in a moment.";
/** What it says to somebody it isn't for, and only when the server said no */
export const belongsTo = office => { const named = /\boffice$/i.test(office); return `This screen belongs to the ${office}${named ? '' : ' office'}. Contact ${named ? 'the ' : ''}${office} if you need access.`; };
const BUG = ['TypeError', 'ReferenceError', 'RangeError', 'SyntaxError', 'TimeoutError', 'AbortError', 'NetworkError'];
/** The words for something that didn't load: a refusal's and a stack's own stay; the browser's and the database's never show. */
export function loadWords(e, office = '') {
  if (e?.kind === 'denied') return office && (e.told || !e.message) ? belongsTo(office) : e.message;
  if (BUG.includes(e?.name) || e?.told && ['busy', 'broken'].includes(e.kind)) return CALM;
  return String(e?.message || '') || CALM;
}
/** Anything that isn't a request (reading a file, recognizing a page), given a limit of its own. */
export function within(promise, seconds, says) {
  let t; return Promise.race([promise, new Promise((_, no) => { t = setTimeout(() => no(Object.assign(new Error(says), { kind: 'busy' })), seconds * 1000); })]).finally(() => clearTimeout(t));
}
