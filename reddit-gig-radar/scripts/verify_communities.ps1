<#
.SYNOPSIS
  reddit-gig-radar: verify which subreddits actively get hiring / paid gig posts.

.DESCRIPTION
  Reads each community's old.reddit /new/ listing in the user's logged-in browser through the
  local `browse` CLI (read-only: it only navigates and evaluates a text extractor) and stores
  one JSON snapshot per subreddit in community_scan/<sub>.json:
    latest 25 non-promoted, non-stickied posts: id, title, author, flair, posted time,
    score, comments, permalink.

  Then writes community_scan_summary.csv with per-subreddit counts (hiring demand posts,
  offer / for-hire ads, other), latest post / latest hiring dates, sample hiring titles and
  an automatic activity_hint. The hints use keyword rules and are a STARTING POINT: the
  agent reads the sample titles and fills activity_status / latest_post_at / latest_hiring_at
  / hiring_sample / activity_note in communities.csv, then writes community_activity.md
  (see references/community-verification.md).

  Resumable: existing snapshots are skipped unless -Force. Use -SummaryOnly to rebuild the
  summary CSV from snapshots already on disk without touching the browser. Stops on HTTP 429.

  Requires the `browse` CLI on PATH or at %USERPROFILE%\.local\bin\browse.exe with a connected
  browser profile. If the session has its own browser tool instead, read the same listing pages
  with that tool, write the same JSON shape and run with -SummaryOnly.

  NOTE: ASCII only so Windows PowerShell 5.1 reads this file correctly without a BOM.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\verify_communities.ps1 -SleepSec 4 -Browser brave-this-computer

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\verify_communities.ps1 -Subs "FreelanceIndia,forhire" -Force -Browser brave-this-computer

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\verify_communities.ps1 -SummaryOnly
#>
[CmdletBinding()]
param(
  [string]$Workspace = '',
  [string]$Subs = '',                       # comma-separated subreddit names; empty = all rows in communities.csv
  [int]$SleepSec = 4,
  [string]$Browser = '',                    # browse browser id, e.g. brave-this-computer (empty = CLI default)
  [string]$Tab = '',                        # existing tab id to reuse (empty = open one new tab)
  [switch]$Force,
  [switch]$SummaryOnly
)

$ErrorActionPreference = 'Stop'
if (-not $Workspace) { $Workspace = Join-Path $env:TEMP 'opencode\reddit-gig-radar' }
$scanDir = Join-Path $Workspace 'community_scan'
if (-not (Test-Path -LiteralPath $scanDir)) { $null = New-Item -ItemType Directory -Path $scanDir -Force }
$commCsv = Join-Path $Workspace 'communities.csv'
$summaryCsv = Join-Path $Workspace 'community_scan_summary.csv'

# ---- load community list (for names + category context)
$commRows = @()
$catBySub = @{}
if (Test-Path -LiteralPath $commCsv) {
  $commRows = @(Import-Csv -LiteralPath $commCsv -Encoding UTF8)
  foreach ($cr in $commRows) {
    $n = ([string]$cr.subreddit).Trim()
    if ($n) { $catBySub[$n.ToLowerInvariant()] = ([string]$cr.category).Trim() }
  }
}

