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
| Procfile | `web: bundle exec puma -C config/puma.rb`; no `release:` line, so a deploy never migrates |
| Dockerfile | on `master` it runs `COPY .env.development`, a git-ignored file, so an image cannot be built from a clean checkout; the `deploy-fixes` version does not |
| Other deploy paths | `k8-*` manifests and `docker-compose.yml`; not used by Heroku |
| Vercel / EAS | not used |

The maintainer checkout works on `@aaron.smulktis/develop`, which is 651 commits ahead of `origin/master`. Deploying `master` as it stands would not match what was released from that line.

## What runs now

| Workflow | Trigger | What it does |
| --- | --- | --- |
| `.github/workflows/ci.yml` | pull request, and called by `deploy.yml` | Postgres 14 service, Ruby 2.7.2, `db:create db:schema:load` and a production-environment boot check and `rails test`, all known red and non-blocking (see Rulings) |
| `.github/workflows/deploy.yml` | push to `master` (docs-only pushes ignored) | tests, then `heroku container:push web` and `container:release web` (`environment: production`) |

## Owner checklist (nothing here was created by this change)

1. Repository secret `HEROKU_API_KEY` (a Heroku API token, e.g. from `heroku authorizations:create`, with access to the app).
1. Repository variable `HEROKU_APP_PRODUCTION` = `allrise-dna-admin-prod`.
1. Environment `production` (Settings > Environments). Add required reviewers to gate deploys.
1. Before the first merge to `master` that should deploy: bring `master` up to the branch that is actually released (at least the `deploy-fixes` Dockerfile), otherwise the deploy job stops at its Dockerfile check.
1. Branch protection on `master`: require the `CI / Rails tests and boot check (Postgres)` check.

## Rulings

1. Deploy method matches the manual process: build the image on the runner and push/release it with `heroku container:push web` / `container:release web`, with `DOCKER_BUILDKIT=0` as in `push.sh`. `heroku container:release` is added because `push.sh` alone only uploads the image.
1. The deploy job fails early, with a message, if the Dockerfile still copies `.env.development`. That is the known reason an image cannot be built from `master` today; the fix was not made here because it belongs to the unmerged `deploy-fixes` work.
1. NO migration, seed or release step was added. A deploy never touches the database; run `rails db:migrate` or `rails db:seed` by hand (`heroku run`) when a release needs it.
1. `master` does not boot in any environment, measured on GitHub Actions. Test: `Gemfile.lock` pins `factory_bot` 6.4.5, which does not parse on Ruby 2.7.2. Production: `app/models/spree/image_decorator.rb` calls `attachment_styles`, which the locked gem set does not provide (the paperclip pin is on the unmerged `deploy-fixes` branch). So the only blocking CI step is `bundle install`; database prep, the boot check and `rails test` run with `continue-on-error` so they show red on every run without blocking, and turn green on their own once `master` boots (then remove `continue-on-error`). `DISABLE_DATABASE_ENVIRONMENT_CHECK=1` only lets `db:schema:load` run in the production environment against CI's own throwaway Postgres.
1. CI uses placeholder values for the env vars `config/initializers/dotenv.rb` requires. None is a credential. `DATABASE_URL` overrides the hard-coded `db` host in `config/database.yml`.
1. CI adds the runner platform to `Gemfile.lock` in its own checkout (not committed) so prebuilt nokogiri is used instead of compiling it.
1. CI runs on `ubuntu-22.04` because Ruby 2.7.2 is not published for newer runner images.
1. Only a `production` environment exists because only one Heroku app is known.

## Rollback

1. `heroku releases -a allrise-dna-admin-prod`, then `heroku rollback vNNN -a allrise-dna-admin-prod`. Instant, does not need CI. Rolling back code does not undo migrations.
1. Git: revert the PR on `master`; the revert deploys through the same pipeline.
