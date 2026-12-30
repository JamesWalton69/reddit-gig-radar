---
name: reddit-gig-radar
description: Find small paid work-from-home / remote gigs for India by mining Reddit communities - and turn screenshots or lists of subreddits into a deduplicated, screened, scam-flagged gig list (default target 100) with an optional subreddit activity check in the user's logged-in Reddit browser. Use when the user sends community screenshots, asks for work-from-home gigs, side-income leads or freelance micro-gigs from Reddit, wants India-first remote one-off tasks (not on-site or full-time jobs), wants to verify which subreddits actively get hiring posts, or wants a watchlist of subreddits where such gigs get posted. Minimal-search, evidence-first, scam-flagged.
---

# Reddit Gig Radar

Turn the user's Reddit communities (screenshots or names) into a screened list of ~100 small, remote, India-friendly paid gigs, without turning into a job-board scraper. Search is **minimal by design**: scoped queries, a hard budget, cached hits, and honest gaps.

**What counts as a gig here**

- **IN:** small paid remote work - one-off tasks, per-task or per-hour freelancing, part-time flexible work, commissions, microtasks, paid research/transcription, referral tasks with a real payout. India-based, India-eligible, or explicitly open worldwide.
- **OUT:** on-site / in-office / hybrid / walk-in / relocation roles, full-time salaried employment ads, unpaid or rev-share/RP-only "collabs", pure discussion or advice threads, and anything that smells like a scam.

Read `references/screening-rubric.md` before judging any lead. Read `references/search-queries.md` before searching. `$SKILL` below means the folder this `SKILL.md` lives in.

## Workspace (temp files, persistent memory)

Run state lives in `$env:TEMP\opencode\reddit-gig-radar\` (this machine: `C:\Users\RIDDHIMAN\AppData\Local\Temp\opencode\reddit-gig-radar\`). Create it if missing. Never store credentials or personal data there.

| File | What it holds |
|---|---|
| `communities.csv` | master community list: `subreddit,category,priority,source,status,notes` plus activity verification columns (`activity_status,activity_checked_at,latest_post_at,latest_hiring_at,hiring_sample,activity_note`); `status` = captured / candidate / verified (provenance) |
| `screenshots.md` | log of which screenshot was read and what was extracted |
| `queries.txt` | the pending query batch, one query per line (`#` = comment) |
| `searches.log` | every query attempt: date-time, engine, status, counts, the query text |
| `gigs_raw.csv` | raw search hits: `query,engine,subreddit,title,url,snippet,date_hint,fetched_at` |
| `gigs_screened.csv` | raw hits + heuristic flags + the agent's verdicts and scores (schema in `references/output-format.md`) |
| `community_scan/` | raw JSON listing snapshot per checked subreddit (`community_scan/<sub>.json`), latest 25 posts |
| `community_scan_summary.csv` | heuristic per-subreddit counts, dates and sample titles from the snapshots |
| `community_activity.md` | human-readable community verification report (status, sample counts, evidence) |
| `gigs.md` | human-readable deliverable grouped by gig category |
| `screenshots/` | optional copies of the received screenshots |

Keep the workspace across runs - it is the memory. Re-reading existing files and topping them up beats starting over.

## Phase 0 - Resume check

1. Create the workspace if needed; read the files that already exist.
2. Count rows in `gigs_screened.csv` with `verdict=INCLUDE` (and separately `MAYBE`).
3. If `INCLUDE` >= target (default 100), report status and stop unless the user asked to refresh or add more.
4. Otherwise continue from the first unfinished phase. If `searches.log` shows a query with `status=ok`, never run that query again - reuse its rows.
5. Whenever two engines were throttled, tell the user the cooldown (15-30 minutes) instead of retrying.

## Phase 1 - Read the screenshots

Users send phone screenshots of Reddit's "Your communities" list, often several in a row.

1. Open every uploaded screenshot (and any path the user names) with the Read tool. Read every visible community name; a row cut in half at the screen edge is used only if the name itself is fully readable.
2. Extract every `r/<name>` exactly as shown. Do not guess cut-off names.
3. Put the extracted names (one per line) into a scratch file, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\extract_subreddits.ps1" `
  -InputFile "<scratch.txt>" `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\communities.csv" `
  -Source "<screenshot filename>" -Category uncategorized -Priority B -Status captured
