# Community verification - which subreddits actually get hiring posts

Search snippets say nothing about whether a community is alive. Before spending search budget on a list of subreddits, read each one's **recent posts** from old.reddit in the user's own logged-in browser and classify how active its hiring / paid-gig demand is.

This is **subreddit-level** verification. Do not open and fact-check individual gig posts here - screening works from titles/snippets, and the deliverable is leads to evaluate.

**When:** after Phase 2 (watchlist) or Phase 4 (screening); ideally before running the big query batch. Needs a browser tool or the `browse` CLI plus the user's logged-in Reddit browser profile.

**Who:** the user's real logged-in browser profile (on this machine e.g. `brave-this-computer`, logged in as the user's Reddit account). Read-only: never reply, vote, join, DM or click links on the user's behalf.

## 1. What to read

- `https://old.reddit.com/r/<sub>/new/` for every row in `communities.csv` (captured and candidate).
- The latest **25 non-promoted, non-stickied posts** from the listing table: title, flair, posted time, score, comments. No need to open the posts.
- A subreddit can be `private`, `banned`, `over 18` gated, empty or missing - record that as `inaccessible` and move on.

Record the result on the community row in `communities.csv`:

| Column | Values / rule |
|---|---|
| `activity_status` | `active-hiring` \| `some-hiring` \| `no-hiring` \| `inactive` \| `inaccessible` \| blank (not checked) |
| `activity_checked_at` | date of the check, `YYYY-MM-DD` |
| `latest_post_at` | date of the newest sampled post, `YYYY-MM-DD` |
| `latest_hiring_at` | date of the newest hiring/client-demand post in the sample, `YYYY-MM-DD` or blank |
| `hiring_sample` | `hiring/offer/other` counts out of the 25 sampled posts, e.g. `9/12/4` |
| `activity_note` | one line: what you saw (sample counts, newest dates, exceptions like "mostly on-site" or "only For Hire ads") |

Raw snapshots go to `community_scan/<sub>.json`: `subreddit, checked_at, http_status, page_url, data{ok, pageTitle, pageUrl, over18, rowsCount, rows[{id,title,author,flair,dt,score,comments,permalink}], errors}`. Keep them; do not edit them. The script also writes `community_scan_summary.csv` with heuristic counts, dates, sample titles and an `activity_hint`; **the hint is a guess - check the sample titles yourself before copying it into `communities.csv`**.

## 2. What counts as a hiring post

Classify each sampled post into one of three buckets:

- **Hiring / paid demand (`hiring`)** - someone offering paid work or requesting a paid task: `[Hiring]`, `[Task]`, `[Request]`, `[Paid]`, "looking for a designer/editor/VA", commission or referral work, paid study participants, paid signup/microtask offers with pay stated. This is what makes a subreddit worth searching. On-site or full-time hiring ads still count as hiring demand here - note the poor remote/India fit in `activity_note`, and screening removes them later.
- **Offer / for-hire ads (`offer`)** - a freelancer advertising their own services or looking for work: `[For Hire]`, `[Offer]` (artist/service offers), `[Hire Me]`, "I can build...", "available for freelance work", "looking for work / internship / side hustle", job-seeker posts. These show a busy marketplace but they are **not** leads for the user; do not count them as hiring demand.
- **Other (`other`)** - discussion, questions, guides, warnings, platform reviews, polls, memes, unpaid/rev-share "collab" asks. Counted in the sample but not as hiring.

Category context matters:

- In `artcommissions`, `HungryArtists`, `starvingartists`, `DesignJobs`, `HireaWriter`, `gameDevClassifieds`, `INAT`: an `Offer` / `For Hire` / `Hire Me` / `Artist` / `Portfolio` flair is an offer; `Hiring` / `Paid` / `Needed` / `Request` / `Task` is demand. `INAT` is mostly unpaid rev-share "needed" posts - note that even when demand exists.
- In `PhotoshopRequest`: requests flaired `Paid` count as paid demand; `Free` and `Solved` requests do not.
- In `microtask` / `survey-research` communities: paid study / signup / referral offers with explicit compensation count as paid demand; platform questions and withdrawal reports do not.
- In `career-freshers`: hiring posts exist but many are on-site, unpaid, or full-time internships. Count them for activity, say so in `activity_note`, and keep priority C (remote paid gigs only pass screening).
- "Remote" in a title is not required to count the post as hiring; it matters later during screening. The panel is about whether the community gets hiring posts at all.

