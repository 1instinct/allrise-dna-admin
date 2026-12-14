# Visitor Linking Across Surfaces: Design

Status: design and plan only, nothing built. Date: 2026-12-09.

Owner's asks: "track sessions in the dna admin for seeing current visitors and open carts" and "figure out how to link visitors everywhere". The surfaces are the Spree storefront chat widget, the React Native app (`1instinct/AllRise`), the Next.js landing and campaign site (`allrise-frontend`), `allrise-api`, `case-mgmt`, and the experiments system (`spree_experiments` and `experiments-js`).

## Summary

- **One visitor id per install or browser origin.** It is a random UUIDv4 that the client mints once. It is the `experiments-js` anon id (`experiments:anon_id`), so it already exists in the app. The same value goes in `X-Experiments-Anon-Id` (experiments) and `X-Visitor-Token` (visits and chat), and Spree accepts either.
- **A session is (contact, surface).** `visitor_sessions` gains `surface` (`web`, `site` or `app`), `platform`, `app_version` and the signed-in `user_id`. The contact is still found by visitor token through `Visitors::Identity`.
- **Login links, logout rotates.** On login the client calls experiments `identify()` and sends a visit ping with the Spree bearer token, so the contact and the experiment subject both attach to the Spree user. On logout the client mints a new id, so a shared device never carries the last person's chat or sessions.
- **Carts and pledges come from orders.** A session's cart comes from the guest order token or the signed-in user's cart (the app's carts are bearer-only). A crowdfunding pledge is a Spree order, so the admin shows it from the session's order and `Spree::Pledge`.
- **The admin shows it all.** `/admin/visitors` gains surface, signed-in person, experiment variants, cart value and pledge, plus a person view that lists every surface's sessions. Carts gain surface and visitor columns.

---

## 1. Findings: how identity works today

### 1.1 dna-admin (master, `86f7bc71`)

| What | Where | Fact |
|---|---|---|
| Visitor identity | `app/controllers/spree/api/v1/storefront/base_controller.rb:7-11, 33-35` | The `X-Visitor-Token` header is the visitor id. The widget is meant to keep it in localStorage. Its format is 20 to 64 of `[A-Za-z0-9_-]` (`app/models/contact.rb:6, 44-45`). A malformed token gets 401 (`base_controller.rb:37-41`). |
| Token to person | `app/services/visitors/identity.rb:24-39` | The token finds a `Contact` (`contacts.visitor_token`, unique). If a signed-in Spree user is present (`viewer`, `base_controller.rb:50-52`, Bearer or `X-Spree-Token`), it is linked to an unclaimed contact (`identity.rb:43-50`). If the token's contact belongs to a different user (a shared browser), the user's own newest contact is used, or a new contact is made with a new server-minted token (`identity.rb:28-36`). The response carries `visitor_token`, and the client must keep whatever comes back (`identity.rb:13`). |
| Session | `app/services/visitors/tracker.rb:34-57`; `app/models/visitor_session.rb` | A session belongs to a **contact**, not a surface. A session ends after 30 minutes without a ping and counts as online for 2 minutes (`app/services/visitors.rb:13-15`). It records page views only when the URL changes, keeps the first UTM it sees, and stores the device from the user agent, the IP truncated to /24 or /48 (`tracker.rb:75-83`) and the country from `CF-IPCountry`. |
| Cart link | `tracker.rb:38, 111-123` | The cart is the incomplete order whose `token` matches the ping's `order_token`, else the signed-in user's newest cart that has items. It is stored as `visitor_sessions.order_id`. `VisitorSession#cart` returns it only while it is in `Visitors::CART_STATES` (`visitor_session.rb:30-32`). |
| Ping API | `app/controllers/spree/api/v1/storefront/visits_controller.rb:5-23` | `POST /api/v1/storefront/visits {url, title?, referrer?, utm?, order_token?}` returns `{visitor_token, session_id}`. It has no `surface` and no app fields. |
| Who pings | none | **No client sends these pings yet.** A search of every repo under `~/Internal/DNA/code` and `~/Internal/AllRise/code` finds `storefront/visits` and `X-Visitor-Token` only in dna-admin itself. The API was built for the widget (commit `c17e4708`), and the widget's client code does not exist in any repo. |
| Admin | `app/controllers/spree/admin/visitors_controller.rb:20-69`; `app/views/spree/admin/visitors/_live_rows.html.erb` | Live shows online sessions with page, time, device, country, UTM, cart and chat. Carts (`SpreeAdminNative::Carts`) lists every incomplete order that has items, from any client. The visit page shows the timeline. `Visitors::Adapter` (`app/services/visitors/adapter.rb:62-82`) is the hash the admin app also reads. |
| Retention | `app/services/visitors.rb:33-38`, `lib/tasks/visitors.rake` | Page views are pruned after 30 days. **Sessions and contacts are never pruned.** |
| Limits | `app/services/chat.rb:22-28` | Each token may make 120 requests a minute and each IP 600. The store is `Rails.cache`, which is per process until a shared store is set. |
| CORS | `config/initializers/cors.rb:9-13` | `ALLOWED_ORIGINS` with any request headers. |
| Experiments, crowdfunding | `Gemfile` | **Neither gem is on dna-admin master.** |

### 1.2 AllRise's Spree is the fork `allrise-dna-admin`

`allrise-dna-admin` (`1instinct/allrise-dna-admin`, the one with the `heroku-prod` remote) has `upstream` = dna-admin. Its `origin/master` is **1144 commits behind** `upstream/master` and has no `Visitors`, `VisitorSession` or chat columns (commit `474620e6` is not an ancestor of it). `spree_experiments` is installed on its `experiments-install` branch (`Gemfile:54`, pinned `820e8e8`). `spree_crowdfunding` is on the `crowdfunding` worktree branch. AllRise therefore has experiments but no visitor tracking, and dna-admin has the reverse. Everything below is built upstream in dna-admin and reaches AllRise through the fork (Phase 0).

### 1.3 spree_experiments (`main`, `820e8e8`)

- The anon id is `X-Experiments-Anon-Id`, 1 to 64 of `[A-Za-z0-9_-]`. Anything else gets 400 before any write (`app/controllers/spree/api/v2/experiments/base_controller.rb:8, 18-25`; `app/services/spree_experiments/subject_resolver.rb:19`).
- The user comes from the Doorkeeper bearer token (`base_controller.rb:29-34`).
- The subject key is the anon id. After `identify`, it is the first anon id ever linked to the user, and later ids become aliases (`subject_resolver.rb:23-32, 37-63`, table `spree_subject_aliases`).
- Shared device: an anon id linked to user A that arrives with user B's token resolves to B's own key or `user:<B id>` (`subject_resolver.rb:29, 69-71`). `identify` returns 409 on that conflict (`identify_controller.rb:7-12`).
- The client sends `surface` (`app` or `site`), `platform`, `app_version` and `locale` as assignment attributes (`assignments_controller.rb:9-10`).

### 1.4 experiments-js (`questionnaires` 0.2.0; `main` at `eeb8cec`)

- The anon id is a UUIDv4 (`src/client.ts:21-31`). It is stored under `experiments:anon_id` in the injected `Storage` (`client.ts:6, 95-101`) and sent as `X-Experiments-Anon-Id` (`client.ts:134-142`).
- On an `identify` 409 the client rotates the id, clears its caches and notifies subscribers (`client.ts:304-317, 351-360`).
- **It has no public way to read, set or reset the id**, and no logout hook (`src/types.ts:19-34`).
- `surface` is typed `'app' | 'site'` (`types.ts:8`).

### 1.5 React Native app (`1instinct/AllRise` = `~/Internal/AllRise/code/AllRise-Bare`, branch `experiments-phase1`)

The other `AllRise-Bare-*` directories are worktrees of the same repo, and no other clone exists.

- **Auth.** The AllRise JWT is in SecureStore under `token` (`src/utils/auth.tsx:34, 69`). `signout` (`auth.tsx:94-102`) clears the token and the Spree token and calls `analytics().resetAnalyticsData()`. `deleteAccount` does the same (`auth.tsx:143-145`).
- **Spree token.** `POST ${API_URL}/api/v1/spree/provision` returns `spree_token`, kept in SecureStore under `spreeToken` and the `spreeTokenState` atom (`src/utils/useSpreeToken.ts:7, 26-58`). The call is made at boot (`src/navigation/root-navigator.tsx:90`). **allrise-api has no such route** (see 1.7), so today the call fails and the app has no Spree token.
- **Anon id.** The only anon id is the experiments-js one, stored in AsyncStorage. `ExperimentsProvider` creates the client with `surface: 'app'`, `getToken` returning the Spree token, and `platform` and `app_version` (`src/contexts/ExperimentsProvider.tsx:38-44`). It refreshes on foreground and flushes on background (`:70-78`) and calls `identify()` once per Spree token (`:82-93`).
- **Firebase.** `setUserId(allrise user id)` at login and signup (`src/components/Login/Login.tsx:59`, `src/components/Signup/Signup.tsx:62`). The ATT prompt gates Analytics collection (`src/components/Splash/Splash.tsx:37`). There is no device id, `getUniqueId` or other analytics SDK.
- **Cart.** Spree Storefront v2 with the Bearer token only, with no order token and no guest cart (`src/utils/spree.ts:41-119`). Payment goes through `${API_URL}/api/v1/spree/payment_intent` (`src/components/Shop/Checkout.tsx:67`). There is no crowdfunding code.
- **Navigation.** `NavigationContainer ref={navigationRef}` (`root-navigator.tsx:22, 124`) has no `onStateChange`. Screen views are logged one screen at a time with `logScreenView`.
- **Privacy.** There is no `PrivacyInfo.xcprivacy` and no consent UI beyond ATT. `NSUserTrackingUsageDescription` is set.

### 1.6 Next.js site (`allrise-frontend`; campaign work on `landing-campaign`)

- **Router.** Pages Router (Next 13.1.1).
- **Login.** Spree OAuth through the SDK (`config/auth.ts:147-169`). The token JSON is in localStorage under `token`, and the cookie `storefront_token` is also set (`config/storage.ts:10, 54-72`).
- **Logout.** Turns the cart into a guest cart and removes the token (`config/auth.ts:198-235`). There is a bug in `clearToken`: it expires a cookie named `token`, not `storefront_token` (`config/storage.ts:104-105`).
- **Carts.** Guest carts use localStorage `guestOrderToken` and `orderToken` (`config/storage.ts:82-97`; `hooks/useCart/index.ts:106, 133-143`).
- **Pledge.** `components/Campaign/PledgeForm.tsx:35` adds the tier variant to the cart, then the site goes to `/cart` and `/checkout`.
- **Route changes.** `router.events` `routeChangeComplete` goes to `tracking.trackPageview` (`pages/_app.tsx:42-52`). UTMs are kept in localStorage `allrise_utm_params` (`hooks/useUtmParams/index.ts:17`).
- **Third-party ids.** GA (`_ga`), the Facebook Pixel and the GoHighLevel tracker load unconditionally (`pages/_document.tsx:108-116, 190-200, 217-218`). There is no consent banner.
- **Experiments.** No experiments-js. Frontend design Ruling 8 blocks the private git dependency in builds.

### 1.7 allrise-api and case-mgmt

- **Shared users.** Both use **one shared `users` table with integer ids** (case-mgmt owns the migrations, `db/schema.rb:277`).
- **allrise-api auth.** JWT through `jwt_sessions` (`app/controllers/api/v1/auth_controller.rb:35-47`; `app/controllers/application_controller.rb:21`).
- **case-mgmt auth.** The Rails cookie session `session[:user_id]` (`app/controllers/sessions_controller.rb:12-13`). case-mgmt is staff-facing and every page sits behind login (`application_controller.rb:24`).
- **No Spree link.** There is no provision endpoint, no spree id column and no Spree URL env (`config/routes.rb:5-47`).
- **No analytics.** Neither app has Ahoy or anon ids. Push is Expo, through the single column `users.push_token`.
- **Account deletion.** `DELETE /api/v1/profile` (`users_controller.rb:280-295`) does not reach Spree.

### 1.8 Identity keys in play

| Key | Minted by | Lives in | Scope |
|---|---|---|---|
| experiments anon id (UUIDv4) | experiments-js | app AsyncStorage; site localStorage (once wired) | install or origin |
| `contacts.visitor_token` | widget or server | dna-admin `contacts` | browser; **also the chat credential** |
| `spree_subject_aliases.subject_key` / `user:<id>` | spree_experiments | Spree DB | person (after identify) |
| Spree user id + Doorkeeper token | Spree (site login); provision (app, not built) | site localStorage `token`; app SecureStore `spreeToken` | account |
| Spree order `token` / number | Spree | site `guestOrderToken`/`orderToken`; the app has none (bearer cart) | cart |
| AllRise user id (int) | allrise-api / case-mgmt | JWT payload, Firebase `setUserId` | AllRise account |
| Firebase app instance id, `_ga`, FB, GHL | third parties | SDK storage | not used here |

---

## 2. Recommended identity model

### 2.1 The visitor id

1. **One durable anonymous visitor id per install or origin.** It is a UUIDv4 (36 characters, which fits both the visitor-token format `{20,64}` and the anon-id format `{1,64}`). The client mints it once and stores it in its own storage: AsyncStorage on the app, localStorage on the web.
   - Ruling: reuse the experiments-js `experiments:anon_id` value as the visitor id; do not make a second id. Why: the app already mints and stores it, and experiments assignments then line up with visits without any join table. Cost if wrong: if later we need the two separate, the id would have to be split, and the server tables would need no change.
2. **Two header names carry one value.** Experiments endpoints read `X-Experiments-Anon-Id`. The storefront visit and chat endpoints read `X-Visitor-Token`, **falling back to `X-Experiments-Anon-Id`** when `X-Visitor-Token` is absent and the value is well formed. Clients built on experiments-js send both.
   - Ruling: keep both header names, add the fallback, and add no third header. Why: the experiments gem is domain-neutral and must not learn about visitors, and the widget contract already exists. Cost if wrong: one header to retire later.
3. **The server's answer wins.** When a visit response's `visitor_token` differs from the one sent (the shared-device case in `identity.rb:35`), the client calls `client.setAnonId(token)`, so experiments follow the same id. When `identify` rotates the id on 409, the next ping carries the new one. Either way the two systems converge on one value.
4. **No PII in the id.** The id is random, never derived from an email, device or user, and never placed in a URL. That matters because `X-Visitor-Token` reads the contact's chat. Ruling: no cross-domain handoff of the id through a query parameter. Why: URLs leak into logs and referrers, and the id is a chat credential. Cost if wrong: app-to-web continuity comes only from login, so an anonymous app user who opens the website shows up as two visitors.

### 2.2 Links

- **Visitor id to `visitor_sessions`.** `contacts.visitor_token` = the visitor id, and a contact has many sessions. A live session is looked up by **(contact, surface)**, so the widget and an app on the same contact never interleave. Each ping writes `visitor_sessions.user_id` = the Spree user behind the bearer token, or leaves it.
- **Visitor id to experiments.** The visitor id is the anon id, and its subject key is `SubjectResolver.resolve(anon_id: token, user:)`. The admin reads assignments by subject key (section 4), and nothing is copied.
- **Login (anon to user).** The client does three things in order:
  1. Gets the Spree bearer token (site OAuth; app provision).
  2. Calls `experiments.identify()`, which aliases the anon id to the user.
  3. Sends an immediate visit ping with the bearer token, so `Visitors::Identity` links the contact to the user.

  Past sessions of that contact become the user's, because they hang off the contact. Sessions on other devices join the person by `contacts.user_id` and `visitor_sessions.user_id`. Ruling: merge by reference (`user_id` on the contact and session); never rewrite or move rows. Why: it is additive and reversible, and it keeps shared-device safety. Cost if wrong: a person view costs one extra query.
- **Carts and orders.**
  - Guest web carts link through `order_token`, as today.
  - Signed-in carts, including every app cart, link through the user's newest cart (`tracker.rb:118-123`).
  - A pledge is an order containing crowdfunding tier variants. While it is a cart, the admin shows a "Pledge" badge (`spree_variants.crowdfunding_campaign_id`). Once completed, it shows `Spree::Pledge` (amount, campaign, status) through `visitor_sessions.order_id`, which stays set after completion.
  - Ruling: no `visitor_session_id` on `spree_orders`. Why: it avoids a migration on a hot table, and the session already points at the order. Cost if wrong: attribution of an order to its first session needs a later column.
- **Web to app.** The two are linked only through the account. The same Spree user appears on both, and the person view lists both.

### 2.3 Shared devices and logout

| Case | Result |
|---|---|
| A logs in after browsing anonymously | The contact and subject link to A, and A's anonymous history is kept. |
| A logs out | The client calls `resetAnonId()`: a new UUID, experiment cache cleared, and the next ping makes a new anonymous contact. A's chat and sessions are no longer reachable from the device. |
| B logs in on A's device without A logging out | The server already handles it. Experiments `identify` returns 409 and the client rotates. `Visitors::Identity` returns B's own contact or a new token, and the client adopts it (2.1.3). |
| Kiosk or browser profile shared without login | It counts as one visitor. Nothing more can be done. |

Ruling: rotate the id on logout. Why: the id is a chat credential, and a logged-out device must not read the last user's conversation. Cost if wrong: a person who logs out and back in may see a different experiment variant while logged out. Their logged-in variant is unchanged, because the user's key wins.

### 2.4 Privacy

- **IP and country.** IPs are already truncated to /24 or /48 (`tracker.rb:75-83`), and country comes from the CDN header. Keep both as they are.
- **GPC and DNT.** On the web, if `navigator.globalPrivacyControl === true` or `navigator.doNotTrack === '1'`, the tracker sends no visit pings. Chat and experiments still work.
  - Ruling: honor GPC and DNT for visit tracking only. Why: GPC is a legally recognised opt-out under CCPA in California, and visit tracking is the non-essential part. Cost if wrong: those visitors are invisible on Live; they are a small share.
- **Consent.** There is no banner today, and GA, Pixel and GHL already load unconditionally. The tracker takes an `enabled(): boolean` option (default true), so a consent banner can gate it later without code changes in the tracker. See owner question 2.
- **Retention.**
  - Page views: 30 days, as now.
  - Anonymous sessions: 180 days.
  - Contacts with no user, no email and no conversation that have not been seen for 180 days: deleted.
  - Sessions of signed-in users: kept while the account exists.
  - Ruling: 180 days. Why: long enough for campaign and pledge cycles, and short enough that the data is not hoarded. Cost if wrong: a config change.
- **GDPR and CCPA.**
  - The visitor id is an "online identifier" and therefore personal data. The legal bases are legitimate interest (sales assistance, carts) and consent where it is required (EU and UK ePrivacy cover storing an id on the device for non-essential purposes).
  - A user deletion (`Visitors.forget_user!`) deletes the user's sessions and page views and the contacts' tokens. Spree's FK already nulls `contacts.user_id`.
  - The privacy page (`pages/privacy.tsx`) must list "a random visitor id, pages and screens viewed, cart, device type, approximate location".
  - It is not a "sale" or "sharing" under CCPA, because nothing goes to third parties.
- **App Store privacy label.** Add:
  - Identifiers: User ID and Device ID (the app-generated install id)
  - Usage Data: Product Interaction
  - Purchases: Purchase History

  All are "Linked to the user" and "Not used for tracking". **No ATT prompt is needed for this data**: it is first-party and never combined with third-party data for ads. Firebase stays gated by ATT as it is now.

  The same data types go in a `PrivacyInfo.xcprivacy` (`NSPrivacyCollectedDataTypes`), which the app lacks today. AsyncStorage and RN's UserDefaults use also need required-reason entries. Google Play Data safety: device or other IDs, app activity, purchase history.
  - Ruling: store the app's id in AsyncStorage, not Keychain. Why: a reinstall is then a new visitor, which matches the label and Apple's guidance. Cost if wrong: reinstalls look like new visitors.

---

## 3. What each surface sends, and when

Every ping is `POST {SPREE_URL}/api/v1/storefront/visits` with these headers:

- `X-Visitor-Token: <id>`
- `X-Experiments-Anon-Id: <id>`
- `Authorization: Bearer <spree token>`, when signed in

| Surface | `surface` | `url` / `title` | When | Notes |
|---|---|---|---|---|
| Storefront chat widget (any DNA storefront; not built yet) | `web` (the default when the field is missing) | `location.href`, `document.title` | On load, on route change, every 60 s while `document.visibilityState === 'visible'`, and nothing while hidden | Sends `order_token` from the storefront's cart. Pass `track: false` when the host page already pings (as on allrise-frontend), so a page never double-pings. Ruling: one pinger per page. |
| Next.js site (allrise-frontend) | `site` | Path plus query with tokens stripped; `document.title` | On first load (`_app` mount), on `routeChangeComplete` (next to `tracking.trackPageview`, `pages/_app.tsx:42-52`), every 60 s while visible, and right after login and logout | `order_token` = `orderToken` or `guestOrderToken` (`config/storage.ts:82-97`). `utm` comes from `allrise_utm_params`. `referrer` = `document.referrer` on the first ping only. GPC and DNT turn it off. |
| React Native app | `app` | `app:///<RouteName>` (the route name only, never params), title = route name | On `AppState` → `active`, on `NavigationContainer onStateChange` (`root-navigator.tsx:124`), every 60 s while active, and right after `identify()` | Nothing in the background, no background task, and no final ping: the 2-minute online window ends the "online" state and the 30-minute window ends the session. `platform` = `Platform.OS`, `app_version` = `nativeApplicationVersion`. There is no `order_token`, because the cart is bearer-owned. |
| allrise-api | does not ping | | | It must implement `POST /api/v1/spree/provision` (prerequisite) returning a Spree **Doorkeeper** access token, the kind `current_api_user` and `token_user` accept. Its `DELETE /profile` should call Spree's forget hook (Phase 5). |
| case-mgmt | does not ping | | | Staff UI behind login, not a visitor surface. Ruling: excluded. Why: its users are staff, not shoppers, and pinging would pollute Live. Cost if wrong: a later `surface: 'staff'`. |

**The experiments-js hook (0.3.0).** The visit tracker lives in experiments-js. It never stores its own id: it reads `client.getAnonId()` before every ping, so experiments rotation and the server's adopted token are always respected.

```ts
// types.ts additions
export interface ExperimentsClient {
  // ...existing
  /** The stored anon id (mints and stores one if missing). */
  getAnonId(): Promise<string>;
  /** Adopt an id the server returned (visits). Clears assignments and exposures like a rotation, and notifies subscribers. No-op when equal. Rejects ids outside /^[A-Za-z0-9_-]{20,64}$/. */
  setAnonId(id: string): Promise<void>;
  /** Logout: mint and store a new id, clear the cache, notify. Returns the new id. */
  resetAnonId(): Promise<string>;
}

export type VisitTrackerOptions = {
  client: ExperimentsClient;          // source of the id
  baseUrl: string;                    // Spree origin; POSTs {baseUrl}/api/v1/storefront/visits
  surface: 'web' | 'site' | 'app';
  getToken?: () => string | null;     // Spree bearer
  getOrderToken?: () => string | null;
  attributes?: { platform?: string; app_version?: string };
  intervalMs?: number;                // heartbeat, default 60000, 0 disables
  enabled?: () => boolean;            // consent / GPC gate, default () => true
  fetchImpl?: typeof fetch;
  timeoutMs?: number;
};

export interface VisitTracker {
  /** Record a page or screen and ping now. Repeated identical url = heartbeat only. */
  page(view: { url: string; title?: string; referrer?: string;
               utm?: { source?: string; medium?: string; campaign?: string } }): void;
  /** Foreground or visible: start the heartbeat and ping now. */
  resume(): void;
  /** Background or hidden: stop the heartbeat (no request). */
  pause(): void;
  /** Ping now with the current page (after login or logout). */
  ping(): Promise<void>;
  stop(): void;
}

export function createVisitTracker(opts: VisitTrackerOptions): VisitTracker;
```

**Tracker behavior.**

- It never throws.
- It drops a ping when one is already in flight.
- On 429 it honours `Retry-After`.
- On 401 (a malformed token) it calls `resetAnonId()` once.
- When the response's `visitor_token` differs from the id it sent, it calls `setAnonId`.

---

## 4. Admin changes (dna-admin)

### `/admin/visitors` Live (`_live_rows.html.erb`, `Visitors::Adapter#present`)

- **Surface column.** A Web, Site or App badge, plus platform and version for the app (for example "App · iOS 2.3.1").
- **Visitor column.** Shows the signed-in person (the Spree user's email and name, linked to `admin/users/:id`) when `user_id` is set. Otherwise it shows the contact label as today, plus a "Also on: App" hint when the same user has another online session.
- **Experiments column.** Up to three `key: variant` chips from `Spree::Assignment` for the session's subject key, with "+N" for the rest. The column renders only when `defined?(Spree::Assignment)`. One query per page: resolve subject keys for the page's tokens through `spree_subject_aliases`, then pull assignments `where(subject_key: keys)`.
- **Cart column.** As today (items, total, currency), plus a "Pledge" badge when the cart's lines are crowdfunding tiers. A completed pledge shows "Pledged $X · <campaign>" from `Spree::Pledge` (only when `defined?(Spree::Pledge)`).
- **Filters.** Surface (`all`, `web`, `site`, `app`) and "signed in only".

### Visit page (`show.html.erb`)

Adds an Identity panel and a Pledges panel:

- **Identity panel:** surface, platform and version, visitor id shortened to its first 8 characters, contact, and user. It also lists the person's other sessions across surfaces (`VisitorSession.where(user_id:)`, last 30 days, at most 20) and their experiment assignments.
- **Pledges panel:** the user's pledges.

### `/admin/visitors/carts`

- Adds Surface and Visitor columns: the newest `visitor_sessions` row with `order_id` = the cart, one query for the page.
- App carts already appear, since they are Spree orders. The "abandoned" filter needs an email, and app carts have the user's email, so they qualify.
- Pledge carts carry the badge.

### Adapter JSON (also read by the admin app)

New keys:

- `surface`, `platform`, `app_version`
- `user: {id, email, name} | null`
- `experiments: [{key, variant}]`
- `pledge: {campaign, amount, currency, status} | null`

`user_id` stays. Ruling: only additive keys. Why: the companion gem's app reads the hash, and existing keys must not change. Cost if wrong: none, since an older app ignores unknown keys.

---

## 5. Data model, API contract and risks

### Migration (dna-admin, additive)

`db/migrate/20261210000000_add_surface_and_user_to_visitor_sessions.rb`:

```ruby
add_column :visitor_sessions, :surface, :string        # web | site | app; null = web (legacy rows)
add_column :visitor_sessions, :platform, :string       # ios | android | web
add_column :visitor_sessions, :app_version, :string
add_column :visitor_sessions, :user_id, :bigint        # Spree user at the last ping
add_index  :visitor_sessions, %i[surface last_seen_at]
add_index  :visitor_sessions, %i[user_id last_seen_at]
add_index  :visitor_sessions, %i[contact_id surface last_seen_at]
add_foreign_key :visitor_sessions, :spree_users, column: :user_id, on_delete: :nullify, validate: false
```

- No backfill is needed, because null surface reads as `web`.
- `VisitorSession::SURFACES = %w[web site app]` is validated with `allow_nil`.
- `Visitors.config` gains `session_retention = 180.days` and `contact_retention = 180.days`.

### API contract

- **`POST /api/v1/storefront/visits` body.** Adds optional `surface` (`web`, `site` or `app`; unknown values become `web`), `platform` (`ios`, `android` or `web`, at most 16 characters) and `app_version` (at most 32 characters).
- **Response.** `{visitor_token, session_id, surface}`.
- **Headers.** `X-Visitor-Token` is optional, with the fallback to `X-Experiments-Anon-Id`. A malformed fallback value is treated as absent, not 401, so experiments-only clients never break.
- **Chat endpoints.** Get the same fallback.
- **No version bump.** Every addition is optional.

### Risks

1. **The id is a chat credential.** Sharing it with experiments widens where it travels. It appears in experiments admin data as a subject key, which staff can already see. Mitigation: rotate on logout, never put it in a URL, and Phase 5 hardening, where a contact linked to a user returns chat only to requests carrying that user's token. Ruling: do the hardening. Cost: a logged-out returning customer reaches their thread through the emailed resume link instead.
2. **The app's Spree token does not exist yet** (no provision route in allrise-api). Until it does, app visitors are tracked anonymously, with no user and no cart link. Phases 1 to 3 ship anyway.
3. **The fork gap.** AllRise only sees any of this after `allrise-dna-admin` gains the visitors feature (Phase 0).
4. **experiments-js cannot be installed in allrise-frontend builds** (private git dependency, frontend Ruling 8). Owner question 1.
5. **Rate limits use a per-process `Rails.cache`.** Limits are loose across dynos, and heartbeats add about 1 request per minute per visitor. That is far below 120 per token and 600 per IP. Mobile carrier NAT can concentrate IPs: watch 429s, and raise `ip_request` if needed.
6. **Double counting** when the widget and the site tracker share a page: addressed by `track: false` (one pinger per page).
7. **Write load.** One row update per ping per minute per online visitor, plus a page view per navigation. Fine at the current scale. Indexes are listed above.

---

## 6. Phased plan

The order is chosen so each phase ships alone and is useful by itself.

**Phase 0: AllRise prerequisites (no code in this doc's scope).**

- `allrise-dna-admin`: bring in the dna-admin chat and visitors feature (commits `984b4a88` to `1cff2e6d` and the `spree_admin_native` pin), per owner question 3.
- `allrise-api`: implement `POST /api/v1/spree/provision` returning a Spree Doorkeeper token.

**Phase 1: dna-admin server (alone: the widget and any client can send surfaces).**

1. Add the migration above, and update `VisitorSession` (`SURFACES`, `belongs_to :user, class_name: 'Spree::User', optional: true`).
2. Change `Visitors::Tracker`. The new signature is `#ping(url:, title: nil, referrer: nil, utm: nil, order_token: nil, user: nil, surface: nil, platform: nil, app_version: nil, now: Time.current) -> VisitorSession`. Its `live_session(surface, now)` scopes by surface, it writes `user_id` from `user`, and `self.surface_for(value) -> String` returns `web`, `site` or `app`.
3. Change `Storefront::BaseController#visitor_token_header` to fall back to `X-Experiments-Anon-Id`. Change `VisitsController#create` to pass the new params and return `surface`.
4. Tests: `test/services/visitors/tracker_test.rb` (surface scoping, user_id, defaults) and `test/controllers/spree/api/v1/storefront/chat_and_visits_test.rb` (the fallback header, new fields).

**Phase 2: dna-admin admin (alone: shows surface and user for any pinging client; experiments and pledges light up where the gems exist).**

1. `Visitors::Experiments.variants_for(sessions) -> Hash{Integer => Array<{key: String, variant: String}>}`. It returns `{}` unless `defined?(Spree::Assignment)`.
2. `Visitors::Pledges.for(orders) -> Hash{Integer => {campaign: String, amount: String, currency: String, status: String}}`. It returns `{}` unless `defined?(Spree::Pledge)`, and also flags carts with tier lines (`pledge_cart: true`).
3. `Visitors::Adapter#sessions(filters)` accepts `surface:` and `signed_in:`. `#present` adds the keys in section 4.
4. Views (`_live_rows`, `index` filters, `show` Identity and Pledges panels, `carts` columns) and helper `visitor_surface_badge(session)`. Controller and adapter tests.

**Phase 3: experiments-js 0.3.0 (alone: a library release; nothing changes until a client uses it).**

1. Add `getAnonId`, `setAnonId` and `resetAnonId` to `createClient`.
2. Add `src/visits.ts` with `createVisitTracker` and export it.
3. Widen `ClientOptions.surface` to `'app' | 'site' | 'web'`.
4. Jest tests: interval and visibility, adopting a different token, 401 reset, 429 Retry-After, the `enabled` gate, and no throw. Update the README.

**Phase 4: clients.**

- **AllRise-Bare.**
  1. Pin experiments-js 0.3.0.
  2. In `ExperimentsProvider`, create `tracker = createVisitTracker({client, baseUrl: SPREE_URL, surface: 'app', getToken, attributes})`. Call `tracker.resume()` and `tracker.pause()` in the existing `AppState` listener (`:70`) and `tracker.ping()` after `identify()` (`:90`). Expose `useVisitTracker()`.
  3. In `root-navigator.tsx:124`, add `onStateChange={() => tracker.page({url: 'app:///' + navigationRef.getCurrentRoute()?.name, title: name})}`.
  4. In `auth.tsx` `signout` and `deleteAccount`, call `await experiments.resetAnonId()` and then `tracker.ping()`.
  5. Add the privacy label and `PrivacyInfo.xcprivacy` (section 2.4).
- **allrise-frontend (after owner question 1).**
  1. In `_app`, create the client (`surface: 'site'`, localStorage) and the tracker (`getOrderToken` from `config/storage.ts`). Call `tracker.page` on mount and on `routeChangeComplete`, and `resume` and `pause` on `visibilitychange`.
  2. Gate with `enabled: () => !(navigator.globalPrivacyControl || navigator.doNotTrack === '1')`.
  3. In `loginFn`, after `setToken`, call `identify()` and then `tracker.ping()`. In `logoutFn`, call `resetAnonId()` and then `tracker.ping()`.
  4. Fix the `storefront_token` cookie clear (`config/storage.ts:104-105`).
  5. Update the privacy page copy.
- **Storefront chat widget (when built).** Use the same tracker with `surface: 'web'`, and `track: false` when the host page pings.

**Phase 5: privacy hardening (dna-admin; alone).**

1. `Visitors.prune_sessions!(now: Time.current) -> {sessions: Integer, contacts: Integer}` with rake `visitors:prune_sessions`, run daily.
2. `Visitors.forget_user!(user) -> Integer`, called from a `Spree::User` `after_destroy` hook and from an admin action.
3. Chat hardening (risk 1) in `Visitors::Identity.resolve(token:, user:, create:, require_user_for_linked: false)`, with the chat controllers passing `true`.
4. allrise-api's `DELETE /profile` calls Spree's user deletion once provisioning exists.

---

## 7. Owner questions (at most 3, each with a default)

1. **How should allrise-frontend install experiments-js?** It is a private git dependency, and the Docker, Heroku and Vercel builds have no token for it. **Default:** publish it publicly to npm as MIT (it is domain-neutral and has no secrets). The alternative is a read-only GitHub token in each build.
2. **Does the site or app serve the EU or UK, and do you want a consent banner?** **Default:** no banner now. Treat the audience as US, honor GPC and DNT, and use the `enabled()` hook so a later banner gates visit tracking (and, separately, GA, Pixel and GHL, which load unconditionally today).
3. **How should AllRise's Spree (`allrise-dna-admin`) get the visitors feature?** **Default:** cherry-pick the chat and visitors commits (`984b4a88` to `1cff2e6d`) and the `spree_admin_native` pin onto the fork rather than merging all 1144 upstream commits. The full merge is the cleaner long-term path but a much larger review.
