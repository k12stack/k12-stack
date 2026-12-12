# Security rules

These apply to every stack. A pull request that breaks one should not merge.

## Keys and secrets
- **No keys in code.** Not in JavaScript, HTML, SQL, tests or docs. `scripts/check-secrets.sh` runs on every pull request and fails if it finds a Google, Anthropic, OpenAI, GitHub, AWS or Supabase key, a JWT, or a private key.
- **Anything in a web page is public.** A key bundled into the app, or a Vercel setting the browser reads, can be copied by anyone who opens the page. Only the Supabase URL and publishable (anon) key belong in the browser, and they come from configuration, never from source.
- **Secret keys live in Supabase secrets** (`supabase secrets set ...`) and are used only by server code (Edge Functions). The Supabase service-role key never leaves the server.
- If a key is ever committed: rotate it first, then remove it. Removing it from the latest version doesn't remove it from history.

## Data access
- **Every write is a server function** that checks the signed-in person (`current_person_id()`) and, for official actions, `authorize()`. Tables have no insert or update policies.
- **Browsers run only the API** (0083). Supabase lets anon and authenticated run every new function by default. `_hand_functions_to_app()`, called at the end of every migration, closes the internal ones: event handlers (`_on_`), sweeps, trigger functions, underscore helpers that no policy or view uses, and the names in `_internal_functions()`. Without a session, only `current_org()` and `public_*` portal functions run. `core/tests/orgs.test.sql` checks this against a stub that copies Supabase's defaults.
- **What a browser may call is a reviewed list** (`core/tests/api_surface.json`, task 12). `core/tests/api_surface.test.sql` fails when a migration changes what `anon` or `authenticated` can run; rebuild the list with `node scripts/api-surface.mjs <database>` and review the diff. `app/tests/api.test.mjs` fails if the app calls a function not on it. `docs/audits/api-unused.md` lists callable functions the app never names, for the owner to review.
- **Every table has row-level security**, in `public` and `ops` alike (`core/tests/rls_everywhere.test.sql`; 0109 closed the last one, `ops.cleanup_runs`). Staff read operational data on a need-to-know basis (0217): a record is read by the staff of the stack that owns it, the departments and people named on it, and the chief over them (`app_staff`, `dept_staff`, `module_staff`, `office_staff`, `dept_head`, `core_admin`, `legal_staff`, `sis_reader`). Nine tables stay readable by every employee, listed with reasons in 0217. `core/tests/need_to_know_demo.test.sql` fails if a table is opened to every employee again. The employee ID is not in the staff directory (0208): the browser's grant on `people` is a column list without it, and `employee_id_of()` gives it to Human Resources, Payroll, the superintendent and its owner. Trustees and the System Architect read no operational records; private items (AI intake drafts) are visible only to their author.
- **The browser sends the person's own sign-in token**, not the anon key, on every call after sign-in. Roles come from the database, never from the browser.
- **Signed-out visitors can't call any function.** New functions are revoked from `public` and `anon` in their migration and granted to `authenticated` only when the app needs them. Jobs like `facilities_sweep()` are server-only.

## AI
- **Models run on the server**, in an Edge Function, as the signed-in person. On a district server the default is a local model (Ollama), so nothing leaves the building.
- **AI drafts; people decide.** Model output is a draft (`wo_drafts`) until a person confirms it. The database re-checks every field and drops anything it doesn't recognize, so a confused or manipulated model can't assign, approve or schedule anything.
- **What people say is data.** Transcripts are fenced in the prompt and capped at 2,000 characters. Intake is rate-limited per person (`settings.intake_drafts_per_hour`).
- **Accuracy is measured.** `wo_drafts.changed_fields` records what people corrected.
- **Public information (0179).** A suggestion is a stored draft that names its maker (keyword rules, or a vendor and model). The database decides whether a model may be asked (`ai_check`) and hands over the least text that does the job: the request's words, and a found item's title, kind, sender and date. Who asked never leaves. An item that looks like student, personnel, legal or security material is not sent unless the district sets `pir_ai_flagged_items` to `policy`. Answers are checked field by field; a model can add a flag, never remove one, and cannot search, decide, withhold, release or close.

