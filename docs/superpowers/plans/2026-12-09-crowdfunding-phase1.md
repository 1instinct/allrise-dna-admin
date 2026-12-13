# Crowdfunding Phase 1 Implementation Plan

> Status: built. Gem `1instinct/spree_crowdfunding` (main), install PR 1instinct/dna-admin#168. Deviations are recorded as Rulings 19 to 25 in the spec: decorators live in `lib/spree_crowdfunding/decorators` under `SpreeCrowdfunding::Decorators`; the cart rules also wrap `Order#next`; tiers lock after launch.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A domain-neutral `spree_crowdfunding` gem (campaigns, reward tiers as variants, pledges as orders, finalizer, public progress API, admin), installed in allrise-dna-admin with a draft card box campaign seed.

**Architecture:** A Spree engine. Tiers are ordinary variants flagged `crowdfunding_reward`; a pledge is a completed Spree order recorded by `PledgeRecorder`. Payments are captured immediately and, if the goal is missed, `Finalizer` refunds amount minus Stripe fees (configurable per campaign). Public JSON:API endpoints under `/api/v2/storefront/crowdfunding`.

**Tech Stack:** Rails 6.1 / Spree 4.2.5 (`1instinct/spree` `instinct-dna`), spree_gateway 3.9 (Stripe), RSpec, Active Storage.

**Spec:** `docs/superpowers/specs/2026-12-09-crowdfunding-design.md`

## Global Constraints

- The gem contains no AllRise, card, or legal wording (grep check in Task 1 and Task 8).
- Money is decimal plus currency; progress counts order `item_total` only.
- A pledge is counted only after its payment is captured, and only once (unique `order_id`).
- No parallel cart, checkout or payment path.
- Ruby 2.7, Rails 6.1, classic autoloader in hosts; follow the `spree_experiments` engine layout (see `~/Internal/DNA/code/spree_experiments`).
- Do not assume or choose a scheduler: finalizing is an idempotent service, an admin action, and `rake crowdfunding:finalize_due`; never finalize on a public read.
- Goal, deadline, fees and terms are campaign data, never constants. Default fine print is a placeholder flagged for legal review.
- Tiers are flagged ordinary variants (Ruling 15); non-flagged checkout must be unaffected.
- Commit format from `~/.claude/GIT.md`; no attribution lines. Admin installs go on feature branches in worktrees; never push shared branches.

## Review Focus

- Two backers take the last unit of a capped tier at once: one gets a stock error, no negative stock. Task 3.
- Cart mixes two campaigns, or a campaign tier with an ordinary product: 422, order unchanged. A non-flagged variant checks out unaffected. Task 3.
- Refund equals charge minus fee, never negative, never doubled by order cancel. Task 6.
- API shows fee rule, `terms_url`, `fine_print`. Task 5.
- Campaign not live, not yet started, or past `ends_at`: tier cannot be added or checked out. Task 3.
- Order completed twice or the recorder run twice (retry): one pledge, counters once. Task 4.
- Capture fails at completion: pledge `payment_failed`, order canceled, not counted. Task 4.
- Finalizer run twice or from two processes: refunds once, `finalized_at` set once. Task 6.
- Goal exactly met: `funded` (`>=`). Task 6.
- Deadline passes with zero pledges: `failed`, no errors. Task 6.

---

### Task 1: Scaffold the gem

**Files:**
- Create: `~/Internal/DNA/code/spree_crowdfunding/` (gemspec, `lib/spree_crowdfunding.rb`, `lib/spree_crowdfunding/{engine,version,ability}.rb`, `Gemfile`, `README.md`, `.rspec`, `spec/spec_helper.rb`, `spec/lib/engine_spec.rb`); private repo `1instinct/spree_crowdfunding` via `gh repo create`.

**Interfaces:**
- Produces: `SpreeCrowdfunding::Engine`; gemspec deps `spree_core`, `spree_api`, `spree_backend` `~> 4.2`, `deface ~> 1.5`.

