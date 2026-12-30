# Screening rubric

Judge every row of `gigs_screened.csv` (built from `gigs_raw.csv` by `flag_candidates.ps1`) from its `title` + `snippet` (plus the post body when the browser path was used). The heuristic columns (`flag_*`, `verdict_hint`) are keyword guesses only - never copy them into `verdict`. For the optional subreddit-level activity check (which communities actually get hiring posts), see `references/community-verification.md`; individual posts are judged only during screening.

## 1. Decision order

Work through the hard excludes first. If any applies -> `EXCLUDE`. Otherwise decide INCLUDE vs MAYBE.

### Hard excludes -> `EXCLUDE` (score 0-1)

| Reason | Examples |
|---|---|
| **Not remote / location-bound** | on-site, in-office, hybrid, walk-in, relocation, "in person", "only from Mumbai", "Delhi-based with local number" |
| **Full-time / salaried employment** | annual CTC or LPA, "permanent", "joining", designation + years of experience, 9-to-6 roles |
| **Unpaid** | volunteer, revenue-share / profit-share only, equity only, RP only, "collab", free trial work, exposure |
| **Not a gig** | discussion, questions, warnings, platform reviews, job-seeker posts ("looking for work", "hire me" offers) |
| **Scam / too risky** | any token from the scam vocabulary below that signals money-first, crypto-only, off-platform-only or account misuse |
| **Closed / removed** | body removed, "[Hired]", "position closed", "no longer hiring" |
| **Duplicate crosspost** | same gig posted in several communities - one canonical row stays INCLUDE; the copies become `EXCLUDE` with `duplicate` and the canonical `id` in `why_fit` |
| **Foreign-only** | "US-based", "US and Canada", "remote within Europe", "Philippines" - India not eligible |

### MAYBE -> score 2-3

- **Stale:** older than ~6 months (183 days before the run date). A stale post can never be INCLUDE - say so in `why_fit` ("stale - posted <date>; confirm still open").
- **Key detail missing:** pay not stated, eligibility unclear, or no visible application path.
- **Platform guide rather than a live gig** (e.g. a walkthrough of a survey site open to India) - a lead to investigate, not a posting.
- **Constraints / low pay:** followers required, gender-restricted, contest-only payout, very low effective rate.
- **Vague / needs manual verification:** thin snippet, inconsistent numbers.

### INCLUDE -> score 4-5

- Small **paid remote** work: microtask, one-off task, part-time flexible work, hourly freelance, one-off project, commission-based work, paid research/transcription.
- **India-based, India-eligible, or worldwide-remote** (explicitly open worldwide, or remote with no location restriction stated).
- Posted within ~6 months and apparently still open.
- Clear task and either a pay figure or a clear application path.

| Score | Meaning |
|---|---|
| 5 | Ideal: fresh, India-eligible, remote, task and pay/apply path both clear |
| 4 | Solid INCLUDE with a minor gap (e.g. pay not stated) |
| 3 | MAYBE: promising, one real gap (stale, unclear pay, platform guide, low pay) |
| 2 | Weak MAYBE: two gaps or restricted eligibility |
| 1 | EXCLUDE: weak/stale/removed/duplicate |
| 0 | EXCLUDE: on-site, full-time job, unpaid, not a gig, scam |

## 2. Columns the screener fills (in `gigs_screened.csv`)

| Column | Rule |
|---|---|
| `gig_category` | one of the taxonomy values: `india-money`, `india-freelance`, `hire-board`, `creative-gig`, `microtask`, `survey-research`, `tech-automation`, `career-freshers`, `general-freelance`, `uncategorized` (use the closest fit; `uncategorized` for non-gigs) |
| `work_type` | `microtask` \| `one-off-task` \| `part-time-flexible` \| `hourly-freelance` \| `project` \| `commission` \| `unknown` |
| `india_fit` | `india-only` \| `india-eligible` \| `worldwide-remote` \| `not-india` \| `unclear` \| `n/a` |
| `pay_hint` | short quote/paraphrase of the pay; `not stated - ask` if absent |
| `score` | integer 0-5 per the table above |
| `verdict` | `INCLUDE` \| `MAYBE` \| `EXCLUDE` |
| `scam_flags` | semicolon-separated tokens from the vocabulary below; leave empty when nothing applies |
| `why_fit` | 1-2 sentences with the facts that decided it (pay, hours, eligibility, freshness/date, exclusion reason) |
| `how_to_apply` | only what the post says (DM, link, Google Form, email); `not stated - open the thread` if the snippet does not show it |

`gig_category` describes the kind of gig even for excluded rows (best-fit bucket). `india_fit = n/a` for non-gigs.

### `india_fit` definitions

- `india-only` - restricted to India / Indian languages / INR / UPI.
- `india-eligible` - open to Indians (posted in an Indian community, priced in INR, or explicitly mentions India) with some preference or condition.
- `worldwide-remote` - explicitly open worldwide, or remote with **no** location restriction stated.
- `not-india` - explicit foreign-only (US-only, Europe-only, Philippines, ...) -> EXCLUDE.
- `unclear` - cannot tell from the snippet.
- `n/a` - excluded non-gig.

