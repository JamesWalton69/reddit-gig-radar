# Communities - categories, captured list, candidate pool

Reddit gigs live in a handful of recurring places. This file explains how the watchlist
(`communities.csv`) is organized and gives the candidate pool used to top it up to 60-70 names.
Priorities below reflect the 2026-12-23 activity check (Phase 5); a community's priority can be
adjusted again whenever fresh activity evidence warrants it. `status` tracks provenance only.

## Category taxonomy

| category | What it is | Typical gigs |
|---|---|---|
| `india-money` | Indian side-income / beermoney / WFH-lead communities | microtasks, surveys, transcription, referrals |
| `india-freelance` | India-specific freelance & hire boards | client asks, paid tasks, small projects |
| `hire-board` | Global [Hiring] / [For Hire] boards | remote or India-tagged part-time & freelance posts |
| `creative-gig` | Design, art, writing, translation, voice, editing, transcription | commissions, one-off briefs, per-word/per-piece work |
| `microtask` | Microtask, survey & data-collection platforms | app tasks, UGC, audio/video recording, small paid tasks |
| `survey-research` | Paid research studies & user interviews | interviews, focus groups, product tests |
| `tech-automation` | Dev, automation, no-code, scraping, sheets | small builds, bug fixes, automations, VA dev tasks |
| `career-freshers` | Fresher/job boards - mostly full-time | rare remote part-time gigs only; strict filter |
| `general-freelance` | Freelancer communities & platform chatter | rare direct gigs, mostly discussion |
| `uncategorized` | not yet triaged | - |

**Priority**

- **A** - paid hiring / gig posts are frequent and the community is a core source. Query these first.
- **B** - gig-adjacent or India money/skill community with some paid demand - worth periodic queries.
- **C** - no hiring posts in the latest 25, mostly full-time jobs/fresher vacancies, platform chatter, low yield, or banned/private/empty - monitor only, never spend search budget until re-checked.

Activity labels (`active-hiring` / `some-hiring` / `no-hiring` / `inactive` / `inaccessible`) and the exact thresholds live in `references/community-verification.md`. The check is subreddit-level posting activity; it does not judge whether each post is remote, India-eligible or pays fairly - screening does that.

## Status values in communities.csv

| status | meaning |
|---|---|
| `captured` | in the user's own community list (screenshot or pasted names) |
| `candidate` | suggested pool entry - not yet confirmed by the user or a search |
| `verified` | a search result confirmed `reddit.com/r/<name>/` exists / is active |

Rules:

- Never invent subreddit names. Pool entries are candidates until confirmed.
- `extract_subreddits.ps1` promotes `candidate` -> `captured` automatically when a screenshot shows the name.
- Target total 60-70 rows. The captured list is the core; candidates only top it up.
- The activity check fills the activity columns and may change `priority`; it never rewrites `status`.

## Captured communities (14)

| subreddit | category | priority | source | notes |
|---|---|---|---|---|
| r/beermoneyindia | india-money | A | Screenshot_20261223_155703.jpg | Indian beermoney/microtask hub: surveys, app tasks, paid research, occasional hiring. High volume; scam bait common. (active-hiring) |
| r/IndianSideHustle | india-money | A | Screenshot_20261223_155703.jpg | Indian side-hustle ideas plus paid task leads. (active-hiring) |
| r/sidehustleIndia | india-money | A | Screenshot_20261223_155703.jpg | Indian side hustle posts; mix of ideas and paid gigs. (active-hiring) |
| r/SideHustlesIndia | india-money | A | Screenshot_20261223_155703.jpg | Smaller India side-hustle community. (active-hiring) |
| r/workonlineindia | india-money | A | Screenshot_20261223_155703.jpg | Online work leads for Indians; filter hard for scams. (active-hiring) |
| r/FreelanceIndia | india-freelance | A | Screenshot_20261223_155703.jpg | Indian freelance community: client asks and hiring posts. (active-hiring) |
| r/forhire | hire-board | A | Screenshot_20261223_155703.jpg | Global [Hiring]/[For Hire] board. Posts tag [Remote]/[India]; floor $15/hr per rules. (active-hiring; many For Hire ads) |
| r/hiring | hire-board | A | Screenshot_20261223_155703.jpg | Companion hiring board; many on-site/full-time posts - strict screening needed. (active-hiring) |
| r/slavelabour | creative-gig | A | Screenshot_20261223_155703.jpg | Tiny paid tasks (often $2-$20). Fast micro-gig source; scam-prone. (active-hiring) |
| r/n8n_ai_agents | tech-automation | C | Screenshot_20261223_155703.jpg | AI/n8n automation community; technical Q&A only in the latest 25 - no hiring posts. (no-hiring; demoted) |
| r/webdev | tech-automation | C | Screenshot_20261223_155703.jpg | Web dev community; discussion/Q&A only in the latest 25 - no hiring posts. (no-hiring; demoted) |
| r/Freelancers | general-freelance | B | Screenshot_20261223_155703.jpg | Global freelancer community; occasional paid gig posts, mostly discussion. (some-hiring) |
| r/careerstartindia | career-freshers | C | Screenshot_20261223_155703.jpg | Jobs/internships for freshers; mostly full-time or on-site -> only remote part-time paid gigs pass. (active-hiring by count, poor remote fit) |
| r/indiafreshers | career-freshers | C | Screenshot_20261223_155703.jpg | Fresher jobs/internships; mostly job-seekers -> strict remote-only filter. (some-hiring) |

## Candidate pool (46) - suggestions, verify before relying on them

