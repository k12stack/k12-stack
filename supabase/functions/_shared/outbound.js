// The outbound gate: every call a K12 Stack server function makes to another host goes through outboundFetch() here,
// and every call that carries district data is screened first (founder rule R7, 2026-12-15: "make sure that
// confidential data doesn't leave the app via API. Data that leaves needs to be screened and not leave to an external
// server. An internal API can be used if that is what the district decides to build."; "Only PII should be blocked.";
// "That rule should stay in place across the build. All PII that gets sent out should be filtered.").
// gate.test.mjs fails the build if any server function calls fetch any other way.
//
// Two questions, answered on the server before anything is sent:
//   1. Where is it going? destination(url, internal) answers 'internal' (the model server the district declared it runs
//      itself, ai_internal_servers, 0231), 'external' (a provider on the allow-list below), or refuses. The list is kept
//      in code, not in a setting, and the database keeps the same list for saved addresses (_ai_host_ok, 0231); a test
//      fails if the two differ.
//   2. What is in it? screen() looks at the data, not the prompt. Only personally identifiable information (PII) is
//      stopped (founder, 2026-12-15: "Only PII should be blocked."; work orders carry none and are not blocked as a
//      category). Personal contact and identity details found in text (email, phone, SSN, birth date, a labelled ID
//      number, a card number, a long bare number, a street address, a name after a title or after "student") are
//      removed before the call. A call whose data the database's own gate says is a
//      record about an identifiable person (classes below, declared by the server, never by the browser) is refused.
//      Everything may go to the district's internal server.
// The screen logs what it removed or refused (counts and classes), never the text.
//
// What it can't do: it can't recognize a person's name in free text unless something marks it as one ("Ms. Garcia",
// "student Juan Perez"), and it can't read a photo. Features that carry records about people take names out in the database first
// (Elevate's _elv_redact, 0203) or declare their class and are refused. This is a safeguard, not a finding that any
// provider or feature is compliant with FERPA or Educ. Code ch. 32.

// Provider addresses a district key may be sent to (policy R3). Exact hosts, plus Azure OpenAI's per-customer hosts.
export const PROVIDER_HOSTS = ['api.anthropic.com', 'api.openai.com', 'generativelanguage.googleapis.com', 'ai-gateway.vercel.sh'];
export const PROVIDER_HOST_SUFFIXES = ['.openai.azure.com'];

// Records about an identifiable person: never sent to an external server (policy R7). A gate declares one of these only
// when what it hands over still identifies someone.
export const CONFIDENTIAL = {
  student_record: 'student records that identify a student (FERPA; Educ. Code ch. 32)',
  appraisal: 'an appraisal record that identifies the educator (Educ. Code 21.355)',
  personnel: 'personnel records that identify a person',
  medical: 'health information about an identifiable person',
  special_education: 'special education records that identify a student',
  identity: 'personal contact or identity details',
};

const IPV4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/;
export function isPrivateHost(host) {
  const h = String(host || '').toLowerCase().replace(/^\[|\]$/g, '');
  if (!h) return true;
  if (h === 'localhost' || h.endsWith('.localhost') || h.endsWith('.local') || h.endsWith('.internal') || h.endsWith('.lan') || h.endsWith('.home.arpa')) return true;
  if (!h.includes('.') && !h.includes(':')) return true;                        // a single-label name: a local network name
  const m = IPV4.exec(h);
  if (m) {
    const [a, b] = [Number(m[1]), Number(m[2])];
    return a === 0 || a === 10 || a === 127 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) || (a === 192 && b === 168)
      || (a === 100 && b >= 64 && b <= 127) || a >= 224;
  }
  if (h.includes(':')) return h === '::' || h === '::1' || /^f[cd]/.test(h) || /^fe[89ab]/.test(h) || h.startsWith('::ffff:');
  return false;
}

export function providerHostOk(host) {
  const h = String(host || '').toLowerCase();
  return PROVIDER_HOSTS.includes(h) || PROVIDER_HOST_SUFFIXES.some(s => h.endsWith(s) && h.length > s.length);
}

const origin = u => `${u.protocol}//${u.host}`;
// Where a call to url would go. internal is the district's declared internal server address, if it has one.
// Returns { ok: true, destination, host } or { ok: false, reason }.
export function destination(url, internal = null) {
  let u;
  try { u = new URL(String(url)); } catch { return { ok: false, reason: 'That is not a web address.' }; }
  if (u.username || u.password) return { ok: false, reason: 'An address may not carry a user name or password.' };
  if (internal) {
    let i = null;
    try { i = new URL(String(internal)); } catch { i = null; }
    // An outside provider never counts as the district's own server, whatever was declared.
    if (i && origin(i) === origin(u) && !providerHostOk(i.hostname)) return { ok: true, destination: 'internal', host: u.host };
  }
  if (u.protocol !== 'https:') return { ok: false, reason: 'Outside the district, a model is reached only over https.' };
  if (isPrivateHost(u.hostname)) return { ok: false, reason: 'A private network address is used only when the district declares it as its own model server.' };
  if (!providerHostOk(u.hostname)) return { ok: false, reason: `${u.hostname} is not on K12 Stack's list of AI provider addresses.` };
  if (u.port && u.port !== '443') return { ok: false, reason: 'A provider is reached on the standard https port only.' };
  return { ok: true, destination: 'external', host: u.hostname };
}