- [ ] **Step 1:** Mirror the `spree_experiments` scaffold including the dummy app (`rake test_app`) and the Gemfile pins it uses (json < 2.7, concurrent-ruby < 1.3.5, redis ~> 4.0). Write `engine_spec.rb` asserting the engine loads and `Spree::Order` is defined.
- [ ] **Step 2:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 3:** Run `grep -rniE "allrise|card box|legal|lawsuit" . --exclude-dir=dummy`. Expected: no output.
- [ ] **Step 4:** Commit, create the private repo, push `main`.

### Task 2: Models and campaign lifecycle

**Files:**
- Create: `db/migrate/*_create_spree_crowdfunding.rb` (including `crowdfunding_reward` and `crowdfunding_campaign_id` on `spree_variants`), `app/models/spree/{campaign,reward_tier,pledge}.rb`, `spec/models/**`, `spec/factories/**`.

**Interfaces:**
- Consumes: `Spree::Product`, `Spree::Variant`, `Spree::Order`.
- Produces: `Spree::Campaign` (fields per the spec including `fee_percent`, `fee_fixed`, `terms_url`, `fine_print`, no `product_id`; `#fee_for(amount)`, `#refund_for(amount)`, `#refund_rule_text`; `#launch!`, `#cancel!`, `#live?`, `#open?` (live and within `starts_at..ends_at`), `#percent_funded -> Integer`, `#seconds_left -> Integer`, `#recount!`), `Spree::RewardTier` (`#price`, `#claimed`, `#remaining -> Integer | nil`, `#sold_out?`), `Spree::Pledge` (statuses `pledged collected refunded canceled payment_failed`).

- [ ] **Step 1:** Write failing specs: slug unique and URL-safe; `goal_amount` > 0; `ends_at` after `starts_at`; `launch!` fails without tiers, without a future `ends_at`, or from a non-draft status; a tier flags its variant and unflags on destroy, and a variant is in at most one tier; `launch!` also needs an http(s) `terms_url`; fee settings and currency are locked once live; `refund_for` is charge minus (pct + fixed), rounded, never negative; `percent_funded` is an integer that exceeds 100 when overfunded; `seconds_left` never negative; `recount!` rebuilds counters from `pledged` and `collected` pledges only.
- [ ] **Step 2:** Implement the migration (indexes on `slug`, `status, ends_at`, unique `reward_tiers.variant_id`, unique `pledges.order_id`) and the models.
- [ ] **Step 3:** Run `bundle exec rspec spec/models`. Expected: passes.
- [ ] **Step 4:** Commit.

### Task 3: Tier availability and the cart guard

**Files:**
- Create: `app/models/spree/line_item_decorator.rb` (module `SpreeCrowdfunding::LineItemDecorator`, prepended), `app/models/spree/reward_tier_stock.rb` (service `SpreeCrowdfunding::TierStock.sync(tier)`), `spec/models/line_item_decorator_spec.rb`, `spec/services/tier_stock_spec.rb`.

**Interfaces:**
- Consumes: Task 2 models.
- Produces: `SpreeCrowdfunding::TierStock.sync(tier) -> void` sets the variant's stock item to `limit` (non-backorderable) or backorderable when `limit` is nil. `LineItem` validation adding an error `:base` with a message when the rules below fail.

- [ ] **Step 1:** Write failing specs: a line item for a tier variant is invalid when the campaign is draft, not started, past `ends_at`, or finalized; invalid when the order has a line for another campaign or an ordinary product; valid for a live campaign's tiers; with `limit: 1`, a second order for the last unit fails with Spree's stock error and `count_on_hand` never goes negative; a non-flagged variant checks out and can sit in an order with other non-flagged variants exactly as before (explicit spec); a sold-out tier is invalid to add.
- [ ] **Step 2:** Run `bundle exec rspec spec/models/line_item_decorator_spec.rb`. Expected: FAIL.
- [ ] **Step 3:** Implement the decorator and `TierStock.sync` (called from `RewardTier` `after_save`); hook the decorator in the engine `activate` as `spree_experiments` does.
- [ ] **Step 4:** Run the specs. Expected: passes.
- [ ] **Step 5:** Commit.

