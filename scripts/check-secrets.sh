#!/usr/bin/env bash
# Fails if anything that looks like a key or token is in the repository.
# Prints file, line and the kind of secret, never the secret itself.
# Usage: scripts/check-secrets.sh [folder]   (default: the repository root)
set -uo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
declare -A patterns=(
  ["Google API key"]='AIza[0-9A-Za-z_-]{35}'
  ["Anthropic key"]='sk-ant-[A-Za-z0-9_-]{20,}'
  ["OpenAI key"]='sk-(proj-)?[A-Za-z0-9_-]{32,}'
  ["GitHub token"]='gh[pousr]_[A-Za-z0-9]{36,}'
  ["Supabase/JWT key"]='eyJhbGciOiJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{20,}'
  ["Supabase secret key"]='sb_secret_[A-Za-z0-9_-]{20,}'
  ["AWS access key"]='AKIA[0-9A-Z]{16}'
  ["Private key"]='-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
)
found=0
for name in "${!patterns[@]}"; do
  while IFS= read -r hit; do
    [ -z "$hit" ] && continue
    echo "SECRET? ${hit%%:*}:$(echo "$hit" | cut -d: -f2): $name"
    found=1
  done < <(grep -rEn --binary-files=without-match \
             --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=dist --exclude=check-secrets.sh \
             -e "${patterns[$name]}" "$root" 2>/dev/null | cut -d: -f1,2)
done
if [ "$found" = 1 ]; then
  echo "Remove these, rotate the keys, and keep secrets in Supabase or Vercel settings only."
  exit 1
fi
echo "No secrets found."
