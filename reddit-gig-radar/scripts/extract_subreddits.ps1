<#
.SYNOPSIS
  reddit-gig-radar: extract r/<name> tokens from pasted text / a screenshot transcript into communities.csv.

.DESCRIPTION
  Reads text from -InputFile and/or -Text, finds every r/<name> token, drops feed pseudo-communities
  (r/all, r/popular, ...), dedupes case-insensitively against the existing -OutCsv and appends new
  rows: subreddit,category,priority,source,status,notes + the activity verification columns
  (activity_status,activity_checked_at,latest_post_at,latest_hiring_at,hiring_sample,activity_note),
  which start blank and are preserved when the file is re-run.

  NOTE: ASCII only so Windows PowerShell 5.1 reads this file correctly without a BOM.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\extract_subreddits.ps1 -Text "r/forhire, r/FreelanceIndia" -OutCsv "$env:TEMP\opencode\reddit-gig-radar\communities.csv" -Source "manual"
#>
[CmdletBinding()]
param(
  [string]$InputFile = '',
  [string]$Text = '',
  [Parameter(Mandatory = $true)][string]$OutCsv,
  [string]$Source = 'manual',
  [string]$Category = 'uncategorized',
  [ValidateSet('A', 'B', 'C')][string]$Priority = 'B',
  [string]$Status = 'captured'
)

$ErrorActionPreference = 'Stop'
$baseCols = @('subreddit', 'category', 'priority', 'source', 'status', 'notes')
$activityCols = @('activity_status', 'activity_checked_at', 'latest_post_at', 'latest_hiring_at', 'hiring_sample', 'activity_note')
$cols = $baseCols + $activityCols

$raw = ''
if ($InputFile) {
  if (-not (Test-Path -LiteralPath $InputFile)) { throw "InputFile not found: $InputFile" }
  $raw += (Get-Content -LiteralPath $InputFile -Raw -Encoding UTF8)
}
if ($Text) { $raw += "`n" + $Text }
if (-not $raw.Trim()) { Write-Host 'No text supplied.'; return }

$ignore = @('all', 'popular', 'random', 'announcements', 'reddit', 'mod', 'home', 'explore', 'saved', 'rising', 'controversial', 'top', 'new', 'public', 'friends')

$found = New-Object System.Collections.ArrayList
$seenFound = @{}
foreach ($m in [regex]::Matches($raw, '(?i)(?<![A-Za-z0-9_])r\/([A-Za-z0-9_]{2,21})')) {
  $name = $m.Groups[1].Value
  $key = $name.ToLowerInvariant()
  if ($ignore -contains $key) { continue }
  if ($seenFound.ContainsKey($key)) { continue }
  $seenFound[$key] = $true
  [void]$found.Add($name)
}

# load existing rows
$rows = New-Object System.Collections.ArrayList
$existing = @{}
$rowIndex = @{}
if (Test-Path -LiteralPath $OutCsv) {
  foreach ($r in (Import-Csv -LiteralPath $OutCsv -Encoding UTF8)) {
    $name = [string]$r.subreddit
    if (-not $name) { continue }
    $key = ($name -replace '^/?[rR]/', '').ToLowerInvariant()
    if ($existing.ContainsKey($key)) { continue }
    $existing[$key] = $true
    $obj = [ordered]@{}
    foreach ($c in $cols) {
      $v = $r.$c
      if ($null -eq $v) { $v = '' }
      $obj[$c] = [string]$v
    }
    $rowRef = [pscustomobject]$obj
    [void]$rows.Add($rowRef)
    $rowIndex[$key] = $rowRef
  }
}

$added = @()
$promoted = @()
foreach ($name in $found) {
  $key = $name.ToLowerInvariant()
  if ($existing.ContainsKey($key)) {
    # upgrade a reference candidate to captured when a screenshot finally shows it
    $row = $rowIndex[$key]
    if ($row -and $row.status -eq 'candidate' -and $Status -eq 'captured') {
      $row.status = 'captured'
      if ($Source -and ($row.source -notmatch [regex]::Escape($Source))) { $row.source = (($row.source.Trim() + '; ' + $Source).Trim('; ')) }
      if ($row.category -eq 'uncategorized' -and $Category -ne 'uncategorized') { $row.category = $Category }
      $promoted += $name
    }
    continue
  }
  $existing[$key] = $true
  $obj = [ordered]@{
    subreddit = $name
    category  = $Category
    priority  = $Priority
    source    = $Source
    status    = $Status
    notes     = ''
  }
  foreach ($c in $activityCols) { $obj[$c] = '' }
  [void]$rows.Add([pscustomobject]$obj)
  $added += $name
}

$dir = Split-Path -Parent $OutCsv
if ($dir -and -not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
$tmp = $OutCsv + '.tmp'
if (@($rows).Count -eq 0) {
  Set-Content -LiteralPath $tmp -Value ($cols -join ',') -Encoding UTF8
} else {
  @($rows) | Export-Csv -LiteralPath $tmp -NoTypeInformation -Encoding UTF8
}
Move-Item -LiteralPath $tmp -Destination $OutCsv -Force

Write-Host ("Found {0} subreddit names in input; added {1} new; promoted {2} candidate(s) to captured; total in communities.csv: {3}" -f $found.Count, $added.Count, $promoted.Count, (@($rows)).Count)
if ($added.Count -gt 0) { Write-Host ("Added: " + (($added | ForEach-Object { 'r/' + $_ }) -join ', ')) }
if ($promoted.Count -gt 0) { Write-Host ("Promoted candidate -> captured: " + (($promoted | ForEach-Object { 'r/' + $_ }) -join ', ')) }
$dups = @($found | Where-Object { -not ($added -contains $_) })
if ($dups.Count -gt 0) { Write-Host ("Already present (skipped): " + (($dups | ForEach-Object { 'r/' + $_ }) -join ', ')) }
