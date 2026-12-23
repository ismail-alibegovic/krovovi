# KROVOVI / ROOFTOPS — UI/UX Transformation & Production Handoff Report

**Date:** 2026-12-23  
**Engine:** Godot `4.8.stable.official.6b1d9928d` (GDScript, GL Compatibility renderer, `720×1280` portrait `expand` stretch)  
**Authoritative Spec:** `KROVOVI-UI-UX-MASTER-PROMPT.md`  
**Repository:** `/home/antigravity/ismail-alibegovic/krovovi`

---

## 1. Executive Summary & Design Direction

This transformation elevates **KROVOVI / ROOFTOPS** into a cohesive, original twilight-arcade mobile experience rooted in **Sarajevo, Istanbul, and Paris** architectural heritage — preserving 100% of existing gameplay physics, jump/charge timing, hitboxes, level geometry, scoring, save schemas, progression, localisation (`en` & `bs`), and monetization semantics.

### Core Pillars Delivered
1. **P0 Cat Rendering Defect Eliminated**: Diagnosed and permanently fixed the translucent shadow/puddle artifact appearing beneath/across the paws and belly of white-pawed cats (`calico`, `white`, `siamese`, `tabby`) and bleeding over UI overlays, without regressing `black` or `orange` or disabling shadows globally.
2. **Original App Icon & Launch Branding**: Designed 3 original icon concepts (*Rooftop Explorer*, *Golden Leap*, *Little Traveller*), evaluated them across 16–128 px on light/dark home screens and platform masks, and wired the winning 1024×1024 **Rooftop Explorer** master into Godot project config, splash branding, Web/PWA (`192`, `512`, `maskable-512`, `apple-touch-icon`, `index.icon.png`), iOS (`export_presets.cfg` — 10 icon slots), and Android (`export_presets.cfg` — main + adaptive background/foreground/monochrome layers).
3. **Unified Architectural Twilight Design System (`UiTokens`)**: Centralized palette, semantic states, spacing/radius/motion tokens, per-city atlas palettes (`sarajevo`, `istanbul`, `paris`), GPU-native radial gradient helper (`UiTokens.draw_radial_fan`), and global `reduced_motion` support.
4. **Screen-by-Screen Cohesive Redesign**:
   - **Home (`MainMenu`)**: Quiet atmospheric top bar (city badge, snug coin wallet, Settings gear), refined editorial `KROVOVI / ROOFTOPS` crest, unobstructed living rooftop stage with grounded cat shadow and tap-to-pet sparkles, Journey-first play hierarchy (`Journey` Primary → `Endless` Secondary with contextual Endless best), and a restrained 4-tile bottom dock with a subtle notification dot on Daily Gift.
   - **Journey (`JourneyScreen` + `JourneyMap`)**: Three genuinely distinct illustrated travel atlases — **Sarajevo** (valley hills, Trebević ridge, Miljacka + stone bridges, hipped Bosnian roofs, Sebilj, minarets), **Istanbul** (Bosphorus strait, ferry & gulls, Galata Tower, Ottoman domes & minarets), **Paris** (Montmartre, Sacré-Cœur, Eiffel Tower, Notre-Dame, Seine & bridges, Haussmann zinc mansard roofs) — with non-clipping clamped level title pills, distinct lantern (5/10/15) vs. stamped postcard (20) milestones, per-city scroll memory, and a responsive collapsible level detail sheet.
   - **Collection / Wardrobe (`CollectionScreen`)**: Converted from a cramped centered `< 01 / 06 >` modal to a full-screen interactive wardrobe featuring a live rooftop preview stage (tap-to-pet, swipe to browse, bottom contrast scrim), scrollable 3-column illustrated `CollectionCard` grid with real cat/city/scarf/trail visuals and semantic lock/equipped badges, preview-before-buy, and a clean `✓ Equipped` status pill replacing the old disabled CTA.
   - **Gameplay Atmosphere & HUD (`Backdrop`, `street_floor.gdshader`, `Hud`)**: Replaced concentric `draw_circle` sun/halo onion bands with smooth GPU triangle-fan radial gradients (`RenderingServer.canvas_item_add_triangle_array`), added atmospheric distance softening & twilight valley mist to the street shader so foreground rooftops pop cleanly, and added a subtle adaptive top HUD scrim.
   - **Pause & Dedicated Settings (`PauseMenu`, `SettingsScreen`)**: Extracted audio, haptics, language, and the new **Reduced Motion** toggle into a dedicated `SettingsScreen` reachable from both Home and Pause; reduced Pause to a calm, compact card (`Resume`, `Restart`, `Settings`, `Main menu`).
   - **Secondary Screens (`GameOverScreen`, `JourneyResultScreen`, `CompletionScreen`, `DailyRewardScreen`, `ChallengeScreen`, `ShopScreen`, `PostcardScreen`)**: Unified under `UiTokens`, smooth rounded cards without highlight artifacts, tap-to-skip star celebration, owned SKU checkmarks, and full `reduced_motion` compliance.

