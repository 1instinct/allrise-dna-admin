# Play-all Mode and Wins/Losses Profiles: Design

Status: decided. The owner delegated the decisions and then answered the main ones (see Owner decisions). Everything else is a Ruling. The few calls only the owner can make are under Left to the owner. Nothing here is product code. Date: 2026-12-09.

One design covers two features because they share one new table of per-user verdict history. Feature A (play-all) needs a server-side record of each answer to run streaks and lockouts. Feature B (profiles) needs the same record to list wins and losses. The table is built once, first.

## Owner decisions (2026-12-09, these override anything below that differs)

1. "10 right" means 10 correct in a row.
2. The lockout length is an admin-tunable setting and is itself testable as an experiment, using the existing experiments gem.
3. Lockout state is server-side and per user, and survives reinstall.
4. Paying to continue is an in-app purchase (IAP), not credits. The server validates the receipt and unlocks.
5. The experiment events and the goal event and window are my call (Rulings 8 and 9).
6. Neither `allrise-api` nor the admin stores judged-case history. A verdict history store, its write path from the app and the profile lists on top of it are added. No backfill of past verdicts is possible.

## Intent and why

**A. Play-all.** The `play_all_cases` experiment (Phase 1 of the experimentation design) has a `play_all` variant. In it the user skips category selection and plays every case together. At 10 right in a row they are through and keep playing. A wrong answer or timeout before that blocks them for a while; they can wait or pay by IAP to continue.

**B. Profiles.** A profile shows how often the user's verdict matched the real ruling (wins) and how often not (losses); each number opens a list of those cases, and a case reopens read-only.

## Findings (what exists today)

- **No per-answer history exists.** `users` holds counters (`win_count`, `lose_count`, `forfeit_count`, `play_count`, `accuracy_rate`, `wisdom_score`, `high_score`) and four integer arrays (`played_ids`, `correct_ids`, `incorrect_ids`, `forfeit_ids`). No table records a verdict, a guess, a time or an order. Schema is authored in `case-mgmt/db/schema.rb`; `allrise-api` shares the database and its CLAUDE.md forbids migrations there.
- **The write path is unreliable.** `Quiz.tsx` `answer` calls `POST /api/v1/profile` with the stored user object spread plus `played_ids: [id]`. `UsersController#update` derives wins and losses from `correct_ids`, `incorrect_ids` and `forfeit_ids` in the request, which the quiz never sets as per-case deltas. I could not establish from code that the arrays are right in production and did not query it. This is why they are not used for any backfill (Ruling 6).
- **The client judges.** `Quiz.tsx` compares `currentCase.verdict` with the guess. The lawsuit API already returns `verdict`.
- **IAP setup.** `AllRise-Bare` uses `react-native-iap` 12.15.7 only (no RevenueCat, no `expo-iap`). SKUs: iOS subscription `com.allrise.YouJudge.subscription.gold`, packs `category_*`, consumable `caseCredits`; the Android `caseCredits` SKU is a placeholder (`SKU_1`). `PurchaseManager` listens for purchases and posts them to `POST /purchase_product` or `/purchase_subscription`, which store the row **without validating the receipt** (`product_purchases.verification_status` exists and is unused). `POST /validate_receipt` calls Apple through the `venice` gem (iOS only), returns the result and stores nothing. No Google Play validation exists. `allrise-api`'s CLAUDE.md says the Apple certificates in its env are expired; the production config var list has no `APPLE_*` or Google credential names at all. Consequence: server-side validation is new work, and Android cannot be validated yet.
- **Credits are not a balance.** `caseCredits` quantities only enlarge the deck. Not used here (decision 4).
- **Gold detection is partly wrong.** `hasPurchasedGold` passes `"goldYearly" || "goldMonthly"`, which is `"goldYearly"`, so monthly subscribers read as non-gold on the client.
- **Deployment (read-only look at Heroku).** `allrise-api-prod` has one `web` dyno, a Redis add-on (JWT sessions) and the shared Postgres; no worker. `allrise-admin-prod` (case-mgmt) has `web` and a Sidekiq `worker`, and its own Redis. Only config var names were listed. Everything here is synchronous request code in `allrise-api`; no job is needed. Migrations go through `case-mgmt` first.
- **Experiments gem.** `spree_experiment_variants` has a key and a weight, no parameters. Audiences can target `platform`. `useExperiment` records exposure; `getVariant` returns `control` and records nothing until assignments have loaded. Phase 1 events are client-sent.
- **Privacy.** `GET /online_users` returns other users' `played_ids`; the app does not call it.
- **Navigation.** Tabs: Home, Leaderboard, Browse, Shop, Profile, each a stack. `QuizBrowser` (Browse root) renders `Categories` plus an "All N Cases" button. `UserProfile` is the Profile root. `Quiz` already opens one case via `route.params.id`.

