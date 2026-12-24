# Backups and a second sign-in step (MFA)

Founder, 2026-12-21: "We need to work on backups and MFA. Allow for local backup setting and incorporate MFA."
Migrations 0288 (MFA) and 0289 (district backups). Security rules: docs/security.md › Second sign-in step, › Backups.

## What was there before (checked 2026-12-21)

- The hosted project's Supabase organization is on the Free plan. Supabase backs up only Pro, Team and Enterprise
  projects (daily; point-in-time recovery is a paid add-on on Pro and above), and asks Free projects to export their own
  data (https://supabase.com/docs/guides/platform/backups, read 2026-12-21). So the live database had no backup at all.
- No export or backup code in the repository.
- Sign-in: Supabase Auth with Google (Microsoft, an emailed code, ClassLink and Clever are allowed by district rule,
  0143). No second factor anywhere; Supabase Auth had 0 MFA factors (security baseline, 2026-12-14). The L6 "step-up
  sign-in" in CLAUDE.md's authority table was never built.

## Part 1. A second sign-in step (0288)

**Factor.** An authenticator app (TOTP), through Supabase Auth's own MFA API: enroll, challenge, verify, list, unenroll
(https://supabase.com/docs/guides/auth/auth-mfa, read 2026-12-21). TOTP is free on every Supabase plan. Supabase Auth
offers TOTP and phone codes only; phone codes are a paid add-on and texts can be stolen by SIM swap, so they are not
used. Passkeys are not offered by Supabase Auth as a second factor today, so they are not built (backlog). Any
authenticator works: Apple Passwords (iOS 17+, an `otpauth://` link adds it), Google Authenticator, Microsoft
Authenticator, 1Password.

**Enforced on the server.** The session's token carries `aal` (`aal1` before the code, `aal2` after), signed by
Supabase Auth. `current_person_id()` refuses a staff branch when `_mfa_need(person)` says the session still owes the
step, next to the district's sign-in rules. A session that owes it is nobody on the server: every policy and function
sees no staff member. Screens follow `check_sign_in()`:

| `check_sign_in()` answer | The screen |
|---|---|
| `{allowed: true}` | Carry on. |
| `{allowed: true, mfa: 'soon', enroll_by}` | Carry on, and show "Set up a second sign-in step before <date>" with a Set up now button. |
| `{allowed: false, mfa: 'verify', reason}` | Ask for the code (do not sign out). |
| `{allowed: false, mfa: 'enroll', reason}` | Set up an authenticator app (do not sign out). |
| `{allowed: false, reason}` without `mfa` | The district's sign-in rules refuse it: sign out with the reason (as before). |

**Who must use it (defaults).** Groups the district requires (`org_mfa.require_groups`): `admin` (System Architect,
Superintendent, every chief; can't be turned off) and `finance` (Purchasing, Payroll, Accounts Payable and the chief
over them). Optional: `hr`, `student_records`, `technology`, `all`. Anyone who turned it on for themselves must use it
from then on, so a stolen Google sign-in can't skip it. Every district gets 14 days (`enroll_by`) to set it up: counted
from 0288 for districts that exist, from the day a district is made for new ones. During the window people are asked at
every sign-in and may wait. The System Architect can change groups, window and freshness (`save_mfa_rules`).

**Fresh code for sensitive actions.** `_mfa_fresh()`: a code entered in the last `fresh_minutes` (default 15; `amr`
claim, method `totp`). Asked for by: changing the MFA rules, asking for or approving a reset, every backup setting, key
and approval, and a backup download (10 minutes for turning MFA off). A refusal that says "Enter a code from your
authenticator app again" means: challenge and verify an existing factor, then retry once.

**Recovery that doesn't weaken it.** No recovery codes (Supabase gives none). Everyone is asked to add a spare factor (a
second authenticator on another device; Supabase allows 10). A lost phone with no spare: a reset that two different
administrators approve (`mfa_reset_request`, `mfa_reset_decide`; System Architect, Superintendent, a chief or the
Director of IT; neither may be the person, and the request says how identity was checked: in person, video call, or a
call back to the number on file). Approval clears the person from `mfa_people`, tells them, and the `mfa-reset` Edge
Function removes their factors from Supabase Auth with the service key. At their next sign-in they must set up a new one.
A district with one administrator can't reset itself: the owner of the Supabase project removes the factor in the
dashboard (Authentication › Users), which Supabase logs.

### Server functions (all `authenticated`)

| Function | What it does |
|---|---|
| `check_sign_in()` | Session start (table above). At aal2 it records that the account uses MFA. |
| `mfa_status()` | `{staff, aal, turned_on, required, groups, district_requires, enroll_by, fresh, fresh_minutes, can_turn_off, last_verified_at}`. Works before the code. |
| `mfa_verified()` | Call right after a code checks out (token now aal2). |
| `mfa_turn_off()` | Before removing the last factor. Refused when the role needs it, or the code is older than 10 minutes. |
| `mfa_rules()` / `save_mfa_rules(p_groups text[], p_enroll_by timestamptz, p_fresh_minutes int)` | The district's rule. System Architect, fresh code. |
| `mfa_resets_list()` | Resets of the last 90 days, for those who may act (`can_decide`, `mine`). |
| `mfa_reset_request(p_person uuid, p_reason text, p_checked_how text)` | `checked_how`: `in_person`, `video_call`, `call_back`. |
| `mfa_reset_decide(p_reset uuid, p_approve boolean)` | A second administrator. |

Supabase Auth's own API does the factor work (browser: `sb.auth.mfa.enroll/challenge/verify/listFactors/unenroll`;
iPhone: `POST /auth/v1/factors`, `POST /auth/v1/factors/{id}/challenge`, `POST /auth/v1/factors/{id}/verify` (returns a
new session), `DELETE /auth/v1/factors/{id}`, factors listed in `GET /auth/v1/user`).