### Task 4: Recording pledges and holding shipments

**Files:**
- Create: `app/services/spree_crowdfunding/pledge_recorder.rb`, `app/models/spree/order_decorator.rb`, `app/models/spree/shipment_decorator.rb`, `spec/services/pledge_recorder_spec.rb`, `spec/models/shipment_decorator_spec.rb`.

**Interfaces:**
- Consumes: `Spree::Campaign#recount!`, Task 3 rules.
- Produces: `SpreeCrowdfunding::PledgeRecorder.call(order) -> Spree::Pledge | nil` (nil when the order has no tier lines). Order decorator calls it `after_transition to: :complete` and cancels the pledge on order cancel. Shipment is held `pending` while its order's pledge campaign is `live`.

- [ ] **Step 1:** Write failing specs: completing a tier order creates one pledge with `amount == order.item_total`, captures a pending payment even when the method's `auto_capture` is false, and increments counters under a campaign row lock; calling the recorder twice yields one pledge and unchanged counters; a capture failure (gateway stub raising) gives `payment_failed`, a canceled order, restocked inventory, and no counter change; order cancel marks the pledge `canceled` and decrements counters; shipments of a pledge order are not `ready` while the campaign is `live` and can become `ready` after `funded`; non-campaign orders are untouched.
- [ ] **Step 2:** Run `bundle exec rspec spec/services/pledge_recorder_spec.rb`. Expected: FAIL.
- [ ] **Step 3:** Implement. Verify against the host Spree fork how a shipment's `determine_state` can be held (and note the exact hook used in the spec).
- [ ] **Step 4:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 5:** Commit.

### Task 5: Public progress API

**Files:**
- Create: `app/controllers/spree/api/v2/storefront/crowdfunding/campaigns_controller.rb`, `app/serializers/spree/v2/storefront/campaign_serializer.rb`, `config/routes.rb`, `spec/requests/api/v2/campaigns_spec.rb`.

**Interfaces:**
- Consumes: `Campaign`, `RewardTier`, none (the read path never finalizes).
- Produces: `GET /api/v2/storefront/crowdfunding/campaigns` (live and funded) and `GET .../campaigns/:slug` with the exact fields in the spec, including `terms_url`, `fine_print` (containing the refund-minus-fees rule) and `fees`; 404 for draft, canceled, or unknown slugs; `Cache-Control: public, max-age=15`.

- [ ] **Step 1:** Write failing request specs: field list and types match the spec exactly; `percent_funded` is 150 when pledged is 1.5x goal; tier `remaining` and `sold_out` track stock; no email, name, order id or pledge data anywhere in the body; draft and canceled campaigns give 404; no auth header is required; a live campaign that has not started yet still returns, with `starts_at` set so the client can show "starts soon".
- [ ] **Step 2:** Run `bundle exec rspec spec/requests`. Expected: FAIL.
- [ ] **Step 3:** Implement controller, serializer and routes.
- [ ] **Step 4:** Run the specs. Expected: passes.
- [ ] **Step 5:** Commit.

### Task 6: Finalizer and rake task

**Files:**
- Create: `app/services/spree_crowdfunding/finalizer.rb`, `lib/tasks/crowdfunding.rake`, `spec/services/finalizer_spec.rb`.

**Interfaces:**
- Consumes: `Campaign`, `Pledge`.
- Produces: `SpreeCrowdfunding::Finalizer.call(campaign, force: false) -> Symbol` (`:funded`, `:failed`, `:not_due`, `:already_final`); task `crowdfunding:finalize_due` (all live campaigns with `ends_at <= now`).

