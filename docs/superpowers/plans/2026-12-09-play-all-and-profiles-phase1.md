# Play-all and Profiles Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the verdict history store with wins/losses profile lists, and the `play_all` mode with a server-side 10-in-a-row lockout that a verified IAP can lift, plus a lockout-length experiment.

**Architecture:** Migrations are authored in `case-mgmt` (shared database). `allrise-api` gets the models and synchronous endpoints; no worker is needed (it has a `web` dyno only). `AllRise-Bare` records every verdict through a new endpoint, renders the streak, lock and profile screens, and sends client events through the existing `useTrack`. No npm package changes.

**Tech Stack:** Rails 6.1 (`case-mgmt`, Minitest) and Rails API (`allrise-api`, RSpec request specs, Kaminari, `venice`), React Native / Expo bare, Recoil, react-query 3, `react-native-iap` 12.15.7, Jest.

**Spec:** `DNA/code/dna-admin-experiments/docs/superpowers/specs/2026-12-09-play-all-and-profiles-design.md` (its Owner decisions section overrides anything that differs).

## Global Constraints

- Repos touched: `~/Internal/AllRise/code/case-mgmt`, `~/Internal/AllRise/code/allrise-api`, `~/Internal/AllRise/code/AllRise-Bare`. Admin-side experiment setup is done in the Spree admin (`allrise-dna-admin`), by hand, in Task 12. `experiments-js` and `spree_experiments` are not edited.
- `allrise-api` never gets a migration. Migrate in `case-mgmt`, then copy the resulting `db/schema.rb` table blocks into `allrise-api/db/schema.rb`.
- Defaults (verbatim): `required_streak` 10, `lockout_minutes` 30, `lockout_minutes_by_variant` `{"lockout_15": 15, "lockout_30": 30, "lockout_60": 60}`. Settings cached 60 seconds.
- IAP product id: `playAllContinue` (iOS only). The experiments `play_all_cases` and `play_all_lockout` target audience `platform eq ios`.
- Events (exact names): `case_judged`, `streak_10`, `lockout_shown`, `continue_purchased`. Goals: `play_all_cases` `case_judged` 7 days; `play_all_lockout` `continue_purchased` 7 days.
- Lock enforcement returns HTTP 423. Server clock only; responses carry `server_now` and `locked_until` as ISO 8601 UTC.
- The server computes `correct` from the lawsuit's `verdict` (case-insensitive compare) and stores the snapshot as `ruling`. Never trust a client `correct`.
- Admins (`role.name == "ADMIN"`) and Gold subscribers (`product_id` in `goldYearly`, `goldMonthly`) are exempt from lockout.
- Do not run `heroku run`, restarts, scaling or releases, and never print config var values. Migrations on Heroku are run by the owner.
- Package deploy: none needed. If a step shows an npm package change is required, stop and ask the owner (the owner has an `expo-juce` package with CLI history for deploying npm packages; do not use it unprompted).
- Commit messages follow `~/.claude/GIT.md`: `[Feature]: Big thing(s), changes:` then items each written `1.`, no attribution lines.
- No secret, receipt or token is written to a fixture or a log.

## Review Focus

1. A forfeit (timeout) at streak 4: counts as a miss and locks; no row is created with `correct` true; the profile lists show it in neither tab.
2. The same `POST /verdicts` sent twice (retry after a network drop): one row, one streak step, `duplicate: true` the second time.
3. A lock that expired while the app was closed: the next `GET /play_all/state` shows unlocked with streak 0 and no stale countdown.
4. A paid purchase whose `/play_all/continue` call failed: the transaction is re-posted at launch, unlocks once, and a second re-post does not double-record.
5. A receipt for another product, a reused `transaction_id` from another user, or garbage: refused, lock unchanged, transaction not finished.
6. `lockout_variant` that is unknown or missing: the default 30 minutes apply and the request does not fail.
7. A user who is `control` or has no assignment never calls the play-all endpoints and sees no lock screen, even with a stored lock.

---

### Task 1: Migrations, models and settings form in `case-mgmt`

**Files:**
- Create: `db/migrate/<timestamp>_create_play_all_and_verdicts.rb`, `app/models/verdict.rb`, `app/models/play_all_state.rb`, `app/models/continue_purchase.rb`, `app/models/play_all_setting.rb`, `test/models/play_all_setting_test.rb`, `test/models/verdict_test.rb`
- Modify: the admin routes and a settings controller and view following how `CaseFeedSetting` is edited, if that has landed; otherwise a minimal `PlayAllSettingsController` (`edit`, `update`) under the existing admin auth.

