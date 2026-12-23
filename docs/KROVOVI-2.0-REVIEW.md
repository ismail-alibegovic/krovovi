# KROVOVI 2.0 — Prototype Review, Test Evidence & Human Playtest Kit

**Experimental Branch:** `feature/krovovi-2.0-gameplay-evolution`  
**Verified Baseline:** `origin/main` @ `43266ba5cef361e666d6b0ac45304682fc3338bd` (v1.3.1, build 14)  
**Environment:** Ubuntu 24.04 x86_64 container, Godot `4.8.stable.official.6b1d9928d`, `xvfb-run` + Mesa `llvmpipe` (software OpenGL 4.5 Compatibility), dummy ALSA audio driver.  
**Release Status:** **EXPERIMENTAL PROTOTYPE — NOT COMMERCIALLY READY.** All automated technical gates pass; human playtest and physical iPhone 15 Pro GPU/touch verification gates remain **PENDING**.

---

## 1. Summary of Changes

- **Playable 5-level Sarajevo 2.0 Chapter (`scripts/v2/`):**
  - `v2_catalog.gd`, `v2_level.gd`, `v2_step.gd`, `v2_objective.gd`, `roof_flow.gd`, `v2_book.gd`
  - Five distinct levels (`v2_sarajevo_01..05`): *First Paws*, *Above the Mahala*, *Golden Hour*, *Between the Minarets*, *Lanterns over Baščaršija* with elevation step-ups (`0.0 → +0.85`), fading ground-projected charge guide, Roof Flow (tiers 0–4), off-center Copper Charms, orthogonal diamond route branching (`Safe Roof` vs `Risk Shortcut ★`), interactive Night Bazaar Lanterns, and a stylized Sebilj pavilion finale.
- **Visual World & Expressive Polish:**
  - `v2_diorama_layer.gd` (hillside hipped-roof Bosnian houses with limestone plaster, stone plinths, timber eaves, framed warm/shuttered windows, *avlija* stone courtyards, cypress/linden groves, overhead bazaar festoons), `v2_world_overlay.gd` (walkable rim highlight, pulsing reticle, fading exact-physics charge guide, Safe/Risk★ branch markers, hovering charms, interactive lanterns, Sebilj finale), `cat.gd` (Roof Flow golden aura + landing/takeoff squash), `audio_manager.gd` (4 new harmonic cues).
- **UI, Entry Points, Isolation & Localization:**
  - `v2_hud_bar.gd`, `v2_chapter_screen.gd` (local cat naming + 5 Sarajevo keepsakes + 5 level cards), `v2_result_screen.gd` (actionable miss coaching + instant free retry on fall; personalized cat celebration + 3 stars on clear).
  - Non-destructive entry points on `MainMenu` (compact `★ KROVOVI 2.0 · Sarajevo` pill below subtitle) and `JourneyScreen` (`2.0 Preview` button).
  - Optional `"Charge landing guide"` (`v2_charge_guide`) Settings toggle in `save_data.gd`, `settings_panel.gd`, `settings_screen.gd`.
  - Isolated `krovovi2` section in `ProgressionStore` (`progression_store.gd`, `collection.gd`); zero legacy `Save`, `JourneyBook`, Endless, Shop, or Ranked mutations.
  - 72 matching `v2.*` EN & BS localization keys (`localization/en.json`, `localization/bs.json`).
- **Tuning Synchronization & Tests:**
  - Synchronized `tools/gen_journey.py` to parse live `resources/tuning/jump_tuning.tres` (`charge_exponent = 1.06`) and updated `docs/TUNING.md`.
  - Added `tests/unit/test_krovovi_v2.gd` (6 unit test methods), `tests/v2_integration.gd` + `tests/v2_integration.tscn` (45 scene-level integration checks across all 5 levels, EN/BS, and legacy isolation), and `tests/visual/v2_capture.gd` / `.tscn`.

---

## 2. Automated Verification Results

Executed via `GODOT_BIN=/home/antigravity/.local/godot/godot bash tools/run_tests.sh` (plus post-polish re-run of unit, UI smoke, V2 integration, and `python3 tools/gen_journey.py --check`):

