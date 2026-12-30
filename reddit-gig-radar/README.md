# reddit-gig-radar

Find small paid **work-from-home / remote gigs** by mining your Reddit communities - and turn screenshots (or a pasted list) of subreddits into a deduplicated, screened, scam-flagged lead list. Default target: **100 INCLUDE leads**, India-first, with every excluded row kept for audit. Optionally check which subreddits actually get hiring posts before spending search budget.

Built for OpenCode and compatible coding agents. Runs on Windows PowerShell 5.1+ with no paid APIs or extra packages.

## What counts as a gig here

- **IN:** small paid remote work - microtasks, one-off tasks, hourly freelance, part-time flexible work, commissions, paid research/transcription. India-based, India-eligible, or worldwide-remote.
- **OUT:** on-site / hybrid / walk-in / relocation roles, full-time salaried jobs, unpaid or rev-share-only "collabs", pure discussion posts, and scam signals (fees, crypto-only, KYC/OTP first, Telegram-only, etc.).

## Install

Copy the `reddit-gig-radar` folder into one of:

- Project-local: `<project>\.opencode\skills\reddit-gig-radar\`
- Global: `%USERPROFILE%\.config\opencode\skills\reddit-gig-radar\`

The folder contains `SKILL.md`, `references/`, `scripts/`, `templates/` and this README. Archive copies (`reddit-gig-radar.zip`, `reddit-gig-radar.skill`) are just zipped versions of the same folder.

## Quick start

The skill walks an agent through phases 0-6; the same steps work by hand:

1. **Read the community screenshots** and write the subreddit names (one per line, `r/` optional) to a scratch file:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\extract_subreddits.ps1 `
  -InputFile .\screenshot01_names.txt `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\communities.csv" `
  -Source "Screenshot_20261223_155703.jpg" -Category uncategorized -Priority B -Status captured
```

   Then top up to 60-70 communities from `references/communities.md` (candidates stay `candidate` until confirmed) and tag category / priority / notes. The CSV carries blank activity-check columns; re-running preserves any already filled.

2. **Check community activity (optional, logged-in browser):** read each subreddit's latest 25 listing posts on old.reddit in the user's own logged-in browser (read-only). With the local `browse` CLI:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify_communities.ps1 `
  -Workspace "$env:TEMP\opencode\reddit-gig-radar" `
  -SleepSec 4 -Browser brave-this-computer

# rebuild community_scan_summary.csv from snapshots only (no browser):
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\verify_communities.ps1 `
  -Workspace "$env:TEMP\opencode\reddit-gig-radar" -SummaryOnly
```

   Snapshots land in `community_scan\<sub>.json`; heuristic counts/titles land in `community_scan_summary.csv`. Read the sample titles yourself (the hints are guesses) and fill `activity_status` (`active-hiring` / `some-hiring` / `no-hiring` / `inactive` / `inaccessible`), `activity_checked_at`, `latest_post_at`, `latest_hiring_at`, `hiring_sample` (`hiring/offer/other`), `activity_note` in `communities.csv`, adjust `priority`, and write `community_activity.md`. Rules and status thresholds: `references/community-verification.md`.

3. **Search minimally** (max 12 queries per batch, 30+ s apart, cached by URL):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\gig_search.ps1 `
  -QueriesFile "$env:TEMP\opencode\reddit-gig-radar\queries.txt" `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_raw.csv" `
  -LogFile "$env:TEMP\opencode\reddit-gig-radar\searches.log" `
  -Engine auto -MaxQueries 12 -DelaySec 30 -Freshness any
```

   If the session already has a browser tool, `references/search-queries.md` section 5 explains the optional read-only old.reddit route (richer than snippets, but rate-limited - pace it).

4. **Flag + screen:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\flag_candidates.ps1 `
  -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_raw.csv" `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv"
