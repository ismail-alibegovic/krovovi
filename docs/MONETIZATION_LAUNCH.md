# KROVOVI — Commercial Monetization & Launch Guide

This guide explains how KROVOVI's hybrid monetization stack (**Rewarded Ads + Respectful Interstitials + High-Value In-App Purchases**) is configured for **Android (Google Play)**, **iOS (App Store)**, and **Web (AdSense H5 / Poki / CrazyGames / Stripe)**.

---

## 1. Revenue Architecture (Hybrid Casual Best Practice)

### Rewarded Video Placements (Opt-In, High eCPM, High Retention)
1. **Second Chance / Continue** — Offered after falling on roof ≥ 1 in **Endless** (assisted practice, never contaminates regular/ranked leaderboards) and **Journey** (lets players finish a hard handcrafted level without restarting from roof 1).
2. **2× Run Coins** — Offered on the result screen after Endless, Journey, Classic, or Bonus runs that earned coins; doubles base coins directly into the player's persistent wallet.
3. **7-Day Daily Gift 2×** — Players claim free escalating daily coins (Day 1: +15 → Day 7: +150 + exclusive *Ottoman Gold Scarf*), with an optional video button to double today's reward.
4. **Lucky Lantern (Shop Free Coins)** — +25 free coins per video in the Shop, capped at 5/day (125 coins/day max) so the coin economy stays healthy.
5. **Try Before You Buy (Collection)** — Watch 1 rewarded video to test any locked Cat, City, Scarf, or Jump Trail for 1 Endless run.

### Respectful Natural-Break Interstitials
- Never shown during gameplay, never during Journey levels, never in the first 5 rounds or first 5 minutes, minimum 120–150s cooldown, minimum 180s grace after any rewarded video, max 2 per session.
- **Permanently removed** when the player buys **Starter Pack ($1.99)**, **Remove Break Ads ($2.99)**, or **Founder's Complete Edition ($7.99)**.

### In-App Purchase Catalog (`scripts/monetization/store_catalog.gd`)
| Internal SKU | Store Product ID | Price | Type | Contents |
|---|---|---|---|---|
| `starter_pack` | `com.ismailalibegovic.krovovi.starter_pack` | $1.99 | Non-consumable | Remove Ads + 400 Coins + Baščaršija Ruby Scarf + Amber Sparks Trail |
| `remove_interstitial` | `com.ismailalibegovic.krovovi.remove_ads` | $2.99 | Non-consumable | Remove Break Ads Forever + 100 Coins |
| `city_pack` | `com.ismailalibegovic.krovovi.grand_tour` | $2.99 | Non-consumable | Unlock Istanbul & Paris (Endless) + Open All Journey Chapters + Royal Gold Trail |
| `cosmetic_pack` | `com.ismailalibegovic.krovovi.wardrobe_pack` | $3.99 | Non-consumable | All 6 Cat Coats + 4 Luxury Scarves + Moonlight Stardust Trail |
| `founder_bundle` | `com.ismailalibegovic.krovovi.founder_edition` | $7.99 | Non-consumable | Remove Ads + All Cities, Cats, Scarves & Trails + 1,000 Coins |
| `coins_small` | `com.ismailalibegovic.krovovi.coins_150` | $0.99 | Consumable | 150 Coins |
| `coins_medium` | `com.ismailalibegovic.krovovi.coins_550` | $2.99 | Consumable | 550 Coins (+22% bonus) |
| `coins_large` | `com.ismailalibegovic.krovovi.coins_1500` | $6.99 | Consumable | 1,500 Coins (+50% bonus) |

---

## 2. Going Live on Android & iOS

1. **Create Store Products**: Register the 8 `store_id` SKUs above in **Google Play Console → Monetize → In-app products** and **App Store Connect → In-App Purchases**.
2. **Install Native Plugins**:
   - **AdMob**: Install [Poing Godot AdMob Plugin v5.1.0](https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0) and copy `tools/admob-test/driver.gd.template` to `addons/krovovi_admob_test/driver.gd`.
   - **Android Billing**: Enable `GodotGooglePlayBilling` (v2+) in the Android Gradle build (`export_presets.cfg`).
   - **iOS Billing**: Enable Godot's official `InAppStore` iOS plugin in the iOS export preset.
3. **Create `krovovi-monetization.cfg`** from `krovovi-monetization.cfg.example` and paste your live AdMob Rewarded & Interstitial Ad Unit IDs (debug builds automatically stay on Google's official sample test units).
4. **Publish `app-ads.txt`** at your developer domain root with your Google AdMob Publisher ID.
5. **Deploy Supabase Migration**: Run `supabase/migrations/20261222120000_krovovi_commerce_live.sql` and wire `supabase/functions/krovovi/commerce.mjs` for server-side receipt validation & AdMob SSV.

---

## 3. Going Live on Web (AdSense H5 / Poki / CrazyGames / Stripe)

`web/monetization_bridge.js` is bundled automatically by `tools/build_web.sh`:
- **Google AdSense H5 Games Ads**: Add your AdSense H5 `<script>` tag to `builds/web/index.html`; `window.KrovoviAds` automatically detects `window.adBreak`.
- **Poki / CrazyGames**: Include their portal SDK script; `window.KrovoviAds` automatically routes `rewarded` and `interstitial` breaks to `PokiSDK` or `CrazyGames.SDK`.
- **Web Checkout (Stripe / LemonSqueezy)**: Set `window.KROVOVI_COMMERCE_CONFIG = { checkoutUrls: { starter_pack: "https://buy.stripe.com/..." } }` or attach a custom `checkoutHandler(sku, storeId)` before loading `monetization_bridge.js`.
- **Interactive Local Demo**: Open the Web build with `?commerce_demo=1` to preview rewarded videos, 2× coin bonuses, Journey continues, and instant sandbox IAP checkout locally with zero external requests.
