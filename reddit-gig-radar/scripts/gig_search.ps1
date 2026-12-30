<#
.SYNOPSIS
  reddit-gig-radar: minimal, paced search for Reddit gig posts (DuckDuckGo HTML first, Brave HTML fallback).

.DESCRIPTION
  Reads one query per line from -QueriesFile (blank lines and lines starting with # are ignored).
  Runs at most -MaxQueries of them (queries already present in -LogFile are skipped, so a rerun
  resumes instead of repeating). Keeps only reddit.com/r/<sub>/comments/... URLs, dedupes against
  the existing -OutCsv and appends new rows.

  Both engines are free, unauthenticated HTML endpoints and they throttle hard. Keep -DelaySec
  generous (30+ seconds). When an engine returns its throttle page the script marks it blocked for
  this run, switches engine once (in auto mode) and stops cleanly if both are blocked. Partial
  results are always saved.

  NOTE: this file is ASCII only on purpose so Windows PowerShell 5.1 reads it correctly without a BOM.

.PARAMETER QueriesFile
  Text file, one search query per line.

.PARAMETER OutCsv
  CSV that receives raw hits. Existing rows are loaded and kept; new unique URLs are appended.

.PARAMETER LogFile
  Optional log file (one pipe-delimited line per query). Also used to skip already-run queries.

.PARAMETER Engine
  auto (ddg then brave) | ddg | brave. Default auto.

.PARAMETER MaxQueries
  Hard cap on engine attempts for this invocation. Default 12.

.PARAMETER DelaySec
  Base pause between queries in seconds (plus 0-7 s jitter). Default 30.

.PARAMETER Freshness
  y = past year, m = past month, any = no freshness filter. Default any. Brave handles
  y/m well (tf=py/pm); DuckDuckGo's df=y/m often returns zero results on site:-scoped
  queries, so leave it on any when DuckDuckGo is the engine.

.PARAMETER MaxResolve
  Brave only: max redirect links resolved to real Reddit URLs per query (each resolve is one more
  request, so keep it small). Default 8.

.PARAMETER TimeoutSec
  Per-request timeout. Default 25.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\gig_search.ps1 -QueriesFile .\queries.txt -OutCsv .\gigs_raw.csv -LogFile .\searches.log
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$QueriesFile,
  [Parameter(Mandatory = $true)][string]$OutCsv,
  [string]$LogFile = '',
  [ValidateSet('auto', 'ddg', 'brave')][string]$Engine = 'auto',
  [int]$MaxQueries = 12,
  [int]$DelaySec = 30,
  [ValidateSet('y', 'm', 'any')][string]$Freshness = 'any',
  [int]$MaxResolve = 8,
  [int]$TimeoutSec = 25
)

$ErrorActionPreference = 'Stop'

$script:Columns = @('query', 'engine', 'subreddit', 'title', 'url', 'snippet', 'date_hint', 'fetched_at')
$script:UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
$script:Curl = $null
$cmd = Get-Command curl.exe -ErrorAction SilentlyContinue
if ($cmd) { $script:Curl = $cmd.Source }
if (-not $script:Curl) { throw 'curl.exe was not found on PATH (it ships with Windows 10 1803+).' }

function Clean-Text([string]$s) {
  if (-not $s) { return '' }
  $t = [System.Net.WebUtility]::HtmlDecode($s)
  $t = $t -replace '<[^>]+>', ' '
  $t = $t -replace '\s+', ' '
  return $t.Trim()
}

