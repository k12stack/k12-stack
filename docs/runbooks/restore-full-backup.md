# The nightly full copy: setup and restore

Written 2026-12-21. The founder asked for this the same day ("Add the full copy"), after choosing to stay on the
Supabase Free plan until K12 Stack has revenue. The Free plan keeps no backups of its own
([supabase.com/pricing](https://supabase.com/pricing), read 2026-12-21), so without this copy a lost or damaged
project could not be brought back. Register: K12-SEC-037 (accepted risk, with this copy as the measure that lowers it).

## What it is

Every night at 08:30 UTC (2:30 AM in Texas), `.github/workflows/nightly-full-backup.yml` makes one sealed file,
`k12stack-full-YYYY-MM-DD.k12b`, holding:

| Part | What | Made with |
|---|---|---|
| `roles.sql` | the database's own roles (such as `k12_app`) | `supabase db dump --role-only` |
| `schema.sql` | every table, function, policy and trigger K12 Stack made | `supabase db dump` |
| `data.sql` | every row, including the sign-in accounts (`auth` schema) and Storage's file records | `supabase db dump --data-only --use-copy` |
| `history_*.sql` | the migration history, so the restored copy knows its version | `supabase db dump --schema supabase_migrations` |
| `files/` | every stored file (documents, photos), except the `district-backups` bucket, whose files are already sealed district copies | `scripts/full-backup-files.mjs` |
| `MANIFEST.json` | size and SHA-256 of every part, rows per table, file count | `scripts/full-backup-manifest.mjs` |

These are the commands in Supabase's own backup-and-restore guide
([supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore),
read 2026-12-21), run with the Supabase CLI 3.7.0 (MIT licence; pinned in the workflow).

The file is sealed to the founder's backup public keys (X25519 and ML-KEM-768 together, then AES-256-GCM; the same
format as district backups, `docs/design/backups-and-mfa.md`). Only a matching private key opens it. GitHub, Supabase
and anyone who reads the backups repository see only sealed bytes.

**Not in it**, and what to do about each:

- **Vault's root key.** Values sealed in Supabase Vault (such as a district's encryption key, `k12_sis_key`) need the
  project's root key, which no dump contains. Keep a sealed copy of it now, while the project is running (Setup step 6).
- **Edge Function secrets** (`KICK_SECRET`, `TOKEN_ENCRYPTION_KEY`, `RESEND_API_KEY`, `VAPID_*`, the AI keys and the
  rest listed in `docs/deploy.md`). Keep them in your password manager. `TOKEN_ENCRYPTION_KEY` matters most: the
  connection tokens it sealed can't be read without it.
- **Auth settings and API keys**: site address, redirect addresses, email (SMTP) settings, sign-in providers, the
  authenticator-app setting for the second sign-in step. A new project gets new API keys.
- **Vercel's settings** and the Edge Functions' code (the code is in this repository).

## Where the copies land, and why there

In a **private GitHub repository you own** (for example `k12stack/k12-stack-backups`), one release per night, the
sealed file attached. The workflow keeps the 14 newest nights and the first night of each month for 12 months, and
deletes older ones.

- It costs nothing. Actions minutes are free on this public repository, and GitHub says of release files: "There is
  no limit on the total size of a release, nor bandwidth usage." Each file must be under 2 GiB; a bigger copy is
  uploaded in parts ([docs.github.com, About releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases),
  read 2026-12-21).
- It is away from Supabase, so losing the Supabase project or account doesn't lose the copies.
- The repository is private, and the files are sealed anyway, so a leak of the repository leaks nothing readable.
- `scripts/full-backup-pull.sh` copies them to a drive you keep, so a copy also lives away from GitHub.

Reading the database each night counts toward Supabase's egress allowance (5 GB a month on the Free plan,
supabase.com/pricing, read 2026-12-21). The database was 259 MB on 2026-12-21; a nightly dump is mostly data and
compresses before sealing, but check Usage in the Supabase dashboard after the first week. If it comes near the
limit, change the schedule to every other night.