**Interfaces:**
- Produces: tables `verdicts` (`user_id`, `lawsuit_id`, `guess`, `ruling`, `correct`, `mode`, `client_id`, `answered_at`, timestamps; unique `[user_id, lawsuit_id]` and unique `client_id`; index `[user_id, correct, answered_at, id]`), `play_all_states` (`user_id` unique, `streak` default 0, `cleared` default false, `locked_until`, `lockout_minutes`, `lockout_variant`), `continue_purchases` (`user_id`, `platform`, `product_id`, `transaction_id` unique, `verified_at`), `play_all_settings` (`required_streak` default 10, `lockout_minutes` default 30, `lockout_minutes_by_variant` jsonb with the default map). `PlayAllSetting.current` returns the singleton row, creating it with defaults.

- [ ] **Step 1: Write failing tests:** `PlayAllSetting.current` returns the same row twice with the default values; `required_streak` must be 1 to 100 and `lockout_minutes` 1 to 1440; `lockout_minutes_by_variant` values must be positive integers; `Verdict` rejects a second row for one (user, lawsuit), accepts `guess` nil with `correct` nil, and rejects `mode` outside `category`, `play_all`.
- [ ] **Step 2: Run** `bin/rails test test/models/play_all_setting_test.rb test/models/verdict_test.rb`. Expect failures.
- [ ] **Step 3: Write the migration and models** with the columns above; settings form edits the three setting fields.
- [ ] **Step 4: Run `bin/rails db:migrate` on a dev database and the tests.** Expect pass. Commit `case-mgmt`.

### Task 2: Models, settings and exemption in `allrise-api`

**Files:**
- Modify: `db/schema.rb` (copy of Task 1 tables, no migration file), `app/models/user.rb`
- Create: `app/models/verdict.rb`, `app/models/play_all_state.rb`, `app/models/continue_purchase.rb`, `app/models/play_all_setting.rb`, `spec/models/user_exempt_spec.rb`, `spec/models/play_all_setting_spec.rb`

**Interfaces:**
- Consumes: Task 1 tables.
- Produces: `PlayAllSetting.current` (memoized 60 seconds, `PlayAllSetting.reset_cache!` for tests), `PlayAllSetting#minutes_for(variant_key) -> Integer`, `User#play_all_exempt? -> Boolean`, `has_many :verdicts` and `has_one :play_all_state` on `User`.

- [ ] **Step 1: Write failing specs:** `minutes_for("lockout_15")` is 15, `minutes_for("nope")` and `minutes_for(nil)` are the default 30; `play_all_exempt?` is true for an ADMIN, for a user with a `goldMonthly` subscription row, and for `goldYearly`, and false for a user with only a `product_purchases` row.
- [ ] **Step 2: Run `bundle exec rspec spec/models`.** Expect failures.
- [ ] **Step 3: Copy the schema blocks, add the models and the user methods.** Verify `bin/rails db:schema:load` is not run against the shared database.
- [ ] **Step 4: Run the specs.** Expect pass. Commit.

### Task 3: `POST /verdicts`

**Files:**
- Create: `app/controllers/api/v1/verdicts_controller.rb`, `app/services/verdict_recorder.rb`, `spec/requests/api/v1/verdicts_create_spec.rb`
- Modify: `config/routes.rb`

**Interfaces:**
- Consumes: Task 2 models.
- Produces: `VerdictRecorder.call(user:, lawsuit_id:, guess:, client_id:, answered_at:, mode:) -> Result(verdict, duplicate)`; route `POST /api/v1/verdicts` returning 201 (or 200 with `duplicate: true`) and `{verdict: {id, correct, guess, ruling, answered_at}}`. `mode: "play_all"` handling is added in Task 5.

- [ ] **Step 1: Write failing request specs:** a FOR guess on a FOR case stores `correct: true`, `ruling: "FOR"`; an AGAINST guess stores `correct: false`; lower-case `for` still matches; `guess: null` stores `correct` nil; a second post with the same `client_id` or the same lawsuit returns the first row with `duplicate: true` and the row count stays 1; an unknown `lawsuit_id` gives 404; no token gives 401; a client-sent `correct` field is ignored.
- [ ] **Step 2: Run the spec.** Expect failures.
- [ ] **Step 3: Implement `VerdictRecorder` and the controller** (`authorize_access_request!`, strong params). Rescue `ActiveRecord::RecordNotUnique` and return the existing row.
- [ ] **Step 4: Run the spec.** Expect pass. Commit.

