# KROVOVI 2.0 — Baseline Audit

**Baseline verified:** `origin/main` @ commit `43266ba5cef361e666d6b0ac45304682fc3338bd` (v1.3.1, build 14)  
**Experimental branch:** `feature/krovovi-2.0-gameplay-evolution`  
**Audit environment:** Ubuntu 24.04 x86_64 container, Godot `4.8.stable.official.6b1d9928d`, `xvfb-run` + Mesa `llvmpipe` (LLVM 20.1.2 software OpenGL 4.5 Compatibility), dummy ALSA audio driver. No physical iPhone / Xcode hardware is attached in this container.

---

## 1. Baseline Automated Verification (Pre-Change)

All 14 repository test suites were executed on unmodified `43266ba` via `GODOT_BIN=/home/antigravity/.local/godot/godot bash tools/run_tests.sh`:

| Suite | Result | Details |
|---|---|---|
| Unit tests (`tests/test_runner.tscn`) | **PASS** | 125/125 passed, 0 failed, 50,775 assertions (3,899 ms) |
| UI smoke (`tests/ui_smoke.tscn`) | **PASS** | 116/116 checks, 0 failed |
| Integration autopilot (`tests/autopilot.tscn`) | **PASS** | 70/70 checks, 0 failed |
| Endless seeded integration (`tests/endless_integration.tscn`) | **PASS** | 1,691/1,691 checks, 0 failed |
| Daily scene integration (`tests/challenge_integration.tscn`) | **PASS** | 39/39 checks, 0 failed |
| Ranked replay parity (`tests/ranked_integration.tscn`) | **PASS** | 787/787 checks, 0 failed |
| All six cats key poses (`tests/cat_integration.tscn`) | **PASS** | 119/119 checks, 0 failed |
| Charge timing deterministic (`tests/charge_timing.tscn`) | **PASS** | 260/260 checks, 0 failed |
| Charge clock under stalls (`tests/charge_clock.tscn`) | **PASS** | 16/16 checks, 0 failed |
| Charge realtime (`tests/charge_realtime.tscn`) | **PASS** | 20/20 checks, 0 failed (steady diff -0.6 ms; 250 ms stall diff +2.6 ms) |
| Web E2E probe check (`tests/e2e_probe_check.tscn`) | **PASS** | 304/304 checks, 0 failed |
| Decor lifecycle & streaming (`tests/decor_lifecycle.tscn`) | **PASS** | 865/865 checks, 0 failed (0 prop pops across 9 city/seed runs) |
| Monetization offline mock (`tests/monetization_qa.tscn`) | **PASS** | 60/60 checks, 0 failed |
| Ledge-grab Paw Save (`tests/ledge_save_qa.tscn`) | **PASS** | 22/22 checks, 0 failed |

**Baseline totals:** 14/14 suites PASS, 0 FAIL. (Web Playwright suite & real iPhone hardware tests were not executed on this container; see §6 Limitations.)

---

## 2. Quantitative Audit of Existing Content & Tuning

### 2.1 Confirmed Three-Way Tuning Drift
Direct inspection of the repository confirms the tuning discrepancy flagged in the project brief:

| Source | `max_distance` | `charge_exponent` | Status |
|---|---|---|---|
| `resources/tuning/jump_tuning.tres` (live game & tests) | `10.0` | **`1.06`** | **Authoritative shipped value** |
| `scripts/gameplay/jump_tuning.gd` (script defaults) | `8.8` | `1.2` | Stale default |
| `tools/gen_journey.py` & `docs/TUNING.md` | `10.0` | `1.2` | Stale generator/doc constant |

At 50% charge (`t = 0.70 s`), `exponent = 1.06` yields `5.32` ground units whereas `1.2` yields `4.92` — a `0.40` unit error (two-thirds of `perfect_radius = 0.60`). **Decision:** Never mutate legacy `jump_tuning.tres` (which would break saved replays and player muscle memory); instead synchronize `tools/gen_journey.py` and `docs/TUNING.md` to read/reflect the live `jump_tuning.tres` values, and validate all KROVOVI 2.0 geometry directly against `resources/tuning/jump_tuning.tres`.

### 2.2 Journey Level Repetition & Objective Variety (All 60 Shipped Levels)
Programmatic scan of `resources/journey/{sarajevo,istanbul,paris}/level_01..20.tres`:

| City | Levels | Jumps (min / avg / max) | Levels with elevation != 0 | Gap range | Objective breakdown (60 total / city) |
|---|---|---|---|---|---|
| Sarajevo | 20 | 6 / 13.0 / 18 | **0 / 20** | 0.50 – 3.75 | 20 COMPLETE, 20 SCORE, 15 PERFECTS, 5 STREAK |
| Istanbul | 20 | 6 / 13.0 / 18 | **0 / 20** | 0.50 – 3.80 | 20 COMPLETE, 20 SCORE, 15 PERFECTS, 5 STREAK |
| Paris | 20 | 6 / 13.0 / 18 | **0 / 20** | 0.50 – 3.80 | 20 COMPLETE, 20 SCORE, 15 PERFECTS, 5 STREAK |

**Key finding:** Despite `RouteStep` supporting `elevation`, **zero of the 60 Journey levels use elevation changes**, every level is a strictly linear single-target chain, and all three cities share the exact same jump-count curve and 4 passive objective types.

---

## 3. Visual, Gameplay Feel & Performance Baseline

