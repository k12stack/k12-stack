#!/usr/bin/env bash
# The whole K12 Stack database on a district's own server, dumped and sealed to the district's backup keys, kept in a
# local folder (a second disk, a NAS mount). Migration 0282, docs/design/backups-and-mfa.md, docs/security.md › Backups.
#
# The dump is sealed as it is made (pg_dump | scripts/backup-seal.mjs), so it never touches the disk unsealed. Open it
# with: node scripts/backup-open.mjs <file>.k12b <private key>.json, then pg_restore into an empty database.
#
# Settings (environment):
#   BACKUP_DIR          an absolute path to an existing folder; the copies go here (required)
#   BACKUP_KEYS_FILE    a file with one or more backup public keys (k12bk1:...), one per line (required). Make a key
#                       pair with: node scripts/backup-keys.mjs  (keep the private key away from this server)
#   KEEP                how many copies to keep (default 14)
#   PGHOST PGPORT PGDATABASE PGUSER (and PGPASSWORD or ~/.pgpass)  the database, as for psql
#   PGSSLROOTCERT       the CA of the database's certificate; required unless the database is on this computer.
#                       The connection checks the certificate and the host name (sslmode verify-full), as
#                       docs/security.md › Post-quantum readiness asks.
#
# Run it every night from cron, for example (2:30 am):
#   30 2 * * *  cd /opt/k12-stack && BACKUP_DIR=/srv/backups/k12stack BACKUP_KEYS_FILE=/etc/k12stack/backup-keys.txt \
#               PGHOST=localhost PGDATABASE=k12stack PGUSER=k12_backup scripts/district-server-backup.sh >> /var/log/k12stack-backup.log 2>&1
set -euo pipefail
umask 077

here="$(cd "$(dirname "$0")" && pwd)"
: "${BACKUP_DIR:?Set BACKUP_DIR to the folder for the backups}"
: "${BACKUP_KEYS_FILE:?Set BACKUP_KEYS_FILE to a file of backup public keys}"
KEEP="${KEEP:-14}"
case "$BACKUP_DIR" in /*) ;; *) echo "BACKUP_DIR must be an absolute path" >&2; exit 2 ;; esac
[ -d "$BACKUP_DIR" ] || { echo "BACKUP_DIR $BACKUP_DIR is not a folder" >&2; exit 2; }
[ "$BACKUP_DIR" != "/" ] || { echo "BACKUP_DIR may not be /" >&2; exit 2; }
grep -q '^k12bk1:' "$BACKUP_KEYS_FILE" || { echo "No backup public key (k12bk1:...) in $BACKUP_KEYS_FILE" >&2; exit 2; }
case "$KEEP" in ''|*[!0-9]*) echo "KEEP must be a number" >&2; exit 2 ;; esac
[ "$KEEP" -ge 1 ] || { echo "KEEP must be at least 1" >&2; exit 2; }

case "${PGHOST:-localhost}" in
  localhost|127.0.0.1|::1|/*) export PGSSLMODE="${PGSSLMODE:-prefer}" ;;
  *) export PGSSLMODE=verify-full
     : "${PGSSLROOTCERT:?Set PGSSLROOTCERT to the CA certificate of the database (the connection checks it)}"
     [ -f "$PGSSLROOTCERT" ] || { echo "PGSSLROOTCERT $PGSSLROOTCERT not found" >&2; exit 2; } ;;
esac

stamp="$(date -u +%Y%m%d-%H%M%S)"
host="$(hostname -s 2>/dev/null || echo server)"
name="k12stack-${host}-${stamp}.k12b"
cd "$BACKUP_DIR"

# A run that stopped part-way leaves a .part file; tidy any older than a day.
find . -maxdepth 1 -type f -name 'k12stack-*.k12b.part' -mmin +1440 -delete

pg_dump --format=custom --no-password | node "$here/backup-seal.mjs" --stdin --kind pg_dump --key-file "$BACKUP_KEYS_FILE" --out "$name.part"
mv "$name.part" "$name"
echo "$(date -u +%FT%TZ) sealed $BACKUP_DIR/$name ($(wc -c < "$name") bytes)"

# Keep the newest KEEP copies. Names sort by time; the folder is this one (.), never a variable.
find . -maxdepth 1 -type f -name 'k12stack-*.k12b' -printf '%f\n' | sort -r | tail -n +"$((KEEP + 1))" | while read -r old; do
  case "$old" in
    k12stack-*.k12b) find . -maxdepth 1 -type f -name "$old" -delete && echo "removed old copy $old" ;;
  esac
done
