<#
.SYNOPSIS
  reddit-gig-radar: annotate raw Reddit gig hits with heuristic flags + verdict hints, ready for agent screening.

.DESCRIPTION
  Reads gigs_raw.csv, writes gigs_screened.csv with the full output schema. Adds keyword-based hint
  columns (flag_onsite, flag_job, flag_scam, flag_unpaid, flag_remote, flag_india, flag_pay,
  verdict_hint). These are HINTS ONLY - the agent reads each row and sets the real columns
  (gig_category, work_type, india_fit, pay_hint, score, verdict, scam_flags, why_fit, how_to_apply).

  Re-running is safe: agent-entered columns already present in -OutCsv are preserved by URL.

  NOTE: ASCII only so Windows PowerShell 5.1 reads this file correctly without a BOM.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\flag_candidates.ps1 -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_raw.csv" -OutCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv"
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$InCsv,
  [Parameter(Mandatory = $true)][string]$OutCsv
)

$ErrorActionPreference = 'Stop'

$outCols = @('id', 'subreddit', 'title', 'url', 'date_hint', 'pay_hint', 'gig_category', 'work_type', 'india_fit',
             'score', 'verdict', 'scam_flags', 'why_fit', 'how_to_apply',
             'flag_onsite', 'flag_job', 'flag_scam', 'flag_unpaid', 'flag_remote', 'flag_india', 'flag_pay',
             'verdict_hint', 'query', 'engine', 'snippet', 'fetched_at')
$agentCols = @('pay_hint', 'gig_category', 'work_type', 'india_fit', 'score', 'verdict', 'scam_flags', 'why_fit', 'how_to_apply')

if (-not (Test-Path -LiteralPath $InCsv)) { throw "InCsv not found: $InCsv" }

$rupee = [string][char]0x20B9
$patterns = @{
  onsite = '(?i)\b(on[- ]?site|in[- ]office|office[- ]based|work from office|wfo|walk[- ]?in|hybrid|relocat\w*|local candidates?)\b'
  job    = '(?i)\b(full[- ]?time|permanent|salaried|salary|lpa|ctc|per annum|resume|cv|shortlist\w*|interview\w*|recruit\w*|joining|designation|years? of experience)\b'
  scam   = '(?i)\b(registration fee|joining fee|security deposit|refundable|investment|invest|trading|forex|crypto\w*|usdt|bitcoin|binance|airdrop|telegram|whatsapp|kyc|aadhaar|aadhar|pan card|otp|net ?banking|debit card|credit card|loan|training fee|deposit|prepaid|recharge|gift card|money doubling|guaranteed income|guaranteed returns?)\b'
  unpaid = '(?i)\b(unpaid|no pay|for free|free work|rev[- ]?share|revenue share|equity only|rp only|exposure|volunteer\w*)\b'
  remote = '(?i)\b(remote|work from home|wfh|from home|anywhere|worldwide|any location|virtual|online|part[- ]?time|freelanc\w*|flexible)\b'
  india  = '(?i)(\b(india|indian|bharat|bangalore|bengaluru|mumbai|delhi|ncr|pune|hyderabad|chennai|kolkata|ahmedabad|jaipur|noida|gurgaon|gurugram|lucknow|chandigarh|indore|kochi|coimbatore|inr|rupee\w*|lakh|crore)\b|\brs\.?\s?\d|' + [regex]::Escape($rupee) + ')'
  pay    = '(?i)(\b(usd|eur|gbp|inr|rupee\w*|paid|pay|stipend|salary|commission|budget|compensation|honorarium|rate)\b|\brs\.?\s?\d|per (task|hour|hourly|month|project|piece|word|video|reel|minute)|\$|' + [regex]::Escape($rupee) + ')'
  gig    = '(?i)\b(hiring|for hire|paid|gig|task|tasks|commission|freelanc\w*|part[- ]?time|project|one[- ]?off|micro[- ]?task|quick job|help wanted)\b'
}

function Get-Hints([string]$Text) {
  $text = [string]$Text
  if (-not $text) { $text = '' }
  $fl = @{}
  foreach ($k in @('onsite', 'job', 'scam', 'unpaid', 'remote', 'india', 'pay', 'gig')) {
    $fl[$k] = [bool]([regex]::IsMatch($text, $patterns[$k]))
  }
  $score = 0
  if ($fl.india) { $score += 2 }
  if ($fl.remote) { $score += 2 }
  if ($fl.pay) { $score += 1 }
  if ($fl.gig) { $score += 1 }
  if ($fl.onsite) { $score -= 3 }
  if ($fl.job) { $score -= 2 }
  if ($fl.scam) { $score -= 2 }
  if ($fl.unpaid) { $score -= 3 }
  if ($fl.onsite -or $fl.unpaid) { $hint = 'EXCLUDE?' }
  elseif ($fl.scam) { $hint = 'MAYBE-scam?' }
  elseif ($fl.india -and $fl.remote) { $hint = 'INCLUDE?' }
  elseif ($fl.india -or $fl.remote) { $hint = 'MAYBE?' }
  else { $hint = 'NEEDS-REVIEW' }
  return @{ flags = $fl; hint = $hint; score = $score }
}

