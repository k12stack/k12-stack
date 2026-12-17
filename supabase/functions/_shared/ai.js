// Which model a call may use, and the screen in front of it (policy R1 to R7, migration 0271). Shared by every service
// that sends district data to a model: pir-assist, elevate-assist, wo-intake, wo-help.
//   rpc(name, args)        runs as the signed-in person: the database says who they are and which district (ai_route)
//   serviceRpc(name, args) runs with the service key; used only for ai_key_for_call, for the district ai_route named
// Order: the district's own internal model server (R5); the district's own key (R1); the person's own key, only where
// the district hasn't turned personal keys off and the feature takes them; the deployment's own model settings, only on a
// district's own server (K12_DISTRICT_SERVER=true). On the shared hosted server a district with no key of its own gets
// no model: one key for every district is what K12-SEC-034 found.
// The district and the person always come from ai_route, never from the request, so one district's request can only
// ever read that district's key (R2).
import { logEntry } from './outbound.js';
import { provider } from './providers.js';

const VENDOR = { anthropic: 'Anthropic', openai: 'OpenAI', ollama: 'District' };
const AI_SETTINGS = ['LLM_PROVIDER', 'LLM_MODEL', 'LLM_VENDOR', 'OLLAMA_URL', 'ANTHROPIC_API_KEY', 'OPENAI_API_KEY', 'OPENAI_BASE_URL'];
// The deployment's settings with the AI ones replaced: a deployment key never rides along with a district's choice.
export const over = (env, vals) => k => (k in vals ? (vals[k] ?? '') : AI_SETTINGS.includes(k) ? '' : env(k));

export const NO_KEY = 'Your district has not saved its own AI key or connected its own model server, so no model is used. A chief, the CTO, the privacy officer or the Superintendent can add one.';

// sources: which of 'internal', 'district', 'personal' this feature can use (all three by default; personal is skipped
// where the district has turned personal keys off).
export async function route(rpc, serviceRpc, env, { personal = false, sources = ['internal', 'district', 'personal'] } = {}) {
  const r = await rpc('ai_route', {}).catch(() => null);
  if (!r?.allowed) return { none: r?.reason ?? 'Sign in with your own staff account.' };
  const fromDb = source => serviceRpc('ai_key_for_call', { p_org: r.org, p_person: r.person, p_source: source }).catch(() => null);
  if (sources.includes('internal') && r.internal?.set) {
    const k = await fromDb('internal');
    if (k?.url && k?.model) {
      const vals = k.api === 'openai'
        ? { LLM_PROVIDER: 'openai', OPENAI_BASE_URL: k.url, OPENAI_API_KEY: k.key || 'none', LLM_MODEL: k.model, LLM_VENDOR: VENDOR.ollama }
        : { LLM_PROVIDER: 'ollama', OLLAMA_URL: k.url, LLM_MODEL: k.model, LLM_VENDOR: VENDOR.ollama };
      return { source: 'internal', org: r.org, internal: k.url, env: over(env, vals) };
    }
  }
  if (sources.includes('district') && r.district?.has_key) {
    const k = await fromDb('district');
    if (k?.key && k.provider in VENDOR && k.provider !== 'ollama') return { source: 'district', org: r.org, internal: null,
      provider: k.provider, model: k.model, key: k.key,
      env: over(env, { LLM_PROVIDER: k.provider, LLM_MODEL: k.model, LLM_VENDOR: VENDOR[k.provider], ANTHROPIC_API_KEY: k.key, OPENAI_API_KEY: k.key }) };
  }
  if (personal && sources.includes('personal') && r.personal?.allowed && r.personal?.has_key) {
    const k = await fromDb('personal');
    if (k?.key && k.provider in VENDOR && k.provider !== 'ollama') return { source: 'personal', org: r.org, internal: null,
      provider: k.provider, model: k.model, key: k.key, base_url: k.base_url || null,
      env: over(env, { LLM_PROVIDER: k.provider, LLM_MODEL: k.model, LLM_VENDOR: `${VENDOR[k.provider]} (own key)`, ANTHROPIC_API_KEY: k.key, OPENAI_API_KEY: k.key, OPENAI_BASE_URL: k.base_url || '' }) };
  }
  if (env('K12_DISTRICT_SERVER') === 'true') return { source: 'deployment', org: r.org, internal: env('OLLAMA_URL') || null, env };
  return { none: NO_KEY };
}

// What the screen did (never the text) goes to the district's AI log (ai_use_log, through ai_outbound_note).
export const noter = (rpc, feature, who) => s => {
  if (s.destination === 'internal' && s.allowed && !Object.keys(s.removed).length) return;
  Promise.resolve(rpc('ai_outbound_note', logEntry(feature, who(), s))).catch(() => null);
};

// Which phrases in a text are the names of this district's own people (ai_names_in_text, 0271, service key only). The
// district comes from ai_route, never the request, so only that district's names are ever looked at (R2). It returns only
// phrases that were already in the text. A failure gives null, and the screen then refuses the call.
export const namesIn = (serviceRpc, org) => async text => {
  if (!org) return null;
  const r = await serviceRpc('ai_names_in_text', { p_org: org, p_text: String(text ?? '') });
  if (!Array.isArray(r)) throw new Error('No answer from the name check.');
  return r;
};

// The model a feature may use right now, behind the gate, or null with why. own: true when it is the person's own key.
export async function modelFor(rpc, serviceRpc, env, feature, { personal = false, sources, fetchFn, maxTokens } = {}) {
  const r = await route(rpc, serviceRpc, env, { personal, sources });
  if (r.none) return { p: null, why: r.none };
  let p = null;
  p = provider(r.env, fetchFn, r.internal, { maxTokens, onScreen: noter(rpc, feature, () => p), findNames: namesIn(serviceRpc, r.org) });
  if (!p) return { p: null, why: 'The model settings could not be used: the address is not an allowed AI service.' };
  if (r.source === 'personal') p.own = true;
  return { p, source: r.source };
}