---

## 2. P0 Cat Rendering Defect — Root Cause, Fix & Verification

### Root Causes Identified
1. **Z-Order Inversion in `scripts/gameplay/cat_shadow.gd`**: `CatShadow._ready()` hardcoded `z_index = 2900`, overwriting `shadow.z_index = 990` assigned in `game.gd`. Because `Cat` renders at `z_index = 1000` and modal overlays render at `z_index = 2100`, the shadow drew **on top of the cat's paws and belly** (conspicuous dark smears on white-pawed `calico` and `white` cats against cool Paris zinc roofs) AND **on top of the Pause menu** (visible in baseline `12-pause.png`).
2. **Oversized Uncentered Contact Shape**: `CatShadow` previously drew three large flat dark ellipses (up to 58 px radius) centered at `Vector2.ZERO`, protruding ahead of the front paws instead of hugging all four paws.
3. **Portrait Asset Artifacts**: All six portrait textures (`assets/art/cats/{midnight,ginger,snow,luna,milo,sultan}.png`) had baked beige studio shadow puddles under the paws, and `assets/art/cats/snow.png` had a corrupted alpha mask missing part of its forehead/right ear.

### Fixes Implemented
- [`scripts/gameplay/cat_shadow.gd`](../scripts/gameplay/cat_shadow.gd): Locked `z_index = 990` (strictly below `Cat` `1000` and above rooftops `<= 880` / destination marker `985`); added `facing` support; replaced the 3 harsh ellipses with a subtle 14-step feathered isometric contact shadow centered beneath all four paws (`offset_x = -9.5 * facing * s`).
- [`scripts/gameplay/game.gd`](../scripts/gameplay/game.gd): Synced `shadow.facing` during `_face_next_jump()` and `_launch_jump()`.
- [`assets/art/cats/{midnight,ginger,snow,luna,milo,sultan}.png`](../assets/art/cats/): Regenerated cleanly from each cat's clean pose sprite (`assets/art/poses/<cat>/01-idle.png`) with tight cropping and 6 px transparent padding — removing baked puddles and restoring `snow.png`'s ear/forehead alpha.
- [`tests/ui_smoke.gd`](../tests/ui_smoke.gd): Added permanent z-order regression assertion (`roof_top < shadow.z_index < cat.z_index < pause_menu.z_index`).

### Verification Evidence
- Side-by-side Paris rooftop verification across all 6 cats (`black`, `orange`, `white`, `calico`, `siamese`, `tabby`): [`docs/screenshots/redesign/p0_cat_shadow_before_after.png`](screenshots/redesign/p0_cat_shadow_before_after.png)
- Pause modal before/after showing zero shadow bleed over UI: [`docs/screenshots/redesign/before_after_comparison.png`](screenshots/redesign/before_after_comparison.png)
- Automated tests: `CAT_INTEGRATION` (119/119 passed) + `UI_SMOKE` z-order check (passed).

---

## 3. Original App Icon & Platform Integration