```

   No PowerShell? Append rows by hand with the same columns (the activity columns can stay blank until Phase 5). Re-running is safe: names are deduped case-insensitively, a row that was `candidate` is upgraded to `captured` when a screenshot finally shows it, and activity columns already filled are preserved.
4. Log filename, time and extracted names to `screenshots.md`. Process each screenshot once.
5. If no screenshot arrived but the user pasted names or a file path, parse those instead. If nothing was provided, ask once for the communities list and wait.

## Phase 2 - Build the 60-70 community watchlist

1. The captured list is the core. If the total is below ~60, top it up from the candidate pool in `references/communities.md`. Never invent subreddit names: a pool entry stays `candidate` until a search snippet confirms the community exists, then becomes `verified`.
2. Tag every row with `category`, `priority` and `notes` (1 short line: why it matters):
   - **Category:** `india-money`, `india-freelance`, `hire-board`, `creative-gig`, `microtask`, `tech-automation`, `survey-research`, `career-freshers`, `general-freelance`.
   - **Priority A:** paid gig / hiring posts are frequent (e.g. r/forhire, r/slavelabour, r/FreelanceIndia, r/IndianSideHustle, r/workonlineindia, r/beermoneyindia, r/HireaWriter, r/gameDevClassifieds, r/indiajobs).
   - **Priority B:** gig-adjacent, India money or skill communities - worth periodic queries.
   - **Priority C:** mostly full-time jobs, fresher vacancies, platform chatter, discussion-only or banned/private subs - monitor only; never let their on-site posts into the output.
3. Target total 60-70 communities. Report the count and the captured/candidate split. If the user wants to know which communities are worth querying, run Phase 5 (subreddit activity check) before spending the search budget; use its evidence to adjust `priority`.

## Phase 3 - Search (minimal, scoped, budgeted)

Ground rules - Reddit itself blocks anonymous scraping from most machines, and free search engines throttle fast:

- If the session has its own working web-search or browser tool, prefer it; do not enable MCP servers or plug-ins the user has not enabled.
- Optional browser route (only when the session already has a browser tool): a real logged-in browser can read `https://old.reddit.com/r/<sub>/new/` and individual post pages directly for search hits, which is richer than snippets. Stay read-only, one tab at a time, 4-6 s between page loads, and stop on HTTP 429 (wait 10-30 min). Old Reddit rate-limits post-page reads after only a few rapid loads. Reddit `.json` endpoints return 403 even in a logged-in browser - don't use them. Record hits with `engine=reddit-browser` and `query=reddit:r/<sub>/new`; details in `references/search-queries.md` section 5. (The separate Phase 5 community check reads `/new/` listings only and does not open posts.)
- Scope every query to Reddit and one subreddit at a time: `site:reddit.com/r/<sub> <gig keywords> <india/remote keywords>`.
- Budget: default **at most 12 queries per run** (`-MaxQueries`), priority A first, then B once. Never parallel queries.
- Pace: the script waits 30+ s between queries. Do not tighten it for a bigger batch; run another batch later instead.
- Cache: hits append to `gigs_raw.csv` and dedupe by URL forever. Completed queries are recorded in `searches.log` with `status=ok` and skipped on rerun.
- Throttle signatures - stop that engine when you see them:
  - DuckDuckGo: HTTP 202 or a page mentioning "anomaly" (tolerates only a couple of queries per burst).
  - Brave: "Brave Search decided to schedule a captcha" page, roughly under 60 KB (tolerates more, then blocks for a while).
  - On a block: wait 15-30 minutes, switch engine once in `auto` mode, never loop-retry.
- Build the batch yourself from `references/search-queries.md`: start with the priority-A subreddits from the captured list, 1 query each, fresh wording if a previous wording returned zero hits.

Run the script:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\gig_search.ps1" `
  -QueriesFile "$env:TEMP\opencode\reddit-gig-radar\queries.txt" `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_raw.csv" `
  -LogFile "$env:TEMP\opencode\reddit-gig-radar\searches.log" `
  -Engine auto -MaxQueries 12 -DelaySec 30 -Freshness any
```

- `-Engine auto` tries DuckDuckGo HTML then Brave HTML; `brave` or `ddg` forces one. Brave redirect links are resolved to real `reddit.com/r/<sub>/comments/...` URLs (up to `-MaxResolve` per query, default 8).
- `-Freshness any` is the safe default. Brave supports `y` (past year, `tf=py`) and `m` (past month) well; DuckDuckGo's `df=y/m` often returns nothing on `site:` queries, so only add it when testing that route.
- The script exits cleanly when throttled; rows already collected stay on disk. Check `searches.log` for the status of each query.
- The batch can take several minutes - let it run in the background and continue with screening existing rows in the meantime.
- If the script cannot run (no PowerShell/curl, or GitHub-style sandbox), perform the same queries by hand using whatever search access exists, and write rows to `gigs_raw.csv` with the same columns. Same budget, same pacing.