function Get-TempFile([string]$tag) {
  $dir = Join-Path ([System.IO.Path]::GetTempPath()) 'reddit-gig-radar-http'
  if (-not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
  return (Join-Path $dir ('{0}_{1}.html' -f $tag, [guid]::NewGuid().ToString('N')))
}

function Invoke-Page([string]$Url, [string]$OutFile) {
  $cargs = @('-s', '-L', '--compressed', '--max-time', "$TimeoutSec", '-A', $script:UserAgent,
             '-H', 'Accept-Language: en-US,en;q=0.9', '-o', $OutFile, '-w', '%{http_code}', $Url)
  $out = & $script:Curl @cargs 2>$null
  $code = 0
  if ($out) {
    $last = [string]($out | Select-Object -Last 1)
    [void][int]::TryParse($last.Trim(), [ref]$code)
  }
  return $code
}

function ConvertTo-RedditPostUrl([string]$Url) {
  if (-not $Url) { return '' }
  $u = [System.Net.WebUtility]::HtmlDecode($Url.Trim())
  $m = [regex]::Match($u, '[?&]uddg=([^&]+)')
  if ($m.Success) {
    $u = [uri]::UnescapeDataString($m.Groups[1].Value)
  } elseif ($u -match '^//duckduckgo\.com/l/') {
    return ''
  }
  if ($u -match '^//') { $u = 'https:' + $u }
  $m = [regex]::Match($u, '^https?://(?:www\.|old\.|m\.|new\.|np\.)?reddit\.com(/r/[A-Za-z0-9_]+/comments/[A-Za-z0-9]+[^?#\s]*)', 'IgnoreCase')
  if (-not $m.Success) { return '' }
  return ('https://www.reddit.com' + $m.Groups[1].Value)
}

function Invoke-DdgQuery([string]$Query) {
  $res = @{ status = 'ok'; http = 0; results = @(); note = '' }
  $enc = [uri]::EscapeDataString($Query)
  $url = 'https://html.duckduckgo.com/html/?q=' + $enc
  if ($Freshness -eq 'y') { $url += '&df=y' }
  elseif ($Freshness -eq 'm') { $url += '&df=m' }
  $tmp = Get-TempFile 'ddg'
  try {
    $code = Invoke-Page $url $tmp
    $res.http = $code
    $html = ''
    if (Test-Path -LiteralPath $tmp) { $html = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8 }
    if ($code -eq 202 -or ($html -match 'anomaly' -and $html -notmatch 'result__a')) {
      $res.status = 'blocked'
      return $res
    }
    if ($code -ne 200 -or -not $html) {
      $res.status = 'error'
      return $res
    }
    $chunks = $html -split 'result__body'
    $items = @()
    for ($i = 1; $i -lt $chunks.Count; $i++) {
      $ch = $chunks[$i]
      $aTag = [regex]::Match($ch, '<a[^>]*class="result__a"[^>]*>', 'Singleline')
      if (-not $aTag.Success) { continue }
      $href = [regex]::Match($aTag.Value, 'href="([^"]+)"').Groups[1].Value
      $postUrl = ConvertTo-RedditPostUrl $href
      if (-not $postUrl) { continue }
      $aFull = [regex]::Match($ch, '<a[^>]*class="result__a"[^>]*>(.*?)</a>', 'Singleline')
      $title = Clean-Text $aFull.Groups[1].Value
      $title = $title -replace '\s*[:\-]\s*r/[A-Za-z0-9_]+(\s*-\s*Reddit)?\s*$', ''
      $sM = [regex]::Match($ch, '<a[^>]*class="result__snippet"[^>]*>(.*?)</a>', 'Singleline')
      if (-not $sM.Success) { $sM = [regex]::Match($ch, '<div[^>]*class="result__snippet"[^>]*>(.*?)</div>', 'Singleline') }
      $snip = Clean-Text $sM.Groups[1].Value
      $items += [pscustomobject]@{ title = $title; url = $postUrl; snippet = $snip; date_hint = '' }
    }
    $res.results = $items
    return $res
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
  }
}

function Resolve-BraveLink([string]$Path) {
  if (-not $Path) { return '' }
  if ($Path -match '^https?://') { return (ConvertTo-RedditPostUrl $Path) }
  $tmp = Get-TempFile 'bravego'
  try {
    $code = Invoke-Page ('https://search.brave.com' + $Path) $tmp
    if ($code -ne 200 -or -not (Test-Path -LiteralPath $tmp)) { return '' }
    $html = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8
    $m = [regex]::Match($html, 'class="destination[^"]*"\s+href="([^"]+)"')
    if (-not $m.Success) { $m = [regex]::Match($html, '<a[^>]+href="(https?://[^"]+)"[^>]*class="[^"]*button[^"]*"') }
    if ($m.Success) { return (ConvertTo-RedditPostUrl $m.Groups[1].Value) }
    $m2 = [regex]::Match($html, 'https?://(?:www\.)?reddit\.com/r/[^"\s<]+/comments/[^"\s<]+')
    if ($m2.Success) { return (ConvertTo-RedditPostUrl $m2.Value) }
    return ''
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
  }
}

function Invoke-BraveQuery([string]$Query) {
  $res = @{ status = 'ok'; http = 0; results = @(); note = '' }
  $enc = [uri]::EscapeDataString($Query)
  $url = 'https://search.brave.com/search?q=' + $enc + '&source=web'
  if ($Freshness -eq 'y') { $url += '&tf=py' }
  elseif ($Freshness -eq 'm') { $url += '&tf=pm' }
  $tmp = Get-TempFile 'brave'
  try {
    $code = Invoke-Page $url $tmp
    $res.http = $code
    $html = ''
    if (Test-Path -LiteralPath $tmp) { $html = Get-Content -LiteralPath $tmp -Raw -Encoding UTF8 }
    if ($html -match 'decided to schedule a captcha' -or $html -match 'needs JavaScript to function' -or ($code -eq 200 -and $html.Length -lt 60000)) {
      $res.status = 'blocked'
      return $res
    }
    if ($code -ne 200 -or -not $html) {
      $res.status = 'error'
      return $res
    }
    $chunks = $html -split 'class="result-wrapper'
    $items = @()
    $resolved = 0
    for ($i = 1; $i -lt $chunks.Count; $i++) {
      $ch = $chunks[$i]
      $tM = [regex]::Match($ch, 'class="title[^"]*"[^>]*title="([^"]*)"')
      $title = Clean-Text $tM.Groups[1].Value
      $title = $title -replace '^r/[A-Za-z0-9_]+ on Reddit:\s*', ''
      if (-not $title) { continue }
      $cite = Clean-Text ([regex]::Match($ch, '<cite[^>]*>(.*?)</cite>', 'Singleline').Groups[1].Value)
      if ($cite -notmatch 'reddit\.com') { continue }
      $lM = [regex]::Match($ch, 'href="(/go/v1/[^"]+)"')
      if (-not $lM.Success) { continue }
      if ($resolved -ge $MaxResolve) { $res.note = 'resolve-cap'; continue }
      $sM = [regex]::Match($ch, 'class="inline-qa-question[^"]*"[^>]*>(.*?)</div>', 'Singleline')
      $snip = Clean-Text $sM.Groups[1].Value
      $dM = [regex]::Match($ch, '<span class="t-secondary">(.*?)</span>', 'Singleline')
      $date = Clean-Text $dM.Groups[1].Value
      $date = ($date -replace '\s*-\s*$', '').Trim()
      $postUrl = ''
      $resolved++
      try { $postUrl = Resolve-BraveLink $lM.Groups[1].Value } catch { $postUrl = '' }
      Start-Sleep -Milliseconds 900
      if ($postUrl) {
        $items += [pscustomobject]@{ title = $title; url = $postUrl; snippet = $snip; date_hint = $date }
      }
    }
    $res.results = $items
    return $res
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
  }
}

function Write-LogLine([string]$Line) {
  Write-Host $Line
  if ($LogFile) {
    try {
      $ldir = Split-Path -Parent $LogFile
      if ($ldir -and -not (Test-Path -LiteralPath $ldir)) { $null = New-Item -ItemType Directory -Path $ldir -Force }
      Add-Content -LiteralPath $LogFile -Value $Line -Encoding UTF8
    } catch { Write-Warning ("Could not write log: " + $_.Exception.Message) }
  }
}

function Get-LoggedQueries([string]$LogPath) {
  $set = @{}
  if ($LogPath -and (Test-Path -LiteralPath $LogPath)) {
    foreach ($line in (Get-Content -LiteralPath $LogPath -Encoding UTF8)) {
      # only completed (status=ok) queries are skipped; blocked/error attempts may be retried later
      if ($line -notmatch 'status=ok') { continue }
      $m = [regex]::Match($line, 'query=(.*)$')
      if ($m.Success) {
        $q = $m.Groups[1].Value.Trim()
        if ($q) { $set[$q.ToLowerInvariant()] = $true }
      }
    }
  }
  return $set
}

function Save-Rows([string]$Path, $Rows) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
  $tmp = $Path + '.tmp'
  $arr = @($Rows)
  if ($arr.Count -eq 0) {
    Set-Content -LiteralPath $tmp -Value ($script:Columns -join ',') -Encoding UTF8
  } else {
    $arr | Export-Csv -LiteralPath $tmp -NoTypeInformation -Encoding UTF8
  }
  Move-Item -LiteralPath $tmp -Destination $Path -Force
}

