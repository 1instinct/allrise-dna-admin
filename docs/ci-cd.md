# CI/CD

Merging a PR into `master` tests the app and releases a container image to Heroku. Nothing deploys
until the secret and variable below exist; until then the deploy job fails early with a message naming
what is missing.

## Audit (before this change)

| Item | Finding |
| --- | --- |
| GitHub repo / default branch | `1instinct/allrise-dna-admin`, `master` (a fork of `1instinct/dna-admin`, remote `upstream`) |
| GitHub workflows | none (`.github/` held only a PR template) |
| Other CI | none |
| Stack | Spree 4.2.5 (custom fork) on Rails 6.1, Ruby 2.7.2, PostgreSQL |
| Test command | `bundle exec rails test`; `test/models` and `test/controllers` are empty on `master`, and the test environment does not boot (`factory_bot` 6.4.5 is a syntax error on Ruby 2.7.2), measured on GitHub Actions |
| Heroku | remote `heroku-prod` -> `allrise-dna-admin-prod`. The Heroku CLI session used for this audit could not see that app (`Couldn't find that app`), so its stack, dynos and config var names were NOT audited. |
| How it deployed | Container stack, by hand: `push.sh` (`DOCKER_BUILDKIT=0 heroku container:push web --app allrise-dna-admin-prod`). `push.sh` and the Dockerfile fixes that make the image buildable live on the unmerged `deploy-fixes` branch (remote `upstream`), not on `master`. |
| Procfile | `web: bundle exec puma -C config/puma.rb`; no `release:` line (Procfile is not used by the container stack anyway), so a deploy never migrated |
| Dockerfile | on `master` it runs `COPY .env.development`, a git-ignored file, so an image cannot be built from a clean checkout; the `deploy-fixes` version does not |
| Other deploy paths | `k8-*` manifests and `docker-compose.yml`; not used by Heroku |
| Vercel / EAS | not used |

The maintainer checkout works on `@aaron.smulktis/develop`, which is 651 commits ahead of `origin/master`. Deploying `master` as it stands would not match what was released from that line.

## What runs now

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `.github/workflows/ci.yml` | pull request, and called by `deploy.yml` | Postgres 14 service, Ruby 2.7.2, `db:create db:schema:load` and a production-environment boot check and `rails test`, all known red and non-blocking (see Rulings) |
| `.github/workflows/deploy.yml` | push to `master` (docs-only pushes ignored) | tests, then (`environment: production`) a Heroku Postgres backup, `heroku container:push web`, `container:push release --recursive` (builds `Dockerfile.release`) and `heroku container:release web release` |

## Owner checklist (nothing here was created by this change)

1. Repository secret `HEROKU_API_KEY` (a Heroku API token, e.g. from `heroku authorizations:create`, with access to the app).
1. Repository variable `HEROKU_APP_PRODUCTION` = `allrise-dna-admin-prod`.
1. Environment `production` (Settings > Environments). Add required reviewers to gate deploys.
1. Recommended: schedule backups (`heroku pg:backups:schedule DATABASE_URL --at '03:00 UTC' -a allrise-dna-admin-prod`).
1. Before the first merge to `master` that should deploy: bring `master` up to the branch that is actually released (at least the `deploy-fixes` Dockerfile), otherwise the deploy job stops at its Dockerfile check.
1. Branch protection on `master`: require the `CI / Rails tests and boot check (Postgres)` check.

## Rulings