## 3. Activity status rules

Use the check date as the reference:

| Status | Rule | What to do with the community |
|---|---|---|
| `active-hiring` | >= 3 hiring/client-demand posts in the latest 25; newest post <= 7 days old; newest hiring post <= 14 days old | Core source - run queries / keep priority A or B |
| `some-hiring` | >= 1 hiring post in the sample and newest hiring post <= 30 days old (but below active thresholds) | Periodic queries; keep priority B unless quality is poor |
| `no-hiring` | posts exist and newest post <= 30 days old, but 0 hiring posts in the latest 25 (discussion / offer ads only) | Do not spend search budget; demote priority C and re-check later |
| `inactive` | no posts, or newest post older than 30 days | Drop from the search rotation |
| `inaccessible` | private, banned, quarantined, over-18 gate, 404, or error page | Drop (no snapshot to search) |

If a sub is `active-hiring` but the hiring posts are mostly on-site/unpaid/full-time, keep the activity label honest and note the poor fit in `activity_note` (or keep priority C). If a low-volume sub's latest 25 posts span more than a month, the 30-day rules still apply: stale hiring posts do not make it active.

Quick example: 25 posts sampled, 9 hiring, 4 offers, 12 other; newest post today; latest hiring post yesterday -> `activity_status=active-hiring`, `hiring_sample=9/4/12`, note "frequent client hiring + some offers". A sub whose 25 posts are 22 `[For Hire]` ads, 0 hiring -> `no-hiring`, note "all For Hire ads; no client demand".

## 4. Procedure

### A. With the `browse` CLI (this machine)

```powershell
# optional: confirm the connected logged-in profile once
browse status --json

# scan every row in communities.csv (skips snapshots already on disk, stops on HTTP 429)
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\verify_communities.ps1" `
  -Workspace "$env:TEMP\opencode\reddit-gig-radar" `
  -SleepSec 4 -Browser brave-this-computer

# rebuild community_scan_summary.csv from snapshots only (no browser)
powershell -NoProfile -ExecutionPolicy Bypass -File "$SKILL\scripts\verify_communities.ps1" `
  -Workspace "$env:TEMP\opencode\reddit-gig-radar" -SummaryOnly