## Goals

1. In `play_all`, one stream of all cases with a streak meter and a lockout that cannot be dodged by reinstalling or clearing storage.
2. Lockout length and the streak target are admin-tunable, and lockout length can be A/B tested without a release.
3. Paying unlocks only after the server has verified the receipt, once per transaction.
4. Every judged case is recorded on the server with who, which case, guess, real ruling, correct or not, and when.
5. A user can open any win or loss from their profile and read the case read-only.

## Non-goals

- Android purchases (no validation credentials exist; see Rulings 4 and 11).
- Server-sent experiment events; Phase 1 events stay client-sent.
- Other users' win/loss lists (counts only).
- Rebuilding the legacy counters or fixing `UsersController#update`.
- Any backfill of past verdicts.
- Replaying a judged case.

## Anti-goals

- A lockout stored only on the device, or a payment honored without a verified receipt.
- The profile lists disagreeing with the numbers shown above them.
- Changing what control users see or can do.
- Older app versions crashing or double-counting.

## Approaches considered

**History and lock state**
- **A1. New tables in the shared database, written by a new endpoint (chosen).** Survives reinstall; the server decides correctness. Needs migrations in `case-mgmt` plus models in `allrise-api`.
- **A2. Extend the arrays on `users`.** No time, no guess, no order, and the write path is unreliable. Rejected.
- **A3. Device storage.** Fails the reinstall rule. Rejected.

**Where the app writes verdicts**
- **B1. A new `POST /verdicts` alongside the existing profile update (chosen).** Old versions keep working. Trade-off: counters and history differ, and old versions write no history.
- **B2. Replace `updateProfile`.** Breaks old versions. Rejected for now.

**Testing lockout length**
- **C1. A second experiment `play_all_lockout` whose variant keys name the length, mapped to minutes in the admin setting (chosen).** No change to the gem or `experiments-js`, so no package deploy.
- **C2. Add a `params` JSON column to experiment variants** in `spree_experiments` and return it in assignments. The cleaner long-term shape, but it is a gem and client change and a package deploy. Deferred; see Package deploy note.
- **C3. One experiment with a variant per (mode x length) combination.** Multiplies variants and muddles the `play_all_cases` read. Rejected.

**How a payment unlocks**
- **D1. A new consumable SKU `playAllContinue`, verified on the server (chosen).** Uses the existing `react-native-iap` flow.
- **D2. Reuse `caseCredits`.** Credits are quantity-based and unvalidated, and the owner asked for IAP not credits. Rejected.

## Design: Feature A, play-all

### Streak, run and lockout

A *run* is a streak counter that starts at 0. A right answer adds 1. A wrong answer or a timeout (forfeit) ends the run:
- if the run had not reached `required_streak` (default 10), the user is **locked** for `lockout_minutes`;
- if it had reached it, the user was "through": no lock, the counter resets to 0 and the next run begins. A new run again needs 10 in a row before its first miss.

Reaching `required_streak` emits `streak_10` once per run and sets `cleared` on the run; play continues. An expired lock lets the next run start at 0. Expected effect, stated plainly: with ordinary accuracy most users will be locked at their first miss, so this mode is a hard wall. `required_streak` is a setting precisely so the owner can soften it.

### State

