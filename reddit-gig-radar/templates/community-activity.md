# Community activity check - {{YYYY-MM-DD}}

- **Account / browser:** {{reddit username / browser profile id}}, read-only.
- **Method:** old.reddit `https://old.reddit.com/r/<sub>/new/` listing pages, latest 25 non-stickied posts per subreddit; no post pages opened for verification.
- **Window:** {{start-end UTC}} - {{n}} subreddits checked, {{n}} posts sampled, HTTP 429: {{none / n}}.
- **Snapshots:** `community_scan/<sub>.json`; heuristic counts in `community_scan_summary.csv`.

## Summary

| Status | Count | Subs |
|---|---|---|
| active-hiring | {{n}} | {{...}} |
| some-hiring | {{n}} | {{...}} |
| no-hiring | {{n}} | {{...}} |
| inactive | {{n}} | {{...}} |
| inaccessible | {{n}} | {{...}} |
| **Total checked** | **{{n}}** | |

## Per-subreddit

| Subreddit | Category | Priority | Sample (hiring/offer/other) | Latest post | Latest hiring | Status | Evidence / note |
|---|---|---|---|---|---|---|---|
| r/{{sub}} | {{category}} | {{priority}} | {{n}}/{{n}}/{{n}} | {{YYYY-MM-DD}} | {{YYYY-MM-DD or -}} | {{activity_status}} | {{one-line evidence}} |

## What changes

- **Promote / keep in rotation:** {{...}}
- **Demote / stop querying:** {{...}}
- **Inaccessible or banned candidates:** {{...}}
- **Next search batch focus:** {{...}}