# ---- load raw rows (first occurrence per URL wins)
$rawByUrl = @{}
$rawOrder = New-Object System.Collections.ArrayList
foreach ($r in (Import-Csv -LiteralPath $InCsv -Encoding UTF8)) {
  $u = ([string]$r.url).Trim()
  if (-not $u) { continue }
  $key = $u.ToLowerInvariant()
  if ($rawByUrl.ContainsKey($key)) { continue }
  $rawByUrl[$key] = $r
  [void]$rawOrder.Add($key)
}

# ---- load previous screened output (keeps agent-entered columns and order)
$prevByUrl = @{}
$prevOrder = New-Object System.Collections.ArrayList
if (Test-Path -LiteralPath $OutCsv) {
  foreach ($p in (Import-Csv -LiteralPath $OutCsv -Encoding UTF8)) {
    $u = ([string]$p.url).Trim()
    if (-not $u) { continue }
    $key = $u.ToLowerInvariant()
    if ($prevByUrl.ContainsKey($key)) { continue }
    $prevByUrl[$key] = $p
    if ($rawByUrl.ContainsKey($key)) { [void]$prevOrder.Add($key) }
  }
}

$urls = New-Object System.Collections.ArrayList
foreach ($k in $prevOrder) { [void]$urls.Add($k) }
foreach ($k in $rawOrder) { if (-not $prevByUrl.ContainsKey($k)) { [void]$urls.Add($k) } }

# ---- build rows
$out = New-Object System.Collections.ArrayList
$id = 0
$hintCounts = @{}
foreach ($hn in @('EXCLUDE?', 'MAYBE-scam?', 'INCLUDE?', 'MAYBE?', 'NEEDS-REVIEW')) { $hintCounts[$hn] = 0 }
foreach ($key in $urls) {
  $id++
  $r = $rawByUrl[$key]
  $title = [string]$r.title
  $snippet = [string]$r.snippet
  $h = Get-Hints ($title + ' ' + $snippet)
  if ($hintCounts.ContainsKey($h.hint)) { $hintCounts[$h.hint] = $hintCounts[$h.hint] + 1 }

  $keep = @{}
  if ($prevByUrl.ContainsKey($key)) {
    $p = $prevByUrl[$key]
    foreach ($c in $agentCols) {
      $v = [string]$p.$c
      if ($v) { $keep[$c] = $v }
    }
  }

  $obj = [ordered]@{}
  $obj.id = [string]$id
  $obj.subreddit = [string]$r.subreddit
  $obj.title = $title
  $obj.url = [string]$r.url
  $obj.date_hint = [string]$r.date_hint
  foreach ($c in $agentCols) {
    if ($keep.ContainsKey($c)) { $obj[$c] = [string]$keep[$c] } else { $obj[$c] = '' }
  }
  $obj.flag_onsite = $(if ($h.flags.onsite) { 'yes' } else { '' })
  $obj.flag_job = $(if ($h.flags.job) { 'yes' } else { '' })
  $obj.flag_scam = $(if ($h.flags.scam) { 'yes' } else { '' })
  $obj.flag_unpaid = $(if ($h.flags.unpaid) { 'yes' } else { '' })
  $obj.flag_remote = $(if ($h.flags.remote) { 'yes' } else { '' })
  $obj.flag_india = $(if ($h.flags.india) { 'yes' } else { '' })
  $obj.flag_pay = $(if ($h.flags.pay) { 'yes' } else { '' })
  $obj.verdict_hint = $h.hint
  $obj.query = [string]$r.query
  $obj.engine = [string]$r.engine
  $obj.snippet = $snippet
  $obj.fetched_at = [string]$r.fetched_at
  [void]$out.Add([pscustomobject]$obj)
}

$dir = Split-Path -Parent $OutCsv
if ($dir -and -not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
$tmp = $OutCsv + '.tmp'
if (@($out).Count -eq 0) {
  Set-Content -LiteralPath $tmp -Value ($outCols -join ',') -Encoding UTF8
} else {
  @($out) | Export-Csv -LiteralPath $tmp -NoTypeInformation -Encoding UTF8
}
Move-Item -LiteralPath $tmp -Destination $OutCsv -Force

$decided = @($out | Where-Object { $_.verdict }).Count
Write-Host ("Screened rows: {0}  (agent-decided verdicts already present: {1}) -> {2}" -f @($out).Count, $decided, $OutCsv)
Write-Host ("Hints: INCLUDE?={0}  MAYBE?={1}  NEEDS-REVIEW={2}  MAYBE-scam?={3}  EXCLUDE?={4}" -f $hintCounts['INCLUDE?'], $hintCounts['MAYBE?'], $hintCounts['NEEDS-REVIEW'], $hintCounts['MAYBE-scam?'], $hintCounts['EXCLUDE?'])
Write-Host 'Hints are keyword guesses only. Read each row and set the real columns per references/screening-rubric.md.'