## Part 2. District backups with a local copy (0289)

**Two kinds of backup, both needed.**

1. *The whole database* is the platform's job. On Supabase: daily backups come with the Pro plan, point-in-time recovery
   is an add-on (owner's decision; docs/security.md › Backups lists the steps and prices). On a district's own server:
   `scripts/district-server-backup.sh` dumps the whole database with `pg_dump`, seals it to the district's backup keys and
   keeps the newest copies in a local folder (a NAS or a second disk), from cron. While the hosted project stays on the
   Free plan (founder, 2026-12-21), the nightly full copy stands in for Supabase's own backups: a GitHub Actions job
   dumps the whole project with the Supabase CLI, seals it to the founder's keys and keeps it in a private repository
   (docs/runbooks/restore-full-backup.md).
2. *One district's own records*, exported by K12 Stack (this part). It is what a district on the shared hosted server
   can keep itself, and what lets a district leave with its data.

**The local backup setting.** `backup_settings.local_copy`:
- `download` (default): a backup keeper downloads each copy (Core › Backups) and keeps it where the district keeps
  backups.
- `storage`: each copy is sent automatically to storage the district owns: any S3-compatible bucket (the district's own
  server or NAS running MinIO or similar, or a cloud account in the district's name). The address and bucket are saved
  on screen; the access key is encrypted in the Edge Function (TOKEN_ENCRYPTION_KEY) before the database sees it.

Either way the server also keeps the newest `keep_count` copies (default 8) in the private `district-backups` bucket.
Schedule: `off`, `daily` or `weekly` (default; early Sunday morning), at `run_hour_utc` (default 8, 2 or 3 am Central),
plus Run now (at most 4 a day).

**Sealed for the district only.** Each district adds one or more backup public keys. A key pair is made in the browser
(Core › Backups › Make a backup key: the private key downloads as a file and is never sent) or offline with
`node scripts/backup-keys.mjs`. Exports are sealed in the Edge Function to every approved key: hybrid X25519 +
ML-KEM-768 (FIPS 203), HKDF-SHA256, AES-256-GCM in 1 MiB segments (`supabase/functions/_shared/backupcrypto.js`, which
documents the file format). K12 Stack holds only public keys and cannot open a backup. Open one with
`node scripts/backup-open.mjs <file> <private key file>`; `--sql` writes a script that loads it into a K12 Stack database
built from the same migrations.

**Two people.** A backup key and a storage destination (and a new access key for it) take effect only when a second
backup administrator approves them. A download needs a fresh code (Part 1).

**Who.** See and run now: System Architect, Superintendent, CTO (chief over IT), Director of IT. Set up: System
Architect, CTO, Director of IT. Approve: any of the four, not the proposer. Download: Superintendent, CTO, Director of IT
(the System Architect reads no records).

**Isolation (release blocker).** Every row is read by `_backup_chunk`, owned by k12_app (no RLS bypass), which sets the
district from the backup's own row; `org_wall` limits the read and the query also says `org_id =` that district.
`core/tests/district_backups.test.sql` puts a second district's rows in the database, sets that district as the
session's, and checks that none appears.

**What a district export leaves out.** Sign-in secrets and device enrolments (AI keys, connection tokens, PIN, code and
token hashes, push subscriptions, the seal key, release keys), which a restore re-creates by enrolling again, and the
backup and MFA tables themselves (`_backup_excluded()`, `_backup_redacted()`). Fields sealed with the district's
encryption key (`sis_encrypt`) stay sealed: keep the district's encryption key (Vault `k12_sis_key`) with the backup
private key, or a restore can't open them. Files in Storage were not in the export before Part 3, which adds the district's own folder.

**Consistency.** The export reads table by table, so a row changed during the run may be from slightly different
moments across tables. A district server's `pg_dump` is one consistent snapshot.

### Server functions (all `authenticated`)

| Function | What it does |
|---|---|
| `backup_overview()` | `{allowed, role, can:{set_up, approve, download, run}, fresh, settings:{schedule, run_hour_utc, keep_count, local_copy, storage:{endpoint, bucket, region, prefix, has_secret, proposed_by, approved_by, approved_at, can_approve}}, keys:[{id, label, fingerprint, added_by, added_at, approved_by, approved_at, can_approve}], ready_to_run, backups:[{id, kind, status, requested_at, requested_by, finished_at, tables, rows, bytes, sha256, copied_at, copy_error, error, downloads}], events:[{at, action, who, detail}]}` |
| `save_backup_settings(p_schedule, p_keep_count, p_local_copy, p_run_hour_utc, p_endpoint, p_bucket, p_region, p_prefix)` | Fresh code. A changed destination waits for a second person. |
| `add_backup_key(p_label, p_public_key)` / `approve_backup_key(p_key)` / `retire_backup_key(p_key)` | Fresh code. |
| `approve_backup_storage()` | A second person approves the destination. |
| `request_backup()` | Queue one now (the web and the app call the Edge Function's `?do=request`, which calls this and starts the run). |
| `backup_download(p_backup)` | Fresh code; returns the stored path. The Edge Function's `?do=download` calls it and returns a one-minute link. |

### Edge Function `district-backup`

| Route | Caller | Does |
|---|---|---|
| `POST ?do=run` | the database's hourly schedule (`x-k12-kick`) | Queues what is due in every district (service key lists districts), runs what is queued, copies to the district's storage, deletes copies past `keep_count`. |
| `POST ?do=request` | a signed-in person | `request_backup()` as the person, then runs it. Answers `{allowed, id}` at once. |
| `POST ?do=download` `{backup}` | a signed-in person | `backup_download()` as the person, then a signed link valid 60 seconds: `{allowed, url, name, sha256, bytes}`. |
| `POST ?do=storage-key` | | Replaced in Part 3 by `?do=place-key`. |

### Where each part lives

| | Web | iPhone app |
|---|---|---|
| Set up, enter a code, spare factor, remove a factor | yes | yes |
| Enter a code again for a sensitive action | yes | yes |
| MFA resets: ask, approve, decline | yes | yes |
| MFA rules for the district | yes | read only |
| Backups: status, history, run now | yes | yes |
| Backups: where copies go (read only), what a backup holds | yes | yes (Part 3) |
| Backups: keys, places, approvals, download | yes | no: bulk district data and security settings stay on the website (founder's rule for extremely sensitive actions); the app says so |

## Part 3. Each district chooses where its copies go (0725, 2026-12-24)

Founder, 2026-12-24: "K12 Stack needs back up options. I don't need to back it up. So just buildout the ability to back
it up with USB keys or online folders or whatever you think is best but let the district decide how they want to do the
backups." Part 2's single storage setting becomes a list of **places** (`backup_destinations`), up to six for each
district, each with its own number of copies kept. The schedule and the server's own copies stay as in Part 2.

**The ways, and why these.**

| Way | Automatic? | Why it is here |
|---|---|---|
| Backup computer (`backup_computer`) | On that computer's schedule, when it is on | A web browser can't write to a USB drive on a schedule. A small program on a district computer (`scripts/district-backup-agent.ps1` for Windows, `.sh` for Mac and Linux) fetches each new copy with a **fetch key** and saves it to a USB drive, a network share or a NAS. No cloud account, nothing to register, works for the smallest district. |
| S3-compatible storage (`s3`) | Yes, after each backup | Part 2's storage, kept: Amazon S3, Backblaze B2, Wasabi, Cloudflare R2, and NAS boxes that speak S3 (Synology, QNAP, TrueNAS, MinIO). Signed with the district's own access key. |
| Google Drive (`google_drive`) | Yes | Most districts already have Google Workspace. Scope `drive.file`: K12 Stack sees only the files it made. |
| OneDrive (`onedrive`) | Yes | Most other districts have Microsoft 365. Scope `Files.ReadWrite.AppFolder`: K12 Stack sees only its own app folder (Apps › K12 Stack). |
| Download by hand | No | Part 2's download, kept, for whoever prefers to carry a copy themselves. |

Not built: **SFTP** (it would need an SSH library in the Edge Function, a new dependency to review, and a NAS that offers
SFTP nearly always offers S3 or a share the backup computer can reach) and **SharePoint document libraries** (they need
the broader `Sites.Selected` permission and a per-site grant by the district's Microsoft administrator; OneDrive's app
folder covers the need with the narrowest permission). Either can be added as another `kind` later.

**Sealed before it leaves (rule R7).** A place only ever receives the `.k12b` file, sealed in the Edge Function to the
district's approved backup keys (Part 2). Google, Microsoft, the storage company and the backup computer hold
ciphertext. This is the one allow-listed path by which a district's whole records leave K12 Stack under rule R7: it
goes only to a place the district itself set up and a second person approved, only as that sealed file, and only
through the outbound gate (`district_system` for the upload, `credentials` for sign-in tokens). It is not a general
exception: nothing else may send records out this way, and the PII filter still applies to every other outbound call.

**What a backup now holds.** The district's records (Part 2), plus:
- its **sign-in accounts**: id, email, phone, created, email confirmed, last sign-in and sign-in providers, for the
  accounts its own `people` and `account_hats` point to, and no other. Never a password hash, an authenticator secret
  or a recovery code.
- its **stored files**: every file in its own folder (`<district id>/...`) of each bucket that keeps files that way
  (board files, district documents, Elevate visit files, learning files, public records, signature files, work order
  photos). Left out: `district-backups` itself, `candidate-files` (kept under each applicant's own account, not the
  district's folder) and `sealed-bids` (nobody opens a bid before the bid opening, 0481). If the files come to more
  than 150 MB the backup lists them and says so instead of sending them, because an Edge Function holds the whole file
  in memory; a district that large keeps its files on its own server or asks for a full copy.
- the **database design** is still not in it: the backup records its version and opens into K12 Stack at that version
  or later. The screen lists all of this under "What a backup holds".

**Two people, as before.** A place takes copies only after a second backup administrator approves it. Changing a
place's address, saving a new access key, making a new fetch key or signing in again all need approval again. Every
change, sign-in, copy (good or failed) and fetch is in the backup log and the audit log.

**Keys and sign-ins are kept encrypted and never shown back.** In `backup_destination_secrets`, which no browser can
read: an S3 access key or a Google or Microsoft refresh token, encrypted in the Edge Function with
`TOKEN_ENCRYPTION_KEY` (AES-256-GCM) before the database sees it; for a backup computer, only the SHA-256 of its fetch
key, which is shown once (`k12bf1.<district>.<place>.<64 hex>`). Microsoft hands back a new refresh token each time;
the Edge Function saves it, encrypted. A sign-in starts with a one-use state (its hash stored, PKCE verifier encrypted)
that expires in 15 minutes.

**Isolation (release blocker).** Every service function takes the district and checks it against the place, the
backup and the key: `core/tests/backup_destinations.test.sql` proves District A can't list, approve, pause, remove,
change, sign in to, fetch from, or report a copy for District B's places, keys, sign-ins or backups, and that a fetch
key or sign-in state works only for its own district and place. `supabase/functions/district-backup/places.test.mjs`
checks the same at the Edge Function, and that each way's copy opens with the district's private key.

**Failures show.** Each place shows its state (needs its key, needs a sign-in, waiting for a second person, paused,
working, last copy failed with the reason), its last good copy and its last copies; a failed copy notifies the people
who set up backups and shows at the top of Core › Backups. An expired Google or Microsoft sign-in says so in plain
words.

**Setting it up.** docs/runbooks/district-backups.md: the one-time app registrations for Google and Microsoft (K12
Stack's own, once for each server), and the steps a district takes for each way.

### Server functions (Part 3)

| Function | Who | What it does |
|---|---|---|
| `save_backup_destination(p_id, p_kind, p_label, p_settings, p_keep_count)` | set up, fresh code | Add (p_id null) or change a place. A changed address drops its approval, key and sign-in. At most six. |
| `approve_backup_destination(p_id)` | approve, fresh code, not the proposer | Only once its key or sign-in is in. |
| `set_backup_destination_enabled(p_id, p_enabled)` / `remove_backup_destination(p_id)` | set up, fresh code | Removing deletes its key or sign-in; copies already there stay. |
| `backup_destination_secret_save(p_id, p_secret_enc)` | set up (through `?do=place-key`) | An S3 place's access key, already encrypted. |
| `new_backup_fetch_key(p_id)` | set up, fresh code | A backup computer's key, shown once. |
| `backup_oauth_begin(p_id, p_state_sha256, p_verifier_enc)` | set up (through `?do=connect`) | Starts a Google or Microsoft sign-in. |
| `_backup_destinations_due`, `_backup_destination_result`, `_backup_oauth_finish`, `_backup_destination_connected`, `_backup_fetch_next`, `_backup_fetch_done`, `_backup_fetch_log` | service only | The Edge Function's side. |

`save_backup_settings` keeps the schedule and server copies; its `storage` choice now says to add a place instead. Part
2's `approve_backup_storage` and `backup_storage_secret_save` are no longer callable from a browser; a storage place
saved under Part 2 was moved to a place, keeping its approval and key.

### Edge Function routes (Part 3)

| Route | Caller | Does |
|---|---|---|
| `POST ?do=run` | the hourly schedule | As before, then sends each new backup to every approved place, keeping each place's number of copies (only files named `k12stack-backup-YYYYMMDD-HHMM-xxxxxxxx.k12b`, and on Google Drive only files K12 Stack tagged). |
| `POST ?do=place-key` `{place, access_key_id, secret_access_key}` | a signed-in person | Checks and encrypts an S3 access key, saves it as the person. |
| `POST ?do=connect` `{place}` | a signed-in person | Starts the sign-in: `{url}` to Google or Microsoft. |
| `GET ?do=oauth` | the browser, back from Google or Microsoft | Finishes the sign-in and returns to Core › Backups. |
| `POST ?do=fetch` (header `x-k12-fetch-key`) | a backup computer | The newest copy it doesn't have: `{backup, name, sha256, bytes, keep_count, url}` (link valid five minutes); logged as a download. |
| `POST ?do=fetched` `{backup, ok, error}` | a backup computer | Records whether the copy arrived and checked out. |

Secrets added (optional; without them the Google Drive and OneDrive choices say they are not switched on):
`GOOGLE_BACKUP_CLIENT_ID`, `GOOGLE_BACKUP_CLIENT_SECRET`, `MS_BACKUP_CLIENT_ID`, `MS_BACKUP_CLIENT_SECRET`,
`BACKUP_REDIRECT_URI`.

**Free-plan limits to know.** The hosted project's Storage holds 1 GB on Supabase's Free plan, shared with every other
bucket: the server's own copies (`keep_count`) count against it. Google's free 15 GB is shared with the account's Gmail
and Photos; OneDrive's free 5 GB likewise. A Google consent screen left in Testing makes refresh tokens expire after
seven days: publish it (In production) as the runbook says.

**The nightly whole-database copy (PR 271)** is left as it is and stays off: with no keys or repository set up, each
night it posts a "not set up yet" notice and stops without failing or sending anything.
