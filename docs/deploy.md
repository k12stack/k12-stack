# Deploy K12 Stack: GitHub, Supabase, Vercel

Plan: GitHub holds the code. Supabase is the database (Postgres) with sign-in and file storage. Vercel hosts the web app and redeploys on every push. Use these cloud services for development, demos and pilots with **synthetic data only**. A district's production install runs the same stack on its own server (self-hosted Supabase in Docker), so student and staff records stay behind the district firewall.

Before you publish anything:
- **Ownership.** If any of this was built on district time or equipment, confirm with district counsel who owns it (board policy on employee-created works) before you make the repository public.
- **License.** Pick one. Apache-2.0 is permissive and includes a patent grant. AGPL-3.0 requires anyone who hosts a modified version to share their changes. Add the matching `LICENSE` file when you create the repository.

---

## 1. GitHub (about 10 minutes)
1. Sign in at github.com. Optional: create an organization named `k12-stack`, so the project isn't tied to a personal account.
2. Click **New repository**. Name it `k12-stack` and choose **Private** for now; you can make it public later. Add a license if you've chosen one. Don't add a README; one is included.
3. Upload the files, using either method:
   - **Browser:** open the new repository and click **uploading an existing file**. Unzip `k12-stack.zip` and drag in everything inside the `k12-stack` folder (not the folder itself). Commit.
   - **Command line:**
     ```
     cd k12-stack
     git init
     git add .
     git commit -m "K12 Stack: prototype, brief, Core schema"
     git branch -M main
     git remote add origin https://github.com/YOUR-ACCOUNT/k12-stack.git
     git push -u origin main
     ```
4. **Let Claude work in the repository:** connect GitHub in your Claude settings, and give the Claude GitHub App access to `k12-stack`. After that, a new chat can open the repository, read `CLAUDE.md` and push changes on a branch for you to review.

## 2. Supabase (about 15 minutes)
1. Sign in at supabase.com with your GitHub account. Click **New project** and name it `k12-stack-dev`.
2. Pick a US region. Set a strong database password and keep it in a password manager.
3. When the project is ready, open **SQL Editor**, paste in all of `supabase/migrations/0001_core.sql`, and click **Run**. Then do the same with `0002_core_services.sql`, `0003_procurement_finance_facilities.sql`, `0004_facilities_operations.sql`, `0005_table_grants.sql`, `0006_facility_rentals.sql`, `0007_capital_projects.sql`, `0008_core_admin.sql`, `0009_stack_launcher.sql` and `0010_capital_phase2.sql` (explicit access: nothing for signed-out visitors, read-only for signed-in staff). Always run migrations in number order. Turn on **pg_cron** (Database → Extensions) before `0004` so the hourly Facilities sweep is scheduled. It creates the Core tables, the security rules and the append-only audit log. (It has been tested on Postgres 16.)
   - CLI alternative:
     ```
     npm i -g supabase
     supabase login
     supabase link --project-ref YOUR-REF
     supabase db push
     ```
4. Open **Project Settings → API** and copy:
   - **Project URL** and the **anon / publishable key.** These are safe in the browser because row-level security protects the data.
   - **The service role / secret key.** It bypasses all security, so it goes only into server settings (Vercel environment variables). Never put it in code, GitHub or the browser.
5. Under **Authentication**, keep email sign-in for development. For a district pilot, add **Azure (Microsoft Entra ID)** or **Google** sign-in so staff use their district accounts.
6. Under **Storage**, create a private bucket named `documents` for board minutes, contracts and policies. Each file's SHA-256 goes in the `documents` table.

### Demo project
In a demo project only, load the demo district after the migrations with `scripts/load-demo.sh <connection string>` (it runs `supabase/seed/demo.sql`, then the IT, network, cybersecurity, hiring and campus seed files in order), then turn on **Authentication › Sign In / Providers › Allow anonymous sign-ins**. Visitors land on the stacks (as on k12stack.org), open one, and can switch between that stack's demo roles (clerk, manager, director) to see approvals and separation of duties work. There are no passwords. The seed loads reference data, then runs real workflows through the server functions (requisitions, POs, invoices, a payment run, work orders, inspections, bookings, project commitments) so every screen starts with realistic data. Running it again is safe: the workflows run only once. The seed turns on `demo_mode`; a district's real project leaves it off, and demo logins stop working the moment it's off.

### Loading a real district
Sign in as the System Architect and use **Core › Import** with the templates in `templates/`: org chart, job titles, people, approval paths, settings, then each stack's data. Every file is checked before anything is saved.

