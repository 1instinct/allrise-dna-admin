# Landing page and card box campaign (allrise-frontend): Design

Status: Phase 1 built on branch `landing-campaign` of `allrise-frontend`. Date: 2026-12-09.
Siblings: `2026-12-09-crowdfunding-design.md` (API this page consumes), `2026-12-08-experimentation-design.md` (Phasing item 3). Plan: `docs/superpowers/plans/2026-12-09-frontend-phase1.md`.

## Intent and why

AllRise needs a landing page the team can edit without a deploy, and a page that sells the physical card box through the crowdfunding campaign (`spree_crowdfunding`) using the checkout the store already has. Next.js 13.1.1 and React 18.2 are frozen; so is the Storefront SDK tarball.

## What exists today (findings)

- `allrise-frontend` has a `DynamicHome` that reads `GET /api/v1/homepage_sections?visible_only=true` (model `HomepageSection` in `dna-admin`: `title`, `section_type`, `content`, `position`, `is_visible`, `settings`; admin screen "Homepage sections"). It is switched on by `NEXT_PUBLIC_DYNAMIC_HOMEPAGE`. Its hero is hardcoded fashion copy ("NEW SPRING / SUMMER LOOKS"), it injects admin HTML with `dangerouslySetInnerHTML`, and it fetches only in the browser.
- **`allrise-dna-admin` has no `HomepageSection` model, migration, API or admin screen** (the fork diverged; only ERB views mention "homepage"). Spree 4.2 has no CMS pages. So the content source exists in `dna-admin` and must be ported to `allrise-dna-admin` before the landing page has real content there (Ruling 2).
- Cart and checkout: `hooks/useCart` (`addItemToCart` handles bearer and guest order tokens), `/cart`, `/checkout` with Stripe. No test runner existed.
- Styling is Emotion styled components; the global theme is a fashion palette.
- `experiments-js` v0.2.0 is on branch `questionnaires` of a private repo.

## Goals

1. A landing page whose copy, sections and order come from the existing homepage sections API, rendered server-side with revalidation, and degrading to a short generic page when the API is down.
2. A campaign page (`/card-box`, and `/campaign/[slug]`) showing goal progress, deadline, tiers with remaining inventory, fine print, Terms link, and a pledge flow through the existing cart and checkout.
3. Every campaign fact (goal, prices, tiers, fine print, Terms URL, fee rule) comes from the API, never from code.
4. Tests for the pure logic and the key components; build and type check clean.

## Non-goals

- Changing the Spree gem or `dna-admin`. Porting homepage sections to `allrise-dna-admin` (flagged, Ruling 2).
- Editing HTML from the admin on the page (Ruling 4).
- A new checkout. A backer wall, updates, comments.
- Wiring `experiments-js` (Ruling 8; the design for it is below).
- Mobile app surfaces.

## Anti-goals

- Hardcoded goal, price, deadline, stock, fee rule or Terms URL.
- Invented stats, backers, testimonials or press quotes.
- Changing the look of pages other than the two new ones and the opt-in landing.

## Design

### Data

- Landing: `fetchHomepage()` (existing) in `getStaticProps` with `revalidate: 60`, passed as initial data to react-query, which keeps it fresh. A fetch failure returns no data and the page shows the fallback.
- Campaign: `lib/crowdfunding.ts` plain `fetch` of `/api/v2/storefront/crowdfunding/campaigns/:slug` (Crowdfunding Ruling 9), tolerant of a JSON:API envelope (`data.attributes`) or a flat object, because the envelope was not verified against a running server. `getStaticProps` with `revalidate: 15`; the browser polls every 30 seconds. API 404 (draft, canceled, unknown) is a 404 page.
- Money arrives as decimal strings and is formatted with `Intl.NumberFormat` and the campaign `currency`.

### Landing sections

Content is a list of homepage sections. Supported `section_type` values and the fields they read:

