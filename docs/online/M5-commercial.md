# M5: commerce test boundary, not a launch authorisation

**Status:** public/store and standard builds remain ad-free. No production IDs,
billing, analytics collector, commercial SDK contact, cloud provisioning or
publisher configuration. Mock rewards and purchases are deliberately non-cash,
local to the test process, and separate from collected coins/unlocks, Supabase
wallets and regular records. Relaunch resets the mock wallet and mock receipts.
Authenticated product purchase and restoration across devices require actual
StoreKit/Play Billing integrations; there are none in the mock build.

## SDK decision

| Option | Native availability and tradeoff | Decision |
|---|---|---|
| Google AdMob | Poing v5.1.0 is a third-party Godot plugin with matching 4.8 Android/iOS templates. Rewarded, interstitial and mediation are native SDK concepts; each adapter adds QA. Google supports SSV, paid-event callbacks and aggregate reports. This PR's pinned debug wrapper only asks for Google's rewarded test units, not publisher units. | Keep the one existing bridge. Typecheck is not device playback. Don't add mediation during the pilot. |
| AppLovin MAX | Official [Godot integration](https://support.applovin.com/en/max/godot/overview/integration), [releases](https://github.com/AppLovin/AppLovin-MAX-Godot/releases), rewarded, mediation, S2S and impression-level revenue. Godot 4.8 iOS parity is unverified here. [MAX privacy rules](https://support.applovin.com/en/max/godot/overview/privacy) say not to initialize for known children. | Credible adult-market alternative after actual AdMob data, not alongside the initial SDK. |
| Unity LevelPlay | [SDK catalogue](https://docs.unity.com/grow/levelplay/sdk) documents Android/iOS/native and Unity. No official Godot bridge identified. Using its mediation/reward/revenue features here requires maintaining two native bridges. | Not justified for this build. |

Use [Poing release](https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0),
[Google SSV](https://developers.google.com/admob/android/ssv),
[Android test units](https://developers.google.com/admob/android/test-ads),
[iOS test units](https://developers.google.com/admob/ios/test-ads), and
[AdMob reporting dimensions](https://developers.google.com/admob/api/v1/report-metrics-dimensions).

## Test experiences

The optional Continue is still after a natural local Endless miss and restores
the last safe roof, not a new score. Free restart remains first. Assisted play
never changes standard highs, shares, coin earnings, or ranked replays. Cloud
boards remain **regular only**, not two live ladders. Test Rewards & Add-ons
previews double **base** coins (never repeats regular achievement/challenge
awards), a Midnight scarf preview entitlement and one optional +5 test coins
after earning the Daily completion award. No new mock item is wearable in
the real inventory. A separate screen shows mock purchase confirmation,
test-only balance, restore within the current process and unavailable/no-fill
feedback. Products have $2.99 / $1.99 / $2.99 / $0.99–$2.99 illustrative prices.

Policy is pure, not callable from course generation, score calculation or
jump physics. Uses session run count/duration, natural break, availability,
record delta/roofs for prioritization and prior opt-in choices; no personalized
revenue, fingerprinting or manipulated jumps. It consumes a typed local flag
shape (deliberately no remote endpoint) that an authorized remote-config
adapter can supply later. Defaults: A rewarded only; B minimum 120 seconds,
C minimum 180 seconds; D emphasizes a cosmetic choice. B/C both have first
five rounds free, first five minutes free, ≥180 seconds after a rewarded
impression by default, max two break ads, max three total test impressions.
Interruption is only after the player presses restart at a completed result.
Configuration cannot lower the five-round, five-minute or two-minute floors.
Test purchases can suppress the mock breaks. No banners.

## Live commerce gates

- Google-certified Families SDK/version and age classification must be
  verified for any child/mixed audience. No SDK or telemetry for children
  or unknown age in the first pilot. Mixed targeting on Play would require
  a neutral age screen and Families rules; Apple Kids generally bars
  third-party ads and analytics with narrow exceptions. Don't infer the
  target age from another game. No consent or ATT prompt gate for gameplay.
  [Play Families](https://support.google.com/googleplay/android-developer/answer/9893335),
  [Apple Review](https://developer.apple.com/app-store/review/guidelines/),
  [Apple age ratings](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating).
- Refresh UMP each launch, actual privacy options/revocation entry and
  can-request-ads gate before production SDK use; do not request ATT unless
  actual tracking/IDFA is required and approved. Child/under-age SDK tags
  are distinct and production audience mapping needs review. Document SDK
  manifests and actual data for [App Privacy](https://developer.apple.com/app-store/app-privacy-details/)
  and [Play Data Safety](https://support.google.com/googleplay/android-developer/answer/10144311).
  [Android UMP](https://developers.google.com/admob/android/privacy) /
  [iOS UMP](https://developers.google.com/admob/ios/privacy/gdpr).
- Draft notice: Core play stores progress on-device. Optional online account
  and cloud backup are not needed for play. Verified online scores use minimal
  timing data and player alias. Test ads and mock purchases charge nothing.
  Live notice needs approved controller/contact, country-specific legal review,
  storage/deletion periods, opt-out/deletion workflow, final vendor list and
  exact SDK data collection. Do not publish this as the final privacy policy.
- No fabricated app-ads.txt seller line. After approval, publish the
  publisher-issued entry at the developer website root matching the listing,
  and verify via [AdMob](https://support.google.com/admob/answer/14538460).
- Production SSV: rotated Google key fetch/cache and one-time reservation
  tied to signed placement, app unit, user, award type/amount, rule version,
  expiry and receipt. Await durable idempotent wallet/entitlement commit
  before display, reconcile retries after reconnect. Current SQL/fixture
  accepts **test** receipts only and writes delta zero. Callback route is off.
- StoreKit: verify signed StoreKit transaction and environment/bundle/product,
  reconcile current entitlements and App Store Server Notifications V2.
  Play: verify purchase token server-side, grant only PURCHASED, acknowledge
  verified transactions after commit, reconcile RTDN and voided orders.
  Deduplicate by vendor/environment/original transaction; authorize ownership
  links; make terminal refund win over late retries, and never retract earned
  in-game currency. Actual signed platform flow remains untested.
  [Apple Transaction](https://developer.apple.com/documentation/StoreKit/Transaction) /
  [Play Billing security](https://developer.android.com/google/play/billing/security).
- M4 invariants: guest identity currently RAM-only, so process exit loses it;
  keychain/Android Keystore refresh token store and guest upgrade require
  an actual native/Supabase lifecycle design. PostgreSQL fixture verifies
  the boundary, not real GoTrue/PostgREST; opt-in Supabase staging and
  cross-platform device replay parity are required before shipping ranked.
  No live environment enabled.

## M6 data handoff and experiments

Use the [aggregate contract](monetization-metrics.schema.json); no data is sent
by the currently checked-in build. Dashboard must distinguish mock, SDK-test and
provider reports; estimated provider earnings are not bank receipts. Use only
provider-derived aggregate country and platform data; no ad IDs, fingerprint,
IP geography or client location. Compute ratios with aligned populations:
matched/requests, consented accepts/offers, earns/impressions, recognized
revenue/impressions ×1000, revenue/unique active users, revenue/sessions and
purchase/eligible purchase sessions. Never sum daily unique counts across
formats. Mature exact-day D1/D7/D30 cohort denominators separately;
D30 LTV is cumulative per-install contribution net of variable costs/fees/refunds.
No anonymous-install telemetry by default. Determine aggregation thresholds
and deletion/retention jobs before adding any hosted collection.

Before any real experiment, randomized stable opt-in adult assignment; primary
guardrails D7 drop no greater than 2 percentage points and next-round rate
drop no greater than 5 pp vs A. Also track rounds/session, exits within 60 seconds
of a break and acceptance/completion. Use a pre-set sample size and two full
weekly cycles with mature D7; review mature D30 before rollout. Stop bad
variants, don't let a high eCPM hide high churn. Cohort results are future
aggregate operator input, not live automatic gameplay/offer targeting.

## Model

`python3 tools/backend/monetization_model.py [--rewarded-only]` outputs twelve
simulated USD-month rows and all model inputs in source. 30-day fixed DAU,
eligible share and sessions, opportunity/acceptance/fill/show rates,
two regional eCPM bands and mixes, estimated SSV load, 4×DAU MAU, illustrative
purchase conversion, basket/refunds/fees, and separate worker/DB/infra and
UA budgets. UA is an input spend, not a claim it can acquire or sustain DAU.
No measured installs, CPI/eCPM, retention or revenue, and no labor or tax.
Test model base at 10,000 DAU: about $383/mo ads, about $792 before UA after
modeled costs and IAP, and about −$1,083 with assumed acquisition. Start
rewarded-only and organic; pay for acquisition only after measured cohort
contribution LTV exceeds CPI with margin.

## Expanded QA evidence

- M4 landed on main at merge commit `383c6f6`. Testing included Godot 4.8
  88 unit / 29 UI / 62 Classic / 970 Endless / 39 Daily / 787 ranked checks,
  and local PostgreSQL 17 replay/authorization/parallel transaction tests.
  The first database run started before Godot finished import; the rerun
  with a fresh QA database and completed import passed.
- M5 adds mock A/B boundaries, rollover/duplicates and reversed refund
  ordering to the Godot suite: 52 checks total. Local PostgreSQL signed SSV
  and mock-only purchase transactions pass, including concurrent receipt
  events, role denial, refunded receipt restore and one-owner binding.
- Android preview APK export verifies V2/V3 and requests VIBRATE only
  (no INTERNET). iOS is an unsigned Xcode project ZIP, not an IPA or
  TestFlight. Both use a dedicated test bundle ID. Local Web QA renders the
  new offer screens at 390×844 in Chromium without external requests or
  JavaScript errors. No physical device UI performance or real AdMob/StoreKit/
  Google Play Billing callbacks are claimed.