### Task 4: Profile lists, detail and record endpoints

**Files:**
- Create: `spec/requests/api/v1/verdicts_index_spec.rb`
- Modify: `app/controllers/api/v1/verdicts_controller.rb`, `app/controllers/api/v1/users_controller.rb` (add `record`, edit `online_users`), `config/routes.rb`

**Interfaces:**
- Produces: `GET /api/v1/verdicts?outcome=win|loss&page&per_page` returning `{verdicts: [...], meta: {page, per_page, total, next_page}}` (item shape in the spec); `GET /api/v1/verdicts/:id`; `GET /api/v1/users/:id/record -> {wins, losses}`. Declare `/users/:id/record` before `/users/:id`.

- [ ] **Step 1: Write failing specs:** `outcome=win` returns only `correct: true` and `loss` only `correct: false`, never forfeits; newest `answered_at` first, ties by `id` descending; `per_page=500` is clamped to 50; `meta.total` equals the unpaged count; another user's rows never appear; `GET /verdicts/:id` of someone else's row is 404 and the owner's includes sketches and `rulingSummary`; `GET /users/:id/record` returns counts for any authenticated user and exposes no case ids; `online_users` JSON has no `played_ids` key.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement** with Kaminari, `includes(lawsuit: :category)`, and `outcome` validated (`422` otherwise).
- [ ] **Step 4: Run the full request specs.** Expect pass. Commit.

### Task 5: Streak engine, state, deck and enforcement

**Files:**
- Create: `app/services/play_all/engine.rb`, `app/controllers/api/v1/play_all_controller.rb`, `spec/services/play_all/engine_spec.rb`, `spec/requests/api/v1/play_all_spec.rb`
- Modify: `app/services/verdict_recorder.rb`, `app/controllers/api/v1/verdicts_controller.rb`, `config/routes.rb`

**Interfaces:**
- Consumes: Task 3 `VerdictRecorder`, Task 2 `PlayAllSetting#minutes_for`, `User#play_all_exempt?`.
- Produces: `PlayAll::Engine.new(user, now: Time.current)` with `#state -> Hash`, `#locked? -> Boolean`, `#apply(correct:, lockout_variant: nil) -> Hash` (returns `{streak, cleared_now, lock}`), `#release!`. Routes `GET /api/v1/play_all/state`, `GET /api/v1/play_all/deck?count=10`. `POST /verdicts` with `mode: "play_all"` calls `apply` once per non-duplicate verdict and adds `streak`, `cleared_now`, `lock` to the response; it returns 423 with the lock hash when already locked.

- [ ] **Step 1: Write failing engine specs** (fixed `now`): right answers raise the streak to 10 and `cleared_now` is true exactly once at 10 and `cleared` becomes true; a miss at streak 9 locks until `now + 30 minutes` and stores `lockout_minutes` 30; a miss at streak 10 or more does not lock and resets the streak to 0 and `cleared` to false; a forfeit counts as a miss; `lockout_variant: "lockout_60"` locks for 60 and an unknown key for 30; an expired lock reads as unlocked with streak 0; exempt users return `exempt: true` and never lock; two quick misses do not extend an existing lock.
- [ ] **Step 2: Write failing request specs:** while locked, `POST /verdicts` (play_all) and `GET /play_all/deck` return 423 with `locked_until` and `server_now`; `mode: "category"` is never blocked; the deck excludes lawsuits the user has a verdict for, only `enabled` cases, `exhausted: true` when empty; a duplicate verdict does not move the streak.
- [ ] **Step 3: Run.** Expect failures.
- [ ] **Step 4: Implement the engine** inside a row lock (`user.play_all_state.with_lock`) so concurrent posts do not double-step. Implement the controller and the `mode` branch.
- [ ] **Step 5: Run.** Expect pass. Commit.

### Task 6: Receipt validation and `POST /play_all/continue`

**Files:**
- Create: `app/services/play_all/receipt_validator.rb`, `spec/services/play_all/receipt_validator_spec.rb`, `spec/requests/api/v1/play_all_continue_spec.rb`
- Modify: `app/controllers/api/v1/play_all_controller.rb`, `config/routes.rb`

