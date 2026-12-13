# Recommended merge order (updated 2026-12-09)

Built from the live list of open PRs. Rule of thumb: libraries, then Spree admin, then case-mgmt, then allrise-api, then the app, then the site. A backend must be live before the client that calls it.

Correction from the first version: dna-admin `master` is NOT behind develop. Develop (2026-11-20) is a strict ancestor of master (2026-11-28, 110 more commits), so every dna-admin PR below now targets `master`. Nothing is promoted develop -> master there.

## 0. Before anything
- Set GitHub secret PRIVATE_DEPS_TOKEN (spree_questionnaires, and consumers). Create `production` (and `staging`) environments with required reviewers. Rotate the Sentry token (app config) and the Kontent key (frontend package.json). The Postgres password in the old k8-deployment.yaml is in git history; owner chose not to rotate it for now.
- Read `schema_migrations` on each production Postgres (read-only) to confirm which pending migrations are already applied (allrise-api's create_app_settings and create_push_tokens; the 36 pending in allrise-dna-admin #2).
- Take a manual `pg:backups:capture` of each production database (no schedule exists).

## 1. Libraries
1. experiments-js #1 (questionnaires client, v0.2.0), then #3 (visit tracker, v0.3.0, stacked on #1), and #2 (CI; it tags the version on merge). Do not publish to npm until the Next.js install question is settled (default: publish publicly).
2. spree_experiments #1, spree_questionnaires #1, spree_crowdfunding #1 (CI; each first merge tags v0.0.1).

## 2. Spree admin family (dna-admin, all base master)
3. #165 (Docker and Heroku; master's own Docker files win, compose volumes fixed to /app, k8 Postgres password moved to a secret), then #166 (deploy fixes: https origin check, session cookie Secure from the environment, push.sh). Confirm the origin check on staging.
4. #163 (docs only), then #169 (docs only).
5. Install chain, stacked, merge in order: #164 (spree_experiments install), #167 (spree_questionnaires), #168 (spree_crowdfunding).
6. Visitors, stacked: #171 (design doc), #172 (phase 1 server: surface, user, anon-id header fallback), then #173 (phase 2 admin views). #172 adds one additive migration.
7. #170 (CI + staged deploy, base master): merge after #165 and #166, set the secrets first. Until it deploys, production deploys use push.sh, which pushes web only and has no release phase: run migrations deliberately.
8. allrise-dna-admin (the AllRise fork): PR #2 fast-forwards the fork to dna-admin master (1144 commits, 36 pending migrations). Do it in a staged deploy, after the install PRs are decided: backup, read schema_migrations, mark the two renumbered spree_digital versions applied, migrate on purpose, then deploy web, then set about 30 new env names (list in the PR). allrise-dna-admin #1 (CI) merges after #2.

## 3. case-mgmt (AllRise-Admin, owns the shared schema)
9. #14 (promote @aaron.smulktis/develop into master: clean merge, adds create_app_settings and create_push_tokens; check schema_migrations first).
10. #13 (CI + migrate on deploy). Watch the first production deploy.
11. Already merged into master: #12 (sound pack management). It deploys with the next merge after #13, so its migrations run then.
12. #10 (case feed; inert until CASE_FEED_ENABLED), then #11 (play-all), then #15 (Google Trends score and Serper news score; stacked on #10, off until enabled). Resolve schema.rb and routes.rb conflicts at each step. Each merge deploys and migrates.

## 4. allrise-api (after case-mgmt, same database)
13. #4 (CI), then #2 (play-all; needs #11's tables). #3 (sound manifest) is already merged and answers 503 until #12's tables exist. Keep PLAY_ALL_IAP_ENABLED off until the IAP exists.

## 5. App (AllRise-Bare, repo AllRise)
14. #22 (Sentry token to env) first by title, then promote @smokey/notifs to master, then #26, #27, and #31 (billing-unavailable fix, base master; independent).
15. #28 (play-all), then rebase and merge #29 (sound; conflicts in App.jsx, UserProfile.tsx, Quiz.tsx, package.json). #23 and #24 (audio lifecycle, IAP lifecycle) overlap #29 and #28 by title: merge or rebase them first.
16. #30 (CI) last. #29 adds native Android code, so confirm runtimeVersion changes before any `eas update`, or old binaries get JS that expects the new module.
17. After experiments-js 0.3.0 is released: the visitor clients (app tracker, site tracker) are phase 4 of the visitor design and are not started.

## 6. Site (allrise-frontend)
18. #4 (CI), then #3 (landing and campaign; opt-in via NEXT_PUBLIC_LANDING_PAGE). The crowdfunding API must be live on the Spree host first.

## Not part of this program
AllRise #5, #6, #8, #20, #21, #25; AllRise-Admin #2; dna-admin #146.

## Not verified anywhere in this order
No deploy workflow, release job or Heroku step has run on GitHub. Nothing ran on a device. No live Stripe, CourtListener, OpenAI, Google Trends, SerpApi or Serper call was made.
