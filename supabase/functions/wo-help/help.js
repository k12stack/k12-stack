// Help on a work order: a short chat that walks a technician through troubleshooting, with a photo if they add one.
// The model is ChatGPT (OpenAI) or Claude (Anthropic), through the district's own key or the person's own key, and
// nothing else: the two addresses below are the only places this service sends anything.
// rpc(name, args) runs as the signed-in person; serviceRpc(name, args) runs with the service key and is used only to
// read the district's key (wo_help_key) after the database said yes for this person and this work order.
export const ALLOWED = {
  anthropic: 'https://api.anthropic.com/v1/messages',
  openai: 'https://api.openai.com/v1/chat/completions',
};
const VENDOR = { anthropic: 'Anthropic', openai: 'OpenAI' };
export const LIMITS = { turns: 12, text: 2000, image: 3_000_000, tokens: 900 };
const NOT_SET_UP = 'Help chat isn\'t set up yet. The district saves its ChatGPT or Claude key, or you add your own key in Settings.';

// Which key: the person's own (when they saved one for OpenAI or Anthropic themselves), else the district's.
export function choose(mine, district) {
  if (mine?.key && mine.provider in ALLOWED && !mine.base_url && mine.model) {
    return { source: 'own', provider: mine.provider, model: mine.model, vendor: `${VENDOR[mine.provider]} (own key)` };
  }
  if (district?.has_key && district.provider in ALLOWED && district.model) {
    return { source: 'district', provider: district.provider, model: district.model, vendor: VENDOR[district.provider] };
  }
  return null;
}

export function system(input, language) {
  const lines = [
    'You help a school district maintenance technician troubleshoot one work order on their phone.',
    'Safety comes first. Say so plainly when a step needs lockout and tagout, a licensed or certified person (electrical, refrigerant, gas, boilers, fire systems), or a supervisor. Never suggest bypassing a safety device.',
    'Ask one short question at a time when you need to know more. Give at most five numbered steps at a time, in plain words.',
    'If a photo would help, ask for one. If a photo is attached, say what you can see in it and what you can\'t.',
    'Never make up part numbers, model numbers or settings. Say when you are not sure.',
    'You suggest; the technician decides. Do not say the work order is closed or that anyone was told.',
    language === 'es' ? 'Answer in Spanish.' : 'Answer in English.',
    '', 'The work order:', JSON.stringify(input ?? {}),
  ];
  return lines.join('\n');
}

// The chat so far, checked: at most a dozen turns of plain text, ending with the technician. A photo goes with the
// last turn.
export function conversation(messages, image) {
  if (!Array.isArray(messages) || !messages.length) return null;
  const turns = messages.slice(-LIMITS.turns).map(m => ({ role: m?.role === 'assistant' ? 'assistant' : 'user', text: String(m?.text ?? '').trim().slice(0, LIMITS.text) }))
    .filter(m => m.text);
  if (!turns.length || turns[turns.length - 1].role !== 'user') return null;
  if (turns[0].role !== 'user') turns.shift();
  let photo = null;
  if (image) {
    const m = /^data:(image\/(?:jpeg|png));base64,([A-Za-z0-9+/=]+)$/.exec(String(image));
    if (!m || m[2].length > LIMITS.image) return null;
    photo = { mime: m[1], data: m[2] };
  }
  return { turns, photo };
}

export function request(provider, model, key, sys, chat) {
  const last = chat.turns.length - 1;
  if (provider === 'anthropic') {
    const messages = chat.turns.map((t, i) => ({ role: t.role, content: i === last && chat.photo
      ? [{ type: 'image', source: { type: 'base64', media_type: chat.photo.mime, data: chat.photo.data } }, { type: 'text', text: t.text }]
      : t.text }));
    return { url: ALLOWED.anthropic, headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01' },
      body: { model, max_tokens: LIMITS.tokens, system: sys, messages } };
  }
  const messages = [{ role: 'system', content: sys }, ...chat.turns.map((t, i) => ({ role: t.role, content: i === last && chat.photo
    ? [{ type: 'text', text: t.text }, { type: 'image_url', image_url: { url: `data:${chat.photo.mime};base64,${chat.photo.data}` } }]
    : t.text }))];
  return { url: ALLOWED.openai, headers: { Authorization: `Bearer ${key}` }, body: { model, max_tokens: LIMITS.tokens, messages } };
}

export function answerText(provider, json) {
  if (provider === 'anthropic') return (json?.content ?? []).map(c => c?.text ?? '').join('').trim();
  return String(json?.choices?.[0]?.message?.content ?? '').trim();
}

export async function help(rpc, serviceRpc, mine, body, fetchFn = fetch) {
  const id = String(body?.work_order ?? '').trim();
  const chat = conversation(body?.messages, body?.image);
  if (!id || !chat) return { status: 400, out: { error: 'Which work order, and what is the question?' } };
  const district = await rpc('ai_district_key_status', {}).catch(() => null);
  const c = choose(mine, district);
  if (!c) return { status: 200, out: { allowed: false, set_up: true, reason: NOT_SET_UP } };
  const gate = await rpc('wo_help_input', { p_id: id, p_vendor: c.vendor, p_model: c.model, p_personal: c.source === 'own' });
  if (!gate?.allowed) return { status: 403, out: gate ?? { allowed: false, reason: 'Not allowed.' } };
  let key = mine?.key;
  if (c.source === 'district') {
    const k = await serviceRpc('wo_help_key', { p_org: gate.org });
    if (!k?.key || k.model !== c.model || k.provider !== c.provider) return { status: 502, out: { error: 'The district\'s key could not be read. Ask whoever set it up to save it again.' } };
    key = k.key;
  }
  const req = request(c.provider, c.model, key, system(gate.input, body?.language === 'es' ? 'es' : 'en'), chat);
  if (!Object.values(ALLOWED).includes(req.url)) return { status: 500, out: { error: 'Not an allowed address.' } };
  const r = await fetchFn(req.url, { method: 'POST', headers: { 'Content-Type': 'application/json', ...req.headers }, body: JSON.stringify(req.body), signal: AbortSignal.timeout(60000) });
  if (!r.ok) {
    const why = r.status === 401 || r.status === 403 ? 'The key was not accepted.' : r.status === 429 ? 'The model is busy or the key is out of credit.' : `The model answered ${r.status}.`;
    return { status: 502, out: { error: why } };
  }
  const answer = answerText(c.provider, await r.json());
  if (!answer) return { status: 502, out: { error: 'The model had no answer this time. Try again.' } };
  return { status: 200, out: { allowed: true, answer, model: c.model, vendor: c.vendor, own_key: c.source === 'own' } };
}
