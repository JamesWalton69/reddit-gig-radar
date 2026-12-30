# Reddit Gig Radar - curated lead list

<!--
  This is the skeleton. In normal use scripts/compile_gigs.ps1 generates gigs.md from
  gigs_screened.csv in exactly this shape; fill "Run notes" from templates/run-notes.md.
-->

Generated: {{YYYY-MM-DD}} | Target: {{100}} INCLUDE | Rows screened: {{total}}
INCLUDE: {{n}} / {{100}} target | MAYBE: {{n}} | EXCLUDE: {{n}} | India fit (of INCLUDE+MAYBE): {{n}}/{{n}} ({{pct}}%)
Communities with hiring activity ({{checked}} checked on {{date}}): active-hiring {{n}} | some-hiring {{n}} | no-hiring {{n}} | inactive {{n}} | inaccessible {{n}}   <- only when communities.csv has activity_status values

> These are leads to evaluate, not verified offers: verify the poster, the pay and the subreddit rules before doing any work, and never pay any fee to get a gig.

## Run notes

{{see templates/run-notes.md}}

## Summary

| Category | INCLUDE | MAYBE |
|---|---|---|
| India money & side income | | |
| India freelance | | |
| Hiring boards (remote / India-tagged only) | | |
| Creative & language gigs | | |
| Microtask platforms | | |
| Paid research & surveys | | |
| Tech & automation gigs | | |
| Career & freshers communities | | |
| General freelance | | |
| Uncategorized | | |
| **Total** | **{{n}}** | **{{n}}** |

## INCLUDE ({{n}})

### {{Category display name}} ({{n}})

#### 1. [{{title}}]({{url}})
- **Subreddit:** r/{{sub}} | **Posted:** {{date_hint or "date not shown"}} | **Pay:** {{pay_hint or "not stated - ask"}}
- **Fit:** {{india_fit}} | {{work_type}} | score {{score}}/5
- **Why:** {{why_fit}}
- **Apply:** {{how_to_apply}}
- **Flags:** {{scam_flags or "none observed"}}

## MAYBE ({{n}})

(same entry format, grouped by category)

## Excluded ({{n}} rows kept for audit)

- [{{title}}]({{url}}) (r/{{sub}}) - {{why_fit}}