# ---------------------------------------------------------------- load state
$rows = New-Object System.Collections.ArrayList
$seen = @{}
if (Test-Path -LiteralPath $OutCsv) {
  foreach ($r in (Import-Csv -LiteralPath $OutCsv -Encoding UTF8)) {
    $u = [string]$r.url
    if (-not $u) { continue }
    $key = $u.ToLowerInvariant()
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    $obj = [ordered]@{}
    foreach ($c in $script:Columns) {
      $v = $r.$c
      if ($null -eq $v) { $v = '' }
      $obj[$c] = [string]$v
    }
    [void]$rows.Add([pscustomobject]$obj)
  }
}

$queries = @(Get-Content -LiteralPath $QueriesFile -Encoding UTF8 |
  ForEach-Object { $_.Trim() } |
  Where-Object { $_ -and -not $_.StartsWith('#') })
if ($queries.Count -eq 0) { Write-Host 'No queries found in QueriesFile.'; return }

$logged = Get-LoggedQueries $LogFile
$todo = @($queries | Where-Object { -not $logged.ContainsKey($_.ToLowerInvariant()) })
Write-Host ("Loaded {0} existing rows from {1}" -f $rows.Count, $OutCsv)
Write-Host ("Queries in file: {0}; already logged (skipped): {1}; to run: {2}; budget this run: {3}" -f $queries.Count, ($queries.Count - $todo.Count), $todo.Count, $MaxQueries)