Baseline screenshots were captured at `585x1266` (iPhone 15 Pro aspect ratio) and `720x1280` into `docs/screenshots/krovovi2/baseline_585x1266/` and `docs/screenshots/krovovi2/baseline_720x1280/` (simulated captures via `tests/visual/v2_capture.tscn`, Mesa llvmpipe).

### 3.1 Measured Render Telemetry (585×1266, Mesa llvmpipe software renderer)

| Baseline Capture | Resolution | Draw Calls | Primitives | Process ms | Software FPS |
|---|---|---|---|---|---|
| `baseline_journey_map` | 585×1266 | 1,285 | 74,552 | 111.3 ms | 10.0 |
| `baseline_sarajevo_01_start` | 585×1266 | 3,655 | 78,545 | 178.3 ms | 6.0 |
| `baseline_sarajevo_01_charging` | 585×1266 | 3,664 | 78,945 | 181.3 ms | 6.0 |
| `baseline_sarajevo_01_landed` | 585×1266 | 4,045 | 87,593 | 166.1 ms | 6.0 |
| `baseline_sarajevo_02_start` | 585×1266 | 4,495 | 93,000 | 181.9 ms | 6.0 |
| `baseline_sarajevo_03_start` | 585×1266 | 4,189 | 105,917 | 205.2 ms | 5.0 |
| `baseline_sarajevo_04_start` | 585×1266 | 4,165 | 99,439 | 182.3 ms | 6.0 |
| `baseline_sarajevo_05_start` | 585×1266 | 4,700 | 113,703 | 214.5 ms | 6.0 |
| `baseline_endless_start` | 585×1266 | 3,905 | 93,941 | 177.2 ms | 6.0 |

*(Note: 5–10 FPS is purely due to CPU-only Mesa `llvmpipe` rasterization on this container and does **not** represent mobile GPU frame rates. However, **3,655–4,700 draw calls per frame** is an authentic engine-side draw-call hotspot caused by interleaved `draw_line`/`draw_polyline`/`draw_texture_rect` calls across procedural rooftops and ground paving.)*

### 3.2 Baseline Web Build Footprint (`builds/web/`)

| File | Raw Size | Gzip (level 6) |
|---|---|---|
| `index.wasm` | 32,012,415 B (30.53 MB) | 9,564,619 B (9.12 MB) |
| `index.pck` | 13,089,332 B (12.48 MB) | 12,611,605 B (12.03 MB) |
| `index.js` | 282,807 B (276 KB) | 70,190 B (68.5 KB) |
| `index.html` + worklets | 20,615 B | 7,227 B |
| **Total Core Payload** | **45,405,169 B (43.30 MB)** | **22,253,641 B (21.22 MB)** |

---

## 4. Prioritized Problems to Solve in KROVOVI 2.0

1. **P0 — Single-decision repetition across levels:** Every Journey jump is a linear auto-aimed timing hold with no spatial decisions, collectibles, route choices, or interactive world feedback. Even "Lanterns over Baščaršija" (Level 5) has no interactive lanterns on the playable roofs.
2. **P0 — Weak first-jump visual onboarding:** Level 1 displays only `"Hold. Release."` text at the bottom edge. While a circular charge ring fills around the cat's paws, a new player has no visual intuition linking hold duration to leap distance, nor actionable coaching when they miss.
3. **P1 — Flat combo feel (no qualitative momentum state):** Consecutive Perfects award `+2` / `+3` points and a brief popup, but do not build an ongoing rhythmic **Roof Flow** state with audiovisual escalation and a meaningful gameplay payoff.
4. **P1 — Empty cobblestone sea & style inconsistency:** Visual inspection of `baseline_sarajevo_01_start.png` and `baseline_sarajevo_05_start.png` shows playable houses floating as an isolated ribbon across a vast empty gray cobble expanse, while some roofs fall back to plain untextured taupe boxes (`SarajevoFacade.NONE`) next to richly detailed `MAHALA`/`DOKSAT` facades.
5. **P1 — Zero elevation variety in Journey & retry friction:** All 60 Journey levels stay at elevation `0.0`, and falling in Journey opens a modal with coin/video continue prompts before retrying instead of offering a fast, zero-friction retry loop on short handcrafted levels.
6. **P2 — Tuning drift (`gen_journey.py` 1.2 vs live 1.06) & draw-call count:** Generator/doc drift should be synchronized to the live resource, and KROVOVI 2.0 visual layers must stay draw-call economical (cached static diorama geometry, batched polygons, reduced-motion aware).

---

## 5. What Already Works Well (Must Preserve)
- Authoritative deterministic physics (`ChargeTimer`, `JumpCalculator`, `LandingEvaluator`, `JumpTuning`) with verified real-time stall resilience (`-0.6 ms` steady error, `+2.6 ms` under 250 ms stall).
- Continuous hold-through-landing press buffering (`_pending_press`) and one-per-run Paw Save on near-edge teeters.
- Two-slot SHA-256 checksummed `ProgressionStore` ledger with clean optional-section extensibility.
- Clean painted cat sprites, warm dusk palette, EN/BS localization, and 100% passing legacy test suites.

---

## 6. Known Unknowns & Hardware Limitations
- Real-device touch feel, thumb reach, haptic nuance, and 60 FPS GPU frame pacing on iPhone 15 Pro cannot be directly verified inside this Linux container and require local Xcode installation + human playtest (checklist provided in `docs/KROVOVI-2.0-REVIEW.md`).
- Previous cloud-browser test reports citing WebGL2 unavailability reflect headless/software hosting limits, not a game defect on normal mobile/desktop browsers.