## Setup (yours, about 30 minutes, once)

Nothing runs until steps 1 to 5 are done; until then each night's run says "not set up yet" and stops without failing.

1. **Make two backup keys** on your Mac (Node 22 and a copy of this repository):
   `node scripts/backup-keys.mjs --label "Full copy key 1" --dir /Volumes/USB-1` and again with key 2 onto a second
   drive. Each prints a public key (`k12bk1:...`) and a fingerprint. Keep the two drives in two different places.
   **A lost private key means copies nobody can open**; that is why there are two.
2. **Make the private repository** on GitHub: New repository, owner `k12stack`, name `k12-stack-backups`, **Private**,
   tick "Add a README" (a release needs one commit).
3. **Make a token** for it: GitHub › Settings › Developer settings › Fine-grained tokens › Generate. Resource owner
   `k12stack`, Repository access: only `k12-stack-backups`, Permissions: Contents **Read and write** (nothing else),
   expiry one year. Put a reminder in your calendar for a week before it expires.
4. **Find the database connection string**: Supabase › project `k12-stack` › Connect › **Session pooler** (GitHub's
   runners can't reach the direct address). Use the string with your database password in it. It is the same value as
   the `PRODUCTION_DB_URL` secret, if that one is set.
5. **Make the `backups` environment** in this repository: Settings › Environments › New environment › `backups`.
   Under Deployment branches choose **Selected branches** and add `main` only, so no other branch can read these
   secrets. Add these environment secrets:
   - `BACKUP_DB_URL`: the string from step 4
   - `BACKUP_PUBLIC_KEYS`: both public keys from step 1, one per line
   - `BACKUP_REPO`: `k12stack/k12-stack-backups`
   - `BACKUP_REPO_TOKEN`: the token from step 3
   - `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` (Supabase › Project Settings › API): optional, for the stored
     files. Without them the copy has the database only. The service key can read and change everything in the
     project, so keep it only in this environment.
6. **Seal Vault's root key** once, while the project is running. Make a personal access token in Supabase
   (Account › Access Tokens), then on your Mac, from this repository:
   ```
   curl -fsS -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" https://api.supabase.com/v1/projects/agdgpcvfdscmdfodtlsn/pgsodium \
     | node scripts/backup-seal.mjs --stdin --kind file --label "Vault root key" --key-file keys.txt --out /Volumes/USB-1/vault-root-key.k12b
   ```
   where `keys.txt` holds the two public keys. The key goes straight from Supabase into the sealed file and never
   sits on the disk unsealed. Copy the sealed file to the second drive too, then delete the access token.
   (The endpoint is from the guide above; it works only while the project is active.)
7. **Run it once by hand**: Actions › Nightly full copy › Run workflow (branch `main`). A green run ends with
   "Uploaded full-YYYY-MM-DD". The backups repository's Releases page shows the file.
8. **Keep an offline copy** now and then (monthly is fine):
   `bash scripts/full-backup-pull.sh k12stack/k12-stack-backups /Volumes/USB-1/k12stack-backups`

## Every night, the copy proves it opens

The run seals each copy to your keys **and** to a key it makes for that run only. It then opens the copy with that
key, unpacks it and checks every part against the manifest (`scripts/full-backup-verify.mjs`). A copy that fails is
not uploaded and the run fails. The run's key is deleted with the runner.

The restore itself is tested in `core/tests/full-backup-restore.sh`: it builds a database, makes a sealed copy with
the same script, restores it into an empty database and compares every table row for row and every stored file
byte for byte. On 2026-12-21 it passed with plain `pg_dump` and with the Supabase CLI 3.7.0, each on test rows and
on every migration plus the whole demo district: 691 tables and about 28,000 rows came back identical.
It runs on plain Postgres with stand-ins for Supabase's own parts, so the quarterly real restore below is still
the only test of a real new project.

Once a quarter, do a real restore (below) into a new free Supabase project, sign in to it, then delete it. Write
the date in `/mnt/project-files/security/vulnerability-register.md` under K12-SEC-037.

## Restore

You need: the sealed file, one of the two private key files, Node 22, `psql` 17 (`brew install postgresql@17`), and
this repository.

1. **Open and check it** (on your Mac):
   ```
   node scripts/backup-open.mjs k12stack-full-YYYY-MM-DD.k12b /Volumes/USB-1/k12stack-backup-key-XXXX.json --out restore
   tar -xzf restore/k12stack-full-YYYY-MM-DD.tar.gz -C restore
   node scripts/full-backup-verify.mjs restore
   ```
   A changed or cut-off file, or the wrong key, is refused. The opened folder holds everything in plain text,
   sign-in accounts included: keep it on an encrypted disk, and delete it when you are done.
2. **Make the new project**: a new Supabase project (Free is fine), Postgres 17, the same region. Turn on the
   extensions K12 Stack uses before the restore: Database › Extensions › `pg_cron`, `pg_net`.
   Then, if the old project still runs, copy Vault's root key across; if not, open the sealed one from Setup step 6:
   `node scripts/backup-open.mjs /Volumes/USB-1/vault-root-key.k12b <private key> --out vk` and send it with
   `curl -X PUT ... /v1/projects/<new ref>/pgsodium` as the guide shows. Do this **before** step 3, on the empty
   project: replacing the root key makes anything already sealed under the new project's key unreadable.
3. **Point the copy at the new project.** The old project's address (`agdgpcvfdscmdfodtlsn.supabase.co`) is
   written into the database itself: the scheduled jobs and several functions call the Edge Functions there. Change
   it to the new project's reference in the opened files before loading them, then check none is left:
   ```
   sed -i '' 's/agdgpcvfdscmdfodtlsn/<new ref>/g' restore/*.sql     # on Linux: sed -i 's/.../.../g'
   grep -c agdgpcvfdscmdfodtlsn restore/*.sql
   ```
   Then **restore the database**, with the new project's Session pooler string:
   ```
   psql --single-transaction --variable ON_ERROR_STOP=1 \
     --file restore/roles.sql --file restore/schema.sql \
     --command 'SET session_replication_role = replica' \
     --file restore/data.sql --dbname "$NEW_DB_URL"
   psql --single-transaction --variable ON_ERROR_STOP=1 \
     --file restore/history_schema.sql --file restore/history_data.sql --dbname "$NEW_DB_URL"
   ```
   It all loads or nothing does. If it stops, read the first error; the usual cause is a missing extension (step 2).
4. **Put the stored files back**:
   `SUPABASE_URL=https://<new ref>.supabase.co SUPABASE_SERVICE_ROLE_KEY=<new service key> node scripts/full-backup-restore-files.mjs restore`
5. **Set up what the copy doesn't hold**, as `docs/deploy.md` §2 and §3 describe: Auth settings (site and redirect
   addresses, email, providers, the authenticator app for the second sign-in step), Edge Function secrets from your
   password manager (`KICK_SECRET` must match what the database's scheduled jobs send), `supabase functions deploy`
   for every function, and the new project's address and publishable key in Vercel and in the iPhone app's build
   settings.
6. **Check it**: sign in as an admin and open a district's Core › Backups, and compare a few counts with
   `restore/MANIFEST.json`. The authenticator-app enrolments come back with the accounts; if the new project can't
   check your code (not yet tried on a real restore), remove your factor in Supabase › Authentication › Users and
   enrol again.
7. Delete the opened `restore` folder.

### Restoring onto a district server instead

The same parts load into any Postgres 17 that has the Supabase stand-ins a district server already runs (the `auth`
and `storage` schemas, the roles): steps 1, 3 and 7 above, with the server's connection string. Stored files go in the
server's own file store. `scripts/district-server-backup.sh` is that server's own nightly backup.
