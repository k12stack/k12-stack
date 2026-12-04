// One set of "Continue with ..." buttons for every sign-in screen (Wave 1, ID-01 and ID-03).
// A provider the project has not turned on says "Not connected in this demo" instead of failing at the provider.
// Supabase reports which providers are on at /auth/v1/settings (external.<id>). Microsoft is `azure` and needs the
// `email` scope (https://supabase.com/docs/guides/auth/social-sign-in/auth-azure, read 2026-12-03).
import { sb, esc, toast } from './ui.js';

const cfg = (typeof window !== 'undefined' && window.K12_CONFIG) || {};
export const PROVIDERS = [
  { id: 'google', label: 'Google' },
  { id: 'azure', label: 'Microsoft', scopes: 'email' },
];

let enabled;
export async function enabledProviders() {
  if (enabled) return enabled;
  enabled = {};
  if (!/^https:\/\//.test(cfg.supabaseUrl || '')) { for (const p of PROVIDERS) enabled[p.id] = p.id === 'google'; return enabled; }
  try {
    const r = await fetch(`${cfg.supabaseUrl}/auth/v1/settings`, { headers: { apikey: cfg.supabaseKey } });
    const ext = (await r.json()).external || {};
    for (const p of PROVIDERS) enabled[p.id] = !!ext[p.id];
  } catch { for (const p of PROVIDERS) enabled[p.id] = p.id === 'google'; }   // offline: what worked before
  return enabled;
}

// The buttons. The first enabled provider is the primary one.
export async function providerButtons() {
  const on = await enabledProviders();
  let first = true;
  return PROVIDERS.map(p => {
    if (!on[p.id]) return `<button class="ghost big" type="button" disabled data-provider="${p.id}" title="The district has not connected ${esc(p.label)} yet">Continue with ${esc(p.label)} (not connected in this demo)</button>`;
    const cls = first ? 'primary big' : 'big'; first = false;
    return `<button class="${cls}" type="button" data-provider="${p.id}">Continue with ${esc(p.label)}</button>`;
  }).join('');
}

// Wire every enabled button inside root. before() runs first (to remember where the visitor was headed).
export function wireProviders(root, before) {
  root.querySelectorAll('button[data-provider]:not([disabled])').forEach(b => b.addEventListener('click', async () => {
    const p = PROVIDERS.find(x => x.id === b.dataset.provider);
    before?.();
    const { error } = await sb.auth.signInWithOAuth({ provider: p.id,
      options: { redirectTo: location.origin + '/', ...(p.scopes ? { scopes: p.scopes } : {}) } });
    if (error) toast(error.message, 'bad');
  }));
}