if ($todo.Count -eq 0) { Write-Host 'Nothing new to run. Remove the query lines from the log or edit queries.txt to rerun something.'; return }

# ---------------------------------------------------------------- main loop
$engineState = @{ ddg = 'ready'; brave = 'ready' }
$executed = 0
$totalNew = 0
$attempts = 0

foreach ($q in $todo) {
  if ($executed -ge $MaxQueries) { break }

  $eng = $null
  if ($Engine -eq 'auto') {
    if ($engineState.ddg -eq 'ready') { $eng = 'ddg' }
    elseif ($engineState.brave -eq 'ready') { $eng = 'brave' }
    else { break }
  } else {
    if ($engineState[$Engine] -ne 'ready') { break }
    $eng = $Engine
  }

  $ts = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
  $res = $null
  try {
    if ($eng -eq 'ddg') { $res = Invoke-DdgQuery $q }
    else { $res = Invoke-BraveQuery $q }
  } catch {
    $res = @{ status = 'error'; http = 0; results = @(); note = $_.Exception.Message }
  }
  $executed++

  if ($res.status -ne 'ok') {
    $engineState[$eng] = 'blocked'
    Write-LogLine ("{0} | QUERY | engine={1} | status={2} | http={3} | query={4}" -f $ts, $eng, $res.status, $res.http, $q)
    if ($Engine -ne 'auto') { break }
    continue
  }

  $newCount = 0
  foreach ($item in @($res.results)) {
    $key = ([string]$item.url).ToLowerInvariant()
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true
    $sub = ''
    $sm = [regex]::Match([string]$item.url, '/r/([^/]+)/')
    if ($sm.Success) { $sub = $sm.Groups[1].Value }
    $row = [pscustomobject][ordered]@{
      query      = $q
      engine     = $eng
      subreddit  = $sub
      title      = [string]$item.title
      url        = [string]$item.url
      snippet    = [string]$item.snippet
      date_hint  = [string]$item.date_hint
      fetched_at = $ts
    }
    [void]$rows.Add($row)
    $newCount++
  }
  $totalNew += $newCount
  Save-Rows $OutCsv $rows
  Write-LogLine ("{0} | QUERY | engine={1} | status=ok | raw={2} | new={3} | query={4}" -f $ts, $eng, @($res.results).Count, $newCount, $q)

  $attempts++
  $moreToDo = ($executed -lt $todo.Count) -and ($executed -lt $MaxQueries)
  if ($moreToDo -and $engineState.ddg -eq 'ready') {
    # ddg ready: we will run again. If we just used brave (ddg blocked earlier) no pause is needed
    # beyond the per-resolve pause, but keep a short human-like gap anyway.
  }
  if ($moreToDo) {
    $nextEng = $null
    if ($Engine -eq 'auto') {
      if ($engineState.ddg -eq 'ready') { $nextEng = 'ddg' } elseif ($engineState.brave -eq 'ready') { $nextEng = 'brave' }
    } else { $nextEng = $Engine }
    if ($nextEng) {
      $wait = $DelaySec + (Get-Random -Minimum 0 -Maximum 8)
      Write-Host ("  ... waiting {0}s before the next query" -f $wait)
      Start-Sleep -Seconds $wait
    }
  }
}

# ---------------------------------------------------------------- summary
$blockedBoth = ($engineState.ddg -ne 'ready' -and $engineState.brave -ne 'ready')
Write-Host ''
Write-Host ("Done. attempts={0} newRows={1} totalRows={2} -> {3}" -f $executed, $totalNew, $rows.Count, $OutCsv)
if ($blockedBoth) {
  Write-Host 'Both engines are throttled right now (captcha / anomaly page). Stop searching for 15-30 minutes, then run another batch with the remaining queries.'
} elseif ($engineState.ddg -ne 'ready' -and $Engine -eq 'auto') {
  Write-Host 'DuckDuckGo is throttled; Brave is still usable for this run.'
} elseif ($engineState.brave -ne 'ready' -and $Engine -eq 'auto') {
  Write-Host 'Brave is throttled; DuckDuckGo is still usable for this run.'
}