```

   The flag columns are keyword hints only. The agent reads each row and fills the real verdict columns per `references/screening-rubric.md` (`INCLUDE` / `MAYBE` / `EXCLUDE`, score 0-5, `india_fit`, `gig_category`, `work_type`, `pay_hint`, `scam_flags`, `why_fit`, `how_to_apply`). Re-running preserves agent-entered columns by URL.

5. **Compile the deliverable:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\compile_gigs.ps1 `
  -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv" `
  -OutMd "$env:TEMP\opencode\reddit-gig-radar\gigs.md" `
  -NotesFile "$env:TEMP\opencode\reddit-gig-radar\run-notes.md" `
  -CommunitiesCsv "$env:TEMP\opencode\reddit-gig-radar\communities.csv" -Target 100
```

   Writing the run notes first (`templates\run-notes.md`) gives the deliverable its context and gaps. `-CommunitiesCsv` is optional and adds the community-activity summary line when activity fields are filled.

## Folder layout

| Path | Purpose |
|---|---|
| `SKILL.md` | Main runbook (phases 0-6, safety rules, references) |
| `references/communities.md` | Community categories, captured list and candidate pool |
| `references/search-queries.md` | Query templates, keyword banks, batch recipes, throttle signatures, browser route |
| `references/screening-rubric.md` | Include/exclude rules, scoring, `india_fit`, `scam_flags` vocabulary, worked examples |
| `references/community-verification.md` | Subreddit-level activity check on old.reddit `/new/` listings (status rules, extractor, examples) |
| `references/output-format.md` | Workspace files, CSV schemas, `gigs.md` template, report checklist |
| `scripts/extract_subreddits.ps1` | Names -> `communities.csv` (dedupe, candidate -> captured, preserves activity columns) |
| `scripts/gig_search.ps1` | Paced DuckDuckGo / Brave HTML search + URL dedupe + query log |
| `scripts/flag_candidates.ps1` | Keyword heuristic flags + verdict hints -> `gigs_screened.csv` (preserves agent-entered columns) |
| `scripts/verify_communities.ps1` | old.reddit `/new/` listing snapshots via `browse` CLI -> `community_scan\*.json` + summary CSV |
| `scripts/compile_gigs.ps1` | `gigs_screened.csv` (+ `run-notes.md`, optional `communities.csv`) -> `gigs.md` |
| `templates/` | Starter CSVs, `queries.txt`, `gigs.md` skeleton, `run-notes.md`, `community-activity.md` |

## Workspace (run memory)

Live files live in `%TEMP%\opencode\reddit-gig-radar\`: `communities.csv`, `screenshots.md`, `queries.txt`, `searches.log`, `gigs_raw.csv`, `gigs_screened.csv`, `community_scan\`, `community_scan_summary.csv`, `community_activity.md`, `run-notes.md`, `gigs.md`. Keep the workspace between runs - completed queries are skipped, agent verdicts are preserved by URL, and existing community snapshots are skipped unless `-Force`.

## Throttling and blocks (what to expect)

- Reddit blocks anonymous `.json` and direct script access (403). The search scripts only use HTML search engines; the optional browser routes read rendered old.reddit HTML with the user's own browser session.
- DuckDuckGo returns HTTP 202 anomaly pages quickly; Brave returns 429 / captcha. Wait 15-30 minutes and switch engine once, never loop-retry.
- old.reddit `/new/` listing pages are more tolerant than post pages (a 60-subreddit listing scan at 4 s spacing completed without a 429); individual post pages rate-limit quickly. Space post reads 8-10 s apart and pause after a 429.
- Community verification (Phase 5) uses the user's real logged-in browser read-only; never reply, vote, DM, join, click age gates or links from it, and do not enable extra MCP servers or plug-ins for the skill.

## Safety

- Read-only research: never reply, DM, vote or contact posters on the user's behalf.
- Leads are unverified. Never pay a registration, deposit, security, training or software fee; watch for crypto-only payment, KYC/OTP-before-pay, and Telegram/WhatsApp-only contacts.
- Many gig boards auto-remove posts from new or low-karma accounts; use an established Reddit account and follow each subreddit's rules.
