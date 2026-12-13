# Frontend Phase 1 Implementation Plan (landing page and card box campaign)

> Status: built on branch `landing-campaign` of `1instinct/allrise-frontend`. Executed inline with a self-review after each task (no subagents).

**Goal:** A Spree-driven landing page and a crowdfunding campaign page with pledging through the existing cart and checkout, in `allrise-frontend` (Next 13.1.1, React 18.2, Emotion, react-query 3).

**Spec:** `docs/superpowers/specs/2026-12-09-frontend-design.md`

## Global Constraints

- Do not upgrade framework dependencies. Only dev dependencies for tests are added.
- No hardcoded campaign facts. Placeholders are marked.
- Plain text rendering of admin copy. Links are validated (site path or https).
- Reduced motion respected; keyboard operable; contrast at least 4.5:1 for text.
- Commit format from `~/.claude/GIT.md`. No secrets or `.env` files committed. No deploys, no pushes to vercel or heroku remotes.

## Tasks

### Task 1: Test setup
- Files: `jest.config.js`, `jest.setup.ts`, `package.json` (script `test`, dev deps), `yarn.lock`.
- Jest 29, jsdom, Testing Library, `moduleNameMapper` for the repo's path aliases, Babel via the existing `.babelrc`.
- Verify: a trivial test passes with `yarn test`.

### Task 2: Design tokens
- Files: `styles/courtroom.ts`, `styles/courtroom.test.ts`.
- Six palette values, font stacks, `contrast()` helper; test the five text pairs at 4.5:1.

### Task 3: Campaign data layer
- Files: `lib/crowdfunding.ts`, `lib/crowdfunding.test.ts`, `hooks/useCampaign/index.ts`, `hooks/queryKeys.ts`.
- `normalizeCampaign` (envelope or flat), `fetchCampaign` (404 returns `null`), `formatMoney`, `timeLeftLabel`, `clampPercent`, `safeHref`, `finePrintParagraphs`, `pledgeState`. `useCampaign(slug, initial)` polls every 30 s.
- Tests: envelope and flat parsing, money strings, over-100 percent clamp for the bar only, time left labels, unsafe link rejection, closed and sold out states.

### Task 4: Campaign page components
- Files: `components/Campaign/*` (`VerdictCard`, `Progress`, `TierList`, `PledgeForm`, `CampaignPage`), tests for `TierList` and `PledgeForm`.
- Pledge flow: select tier, acknowledge, add to cart, route to `/cart`. Errors inline.
- Tests: sold out tier disabled, button disabled until a tier and the acknowledgement, add to cart called with the tier's variant, error shown, Terms link only for an https URL.

### Task 5: Campaign pages
- Files: `pages/card-box.tsx`, `pages/campaign/[slug].tsx` with `getStaticProps` (revalidate 15) and `getStaticPaths` (blocking fallback).

### Task 6: Landing
- Files: `components/Landing/*`, `lib/landing.ts` (+ test), `components/Home/index.ts`, `pages/home.tsx`, `pages/index.ts`.
- `toPlainParagraphs`, section mapping, fallback, `getStaticProps` (revalidate 60), opt-in flag.

### Task 7: Mock server, env docs, screenshots
- Files: `mocks/spree-mock.js`, `.env.example` (names only).
- Run the dev server against the mock, screenshot desktop and mobile, and a reduced-motion check.

### Task 8: Verify and ship
- `tsc --noEmit`, `yarn test`, `next build` on Node 18, prettier check on changed files. Commit, push, PR.

## Review Focus

- Pledge button cannot fire without a tier and the acknowledgement.
- Nothing reads the goal, price, fee rule or Terms URL from code.
- A failed or empty API gives a usable page, not a crash.
- Closed, funded and not yet started campaigns cannot be pledged from the page.