### Concepts Explored & Selection Rationale
Three original visual directions were generated and evaluated side-by-side:
- **Concept A — Rooftop Explorer (Selected)**: Warm terracotta roof ridge in the lower third, crisp dark-cat silhouette with warm amber eyes and a terracotta scarf perched calmly against a luminous sunset moon/sun disc and old-town silhouette (minaret, dome, chimney) under a midnight twilight sky. Chosen for superior small-size legibility (16–48 px), authentic KROVOVI subject matter (cat + rooftop + twilight city), clean safe-zone margin inside iOS squircle and Android circular/adaptive masks, and zero text/clutter.
- **Concept B — Golden Leap**: Dynamic mid-air leaping cat silhouette over twilight rooftops against a sunset disc. Strong motion feel, but slightly thinner silhouette strokes at 16–32 px.
- **Concept C — Little Traveller**: Close-up portrait of the travelling cat wearing a scarf with twilight city horizon behind. Charming up close, but loses the rooftop jumping story at home-screen scale.

### Size & Mask Verification
Evaluated at `16`, `32`, `48`, `64`, and `128 px` on both light and dark home-screen backgrounds, plus iOS squircle, Android circle, PWA maskable safe zone, Android adaptive foreground/background layers, and Android themed monochrome silhouette:
- QA Contact Sheet: [`docs/screenshots/redesign/p0_app_icon_qa_sheet.png`](screenshots/redesign/p0_app_icon_qa_sheet.png)

### Integrated Platform Assets
| Target | Files Updated / Added | Configuration Wired |
|---|---|---|
| Master & Godot Project | `assets/ui/icon_1024.png` (1024×1024 full-bleed PNG) | `project.godot` (`config/icon`) |
| Boot Splash | `assets/ui/splash.png` (circular emblem on `#101827`) | `project.godot` (`boot_splash/image`) |
| Web / PWA | `web/icon-192.png`, `web/icon-512.png`, `web/icon-maskable-512.png`, `web/manifest.webmanifest`, `tools/postprocess_web.py` → exported to `builds/web/` (`index.icon.png`, `index.apple-touch-icon.png`, `icon-*.png`, `manifest.webmanifest`, `index.html`) | `export_presets.cfg` `[preset.0.options]`, `tools/build_web.sh` |
| iOS | `assets/ui/icons/ios_{app_store_1024,iphone_180,iphone_120,ipad_167,ipad_152,spotlight_80,settings_87,settings_58,notification_60,notification_40}.png` | `export_presets.cfg` `[preset.1.options]` |
| Android | `assets/ui/icons/android_{main_192,adaptive_bg_432,adaptive_fg_432,adaptive_mono_432}.png` | `export_presets.cfg` `[preset.2.options]` |

---

## 4. Files, Components & Assets Changed

### New Files
- `scripts/ui/ui_tokens.gd` — Design tokens, city atlas themes, spacing/radius/motion constants, `reduced_motion()` helpers, GPU triangle-fan radial gradient (`UiTokens.draw_radial_fan`).
- `scripts/ui/settings_screen.gd` — Dedicated Settings modal (Music, Effects, Haptics when supported, Reduced Motion, Language).
- `tests/visual/redesign_gallery.gd` & `tests/visual/redesign_gallery.tscn` — Reusable 19-screen visual QA harness covering Home, Settings, Daily Gift, Shop, Wardrobe (all 4 tabs), Journey (all 3 cities + collapsed + locked), Journal, Gameplay (all 3 cities), Pause, and Game Over across languages and viewports.
- `assets/ui/icon_1024.png` & `assets/ui/icons/*.png` — Master + iOS + Android platform icon sets.
- `docs/screenshots/redesign/*.png` — Curated before/after and QA evidence captures.

