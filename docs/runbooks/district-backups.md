# District backups: where each district's copies go (0725)

Each district chooses where its sealed backups go, in Core › Backups › Where copies go. This runbook has the one-time
setup for whoever runs the K12 Stack server, the steps a district takes for each way, and how to restore. The design is
in docs/design/backups-and-mfa.md, Part 3.

Every copy is sealed to the district's own backup keys before it leaves K12 Stack. A place only ever holds `.k12b`
files that nobody can open without one of the district's backup key files. Before any place works, the district
needs at least one approved backup key (Core › Backups › Backup keys).

## Once, for the K12 Stack server (the server's operator)

The backup computer, S3 storage and download by hand need nothing here. Google Drive and OneDrive need K12 Stack's own
app registered once with Google and with Microsoft, so districts can sign in to it. Until they are, those two choices
say "not switched on for this K12 Stack server yet". Neither registration costs anything.

**The return address** for both is the district-backup function with `?do=oauth`:
`https://<project ref>.supabase.co/functions/v1/district-backup?do=oauth`. Set it as the Edge Function secret
`BACKUP_REDIRECT_URI`.

### Google Drive

1. In Google Cloud console, make a project named "K12 Stack backups" (or use the K12 Stack project).
2. APIs & Services › Library: turn on the **Google Drive API**.
3. Google Auth Platform › Branding: app name "K12 Stack", a support email, the K12 Stack home page and privacy page.
   Audience: **External**. Data access: add only the scope `.../auth/drive.file` ("See, edit, create and delete only
   the specific Google Drive files you use with this app"). It is a non-sensitive scope, so Google does not require a
   security review for it.
4. Audience › **Publish app** (In production). Left in Testing, a district's sign-in stops working after seven days.
5. Clients › Create client › Web application. Authorized redirect URI: the return address above.
6. Put the client ID and secret in the Edge Function secrets `GOOGLE_BACKUP_CLIENT_ID` and `GOOGLE_BACKUP_CLIENT_SECRET`.

A district's Google Workspace administrator may have to allow the app (Admin console › Security › API controls › App
access control) before staff can sign in to it.

### OneDrive

Microsoft registers apps only inside a Microsoft directory (a tenant). If K12 Stack has none, make one first: Microsoft
offers this through an Azure account sign-up or the Microsoft 365 Developer Program. (Not checked here: whether the
sign-up asks for a payment card to confirm identity. App registration itself has no charge.)

1. Microsoft Entra admin center › App registrations › New registration. Name "K12 Stack". Supported account types:
   **Accounts in any organizational directory and personal Microsoft accounts**. Redirect URI (Web): the return address above.
2. API permissions › Add › Microsoft Graph › Delegated: **Files.ReadWrite.AppFolder** and **offline_access**. Nothing else.
3. Certificates & secrets › New client secret. It expires: note the date (two years at most) and renew it before then.
4. Put the Application (client) ID and the secret value in `MS_BACKUP_CLIENT_ID` and `MS_BACKUP_CLIENT_SECRET`.

A district's Microsoft 365 administrator may have to approve the app for the district (Entra › Enterprise applications
› consent) before staff can sign in to it. The copies go to the signed-in account's OneDrive, in Apps › K12 Stack.

## For a district: each way

Only the System Architect, the CTO and the Director of IT set places up; a different one of them, or the
Superintendent, approves. Each step asks for a fresh authenticator code.

**A backup computer, to a USB drive or network folder.** Use this for USB drives, a file server, or a NAS reached as a
network share.
1. Add a place: kind Backup computer, a name such as "Library server, USB drive", and how many copies to keep there.
2. Make the fetch key. Copy it then: it is shown once.
3. On the district computer that has the drive or share:
   - Windows: save `scripts/district-backup-agent.ps1`, then in PowerShell
     `powershell -ExecutionPolicy Bypass -File district-backup-agent.ps1 -Setup -Url https://<project ref>.supabase.co/functions/v1/district-backup -Folder E:\K12Backups`
     and paste the key. Task Scheduler › Create Task, as the same account, "Run whether user is logged on or not", every
     4 hours: `powershell -ExecutionPolicy Bypass -File C:\K12\district-backup-agent.ps1`.
   - Mac or Linux: `sh district-backup-agent.sh setup https://<project ref>.supabase.co/functions/v1/district-backup /Volumes/BACKUPS/k12`
     and paste the key. Then `crontab -e`: `17 */4 * * * sh /path/to/district-backup-agent.sh >> ~/k12-backup.log 2>&1`.
4. A second person approves the place. The next run saves the newest copy.
It works when the computer is on and the drive is plugged in; when it isn't, the copy waits and the place shows when it
last got one. A USB drive that is swapped weekly works: each drive gets the copies made while it was in.

**S3-compatible storage.** Amazon S3, Backblaze B2, Wasabi, Cloudflare R2, or a NAS with S3 turned on (Synology,
QNAP, TrueNAS, MinIO). Make a bucket and an access key that can only put, list and delete objects in that bucket. Add a
place (address starting https://, bucket, region, folder), save the access key, then a second person approves. A NAS on
the district's private network is reachable only when K12 Stack runs on the district's own server.

**Google Drive or OneDrive.** Use a district account (such as backups@district), not a person's own, so the copies
stay when people leave. Add a place, press Sign in, sign in to that account and allow K12 Stack, then a second person
approves. If the account's password changes or the access is removed, the place shows "sign-in has expired": press
Sign in again.

**Download by hand.** Core › Backups › Backups › Download, with a fresh code. Check the SHA-256 shown.

## Restoring

1. `node scripts/backup-open.mjs <file>.k12b <private key file> --out restored --sql restored/load.sql`
2. Records: load `load.sql` with psql into a K12 Stack database built from the same migrations (the backup names its
   schema version), as its header explains.
3. Stored files: in `restored/files/<bucket>/<district id>/...`. Upload each bucket's folder back to the same bucket and
   path (Supabase dashboard › Storage, or the Supabase CLI's storage copy command).
4. Sign-in accounts: `restored/sign-in-accounts.ndjson` lists each account's id, email and providers. Create each again
   with the same id, so the restored people stay linked (check that the Auth admin API of the server you restore to
   accepts an id when creating a user; if not, create them and update `people.auth_user_id` to the new ids). Nobody's
   password or authenticator travels in a backup: people sign in again by email link or Google or Microsoft, and set
   up their authenticator app again.
5. Fields sealed with the district's encryption key stay sealed until the district's key (Vault `k12_sis_key`) is put back.

Test a restore at least once a year, from each place the district uses.
