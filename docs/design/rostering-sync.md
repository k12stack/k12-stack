# Rostering, sign-in and the sync engine (Wave 1, Phase E)

Class lists that load themselves each night, grades going back, and the ways students sign in came later: 0690, `docs/work-orders/2026-12-24-student-system-links.md`.

Migration 0150; Edge Function `supabase/functions/oneroster-pull`. Work order ID-03 to ID-06.

## ID-03 Sign in with ClassLink and Clever
- Supabase Auth takes any OpenID Connect provider as a **custom provider** named `custom:<id>`
  (https://supabase.com/docs/guides/auth/custom-oauth-providers, read 2026-12-03). So no sign-in function of our own
  is needed, and the work order's owner gate (an `sso` Edge Function) does not arise.
- Clever: issuer `https://clever.com`; Clever must configure the application for OIDC
  (https://dev.clever.com/docs/oidc-implementation, read 2026-12-03).
- ClassLink: supports OpenID Connect sign-in; its issuer address is to be taken from the district's ClassLink partner
  settings when the provider is created. Not confirmed from ClassLink's own published documentation here.
- `_sign_in_claims()` drops the `custom:` prefix, so a district's rules say `classlink` and `clever` (0143's list).
  Person matching is ID-01's: a staff account links only to a confirmed email. Students and families who sign in this
  way have no staff record, so `check_sign_in()` lets them through to their own portal, never the staff app.
- The buttons say "not connected in this demo" until the deployment lists them in `K12_CONFIG.customProviders`
  (Supabase's settings endpoint is not documented to report custom providers).

**Owner steps:** in the Supabase dashboard, Auth › Providers › New Provider › Auto-discovery (OIDC):
`custom:clever` with issuer `https://clever.com`, `custom:classlink` with the issuer ClassLink gives the district;
register the callback URL the form shows with each vendor; add `"customProviders": ["clever", "classlink"]` to the
deployment's `K12_CONFIG`.

## ID-04 Rosters over the network
`POST /oneroster-pull/rosters {connector}` reads OneRoster 1.2 over REST
(`/ims/oneroster/rostering/v1p2/{orgs,academicSessions,courses,classes,users,enrollments}`, limit and offset, OAuth 2.0
client credentials;
https://standards.1edtech.org/oneroster/specifications/standards/v1p2/services/rostering/rest, read 2026-12-03),
reshapes each object into the CSV row the existing `oneroster_import` (0080) reads, and stages it with
`stage_roster_pull`. The preview is `oneroster_import`'s own dry run, so the same people (Curriculum and Instruction
staff who build schedules) are the only ones who can pull or apply. `apply_roster_pull` runs it for real. The feed is
dropped once applied.

Credentials: `POST /oneroster-pull/credentials` (System Architect) stores the client id and secret encrypted with
`TOKEN_ENCRYPTION_KEY` in `connection_tokens`, under the connection's owner. The bearer token is fetched per pull and
never stored.

## ID-05 The sync engine
- **Where a record lives** is the existing `org_integrations` row set on Core › Integrations (`set_integration`,
  0063). Mode `read` means kept in another system. (The work order named a new `record_sources` table; reusing the
  existing one avoids a second copy of the same choice.)
- `sync_domains` (global, code) lists what the engine can sync and which `sync_import` provider (0144) imports it.
  The first is **vendors** (`procurement.vendors`). Adding a domain is a migration: register a provider and a row.
- `preview_sync(domain, rows, full)` stages the feed and asks the provider what it would do: add, change, same, end,
  conflict. `apply_sync(run)` applies it in one transaction; if anything fails, nothing changes and the run is
  `Failed`. `undo_sync_run(run)` restores the earlier values, only for the latest applied run of a domain; a record
  the run added is ended, not deleted.
- **A sync never deletes.** A record missing from a whole-list feed is marked ended.
- **Conflicts.** A record changed by a person here since the last applied run is not overwritten. It is listed in
  `sync_conflicts`, the owner is notified, and the rest of the run goes through. `resolve_sync_conflict` takes theirs
  or keeps ours.
- **Read-only while kept elsewhere.** `save_record` refuses a kind whose domain is kept in another system with
  "Kept in <system>. Last synced <time>." That is the server check; screens show the same sentence.
- `sync_mappings` holds a district's field mappings for a feed (`local_field` ← `remote_field`).
- A layout for a named vendor's export is built only from a real sample in `MG/`. Until then a feed is K12 Stack's
  own CSV, columns `key` and `name`, loaded on Core › Integrations.

## ID-06 Schedules and Ed-Fi
- `org_integrations.schedule` (manual, hourly, nightly, weekly) already existed. `POST /oneroster-pull/scheduled`,
  called with the `x-k12-kick` header (`KICK_SECRET`; the route refuses while it is unset), pulls each due connection
  and stages a **scheduled** run with `sync_stage_scheduled`. Rosters are never scheduled: a person applies them.
- `sync_auto_apply()` (pg_cron, every 15 minutes) applies a scheduled run only when the domain is set to apply
  without review (`save_sync_rules`) and it would end no more than `end_limit_percent` (default 5) of the domain's
  records. Otherwise the run waits and the connection's owner gets one notice (`core.sync_problem`, required).
- The Ed-Fi client (`pullEdFi`) reads `/data/v3/ed-fi/<resource>` with a client-credentials token from
  `{base}/oauth/token` (https://docs.ed-fi.org/reference/ods-api/7.1/client-developers-guide/authentication, read
  2026-12-03), then the district's mappings shape the rows.
- SFTP is not built (backlog).

**Owner steps:** deploy `oneroster-pull` with `verify_jwt = false`; set `TOKEN_ENCRYPTION_KEY` (already set if Canva
is), `KICK_SECRET` and `ALLOWED_ORIGIN`; schedule a call to `/oneroster-pull/scheduled` with the kick header
(hourly is enough).