**When to stop searching:** once the raw pool has enough fresh, promising rows to reach the target after screening, or the per-run budget is spent. Do not grind for 100 by burning engines - deliver the partial list with the remaining gap and what is left queued.

## Phase 4 - Screen the leads

1. Run the flag pass:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\flag_candidates.ps1" `
  -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_raw.csv" `
  -OutCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv"
```

   It adds `flag_onsite`, `flag_job`, `flag_scam`, `flag_unpaid`, `flag_remote`, `flag_india`, `flag_pay` and a `verdict_hint` (`INCLUDE?`, `MAYBE?`, `NEEDS-REVIEW`, `MAYBE-scam?`, `EXCLUDE?`). These are keyword guesses only - never copy them into `verdict`. Re-running preserves verdict columns the agent already filled in.
2. The agent is the judge. Read `title` + `snippet` + `date_hint` for every row and fill, per `references/screening-rubric.md`: `gig_category`, `work_type`, `india_fit`, `pay_hint`, `score`, `verdict` (`INCLUDE` / `MAYBE` / `EXCLUDE`), `scam_flags`, `why_fit`, `how_to_apply`.
   - On-site / hybrid / walk-in / relocation / full-time salaried -> `EXCLUDE`, no exception.
   - Unpaid, rev-share-only, RP-only, "collab" -> `EXCLUDE`.
   - Missing detail (pay, how to apply) -> write `not stated - ask`, never invent it.
   - Steer clear of leads whose snippet cannot be understood well enough to judge; mark them `MAYBE` with the doubt spelled out in `scam_flags`/`why_fit`.
   - Keep every row: excluded leads stay in the CSV with a one-line reason so counts and audits stay reproducible.
3. Dates: prefer leads posted within the last ~6 months. Older posts stay `MAYBE` at most and should say so in `why_fit` (a gig from 2024 is probably closed).

## Phase 5 - Verify which subreddits get hiring posts (optional, logged-in browser)

Use when the session has a browser tool (or the `browse` CLI) and the user's own logged-in Reddit browser profile is available. Read-only: never reply, vote, join, DM or click through age gates. This is **subreddit-level** verification - does the community actually get hiring / paid-gig posts? Do not open and fact-check individual gig posts. Full procedure, extractor, status rules and examples: `references/community-verification.md`.

1. Scan each subreddit's latest 25 posts from `https://old.reddit.com/r/<sub>/new/` spaced 4-6 s apart; stop on HTTP 429 and wait 10-30 min. With the `browse` CLI:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\verify_communities.ps1" `
  -Workspace "$env:TEMP\opencode\reddit-gig-radar" `
  -SleepSec 4 -Browser brave-this-computer
```

   It stores one snapshot per subreddit in `community_scan/<sub>.json` and writes heuristic counts/titles in `community_scan_summary.csv`. Without the CLI, use the session browser tool with the extractor in `references/community-verification.md`, save the same JSON shape, then run the script with `-SummaryOnly`.

2. Read each row's sample titles (the hints are guesses) and fill on `communities.csv`: `activity_status` (`active-hiring` \| `some-hiring` \| `no-hiring` \| `inactive` \| `inaccessible`), `activity_checked_at`, `latest_post_at`, `latest_hiring_at`, `hiring_sample` (`hiring/offer/other` counts out of 25), `activity_note`.
   - Count **hiring / paid demand** (someone hiring or requesting a paid task, paid study/signup offer) separately from **offer ads** (`[For Hire]`, `[Hire Me]`, `[Offer]`, "looking for work", "I can build...") and discussion/other.
   - `active-hiring`: >= 3 hiring posts in latest 25, newest post <= 7 days, newest hiring <= 14 days. `some-hiring`: >= 1 hiring post and newest hiring <= 30 days. `no-hiring`: posts fresh (<= 30 days) but 0 hiring. `inactive`: newest post > 30 days or empty. `inaccessible`: private/banned/over-18/404/error.
3. Adjust `priority` per the evidence (active -> A/B; no-hiring/inactive/inaccessible -> C or drop from rotation; leave `status` as captured/candidate/verified) and log the results in `community_activity.md` (table per subreddit + summary counts + account, window and page count). State which account/profile was used and the counts in the final report.

## Phase 6 - Compile and report