### Modified Core & UI Scripts
- **Gameplay & Rendering**: `scripts/gameplay/cat_shadow.gd`, `scripts/gameplay/game.gd`, `scripts/gameplay/backdrop.gd`, `scripts/gameplay/street_floor.gdshader`.
- **Systems & Localization**: `scripts/systems/save_data.gd` (added backwards-compatible `"reduced_motion": false`), `localization/en.json`, `localization/bs.json` (15 matched keys including full Bosnian diacritics).
- **UI Architecture**: `scripts/ui/main.gd`, `scripts/ui/main_menu.gd`, `scripts/ui/journey_screen.gd`, `scripts/ui/journey_map.gd`, `scripts/ui/collection_screen.gd`, `scripts/ui/hud.gd`, `scripts/ui/pause_menu.gd`, `scripts/ui/settings_panel.gd`, `scripts/ui/game_over_screen.gd`, `scripts/ui/journey_result_screen.gd`, `scripts/ui/completion_screen.gd`, `scripts/ui/daily_reward_screen.gd`, `scripts/ui/challenge_screen.gd`, `scripts/ui/shop_screen.gd`, `scripts/ui/postcard_screen.gd`, `scripts/ui/soft_button.gd`, `scripts/ui/card_panel.gd`, `scripts/ui/modal_overlay.gd`, `scripts/ui/full_screen_page.gd`.
- **Tests & Build Pipeline**: `tests/ui_smoke.gd`, `tools/postprocess_web.py`, `project.godot`, `export_presets.cfg`, `web/manifest.webmanifest`, `web/icon-*.png`, `builds/web/*`.

---

## 5. Build, Test, Visual QA & Web Verification Results

### 5.1 Automated Godot Test Suite
Command:
```bash
GODOT_BIN=/home/antigravity/.local/godot/godot bash tools/run_tests.sh
```
Result: **Exit code 0 — All 12 suites passed, 0 failures, 0 script errors, 0 triangulation warnings.**
- Unit tests: `125 tests, 125 passed, 0 failed, 50,775 assertions (3,541 ms)`
- UI smoke: `115 checks, 0 failed` (includes new tab non-overlap, SettingsScreen, Reduced Motion, and cat-shadow z-order assertions)
- Integration autopilot: `70 checks, 0 failed`
- Endless seeded integration: `1,691 checks, 0 failed`
- Daily scene integration: `39 checks, 0 failed`
- Ranked replay parity: `787 checks, 0 failed`
- All six cats key poses: `119 checks, 0 failed`
- Charge timing (deterministic): `260 checks, 0 failed`
- Charge clock (stalls): `16 checks, 0 failed`
- Charge realtime: `20 checks, 0 failed`
- Web E2E probe parity: `304 checks, 0 failed`
- Decor lifecycle & Endless streaming: `865 checks, 0 failed`
- Monetization offline mock: `60 checks, 0 failed`
- Ledge-grab Paw Save: `22 checks, 0 failed`

### 5.2 Exported Web Release Build & Chromium WebGL Smoke Test
Command:
```bash
GODOT_BIN=/home/antigravity/.local/godot/godot bash tools/build_web.sh
```
Result: **Exit code 0** (`builds/web/`, 46 MB raw):
- `index.html`: `10,345 bytes` (post-processed with `#101827` theme, PWA links, mobile touch guards)
- `index.js`: `282,807 bytes raw` / `70,190 bytes gzip`
- `index.pck`: `13,038,340 bytes raw` / `12,560,894 bytes gzip`
- `index.wasm`: `32,012,415 bytes raw` / `9,564,619 bytes gzip`

Headless Chromium (`390×844 @ 2x DPR`, mobile touch, SwiftShader WebGL) smoke test against locally served `builds/web/index.html?e2e=1`:
- Cold boot to `window.krovoviE2E.screen === "menu"`: **`0.77 s`**
- Manifest (`theme_color: "#101827"`, 3+ icon entries): **PASS**
- Asset HTTP status (`manifest.webmanifest`, `icon-192.png`, `icon-512.png`, `icon-maskable-512.png`, `index.icon.png`, `index.apple-touch-icon.png`): **All HTTP 200**
- Console errors: **`0`** | Failed network requests: **`0`**
- Live WebGL capture: [`docs/screenshots/redesign/after_web_chromium_home.png`](screenshots/redesign/after_web_chromium_home.png)