- [ ] **Step 1:** Write failing specs: pledged >= goal gives `funded`, pledges `collected`, no refunds; below goal on `all_or_nothing` gives `failed`, every pledged order refunded charge minus fee (a partial refund through the gateway stub, never a second full refund on cancel) and canceled, stock restored, pledges `refunded`; `keep_it_all` below goal gives `funded` with no refunds; zero pledges gives `failed` cleanly; a second call returns `:already_final` and refunds nothing more (campaign row lock plus `finalized_at` check); one failed refund does not stop the others and is logged with the pledge id, leaving that pledge `pledged` for a retry; admin `cancel!` uses the failed path.
- [ ] **Step 2:** Run `bundle exec rspec spec/services/finalizer_spec.rb`. Expected: FAIL.
- [ ] **Step 3:** Implement `Finalizer` and the rake task; the host schedules it (README gives the command only).
- [ ] **Step 4:** Run `bundle exec rspec`. Expected: passes.
- [ ] **Step 5:** Commit.

### Task 7: Admin

**Files:**
- Create: `app/controllers/spree/admin/campaigns_controller.rb`, views (`index`, `new`, `edit`, `_form`, `show`), `app/overrides/add_crowdfunding_menu.rb`, extend `lib/spree_crowdfunding/ability.rb`, admin routes, `spec/controllers/spree/admin/campaigns_controller_spec.rb`.

**Interfaces:**
- Consumes: `Campaign#launch!`, `#cancel!`, `Finalizer.call`.
- Produces: admin routes `resources :campaigns` with member `post :launch`, `post :cancel`, `post :finalize`; show page pledge list and `GET /admin/campaigns/:id/pledges.csv` (order number, email, amount, status, ship-to name and address).

- [ ] **Step 1:** Write failing controller specs: create with nested tiers creates ordinary products or links existing variants, flags them and sets stock; goal, currency, deadline, fees, `terms_url` and `fine_print` save from the form and fee fields are rejected once live; launch from draft works and fails with a flash when invalid; tier edits (price, limit) are blocked once live; cancel and finalize call the services; CSV lists only `pledged` and `collected` pledges; users without `Spree::Campaign` permission get redirected.
- [ ] **Step 2:** Run `bundle exec rspec spec/controllers`. Expected: FAIL.
- [ ] **Step 3:** Implement, mirroring `Spree::Admin::ExperimentsController` and its Deface menu override.
- [ ] **Step 4:** Run `bundle exec rspec`. Expected: passes. Then render the index and edit pages in the dummy app and check them.
- [ ] **Step 5:** Commit and push the gem.

### Task 8: Install in allrise-dna-admin and seed

**Files:**
- Modify: `Gemfile` and `Gemfile.lock` (`gem 'spree_crowdfunding', github: '1instinct/spree_crowdfunding', branch: 'main'`, locked at the pushed SHA), `db/migrate/` (copied migration), `lib/tasks/allrise.rake` or the existing seed task file (`allrise:seed_campaign`).

**Interfaces:**
- Consumes: the published gem.
- Produces: a draft campaign with three placeholder tiers on ordinary products.

- [ ] **Step 1:** In the `experiments-install` worktree, add the gem line, `bundle install`, copy the migration with the host's convention, run `bin/rails db:migrate`.
- [ ] **Step 2:** Add `allrise:seed_campaign` (idempotent by slug `card-box`; status `draft`; placeholder names, prices, goal and `terms_url` clearly marked PLACEHOLDER).
- [ ] **Step 3:** Run the task twice. Expected: one campaign, three tiers, no duplicates.
- [ ] **Step 4 (if the app can boot locally):** Start the app, open `/admin/campaigns` and `GET /api/v2/storefront/crowdfunding/campaigns/card-box`. Expected: admin page renders; API returns 404 while draft, 200 after Launch.
- [ ] **Step 5:** Run `grep -rniE "allrise|card box" ~/Internal/DNA/code/spree_crowdfunding --exclude-dir=dummy`. Expected: no output. Commit the host changes (worktree branch `crowdfunding-install` off `upstream/questionnaires-install`, pushed to `upstream` only, PR against `questionnaires-install`).

## Phase 2 (separate plan, not written)

`allrise-frontend`: `useCampaign` hook, `CampaignProgress`, `TierList`, campaign page, cart error display, thank-you tie-in. Needs the owner's real campaign copy and tiers first.