// Personal contact and identity details (PII): taken out of text before it leaves, each replaced with a label the model
// can read ([email], [phone], [name]...). Order matters: longer number shapes first, so a card or ID number isn't half
// read as a phone number. The name rules (a title or "student" before a capitalized name) and the card and bare long
// number rules came from the work order Help chat's own filter (PR 226, wo-help/pii.js), which now uses this one.
const REMOVE = [
  ['email', '[email]', /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/gi],
  ['card_number', '[number]', /\b(?:\d[ -]?){13,19}\b/g],
  ['ssn', '[ID]', /\b(?:ssn|social security(?: number| no\.?)?)\s*[:#]?\s*\d{3}[- ]?\d{2}[- ]?\d{4}\b|\b\d{3}-\d{2}-\d{4}\b/gi],
  ['phone', '[phone]', /(?:\+?1[\s.-]?)?(?:\(\d{3}\)\s?|\b\d{3}[\s.-])\d{3}[\s.-]\d{4}\b/g],
  ['birth_date', '[birth date]', /\b(?:dob|d\.o\.b\.|date of birth|birth ?date|born(?: on)?)\s*[:#-]?\s*(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|[A-Z][a-z]+\.? \d{1,2},? \d{4})/gi],
  ['id_number', '[ID]', /\b(?:(?:student|employee|staff|peims|tsds|unique|medicaid|patient|badge)\s*(?:id|#|no\.?|number)|id)\s*[:#]?\s*[A-Z]?-?\d[A-Z0-9-]{3,}\b/gi],
  ['long_number', '[number]', /\b\d{6,}\b/g],
  ['street_address', '[address]', /\b\d{1,6}\s+(?:[NSEW]\.?\s+)?(?:[A-Z][A-Za-z']+\s+){1,3}(?:St|Street|Ave|Avenue|Rd|Road|Dr|Drive|Ln|Lane|Blvd|Boulevard|Ct|Court|Way|Pkwy|Parkway|Cir|Circle|Trl|Trail|Hwy|Highway)\b\.?(?:,?\s*(?:Apt|Unit|#)\s*\w+)?/g],
  ['name', '[name]', /\b(?:Mr|Mrs|Ms|Mx|Miss|Dr|Coach|Principal|Officer)\.?\s+[A-Z][A-Za-z'\-]+(?:\s+[A-Z][A-Za-z'\-]+)?/g],
  ['name', 'student [name]', /\b(?:[Ss]tudents?|[Cc]hild|[Kk]id|[Pp]upil)\s+(?:named\s+)?[A-Z][a-z'\-]+(?:\s+[A-Z][a-z'\-]+)?/g],
];
export const DETECTORS = [...new Set(REMOVE.map(r => r[0]))];
const walk = (v, f) => typeof v === 'string' ? f(v)
  : Array.isArray(v) ? v.map(x => walk(x, f))
  : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, walk(x, f)])) : v;

// screen({ destination, classes, value, only }) -> { allowed, value, removed, refused, reason, destination }
//   destination 'internal' | 'external' (anything else is treated as external)
//   classes     what the database's gate says the data is (keys of CONFIDENTIAL refuse; anything else is ordinary)
//   value       the data that would be sent: a string, or an object or array of strings
//   only        the names of the detectors to run (all by default)
export function screen({ destination: dest, classes = [], value, only = null }) {
  if (dest === 'internal') return { allowed: true, value, removed: {}, refused: [], destination: 'internal' };
  const declared = [...new Set(classes)].filter(c => c in CONFIDENTIAL);
  if (declared.length) return refusal(declared);
  const removed = {};
  const out = walk(value, s => {
    let t = s;
    for (const [name, label, re] of REMOVE) if (!only || only.includes(name)) t = t.replace(re, () => { removed[name] = (removed[name] ?? 0) + 1; return label; });
    return t;
  });
  return { allowed: true, value: out, removed, refused: [], destination: 'external' };
}

// One piece of text through the same screen: { text, count, removed }. For code that filters text by text.
export function scrub(text) {
  const s = screen({ destination: 'external', value: String(text ?? '') });
  return { text: s.value, count: Object.values(s.removed).reduce((a, b) => a + b, 0), removed: s.removed };
}

function refusal(classes, removed = {}) {
  return { allowed: false, value: null, removed, refused: classes, destination: 'external',
    reason: `Not sent to an outside AI service: it holds ${classes.map(c => CONFIDENTIAL[c]).join(', ')}. Under the district's AI rule, personal information stays inside the district. It can go to a model server the district runs itself.` };
}

// What goes in the district's AI log about one screened call: never the text.
export function logEntry(feature, p, s) {
  return { p_feature: feature, p_vendor: p?.vendor ?? null, p_model: p?.model ?? null, p_destination: s.destination,
    p_host: p?.host ?? null, p_outcome: s.allowed ? (Object.keys(s.removed).length ? 'Removed' : 'Sent') : 'Refused',
    p_classes: s.refused ?? [], p_removed: s.removed ?? {} };
}

// A message delivered to a person (email, text message, phone notification). The recipient's address is what the call
// is for, so it stays; the message itself is screened for the identifiers that never belong in a notification. Email
// addresses, phone numbers and street addresses in a message are left alone: a school's office number or address is
// often the point of the message.
export const DELIVERY_DETECTORS = ['ssn', 'birth_date', 'id_number', 'card_number'];
export const screenDelivery = value => screen({ destination: 'external', value, only: DELIVERY_DETECTORS });

export const DELIVERY_HOSTS = ['api.resend.com', 'api.twilio.com'];
// Browser and phone push services (Web Push): the payload is encrypted end to end to the person's own device.
export const PUSH_HOSTS = ['fcm.googleapis.com', 'android.googleapis.com', 'push.services.mozilla.com', 'push.apple.com', 'notify.windows.com'];
export const PUSH_HOST_SUFFIXES = ['.push.services.mozilla.com', '.push.apple.com', '.notify.windows.com'];

// Every outbound call, by purpose:
//   ai              a model: an allow-listed provider or the district's internal server, and only with a screen result
//                   (screened) that allowed this destination
//   delivery        an email, text or push: Resend, Twilio or a push service, and only with screened message text
//   service         an outside service a person connected (Canva): anything sent must be screened first
//   district_system the district's own system of record that it connected (its SIS or Ed-Fi, its Microsoft 365
//                   tenant): reads and searches of data the district already keeps there. Not filtered: a search for
//                   a record has to name it. Founder's call to confirm (see docs/security.md, "Outbound gate").
//   credentials     a sign-in token or a public key set from a service the district connected (no district data sent)
//   own_app         K12 Stack's own web address (APP_URL), read only
// None of them may reach a private network address unless it is the district's declared internal server or
// allowPrivate is set (only from K12_DISTRICT_SERVER=true, when K12 Stack runs on the district's own server).
export const PURPOSES = ['ai', 'delivery', 'service', 'district_system', 'credentials', 'own_app'];
export class OutboundRefused extends Error {}

export function checkOutbound(url, init = {}, { purpose, internal = null, screened = null, allowPrivate = false, app = null } = {}) {
  let u;
  try { u = new URL(String(url)); } catch { throw new OutboundRefused('That is not a web address.'); }
  if (u.username || u.password) throw new OutboundRefused('An address may not carry a user name or password.');
  const method = String(init?.method || 'GET').toUpperCase();
  const plain = () => {
    if (internal) { try { const i = new URL(String(internal)); if (origin(i) === origin(u) && !providerHostOk(i.hostname)) return; } catch { /* not an address */ } }
    const priv = isPrivateHost(u.hostname);
    if (priv && !allowPrivate) throw new OutboundRefused('A private network address is reached only from the district\'s own server.');
    // Plain http only inside the district's own network, from the district's own server.
    if (u.protocol !== 'https:' && !(u.protocol === 'http:' && priv)) throw new OutboundRefused('Only https addresses are reached.');
  };
  switch (purpose) {
    case 'ai': {
      const d = destination(u.href, internal);
      if (!d.ok) throw new OutboundRefused(d.reason);
      if (!screened?.allowed || screened.destination !== d.destination) throw new OutboundRefused('A call to a model must pass the outbound screen first.');
      return d;
    }
    case 'delivery': {
      plain();
      const h = u.hostname.toLowerCase();
      if (!DELIVERY_HOSTS.includes(h) && !PUSH_HOSTS.includes(h) && !PUSH_HOST_SUFFIXES.some(x => h.endsWith(x))) throw new OutboundRefused(`${h} is not an email, text or push service K12 Stack uses.`);
      if (!screened?.allowed) throw new OutboundRefused('A message must pass the outbound screen first.');
      return { destination: 'external', host: h };
    }
    case 'service':
      plain();
      if (init?.body != null && !screened?.allowed) throw new OutboundRefused('What is sent to an outside service must pass the outbound screen first.');
      return { destination: 'external', host: u.host };
    case 'district_system': case 'credentials':
      plain();
      return { destination: 'external', host: u.host };
    case 'own_app': {
      let a = null;
      try { a = new URL(String(app)); } catch { a = null; }
      if (!a || origin(a) !== origin(u) || method !== 'GET') throw new OutboundRefused('Only K12 Stack\'s own address is read here.');
      return { destination: 'external', host: u.host };
    }
    default: throw new OutboundRefused(`Unknown purpose for an outbound call: ${purpose}.`);
  }
}

// The one way a server function reaches another host. Same arguments as fetch, plus how the call is checked.
export async function outboundFetch(url, init = {}, opts = {}) {
  checkOutbound(url, init, opts);
  return (opts.fetchFn ?? globalThis.fetch)(url, init);
}
// A fetch-shaped function for code that takes one (roster pulls, Microsoft Graph, Web Push, model providers).
export const gated = opts => (url, init) => outboundFetch(url, init, opts);