- **A person's own AI key (0201).** Stored in `ai_personal_keys`, encrypted with the district's key (vault secret `k12_sis_key`), never shown again: the browser sees the provider, the model and the last four characters. `ai_my_key()` returns the key only to its owner, for the drafting services that run as that person; every save, removal and use is in the audit log. A district turns personal keys off with the setting `ai_personal_keys`.
- **Nothing identifying goes to a model (Elevate, 0203).** `_elv_redact` removes names (the visit's people become their part), staff names, campuses, emails, phone numbers and IDs from every text before it is sent, with either key; recordings are never sent.

## Connections (0080)
- **Two keys.** A connection works only when the System Architect turns it on (Core › Connections) and district policy lists it in `ai.connectors` with the data it may receive. The server checks both on every call; turning either off stops it at once.
- **Public settings only.** Connection settings accept only each kind's public fields (client ids, tenant, addresses); anything that looks like a credential is refused. Secrets live in Supabase secrets: `LTI_PRIVATE_JWK`, `CANVA_CLIENT_SECRET`, `TOKEN_ENCRYPTION_KEY`.
- **LTI 1.3.** Launches are single use and expire in five minutes; the redirect must be one the tool registered. Tools prove who they are with a signed client assertion checked against their published keys; access tokens last an hour and only their hash is stored. Tools see a pseudonymous id per tool, not names or email, unless the Architect turns that on. Student launches need the district's contract on file. Scores never enter the gradebook until a teacher accepts them.
- **Canva tokens** are encrypted in the Edge Function (AES-GCM) before they reach the database, in a table no browser can read.
- **The Claude connector** signs in through Supabase Auth's OAuth 2.1 server and runs every call as the teacher. It is for teachers and curriculum staff only, returns no student names, saves drafts only, and passes `ai_check`. The Architect can limit it to approved OAuth client ids.
- **Browser policy (vercel.json).** The pickers need Google's scripts and frames, Microsoft sign-in, and posting to SharePoint for the Microsoft picker. Nothing else was opened.

## Post-quantum readiness
Student and staff records are kept for decades, so traffic and stored data recorded today must stay private if a future quantum computer breaks today's public-key cryptography. These rules keep K12 Stack ready (audit, 2026-12-11).

- **Connections use hybrid post-quantum key exchange.** Every K12 Stack address and both Supabase API hosts negotiated X25519MLKEM768 on 2026-12-11 (Cloudflare Radar's post-quantum test); Vercel and Supabase provide it. Put no proxy, CDN or load balancer in front of them, or in front of a district server, unless it offers a hybrid ML-KEM group in TLS 1.3. Check a new address with that test before it goes live.
- **Database connections check the certificate.** Code that connects to Postgres directly uses verify-full with the Supabase CA (or the district server's CA): never `sslmode=require`, `rejectUnauthorized: false` or a skipped hostname check. Localhost is the only exception.
- **Stored secrets use 256-bit keys.** Seal student and other restricted text only with `sis_encrypt` (AES-256 with a SHA-256 key derivation from 0212); never call `pgp_sym_encrypt` directly, because its default is AES-128 with SHA-1. Edge Functions encrypt with AES-256-GCM and refuse a key that isn't 32 bytes, as `canva.js` does. The network collector's SNMPv3 privacy protocol should be AES-256.
- **Hashes are SHA-256 or stronger.** Document seals, token hashes and PKCE use SHA-256. Add no MD5 or SHA-1, including in pgcrypto options.
- **Algorithms can be changed later.** Stored ciphertext carries its own algorithm (pgcrypto packets do, and `_sis_cipher()` reads it), so older data can be found and sealed again. Keep each algorithm choice in one helper, not at every call site. When an algorithm changes, older data stays readable while it is sealed again, and rewriting live data needs the owner's yes: the re-seal runs as a dry run by default (`sis_reencrypt_aes256`, 0212).
- **Signatures fixed by a standard follow the standard.** LTI 1.3 requires RS256, Supabase signs sessions with ES256, and the district's document seal is an RSA 2048 PDF signature (0206). Both are classical and move when the standard or vendor offers ML-DSA. Adding a long-lived classical signature of our own (for example, one meant to prove an archived record decades from now) needs a line in docs/backlog.md saying how it will move.
- **Keep crypto libraries current.** TLS and encryption come from the platform: Deno, Node, the browser, OpenSSL in the collector and gateway images, and the vendored supabase-js. Update them; don't pin old versions.

## Data in the cloud
- Development and demo projects use synthetic data only. Real staff and student records run on the district's own server.
- Before real data goes anywhere: district IT security review and a data processing agreement.

## Edge Functions
Who may call each one and how it proves it (task 13, reviewed 2026-12-01). `supabase/config.toml` holds the
`verify_jwt` setting for each, so it is in the repository and not only in the dashboard.

| Function | Deployed (dev project, 2026-12-01) | Who calls it | How the caller is checked | verify_jwt |
|---|---|---|---|---|
| `email-send` | yes | pg_cron every minute, and the database when an email is queued | Nobody is checked, by design: it sends only rows already in `email_outbox`, queued by server functions that did their own authority checks. A run claims each row with a conditional update (`status = 'Queued'` → `'Sending'`), so two runs at once can't send the same email; Resend also gets the row id as its idempotency key. Calling it only sends sooner. | false |
| `sms-send` | yes | pg_cron every minute | As `email-send`, on `sms_outbox`, with the same claim. Twilio has no idempotency key, so the claim is the only guard against a double text. | false |
| `push-send` | no (the App phase 8, 0222) | pg_cron every minute, and the database when a push is queued; a browser's GET for the public key | As `sms-send`, on `push_outbox`. It calls only a browser maker's push service (`endpointOk`, and the same rule when the address is saved), encrypts each message for one browser (RFC 8291) and signs with the VAPID key (RFC 8292). A message is the stack's name and the kind of ask; no record text is queued. A GET returns only the public key. | false |
| `net-collector` | yes | A district's network collector | `/enroll` takes a one-time setup code that expires; after that every call carries `Collector <id>.<secret>`, checked against the stored hash, and a revoked collector is refused. | false |
| `energy-gateway` | no (Energy phase 3, 0165) | A district's on-site energy gateway | As `net-collector`: `/enroll` takes a one-time setup code that expires; after that every call carries `Gateway <id>.<secret>`, checked against the stored hash, and a removed gateway is refused. It is read only: no route returns a value to write to a building, and the database has nowhere to keep one. | false |
| `wo-intake` | no | A signed-in person in the app | Supabase checks the session; the function passes the person's token through, so the database checks them again and only saves a draft. | true |
| `lti` | no | LTI 1.3 tools | Signed client assertions checked against the tool's published keys; launches single use, five minutes. See Connections above. | false |
| `mcp` | no | Claude, as a signed-in teacher | The person's token on every call, checked by the database. | false |
| `canva` | no | Canva's OAuth callback, and the person | `/start` and `/design` check the person; the callback checks the OAuth state. | false |
| `oneroster-pull` | no (Wave 1, ID-04 to ID-06) | The person, and a scheduler | `/credentials` and `/rosters` pass the person's token to the database, which checks them (`save_connection_address`, `oneroster_import`); `/scheduled` refuses unless `KICK_SECRET` is set and matches `x-k12-kick`. Credentials are encrypted in `connection_tokens`; bearer tokens are never stored. | false |
| `signatures` | no (0204) | A signer's browser (`?do=file`), and the database (`?do=seal`) | `?do=file` asks the database as the link holder (`public_signature_file`, anon key): the link's hash, its envelope's state and the signer's identity check decide; the function only fetches the bytes it was told it may, with the service key. `?do=seal` refuses unless `KICK_SECRET` matches `x-k12-kick`, then seals only envelopes the database lists as completed and unsealed; `signature_seal_done` refuses a file stored anywhere but `<org>/<envelope>/sealed-<sha256>.pdf`, and a digital seal that is not the district's. The seal functions are granted to `service_role` only. The district's seal key (0206) is kept encrypted with the district's encryption key and read only by the service role to sign; staff see the certificate, never the key. | false |

Only the database starts a send run (Wave 1, CM-01, 0146): `email-send`, `sms-send` and `push-send` refuse a call without the
shared secret in `x-k12-kick` once `KICK_SECRET` is set on the functions (`supabase/functions/_shared/kick.js`). The
database sends it from Vault on every call (`_kick_headers()`, secret `k12_kick_secret`). **Owner step:** store the
same random value as the Vault secret `k12_kick_secret` and as the Edge Function secret `KICK_SECRET`. Until both are
set nothing changes, and anyone who knows the address can still make a run happen sooner (it sends nothing extra).

The six functions not deployed (`wo-intake`, `lti`, `mcp`, `canva`, `oneroster-pull`, `signatures`) are the owner's call: deploy each with its
secrets, or leave it off. Until then the screens that use them can't work on the demo.

## Leaked-password protection (Supabase advisor)
Not turned on, by the owner's decision (2026-12-01): sign-in is Google only, so there are no K12 Stack passwords to check, and the feature needs a paid Supabase plan. Revisit if password sign-in is ever added.
