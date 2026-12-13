# Experimentation and Questionnaires: Design

Status: approved; phase 1 built. Date: 2026-12-08.

## Intent and why

The owner wants to grow AllRise (a legal-case judging game, mobile app plus Next.js storefront) as a data-driven loop. Behavior should be testable and tunable from an admin panel, and shipping a variant should not require an app release. The same capability will be needed by other projects that fork `dna-admin` and `dna-frontend` (Beeper is next), so it is built upstream and generally, and each project customizes it through configuration.

Why GrowthBook-like but not GrowthBook: the owner finds GrowthBook less intuitive than it could be, and wants experiments, audiences, and questionnaires managed in the Spree admin already used for commerce, for the app and the site together.

This design covers the experimentation foundation and its first consumer, AllRise-Bare. It is the first of several projects (see Non-goals).

## Goals

1. One admin interface (in Spree admin) manages experiments, audiences and questionnaires for both surfaces: the mobile app and the site.
2. A shared JS client works in React Native (AllRise-Bare) and Next.js (`allrise-frontend`).
3. Assignment is stable for anonymous visitors, survives signup, and is identical for one user on the site and in the app.
4. Changing a split, pausing, or ending an experiment takes effect without an app release.
5. Forks adopt it by adding gems to their Gemfile, with no code changes to the gems.
6. AllRise-Bare ships a first experiment and a first questionnaire on it (see Phasing).

## Non-goals

- The other workstreams are separate designs: merging `dna-admin` into `allrise-dna-admin`, wins/losses profiles, crowdfunding, P2P challenges, the Pro tier, the case-feed pipeline, the landing page redesign.
- A cross-project dashboard (approach B in Approaches). Each deployment sees only its own data.
- Reproducing GrowthBook's full statistics engine (sequential testing, CUPED, Bayesian priors).
- Editing `case-mgmt` (see Decisions).

## Anti-goals

- AllRise-specific code or copy inside the gems.
- Two sources of truth for experiments.
- A variant flipping for a user at signup, or between site and app.

## Constraints

- Admin and API: Rails/Spree 4.x on the `1instinct/spree` fork, `instinct-dna` branch.
- AllRise-Bare: Expo 46 and RN 0.69 (old). The JS client must work there without native modules.
- `allrise-frontend`: Next.js 13.1.1, React 18.2, frozen versions.
- `allrise-dna-admin` is a diverged fork of `dna-admin`. The gems must install in both. That is the reason to build in separate repos.
- Visitors are anonymous until signup. A single login is shared across site and app.

## Approaches considered

- **A. Spree extension gems plus a shared JS client (chosen).** Two gem repos (`spree_experiments`, `spree_questionnaires`) and one npm package (`experiments-js`). Each fork runs its own database. Trade-off: no cross-project dashboard.
- **B. One central experimentation service for all projects.** One dashboard across projects. More infrastructure and tenant isolation, and it sits outside the Spree admin. Not chosen, but A can report to it later.
- **C. Self-host GrowthBook and wrap it.** Fastest, but contrary to the stated reason for building (usability), and cannot tie questionnaires and content into one admin.

## Decisions (as decided with the owner)

- Approach A, upstream and general.
- New repos, not subfolders of `dna-admin`: `spree_experiments`, `spree_questionnaires`, `experiments-js`.
- Evaluation is server-side: the client fetches its assignments from a public API and caches them for offline use.
- A *surface* (app, site, or both) is a first-class field on experiments, questionnaires, and audiences.
- Identity: an anonymous ID (cookie on site, device ID in app) until signup; on signup or login it is linked to the user and existing assignments carry over.
- Audiences (e.g. "legal professionals") are defined once and reused on any surface.

## Decisions that are my calls (not yet confirmed with the owner)

- `spree_questionnaires` is a second gem that depends on `spree_experiments` for audiences. Fold into one gem if preferred.
- `case-mgmt` is not part of this work. The earlier request to build experimentation into it is replaced by the single admin. Confirm that nothing in `case-mgmt` needs to read experiments.
- The first experiment shipped on the system is the 50% play-all-cases experiment. The legal-professional questionnaire is the first questionnaire.