**Interfaces:**
- Consumes: Task 5 `PlayAll::Engine#release!`, `venice` (already in the Gemfile).
- Produces: `PlayAll::ReceiptValidator.new(client: Venice::Receipt).validate(receipt:, product_id:, transaction_id:) -> :ok | :invalid | :wrong_product`; `POST /api/v1/play_all/continue` as specified, returning the state hash.

- [ ] **Step 1: Write failing specs with an injected fake Apple client (no network):** status 0 with an in-app entry for `playAllContinue` and the posted transaction id gives `:ok`; a receipt lacking that entry gives `:wrong_product`; status 21007 is retried against sandbox once; a non-zero status gives `:invalid`; the endpoint on `:ok` creates one `continue_purchases` row, clears the lock and resets the streak, and returns 200; the same user repeating the call returns 200 with no second row; another user reusing the `transaction_id` gets 409; `:invalid` and `:wrong_product` give 402 and leave the lock; a user with no active lock still gets 200 and a row.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement the validator and the endpoint.** Log only the transaction id and result. Do not store the receipt text.
- [ ] **Step 4: Run.** Expect pass. Commit. Note in the commit body that Android returns 400 `unsupported_platform` until credentials exist.

### Task 7: Verdict client, outbox and category-mode writes in the app

**Files:**
- Create: `src/utils/verdicts.ts`, `src/utils/__tests__/verdicts.test.ts`
- Modify: `src/components/Quiz/Quiz.tsx` (`answer` and `forfeit`), `App.jsx` (flush outbox at launch)

**Interfaces:**
- Produces: `postVerdict({token, lawsuitId, guess, mode, lockoutVariant?}) -> Promise<VerdictResponse>`, `flushVerdictOutbox(token) -> Promise<void>`, `type VerdictResponse = {verdict: {...}, duplicate?: boolean, streak?: number, cleared_now?: boolean, lock?: LockInfo}`, `type LockInfo = {locked: boolean, locked_until: string | null, server_now: string, lockout_minutes: number | null}`. The outbox key is `verdicts:outbox`, bounded at 200, each item carries a `client_id` (uuid) created at answer time.

- [ ] **Step 1: Write failing Jest tests (fake fetch and AsyncStorage):** a successful post sends `client_id` and no `correct`; a network failure stores the item and resolves without throwing; `flushVerdictOutbox` resends in order and removes an item on 2xx or on a 4xx other than 423 and keeps it on a network error or 5xx; the 201st item drops the oldest; a 423 response is returned to the caller, not queued.
- [ ] **Step 2: Run `npx jest src/utils/__tests__/verdicts.test.ts`.** Expect failures.
- [ ] **Step 3: Implement the util.** In `Quiz.tsx` call `postVerdict` after the existing `updateProfile` in both `answer` (guess) and `forfeit` (`null`), with `mode: "category"`; do not change the existing calls.
- [ ] **Step 4: Run the tests.** Expect pass. Commit.

### Task 8: Session-frozen variant and play-all entry

**Files:**
- Create: `src/utils/useSessionVariant.ts`, `src/utils/__tests__/useSessionVariant.test.tsx`
- Modify: `src/components/QuizBrowser/QuizBrowser.tsx`, `src/components/Categories/Categories.tsx` (drop the placeholder comment)

**Interfaces:**
- Consumes: `useExperiment(key: string): string` from `src/utils/useExperiment.ts`.
- Produces: `useSessionVariant(key: string): string` returning the variant read on the first render after assignments are known, and never changing for the life of the process (module-level cache keyed by `key`, resettable in tests with `resetSessionVariants()`).

- [ ] **Step 1: Write failing tests (model after `useExperiment.test.tsx`):** while the client has no assignment it returns `control` and does not freeze; once it returns `play_all` it keeps `play_all` even if the client later returns `control`; a `control` read after assignments loaded freezes `control` even if the client later flips to `play_all`; no exposure event is queued before assignments load.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement the hook.** A variant counts as "loaded" when `useExperiment` returns anything other than `control`, or the experiments client has `getVariant` available with a fetched assignment; use the existing client's readiness if it exposes one, otherwise freeze on the first non-control value and on `control` after the client's first `refresh` resolves.
- [ ] **Step 4: In `QuizBrowser`:** when `useSessionVariant('play_all_cases') === 'play_all'` render a single "Play" button that navigates to `Browse > Quiz` with `{title: "Cases", mode: "play_all"}`, and render neither `Categories` nor the "All N Cases" button. Control rendering is unchanged.
- [ ] **Step 5: Run the tests and the existing `useExperiment` tests.** Expect pass. Commit.

