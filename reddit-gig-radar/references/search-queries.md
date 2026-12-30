# Search queries - templates, keyword banks, batch recipes

Goal: find posts by people **hiring for small paid remote gigs** in the user's communities, at low volume. Never bulk-scrape; pace everything.

## 1. Query anatomy (search-engine route)

```
site:reddit.com/r/<subreddit> <gig keyword> <india/remote keyword>
```

- One subreddit per query. Never a broad `site:reddit.com` query in the normal batch, and never paginate search results.
- Put the most selective words first (`"[Hiring]"`, `hiring`, `paid`, `task`, `remote`, `India`).
- Exclude nothing in the query - on-site / full-time / unpaid noise is removed at screening, not by search operators.
- Freshness: `-Freshness any` is the safe default. Brave supports `y` (past year, `tf=py`) and `m` (`tf=pm`) well. DuckDuckGo `df=y|m` often returns zero results on `site:`-scoped queries - only use it when testing that route.

### Ready examples

| Community type | Query |
|---|---|
| India money / side-hustle subs | `site:reddit.com/r/beermoneyindia hiring paid remote` |
| India money / side-hustle subs | `site:reddit.com/r/IndianSideHustle hiring paid task` |
| India money / side-hustle subs | `site:reddit.com/r/workonlineindia hiring paid` |
| India freelance | `site:reddit.com/r/FreelanceIndia hiring paid remote` |
| Global hire board | `site:reddit.com/r/forhire "[Hiring]" India remote` |
| Global hire board | `site:reddit.com/r/hiring "[India]" remote part time` |
| Micro-gig board | `site:reddit.com/r/slavelabour "[Task]" remote paid` |
| Micro-gig board | `site:reddit.com/r/slavelabour India remote paid` |
| Tech / automation | `site:reddit.com/r/n8n_ai_agents hiring paid automation` |
| Tech / automation | `site:reddit.com/r/webdev "[Hiring]" India remote` |
| Creative | `site:reddit.com/r/DesignJobs hiring remote India` |
| Creative | `site:reddit.com/r/HireaWriter hiring remote paid` |

## 2. Keyword banks

- **India signals:** India, Indian, INR, Rs, rupee, Rs, UPI, Bangalore, Bengaluru, Mumbai, Delhi, NCR, Noida, Gurgaon, Pune, Hyderabad, Chennai, Kolkata, Ahmedabad, Jaipur
- **Remote signals:** remote, work from home, WFH, anywhere, worldwide, online, virtual, flexible hours, part time, part-time, freelance
- **Hiring signals:** [Hiring], hiring, looking for, need, wanted, [Task], task, paid, gig, commission, apply, DM
- **Gig types:** microtask, one-off, freelance, project, commission, data entry, transcription, translation, voiceover, design, thumbnail, video editing, content writing, copywriting, social media, virtual assistant, VA, survey, research study, user testing, web scraping, automation, n8n, Canva, PPT, Excel, bookkeeper, telecaller, moderator, community manager

## 3. Batch recipes

One batch = at most **12 queries** (`-MaxQueries 12`) with `-DelaySec 30` or more. Stop when the budget is spent; run another batch later. Priority A communities first, then B, then C only if A/B are exhausted.

- **Batch A - first pass over the captured list:** one query per priority-A subreddit from the bank above (~8 queries), then 4 more for priority-B subs.
- **Batch B - rotation:** same subreddits, fresh wording. If `hiring paid remote` returned hits earlier, try `task work from home`, `[Hiring] part time`, `paid internship remote`, `Rs stipend`, `commission remote`.
- **Batch C - candidate verification:** one query per candidate subreddit from the pool (`site:reddit.com/r/<name> hiring`); a hit confirms the community exists (it becomes `verified` in `communities.csv`) and usually yields leads too.
- **Batch D - new screenshots:** the newly captured communities become the next Batch A.

Rules:
- A query logged with `status=ok` in `searches.log` is skipped on rerun - don't repeat it; reword instead.
- A query that returned zero useful hits is not repeated as-is; reword next batch.
- Rows are deduped by URL forever in `gigs_raw.csv`.

## 4. Throttling and cooldowns