1. Deploy method matches the manual process: build the image on the runner and push/release it with `heroku container:push web` / `container:release web`, with `DOCKER_BUILDKIT=0` as in `push.sh`. `heroku container:release` is added because `push.sh` alone only uploads the image.
1. The deploy job fails early, with a message, if the Dockerfile still copies `.env.development`. That is the known reason an image cannot be built from `master` today; the fix was not made here because it belongs to the unmerged `deploy-fixes` work.
1. Migrations run in the Heroku release phase via a `release` image: new `Dockerfile.release` is `FROM registry.heroku.com/<app>/web:latest` (the web image pushed one step earlier) with `CMD bundle exec rails db:migrate`. The commands follow Heroku's Container Registry docs: the release image is pushed as process type `release` (`Dockerfile.<process>` with `--recursive`, built with `--arg HEROKU_APP=<app>`) and the release process type must be released together with web: `heroku container:release web release`. Heroku docs: a release command that exits non-zero fails the release, it is not deployed to the dynos, and the previous release keeps serving. Each Rails migration is a Postgres transaction, so a failed migration rolls back. Caveats: config var changes made with the release stay changed, and a later release triggered only by an add-on config change reuses the slug WITHOUT running the release phase. Seeds are still manual. Unverified: Heroku's docs do not show a `Dockerfile.release` example or the failure behavior for container releases, so the release image build and the release-phase failure path have never run.
1. Backup before release: the production job runs `heroku pg:backups:capture --app $HEROKU_APP --wait-interval 5` before any image is pushed; it waits and exits non-zero on failure, which stops the deploy. Plan limits (Heroku docs, Essential plans): 5 manual backups are kept and `capture` deletes the oldest manual one at the limit (it does not fail); scheduled backups are kept 7 days (daily) and 1 week (weekly), no monthly; fork/follow and rollback are not offered, so a backup is the only way back from a bad migration. The live app's plan was not audited (not visible to the audit session). Restoring is an owner decision.
1. CI migration guard (`.github/scripts/migration-guard.sh`) is included but, like the other steps, known red until `master` boots: it needs the app to load. When `master` boots it checks pending-migration drift against `db/schema.rb`, a rollback/migrate round trip and the schema diff (baseline 0); remove `continue-on-error` then.
1. `master` does not boot in any environment, measured on GitHub Actions. Test: `Gemfile.lock` pins `factory_bot` 6.4.5, which does not parse on Ruby 2.7.2. Production: `app/models/spree/image_decorator.rb` calls `attachment_styles`, which the locked gem set does not provide (the paperclip pin is on the unmerged `deploy-fixes` branch). So the only blocking CI step is `bundle install`; database prep, the boot check and `rails test` run with `continue-on-error` so they show red on every run without blocking, and turn green on their own once `master` boots (then remove `continue-on-error`). `DISABLE_DATABASE_ENVIRONMENT_CHECK=1` only lets `db:schema:load` run in the production environment against CI's own throwaway Postgres.
1. CI uses placeholder values for the env vars `config/initializers/dotenv.rb` requires. None is a credential. `DATABASE_URL` overrides the hard-coded `db` host in `config/database.yml`.
1. CI adds the runner platform to `Gemfile.lock` in its own checkout (not committed) so prebuilt nokogiri is used instead of compiling it.
1. CI runs on `ubuntu-22.04` because Ruby 2.7.2 is not published for newer runner images.
1. Only a `production` environment exists because only one Heroku app is known.

## Migrations that run on the first deploy

`db/schema.rb` (version 20210806153324) matches the newest of the 380 migrations on `master`, so `master` itself adds nothing. But `master` cannot be deployed as it stands, and the real first release will come from the released line, whose migrations were not audited: its history mentions making the themes and live streams migrations re-runnable, which suggests the live database may already hold partial results. Before the first deploy, list what would run (`git diff` of `db/migrate` between `master` and the released branch) and compare it with the live `schema_migrations` (owner, read-only). The product-agnostic `dna-admin` PRs #163-#168 (experiments, questionnaires and crowdfunding installs, themes and live stream fixes; #163 and #164 conflict, both create `spree_experiments`) reach this repo through the next upstream merge and are additive (new tables, two `spree_variants` columns with constant defaults); none is a backfill or destructive. Recommended order: schedule backups, merge the released line into `master`, deploy that alone, then take the upstream merge in one deploy at a time.

## Rollback

1. `heroku releases -a allrise-dna-admin-prod`, then `heroku rollback vNNN -a allrise-dna-admin-prod`. Instant, does not need CI. Rolling back code does NOT undo migrations. To undo one, write a new migration, or restore the pre-deploy backup (`heroku pg:backups:restore`, owner decision).
1. Git: revert the PR on `master`; the revert deploys through the same pipeline.
