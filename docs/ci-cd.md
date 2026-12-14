# CI/CD

Merging a PR into `master` tests the app, deploys it to the staging Heroku app, then (after the
`production` environment approves) to the production Heroku app. Nothing deploys until the secret and
variables below exist; until then each deploy job fails early with a message naming what is missing.

## Audit (before this change)

| Item | Finding |
| --- | --- |
| GitHub repo / default branch | `1instinct/dna-admin`, `master` |
| GitHub workflows | none (`.github/` held only `copilot-instructions.md` and a PR template) |
| Other CI | `.drone.yml` is listed in `.dockerignore`, but no Drone config is in the repo; no CircleCI or GitLab config |
| Stack | Spree 4.2.5 (custom fork) on Rails 6.1, Ruby 2.7.2 (locked), PostgreSQL |
| Test command | `bundle exec rails db:test:prepare && DISABLE_SPRING=1 bundle exec rails test` (from `CLAUDE.md`); `config/initializers/dotenv.rb` needs placeholder env vars |
| Heroku remotes | `dev`, `staging`, `prod` -> `dna-admin-dev`, `dna-admin-staging`, `dna-admin-prod` (git remotes in the maintainer checkout). The Heroku CLI session used for this audit could not see these apps (`Couldn't find that app`), so their stack, dynos and config var names were NOT audited. |
| How it deploys | Heroku container stack: `heroku.yml` builds `Dockerfile` for `web` and provisions `heroku-postgresql:essential-0`; `deploy-heroku.sh <app>` sets the stack to `container` and runs `git push heroku main:main \|\| master:master`; `setup-heroku.sh` and `HEROKU_DEPLOYMENT.md` describe first-time setup |
| Release phase | none in `heroku.yml` before this change, so a deploy never migrated or seeded (`HEROKU_DEPLOYMENT.md` runs `rails db:seed` by hand). `heroku.yml` provisions `heroku-postgresql:essential-0` as `DATABASE`. |
| Other deploy paths | `k8-*.yml` and `k8-deploy.sh` (Kubernetes), `docker-compose.yml`; not used by Heroku |
| Vercel / EAS | not used |

## What runs now

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `.github/workflows/ci.yml` | pull request, and called by `deploy.yml` | Postgres 14 service, Ruby 2.7.2, `db:create db:schema:load`, migration guard (blocking), `rails test` (ratchet against 1 known error) |
| `.github/workflows/deploy.yml` | push to `master` (docs-only pushes ignored) | tests, then `staging` (`environment: staging`), then `production` (`environment: production`: a Heroku Postgres backup, then the push). The `heroku.yml` release phase runs `rails db:migrate` on every release of either app. |

## Owner checklist (nothing here was created by this change)

1. Repository secret `HEROKU_API_KEY` (a Heroku API token, e.g. from `heroku authorizations:create`, with access to both apps).
1. Repository variables `HEROKU_APP_STAGING` and `HEROKU_APP_PRODUCTION` (the Heroku app names).
1. Environments `staging` and `production` (Settings > Environments). Add required reviewers to `production`.
1. Both apps must already be on the `container` stack (`heroku stack:set container -a APP`).
1. Recommended: schedule backups on both apps (see Rulings).
1. Branch protection on `master`: require the `CI / Rails tests (Postgres)` check.
1. The `dev` Heroku app is not wired up; add a job if it should deploy too.

## Rulings