| subreddit | category | priority | notes |
|---|---|---|---|
| r/IndiaBusiness | india-money | C | B2B sourcing/supplier asks and business discussion; no hiring posts. (no-hiring) |
| r/IndianCreators | india-money | C | Private community (HTTP 403) - drop from rotation. |
| r/indianstartups | india-money | C | Startup discussion/feedback/promos; no hiring posts. (no-hiring) |
| r/RemoteJobsIndia | india-money | C | Banned (HTTP 404) - drop from rotation. |
| r/StartUpIndia | india-money | C | Startup advice, co-founder/supplier asks; no hiring posts. (no-hiring) |
| r/WorkFromHomeIndia | india-money | C | Banned (HTTP 404) - drop from rotation. |
| r/forhireIndia | india-freelance | C | Banned (HTTP 404) - drop from rotation. |
| r/IndiaFreelance | india-freelance | C | Empty listing ("there doesn't seem to be anything here") - drop from rotation. |
| r/DesignJobs | hire-board | C | 24/25 [For Hire] ads; only 1 hiring post (NYC on-site photographer). (some-hiring; demoted) |
| r/HireaWriter | hire-board | A | Paid writing/content gigs. (active-hiring) |
| r/b2bforhire | hire-board | C | Banned (HTTP 404) - drop from rotation. |
| r/gameDevClassifieds | hire-board | A | Game art/audio outsourcing; 5 [PAID] posts in latest 25, ignore rev-share/unpaid. (active-hiring; promoted) |
| r/jobbit | hire-board | C | 16 hiring posts/24 but sample spans Apr-Dec 2026 and roles are mostly full-time salaried - low gig yield. |
| r/DoneDirtCheap | creative-gig | A | Small paid tasks; low budgets; several US/UK-only tasks, scam-check. (active-hiring) |
| r/artcommissions | creative-gig | C | 24/25 [For Hire]/commission ads; zero client hiring. (no-hiring) |
| r/HungryArtists | creative-gig | B | Paid art commission requests among many [For Hire] ads; some NSFW. (active-hiring) |
| r/indianwriters | creative-gig | C | Writing feedback, self-promo and group chats; no paid hiring posts. (no-hiring) |
| r/PhotoshopRequest | creative-gig | B | Small paid photo-edit tips (~$3-$10); 4 [Paid] requests in latest 25. (active-hiring) |
| r/starvingartists | creative-gig | C | 25/25 [For Hire] commission ads; zero client hiring. (no-hiring) |
| r/translator | creative-gig | C | Free [X > English] translation requests only; no paid demand. (no-hiring) |
| r/VoiceActing | creative-gig | B | Occasional paid voice gigs; 2 [PAID] casting posts in latest 25. (some-hiring) |
| r/copywriting | creative-gig | B | Copywriting Q&A plus occasional paid job posts (2 in latest 25). (some-hiring; promoted) |
| r/editors | creative-gig | C | Career/technical discussion only; no hiring posts. (no-hiring) |
| r/INAT | creative-gig | C | Mostly rev-share/hobby/unpaid team ads; only 2 paid asks in latest 25. (some-hiring) |
| r/VideoEditing | creative-gig | C | Editing workflow/tech Q&A; 1 paid request in latest 25. (some-hiring) |
| r/developersIndia | tech-automation | C | Career/tech discussion only; no hiring posts. (no-hiring) |
| r/googlesheets | tech-automation | C | Formula/help requests only; no paid tasks or hiring. (no-hiring) |
| r/n8n | tech-automation | C | Workflow templates/discussion; no hiring posts. (no-hiring) |
| r/webscraping | tech-automation | C | Technical scraping Q&A; no hiring posts. (no-hiring) |
| r/Excel | tech-automation | C | Formula/help questions only; no paid tasks or hiring. (no-hiring) |
| r/Notion | tech-automation | C | Templates/Q&A/discussion only; no hiring posts. (no-hiring) |
| r/WordPress | tech-automation | C | Support Q&A plus plugin promo posts; no hiring posts. (no-hiring) |
| r/freelancing | general-freelance | B | Freelance discussion plus occasional paid hiring post (1 in latest 25). (some-hiring) |
| r/Jobs4Bitcoins | general-freelance | C | 24/25 [For Hire] ads; 1 cold-caller hiring post - crypto-pay caution, weak yield. (some-hiring; demoted) |
| r/Fiverr | general-freelance | C | Platform community; not a gig board. (no-hiring) |
| r/freelance | general-freelance | C | Bans hiring/self-promo; discussion only. (no-hiring) |
| r/Upwork | general-freelance | C | Platform community; not a gig board. (no-hiring) |
| r/indiajobs | career-freshers | A | India jobs board; 4 paid job offers in latest 25 (remote UI/UX, sales, paid intern, BD) - strict remote filter. (active-hiring; promoted) |
| r/beermoneyglobal | microtask | C | Banned (HTTP 404) - drop from rotation. |
| r/paidstudies | microtask | B | 25/25 paid research/focus-group/study recruitment posts; many US/in-person - check region. (active-hiring) |
| r/ProlificAc | microtask | C | Participant complaints/advice about Prolific; no study ads or hiring. (no-hiring) |
| r/sidehustle | microtask | C | Generic side-hustle ideas/advice (US-heavy); no hiring posts. (no-hiring) |
| r/signupsforpay | microtask | C | 25/25 [OFFER] paid signup/referral-bonus splits, mostly US/UK bank accounts needing deposits - poor India fit. (active-hiring; demoted) |
| r/WorkOnline | microtask | C | Platform Q&A/reviews only; no hiring posts; low volume. (no-hiring) |
| r/beermoney | microtask | C | Survey directory and routine discussion, US-heavy; no hiring posts. (no-hiring) |
| r/mturk | microtask | C | US-centric microtask discussion; no paid demand posts. (no-hiring) |

Counts: total 60 = captured 14 + candidate 46. Priorities after the 2026-12-23 activity check: A 13, B 7, C 40.