One row per user, `play_all_states`: `streak`, `cleared`, `locked_until`, `lockout_minutes` (the length applied), `lockout_variant`, `updated_at`. The server clock is the only clock; every response carries `server_now`, and the client counts down by `locked_until - server_now`. Reinstalling, clearing storage or moving devices returns the same row. A brand-new account is not locked, which is accepted. Admins and Gold subscribers (`goldYearly` or `goldMonthly`, checked on the server) are exempt and their state is not tracked.

Enforcement: `POST /verdicts` with `mode: play_all` and `GET /play_all/deck` return `423 Locked` while `locked_until` is in the future. In `play_all` the app has no other route to cases (see UI). Other case endpoints stay open, because the lockout is a product mechanic, not a security boundary.

### Endpoints (`/api/v1`, bearer token)

- `GET /play_all/state` returns `{streak, required_streak, cleared, lock: {locked, locked_until, server_now, lockout_minutes}, exempt, product_id}`.
- `GET /play_all/deck?count=10` returns up to `count` enabled lawsuits (with sketches, narrations, category) the user has no verdict for, in random order, and `exhausted: true` when none remain. `423` while locked.
- `POST /verdicts` body `{lawsuit_id, guess: "FOR"|"AGAINST"|null, client_id, mode: "category"|"play_all", answered_at, lockout_variant?}`. `guess: null` is a forfeit. The server snapshots the real ruling from the lawsuit and computes `correct`. Idempotent on `(user_id, lawsuit_id)`: a repeat returns the first verdict with `duplicate: true` and changes no state. In `play_all` mode the response adds `streak`, `cleared_now` (this answer reached the target) and `lock`. `lockout_variant` is the variant key of the `play_all_lockout` experiment as the client holds it; the server accepts only keys present in `lockout_minutes_by_variant` and otherwise applies the default length.
- `POST /play_all/continue` body `{platform: "ios", product_id: "playAllContinue", transaction_id, transaction_receipt, client_id}` verifies the receipt (below), records a `continue_purchases` row, clears the lock, resets the streak to 0 and returns the new state. `402` if the receipt is invalid or for the wrong product, `409` if the `transaction_id` was already used by a different user, and a repeat by the same user returns the current state without a second record. It does not require an active lock, because a purchase made just as a lock expired must still be honored.

### Receipt validation and unlock (iOS)

The server calls Apple (the `venice` gem already in the API) with the receipt, requires status 0, and requires the receipt's in-app list to contain `playAllContinue` with the posted `transaction_id`. `transaction_id` is unique across `continue_purchases`. The app calls `finishTransaction` only after the server returns success. If the call fails after the user has paid, the transaction stays unfinished in the store queue; `PurchaseManager`'s listener re-posts unfinished `playAllContinue` purchases to `/play_all/continue` at launch, and idempotency makes that safe. Sandbox receipts are accepted by Apple's production endpoint falling back to sandbox (status 21007), which Venice supports with the sandbox flag, so TestFlight and review builds work.

Android: no credentials exist and the SKU is a placeholder. Both experiments are targeted at an audience `platform eq ios`, so Android users never enter `play_all` and are never exposed. Adding Android later means a Google Play Developer API service account and a validator behind the same endpoint.

### Lockout length as an experiment

`play_all_settings` (one row, edited in the case-mgmt admin like `CaseFeedSetting`) holds `required_streak`, `lockout_minutes` (default 30) and `lockout_minutes_by_variant` (a JSON map, default `{"lockout_15": 15, "lockout_30": 30, "lockout_60": 60}`). In the Spree admin an experiment `play_all_lockout` is created with variants `lockout_15`, `lockout_30`, `lockout_60` (equal weights), surface `app`, audience `platform eq ios`, goal `continue_purchased`, window 7 days. The app reads this variant only after it has decided it is in `play_all`, so control users are never exposed to it; their silent assignment row is ignored when analysing. It sends the variant key on each play-all `POST /verdicts`. The server maps the key to minutes through the setting; unknown or missing keys get `lockout_minutes`. A user can only pick among the lengths the admin allowed, which is accepted for an experiment. The applied length is stored on the state row so the result is auditable. Changing the length of an experiment variant is a settings edit, not a release.

