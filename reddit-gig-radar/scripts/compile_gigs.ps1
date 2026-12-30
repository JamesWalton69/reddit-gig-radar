<#
.SYNOPSIS
  reddit-gig-radar: compile gigs_screened.csv into the human-readable gigs.md deliverable.

.DESCRIPTION
  Groups INCLUDE rows (then MAYBE rows) by gig_category and lists EXCLUDE rows for audit.
  Header shows counts, target progress and the India-fit share of INCLUDE+MAYBE rows.
  Optional -CommunitiesCsv adds a community-activity line (active-hiring / some-hiring /
  no-hiring / inactive / inaccessible) from the activity_status column of communities.csv.
  Optional -NotesFile text is inserted under "## Run notes" (screenshots processed, queries
  run, gaps, etc.).

  ASCII only so Windows PowerShell 5.1 reads it without a BOM. Output is UTF-8.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\compile_gigs.ps1 -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv" -OutMd "$env:TEMP\opencode\reddit-gig-radar\gigs.md" -Target 100
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$InCsv,
  [Parameter(Mandatory = $true)][string]$OutMd,
  [int]$Target = 100,
  [string]$NotesFile = '',
  [string]$CommunitiesCsv = '',
  [string]$GeneratedOn = ''
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $InCsv)) { throw "InCsv not found: $InCsv" }
if (-not $GeneratedOn) { $GeneratedOn = (Get-Date).ToString('yyyy-MM-dd') }

$rows = @(Import-Csv -LiteralPath $InCsv -Encoding UTF8)

$catOrder = @('india-money', 'india-freelance', 'hire-board', 'creative-gig', 'microtask',
              'survey-research', 'tech-automation', 'career-freshers', 'general-freelance', 'uncategorized')
$catName = @{
  'india-money'       = 'India money & side income'
  'india-freelance'   = 'India freelance'
  'hire-board'        = 'Hiring boards (remote / India-tagged only)'
  'creative-gig'      = 'Creative & language gigs'
  'microtask'         = 'Microtask platforms'
  'survey-research'   = 'Paid research & surveys'
  'tech-automation'   = 'Tech & automation gigs'
  'career-freshers'   = 'Career & freshers communities'
  'general-freelance' = 'General freelance'
  'uncategorized'     = 'Uncategorized'
}
$indiaOK = @('india-only', 'india-eligible', 'worldwide-remote')

function Get-CategoryKey([string]$c) {
  $k = ([string]$c).Trim().ToLowerInvariant()
  if ($catOrder -contains $k) { return $k }
  return 'uncategorized'
}
function Esc-Md([string]$s) {
  if (-not $s) { return '' }
  $t = $s -replace '\\', '\\\\'
  $t = $t -replace '\[', '\[' -replace '\]', '\]'
  return $t
}