### Task 9: Quiz in play-all mode

**Files:**
- Create: `src/components/Quiz/usePlayAllDeck.ts`, `src/components/Quiz/StreakMeter.tsx`, `src/components/Quiz/__tests__/usePlayAllDeck.test.tsx`
- Modify: `src/components/Quiz/Quiz.tsx`, `src/utils/lawsuits.tsx` (add `getPlayAllDeck`, `getPlayAllState`), `src/navigation/stacks/BrowseStack.tsx` (add `PlayAllLocked`)

**Interfaces:**
- Consumes: Task 7 `postVerdict`, Task 8 route param `mode`, `useTrack()` from `src/utils/useExperiment.ts`.
- Produces: `usePlayAllDeck(token) -> {current, next(), loading, exhausted, locked, state}`; `StreakMeter({streak, required})`. In play-all mode `Quiz` calls `postVerdict` with `mode: "play_all"` and `lockoutVariant` from `useSessionVariant('play_all_lockout')` (read only here), emits `case_judged` with `{mode, correct}` after each response and `streak_10` when `cleared_now`, and on `locked` navigates to `PlayAllLocked` with the `LockInfo`.

- [ ] **Step 1: Write failing tests** for `usePlayAllDeck`: fetches 10, refills when two remain, reports `locked` on a 423 and does not retry, reports `exhausted` when the server says so; category mode does not call the deck endpoint.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement.** The `updateProfile` call stays; the play-all branch uses `usePlayAllDeck` in place of the category fetch. The end-of-deck path shows the existing `TheEnd` when exhausted.
- [ ] **Step 4: Run.** Expect pass. Commit.

### Task 10: Lock screen and IAP unlock

**Files:**
- Create: `src/components/PlayAllLocked/PlayAllLocked.tsx`, `src/components/PlayAllLocked/index.ts`, `src/components/PlayAllLocked/countdown.ts`, `src/components/PlayAllLocked/__tests__/countdown.test.ts`, `src/utils/playAllContinue.ts`, `src/utils/__tests__/playAllContinue.test.ts`
- Modify: `src/utils/credits.tsx` or a new `src/utils/continueSku.tsx` (add `continueSku`), `src/components/shared/PurchaseManager/PurchaseManager.tsx`

**Interfaces:**
- Produces: `remainingSeconds(lockedUntil: string, serverNow: string, elapsedMs: number): number` (never negative); `continueWithPurchase({token, purchase}) -> Promise<PlayAllState>` posting `{platform: "ios", product_id, transaction_id, transaction_receipt, client_id}`; `continueSku = 'playAllContinue'` (iOS).

- [ ] **Step 1: Write failing tests:** `remainingSeconds` uses `locked_until - server_now - elapsed` and not the device clock, clamps at 0; `continueWithPurchase` returns the state on 200, throws a typed error on 402 and 409, and the caller calls `finishTransaction` only after a resolved call; `PurchaseManager` re-posts an unfinished `playAllContinue` purchase and ignores other SKUs for this path.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement the screen:** countdown, "Continue now" (calls `IAP.getProducts`, shows the store price, `requestPurchase({sku: continueSku})`, then `continueWithPurchase`, then `IAP.finishTransaction({purchase, isConsumable: true})`), a "Restore" button, and an automatic return to `Quiz` when the countdown ends. Emit `lockout_shown` once per `locked_until` and `continue_purchased` on success. In `PurchaseManager`, route `playAllContinue` purchases to `continueWithPurchase`.
- [ ] **Step 4: Run the tests.** Expect pass. Commit.

### Task 11: Profile record, wins/losses lists and read-only case

**Files:**
- Create: `src/components/WinsLosses/WinsLosses.tsx`, `src/components/WinsLosses/HistoryRow.tsx`, `src/components/CaseHistoryDetail/CaseHistoryDetail.tsx`, `src/utils/history.ts`, `src/utils/__tests__/history.test.ts`, `src/components/WinsLosses/__tests__/WinsLosses.test.tsx`
- Modify: `src/components/UserProfile/UserProfile.tsx`, `src/navigation/stacks/ProfileStack.tsx`

