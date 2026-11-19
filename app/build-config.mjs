// Vercel build step: writes app/config.js from two environment variables.
// SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY (the publishable/anon key, which is safe in a browser
// because row-level security protects the data). Never put a secret or service-role key here.
import { writeFileSync } from 'node:fs';
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_PUBLISHABLE_KEY || '';
if (/service_role|sb_secret_/.test(key)) { console.error('Refusing to publish a secret key. Use the publishable (anon) key.'); process.exit(1); }
writeFileSync(new URL('./config.js', import.meta.url), `window.K12_CONFIG = ${JSON.stringify({ supabaseUrl: url, supabaseKey: key })};\n`);
console.log(url ? 'app/config.js written for ' + url : 'app/config.js written without a database (set SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY)');
