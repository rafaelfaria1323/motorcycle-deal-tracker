# Architecture

What each part of the Motorcycle Deal Tracker does, in detail. `CLAUDE.md`
keeps how to work on the project, its commands and the rules to keep; these
pages keep the rest (moved there in N.146). Read the page before changing
that part, and keep it true in the same PR.

| Page | What it covers |
|---|---|
| [catalog.md](catalog.md) | The models, who follows them, how they are added and searched |
| [workflows.md](workflows.md) | Every folder and GitHub workflow |
| [app.md](app.md) | The Flutter app: start, features, routing, auth, Android, photos, the card and the ad's page, the look, hosting |
| [database.md](database.md) | Functions, grants, scoring speed, run reports, pg_cron jobs |
| [pipeline.md](pipeline.md) | A collection run, photos, searches, removal, each site, model matching, duplicates, relists |
| [scoring.md](scoring.md) | Fair value, Deal and Risk Score, market behaviour, time to sale, the offer, valuation, costs |
| [alerts.md](alerts.md) | Alert types, saved searches, quiet hours, pushes, weekly summary, favourites, visits |

The fetching rules stay in `CLAUDE.md`: they are not loosened without
asking Rafael.