1. Deploy method matches the existing scripts: `git push` to Heroku, which builds the container from `heroku.yml`. `HEROKU_API_KEY` is written to `~/.netrc` on the runner so it never appears on a command line.
1. No `--force`. If an app has commits that are not on `master`, the push is rejected and the job fails.
1. App names come from repository variables, not the workflow, so forks can reuse the workflow unchanged.
1. Migrations run in the Heroku release phase: `heroku.yml` has `release: image: web, command: [bundle exec rails db:migrate]` (Heroku docs: `release` is a top-level section naming an image from `build.docker` and a command; a release command that exits non-zero fails the release, it is not deployed to the dynos, and the previous release keeps serving). Each Rails migration is a Postgres transaction, so a failed migration rolls back. Caveats from the docs: config var changes made with the release stay changed, and a later release triggered only by an add-on config change reuses the built slug WITHOUT running the release phase. Seeds are still manual: no seed step was added.
1. Backup before the production release: the production job installs the Heroku CLI (`heroku@11`) and runs `heroku pg:backups:capture --app $HEROKU_APP --wait-interval 5` before the push; the command waits and exits non-zero on failure, which stops the deploy before anything is pushed. Staging is migrated without a backup.
1. Plan limits (Heroku docs): `heroku.yml` provisions `essential-0`. On Essential plans 5 manual backups are kept and `capture` deletes the oldest manual one at the limit (it does not fail); scheduled backups are kept 7 days (daily) and 1 week (weekly), no monthly; fork/follow and rollback are not offered, so a backup is the only way back from a bad migration. Backups suit databases up to 20 GB. Schedule one: `heroku pg:backups:schedule DATABASE_URL --at '03:00 UTC' -a APP`. Restoring is an owner decision. The real plan of the live apps was not audited (not visible to the audit session).
1. CI migration guard (`.github/scripts/migration-guard.sh`): loads `db/schema.rb` into a fresh database, fails on any migration not in `schema.rb` (none today, `KNOWN_PENDING` is empty), runs `db:migrate`, then a `db:rollback STEP=1` / `db:migrate` round trip (passes today; an irreversible migration is a warning, not a failure), and fails if the migrated schema differs from `schema.rb` (baseline 0 changed lines, measured).
1. CI uses placeholder values for the env vars `config/initializers/dotenv.rb` requires (see `CLAUDE.md`). None is a credential.
1. CI adds the runner platform to `Gemfile.lock` in its own checkout (not committed) so prebuilt nokogiri is used instead of compiling it.
1. CI runs on `ubuntu-22.04` because Ruby 2.7.2 is not published for newer runner images.
1. Spree and the other `1instinct/*` gems are public, so no token is needed for `bundle install`.
1. CI runs `bin/rails`, not `bundle exec rails`: under `bundle exec` Ruby 2.7.2 has already activated its default `uri` 0.10.0, which conflicts with the locked `uri` 1.1.1.
1. The suite is nearly green on GitHub Actions: 1308 runs, 0 failures, 1 error (`Profiles::AvatarUploadTest`, "dimensions come from the header": ImageMagick `identify` rejects a pixel-less PNG on the runner). The Tests step is a ratchet: it fails if failures plus errors rise above `TEST_BASELINE` (1) in `ci.yml`.

## Migrations that run on the first deploy

`db/schema.rb` (version 20261128140000) matches the newest migration on `master`, so merging this PR alone runs nothing. Open PRs that add migrations (each deploy after its merge runs its migration in the release phase):

| PR | Migration | What it does | Risk |
| --- | --- | --- | --- |
| #163 | `20261209043707_create_spree_experiments`, `20261209120002_add_goal_to_spree_experiments` | creates experiment tables; adds `goal_event` and `goal_window_days` (not null, default 7) | additive; the constant default is metadata-only on Postgres 11+ |
| #164 | `20261209043334_create_spree_experiments`, `20261209120001_add_goal_to_spree_experiments` | the same install again with different timestamps | CONFLICT with #163: both create `spree_experiments`, so the second to deploy fails at `create_table` and its release aborts. Merge only one. |
| #166 | `20200906213613_vinsol_spree_themes_create_themes...`, `20240803041818_add_thread_table_id_and_actor_id_to_live_streams` | themes tables; two `live_streams` columns | written to be re-runnable (`column_exists?` guards); the 2020 timestamp is older than the schema version, which Rails still applies as a pending migration |
| #167 | `20261209121637_create_spree_questionnaires` | creates questionnaire tables | additive |
| #168 | `20261209124151_create_spree_crowdfunding` | creates crowdfunding tables; adds `crowdfunding_reward` (boolean, not null, default false) and `crowdfunding_campaign_id` to `spree_variants` | additive; brief lock on `spree_variants`, no backfill; check row count on the live app |

None is a backfill or destructive. Size on the live databases was not checked (apps not visible to the audit session). Recommended order: (1) schedule backups; (2) this PR, then #165 and #166 (Heroku and deploy fixes); (3) #167, #168; (4) exactly one of #163 or #164. Merge them one at a time so each release phase migrates alone.

## Rollback

1. `heroku releases -a APP`, then `heroku rollback vNNN -a APP`. Instant, does not need CI. Rolling back code does NOT undo migrations. To undo one, write a new migration, or restore the pre-deploy backup (`heroku pg:backups:restore`, owner decision).
1. Git: revert the PR on `master`; the revert goes through staging and production again.
