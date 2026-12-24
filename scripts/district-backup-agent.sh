#!/bin/sh
# K12 Stack backup computer, for Mac and Linux (0725, docs/runbooks/district-backups.md). It fetches each new sealed
# backup of the district's records from K12 Stack and saves it to a folder on this computer: a USB drive, a network
# share or a NAS mounted here. The copies are sealed with the district's backup keys before they leave K12 Stack, so the
# folder only ever holds files nobody can open without one of the district's backup key files.
#
# Set up once (the fetch key comes from Core > Backups > Where copies go > Make the fetch key):
#   sh district-backup-agent.sh setup https://<project>.supabase.co/functions/v1/district-backup /Volumes/BACKUPS/k12
#   (it asks for the fetch key and keeps it in ~/.k12stack-backup, readable by this account only)
# Then run it every few hours, for example with cron:  17 */4 * * *  sh /path/to/district-backup-agent.sh
# Each run: asks for the newest copy this computer doesn't have, downloads it, checks its size and SHA-256 fingerprint,
# saves it under its own name, tells K12 Stack it arrived, and keeps only the newest copies (as many as the place in
# Core > Backups says; files with other names are never touched). Nothing to fetch, or the drive not plugged in: it
# says so and stops. Needs only sh, curl and sha256sum or shasum.
set -eu
CONF="${K12_BACKUP_CONF:-$HOME/.k12stack-backup}"
NAME_RE='^k12stack-backup-[0-9]\{8\}-[0-9]\{4\}-[0-9a-f]\{8\}\.k12b$'

say() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M')" "$*"; }
field() { printf '%s' "$1" | sed -n "s/.*\"$2\":\"\([^\"]*\)\".*/\1/p"; }
number() { printf '%s' "$1" | sed -n "s/.*\"$2\":\([0-9][0-9]*\).*/\1/p"; }
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

if [ "${1:-}" = setup ]; then
  url="${2:-}"; dest="${3:-}"
  case "$url" in https://*/functions/v1/district-backup) ;; http://127.0.0.1:*/*) ;; *) echo "The first address is K12 Stack's district-backup address, ending in /functions/v1/district-backup."; exit 2 ;; esac
  [ -n "$dest" ] || { echo "Say which folder to save to."; exit 2; }
  if [ -n "${K12_FETCH_KEY:-}" ]; then key="$K12_FETCH_KEY"; else
    printf 'Paste the fetch key (it is not shown): '; stty -echo 2>/dev/null || true; read -r key; stty echo 2>/dev/null || true; echo
  fi
  printf '%s' "$key" | grep -Eq '^k12bf1\.[0-9a-f-]{36}\.[0-9a-f-]{36}\.[0-9a-f]{64}$' || { echo "That is not a K12 Stack fetch key."; exit 2; }
  umask 077
  printf 'URL=%s\nDEST=%s\nKEY=%s\n' "$url" "$dest" "$key" > "$CONF"
  chmod 600 "$CONF"
  echo "Saved in $CONF (readable by this account only). Now schedule: sh $0"
  exit 0
fi

[ -f "$CONF" ] || { echo "Not set up yet: run  sh $0 setup <address> <folder>"; exit 2; }
URL=$(sed -n 's/^URL=//p' "$CONF"); DEST=$(sed -n 's/^DEST=//p' "$CONF"); KEY=$(sed -n 's/^KEY=//p' "$CONF")
[ -d "$DEST" ] && [ -w "$DEST" ] || { say "The folder $DEST is not there or can't be written (is the drive plugged in?). Nothing fetched."; exit 1; }

# POST to K12 Stack; prints the answer, and fails (with K12 Stack's reason) unless it says yes.
ask() {
  out=$(curl -sS --max-time 60 -X POST -H "x-k12-fetch-key: $KEY" -H 'content-type: application/json' --data "$2" -w '\n%{http_code}' "$URL?do=$1") || { echo "K12 Stack could not be reached."; return 1; }
  code=$(printf '%s' "$out" | tail -n 1); body=$(printf '%s' "$out" | sed '$d')
  if [ "$code" != 200 ]; then reason=$(field "$body" reason); echo "${reason:-K12 Stack answered $code.}"; return 1; fi
  printf '%s' "$body"
}

i=0
while [ $i -lt 10 ]; do
  i=$((i + 1))
  r=$(ask fetch '{}') || { say "Nothing fetched: $r"; exit 1; }
  keep=$(number "$r" keep_count); keep=${keep:-8}
  backup=$(field "$r" backup)
  if [ -z "$backup" ]; then say "Nothing new to fetch."; break; fi
  name=$(field "$r" name); want=$(field "$r" sha256); bytes=$(number "$r" bytes); link=$(field "$r" url | sed 's/\\u0026/\&/g')
  printf '%s' "$name" | grep -q "$NAME_RE" || { say "K12 Stack sent a name this program does not trust."; exit 1; }
  tmp="$DEST/.$name.part"
  if ! curl -fsS --max-time 3600 -o "$tmp" "$link"; then
    rm -f "$tmp"; ask fetched "{\"backup\":\"$backup\",\"ok\":false,\"error\":\"The download did not finish.\"}" >/dev/null || true
    say "The download of $name did not finish."; exit 1
  fi
  got=$(sha "$tmp"); size=$(wc -c < "$tmp" | tr -d ' ')
  if [ "$got" != "$want" ] || [ "$size" != "$bytes" ]; then
    rm -f "$tmp"; ask fetched "{\"backup\":\"$backup\",\"ok\":false,\"error\":\"The copy arrived damaged (its fingerprint did not match).\"}" >/dev/null || true
    say "$name arrived damaged and was not kept."; exit 1
  fi
  mv -f "$tmp" "$DEST/$name"
  ask fetched "{\"backup\":\"$backup\",\"ok\":true}" >/dev/null
  say "Saved $name ($size bytes, fingerprint checked)."
done

# Keep only the newest copies this program saved (names sort by date). Other files in the folder are never touched.
n=0
for f in $(ls -1 "$DEST" | grep "$NAME_RE" | sort -r); do
  n=$((n + 1))
  if [ $n -gt "${keep:-8}" ]; then rm -f "$DEST/$f"; say "Removed the older copy $f."; fi
done
