# K12 Stack backup computer, for Windows (0725, docs/runbooks/district-backups.md). It fetches each new sealed backup of
# the district's records from K12 Stack and saves it to a folder on this computer: a USB drive, a network share
# (\\server\share\k12) or a NAS. The copies are sealed with the district's backup keys before they leave K12 Stack, so
# the folder only ever holds files nobody can open without one of the district's backup key files.
#
# Set up once, in PowerShell (the fetch key comes from Core > Backups > Where copies go > Make the fetch key):
#   powershell -ExecutionPolicy Bypass -File district-backup-agent.ps1 -Setup -Url https://<project>.supabase.co/functions/v1/district-backup -Folder E:\K12Backups
#   (it asks for the fetch key and keeps it encrypted with Windows' own protection for this account, on this computer)
# Then schedule it in Task Scheduler every few hours, as the same account:
#   powershell -ExecutionPolicy Bypass -File C:\K12\district-backup-agent.ps1
# Each run: asks for the newest copy this computer doesn't have, downloads it, checks its size and SHA-256 fingerprint,
# saves it under its own name, tells K12 Stack it arrived, and keeps only the newest copies (as many as the place in
# Core > Backups says; files with other names are never touched). Windows PowerShell 5.1 or PowerShell 7.
param([switch]$Setup, [string]$Url, [string]$Folder)
$ErrorActionPreference = 'Stop'
$Conf = Join-Path $env:APPDATA 'K12Stack\backup-agent.json'
$NameRe = '^k12stack-backup-\d{8}-\d{4}-[0-9a-f]{8}\.k12b$'
function Say($m) { Write-Output ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm'), $m) }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if ($Setup) {
  if ($Url -notmatch '^https://[^/]+/functions/v1/district-backup$') { throw "The address is K12 Stack's district-backup address, ending in /functions/v1/district-backup." }
  if (-not $Folder) { throw 'Say which folder to save to with -Folder.' }
  $secure = Read-Host 'Paste the fetch key (it is not shown)' -AsSecureString
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
  if ($plain -notmatch '^k12bf1\.[0-9a-f-]{36}\.[0-9a-f-]{36}\.[0-9a-f]{64}$') { throw 'That is not a K12 Stack fetch key.' }
  New-Item -ItemType Directory -Force -Path (Split-Path $Conf) | Out-Null
  # ConvertFrom-SecureString without a key uses Windows DPAPI: only this account on this computer can read it back.
  @{ url = $Url; folder = $Folder; key = (ConvertFrom-SecureString $secure) } | ConvertTo-Json | Set-Content -Path $Conf -Encoding UTF8
  Say "Saved in $Conf. Now schedule this script in Task Scheduler, as this account."
  exit 0
}

if (-not (Test-Path $Conf)) { throw "Not set up yet: run this script with -Setup -Url <address> -Folder <folder>." }
$c = Get-Content $Conf -Raw | ConvertFrom-Json
$key = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR((ConvertTo-SecureString $c.key)))
$dest = $c.folder
if (-not (Test-Path -PathType Container $dest)) { Say "The folder $dest is not there (is the drive plugged in?). Nothing fetched."; exit 1 }

function Ask($route, $body) {
  try {
    return Invoke-RestMethod -Method Post -Uri "$($c.url)?do=$route" -Headers @{ 'x-k12-fetch-key' = $key } -ContentType 'application/json' -Body ($body | ConvertTo-Json -Compress) -TimeoutSec 60
  } catch {
    $reason = $null
    try { $reason = ($_.ErrorDetails.Message | ConvertFrom-Json).reason } catch {}
    if (-not $reason) { $reason = 'K12 Stack could not be reached.' }
    throw $reason
  }
}

$keep = 8
for ($i = 0; $i -lt 10; $i++) {
  try { $r = Ask 'fetch' @{} } catch { Say "Nothing fetched: $_"; exit 1 }
  if ($r.keep_count) { $keep = [int]$r.keep_count }
  if (-not $r.backup) { Say 'Nothing new to fetch.'; break }
  if ($r.name -notmatch $NameRe) { Say 'K12 Stack sent a name this script does not trust.'; exit 1 }
  $tmp = Join-Path $dest ".$($r.name).part"
  try { Invoke-WebRequest -Uri $r.url -OutFile $tmp -UseBasicParsing -TimeoutSec 3600 }
  catch { Remove-Item -Force -ErrorAction SilentlyContinue $tmp; try { Ask 'fetched' @{ backup = $r.backup; ok = $false; error = 'The download did not finish.' } | Out-Null } catch {}; Say "The download of $($r.name) did not finish."; exit 1 }
  $got = (Get-FileHash -Algorithm SHA256 $tmp).Hash.ToLower()
  $size = (Get-Item $tmp).Length
  if ($got -ne $r.sha256 -or $size -ne [int64]$r.bytes) {
    Remove-Item -Force $tmp
    try { Ask 'fetched' @{ backup = $r.backup; ok = $false; error = 'The copy arrived damaged (its fingerprint did not match).' } | Out-Null } catch {}
    Say "$($r.name) arrived damaged and was not kept."; exit 1
  }
  Move-Item -Force $tmp (Join-Path $dest $r.name)
  Ask 'fetched' @{ backup = $r.backup; ok = $true } | Out-Null
  Say "Saved $($r.name) ($size bytes, fingerprint checked)."
}

# Keep only the newest copies this script saved (names sort by date). Other files in the folder are never touched.
Get-ChildItem -File $dest | Where-Object { $_.Name -match $NameRe } | Sort-Object Name -Descending | Select-Object -Skip $keep |
  ForEach-Object { Remove-Item -Force $_.FullName; Say "Removed the older copy $($_.Name)." }
