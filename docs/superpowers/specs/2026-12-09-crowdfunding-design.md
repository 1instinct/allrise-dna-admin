# Crowdfunding: Design

Status: Phase 1 built (gem 1instinct/spree_crowdfunding, install PR 1instinct/dna-admin#168), owner amendments in Rulings 12 to 24. Date: 2026-12-09.
Sibling of `2026-12-08-experimentation-design.md` and `2026-12-09-questionnaires-design.md`. Plan: `docs/superpowers/plans/2026-12-09-crowdfunding-phase1.md`.

## Intent and why

AllRise wants to presell a physical card box version of the game. A crowdfunding campaign (goal, deadline, reward tiers, live progress) merchandised on `allrise-frontend` does that on our own stack, with no Kickstarter fee or audience handoff, and lets us tie backers to the app's users later. The gem is domain-neutral so forks (Beeper and others) reuse it for their own campaigns.

## What exists today (findings)

- **Spree 4.2.5** (`1instinct/spree`, branch `instinct-dna`) with `spree_gateway ~> 3.9`. `allrise-frontend` checks out with a Stripe card token as a payment source through the Storefront API v2 SDK (`@spree/storefront-api-v2-sdk` 4.5.x, Next 13.1, react-query hooks in `hooks/`). The SDK has no custom endpoints, so new calls are plain `fetch` against `NEXT_PUBLIC_SPREE_API_URL`.
- A Spree **Order** with line items on **Variants** already carries price, stock, tax, shipping, addresses, payments, guest checkout and emails. A pledge needs all of that, so a pledge is an order. We build none of it.
- **Stock items** per variant and stock location give a hard per-tier cap for free (`backorderable: false`, `count_on_hand` = tier limit), including restock when an order is canceled.
- Gem conventions come from `spree_experiments`: engine with `isolate_namespace Spree`, routes via `Spree::Core::Engine.add_routes`, API under `/api/v2/...` extending `Spree::Api::V2::BaseController`, admin controllers and Deface menu override, `Spree::Ability` registration, RSpec dummy app, private GitHub repo, pinned by SHA in the host Gemfile.
- dna-admin has **no Sidekiq or scheduler** in its Gemfile. Deadline processing therefore cannot assume a job runner.
- Stripe authorizations expire after about 7 days. A campaign runs 30 days or more, so "authorize now, capture at the deadline" does not work with the current checkout.

## Goals

1. Admins create a campaign with goal (amount and currency), deadline, story, and image, and reward tiers, in Spree admin.
2. Each tier is an ordinary Spree variant carrying a `crowdfunding_reward` flag and a campaign association, with its own price and optional cap from Spree stock. Normal products keep selling on the same store.
3. Backers pledge by checking out a normal order. Progress (pledged, backers, percent, days left, tier availability) is public and fast.
4. Finalizing resolves the campaign exactly once: funded, or failed with every backer refunded the pledge minus Stripe fees. Finalizing is an idempotent service and rake task that the host schedules.
5. The public API states the fee rule, Terms and Conditions link and fine print, so backers see them before pledging.
6. The storefront gets a campaign page, tier selection, and a progress bar using the existing cart and checkout.

## Non-goals

- Add-ons, stretch goals, update posts, comments, backer wall (Phase 2 candidates).
- Backer self-service pledge changes or cancellation (admin cancels in v1).
- Multi-currency campaigns, tax-exempt donations, or non-reward donations beyond a "no reward" tier.
- Delayed card charge at the deadline (see Rulings 1).
- A separate product type for tiers, or any hardcoded goal, deadline or price.
- Choosing the production scheduler (the host decides).
- Legal review of any copy (default copy is a placeholder).
- Mobile app surfaces.

## Anti-goals

- Domain wording (AllRise, cards, legal) in the gem, README, specs, or migrations.
- Presenting default fine print as legally reviewed.
- A second cart, checkout, or payment path beside Spree's.
- A pledge counted before its payment is captured, or counted twice.
- Shipping a reward before the campaign is funded.

## Approaches

- **A. Tiers are flagged ordinary variants; a pledge is an order (chosen).** Reuses stock, price, tax, shipping and checkout. Cost: pledge-only rules (one campaign per order, campaign must be live) live in decorators on `LineItem`.
- **B. Custom `Pledge` model with its own amount and payment.** Total control. Rejected: duplicates orders, payments, refunds, emails and admin, and the frontend checkout would have to be rebuilt.
- **C. Run the campaign off-platform (Kickstarter or Indiegogo) and only link it.** Zero build. Rejected by the brief: the owner wants it merchandised on our storefront with live progress.

## Design

**Models** (namespace `Spree`):

- `Campaign`: `slug` (unique), `name`, `summary`, `story` (rich text), `goal_amount` (decimal, edited per campaign in admin, never a constant), `currency`, `starts_at`, `ends_at` (nullable while draft, required to launch), `status` (`draft`, `live`, `funded`, `failed`, `canceled`), `funding_model` (`all_or_nothing` default, `keep_it_all`), `fee_percent` (default 2.9) and `fee_fixed` (default 0.30, in the campaign currency; Stripe's standard card rate), `terms_url`, `fine_print` (text), cached `pledged_amount`, `backers_count`, `finalized_at`. Image through Active Storage as other Spree records. Money is decimal plus currency, matching Spree.
- `Spree::Variant` gets two columns from the gem: `crowdfunding_reward` (boolean, default false) and `crowdfunding_campaign_id` (nullable, indexed). There is no product type and no campaign `product_id`: any variant of any ordinary product can be a tier.
- `RewardTier`: `campaign_id`, `variant_id` (unique), `title`, `description`, `position`, `limit` (nullable; synced to stock), `ships` (bool, false for a no-reward pledge). Creating a tier flags the variant; removing it unflags. Price is the variant price, never duplicated.
- `Pledge`: `campaign_id`, `order_id` (unique), `amount` (order `item_total`; shipping and tax excluded from progress), `status` (`pledged`, `collected`, `refunded`, `canceled`, `payment_failed`), `display_name` (nullable, for a later wall).

**Lifecycle.** `draft` to `live` is an admin action that requires at least one tier, a future `ends_at`, a positive goal, a `terms_url` that is an http(s) URL, and a payment method that can run. Once live, `currency`, fee settings and `funding_model` are locked so the rule shown to backers cannot change under them; goal and deadline stay editable (the deadline must remain in the future). `live` to `funded` or `failed` happens once, at or after `ends_at`, in `Finalizer`, run by the host's scheduler (`rake crowdfunding:finalize_due`) or by an admin. `canceled` is an admin action on a live campaign and refunds as `failed` does. Funded or failed is final.

**Pledging.**

1. The storefront adds a tier's variant to the cart with the standard Storefront API. A `LineItem` validation rejects a flagged variant unless its campaign is `live`, between `starts_at` and `ends_at`, and every other line in the order is a tier of the same campaign (422 with a message). A non-flagged variant checks out exactly as before; a spec pins that. Ordinary products are sold on the same store, just not in the same order as a tier (Ruling 16).
2. Checkout is unchanged. On order `complete`, `PledgeRecorder` creates the `Pledge` and then captures any pending (authorized) payment itself, so it works whatever the payment method's `auto_capture` is. Capture failure sets the pledge `payment_failed`, cancels the order (restocks), and does not count it.
3. Counters (`pledged_amount`, `backers_count`) are updated in the same transaction with a row lock on the campaign. `Campaign#recount!` rebuilds them from pledges and runs from the finalizer and a rake task, so drift cannot persist.
4. Orders and shipments for a pledge are held: the shipment stays `pending` while the campaign is `live`, and becomes shippable only after `funded`. Admin cancel of an order marks its pledge `canceled`, restocks, and decrements counters.

**Capture timing (approved: immediate capture, refund minus fees on failure).** Backers are charged at checkout. If an `all_or_nothing` goal is missed, `Finalizer` refunds each pledged order the amount charged minus the Stripe fee, where fee = amount x `fee_percent` / 100 + `fee_fixed`, rounded to the currency and floored so the refund is never negative, then cancels the order (restocks). If the goal is met, pledges become `collected` and shipments unlock. `keep_it_all` is the same flow without the refund step. The fee rule is in the public API before anyone pledges.

**Progress API** (public, no auth, JSON:API like the rest of Spree):

- `GET /api/v2/storefront/crowdfunding/campaigns` lists `live` and `funded` campaigns.
- `GET /api/v2/storefront/crowdfunding/campaigns/:slug` returns `slug`, `name`, `summary`, `story`, `image_url`, `status`, `currency`, `goal_amount`, `pledged_amount`, `backers_count`, `percent_funded` (integer, may exceed 100), `starts_at`, `ends_at`, `seconds_left` (0 when over), `funding_model`, `open` (accepting pledges now), `terms_url`, `fine_print` (text that always includes the generated refund-minus-fees rule), `fees` (`{percent, fixed, currency}`), and `tiers[{id, variant_id, title, description, price, limit, claimed, remaining, sold_out}]`. It never returns backer identities or order data. Responses are cached 15 seconds. The read path never finalizes anything (Ruling 5).

**Admin.** Menu "Crowdfunding" via Deface. Campaign index (status, progress, days left), form with goal amount, currency, deadline, fee settings, `terms_url`, `fine_print`, and nested tiers (a tier links an existing variant, or creates an ordinary product and flags its master variant, plus stock), actions Launch, Cancel, and Finalize now, and a show page with the pledge list (order link, amount, status) and a CSV export for fulfillment. Permission on `Spree::Campaign`.

**Storefront** (Phase 2, `allrise-frontend`, planned in a later doc). `pages/card-box.tsx` (a slug-parameterized `pages/campaign/[slug].tsx` renders it) with `useCampaign(slug)` as a react-query hook polling every 30 seconds. Components: `CampaignProgress` (bar, pledged, backers, days left), `TierList` (price, cap, remaining, sold out state), and a Back This Project button that adds the tier variant using the existing `hooks/useCart`, then routes to `/cart` and `/checkout`. After a pledge, `/thank-you` shows the campaign and tier. Errors from the line item validation render inline.

**Seed (allrise-dna-admin only).** `allrise:seed_campaign` creates a draft `card-box` campaign and three placeholder tiers. Names, prices, goal and `terms_url` are labelled PLACEHOLDER for the owner. Idempotent by slug.

## Rulings

1. **Immediate capture with refund on failure, not delayed capture.** Stripe holds expire in about 7 days, and a saved-card charge at the deadline has real failure rates that would hit the goal exactly when it matters. Owner approved. Stripe does not return its fee on refunds, so the refund deducts it (Ruling 12). Switch later by saving a payment source and charging in `Finalizer`; the data model does not change.
2. **Pledge = Spree order.** No parallel payment or cart (Approach A).
3. **Progress counts `item_total` only.** Shipping and tax are not pledge money.
4. **One campaign per order.** Enforced on `LineItem`, not in the frontend.
5. **Finalizing is a service plus a rake task; the host schedules it.** `SpreeCrowdfunding::Finalizer` and `rake crowdfunding:finalize_due` are idempotent and safe to run from any scheduler (Heroku Scheduler is available), plus an admin Finalize action. No lazy finalize on public reads (a GET must not move money). The gem does not pick a scheduler.
6. **Tier cap is the variant's stock**, not a counter, so oversell is prevented by Spree's own stock locking.
7. **(Superseded by 15.)** Tiers were variants of one dedicated product.
8. **Backer identity is not exposed.** `display_name` is stored but unused until a wall is designed.
9. **Plain `fetch` in the frontend**, since the SDK cannot call custom endpoints.
10. **`percent_funded` can exceed 100** and the bar clamps visually.
11. **Phase 1 is the gem, admin and install; the storefront is Phase 2**, so the API can be reviewed first.
12. **Refund on a missed goal = amount charged minus the Stripe fee** (owner). Fee = amount x `fee_percent`/100 + `fee_fixed`, defaults 2.9 and 0.30 (Stripe's standard card rate; confirm against the owner's contract). Computed on the amount charged (item total plus shipping and tax) because that is what Stripe fees; progress still counts `item_total` only. Per campaign, shown in the API, locked once live. Rounded half up to the currency; a fee at or above the charge gives a zero refund.
13. **Terms and fine print are campaign fields** (owner): `terms_url` (required to launch) and `fine_print`. The API's `fine_print` always includes a generated sentence stating the refund-minus-fees rule from the live settings, so text and rule cannot drift. Default copy is a placeholder, flagged in the README as needing legal review.
14. **Goal and deadline are admin data** (owner), per campaign; no constants in code or seeds beyond clearly marked placeholders.
15. **Tiers are ordinary variants with a flag** (owner). `spree_variants.crowdfunding_reward` and `crowdfunding_campaign_id`; no product type, no `Campaign#product_id`. Inventory is Spree stock; a sold-out tier is unavailable (`sold_out`, and the cart rejects it). Non-flagged checkout is unaffected (spec).
16. **A tier order holds only tiers of one campaign.** Ordinary products and tiers share the store but not one order, so refund-all cancels a whole order cleanly and the pledge amount equals the tier lines. Cost: a backer who also wants a normal product places two orders.
17. **Refund path avoids a double refund.** The finalizer records the partial refund itself, then cancels the order with the gateway cancel of completed payments suppressed (otherwise Spree would refund in full). Verified in specs against the Spree fork.
18. **Goal and deadline edits while live are allowed**; fees, currency and funding model are locked once live.

19. **Race-safe checkout without a lock held across Spree's transition.** Spree's order state machine runs without a transaction, so the gem wraps `Order#next` and `next!` for tier orders in a savepoint that row-locks the tiers' stock items; the second backer for the last unit gets Spree's own insufficient-stock error and the step rolls back. The pledge is recorded and payment captured after that transaction commits. Verified by a two-thread spec; the lock itself is not proven necessary by it (Spree's stock validation also holds), and the wrapper also rolls back a failed finalize.
20. **Decorators are namespaced** `SpreeCrowdfunding::Decorators::*` under `lib/`, not `Spree::OrderDecorator` under `app/`. Found in the host: another extension already defines `Spree::OrderDecorator`, and the classic autoloader then skipped ours.
21. **Tiers are locked once live**: the tier set, caps (`limit`), variant, `ships` and the tier variant price cannot change after launch; title and description can. Launch also requires every tier's product to be available, so a hidden placeholder product cannot go live.
22. **Refund failures never roll back.** Refunds are not wrapped in a database transaction (a rollback would forget a gateway refund and refund twice); each pledge is guarded by a Postgres advisory lock and the amount owed is recomputed from recorded refunds. Postgres is required.
23. **Gateway cancel suppressed during finalize.** `Payment#cancel!` is skipped inside `SpreeCrowdfunding.finalizing` so Spree's order cancel does not refund the full charge after the partial refund.
24. **The gem's no-legal-wording grep is narrowed**: the README and one admin help line say "legal review" because the owner required default copy to be flagged. No other domain wording (AllRise, card box) is in the gem.
25. **Seed (host)**: `allrise:seed_campaign` leaves deadline, Terms URL and fine print empty and the tier products unavailable, so the placeholder campaign cannot launch until the owner fills them in.

## Left to the user

- Confirm the fee defaults match the Stripe contract (Ruling 12).
- Legal review of the default fine print and the refund rule wording (Ruling 13).
- Real goal, deadline, tier names, prices and caps for the card box, and shipping regions and cost.
- Who schedules `crowdfunding:finalize_due` in production (Heroku Scheduler is available; not decided here).
- Refund policy, terms and any money-handling or consumer-law review for a preorder campaign, including promised delivery dates. Not a code decision.
- Whether the gem lives at `1instinct/spree_crowdfunding` (assumed, as with the sibling gems).