$list = @()
if ($Subs) {
  $list = @($Subs -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
} else {
  $list = @($commRows | ForEach-Object { ([string]$_.subreddit).Trim() } | Where-Object { $_ })
}
if (-not $list -and -not $SummaryOnly) { throw "No subreddits. Fill $commCsv or pass -Subs." }

# ---- browser scan (skipped with -SummaryOnly)
if (-not $SummaryOnly) {
  $browseExe = $null
  $cmd = Get-Command browse -ErrorAction SilentlyContinue
  if ($cmd) { $browseExe = $cmd.Source }
  elseif (Test-Path -LiteralPath (Join-Path $env:USERPROFILE '.local\bin\browse.exe')) { $browseExe = Join-Path $env:USERPROFILE '.local\bin\browse.exe' }
  if (-not $browseExe) { throw 'browse CLI not found. Use the session browser tool manually and re-run with -SummaryOnly (see references/community-verification.md).' }

  $js = @'
(() => {
  const things = Array.from(document.querySelectorAll('#siteTable > .thing.link'));
  const rows = things.map(link => {
    const titleEl = link.querySelector('a.title');
    const flairEl = link.querySelector('.linkflairlabel');
    const timeEl = link.querySelector('.tagline time');
    return {
      id: link.getAttribute('data-fullname') || '',
      title: titleEl ? titleEl.innerText.trim() : '',
      author: link.getAttribute('data-author') || '',
      flair: flairEl ? flairEl.innerText.trim() : '',
      ts: Number(link.getAttribute('data-timestamp') || 0),
      dt: timeEl ? timeEl.getAttribute('datetime') : '',
      score: Number(link.getAttribute('data-score') || 0),
      comments: Number(link.getAttribute('data-comments-count') || 0),
      permalink: link.getAttribute('data-permalink') || '',
      promoted: link.classList.contains('promoted'),
      stickied: link.classList.contains('stickied')
    };
  }).filter(r => !r.promoted && !r.stickied);
  const bodyText = document.body ? document.body.innerText : '';
  const errs = bodyText.match(/this community is private|subreddit not found|has been banned|page not found|quarantined|there doesn't seem to be anything here/gi) || [];
  const over18 = !!document.querySelector('form[action*="over18"]');
  return {
    ok: true, pageTitle: document.title, pageUrl: location.href, over18: over18,
    rowsCount: rows.length, rows: rows.slice(0, 25), errors: errs
  };
})()
'@

  $tabId = $Tab
  foreach ($sub in $list) {
    $outFile = Join-Path $scanDir "$sub.json"
    if ((Test-Path -LiteralPath $outFile) -and -not $Force) { Write-Host "skip $sub (snapshot exists; -Force to rescan)"; continue }
    $url = "https://old.reddit.com/r/$sub/new/"
    Write-Host "=== $sub ==="
    try {
      if (-not $tabId) {
        $navArgs = @('navigate', $url, '--group', 'gig-radar')
        if ($Browser) { $navArgs += @('--browser', $Browser) }
        $navRaw = (& $browseExe @navArgs 2>&1 | Out-String)
      } else {
        $navRaw = (& $browseExe navigate $url --tab $tabId 2>&1 | Out-String)
      }
      try { $nav = $navRaw | ConvertFrom-Json } catch { Write-Host ("NAV PARSE FAIL: " + $navRaw.Substring(0, [Math]::Min(300, $navRaw.Length))); continue }
      if (-not $tabId) { $tabId = [string]$nav.tab; Write-Host "tab=$tabId" }
      $status = 0; try { $status = [int]$nav.status } catch { $status = 0 }
      Write-Host ("nav: status={0} title={1}" -f $nav.status, $nav.title)
      if ($status -eq 429 -or ([string]$nav.title) -match 'HTTP ERROR 429') {
        Write-Host "RATE-LIMITED (429) - stop batch; wait 10-30 min before retrying."
        [System.IO.File]::WriteAllText((Join-Path $scanDir "$sub.ratelimit.txt"), $navRaw, (New-Object System.Text.UTF8Encoding($false)))
        break
      }
      $evRaw = (& $browseExe eval --tab $tabId --expression $js 2>&1 | Out-String)
      try {
        $ev = $evRaw | ConvertFrom-Json
        if ($ev.PSObject.Properties.Name -contains 'value') { $val = $ev.value } else { $val = $ev }
      } catch { Write-Host ("EVAL PARSE FAIL: " + $evRaw.Substring(0, [Math]::Min(400, $evRaw.Length))); continue }
      $record = [pscustomobject]@{ subreddit = $sub; checked_at = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ'); http_status = $nav.status; page_url = $nav.url; data = $val }
      [System.IO.File]::WriteAllText($outFile, ($record | ConvertTo-Json -Depth 8), (New-Object System.Text.UTF8Encoding($false)))
      if ($val -and $val.ok) {
        $rows = @($val.rows)
        $newest = ''; $oldest = ''
        if ($rows.Count -gt 0) { $newest = $rows[0].dt; $oldest = $rows[-1].dt }
        Write-Host ("ok: rows={0} over18={1} newest={2} oldest={3} errs=[{4}]" -f $val.rowsCount, $val.over18, $newest, $oldest, (@($val.errors) -join '; '))
      } else {
        Write-Host ("NOT OK: " + $evRaw.Substring(0, [Math]::Min(300, $evRaw.Length)))
      }
    } catch { Write-Host ("ERROR: " + $_.Exception.Message) }
    Start-Sleep -Seconds $SleepSec
  }
  if ($tabId) { Write-Host "scan done; tab=$tabId; snapshots in $scanDir" }
}

# ---- classify one listing row (heuristic; the agent reviews the sample titles)
function Get-PostKind([string]$flair, [string]$title, [string]$category) {
  $f = ([string]$flair).Trim()
  $t = ([string]$title).Trim()
  if (-not $t) { return 'other' }
  $cat = ([string]$category).Trim().ToLowerInvariant()

  $titleSupply = '(?i)(\[?\s*for\s*hire\s*\]?|\bforhire\b|\bhire me\b|\bi can help\b|\bi can (build|make|do|create|design|write|edit|fix|handle|turn|research)\b|\bi(''|)ll (help|build|make|do|create|design|write|edit|fix|handle|turn|research)\b|\bavailable for (freelance|work|hire|projects?)\b|\bavailable to (work|freelance)\b|\bopen (for|to) (commissions|work|freelance)\b|\blooking for\b[^.\n]{0,30}\b(work|jobs?|jobs|internships?|side hustle|freelance work|freelance projects?|remote work|online work|opportunit(y|ies))\b|\b(need|needs|seeking|looking for) (a |an |some )?(job|work|internship|internships|side hustle|freelance work|money)\b|\bstudent looking for\b|\blooking to (earn|make|build my portfolio|work)\b|\boffering (my |paid )?(services|help|assistance|commissions?)\b|\boffer(ing)? (services|commissions|work)\b|\bcommissions? (are )?open\b|\bopen for commissions\b|\bmy (services|portfolio|commissions?)\b|\bfor rent\b|\bi (build|design|edit|write|create|make|offer) (your|websites?|apps?|videos?|art|graphics?|content|articles?|logos?|software)\b)'
  $flairSupply = '(?i)^\s*(\[)?\s*(for hire|forhire|hire me|offering services|artist|portfolio|art offer|writing offer|for hire - )'
  $flairDemand = '(?i)^\s*(\[)?\s*(hiring|paid work|paid\b|task\b|request\b|artist needed|programmers? needed|team needed|writer needed|modeler needed|testers? needed|tester needed|musician needed|editor needed|designer needed|animator needed)'

  if ($t -match $titleSupply) { return 'offer' }
  if ($f -match $flairSupply) { return 'offer' }
  if ($f -match $flairDemand) { return 'hiring' }

  $titleDemand = '(?i)(^\s*\[?\s*(hiring|we are hiring|now hiring|task|request|paid task|paid request|paid|lfg|looking for|need|needed|wanted|seeking)\b|\b(hiring|now hiring|we are hiring)\b|\bneed(ed)? (a |an |some |someone |somebody |people |1 |2 |3 |a few |few )?|\blooking for (a |an |someone|somebody|some |people|1 |2 |3 |a few |few |experienced|talented|skilled|reliable|freelancer|freelance work|designer|developer|editor|writer|artist|va|virtual assistant|intern|cold caller|telecaller|tutor|partner|someone)\b|\b(searching for|in search of|seeking)\b|\b(can (anyone|someone)|does anyone want to|anyone (want|willing|available) to|who can)\b|\b(commission|referral bonus|referral commission|cold ?call(er|ing)?|telecall(er|ing)?)\b|\b(paid (task|work|gig|job|intern(ship)?|position|role|project|study|research|survey|opportunit(y|ies)|assistant|tester|ugc))\b|\b(participants?|respondents?|testers?|artists?|writers?|designers?|developers?|editors?|animators?|musicians?|voice actors?)\s+(needed|wanted)\b)'
  if ($t -match $titleDemand) { return 'hiring' }

  if ($cat -eq 'microtask' -or $cat -eq 'survey-research') {
    $pay = '(?i)(\b(paid|paying|payout|compensation|reward|incentive|bonus)\b|\$\s?\d|\b\d+\s?(usd|inr|rs\.?|eur|gbp)\b|\bgift ?cards?\b)'
    $opp = '(?i)(\b(study|survey|research|interview|participants?|respondents?|task|microtask|sign ?up|referral|transcri\w*|record\w*|test\w*|app|website|usability)\b)'
    if (($t -match $pay) -and ($t -match $opp)) { return 'hiring' }
  }
  return 'other'
}

function Get-DateOrMin([string]$s) {
  if ($s -and $s.Length -ge 10) {
    try { return [datetime]::ParseExact($s.Substring(0, 10), 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) } catch { }
  }
  return [datetime]::MinValue
}
function Short([string]$s, [int]$n) {
  $x = ([string]$s) -replace '\s+', ' '
  if ($x.Length -le $n) { return $x }
  return $x.Substring(0, $n)
}

# ---- summarize snapshots
$today = [DateTime]::UtcNow.Date
$sum = New-Object System.Collections.ArrayList
$snapFiles = @(Get-ChildItem -LiteralPath $scanDir -Filter *.json -ErrorAction SilentlyContinue)
$byLower = @{}
foreach ($f in $snapFiles) {
  try {
    $rec = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($rec -and $rec.subreddit) { $byLower[([string]$rec.subreddit).ToLowerInvariant()] = $rec }
  } catch { }
}
$names = @()
if ($commRows.Count -gt 0) { $names = @($commRows | ForEach-Object { ([string]$_.subreddit).Trim() } | Where-Object { $_ }) }
if ($Subs) { $names = @($Subs -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
foreach ($k in $byLower.Keys) {
  if (-not (@($names | ForEach-Object { $_.ToLowerInvariant() }) -contains $k)) { $names += $byLower[$k].subreddit }
}

foreach ($sub in $names) {
  $key = $sub.ToLowerInvariant()
  $cat = ''
  if ($catBySub.ContainsKey($key)) { $cat = $catBySub[$key] }
  if (-not $byLower.ContainsKey($key)) {
    [void]$sum.Add([pscustomobject]@{
      subreddit = $sub; category = $cat; checked_at = ''; http_status = ''; page_ok = 'no-snapshot';
      rows_sampled = 0; latest_post_at = ''; oldest_post_at = ''; latest_hiring_at = '';
      hiring_posts = 0; offer_posts = 0; other_posts = 0; hiring_share = '';
      activity_hint = 'unchecked'; hint_reason = 'no snapshot yet'; errors = ''; over18 = '';
      hiring_titles = ''; top_titles = ''
    })
    continue
  }
  $rec = $byLower[$key]
  $d = $rec.data
  $ok = $false; if ($d -and $d.ok) { $ok = $true }
  $rows = @()
  if ($d -and $d.rows) { $rows = @($d.rows) }
  $errs = @(); if ($d -and $d.errors) { $errs = @($d.errors) }
  $newest = ''; $oldest = ''
  if ($rows.Count -gt 0) {
    $newest = ([string]$rows[0].dt)
    $oldest = ([string]$rows[-1].dt)
  }
  $hiring = 0; $offers = 0; $other = 0; $latestHiring = ''
  $hiringTitles = New-Object System.Collections.ArrayList
  $topTitles = New-Object System.Collections.ArrayList
  $i = 0
  foreach ($r in $rows) {
    $title = [string]$r.title
    $kind = Get-PostKind ([string]$r.flair) $title $cat
    if ($kind -eq 'hiring') {
      $hiring++
      $dstr = [string]$r.dt
      if ($dstr.Length -ge 10) {
        $d10 = $dstr.Substring(0, 10)
        if (-not $latestHiring -or $d10 -gt $latestHiring) { $latestHiring = $d10 }
        if ($hiringTitles.Count -lt 4) { [void]$hiringTitles.Add(("$d10 | " + (Short $title 100))) }
      }
    } elseif ($kind -eq 'offer') { $offers++ } else { $other++ }
    if ($i -lt 5) { [void]$topTitles.Add((Short $title 90)) }
    $i++
  }
  $latest10 = ''; if ($newest.Length -ge 10) { $latest10 = $newest.Substring(0, 10) }
  $latestHiring10 = ''; if ($latestHiring.Length -ge 10) { $latestHiring10 = $latestHiring.Substring(0, 10) }
  $share = ''
  if ($rows.Count -gt 0) { $share = [string][math]::Round(100.0 * $hiring / $rows.Count, 1) + '%' }

  $hint = ''; $reason = ''
  $lp = Get-DateOrMin $latest10
  $lh = Get-DateOrMin $latestHiring10
  $ageLatest = 99999; $ageHiring = 99999
  if ($lp -ne [datetime]::MinValue) { $ageLatest = [int]($today - $lp).TotalDays }
  if ($lh -ne [datetime]::MinValue) { $ageHiring = [int]($today - $lh).TotalDays }
  if ((-not $ok) -or ([string]$rec.http_status -ne '200') -or ($errs.Count -gt 0) -or ($d -and $d.over18) -or ($rows.Count -eq 0)) {
    $hint = 'inaccessible'
    $parts = @()
    if ([string]$rec.http_status -ne '200') { $parts += ("HTTP " + [string]$rec.http_status) }
    if ($errs.Count -gt 0) { $parts += ($errs -join '; ') }
    if ($d -and $d.over18) { $parts += 'over18 gate' }
    if ($rows.Count -eq 0 -and $parts.Count -eq 0) { $parts += 'no posts / not found' }
    $reason = ($parts -join '; ')
  } elseif ($ageLatest -gt 30) {
    $hint = 'inactive'; $reason = ("latest post {0} ({1} days old)" -f $latest10, $ageLatest)
  } elseif ($hiring -ge 3 -and $ageLatest -le 7 -and $ageHiring -le 14) {
    $hint = 'active-hiring'; $reason = ("{0}/{1} hiring posts; latest hiring {2}" -f $hiring, $rows.Count, $latestHiring10)
  } elseif ($hiring -ge 1 -and $ageHiring -le 30) {
    $hint = 'some-hiring'; $reason = ("{0}/{1} hiring posts; latest hiring {2}" -f $hiring, $rows.Count, $latestHiring10)
  } else {
    $hint = 'no-hiring'; $reason = ("{0}/{1} hiring posts, {2} offer/for-hire ads, {3} other" -f $hiring, $rows.Count, $offers, $other)
  }

  [void]$sum.Add([pscustomobject]@{
    subreddit = $sub; category = $cat; checked_at = [string]$rec.checked_at; http_status = [string]$rec.http_status; page_ok = $(if ($ok) { 'yes' } else { 'no' });
    rows_sampled = $rows.Count; latest_post_at = $latest10; oldest_post_at = $(if ($oldest.Length -ge 10) { $oldest.Substring(0, 10) } else { '' }); latest_hiring_at = $latestHiring10;
    hiring_posts = $hiring; offer_posts = $offers; other_posts = $other; hiring_share = $share;
    activity_hint = $hint; hint_reason = $reason; errors = ($errs -join '; '); over18 = $(if ($d -and $d.over18) { 'yes' } else { 'no' });
    hiring_titles = ($hiringTitles -join ' ; '); top_titles = ($topTitles -join ' ; ')
  })
}

if ($sum.Count -gt 0) {
  $sum | Export-Csv -LiteralPath $summaryCsv -NoTypeInformation -Encoding UTF8
}
Write-Host ("Wrote {0} rows -> {1}" -f $sum.Count, $summaryCsv)
$hints = @($sum | Group-Object activity_hint | ForEach-Object { "{0}={1}" -f $_.Name, $_.Count }) -join ', '
Write-Host ("Activity hints: " + $hints)
Write-Host 'Hints are keyword guesses only. Read the titles and set activity_status / activity_note in communities.csv (references/community-verification.md).'