### AI intake (optional)
The `wo-intake` Edge Function turns spoken reports into work order drafts. Keys go in Supabase secrets, never in code or Vercel:
```
supabase secrets set LLM_PROVIDER=anthropic LLM_MODEL=<model name> ANTHROPIC_API_KEY=<key> ALLOWED_ORIGIN=https://<your-app>.vercel.app
supabase functions deploy wo-intake
```
On a district server use `LLM_PROVIDER=ollama` and `OLLAMA_URL` instead, so nothing leaves the building. Without a model, intake still saves a blank draft for the person to fill in.

Read docs/security.md before connecting anything.

### Connections (optional, 0080)
Deploy the three functions without Supabase's JWT check (each checks the caller itself):
`supabase functions deploy lti --no-verify-jwt`, `supabase functions deploy mcp --no-verify-jwt`, `supabase functions deploy canva --no-verify-jwt`.
- **Outside tools (LTI 1.3):** `node scripts/lti-key.mjs` prints the key. Set `LTI_PRIVATE_JWK`, `LTI_ISSUER=https://<project>.supabase.co/functions/v1/lti` and `APP_URL` (the website's address, whose `/app/lti-launch.html` finishes a launch). Then follow the switch-on steps, and the steps to change the key, in docs/work-orders/2026-12-24-outside-tools.md.
- **Claude connector:** in Supabase, Authentication › OAuth Server: enable it, set the authorization path to `/app/oauth-consent.html` and allow dynamic client registration. Set `MCP_RESOURCE_URL=https://<project>.supabase.co/functions/v1/mcp`. Teachers add that address as a custom connector in Claude.
- **Canva:** create an integration in Canva's Developer Portal with redirect `https://<project>.supabase.co/functions/v1/canva/callback`. Set `CANVA_CLIENT_ID`, `CANVA_CLIENT_SECRET`, `CANVA_REDIRECT_URI`, `TOKEN_ENCRYPTION_KEY` (32 random bytes, base64: `openssl rand -base64 32`), `APP_URL` and `ALLOWED_ORIGIN`.
- **Google Drive and Microsoft 365 pickers:** only public client settings, entered in Core › Connections (see the setup note on each).
Then the Chief of Staff lists the connections and the data each may receive in Legal settings (`ai.connectors`). Nothing opens until both are done.

### Public Information drafting service (optional, 0179)
`supabase functions deploy pir-assist --no-verify-jwt`. It runs every call as the signed-in person and needs no service key. With nothing else set, keyword rules make every suggestion. To use a model set `LLM_PROVIDER` (`ollama`, `anthropic` or `openai` for any chat-completions server), `LLM_MODEL`, the matching `OLLAMA_URL` or key, and `LLM_VENDOR` if the district recorded the vendor under another name. The model is used only when that vendor passes the district's AI policy (`ai_check`). Not deploying it changes nothing a person can do: the screens fall back to keyword rules.

`supabase functions deploy elevate-assist --no-verify-jwt` gives an observer drafting help on their own draft visit (Elevate, 0197). It uses the same model settings as `pir-assist`, runs as the signed-in person and holds no service key. Visit notes go to a model only when the district's `elevate_ai_visits` setting is `policy` and `ai_check` approves the vendor, the model, the use and the data (personnel records; anything about a student only to a district-hosted model). Not deploying it changes nothing a person can do: keyword rules in the database make every suggestion.

`supabase functions deploy teacher-draft --no-verify-jwt` gives a teacher a first draft of quiz questions, a rubric or feedback (0687). It runs as the signed-in teacher and the database checks each ask. It uses only the district's own AI key or model server (Settings, Integrations), never a person's own key. It needs `SUPABASE_SERVICE_ROLE_KEY` (to read that key) and `ALLOWED_ORIGIN`. Until it is deployed, the setting `lms_teacher_drafts` stays off, and the buttons say why. A student's work is never sent.

Who an email comes from (`email-send`): hiring mail from `EMAIL_FROM_ADDRESS`, substitute mail from `SUB_FROM_ADDRESS`, everything else from `EMAIL_NOTICE_FROM_ADDRESS`. Not set, notices come from `EMAIL_FROM_ADDRESS` as before. Verify the address's domain with the mail service first. Every timer and what it sends: docs/timed-jobs.md.

Class notices (0686) add no service. Their run is in the database every 15 minutes, their email waits in the same line as every other email (`email-send`), and a browser that a student or a parent turned on is told through `push-send`.

### Public Information connector service (optional, 0178)
`supabase functions deploy pir-discovery --no-verify-jwt` (it checks each caller in the database). It needs `TOKEN_ENCRYPTION_KEY` and `ALLOWED_ORIGIN`. Until it is deployed, a search of Microsoft 365 waits where it was asked and a health check says the service did not answer; searching the records inside K12 Stack needs no function. On the simulator it never leaves the function. For a district's own tenant: register an application in Microsoft Entra with the read-only application permissions shown on the Connectors screen, have the tenant's administrator consent, enter the tenant and application ids and then the client secret on that screen, and list `microsoft_365_discovery` with `mail` and `files` in `ai.connectors`. It has not been run against a live tenant.

### Public Information release service (needed before records are sent, 0371)
`supabase functions deploy pir-release --no-verify-jwt`. A requestor has no account: the database checks the emailed link and the pass its code gave, and for staff on the phone the signed-in person. It reads the private bucket `public-records`, which migration 0371 makes, checks that the bytes are the approved ones and that a redacted file holds only pictures of pages, and sends them. It uses `ALLOWED_ORIGIN` and `APP_URL`, and reaches no outside service. The links and codes go out through `email-send`. Until it is deployed, a real district's requestor can open the list of records and download nothing, and the phone can't open a file; the website's staff screens work without it.

### Phone notifications (optional; the App, 0222)
1. Open `/app/tools/push-keys.html` on the deployed site and press **Make a new pair**. The keys are made in your browser.
2. In Supabase, Edge Functions › Secrets, add `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY` and `VAPID_SUBJECT` (`mailto:` and an address IT reads).
3. Deploy the function: `supabase functions deploy push-send` (the hosted demo already has it; a new project does this once).
4. Open `/me`, press **Notify this device**, and allow notifications. On an iPhone, add the page to the Home Screen first.

Until the three secrets are set the App says phone notifications are not connected, and nothing is queued or sent.

### The model on the device (optional; the App's assistant bar)
Nothing to deploy: the library and its runtime are in `app/vendor/` and are published with the site. The model itself
(FunctionGemma, the open copy named in `docs/design/app.md`, under Google's Gemma Terms of Use) is fetched by each
person's own device from Hugging Face, about 475 MB once, only after they press **Download the model**.
A district turns it on the way it approves any AI vendor (Core 0072): record the vendor "Gemma on this device" with
its terms, marked district hosted, and propose a change to `ai.approved_vendors` that adds that name. Until both are
done `ai_check` says no, the App never offers the download, and the bar works by word matching. The hosted demo does
not have the approval yet. A district that does not want devices fetching from Hugging Face leaves it unapproved.

## 3. Vercel (about 5 minutes)
1. Sign in at vercel.com with GitHub. Click **Add New → Project** and import `k12-stack`.
2. Settings: Framework Preset **Other**, Root Directory `./`, no build command. `vercel.json` already sends the home page to the prototype.
3. Under **Settings › Environment Variables**, add `SUPABASE_URL` (Project URL) and `SUPABASE_PUBLISHABLE_KEY` (the publishable/anon key). `app/build-config.mjs` writes them into the page at build time and refuses a secret key. Leave `DISTRICT_SIGNUP` unset on the public demo: new districts can't sign up there until pilots open. Set it to `open` where a new district is meant to set itself up, such as a district's own server. Then **Deploy**. The home page is the app; the old prototype stays at `/prototype/`.
4. Never add the service-role key to Vercel. Server code that needs it runs in Supabase (Edge Functions, scheduled jobs).
5. If the demo shouldn't be public, turn on deployment protection in the project settings.
6. From now on, every push to `main` redeploys automatically, and every pull request gets its own preview link to review before merging.

## 4. Working with Claude from here
Start one chat per build step and begin with:
> Open the k12-stack repository. Read CLAUDE.md and docs/stack-map.md. Do build step N on a new branch and open a pull request.

Review the Vercel preview link, merge when it looks right, and Vercel deploys.

## 5. Moving to a district server (later)
The same code runs on the district's server using self-hosted Supabase (Docker Compose) and the web app served locally. The schema migrations stay the same. Only the environment variables change to point at the local database.

## Loading the demo district into a demo project
Run **Actions > Load demo district** on GitHub and type `load the demo` to confirm. It loads from empty: the original demo district is emptied, every seed file is loaded again, and the demo everybody shares starts over from it, in one transaction, so a file that fails changes nothing. It runs `scripts/load-demo.sh --from-empty` against the same `PRODUCTION_DB_URL` secret the migrations workflow uses.

This exists because the schema and the demo data move separately. Migrations have their own workflow; the seed files were only ever loaded by hand, so a stack could be fully built, migrated and switched on and still look dead because its seed had never been loaded. That is what happened to the LMS (0076–0081 applied, `learning` enabled, and zero classes, students or demo logins) and to the finance ledger (0091–0094 applied, and no journal entries, bank accounts or bank statement).

**This replaces the original's sample rows for good.** Its settings stay. Adding only what a release brought was the way until 0730; it left the new file's dates weeks ahead of the rest, because each night's copy moves every date by the same weeks, and it never made the journal entries that only a first load makes.

Two gates are checked against the database itself, and no input skips either:
- It refuses if any organization has `kind = 'district'`, which is a real district's own installation. The seeds carry synthetic people, students and guardians, and they turn demo logins on.
- It refuses if any repo migration is still pending, because loading seeds onto an older schema is what produced the two gaps above. Run Apply migrations first.

## Rebuilding a demo project from empty
Run **Actions > Rebuild project from empty** and type `rebuild from empty`. It drops the application schema, applies every migration from 0001, loads the demo district, and then makes the shared demo from it, which proves the first click will work. Add the owner to `ops.demo_keepers` again afterwards (docs/organizations.md). The result is identical to a database built for the first time. It leaves the auth schema and its users, the extensions and cron schemas, and the `k12_app` role alone.

Reach for **Load demo district** first. This is for when that cannot help, because the district is behind the schema in a way a seed re-run will not fix. The case that prompted it: the district was seeded before BF-02 existed, so its invoices were approved and its payment run released before there were any posting rules to hear them — the ledger was empty, the bank statement had one line instead of three, and bank reconciliation could not tie. The seed files guard on what they already loaded, so no re-run posts those entries: they exist only as a side effect of `approve_invoice` and `release_payment_run`.

Deleting everything the district has does **not** work: its contents come from migrations and seed files together. Migrations insert the role catalog, authority rules, settings defaults, legal baselines and the reference catalogs into it, and the seed files assume all of that is there. `ops.empty_demo` (0730) knows which tables to leave.

## Applying new migrations to production
Run **Actions > Apply migrations** on GitHub. With "apply" off it only lists what is pending. With it on, it runs the SQL tests, then applies each pending file in `supabase/migrations` in order, one transaction each, and records it in the migration history. It stops at the first error. It reads the database connection string from the repository secret `PRODUCTION_DB_URL` (Supabase > Project Settings > Database > Connection string, session pooler). Only the owner sets that secret; it is never printed. The same script runs by hand: `DATABASE_URL=... scripts/apply-migrations.sh [--apply]`.

### The database goes first, the screens second (2026-12-24)
Production is meant to serve the `release` branch, which moves by itself when every test passes on `main`. When a merge brings database files, `release` now waits: **Apply migrations** moves it after the last file is in. A merge without database files goes out as before. If the database is done before the tests are, run Apply migrations once more; it applies nothing and moves `release`.

This works only while Vercel's production branch for the demo's project is `release` (Vercel > the project > Settings > Environments > Production > Branch Tracking). On Dec 24 it was still `main`, so the screens went out at 13:14 and their 25 database files at 13:24 to 13:27, and the demo refused requests for 75 seconds while the server reread its catalog.

## Domain and DNS (checked 2026-12-01, work order task 17)
Registrar GoDaddy, nameservers `ns43`/`ns44.domaincontrol.com` (DNS is managed at GoDaddy, not Vercel).

| Check | Found | OK |
|---|---|---|
| Registration | k12stack.org active; auto-renew, transfer lock and privacy on; expires 2027-04-07 | Yes |
| `k12stack.org` | A record to Vercel; project `web`, redirects to www | Yes |
| `www.k12stack.org` | CNAME to Vercel; project `web` | Yes |
| `demo.k12stack.org`, `app.k12stack.org` | CNAME to Vercel; project `k12-stack` | Yes |
| Mail in (MX) | Microsoft 365 through GoDaddy (`k12stack-org.mail.protection.outlook.com`) | Yes |
| SPF, root | `v=spf1 include:secureserver.net -all` (GoDaddy's Microsoft 365) | Yes |
| Sending from the app | `send.k12stack.org` CNAME to Resend Forge (Resend's own sending infrastructure), with its own SPF and bounce MX; DKIM at `resend._domainkey` | Yes |
| DMARC | `p=quarantine`, relaxed alignment, reports to GoDaddy | Yes |
| Records pointing at a host we don't control | None found among the names above | Yes |

The Vercel and DNS checks used Vercel's domain configuration and public DNS (dns.google). Not checked: every other
name in the zone, because the GoDaddy connector reads registrations, not DNS records. Before a pilot, export the zone
from GoDaddy (Domain › DNS › Export) and confirm every record still has an owner.