### Events and the experiment goal

Client-sent through `useTrack`.
- `case_judged` after each verdict response, properties `{mode, correct}`.
- `streak_10` when a response says `cleared_now`.
- `lockout_shown` once per lock (keyed by `locked_until`), property `{lockout_minutes}`.
- `continue_purchased` after `POST /play_all/continue` succeeds, property `{lockout_minutes}`.

Experiment `play_all_cases` (variants `control`, `play_all`, 50/50, surface `app`, audience `platform eq ios`): `goal_event` `case_judged`, `goal_window_days` 7, per the Phase 1 primary metric. Experiment `play_all_lockout`: `goal_event` `continue_purchased`, `goal_window_days` 7.

### Users assigned `play_all` mid-session

The effective variant is frozen for the app process. `useSessionVariant(key)` reads `useExperiment` once, after assignments have loaded, and ignores later changes until the next cold start. A user who opened the app as `control` and is moved to `play_all` by a foreground refresh keeps the control UI until restart. Exposure is not recorded before assignments load, so a pre-load `control` read is not an exposure. A user already locked who then ends up in `control` (experiment ended or reassigned) is no longer shown the lock, because control never calls the play-all endpoints. A user mid-case finishes that case in the old mode. A paid-but-unfinished purchase is still re-posted at launch regardless of variant.

### UI

In `play_all`, `QuizBrowser` hides the category grid and the "All N Cases" button and shows one button, "Play", opening `Quiz` with `{mode: "play_all"}`. In that mode `Quiz` pulls its deck from `/play_all/deck` in batches of 10, posts every answer, shows a streak meter ("7 / 10"), and on a `423` or a locking response goes to `PlayAllLocked` (countdown, a "Continue now" button that starts the IAP for `playAllContinue` with the localized price from the store, and a note "Back in 29:41"). Restoring a purchase is available from that screen.

## Design: Feature B, wins/losses profiles

### Where it lives and the data