**Interfaces:**
- Produces: `getVerdicts({token, outcome, page}) -> {verdicts, meta}`, `getVerdict({token, id})`, `getRecord({token, userId})`, `dedupeById(items)`. Screens `WinsLosses` (route params `{tab?: "win" | "loss"}`) and `CaseHistoryDetail` (`{id}`), registered in `ProfileStack`.

- [ ] **Step 1: Write failing tests:** `dedupeById` keeps the first of repeated ids in order; the screen shows the loading indicator on first load, the exact empty copy from the spec for each tab, the error text with a Retry that refetches, a footer Retry row when only the second page fails with the first page kept, and rows with title and date (or no date when `answered_at` is null); tapping a row navigates to `CaseHistoryDetail` with the id; the detail screen renders the guess and the ruling, a Win or Loss badge, and renders no answer buttons and calls neither `postVerdict` nor `updateProfile`.
- [ ] **Step 2: Run.** Expect failures.
- [ ] **Step 3: Implement** with `useInfiniteQuery` (20 per page, `getNextPageParam` from `meta.next_page`). The `UserProfile` record row shows counts from `getVerdicts(...).meta.total` per outcome and navigates to `WinsLosses` with the tapped tab.
- [ ] **Step 4: Run.** Expect pass. Commit.

### Task 12: Admin configuration, docs and rollout checklist

**Files:**
- Modify: `AllRise-Bare/CLAUDE.md` (Monetization section: add `playAllContinue`; Navigation: new screens), `allrise-api/CLAUDE.md` (new endpoints, the new tables are owned by `case-mgmt`)
- Create: `docs/play-all-rollout.md` in `allrise-api`

- [ ] **Step 1: Write the rollout checklist in `docs/play-all-rollout.md`:** migration order (`case-mgmt`, then `allrise-api`, then app); create `playAllContinue` in App Store Connect; in the Spree admin create `play_all_cases` (`control`, `play_all`, 50/50, surface app, audience `platform eq ios`, goal `case_judged`, window 7 days) and `play_all_lockout` (`lockout_15`, `lockout_30`, `lockout_60`, equal weights, surface app, audience `platform eq ios`, goal `continue_purchased`, window 7 days); edit lockout minutes and `required_streak` in the case-mgmt settings form; a TestFlight sandbox run of a lock and a purchase; how to read results.
- [ ] **Step 2: Update both CLAUDE.md files** with the facts above.
- [ ] **Step 3: Verify** by following the checklist against a staging or dev database (a sandbox purchase needs the owner's product). Record anything that could not be run. Commit in each repo that changed.

---

## Amendments (owner additions, 2026-12-09; see the spec Addendum)

- **Task 1 and 2:** migration also adds `play_all_settings.pass_rule` (default `streak`), `batch_size` (10), `batch_threshold` (6), `rule_by_variant` (jsonb, defaults `rule_streak`, `rule_ratio`, `rule_either`), and `play_all_states.batch_judged`, `batch_correct` (default 0). Validation: mode in the three values, N 1 to 100, X 0 to N-1, variant overrides validated the same way. `PlayAllSetting#rule_for(variant_key)` returns the effective rule. The settings form edits all of them.
- **Task 5:** `PlayAll::Engine#apply(correct:, lockout_variant: nil, rule_variant: nil)` implements `streak`, `ratio` and `either`; the response adds `batch_passed_now` and `rule`/`batch` in the state. `POST /verdicts` and `GET /play_all/state` accept `rule_variant`. Specs cover each mode, early pass, early fail, forfeit, variant override and unknown keys.
- **Task 9:** the meter shows streak or batch progress from the server's `rule`; `useSessionVariant('play_all_rule')` is read only in play-all; `batch_passed` is emitted.
- **Task 12:** the rollout checklist adds the `play_all_rule` experiment and the Android service-account README section.

### Task 13: Packs on the profile

**Files:** `src/components/PackList/PackList.tsx`, `src/utils/ownedPacks.ts` and tests; modify `UserProfile.tsx`, `PlayAllLocked.tsx` ("Play your packs"), navigation.
- [ ] Failing tests: `ownedPacks(purchases, categories)` lists only owned `category_*` purchases, de-duplicated, mapped to categories; tapping a pack opens `Quiz` in `category` mode; the locked screen shows the button.
- [ ] Implement; request spec in the API that a locked user can still post `category` verdicts (already true; keep it covered).

### Task 14: Android validation documentation

- [ ] README section in `allrise-api`: Google Play Developer API service-account setup, the config var names, and that Android stays 400 until enabled. No code, no credential.