### `scam_flags` vocabulary

| Token | When to use |
|---|---|
| `fee-or-deposit` | registration / joining / training / security / software fee, or any pay-to-work step |
| `investment-or-trading` | trading, forex, crypto investment pitch |
| `crypto-pay` | crypto-only or wallet-first payment |
| `kyc-or-otp` | Aadhaar / PAN / OTP / bank credentials requested before payout |
| `telegram-or-whatsapp` | contact or application pushed to Telegram / WhatsApp |
| `dm-only` | apply only by DM or comment, no public detail |
| `referral-link` | post uses referral links or referral bonuses |
| `hype-claim` | "guaranteed income", "backed by X so they will pay", unrealistic earnings |
| `approval-risk` | pay depends on subjective acceptance, or only a winner gets paid |
| `low-pay` | notably low for the effort (state the effective rate in `why_fit`) |
| `commission-only` | no base pay; earn only on deals/referrals |
| `gender-restricted` | only one gender can apply |
| `account-or-data-risk` | asks to use your aged accounts, spare number or identity for outreach |
| `stale-likely-closed` | clearly old post, likely closed |
| `closed` | post says position filled / closed |
| `removed` | post body removed/unavailable |
| `vague-pay` | pay hinted but not quantified ("good pay", "earn daily") |
| `unclear-legitimacy` | details inconsistent or smell off; needs manual verification |
| `platform-guide` | informational guide to a platform, not a live gig |
| `discussion-not-gig` | question / experience / warning post, or job-seeker ("hire me" / "looking for work") post |
| `offer-not-gig` | freelancer self-promotion / service advert ("Hire Me", [For Hire], [Offer]) |
| `insufficient-info` | snippet too thin to judge |
| `duplicate` | crosspost of another row (put the canonical `id` in `why_fit`) |
| `unverified-claim` | poster's claims (payouts, backing) cannot be checked from the post |
| `deleted-by-user` | post shows `[deleted by user]` (author deleted it) - closed |
| `removed-by-moderator` | post shows `[ Removed by moderator ]` or a mod removal comment (usually locked) - closed |
| `native-speaker-only` | requires native speakers of a language not native to India (e.g. French/German/Spanish) - foreign-only |

Empty `scam_flags` = none observed. A risky-but-real gig can still be INCLUDE (e.g. `commission-only`, `dm-only`); scam-signal tokens (`fee-or-deposit`, `investment-or-trading`, `crypto-pay`, `kyc-or-otp`, `telegram-or-whatsapp`) should make it at most MAYBE/EXCLUDE.

## 3. Freshness

- Reference date = run date. Fresh window ~183 days (about 6 months).
- Older than the window -> `MAYBE` at most; mention the date in `why_fit`.
- No date in the snippet (search-engine rows often lack it): say "date not shown in snippet" and judge on content. Do not call an undated post fresh. Misleading old posts (2024 or earlier bodies) belong in MAYBE with `stale-likely-closed` or in EXCLUDE when clearly dead.
- Never rewrite dates; quote what the source shows.

## 4. Worked examples

**INCLUDE (score 5)** - "[Hiring] Content poster for Instagram page, 1 post/day, Rs 1,000/week, remote (India), freshers ok" - fresh, India, remote, pay + task + apply path clear. `gig_category=creative-gig`, `work_type=part-time-flexible`, `india_fit=india-only`, `scam_flags=dm-only` (if applying by DM only).

**MAYBE (score 3)** - "Hindi audio transcription, $10/hr, flexible 10-20 h/week, remote India" posted 9 months ago - perfect fit but stale; `scam_flags=stale-likely-closed`.

**EXCLUDE (score 0)** - "[Hiring] Senior Full Stack Engineer | Hyderabad | Hybrid | 3-6 yrs | 12-18 LPA" - on-site/hybrid + full-time salaried.

**EXCLUDE (score 0)** - "Earn Rs 5,000/day from mobile - registration fee Rs 499 - WhatsApp only" - `fee-or-deposit; telegram-or-whatsapp; hype-claim`.

**EXCLUDE (score 1)** - "Looking for work: video editor, 3 years experience" - job seeker post, `discussion-not-gig`.

**EXCLUDE (score 1, duplicate)** - same "cold calling intern" post found in three side-hustle subs - canonical row INCLUDE, other two `EXCLUDE` with `scam_flags=duplicate` and "duplicate of #<id>" in `why_fit`.

## 5. Rules

- Never invent pay, hours, eligibility or application steps. Write `not stated - ask`.
- Keep every row (excluded ones too) with a one-line reason so counts stay reproducible.
- Do not copy personal contact details (emails, phone numbers) from snippets into the deliverables - link the post instead.
- The verdict is a screening opinion from the text available; say "unverified" where the claim cannot be checked.
- If `verdict` fields already exist for a URL (rerun), they are preserved - only fill the blanks / re-judge rows whose content changed.