In `allrise-api` (models and endpoints) with the migration authored in `case-mgmt`, because that is where schema is owned. `verdicts`: `id`, `user_id`, `lawsuit_id`, `guess` (`FOR`/`AGAINST`, nullable for forfeit), `ruling` (the lawsuit's real `verdict` at that moment, so later edits to a case do not rewrite history), `correct` (boolean, null for forfeit), `mode` (`category` or `play_all`), `client_id`, `answered_at`, `created_at`. Unique index on `(user_id, lawsuit_id)` and on `client_id`; index on `(user_id, correct, answered_at, id)`. The first verdict for a case is the record.

### Write path from the app

The quiz posts `POST /verdicts` after each answer or timeout, in both modes, in addition to the unchanged `updateProfile` call. A small persisted queue (bounded at 200) holds unsent posts and resends them at launch and after the next answer; `client_id` makes resends safe.

### API

- `GET /verdicts?outcome=win|loss&page=1&per_page=20` returns `{verdicts: [{id, correct, guess, ruling, answered_at, lawsuit: {id, title, year, court, category_name}}], meta: {page, per_page, total, next_page}}`. `win` means `correct = true`, `loss` means `correct = false`. Newest first by `answered_at`, then `id`. `per_page` capped at 50. Only the current user's rows.
- `GET /verdicts/:id` returns the verdict and the full lawsuit (sketches, narrations, summaries), owner only (`404` otherwise).
- `GET /users/:id/record` returns `{wins, losses}` for any authenticated user.
- `online_users` stops returning `played_ids`.

### Backfill

None is possible. No past verdict has a time or a guess, and the only trace (the id arrays on `users`) is untimed, outcome-only and from an unreliable write path. History starts at the release that ships the write path. Users on old app versions write no history until they update. For users with play before the release, the profile shows only recorded wins and losses; the legacy "High Score" line is left as is, and the empty state explains that the record begins now.

### App

```
Profile tab -> UserProfile        Record  [ 41 Wins ] [ 17 Losses ]
                  |  tap a number
                  v
              WinsLosses          [ Wins | Losses ]   segmented control
                  |  tap a row     row: title, court, year, date
                  v
              CaseHistoryDetail   read-only case, your verdict, the real ruling
```

`UserProfile` gains a record row loaded from `GET /verdicts` (`meta.total` for each tab), so the numbers match the lists. `WinsLosses` and `CaseHistoryDetail` are added to `ProfileStack`. Lists use `useInfiniteQuery` (react-query 3), 20 per page, de-duplicated by verdict id. `CaseHistoryDetail` reuses the sketch slideshow and summary and ruling components of `Quiz` with no timer, no FOR/AGAINST buttons, no narration auto-play and no stats or verdict calls. It reads "You ruled FOR. The court ruled FOR." with a Win or Loss badge.

## Rulings (the owner delegated these)

1. **Streak semantics** are in "Streak, run and lockout": a miss before 10 locks; a miss at 10 or more resets without a lock. `required_streak` is a setting.
2. **Lockout length** defaults to 30 minutes and is the admin setting `play_all_settings.lockout_minutes`, overridable per variant through the `play_all_lockout` experiment (approach C1). Settings are cached 60 seconds in the API.
3. **State is server-side by user id** (`play_all_states`), server clock only. New accounts evade it; accepted.
4. **Payment is one consumable IAP, `playAllContinue`**, validated on the server through `venice`, one use per `transaction_id`, iOS only for now. The owner must create the product in App Store Connect (see Left to the owner).
5. **Gold and admins are exempt**, detected on the server for both gold SKUs.
6. **No backfill.** History begins at release. The id arrays are not used.
7. **The server judges.** It snapshots the ruling and computes `correct`; the client's claim is not trusted.
8. **Events** are `case_judged`, `streak_10`, `lockout_shown`, `continue_purchased`, with the properties above. Names follow the Phase 1 design.
9. **Goals.** `play_all_cases`: `case_judged`, 7 days. `play_all_lockout`: `continue_purchased`, 7 days. A fall in `case_judged` under `play_all` is expected, because the lockout is meant to reduce free plays; the owner should read it next to `continue_purchased`.
10. **`play_all` serves all enabled cases to everyone**, ignoring category pack ownership and the free-play limit, because the lockout replaces them as the monetization.
11. **Both experiments target iOS** through an audience `platform eq ios` until Android purchase validation exists.
12. **Privacy.** Own profile: counts and full lists. Other users: counts only via `GET /users/:id/record`. No other-user list exists and no opt-in in phase 1. No screen shows another user's profile yet.
13. **Pagination** is page-based (Kaminari is present) with client de-duplication.
14. **States.** Loading: the existing `SmallLoading` on first load, a footer spinner on later pages. Empty wins: "No wins yet. Your record starts with the cases you judge from now on." Empty losses: "No losses yet." Error: "Could not load your record." with Retry; a failed next page shows an inline Retry row and keeps loaded rows.
15. **Forfeit** is a miss for streaks and appears in neither list; the row is kept with `correct` null.
16. **History is additive.** `updateProfile` stays, the legacy counters are untouched, and profile counts come from `verdicts`.
17. **Mid-session assignment**: frozen per process, as above.

## Package deploy note

The plan changes no npm package. `experiments-js` is used as is and the events are plain `track` calls. If approach C2 (variant parameters) is chosen later, it means a change in `spree_experiments` and `experiments-js` and a package release and consume cycle. The owner's `expo-juce` package has CLI history for deploying npm packages and would be the tool to use for that release; it was not used or inspected for this work.

## Rollout

1. Deploy `case-mgmt` with the migrations and the settings form. Owner confirms the migration ran on `allrise-admin-prod`.
2. Deploy `allrise-api`.
3. Create the `playAllContinue` product in App Store Connect and have it approved or in sandbox.
4. Release the app (JS only; OTA is possible if the product ID is present in the bundle, a store build only if bundled with native changes).
5. In the Spree admin, create `play_all_cases` (if not yet) and `play_all_lockout` with the goals above, set to iOS, and start at a small split until the lock screen has been seen in a TestFlight run.

## Left to the owner

- Create the `playAllContinue` consumable in App Store Connect and set its price (the app shows the store price). Nothing can be tested end to end without it.
- Whether the hard wall is intended: 10 in a row means most users lock at their first miss. `required_streak` is tunable, but the starting value is the owner's call.
- Whether `play_all` ignoring pack ownership for free users (Ruling 10) is acceptable.
- Android: whether and when to add a Google Play service account for purchase validation.
- Whether to force old app versions to update so they write history.
- Who runs the migrations on the Heroku apps and in what order.

## Left to the builder

- Visual design of the streak meter, lock screen and lists, within the existing styled-components theme.
- Whether the case-detail pieces in `Quiz` are extracted or imported.
- Index tuning once real data exists.

## Addendum (owner additions, 2026-12-09)

These override anything above that differs.

### A. Pass rule: streak, ratio or either

`play_all_settings` gains `pass_rule` (`streak`, `ratio`, `either`), `batch_size` N and `batch_threshold` X, next to `required_streak` and `lockout_minutes`. All are admin-edited. A new experiment `play_all_rule` maps a variant key to overrides of any of those four (`rule_by_variant`, jsonb), so a rule is testable like the lockout length, with no gem or client package change. The app reads `play_all_rule` only inside `play_all` and sends `rule_variant` with each play-all verdict and with `GET /play_all/state`; unknown or missing keys get the settings.

Semantics, per user on the server, in the same `play_all_states` row (new columns `batch_judged`, `batch_correct`):
- `streak`: unchanged (see Streak, run and lockout).
- `ratio`: judged play-all cases form consecutive batches of N. A batch passes when more than X of its cases are correct, and fails when that has become impossible. The batch ends the moment its outcome is decided: a pass resets the batch counters and play continues with no lock; a fail locks for `lockout_minutes` and resets everything. A forfeit is a miss. No "through" state exists in this mode.
- `either`: the ratio rule decides locks. Reaching `required_streak` in a row also passes the current batch early. A single miss never locks on its own.
Validation: N 1 to 100, X 0 to N-1, mode in the three values.

### B. Packs from the profile

The Profile shows a Packs section listing the user's owned category purchases (`category_*` products); each opens that pack's cases in `category` mode. Pack play is never locked: lock enforcement applies only to `mode: play_all`, pack verdicts do not touch the streak or batch, and the lock screen offers "Play your packs". A case judged in a pack leaves the play-all deck (the deck excludes any case with a verdict).

### C. Android validation (documented, not built)

Android stays 400 `unsupported_platform` and iOS stays behind `PLAY_ALL_IAP_ENABLED`. The allrise-api README documents the Google Play Developer API service-account setup the owner needs.

### D. Sound

Silent-switch muting belongs to the sound plan. Nothing here.

### Rulings added

18. **Default rule is `streak`** (N 10, X 6 held ready). It keeps owner decision 1 as stated. For comparison at N 10, X 6 (7 or more of 10 correct): a coin-flip player passes about 17 percent of batches and a 65 percent-accuracy player about 52 percent, against about 0.1 and 1.3 percent for 10 in a row. The owner should start the `play_all_rule` experiment with `rule_streak`, `rule_ratio` and `rule_either` and read `continue_purchased` and `case_judged` per variant.
19. **Ratio batches end when decided**, so a doomed batch locks at once, matching how a streak miss locks at once.
20. **Experiment `play_all_rule`**: variants `rule_streak`, `rule_ratio`, `rule_either`, equal weights, surface app, audience `platform eq ios`, goal `continue_purchased`, 7 days. New event `batch_passed` (properties `{rule}`) alongside `streak_10`.
21. **Pack play is exempt from the lockout** (paid content is never locked). This resolves the open question about pack ownership; Ruling 10 stands for the `play_all` stream itself.
22. **Silent mode muting** is out of scope here.