1. Log each screenshot you read in `screenshots.md` (filename, how many names extracted, notes).
2. Write the run notes (screenshots processed, queries used vs budget, blocked engines, community activity outcome, gaps) using `templates/run-notes.md`, save as `run-notes.md` in the workspace, then compile `gigs.md` from `gigs_screened.csv`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\compile_gigs.ps1" `
  -InCsv "$env:TEMP\opencode\reddit-gig-radar\gigs_screened.csv" `
  -OutMd "$env:TEMP\opencode\reddit-gig-radar\gigs.md" `
  -NotesFile "$env:TEMP\opencode\reddit-gig-radar\run-notes.md" `
  -CommunitiesCsv "$env:TEMP\opencode\reddit-gig-radar\communities.csv" -Target 100
```

   It produces the header counts, India-fit share and (when `-CommunitiesCsv` has activity_status values) the community-activity line, the category summary table, INCLUDE then MAYBE entries grouped by category, and the excluded audit list (see `references/output-format.md`).
3. QA before sending:
   - State `INCLUDE` count against the target (and `MAYBE` separately); never pad with excluded rows.
   - No on-site or full-time salaried row inside INCLUDE/MAYBE.
   - State the India share as a number (India-located, India-eligible, or worldwide-remote).
   - No duplicate URLs; every row has a non-empty `score` and `verdict`; subreddit names spelled as in `communities.csv`.
   - If community verification ran: every checked row has `activity_status` from the fixed vocabulary, `activity_checked_at`, `hiring_sample` and `activity_note`; `community_activity.md` written; `gigs.md` shows the community-activity line.
   - URLs are canonical `https://www.reddit.com/r/<sub>/comments/<id>/...` from the engine; do not rewrite Reddit links from memory.
4. Report to the user: totals, India split, top categories, workspace paths, queries used vs budget, screenshots/communities processed so far, community verification outcome (active/some/no-hiring/inactive/inaccessible, account used), and what is missing (unreadable screenshots, unprocessed screenshots, throttled engines, rows still to screen). Include the closing line from `references/output-format.md`: the list is a set of leads to evaluate, not verified job offers.
5. Leave `queries.txt` and `searches.log` consistent: the next batch continues with the communities not yet queried, focused on `active-hiring` / `some-hiring` subreddits first.

## Safety, privacy, etiquette

- Read-only research: never reply, DM, comment, vote or message moderators on Reddit, and never contact posters on the user's behalf.
- Community verification also uses the user's logged-in browser read-only (listing navigation + page text read only). Never click age gates, links or buttons that act on the account.
- Outputs link to public posts; no emails, phone numbers or other personal data copied from snippets into the deliverables.
- Payment risk: Reddit gigs have no escrow. Never recommend paying any registration, deposit, security, training or software fee. Crypto-only payment, "task deposit" schemes, UPI-first-screenshot tasks, Aadhaar/PAN/OTP/KYC requests before pay, and Telegram/WhatsApp-only contacts belong in `scam_flags`.
- Reddit account history matters for the user: many gig boards (r/forhire, r/slavelabour, r/DoneDirtCheap, r/b2bforhire, r/INAT, r/hiring) auto-remove posts from new or low-karma accounts. Mention this once in the report when the user is likely to respond to posts.
- Respect Reddit's terms and each subreddit's rules: this skill reads public search results minimally and never bulk-scrapes Reddit.

## References

- `references/communities.md` - categories, the captured list, candidate pool
- `references/search-queries.md` - query templates, keyword banks, batch recipes, throttle signatures
- `references/screening-rubric.md` - include/exclude rules, scam red flags, score, category list, `india_fit`
- `references/community-verification.md` - check which subreddits actively get hiring posts (old.reddit listings, logged-in browser, status rules)
- `references/output-format.md` - workspace files, CSV schemas, `gigs.md` template, report checklist
- `scripts/gig_search.ps1` - paced DuckDuckGo/Brave search -> `gigs_raw.csv`
- `scripts/extract_subreddits.ps1` - text / screenshot transcript -> `communities.csv`
- `scripts/flag_candidates.ps1` - heuristic flags + verdict hints -> `gigs_screened.csv`
- `scripts/verify_communities.ps1` - old.reddit `/new/` activity snapshots via `browse` CLI -> `community_scan/*.json` + summary
- `scripts/compile_gigs.ps1` - `gigs_screened.csv` (+ `run-notes.md`, optional `communities.csv`) -> `gigs.md`
- `templates/` - starter CSVs, `queries.txt`, `gigs.md` skeleton, `run-notes.md`, `community-activity.md`
- `README.md` - install notes and quick start
