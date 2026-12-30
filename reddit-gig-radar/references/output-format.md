# Output format - CSVs, gigs.md, report checklist

## 1. Workspace files (`%TEMP%\opencode\reddit-gig-radar\`)

| File | Written by | Purpose |
|---|---|---|
| `communities.csv` | `extract_subreddits.ps1`, agent | community watchlist (target 60-70 rows) + activity check columns |
| `screenshots.md` | agent | log of screenshots read and names extracted |
| `queries.txt` | agent | pending query batch, one per line, `#` = comment |
| `searches.log` | `gig_search.ps1` | one line per query attempt (see `search-queries.md`) |
| `gigs_raw.csv` | `gig_search.ps1`, agent (browser route) | raw hits, deduped by URL |
| `gigs_screened.csv` | `flag_candidates.ps1` + agent verdicts | raw hits + heuristic hints + final screening columns |
| `community_scan/` | `verify_communities.ps1` / browser tool | one raw JSON listing snapshot per checked subreddit (`community_scan/<sub>.json`), latest 25 posts |
| `community_scan_summary.csv` | `verify_communities.ps1` | heuristic per-subreddit counts, latest dates, sample titles and an `activity_hint` |
| `community_activity.md` | agent (Phase 5, optional) | human-readable community check report (status, sample counts, evidence, what changes) |
| `gigs.md` | `compile_gigs.ps1` (+ agent notes) | human-readable deliverable, grouped by gig category |

### communities.csv

`subreddit,category,priority,source,status,notes,activity_status,activity_checked_at,latest_post_at,latest_hiring_at,hiring_sample,activity_note`

