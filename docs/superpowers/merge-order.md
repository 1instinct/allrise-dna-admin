# Recommended merge order (2026-12-09)

Built from the live list of open PRs. Rule of thumb: libraries, then Spree admin, then case-mgmt, then allrise-api, then the app, then the site. A backend must be live before the client that calls it.

## 0. Before anything
- Set GitHub secret PRIVATE_DEPS_TOKEN (spree_questionnaires, and consumers). Create `production` (and `staging`) environments with required reviewers. Rotate the Sentry token (app config) and the Kontent key (frontend package.json).
- Read `schema_migrations` on the shared Postgres (read-only) to confirm allrise-api's create_app_settings and create_push_tokens are already applied.
- Take a manual `pg:backups:capture` of each production database (no schedule exists).

## 1. Libraries
1. experiments-js #1 (questionnaires client, v0.2.0), then #2 (CI; rebase, it tags the version on merge).
2. spree_experiments #1, spree_questionnaires #1, spree_crowdfunding #1 (CI; each first merge tags v0.0.1).

## 2. Spree admin family (base @aaron.smulktis/develop)
3. dna-admin #165 (Docker and Heroku), then #166 (deploy fixes, stacked on #165). Confirm the CSRF origin change on staging.
4. Install chain: #164, then #167, then #168. They are stacked; merge in order, GitHub retargets each child.
5. #163 is now docs only (a commit restores the Gemfile, lockfile and migrations to develop), so it no longer duplicates #164. Merge it after #164, then #169.
6. dna-admin #170 (CI, base master): only useful once develop is promoted to master. Decide the develop -> master flow first.
7. allrise-dna-admin #1: hold. Its master is far behind and does not boot; the deploy job stays blocked until the dna-admin merge workstream. Until then production deploys from develop via push.sh, which pushes web only and does not run the release phase: run migrations deliberately (release image or `heroku run`).

## 3. case-mgmt (AllRise-Admin, owns the shared schema)
8. Merge the promotion PR AllRise-Admin #14 (@aaron.smulktis/develop into master, clean merge, adds two migrations) first.
9. #13 (CI + migrate on deploy). Watch the first production deploy.
10. #10 (case feed; inert until CASE_FEED_ENABLED), then #11 (play-all), then #12 (sound). Resolve schema.rb and routes.rb conflicts at each step. Each merge deploys and migrates.

## 4. allrise-api (after case-mgmt, same database)
11. #4 (CI), then #2 (play-all; needs #11's tables), then #3 (sound manifest; needs #12's tables). Keep PLAY_ALL_IAP_ENABLED off until the IAP exists.

## 5. App (AllRise-Bare, repo AllRise)
12. #22 (Sentry token to env) first by title, then promote @smokey/notifs to master, then #26, #27.
13. #28 (play-all), then rebase and merge #29 (sound; conflicts in App.jsx, UserProfile.tsx, Quiz.tsx, package.json). #23 and #24 (audio lifecycle, IAP lifecycle) overlap #29 and #28 by title: merge or rebase them first.
14. #30 (CI) last. #29 adds native Android code, so confirm runtimeVersion changes before any `eas update`, or old binaries get JS that expects the new module.

## 6. Site (allrise-frontend)
15. #4 (CI), then #3 (landing and campaign; opt-in via NEXT_PUBLIC_LANDING_PAGE). The crowdfunding API must be live on the Spree host first.

## Not part of this program
AllRise #5, #6, #8, #20, #21, #25; AllRise-Admin #2; dna-admin #146.
