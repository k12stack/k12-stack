#!/usr/bin/env bash
# Fetch the newest nightly full copy to a folder you choose (an external drive, say), so a copy also lives offline,
# away from GitHub and Supabase. Runs on a Mac or Linux with the GitHub CLI signed in as you (gh auth login).
#   bash scripts/full-backup-pull.sh OWNER/BACKUPS-REPO /Volumes/MyDrive/k12stack-backups [--all]
# Downloads the newest copy (or, with --all, every copy the folder doesn't have yet), joins a copy that was uploaded
# in parts, and checks its SHA-256. It stays sealed: open it only when you need it (docs/runbooks/restore-full-backup.md).
set -euo pipefail
repo="${1:?Usage: full-backup-pull.sh OWNER/BACKUPS-REPO FOLDER [--all]}"
dest="${2:?Usage: full-backup-pull.sh OWNER/BACKUPS-REPO FOLDER [--all]}"
all="${3:-}"
command -v gh >/dev/null || { echo "Install the GitHub CLI first (https://cli.github.com) and run: gh auth login"; exit 2; }
sha() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
mkdir -p "$dest"; cd "$dest"
tags="$(gh release list -R "$repo" --limit 400 --json tagName --jq '.[] | select(.tagName | startswith("full-")) | .tagName' | sort -r)"
[ -n "$tags" ] || { echo "No copies in $repo yet."; exit 1; }
[ "$all" = --all ] || tags="$(head -n 1 <<<"$tags")"
got=0
while read -r tag; do
  [ -e "$tag/.complete" ] && continue
  mkdir -p "$tag"
  gh release download "$tag" -R "$repo" --dir "$tag" --clobber
  ( cd "$tag"
    for first in *.k12b.part-000; do
      [ -e "$first" ] || continue
      whole="${first%.part-000}"; cat "$whole".part-* > "$whole" && rm "$whole".part-*
    done
    sha -c ./*.sha256 >/dev/null || { echo "FAILED: $tag does not match its SHA-256; delete the folder and try again."; exit 1; }
    : > .complete )
  echo "Fetched and checked: $dest/$tag"
  got=$((got + 1))
done <<<"$tags"
[ "$got" -gt 0 ] || echo "Already up to date."