- `subreddit` - name without `r/` (e.g. `FreelanceIndia`)
- `category` - `india-money` | `india-freelance` | `hire-board` | `creative-gig` | `microtask` | `survey-research` | `tech-automation` | `career-freshers` | `general-freelance` | `uncategorized`
- `priority` - `A` (core, frequent paid gigs) | `B` (periodic) | `C` (monitor only, mostly jobs/discussion/inaccessible)
- `source` - screenshot filename, `manual`, or `reference:communities.md (candidate pool)`
- `status` - `captured` (user's own list) | `candidate` (suggested, unconfirmed) | `verified` (search/browse confirmed it exists)
- `notes` - one short line about the community
- `activity_status` - `active-hiring` | `some-hiring` | `no-hiring` | `inactive` | `inaccessible` | blank (not checked)
- `activity_checked_at` - date of the check, `YYYY-MM-DD`
- `latest_post_at` - date of the newest sampled post, `YYYY-MM-DD` (blank if inaccessible)
- `latest_hiring_at` - date of the newest hiring/paid-demand post in the sample, `YYYY-MM-DD` or blank
- `hiring_sample` - `hiring/offer/other` counts out of the latest 25 sampled posts (e.g. `9/14/2`), or `n/a` for inaccessible/empty subs
- `activity_note` - one line of evidence: counts, newest dates, exceptions (e.g. "mostly US-only", "banned 404")

Activity rules, bucket definitions and examples live in `references/community-verification.md`. `priority` is adjusted from the evidence; `status` tracks provenance and is not overwritten by the activity check (except the existing candidate -> captured / verified rules).

### gigs_raw.csv

`query,engine,subreddit,title,url,snippet,date_hint,fetched_at`

- `engine` - `ddg` | `brave` | `reddit-browser` | `manual`
- `url` - canonical `https://www.reddit.com/r/<sub>/comments/<id>/<slug>/`; the dedupe key (case-insensitive)
- `date_hint` - what the source showed (e.g. `February 28, 2026`, `2026-12-22`); blank if not shown

### gigs_screened.csv

Base columns from raw: `id,subreddit,title,url,date_hint` then agent/screening columns then hints and raw extras:

```
id,subreddit,title,url,date_hint,
pay_hint,gig_category,work_type,india_fit,score,verdict,scam_flags,why_fit,how_to_apply,
flag_onsite,flag_job,flag_scam,flag_unpaid,flag_remote,flag_india,flag_pay,verdict_hint,
query,engine,snippet,fetched_at
```

- Agent-filled: `pay_hint, gig_category, work_type, india_fit, score, verdict, scam_flags, why_fit, how_to_apply` (preserved on rerun by URL)
- Hints (never copied into `verdict`): `flag_onsite, flag_job, flag_scam, flag_unpaid, flag_remote, flag_india, flag_pay, verdict_hint`
- `id` is assigned in first-seen order and kept stable by URL on rerun.
- Value sets are defined in `screening-rubric.md`.

## 2. gigs.md template

`templates/gigs.md` is the skeleton; `scripts/compile_gigs.ps1` produces the automated parts:

```
# Reddit Gig Radar - curated lead list

Generated: <date> | Target: <N> INCLUDE | Rows screened: <total>
INCLUDE: <n> / <target> target | MAYBE: <n> | EXCLUDE: <n> | India fit (of INCLUDE+MAYBE): <n>/<n> (<pct>%)
Communities with hiring activity (<n> checked on <date>): active-hiring <n> | some-hiring <n> | no-hiring <n> | inactive <n> | inaccessible <n>   <- only when communities.csv has activity_status values

> These are leads to evaluate, not verified offers: verify the poster, the pay and the subreddit rules before doing any work, and never pay any fee to get a gig.

## Run notes            <- agent-written context (see below)
- Screenshots processed: ...
- Communities captured: ... (see communities.csv)
- Queries run this batch: ... (see searches.log)
- Not done yet: ...

## Summary

| Category | INCLUDE | MAYBE |
|---|---|---|
| ... | ... | ... |

## INCLUDE (<n>)

### <Category display name>

#### <index>. [<escaped title>](<url>)
- **Subreddit:** r/<sub> | **Posted:** <date_hint or "date not shown"> | **Pay:** <pay_hint>
- **Fit:** <india_fit> | <work_type> | score <score>/5
- **Why:** <why_fit>
- **Apply:** <how_to_apply>
- **Flags:** <scam_flags or "none observed">

## MAYBE (<n>)
(same entry format, grouped by category)

## Excluded (<n> rows kept for audit)
- <title> - <why_fit>
```

Category display names and order:

| key | display name |
|---|---|
| `india-money` | India money & side income |
| `india-freelance` | India freelance |
| `hire-board` | Hiring boards (remote / India-tagged only) |
| `creative-gig` | Creative & language gigs |
| `microtask` | Microtask platforms |
| `survey-research` | Paid research & surveys |
| `tech-automation` | Tech & automation gigs |
| `career-freshers` | Career & freshers communities |
| `general-freelance` | General freelance |
| `uncategorized` | Uncategorized |

## 3. Counts and definitions

- **INCLUDE** - verdict `INCLUDE`; the screened, recommended leads.
- **MAYBE** - verdict `MAYBE`; worth a look but stale / incomplete / constrained.
- **EXCLUDE** - everything else, kept for audit with a reason in `why_fit`.
- **India fit share** - among INCLUDE + MAYBE rows, the share with `india_fit` in (`india-only`, `india-eligible`, `worldwide-remote`). State it as a number.
- **Target** - default 100 INCLUDE. Report progress as `INCLUDE / target`; never pad with MAYBE/EXCLUDE rows.
- **Community activity** - subreddit-level check, not a verification of individual posts. Active-hiring means the community got >=3 hiring/paid-demand posts in its latest 25 and fresh posts; it does not mean every post pays or is remote.

## 4. Report checklist (QA before sending)

- [ ] `INCLUDE` count stated against target; `MAYBE` counted separately
- [ ] No on-site / hybrid / walk-in / relocation / full-time salaried row in INCLUDE or MAYBE
- [ ] No unpaid / rev-share-only / RP-only row in INCLUDE or MAYBE
- [ ] India share stated as a number
- [ ] No duplicate URLs in `gigs_screened.csv`; crosspost copies marked `duplicate` and pointing at the canonical `id`
- [ ] Every row has a non-empty `verdict`, `score`, `why_fit`
- [ ] Subreddit names spelled exactly as in `communities.csv` (when listed as captured)
- [ ] URLs are canonical `https://www.reddit.com/r/<sub>/comments/<id>/...` as returned by the source; never rewritten from memory
- [ ] `gigs.md` regenerated after the last screening edit
- [ ] If community verification ran: every row has `activity_status` from the fixed vocabulary, `activity_checked_at`, `latest_post_at` (when accessible), `hiring_sample`, `activity_note`; `community_activity.md` written; `gigs.md` shows the community-activity line; the report names the account/browser profile and counts
- [ ] Report lists: totals, India split, top categories, workspace paths, queries used vs budget, screenshots/communities processed, community activity outcome (counts + account used), what is missing (unreadable screenshots, pending screenshots, throttled engines, queued queries, rows not yet screened)
- [ ] Closing line included:

> These are leads to evaluate, not verified offers: verify the poster, the pay and the subreddit rules before doing any work, and never pay any fee to get a gig.

## 5. Reddit account note (mention once in the report)

Many gig boards (r/forhire, r/slavelabour, r/DoneDirtCheap, r/b2bforhire, r/INAT, r/hiring) auto-remove posts/comments from new or low-karma accounts. If the user plans to reply to posts, they need an established account that follows each subreddit's rules - and should still never pay to apply.

## 6. community_activity.md (optional Phase 5 log)

Use `templates/community-activity.md`: header (account/browser, method, window, subreddit/post counts, 429 note), summary table by status, per-subreddit table (category, priority, sample counts, latest post, latest hiring, status, evidence), then what changes (promote/demote/drop, next search focus). Raw evidence lives in `community_scan/<sub>.json`; do not edit the snapshots.