$inc = @($rows | Where-Object { ([string]$_.verdict).Trim().ToUpperInvariant() -eq 'INCLUDE' })
$may = @($rows | Where-Object { ([string]$_.verdict).Trim().ToUpperInvariant() -eq 'MAYBE' })
$exc = @($rows | Where-Object { ([string]$_.verdict).Trim().ToUpperInvariant() -eq 'EXCLUDE' })
$unscreened = @($rows | Where-Object { @('INCLUDE', 'MAYBE', 'EXCLUDE') -notcontains ([string]$_.verdict).Trim().ToUpperInvariant() })
$live = @($inc) + @($may)
$indiaCount = @($live | Where-Object { $indiaOK -contains ([string]$_.india_fit).Trim().ToLowerInvariant() }).Count
$indiaPct = 0
if ($live.Count -gt 0) { $indiaPct = [int][math]::Round(100.0 * $indiaCount / $live.Count) }
$commStatuses = @('active-hiring', 'some-hiring', 'no-hiring', 'inactive', 'inaccessible')
$commCounts = @{}
foreach ($s in $commStatuses) { $commCounts[$s] = 0 }
$commChecked = 0
$commDate = ''
if ($CommunitiesCsv -and (Test-Path -LiteralPath $CommunitiesCsv)) {
  foreach ($cr in (Import-Csv -LiteralPath $CommunitiesCsv -Encoding UTF8)) {
    $st = ([string]$cr.activity_status).Trim().ToLowerInvariant()
    if (-not $st) { continue }
    $commChecked++
    if ($commCounts.ContainsKey($st)) { $commCounts[$st] = $commCounts[$st] + 1 }
    $d = ([string]$cr.activity_checked_at).Trim()
    if ($d -gt $commDate) { $commDate = $d }
  }
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('# Reddit Gig Radar - curated lead list')
[void]$sb.AppendLine('')
[void]$sb.AppendLine(("Generated: {0} | Target: {1} INCLUDE | Rows screened: {2}" -f $GeneratedOn, $Target, $rows.Count))
$extra = ''
if ($unscreened.Count -gt 0) { $extra = (" | Unscreened rows (no verdict yet): {0}" -f $unscreened.Count) }
[void]$sb.AppendLine(("INCLUDE: {0} / {1} target | MAYBE: {2} | EXCLUDE: {3} | India fit (of INCLUDE+MAYBE): {4}/{5} ({6}%){7}" -f $inc.Count, $Target, $may.Count, $exc.Count, $indiaCount, $live.Count, $indiaPct, $extra))
if ($commChecked -gt 0) {
  $dtxt = ''
  if ($commDate) { $dtxt = " on $commDate" }
  [void]$sb.AppendLine(("Communities with hiring activity ({0} checked{1}): active-hiring {2} | some-hiring {3} | no-hiring {4} | inactive {5} | inaccessible {6}" -f $commChecked, $dtxt, $commCounts['active-hiring'], $commCounts['some-hiring'], $commCounts['no-hiring'], $commCounts['inactive'], $commCounts['inaccessible']))
}
[void]$sb.AppendLine('')
[void]$sb.AppendLine('> These are leads to evaluate, not verified offers: verify the poster, the pay and the subreddit rules before doing any work, and never pay any fee to get a gig.')
[void]$sb.AppendLine('')

if ($NotesFile -and (Test-Path -LiteralPath $NotesFile)) {
  $notes = (Get-Content -LiteralPath $NotesFile -Raw -Encoding UTF8)
  if ($notes -and $notes.Trim()) {
    [void]$sb.AppendLine('## Run notes')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine($notes.Trim())
    [void]$sb.AppendLine('')
  }
}

# ---- summary table
[void]$sb.AppendLine('## Summary')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('| Category | INCLUDE | MAYBE |')
[void]$sb.AppendLine('|---|---|---|')
foreach ($c in $catOrder) {
  $ic = @($inc | Where-Object { (Get-CategoryKey $_.gig_category) -eq $c }).Count
  $mc = @($may | Where-Object { (Get-CategoryKey $_.gig_category) -eq $c }).Count
  [void]$sb.AppendLine(("| {0} | {1} | {2} |" -f $catName[$c], $ic, $mc))
}
[void]$sb.AppendLine(("| **Total** | **{0}** | **{1}** |" -f $inc.Count, $may.Count))
[void]$sb.AppendLine('')

function Add-Entry([System.Text.StringBuilder]$b, [object]$r, [int]$n) {
  $title = Esc-Md ([string]$r.title)
  $url = ([string]$r.url).Trim()
  $posted = ([string]$r.date_hint).Trim()
  if (-not $posted) { $posted = 'date not shown' }
  $pay = ([string]$r.pay_hint).Trim()
  if (-not $pay) { $pay = 'not stated - ask' }
  $fitParts = @()
  foreach ($x in @([string]$r.india_fit, [string]$r.work_type)) { if ($x.Trim()) { $fitParts += $x.Trim() } }
  $fit = ($fitParts -join ' | ')
  if ($fit) { $fit = $fit + ' | ' }
  $score = ([string]$r.score).Trim(); if (-not $score) { $score = '?' }
  $flags = ([string]$r.scam_flags).Trim(); if (-not $flags) { $flags = 'none observed' }
  $why = ([string]$r.why_fit).Trim(); if (-not $why) { $why = 'not stated - open the thread' }
  $apply = ([string]$r.how_to_apply).Trim(); if (-not $apply) { $apply = 'not stated - open the thread' }
  $sub = ([string]$r.subreddit).Trim()
  [void]$b.AppendLine(("#### {0}. [{1}]({2})" -f $n, $title, $url))
  [void]$b.AppendLine(("- **Subreddit:** r/{0} | **Posted:** {1} | **Pay:** {2}" -f $sub, $posted, $pay))
  [void]$b.AppendLine(("- **Fit:** {0}score {1}/5" -f $fit, $score))
  [void]$b.AppendLine(("- **Why:** {0}" -f $why))
  [void]$b.AppendLine(("- **Apply:** {0}" -f $apply))
  [void]$b.AppendLine(("- **Flags:** {0}" -f $flags))
  [void]$b.AppendLine('')
}

# ---- INCLUDE section
[void]$sb.AppendLine(("## INCLUDE ({0})" -f $inc.Count))
[void]$sb.AppendLine('')
if ($inc.Count -eq 0) {
  [void]$sb.AppendLine('_No leads reached INCLUDE in this batch. See MAYBE below and the gap noted in Run notes._')
  [void]$sb.AppendLine('')
}
$n = 0
foreach ($c in $catOrder) {
  $group = @($inc | Where-Object { (Get-CategoryKey $_.gig_category) -eq $c })
  if ($group.Count -eq 0) { continue }
  [void]$sb.AppendLine(("### {0} ({1})" -f $catName[$c], $group.Count))
  [void]$sb.AppendLine('')
  foreach ($r in $group) { $n++; Add-Entry $sb $r $n }
}

# ---- MAYBE section
[void]$sb.AppendLine(("## MAYBE ({0})" -f $may.Count))
[void]$sb.AppendLine('')
if ($may.Count -eq 0) {
  [void]$sb.AppendLine('_No MAYBE rows._')
  [void]$sb.AppendLine('')
}
$n = 0
foreach ($c in $catOrder) {
  $group = @($may | Where-Object { (Get-CategoryKey $_.gig_category) -eq $c })
  if ($group.Count -eq 0) { continue }
  [void]$sb.AppendLine(("### {0} ({1})" -f $catName[$c], $group.Count))
  [void]$sb.AppendLine('')
  foreach ($r in $group) { $n++; Add-Entry $sb $r $n }
}

# ---- excluded (audit)
[void]$sb.AppendLine(("## Excluded ({0} rows kept for audit)" -f $exc.Count))
[void]$sb.AppendLine('')
foreach ($r in $exc) {
  $t = Esc-Md ([string]$r.title)
  $w = ([string]$r.why_fit).Trim(); if (-not $w) { $w = 'excluded' }
  [void]$sb.AppendLine(("- [{0}]({1}) (r/{2}) - {3}" -f $t, ([string]$r.url).Trim(), ([string]$r.subreddit).Trim(), $w))
}
[void]$sb.AppendLine('')

$dir = Split-Path -Parent $OutMd
if ($dir -and -not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
[System.IO.File]::WriteAllText($OutMd, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))

$extraMsg = ''
if ($commChecked -gt 0) { $extraMsg = (" | communities checked={0} (active={1}, some={2}, no-hiring={3}, inactive={4}, inaccessible={5})" -f $commChecked, $commCounts['active-hiring'], $commCounts['some-hiring'], $commCounts['no-hiring'], $commCounts['inactive'], $commCounts['inaccessible']) }
Write-Host ("Compiled {0} rows -> INCLUDE={1} MAYBE={2} EXCLUDE={3} unscreened={4} | India fit {5}/{6} ({7}%){8} -> {9}" -f $rows.Count, $inc.Count, $may.Count, $exc.Count, $unscreened.Count, $indiaCount, $live.Count, $indiaPct, $extraMsg, $OutMd)
