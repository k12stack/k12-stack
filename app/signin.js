// One set of "Continue with ..." buttons for every sign-in screen (Wave 1, ID-01 and ID-03).
// ClassLink and Clever are OpenID Connect providers added to Supabase Auth as custom providers, `custom:classlink` and
// `custom:clever` (https://supabase.com/docs/guides/auth/custom-oauth-providers, read 2026-12-03). Supabase's settings
// endpoint is not documented to list custom providers, so the deployment names the ones it turned on in
// window.K12_CONFIG.customProviders (e.g. ["classlink"]); otherwise their buttons say "not connected in this demo".
// A provider the project has not turned on says "Not connected in this demo" instead of failing at the provider.
// Supabase reports which providers are on at /auth/v1/settings (external.<id>). Microsoft is `azure` and needs the
// `email` scope (https://supabase.com/docs/guides/auth/social-sign-in/auth-azure, read 2026-12-03).
import { sb, esc, toast, within } from './ui.js';

const cfg = (typeof window !== 'undefined' && window.K12_CONFIG) || {};
export const PROVIDERS = [
  { id: 'google', label: 'Google' },
  { id: 'azure', label: 'Microsoft', scopes: 'email' },
  { id: 'classlink', label: 'ClassLink', provider: 'custom:classlink', custom: true },
  { id: 'clever', label: 'Clever', provider: 'custom:clever', custom: true },
];
const customOn = id => Array.isArray(cfg.customProviders) && cfg.customProviders.includes(id);

let enabled;
export async function enabledProviders() {
  if (enabled) return enabled;
  const on = {};
  if (!/^https:\/\//.test(cfg.supabaseUrl || '')) { for (const p of PROVIDERS) on[p.id] = p.id === 'google'; return enabled = on; }
  for (const p of PROVIDERS) if (p.custom) on[p.id] = customOn(p.id);
  try {
    // Six seconds at most, so the page never waits on it: with no answer the buttons that worked before show, and the next screen asks again
    const ext = (await within(fetch(`${cfg.supabaseUrl}/auth/v1/settings`, { headers: { apikey: cfg.supabaseKey } }).then(r => { if (!r.ok) throw new Error('settings'); return r.json(); }), 6, 'No answer.')).external || {};
    for (const p of PROVIDERS) if (!p.custom) on[p.id] = !!ext[p.id];
    return enabled = on;
  } catch { for (const p of PROVIDERS) if (!p.custom) on[p.id] = p.id === 'google'; return on; }
}

// The buttons. The first enabled provider is the primary one. ways: the ones a district's students use (0690, public_sign_in_ways),
// which can hold the district's own service; without it, every one this server knows.
export async function providerButtons(ways = null) {
  const known = await enabledProviders(), list = ways ? ways.filter(w => w.id !== 'email').map(w => ({ ...PROVIDERS.find(p => p.id === w.id), id: w.id, label: w.label, provider: w.provider, custom: /^custom:/.test(w.provider) })) : PROVIDERS;
  const on = ways ? Object.fromEntries(list.map(p => [p.id, p.custom || known[p.id]])) : known;
  let first = true;
  return list.map(p => {
    if (!on[p.id]) return `<button class="ghost big" type="button" disabled data-provider="${esc(p.id)}" title="The district has not connected ${esc(p.label)} yet">Continue with ${esc(p.label)} (not connected in this demo)</button>`;
    const cls = first ? 'primary big' : 'big'; first = false;
    return `<button class="${cls}" type="button" data-provider="${esc(p.id)}" data-via="${esc(p.provider || p.id)}">Continue with ${esc(p.label)}</button>`;
  }).join('');
}

// Wire every enabled button inside root. before() runs first (to remember where the visitor was headed).
export function wireProviders(root, before) {
  root.querySelectorAll('button[data-provider]:not([disabled])').forEach(b => b.addEventListener('click', async () => {
    const p = PROVIDERS.find(x => x.id === b.dataset.provider);
    before?.();
    const { error } = await sb.auth.signInWithOAuth({ provider: b.dataset.via,
      options: { redirectTo: location.origin + '/', ...(p?.scopes ? { scopes: p.scopes } : {}) } });
    if (error) toast("We couldn't open that sign-in just now. Try again in a moment, or sign in another way.", 'bad');
  }));
}