### 5.3 Visual QA Coverage & Bugs Caught During Inspection
All 19 screens in `tests/visual/redesign_gallery.tscn` were rendered and inspected at full resolution across:
- `720×1280` English (`en`) & Bosnian (`bs`)
- `390×844` Small phone (iPhone-class portrait)
- `900×1200` Tablet (3:4 aspect)

Defects caught during visual inspection and resolved before final test pass:
1. Keyhole polygon fan triangulation errors (`ERROR: Invalid polygon data, triangulation failed.`) in `backdrop.gd`, `main_menu.gd`, `postcard_screen.gd`, and `journey_map.gd` → fixed permanently via `UiTokens.draw_radial_fan` using `RenderingServer.canvas_item_add_triangle_array`.
2. `SoftButton` default `custom_minimum_size = Vector2(240, 72)` causing horizontal tab overlap on `CollectionScreen` & `JourneyScreen` and tight vertical spacing above `Endless best` on `MainMenu` → cleared minimum sizes on responsive tabs/buttons and added permanent non-overlap assertions to `tests/ui_smoke.gd`.
3. Angular trapezoid top highlight clipping on `CardPanel` corners → replaced with smooth specular rim highlight tucked inside corner radius.
4. `WalletChip` excess right padding on Home → measured coin string dynamically.
5. `Collection` dock icon resembling a padlock at small size → redrawn as stylized cat-head silhouette.
6. Bosnian `Isključeno` tight fit inside `SettingsPanel` toggle pills → widened pills to `146 px` (`font_size = 20`).
7. Intermediate Journey milestones (levels 5/10/15) showing envelopes instead of lanterns → differentiated lantern vs. level-20 stamped postcard icons.

### 5.4 Curated Visual Evidence Inventory (`docs/screenshots/redesign/`)
- `before_after_comparison.png` — Side-by-side Before → After for Home, Collection, Pause, Gameplay
- `p0_cat_shadow_before_after.png` — Before → After Paris rooftop verification across all 6 cats
- `p0_app_icon_qa_sheet.png` — App icon concepts, 16–128 px legibility, light/dark backgrounds, platform masks
- `after_web_chromium_home.png` — Live exported WebGL build in Chromium (`390×844 @ 2x`)
- `after_home_en.png`, `after_home_bs.png`, `after_settings.png`, `after_wardrobe_calico.png`
- `after_journey_sarajevo.png`, `after_journey_istanbul.png`, `after_journey_paris.png`
- `after_gameplay_sarajevo.png`, `after_gameplay_istanbul.png`, `after_gameplay_paris.png`, `after_pause.png`

---

## 6. Genuine Limitations & Explicit Gaps

1. **Missing Owner Reference Screenshots**: The upload directory (`/home/antigravity/upload/6bf42385-6be7-4f53-bb2a-8fde6be22641/`) contained only `KROVOVI-UI-UX-MASTER-PROMPT.md`; the eight `.webp` screenshots referenced in Section 1 (`IMG_9775.webp`..`IMG_9781.webp`, `Screenshot 2026-12-23 at 01.14.04.webp`) were not present in the environment or repository. Baseline captures were generated directly from the live pre-redesign game (`tests/visual/ui_gallery.tscn` and `tests/visual/city_tour.tscn`) to reproduce every documented issue, including the exact Paris calico/white cat shadow artifact.
2. **Physical Mobile Hardware & Native Binary Exports**: This container runs headless Linux x86_64 without macOS/Xcode, Android SDK/Gradle, or physical iOS/Android phones. While all iOS and Android icon assets and `export_presets.cfg` entries are wired and verified at pixel level, compiling `.ipa` / `.aab` binaries and testing on real iPhone/Android GPUs, touchscreens, hardware haptics, and iOS Safari WebKit must be performed on target devices.
3. **Real-Device Audio & Frame Timing**: Headless Linux uses the dummy ALSA audio driver and software Mesa `llvmpipe` / Chromium SwiftShader rendering. Real-device audio playback, WebKit audio unlock, and 60 FPS GPU frame pacing could not be hardware-measured here (automated charge timing and streaming draw stability passed under deterministic fixed-step and wall-clock stall harnesses).

