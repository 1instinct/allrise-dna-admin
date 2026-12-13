# Identity check: AllRise-Bare Spree token

Static check only (no live login).

1. `AllRise-Bare/src/utils/useSpreeToken.ts`: the app obtains `spree_token` from `POST {API_URL}/api/v1/spree/provision` (authorized with the AllRise JWT), stores it in SecureStore (`spreeToken`) and in the Recoil atom `spreeTokenState` (`src/atoms/spreeToken.ts`).
2. `AllRise-Bare/src/utils/spree.ts`: every Spree call sends it as `Authorization: Bearer <token>` against `${SPREE_URL}/api/v2/storefront` (products, cart, checkout, `PATCH /account`), so it is used as a Spree storefront bearer token acting as the logged-in user.
3. Not verifiable statically: the server code behind `/spree/provision` is not in allrise-api, case-mgmt or dna-admin as checked out, so that the token is a Doorkeeper OAuth access token (rather than another bearer scheme) is inferred from client usage only.
4. Follow-up: confirm with a live `curl -H "Authorization: Bearer <token>" $SPREE_URL/api/v2/storefront/account` before relying on user identity in Task 7+ integration.