| # | Suite | Status | Exact Result | Notes |
|---|---|---|---|---|
| 1 | Unit tests (`tests/test_runner.tscn`) | **PASS** | `131/131` passed, `0` failed (`51,511` assertions) | Includes 6 new `test_krovovi_v2.gd` tests + all 125 legacy tests |
| 2 | UI smoke (`tests/ui_smoke.tscn`) | **PASS** | `116/116` checks, `0` failed | Confirms all legacy menu/screen/HUD contracts intact |
| 3 | Integration autopilot (`tests/autopilot.tscn`) | **PASS** | `70/70` checks, `0` failed | Legacy gameplay loop |
| 4 | Endless seeded integration (`tests/endless_integration.tscn`) | **PASS** | `1,691/1,691` checks, `0` failed | Fixed 60 FPS |
| 5 | Daily scene integration (`tests/challenge_integration.tscn`) | **PASS** | `39/39` checks, `0` failed | Fixed 60 FPS |
| 6 | Ranked replay parity (`tests/ranked_integration.tscn`) | **PASS** | `787/787` checks, `0` failed | Deterministic replay parity preserved |
| 7 | All six cats poses (`tests/cat_integration.tscn`) | **PASS** | `119/119` checks, `0` failed | All 6 cats & states |
| 8 | Charge timing (`tests/charge_timing.tscn`) | **PASS** | `260/260` checks, `0` failed | Controlled clock |
| 9 | Charge clock stalls (`tests/charge_clock.tscn`) | **PASS** | `16/16` checks, `0` failed | Wall-clock stall handling |
| 10 | Charge realtime (`tests/charge_realtime.tscn`) | **PASS** | `20/20` checks, `0` failed | Real engine loop (`steady diff -0.8 ms`; `250 ms stall diff +0.0 ms`) |
| 11 | Web E2E probe (`tests/e2e_probe_check.tscn`) | **PASS** | `304/304` checks, `0` failed | Probe/game landing agreement |
| 12 | Decor lifecycle (`tests/decor_lifecycle.tscn`) | **PASS** | `865/865` checks, `0` failed | `0` prop pops across 9 city/seed runs |
| 13 | Monetization offline mock (`tests/monetization_qa.tscn`) | **PASS** | `60/60` checks, `0` failed | Offline mock only |
| 14 | Ledge-grab Paw Save (`tests/ledge_save_qa.tscn`) | **PASS** | `22/22` checks, `0` failed | Near-edge save preserved |
| 15 | **KROVOVI 2.0 Integration (`tests/v2_integration.tscn`)** | **PASS** | **`45/45` checks, `0` failed** | All 5 Sarajevo 2.0 levels, fading guide, coaching, charms, Flow, branches, lanterns, Sebilj, EN/BS, zero legacy mutation |
| 16 | Legacy Journey validator (`python3 tools/gen_journey.py --check`) | **PASS** | `60/60` levels valid | Synchronized to live `charge_exponent = 1.06` |
| — | Playwright live WebGL2 browser test | **BLOCKED** | Not run | Headless Linux container lacks GPU WebGL2 / Playwright Chromium install |
| — | Physical iPhone 15 Pro Xcode build & 10-min perf test | **BLOCKED** | Not run | Linux container lacks macOS/Xcode and physical iOS hardware |
| — | Real human playtest (5–10 testers) | **PENDING** | Not run | Ready-to-run playtest kit provided in §6 below |

---

## 3. Before / After Visual Evidence & Render Telemetry

> **Transparency note:** All screenshots below are **simulated/autopilot captures** rendered via `tests/visual/v2_capture.tscn` under `xvfb-run` + Mesa `llvmpipe` (CPU-only software rasterizer on Ubuntu 24.04 x86_64). Software FPS (`2–10 FPS`) reflects CPU rasterization only and does **not** represent mobile GPU performance. Draw-call and primitive counts are authentic Godot `Performance` engine counters.

### 3.1 Side-by-Side Comparison (`585×1266` iPhone 15 Pro Aspect Ratio, EN)

