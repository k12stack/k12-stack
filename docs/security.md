# Security rules

These apply to every stack. A pull request that breaks one should not merge.

## Keys and secrets
- **No keys in code.** Not in JavaScript, HTML, SQL, tests or docs. `scripts/check-secrets.sh` runs on every pull request and fails if it finds a Google, Anthropic, OpenAI, GitHub, AWS or Supabase key, a JWT, or a private key.
- **Anything in a web page is public.** A key bundled into the app, or a Vercel setting the browser reads, can be copied by anyone who opens the page. Only the Supabase URL and publishable (anon) key belong in the browser, and they come from configuration, never from source.
- **Secret keys live in Supabase secrets** (`supabase secrets set ...`) and are used only by server code (Edge Functions). The Supabase service-role key never leaves the server.
- If a key is ever committed: rotate it first, then remove it. Removing it from the latest version doesn't remove it from history.

## Data access
- **Every write is a server function** that checks the signed-in person (`current_person_id()`) and, for official actions, `authorize()`. Tables have no insert or update policies.
- **Every table has row-level security.** Staff (levels 1 to 5) read operational data; trustees and the System Architect do not; private items (AI intake drafts) are visible only to their author.
- **The browser sends the person's own sign-in token**, not the anon key, on every call after sign-in. Roles come from the database, never from the browser.
- **Signed-out visitors can't call any function.** New functions are revoked from `public` and `anon` in their migration and granted to `authenticated` only when the app needs them. Jobs like `facilities_sweep()` are server-only.

## AI
- **Models run on the server**, in an Edge Function, as the signed-in person. On a district server the default is a local model (Ollama), so nothing leaves the building.
- **AI drafts; people decide.** Model output is a draft (`wo_drafts`) until a person confirms it. The database re-checks every field and drops anything it doesn't recognize, so a confused or manipulated model can't assign, approve or schedule anything.
- **What people say is data.** Transcripts are fenced in the prompt and capped at 2,000 characters. Intake is rate-limited per person (`settings.intake_drafts_per_hour`).
- **Accuracy is measured.** `wo_drafts.changed_fields` records what people corrected.

## Data in the cloud
- Development and demo projects use synthetic data only. Real staff and student records run on the district's own server.
- Before real data goes anywhere: district IT security review and a data processing agreement.