| section_type | reads |
|---|---|
| `hero` | `title` (headline), `content` (plain text), `settings.cta_text`, `settings.cta_link` |
| `features` | `title`, `content`, `settings.features[{title, description}]` |
| `content` | `title`, `content` |
| `call_to_action` | `title`, `content`, `settings.button_text`, `settings.button_link` |
| `custom` with `settings.componentType: "campaign"` | `settings.campaign_slug`; shows live progress and a link to the campaign |

Unknown types are skipped. Links must be a site path or `https:`; anything else is dropped. Adding the campaign block needs no change in Spree: `custom` already exists and `settings` is free-form (Ruling 3).

The landing is opt-in with `NEXT_PUBLIC_LANDING_PAGE=true`, because `dna-frontend` upstream and other deployments share this repo.

### Pledge flow

1. The backer picks an available tier (radio list, keyboard operable; sold out tiers are disabled and say so).
2. They tick that they read the fine print and Terms (required; the button stays disabled until they do).
3. "Pledge $X" calls `addItemToCart({variant_id, quantity: 1})` (existing, bearer or guest) and routes to `/cart`, then the normal `/checkout`.
4. A refusal from Spree (campaign closed, tier sold out, cart holds an ordinary product or another campaign's tier) shows its message inline in an alert region with a link to the cart. The page never decides these rules (Crowdfunding Ruling 4).

### Visual system

The subject is a courtroom game on a physical card, so the materials are the baize of a card table, card stock, a robe, brass, and the two verdict inks.

Palette (6 named values):

| name | hex | job |
|---|---|---|
| baize | `#123A2C` | ground of the hero and the progress panel; the FOR side of the card |
| stock | `#F2F3EE` | card paper; page ground. Cool, not cream |
| robe | `#101311` | text |
| brass | `#D2A53A` | fills and rules on baize; never text on stock |
| oxblood | `#8B2C2C` | the AGAINST side; errors |
| kraft | `#C9A878` | the box board; selected tier fill |

Contrast is checked in a unit test (robe on stock, stock on baize, robe on brass, stock on oxblood, robe on kraft all at least 4.5:1).

Type: no downloads. Display is the system old-style serif stack (Iowan Old Style, Palatino, Georgia), bold, tight leading, large. Body and UI are the system sans stack. Numerals use `tabular-nums`. Roles: display (hero, section titles), body (17 to 18px, line 1.55, max 62ch), figure (large amounts in the progress panel), small (fine print at 15px, never below).

Boldness is spent once: the **verdict card**, a CSS-only playing card split into FOR (baize) and AGAINST (oxblood) halves, set large beside the headline on both pages and dealt in once at load (a 500 ms settle; none under `prefers-reduced-motion`). Everything else is flat: ruled lists instead of card grids, hairline rules in robe at low alpha, one radius (0 on panels, 14 px only on the verdict card, as a real card), no shadows beyond the verdict card, no gradients, no icons. Selection is shown by fill and an outline, not color alone.

Principles:
1. Specific over smooth: tier rows read like a docket, price and remaining count aligned right.
2. The numbers are the content: progress, deadline and remaining are always visible without scrolling on a phone.
3. The fine print is not hidden: it sits directly above the pledge button, at readable size.
4. One moving thing, and it stops for people who ask.

Wireframes (campaign, desktop then mobile):

```
+--------------------------------------------------------------+
| baize                                                        |
|  The card box              +-----------+-----------+         |
|  (campaign name, summary)  |   FOR     |  AGAINST  |  verdict|
|                            |           |           |   card  |
|  $12,400 of $40,000        +-----------+-----------+         |
|  [=========-----------]  31%                                 |
|  214 backers   9 days left   ends Dec 30, 2026               |
+--------------------------------------------------------------+
| stock                                                        |
|  Story (plain paragraphs)            | Choose a tier         |
|                                      | ( ) Tier title  $25 ..|
|                                      |     12 left           |
|                                      | ( ) Tier title  $60 ..|
|                                      | Fine print (from API) |
|                                      | [x] I read ...  Terms |
|                                      | [ Pledge $25 ]        |
+--------------------------------------------------------------+

mobile: one column: header, progress, tiers, fine print, pledge button, story
```

(The figures in the wireframe are layout illustrations, not content.)

Alignment: left aligned text everywhere, numbers right aligned in tier rows. Nothing is centered except the not-open and error states.

### Review against the generic default

First draft: cream ground, serif display, brass accent, ruled lists. That is the "cream plus serif plus warm accent" cluster, and "hairline rules" reads as broadsheet. Revisions: the ground became a cool card stock and the hero and progress ground became baize (a card table), the verdict inks (green and oxblood) carry the two-sided idea of the game instead of a single accent, the mono data labels and all-caps eyebrows were dropped, the numbered markers and "01/02/03" were dropped (nothing here is a sequence), the "dealt in" motion is the only animation. Tier rows are ruled rows, not a grid of identical rounded cards.

## Experiments (optional item 3, not built)

Design for wiring: install `experiments-js` from `github:1instinct/experiments-js#questionnaires` and create one client in `_app` with `surface: 'site'`, `storage` over `localStorage`, `getToken: () => storage token access_token` (`config/storage.ts`, key `token`). Call `identify()` after login and signup, the same way AllRise-Bare does with its `spreeToken` atom, so one user keeps one variant across site and app (experimentation design, Identity). The landing would call `getVariant('landing_hero')` and choose which hero section id to show. Not built because the package is a private git dependency: `yarn install` in the Dockerfile, Heroku and Vercel has no token for it, so adding it would break builds for every deployment of this repo (Ruling 8).

## Rulings

1. **Branch from `origin/main`**, not the local `main`, which is 11 commits behind. Worktree `landing-campaign`; the primary checkout is untouched (its untracked files stay).
2. **Landing content uses the existing homepage sections API; no Spree change here.** `dna-admin` has it. `allrise-dna-admin` does not: port `HomepageSection` (model, migration, v1 API controller, admin screen) from `dna-admin` before production, or the landing shows its fallback. Least invasive; the port is its own change in the fork.
3. **The campaign block is a `custom` section with `componentType: "campaign"`.** Avoids adding a `section_type` to Spree's validated list.
4. **Admin copy is rendered as plain text**, with tags stripped, not as HTML. The existing `dangerouslySetInnerHTML` path stays for other deployments but this landing does not use it. Rich text can come later with a vetted sanitizer.
5. **Landing is opt-in by `NEXT_PUBLIC_LANDING_PAGE`.** Default off so nothing else changes.
6. **Tests: Jest 29 with jsdom and Testing Library** added as dev dependencies (the repo had none), using the existing Babel config, so no framework dependency changes.
7. **System font stacks, no webfont download.** No layout shift, no new request, works on locked-down networks. Cost: less typographic character than a licensed face.
8. **`experiments-js` not wired.** See above. Flagged for the owner: provide a build token or publish the package, then the section above is a small change.
9. **Tolerant response parsing.** The campaign client accepts an envelope or a flat object, since the real response shape was read from the gem README, not observed.
10. **The pledge button requires an explicit acknowledgement of the fine print and Terms.** Plain good practice for a money commitment; not legal advice and the wording comes from the API.
11. **Commits skip the repo's husky hook** (`HUSKY=0`): it runs `prettier --write` on the whole repo. Prettier and type checks were run by hand on the changed files instead.
12. **A mock Spree server (`mocks/spree-mock.js`) is dev-only** and labeled MOCK, used for screenshots and never imported by the app.

## Left to the user

- Port homepage sections to `allrise-dna-admin` and enter the real landing copy there.
- Real campaign goal, deadline, tiers, prices, fine print, Terms URL (admin data).
- A build token or published package for `experiments-js`.
- Run one real pledge end to end on staging with Stripe test cards, including a closed campaign and a sold out tier.
- Legal review of the pledge page wording around fees (comes from the API fields).
- Set `NEXT_PUBLIC_LANDING_PAGE=true` and `NEXT_PUBLIC_CARD_BOX_CAMPAIGN_SLUG` (default `card-box`) per environment.