| Moment | Baseline (`43266ba`, v1.3.1) | KROVOVI 2.0 (`feature/krovovi-2.0-gameplay-evolution`) | Key Observed Improvement |
|---|---|---|---|
| **Home / Entry** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_journey_map.png` | `docs/screenshots/krovovi2/v2_585x1266_en/v2_home.png` & `v2_chapter.png` | Non-destructive `★ KROVOVI 2.0 · Sarajevo` pill; chapter hub with Cat Name input, 5 keepsakes, and 5 distinct mechanic cards |
| **Level 1 Charging** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_sarajevo_01_charging.png` (`3,664` draws, `78,945` prims) | `docs/screenshots/krovovi2/v2_585x1266_en/v2_sarajevo_01_charging.png` (`3,871` draws, `81,164` prims) | Ground-projected fading charge arc & target reticle, live objective pills (`☆ Perfect 0/2`, `☆ Score 0/9`), wrapped prompt, hillside Bosnian houses replacing empty cobble expanse (`+207` draws / `+2.8%` prims) |
| **Miss Coaching** | *(Legacy fall modal with coin/ad continue)* | `docs/screenshots/krovovi2/v2_585x1266_en/v2_result_fall.png` | Actionable tip (`Hold a little longer to clear the gap.`) + instant free primary `Try again` button |
| **Level 2 Charms** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_sarajevo_02_start.png` (`4,495` draws) | `docs/screenshots/krovovi2/v2_585x1266_en/v2_sarajevo_02_start.png` (`4,287` draws, `80,968` prims) | Three off-center Copper Charms with ground-plane depth rings + `-208` fewer draw calls than baseline Lv2 |
| **Level 3 Roof Flow** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_sarajevo_03_start.png` (`4,189` draws) | `docs/screenshots/krovovi2/v2_585x1266_en/v2_sarajevo_03_flow.png` (`4,423` draws, `89,484` prims) | Glowing `★ ROOF FLOW ×3` pill, completed `★ Flow 3/3` chip, warm sunset palette & cohesive hillside mahala |
| **Level 4 Branching** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_sarajevo_04_start.png` (`4,165` draws) | `docs/screenshots/krovovi2/v2_585x1266_en/v2_sarajevo_04_branch.png` (`5,426` draws, `113,082` prims) | Simultaneous `RISK ★` and `SAFE` roofs, cat aimed at selected branch, zero-misfire thumb toggle bar `[ Safe Roof \| Risk Shortcut ★ ]` |
| **Level 5 Bazaar & Sebilj** | `docs/screenshots/krovovi2/baseline_585x1266/baseline_sarajevo_05_start.png` (`4,700` draws) | `docs/screenshots/krovovi2/v2_585x1266_en/v2_sarajevo_05_lanterns.png` (`5,137` draws, `115,898` prims) | Interactive lit/unlit Baščaršija lanterns, twinkling overhead festoons, Sebilj pavilion ahead (`+437` draws over baseline Lv5) |
| **Named Completion** | *(Legacy anonymous result card)* | `docs/screenshots/krovovi2/v2_585x1266_en/v2_result_complete.png` | `Well done, Ćiro!`, 3 earned stars, checked objectives, `Peak Flow ×5`, primary `Next level` CTA |

### 3.2 Additional Verified Capture Sets
- **`720×1280` EN (16:9 mobile):** `docs/screenshots/krovovi2/v2_720x1280_en/` (11 PNGs — `v2_home`, `v2_chapter`, `v2_sarajevo_01..05`, `v2_result_fall`, `v2_result_complete`; gameplay draws `3,548–4,945`).
- **`585×1266` BS (Bosnian locale):** `docs/screenshots/krovovi2/v2_585x1266_bs/` (11 PNGs — verified diacritics `č ć đ š ž`, `☆ Savršeno 0/2`, `☆ Prečica 0/1`, `RIZIK ★` / `SIGURNO`, `Bravo, Ćiro!`, `Igraj ponovo` button fit, zero truncation).

---

## 4. Build Artifacts & Payload Metrics

### 4.1 Isolated Local Web Preview (`builds/web-v2-preview/`, gitignored — production `builds/web/` untouched)

Exported cleanly via `WEB_OUTPUT_DIR=.../builds/web-v2-preview bash tools/build_web.sh`:

| File | Baseline `builds/web/` (Raw / Gzip) | KROVOVI 2.0 `builds/web-v2-preview/` (Raw / Gzip) | Delta |
|---|---|---|---|
| `index.wasm` | 32,012,415 B / 9,564,619 B | 32,012,415 B / 9,564,619 B | `0 B` |
| `index.pck` | 13,089,332 B / 12,611,605 B | 13,186,288 B / 12,698,452 B | `+96,956 B raw` / `+86,847 B gzip` |
| `index.js` + worklets | 293,073 B / 73,546 B | 293,073 B / 73,546 B | `0 B` |
| **Total Core Payload** | **45,405,169 B (43.30 MB) / 22,253,641 B (21.22 MB)** | **45,491,776 B (43.38 MB) / 22,336,617 B (21.30 MB)** | **`+86.6 KB raw (+0.19%)` / `+83.0 KB gzip (+0.37%)`** |

---

## 5. How to Launch & Play Locally (Desktop, Web Preview & iPhone 15 Pro)

### 5.1 Play in Godot 4.8 Desktop (Fastest Local Review)
```bash
git checkout feature/krovovi-2.0-gameplay-evolution
godot --path . --resolution 585x1266
```
- Tap **`★ KROVOVI 2.0 · Sarajevo`** right below the KROVOVI title on the Home screen (or open **Journey → `2.0 Preview`**).
- Compare directly against legacy gameplay by returning to Home and tapping **Journey → Sarajevo** (Levels 1–5) or **Endless**.

### 5.2 Play the Local Web Preview (No Public Deployment)
If on your Mac/Linux machine after pulling the branch (or directly from `builds/web-v2-preview` on this VM):
```bash
# Regenerate local preview if on a fresh clone:
WEB_OUTPUT_DIR=./builds/web-v2-preview bash tools/build_web.sh
# Serve locally on localhost:8080:
python3 -m http.server 8080 --directory builds/web-v2-preview
```
Open `http://localhost:8080` in Safari or Chrome (supports mouse hold/release, touch, and `Tab` / `Left` / `Right` for branch switching).