| Engine | Throttle signature | Cooldown |
|---|---|---|
| DuckDuckGo HTML | HTTP 202, ~15 KB page mentioning "anomaly" (tolerates a couple of queries per burst) | 15-30 min |
| Brave HTML | HTTP 429 / ~99 KB page saying it "decided to schedule a captcha" | 15-30 min |
| old.reddit.com (browser route) | HTTP 429 "This page isn't working / HTTP ERROR 429" tab | 10-30 min, then go slower |
| Reddit `.json` endpoints | 403 block page (even in a logged-in browser) | not usable |
| Reddit direct HTML from scripts/curl | 403 block page or "Welcome to Reddit" JS challenge | not usable from scripts |

On a block: note it in `searches.log`, stop that engine for the run, switch engines once in `auto` mode, never loop-retry. Partial results already on disk are kept.

## 5. Browser route (when the session has a browser MCP / tool)

A real logged-in browser loads Reddit HTML pages directly (post listings, post bodies) and is far richer than search-engine snippets. Prefer it when available; keep the same minimal, read-only spirit.

- **Listing:** `https://old.reddit.com/r/<sub>/new/` - 25 posts per page. Each post row carries title, flair, author, timestamp (ms), score, comment count, permalink.
- **Post body:** `https://old.reddit.com/r/<sub>/comments/<id>/` - the selftext is in `#siteTable .thing.link .expando .usertext-body .md` (new-style pages: `[slot="text-body"]`). `.json` endpoints return 403 - do not use them.
- **What to look for:**
  - r/FreelanceIndia flairs: `Hiring (Paid)` = paid hiring posts; `For Hire` = freelancers selling; `Collab / Unpaid` = unpaid, skip; `Is This Legit?` / `Ask the Community` = discussion.
  - r/slavelabour: `[TASK]` = someone hiring; `[OFFER]` = freelancer selling; ignore offers.
  - r/forhire / r/hiring: `[Hiring]` = hiring; `[For Hire]` = freelancer selling; skip the rest.
  - r/IndianSideHustle, r/sidehustleIndia, r/SideHustlesIndia: flairs `Hiring`, `Task / Gigs` (and `Tasks/Gigs`) = gigs; `Hire Me` / `For Hire` / `Offering Services` = freelance offers, not gigs; `Ask ...`, `Tips`, `I made this` = discussion.
  - r/workonlineindia, r/beermoneyindia: no strict flair system - read titles/bodies, skip job-seeker posts.
  - r/careerstartindia, r/indiafreshers: mostly internships/job seekers - paid remote gigs are rare; only include clearly paid remote flex work.
- **Pace:** 4-6 s between page loads, ~15-25 page loads per run maximum; close your tabs when done. HTTP 429 = stop and wait 10-30 min.
- **Rate limits (observed in practice):** `/new/` listing pages load reliably, but individual post pages (`/comments/<id>/`) returned HTTP 429 after only ~3 rapid reads. Cap post-body reads at 4-6 per burst with 8-10 s spacing; listing rows do not include the selftext anyway, so read only the shortlisted posts. After a 429, switch to reading listings for other subreddits or pause 15-30 min before more post reads.
- **Record hits** with the same columns; set `engine=reddit-browser` and `query=reddit:r/<sub>/new` (or `reddit:r/<sub>/search`).
- Never reply, vote, DM, or open links that ask for payment/login on the user's behalf. Read-only.
- Before searching, the same logged-in browser can read each subreddit's `/new/` listing to check whether it actually gets hiring posts - see `references/community-verification.md` and `scripts/verify_communities.ps1`. That is subreddit-level verification; individual gig posts are judged during screening.

## 6. Manual fallback

If no search tool and no browser are usable: run the same 12 queries by hand in whatever search access exists and write rows to `gigs_raw.csv` with the same 8 columns (`query,engine,subreddit,title,url,snippet,date_hint,fetched_at`). Same budget, same pacing, same dedupe.

## 7. Log format

```
2026-12-23T10:52:40Z | QUERY | engine=brave | status=ok | raw=8 | new=8 | query=site:reddit.com/r/beermoneyindia hiring paid remote
2026-12-23T10:53:28Z | QUERY | engine=brave | status=blocked | http=429 | query=site:reddit.com/r/forhire "[Hiring]" India remote
```

- `status=ok` -> the query is complete and skipped on rerun.
- `status=blocked` / `status=error` -> not counted as done; it may be retried in a later batch.
- `raw` = results the engine returned; `new` = rows appended after URL dedupe.