## Resolved calls from the builder check (all mine, made on the owner's instruction to decide)

**Identity and linking**
- Every client request sends `X-Experiments-Anon-Id` (a UUID the client generates and stores). A logged-in client also sends its Spree bearer token. AllRise-Bare already holds one (`spreeToken` atom). Verify this in plan Task 1.
- The server resolves each request to a *subject key*. An anonymous request's key is its anon ID. After `identify`, a user's key is the first anon ID ever linked to them (first link wins), and every later anon ID for that user (second device, the site) is an alias of that key.
- Assignment is persisted on first fetch (for anonymous visitors too) and chosen by a hash of experiment key and subject key. Persisting means a later change to a split never moves an existing subject. This replaces the earlier idea of not writing assignments for anonymous visitors.
- If two anon IDs with different assignments link to one user, the user's existing key wins and the other ID's assignments are discarded.

**Audiences and tags**
- An audience is a list of rules, each `{attribute, op, value}`, with ops `eq`, `neq`, `in`, `gte`, `lt`. Attributes are `platform`, `app_version`, `locale`, and `tags`. The client sends the first three. The server owns tags and attaches them to the subject key, so they work for anonymous subjects and follow the key through linking.

**First experiment**
- `play_all_cases`: variants `control` and `play_all`, 50/50, surface `app`. Exposure is tracked automatically when `getVariant` is called. Goal events: `case_judged`, `streak_10`, `lockout_shown`, `continue_purchased`. Primary metric: `case_judged` per subject over 7 days after exposure.
- Phase 1 only wires the exposure and the variant flag into AllRise-Bare. The play-all game mechanics are their own design and plan, and ship with the next app release.

**Hosting and repos**
- New repos live under the `1instinct` GitHub org and are consumed by git source in each Gemfile. They are installed in `allrise-dna-admin` (AllRise's real admin) and in `dna-admin`.
- The public API is mounted in the Spree app at `/api/v2/experiments`. AllRise-Bare calls the Spree host directly. `allrise-api` is not involved.

**Events and offline**
- Phase 1 events come from clients only. Server-side events (signups, orders) are a later addition. The events endpoint accepts a bearer token so a server could call it later.
- The client revalidates assignments at app start and foreground, at most every 5 minutes. A cache older than 24 hours is ignored, and the client then returns `control` for every experiment. An ended experiment returns its configured `fallback_variant` (default `control`).

**Admin**
- Managed by a Spree admin permission on `Spree::Experiment`. Weights of a running experiment can be changed, and existing subjects keep their variant.

## Behavior sketch

- **Admin:** list of experiments with status (draft, running, paused, ended), surfaces, audience, split, and results. Create flow: name and key, hypothesis, surface, audience, variants and weights, goal metric.
- **API:** `GET assignments` for a subject returns the active experiments and the variant for each. `POST events` records exposures and goal events. `GET questionnaires/pending` returns what to ask next.
- **Client:** `experiments-js` exposes `getVariant(key)`, `track(event)`, and a questionnaire hook. It stores the anonymous ID, caches assignments, and calls `identify(userId)` at login.
- **Questionnaire:** a modal that the admin configures: question text, answer options, reward animation, and an audience tag written back on answer. The answer can feed audiences for targeting.

## Phasing

1. `spree_experiments` core (models, assignment, API, admin list/create, basic results) and `experiments-js`, integrated into AllRise-Bare with the 50% play-all-cases experiment.
2. `spree_questionnaires` and the legal-professional question, with the reward animation, in AllRise-Bare.
3. `experiments-js` in `allrise-frontend`, and the shared audience across surfaces.

## Left to the builder

- Results statistics: a simple frequentist comparison is enough for phase 1.
- Event storage design and retention.
- Admin UI details within the existing Spree admin style.
- Offline cache duration in the client.
- How the reward animation is built (the app's existing animation libraries should be checked first).

## Amendment 2026-12-09: domain neutrality

The gem must not carry product vocabulary. The goal event and its window are fields on each experiment (`goal_event`, `goal_window_days`), edited in the admin form. The `play_all_cases` seed and the identity note live in the AllRise install, not in `spree_experiments`.