### 5.3 Install on Your Physical iPhone 15 Pro via Xcode (macOS Required)
Because this Linux container cannot run Xcode or sign iOS binaries, follow the repo's verified workflow (`docs/IOS-PLAYTEST.md`):
```bash
git checkout feature/krovovi-2.0-gameplay-evolution
mkdir -p builds/ios
godot --headless --path . --editor --import
godot --headless --path . --export-debug iOS builds/ios/Krovovi.xcodeproj
open builds/ios/Krovovi.xcodeproj
```
1. In Xcode, select the **Krovovi** target → **Signing & Capabilities → Automatically manage signing** with your Apple Team.
2. Connect your unlocked **iPhone 15 Pro**, choose it as the Run destination, and press **Run (`⌘R`)**.
3. Run Xcode's **FPS & Memory gauges** during a 10-minute session across all 5 Sarajevo 2.0 levels and compare against legacy Sarajevo Journey Levels 1–5.

---

## 6. Ready-to-Run 1-Page Human Playtest Kit (5–10 Testers)

> **Human Acceptance Gates Status:** **ALL PENDING** (zero fabricated tester data). Use this exact protocol with 5–10 real testers (mix of first-time and returning KROVOVI players) on iPhone 15 Pro or mobile Safari before deciding whether to expand KROVOVI 2.0 to Istanbul, Paris, and all 60 levels.