```

- `-Subs "FreelanceIndia,forhire"` limits the scan; `-Force` rescans existing snapshots; `-Tab <id>` reuses an existing tab.
- The script opens one tab with `--group gig-radar`, navigates `/r/<sub>/new/`, evaluates the listing extractor and writes `community_scan/<sub>.json`. It never clicks anything on the page.
- With a session browser tool instead of the CLI, navigate to the same URLs, evaluate the extractor below, write the same JSON shape, then run `-SummaryOnly`.

```javascript
(() => {
  const rows = Array.from(document.querySelectorAll('#siteTable > .thing.link')).map(link => ({
    id: link.getAttribute('data-fullname') || '',
    title: (link.querySelector('a.title') || { innerText: '' }).innerText.trim(),
    author: link.getAttribute('data-author') || '',
    flair: (link.querySelector('.linkflairlabel') || { innerText: '' }).innerText.trim(),
    dt: (link.querySelector('.tagline time') || { getAttribute: () => '' }).getAttribute('datetime') || '',
    score: Number(link.getAttribute('data-score') || 0),
    comments: Number(link.getAttribute('data-comments-count') || 0),
    permalink: link.getAttribute('data-permalink') || '',
    promoted: link.classList.contains('promoted'),
    stickied: link.classList.contains('stickied')
  })).filter(r => !r.promoted && !r.stickied).slice(0, 25);
  const bodyText = document.body ? document.body.innerText : '';
  const errors = bodyText.match(/this community is private|subreddit not found|has been banned|page not found|quarantined|there doesn't seem to be anything here/gi) || [];
  return { ok: true, pageTitle: document.title, pageUrl: location.href,
    over18: !!document.querySelector('form[action*="over18"]'),
    rowsCount: rows.length, rows, errors };
})()
```

### Pace and limits

- Listing pages (`/r/<sub>/new/`) are more tolerant than post pages. Space requests **4-6 s** apart; a 60-subreddit batch takes about 8-10 minutes.
- On HTTP 429 or a rate-limit page: stop, wait 10-30 minutes, resume - existing snapshots are skipped, so the scan picks up where it stopped.
- Do not use Reddit `.json` endpoints (403 even logged in) and do not bulk-scrape beyond the 25-post listing sample.
- If a subreddit redirects to an `over18` form, leave it as `inaccessible`; do not click through age gates for bulk scans.

## 5. Turn results into `communities.csv`

1. Run the scan and `-SummaryOnly`, open `community_scan_summary.csv`. For each subreddit, read `hiring_titles`, `top_titles`, `latest_post_at`, `latest_hiring_at` and the counts; override the heuristic `activity_hint` wherever the sample titles disagree.
2. Fill on the matching `communities.csv` row: `activity_status`, `activity_checked_at`, `latest_post_at`, `latest_hiring_at`, `hiring_sample` (`hiring/offer/other`, e.g. `9/12/4`), `activity_note`.
   - `activity_checked_at`: use the check date (`YYYY-MM-DD`).
   - `hiring_sample`: from the actual count of hiring posts in the sampled 25 (not from the hint).
   - `activity_note`: keep it factual and short, e.g. "latest 25: 8 hiring / 9 offers / 8 other; newest 2026-12-22; mostly Shopify/sales roles" or "banned (404)".
3. Adjust `priority` only when the evidence warrants it (active-hiring -> A/B; no-hiring/inactive/inaccessible -> C or drop from rotation; leave `status` as captured/candidate/verified because that tracks provenance, not activity).
4. Re-run `verify_communities.ps1 -SummaryOnly` or check counts; the `activity_status` values must be from the fixed vocabulary above. Blank cells mean "not checked".

## 6. Writing `community_activity.md`

One row per checked subreddit, grouped or sorted by status (active first, then some/no/inactive/inaccessible). Use `templates/community-activity.md`:

```markdown
| Subreddit | Category | Priority | Sample (h/o/x) | Latest post | Latest hiring | Status | Evidence / note |
|---|---|---|---|---|---|---|---|
| r/FreelanceIndia | india-freelance | A | 9/12/4 | 2026-12-23 | 2026-12-23 | active-hiring | Hiring (Paid) posts daily: sales, marketing, video, interns |
```

Then add:

- Summary counts: `active-hiring X | some-hiring Y | no-hiring Z | inactive W | inaccessible V` out of N checked.
- What changed: subreddits promoted/demoted, banned/missing candidates removed from rotation, next search batch focus.
- Closing line: account/profile, method (old.reddit `/new/` listings, read-only), date/time window, sampled posts per sub, spacing / any 429s.

## 7. Observed on this run (2026-12-23 19:06-19:12 UTC, 2026-12-24 00:36-00:42 IST)

- 60 communities scanned through `brave-this-computer` as the logged-in Reddit account u/androidlovesapple, read-only, one tab, 4 s spacing; 53 accessible subreddits returned 1,315 sampled posts (25 each), 7 were inaccessible, no HTTP 429.
- Results: active-hiring 19 | some-hiring 9 | no-hiring 25 | inactive 0 | inaccessible 7.
- Inaccessible (drop from rotation): r/b2bforhire, r/beermoneyglobal, r/forhireIndia, r/RemoteJobsIndia, r/WorkFromHomeIndia (banned, 404); r/IndianCreators (private, 403); r/IndiaFreelance (empty listing).
- Priority changes from the evidence: promoted r/gameDevClassifieds and r/indiajobs B->A, r/copywriting C->B; demoted 26 to C (16 B-priority no-hiring subs, the 7 inaccessible B subs, r/DesignJobs A->C, r/Jobs4Bitcoins B->C, r/signupsforpay B->C). Rotation: 13 A, 7 B, 40 C.
- Active-hiring labels include boards with mostly poor India / remote fit (e.g. r/jobbit is full-time salaried; r/signupsforpay is US/UK bank referrals; r/paidstudies is mostly US/in-person studies; r/careerstartindia has on-site/unpaid internships) - the label records posting activity only; screening still decides fit.
- This check is subreddit-level only: no individual post pages were opened, and screening verdicts in `gigs_screened.csv` stand on their own.