---

## 7. Section 17 Acceptance Checklist

| Requirement | Status | Evidence / Notes |
|---|---|---|
| Cat rendering/shadow defect diagnosed, fixed, verified across all cat variants including calico without breaking first two cats | **PASS** | Root cause fixed in `cat_shadow.gd`, `game.gd`, `assets/art/cats/*.png`; verified in `p0_cat_shadow_before_after.png`, `CAT_INTEGRATION` (119/119), `UI_SMOKE` z-order check |
| Original app icon designed (≥3 concepts), tested at multiple sizes & masks, integrated into all supported platform targets | **PASS** | 3 concepts evaluated (`p0_app_icon_qa_sheet.png`); winning Rooftop Explorer 1024×1024 master integrated into `project.godot`, `splash.png`, Web/PWA (`builds/web/`), iOS (10 slots), Android (main + 3 adaptive layers) |
| Home screen feels like a cohesive living game world with clear hierarchy and no visual clutter | **PASS** | Verified in `after_home_en.png`, `after_home_bs.png`, `after_web_chromium_home.png`, and `before_after_comparison.png` |
| Journey map displays distinct city artwork & palettes for Sarajevo, Istanbul, and Paris with legible non-clipping labels & collapsible detail sheet | **PASS** | Verified in `after_journey_sarajevo.png`, `after_journey_istanbul.png`, `after_journey_paris.png`, collapsed & locked states, plus `UI_SMOKE` non-overlap check |
| Collection redesigned as full-screen interactive wardrobe with visual cards, clear equipped/locked/preview states, and no repetitive disabled CTA | **PASS** | Verified in `after_wardrobe_calico.png` and all 4 tabs (`Cities`, `Cats`, `Scarves`, `Trails`) across `720×1280`, `390×844`, `900×1200`, EN & BS |
| Gameplay visuals improved (sky gradients without onion bands, environmental depth, HUD scrim) without changing core mechanics/hitboxes/controls | **PASS** | Verified in `after_gameplay_{sarajevo,istanbul,paris}.png`; all gameplay physics/charge/endless/ranked/ledge-save suites pass 100% |
| Pause & Settings separated cleanly; Settings includes Reduced Motion; secondary screens visually cohesive | **PASS** | Verified in `after_pause.png`, `after_settings.png`, Shop, Daily Gift, Game Over, Journal, and `UI_SMOKE` reduced_motion check |
| App built, launched, visually verified at multiple sizes and both languages (`en` & `bs`), automated suites pass with 0 regressions | **PASS** | 12/12 Godot suites passed (0 failures); Web release built & verified in headless Chromium (`0.77 s` boot, 0 console/network errors); EN, BS, `390×844`, `720×1280`, `900×1200` visually inspected |
| Physical iOS/Android device QA, native `.ipa`/`.aab` export, real-device audio/haptics & 60 FPS GPU profiling | **NOT TESTED** | Linux container lacks Xcode, Android SDK, hardware GPU, audio device, and physical phones (documented in Section 6) |

---

## 8. Commands to Run, Build & Test Locally

```bash
# 1. Run all 12 automated Godot test suites
GODOT_BIN=/path/to/godot bash tools/run_tests.sh

# 2. Rebuild the Web/PWA release export into builds/web/
GODOT_BIN=/path/to/godot bash tools/build_web.sh

# 3. Capture the 19-screen redesign visual QA gallery (EN or BS, any resolution)
/path/to/godot --path . --resolution 720x1280 --fixed-fps 60 \
  res://tests/visual/redesign_gallery.tscn -- --lang=en --out=/tmp/krovovi_qa_en

# 4. Serve the exported Web build locally for browser / device testing
python3 -m http.server 8080 --directory builds/web
```