### 6.1 Session Script (10–15 Minutes per Tester)
1. **Setup (30 s):** Launch fresh save (`EN` or `BS` per tester's preference). Do **not** explain the controls, charge guide, Roof Flow, or branch toggle beforehand. Start timer when Level 1 appears.
2. **Task A — First-Jump Cold Start (Sarajevo 2.0 Lv1 *First Paws*):** Hand the phone over on the Sarajevo 2.0 screen and say *"Try Level 1."* Record seconds until first successful landing and whether any verbal hint was needed.
3. **Task B — Natural Playthrough (Levels 1–5):** Let the tester play Levels 1 → 5 at their own pace. Do not intervene unless stuck for >60 s. Watch specifically for:
   - Whether they notice the charge guide fading on Lv1 jumps 2–3.
   - If they fall: whether they read the coaching tip and how fast they tap **Try again**.
   - On Lv2: whether they deliberately aim off-center for Copper Charms vs. playing safe.
   - On Lv3: whether they notice and react to **Roof Flow** igniting at ×3 Perfects.
   - On Lv4: whether they discover `[ Safe Roof | Risk Shortcut ★ ]` or tap the Risk★ roof directly, and whether any accidental jump misfire happens while switching paths.
   - On Lv5: whether lighting lanterns feels rewarding and whether the Sebilj arrival reads as a finale.
   - After finishing or failing: whether they **voluntarily** replay a level for 3 stars or continue to the next level without prompting.
4. **Task C — Direct A/B Comparison (3 min):** Have the tester play **Legacy Journey → Sarajevo Levels 1 & 4** immediately afterward (counterbalance order for half of testers: Legacy first, then 2.0).
5. **Debrief (2 min):** Collect the 1–5 ratings below and ask: *"What was the single best moment? What felt confusing or frustrating?"*

### 6.2 Acceptance Target Tracker (All PENDING)

| Target | Metric / Gate | Status | Observed Result |
|---|---|---|---|
| **First-jump clarity** | ≥ 8/10 first-time testers land jump 1 within 10 s without explanation | **PENDING** | `___ / ___` |
| **Miss comprehension** | Majority understand why a miss happened & retry immediately | **PENDING** | `___ / ___` |
| **Distinct decisions** | Testers make ≥ 3 distinct choices across Lv1–5 (charm aim, Flow pursuit, Safe vs Risk★) | **PENDING** | `___ / ___` |
| **Voluntary continuation** | ≥ 6/10 voluntarily replay or advance without being asked | **PENDING** | `___ / ___` |
| **A/B preference** | 2.0 outscores Legacy on Fun, Control Feel, and Desire to Keep Playing (1–5 scale) | **PENDING** | 2.0: `___` vs Legacy: `___` |
| **Native iPhone 15 Pro perf** | Smooth 60 FPS sustained over 10 min, no memory growth, safe areas clear | **PENDING** | `___ FPS / ___ MB` |

### 6.3 Tester Observation Sheet & Rating Rubric (`1 = Poor` … `5 = World-Class`)

| Tester # | Order (2.0 first / Legacy first) | Time to 1st Land (s) | Coaching Clear? (Y/N) | Used Branch Toggle? (Pill / Roof Tap / None) | Voluntary Replay? (Y/N) | Fun (2.0 / Old) | Feel (2.0 / Old) | Keep Playing (2.0 / Old) | Key Quote / Friction |
|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | | / | / | / | |
| 2 | | | | | | / | / | / | |
| 3 | | | | | | / | / | / | |
| 4 | | | | | | / | / | / | |
| 5 | | | | | | / | / | / | |

---

## 7. Known Limitations & Prioritized Next Steps

### Limitations Observed
1. **No physical GPU / iOS benchmark yet:** Software Mesa `llvmpipe` proves engine correctness and draw-call counts, not 60 FPS metal GPU frame pacing or haptic feel on iPhone 15 Pro.
2. **Engine-wide draw-call baseline (`3,655–5,426` draws/frame):** Most draw calls originate from existing procedural cobblestone/rooftop `draw_line`/`draw_polyline` loops (`SarajevoGround` + `Rooftop`). KROVOVI 2.0 added only `~200–450` draw calls on Levels 1–3 and 5 (`+1,261` on dual-branch Level 4 where two simultaneous branch rooftops are rendered). If Xcode Instruments shows frame-time pressure on older iPhones, baking static `SarajevoGround` cobbles or caching `V2DioramaLayer` into a `SubViewport`/texture atlas is the highest-leverage next optimization.
3. **No gameplay video clip recorded:** Container lacks hardware video encoding for smooth 60 FPS screen capture; sequential still frames across every gameplay state are provided instead.

### Prioritized Next Steps (Awaiting Owner Review & Human Playtest)
1. **P0 — Run physical iPhone 15 Pro Xcode playtest + 5–10 human tester sessions (§5.3 & §6)** to validate first-jump timing, branch-toggle thumb ergonomics, and sustained 60 FPS before any wider rollout.
2. **P1 — Refine based on human telemetry:** Adjust charge-guide fade speed, charm pickup radius (`0.62`), or Roof Flow threshold (`3` Perfects) only where real players struggle or ask for more challenge.
3. **P1 — Draw-call batching pass (if needed on low-end phones):** Bake repeating `SarajevoGround` cobble tiles and static `V2DioramaLayer` hillside blocks to cut per-frame draw calls below `1,000`.
4. **P2 — Expand to Istanbul 2.0 & Paris 2.0 (only after Sarajevo 2.0 passes human acceptance gates):** Add deterministic Bosphorus wind ribbons + striped awnings for Istanbul and rain-slick zinc mansard roofs for Paris, plus optional rooftop keepsake room / self-ghost replay.
