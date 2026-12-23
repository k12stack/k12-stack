// Vercel build step.
// 1. Writes app/config.js from environment variables: SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (the
//    publishable/anon key, which is safe in a browser because row-level security protects the data). Never put a
//    secret or service-role key here. DISTRICT_SIGNUP=open also offers the screen where a new district signs up.
// 2. Copies only what the browser needs into public/, which is what Vercel serves. Migrations, seeds, tests, docs,
//    scripts and the prototype stay in the repository and are never published.
import { writeFileSync, cpSync, rmSync, mkdirSync, existsSync } from 'node:fs';
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_PUBLISHABLE_KEY || '';
if (/service_role|sb_secret_/.test(key)) { console.error('Refusing to publish a secret key. Use the publishable (anon) key.'); process.exit(1); }
writeFileSync(new URL('./config.js', import.meta.url), `window.K12_CONFIG = ${JSON.stringify({ supabaseUrl: url, supabaseKey: key, districtSignup: process.env.DISTRICT_SIGNUP === 'open' })};\n`);
console.log(url ? 'app/config.js written for ' + url : 'app/config.js written without a database (set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY)');

const root = new URL('../', import.meta.url);
const out = new URL('../public/', import.meta.url);
rmSync(out, { recursive: true, force: true });
const privatePath = /[\\/](tests?|node_modules)([\\/]|$)|build-config\.mjs$|\.(sql|md|sh)$/i;
cpSync(new URL('app/', root), new URL('app/', out), { recursive: true, filter: p => !privatePath.test(p) });
// The browser modules the app imports from outside app/
for (const f of ['stacks/manifest.js', 'stacks/shared.js', 'stacks/rentals/index.js']) {
  if (!existsSync(new URL(f, root))) { console.error('Missing ' + f); process.exit(1); }
  mkdirSync(new URL(f.replace(/[^/]+$/, ''), out), { recursive: true });
  cpSync(new URL(f, root), new URL(f, out));
}
// The stack list as JSON, for k12stack.org (WEB scripts/sync-manifest.mjs), so the website shows what the demo runs.
const { default: manifest } = await import(new URL('stacks/manifest.js', root));
writeFileSync(new URL('stacks/manifest.json', out), JSON.stringify(manifest, null, 2) + '\n');
console.log('public/ holds app/ and the stack modules it loads; nothing else is served');
