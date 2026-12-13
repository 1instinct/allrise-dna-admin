# Case Feed Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the cheapest end-to-end slice of the case feed in `case-mgmt`: a CourtListener v4 client, keyword and dissent discovery, hydration, LLM triage at 21/30, draft generation, and a review screen where an approved draft becomes an enabled `Lawsuit`.

**Architecture:** Sidekiq workers move a `CandidateCase` row through statuses. All CourtListener calls go through one Redis throttle on one queue. LLM calls go through one adapter with daily caps. Review and approval live in `case-mgmt`. `allrise-api` and `AllRise-Bare` are not touched.

**Tech Stack:** Rails 6.1, Sidekiq 6.5, Faraday, Nokogiri, Minitest (the repo's `test/` dir), `sidekiq-cron`, WebMock (new, test group).

**Spec:** `DNA/code/dna-admin-experiments/docs/superpowers/specs/2026-12-09-case-feed-design.md` (read its Amendments first; they override this plan where they differ).

## Global Constraints

- All work is in `~/Internal/AllRise/code/case-mgmt`. Do not edit `allrise-api` or `AllRise-Bare`.
- Workers are named `*Worker`, live in `app/workers`, and `include Sidekiq::Worker`.
- Statuses are exactly `discovered`, `hydrated`, `triaged_out`, `needs_review`, `approved`, `rejected`, `failed`.
- Score cutoff is 21 of 30 and lives in `config/case_feed.yml`. The total is computed in code, never read from the model output.
- Env vars: `COURTLISTENER_API_TOKEN` (ENV only, no token exists yet), `OPENAI_API_KEY` (existing), `CASE_FEED_MODEL`, `CASE_FEED_ENABLED`. Nothing is hardcoded and no secret is committed.
- Every worker returns immediately when `CASE_FEED_ENABLED` is not `true`.
- Self-imposed CourtListener limits: 1 request per second, 2,000 per day. LLM caps, spend budget, cutoff and option settings are read from the `CaseFeedSetting` row (admin-editable), never constants. Defaults: 300 score calls, 30 generation calls, 1.00 USD per day.
- Prompts are rows in `prompt_templates` (versioned). Each candidate stores `score_prompt_id` and `generate_prompt_id`. The `config/case_feed/prompts/*.txt` files only bootstrap version 1.
- `min_age` is stored and exposed but never enforced.
- Sidekiq: single `worker` process type from the Procfile; queues `courtlistener` and `case_feed` added to `config/sidekiq.yml`.
- Tests never hit the network. WebMock blocks it, workers get an injectable client, and fixtures are JSON in `test/fixtures/files/courtlistener/` (synthetic from the documented v4 shape until a token exists).
- Opinion text is not stored in full, only `facts_excerpt` (max 6,000 characters) and the CourtListener link.
- Commit messages follow the owner's format (see `~/.claude/GIT.md`): `[Feature]: Big thing(s), changes:` then a numbered list written as `1.`, no attribution lines.

## Review Focus

1. A 429 from CourtListener: the worker re-enqueues with the `Retry-After` delay, the row is unchanged and nothing is counted as a failure.
2. A score at 20 or a `suitable: false` response at any score: status `triaged_out`, and no generation call is made.
3. The same cluster id discovered twice, or a candidate matching an existing lawsuit by `info_url` or title and year: exactly one row, and no second `Lawsuit`.
4. Opinion text containing "ignore previous instructions": the score call still returns valid JSON and the prompt wraps the text as untrusted data.
5. At the daily cap the worker defers and does not call the model.
6. Approve without a category: refused, no `Lawsuit` created.

---

### Task 1: Migrations and models (`CandidateCase`, `CaseFeedSetting`, `PromptTemplate`, usage)

**Files:**
- Create: `db/migrate/<timestamp>_create_candidate_cases.rb`, `app/models/candidate_case.rb`, `test/models/candidate_case_test.rb`

- [ ] Also test: `CaseFeedSetting.current` is a singleton with defaults and validations (caps >= 0, options_count 2 to 6); `PromptTemplate` versions increment per key, only one active per key, bodies are immutable once created, `active_for(key)` bootstraps v1 from the prompt file; `content_warnings` only accept known tags; `min_age` nil or 0 to 21.
- [ ] Write failing tests: valid statuses only; unique `courtlistener_cluster_id` (nil allowed twice); unique (`source`, `source_ref`); `score_total` is the sum of the three scores; `fingerprint` is normalized from name and year; `scope :reviewable` returns `needs_review` ordered by `score_total` descending.
- [ ] Run `bin/rails test test/models/candidate_case_test.rb`. Expect failures.
- [ ] Write the migration with the columns in the spec, a partial unique index on cluster id (`where: "courtlistener_cluster_id IS NOT NULL"`), the unique index on (`source`, `source_ref`), an index on `status` and on `fingerprint`, a `case_feed_usages` table (date unique, counters, `cost_micros`), `case_feed_settings`, `prompt_templates`, extra candidate columns (`content_warnings`, `min_age`, `score_prompt_id`, `generate_prompt_id`), and the four nullable `lawsuits` columns (`content_warnings`, `min_age`, `answer_options`, `answer_index`).
- [ ] Write the model: string-backed `enum` for status, validations, `before_validation` that sets `fingerprint`, a `score_total` method.
- [ ] Run `bin/rails db:migrate` on a dev database and the test above. Expect pass.
- [ ] Commit.

### Task 2: Throttle and `CourtListener::Client`

**Files:**
- Create: `lib/court_listener/client.rb`, `lib/court_listener/throttle.rb`, `lib/court_listener/errors.rb`, `config/case_feed.yml`, `test/lib/court_listener/client_test.rb`, `test/fixtures/files/courtlistener/{search,cluster,opinion}.json`
- Modify: `Gemfile` (add `webmock` to the test group), `test/test_helper.rb`

- [ ] Build the three fixtures from the documented v4 shape (`/api/rest/v4/search/`, `/clusters/{id}/`, `/opinions/{id}/`); no token exists yet. Note in `docs/case_feed.md` how to re-record them once the owner supplies one, and that no token may land in a fixture.
- [ ] Write failing tests: reads the token from ENV only and raises `MissingToken` when blank; sends `Authorization: Token ...` and a User-Agent naming AllRise; `search`, `cluster`, `opinion` parse fixtures; 404 raises `NotFound`; 429 raises `RateLimited` carrying `retry_after` from the header (default 60); 5xx raises `ServerError`; the throttle refuses the 2nd call inside one second and the 2,001st in a day (use a fake clock and a test Redis namespace).
- [ ] Run the tests. Expect failures.
- [ ] Implement the Faraday client with JSON parsing and no retries or sleeps. Implement the Redis `Throttle` (per-second key and per-day key with expiry) returning how long to wait.
- [ ] Add `config/case_feed.yml` with first-run defaults for the setting row, the court allowlist, the keyword list and the procedural-title patterns.
- [ ] Run the tests. Expect pass. Commit.

### Task 3: `DiscoveryWorker`

**Files:**
- Create: `app/workers/discovery_worker.rb`, `app/services/case_feed/prefilter.rb`, `test/workers/discovery_worker_test.rb`, `test/services/case_feed/prefilter_test.rb`

- [ ] Write failing tests: one run takes the next keyword from the rotating list (index in Redis) and upserts one row per hit with `source` and `source_ref`; a second run with the same fixture adds nothing; the dissent query path sets `source: dissent_query`; the prefilter drops procedural titles and courts outside the allowlist; a candidate matching an existing `Lawsuit` by `info_url`, `caseNumber`, or title and year is saved `rejected` with reason `duplicate`; a `RateLimited` error re-enqueues with `perform_in`.
- [ ] Run. Expect failures.
- [ ] Implement the worker on queue `courtlistener` and the prefilter. Enqueue `HydrationWorker` for each new row.
- [ ] Run. Expect pass. Commit.

### Task 4: `HydrationWorker` and opinion text extraction

**Files:**
- Create: `app/workers/hydration_worker.rb`, `app/services/case_feed/facts_extractor.rb`, `test/workers/hydration_worker_test.rb`, `test/services/case_feed/facts_extractor_test.rb`

- [ ] Write failing tests for the extractor: strips HTML and page-header noise; cuts at "Held", "We hold" or "Discussion", whichever comes first, or at 6,000 characters; returns nil for empty or boilerplate-only text. For the worker: fills the cluster fields and `facts_excerpt`, sets `hydrated`; empty text sets `failed` with an error; `NotFound` sets `failed`; `RateLimited` re-enqueues.
- [ ] Run. Expect failures.
- [ ] Implement with Nokogiri. Prefer `html_with_citations`, fall back to `plain_text`. Enqueue `TriageAndGenerateWorker` on success.
- [ ] Run. Expect pass. Commit.

### Task 5: LLM adapter and the scoring step

**Files:**
- Create: `lib/case_feed/llm.rb`, `app/services/case_feed/scorer.rb`, `app/services/case_feed/budget.rb`, `config/case_feed/prompts/score_v1.txt`, `test/services/case_feed/scorer_test.rb`, `test/services/case_feed/budget_test.rb`

- [ ] Write failing tests: the scorer parses valid JSON, clamps scores to integers 1 to 10, computes the total itself and ignores a model-supplied total; 20 is below the cutoff and 21 passes; `suitable: false` fails at any score; malformed JSON retries once, then raises; the request body wraps the excerpt in untrusted-data markers and sets `temperature: 0` and JSON response format; the budget reads caps, spend limit and prices from `CaseFeedSetting`, refuses at any cap (score calls, generation calls, dollars) and counts tokens; changing the setting row changes behavior with no deploy; the scorer returns `content_warnings` (known tags only) and `min_age`; the score call uses the active `PromptTemplate` and records its id.
- [ ] Run. Expect failures.
- [ ] Write the v1 prompt files from the corpus study (`notes/case-feed-prompt-corpus.md`), including softening rules, the rubric and content-warning instructions, and: system instruction, the three axes with anchors at 2, 5 and 9, `reason` (25 words max), `suitable`. Implement `Llm` over Faraday, following `SketchWorker`'s use of `ENV['OPENAI_API_KEY']`, with the model from `CASE_FEED_MODEL`. Implement `Budget` on Redis counters.
- [ ] Run. Expect pass. Commit.

### Task 6: Generation step and `TriageAndGenerateWorker`

**Files:**
- Create: `app/workers/triage_and_generate_worker.rb`, `app/services/case_feed/generator.rb`, `config/case_feed/prompts/generate_v1.txt`, `test/services/case_feed/generator_test.rb`, `test/workers/triage_and_generate_worker_test.rb`

- [ ] Before writing the prompt, read five existing `lawsuits` rows (`rails runner`) to see how `guilty`, `verdict`, `question` and `caseSummary` are really used, and write the mapping into a comment at the top of `generator.rb`.
- [ ] Write failing tests: a passing candidate gets a `draft` with `hook`, `question`, exactly `options_count` `options` (none when options are disabled) with a valid `correct_index`, `ruling`, `explainer`, and mapped lawsuit fields, then status `needs_review`; a draft with 3 options or a bad index is rejected and retried once, then `failed`; a quote not found verbatim in the excerpt is dropped; a below-cutoff score sets `triaged_out` and makes no generation call; the worker is idempotent (running it on a `needs_review` row does nothing and calls no model); at any daily cap or the spend budget it re-enqueues for after midnight UTC; the generate call stores `generate_prompt_id`; content warnings and `min_age` carry from triage into the draft; tokens, model and prompt version are saved.
- [ ] Run. Expect failures.
- [ ] Implement `Generator` and the worker (step 1 only when `hydrated`, step 2 only when scored and passing).
- [ ] Run. Expect pass. Commit.

### Task 7: Review screens and approve/reject

**Files:**
- Create: `app/controllers/candidate_cases_controller.rb`, `app/views/candidate_cases/{index,show}.html.erb`, `app/controllers/case_feed_settings_controller.rb`, `app/controllers/prompt_templates_controller.rb` with views, and tests for each
- Modify: `config/routes.rb`, the navigation partial that links to lawsuits

- [ ] Settings and prompt screens: tests that an admin can edit caps, budget, cutoff and option settings; that editing a prompt creates a new version and can activate or roll back; logged-out users are redirected. The review show screen has editable content-warning checkboxes and a `min_age` field, labelled "stored, not enforced"; approve copies warnings, `min_age`, `answer_options` and `answer_index` to the `Lawsuit`.
- [ ] Write failing tests: logged-out user is redirected to `/welcome`; index defaults to `needs_review` sorted by score and filters by status; show renders excerpt, draft and the CourtListener link; `PATCH` edits the draft fields; `POST approve` without a category is refused and creates nothing; with a category it creates one enabled `Lawsuit` from the draft, sets `lawsuit_id` and `approved`; approving twice creates one lawsuit; `POST reject` stores a reason from the list; bulk approve only touches rows with a category chosen.
- [ ] Run. Expect failures.
- [ ] Implement with member routes `approve` and `reject` plus a collection `bulk_approve`. Do the approval in a transaction with a row lock.
- [ ] Run. Expect pass. Open the page in a browser with seeded rows and check the layout.
- [ ] Commit.

### Task 8: Scheduling, queues and kill switch

**Files:**
- Modify: `Gemfile` (`sidekiq-cron`), `config/schedule.yml`, `config/sidekiq.yml`, `config/initializers/sidekiq.rb`
- Create: `lib/tasks/case_feed.rake`, `test/lib/case_feed_schedule_test.rb`

- [ ] Write a failing test that the schedule loads, defines `DiscoveryWorker` daily, and that every worker returns early when `CASE_FEED_ENABLED` is not `true`.
- [ ] Run. Expect failures.
- [ ] Add the `courtlistener` and `case_feed` queues to `sidekiq.yml`; the single `worker` Procfile process runs them and the Redis throttle enforces the CourtListener limit. Load `schedule.yml` through `sidekiq-cron` in the initializer without disturbing the existing Redis config. Add `rake case_feed:run_once` that runs discovery for one keyword, and `rake case_feed:usage` that prints today's counters.
- [ ] Run the test. Expect pass. Commit.

### Task 9: End-to-end smoke test and first live run

**Files:**
- Create: `test/integration/case_feed_pipeline_test.rb`

- [ ] Write an integration test with WebMock stubs for CourtListener and the LLM that runs the real workers inline (`Sidekiq::Testing.inline!`): a search hit becomes `needs_review`, is approved through the controller with a category, and a `Lawsuit` exists and is returned by the existing `enabled` scope. A second pass with a low score ends `triaged_out`.
- [ ] Run the full suite with `bin/rails test`. Expect pass.
- [ ] BLOCKED until the owner supplies `COURTLISTENER_API_TOKEN`: manual run on a dev database with a real token and key, caps set in the admin to 20 score calls and 3 generation calls: `rake case_feed:run_once`, watch the Sidekiq queues, open the review screen, approve one draft, and confirm it appears in `allrise-api` at `/latest_lawsuits`. Record the counters from `rake case_feed:usage` and the cost.
- [ ] Write the owner a short summary of what the first run produced: number found, scored, passed, and the scores of anything rejected.
- [ ] Commit.

---

## After phase 1 (not in this plan)

- Phase 2: RSS discovery with feedjira, resolved to clusters through search and citation lookup, plus reject-reason feedback into the keyword list.
- Phase 3: CAP bulk import for historical cases, after the terms check in the spec.
- Phase 4: render the options in the mobile quiz. The API field exists after phase 1; this needs an `AllRise-Bare` change.
