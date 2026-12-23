# KROVOVI — Escape & Rooftop Puzzles (Prototype Review & Playtest Guide)

- **Branch:** `feature/krovovi-escape-and-puzzles` (isolated from `origin/main` @ `94aeff4`, v2.0.0 build 16)
- **Build tag:** `v2.1-proto · b17 · Escape & Puzzles` (visible directly on the Main Menu)
- **Scope guardrails respected:** Hold-and-release 2D isometric core preserved (NOT an auto-runner), legacy `Endless`, `Ranked` replay verification, `Save` records, and `builds/web/` untouched, monetization kept disabled/mock, and NO expansion to Istanbul, Paris, or 60 levels before human approval.

---

## 1. Three Experiences Compared (vs Legacy KROVOVI)

| Dimension | Legacy KROVOVI (Classic Endless) | **Endless — Escape · Flow** | **Endless — Escape · Rush** | **Journey — 5 Sarajevo Rooftop Puzzles** |
| :--- | :--- | :--- | :--- | :--- |
| **Core tension** | Pure jump accuracy, infinite time per roof | **Rising collapse urgency + rhythm** (`3.65s → 2.15s`, min margin `0.72s`) | **High-tempo collapse sprint** (`3.20s → 1.75s`, min margin `0.56s`) | **Observation, route planning & precision** (zero countdown pressure) |
| **Difficulty curve** | Gradual gap/width drift | Dual escalation: tightening deadlines + mixed short/long cadence, narrower pads, lively elevation stepping | Faster escalation (`24` vs `38` ramp steps), tighter late-run widths & elevations | Hand-authored escalating spatial puzzles (varied gaps → fork trade-off → elevation sequence → 3 scattered charms → route-dependent lanterns + Sebilj finale) |
| **How warnings work** | None | Diegetic cracks, amber→crimson rim glow, falling edge chips/dust, local-only roof micro-tremor, ceramic crack/imminent SFX & haptics (no permanent clock) | Same diegetic cues, faster onset & higher cadence | Visual roof silhouettes, shimmering charms/lanterns, route badges, subtle optional hints & clear post-miss coaching (full trajectory guide fades out in Level 1) |
| **Failure feel & recovery** | Fall only; moderate fade on retry | Natural `Roof collapsed` (camera stays steady, adjoining roofs intact) + **instant zero-fade restart** + optional 1×/run voluntary continue with calm grace window (assisted records isolated) | Same natural collapse & instant zero-fade restart; exposes 1-tap `Try Escape · Flow` switch on Game Over | **Instant free retry** with actionable miss coaching; zero softlocks (all forks converge cleanly); stars reward mastery while completion stays approachable |
| **Best for** | Relaxed meditative hopping | Players wanting "one more run!" arcade urgency with room to enter Roof Flow | Players who want intense palm-sweating rooftop parkour from Roof 3 onward | Players who want thoughtful decisions, risk/reward detours, and memorable handcrafted Sarajevo moments |

---

## 2. Recorded Gameplay Footage & Visual Stills

All footage below is **real rendered gameplay** captured via Godot 4.8 Movie Maker (`--write-movie`, `--rendering-driver opengl3`, 450×800 portrait) under headless Linux Mesa `llvmpipe` software rendering and encoded to H.264 MP4 + AAC audio with `ffmpeg`. (Container render timings reflect CPU software rendering, not iPhone hardware FPS.)

### Gameplay Videos (`docs/recordings/escape_puzzles/`)
| File | Duration | Size | What It Demonstrates |
| :--- | :---: | :---: | :--- |
| `docs/recordings/escape_puzzles/escape_flow_gameplay.mp4` | **67.9 s** | 12 MB | Main Menu switcher → calm safe Roof 0 → cracking/tremor + Roof Flow combos → natural `Roof collapsed` on Roof 8 → Game Over → voluntary continue recovery with grace window → short-tap miss → instant zero-fade restart & second run |
| `docs/recordings/escape_puzzles/escape_rush_gameplay.mp4` | **68.0 s** | 15 MB | `ESCAPE · RUSH` brisk escalation across varied elevations/widths → Stage 2 imminent crimson cracks & escape → natural `Roof collapsed` on Roof 14 → instant zero-fade restart & second Rush sprint |
| `docs/recordings/escape_puzzles/puzzle_01_first_crossing.mp4` | **23.4 s** | 3.6 MB | **Lv 1 — First Crossing:** varied short/long jumps, fading guide (`1.0 → 0.55 → 0.25 → 0.0`), intentional short-tap failure + coaching + instant free retry → 3-star completion |
| `docs/recordings/escape_puzzles/puzzle_02_the_hidden_charm.mp4` | **20.8 s** | 3.7 MB | **Lv 2 — The Hidden Charm:** converging Safe vs narrow elevated Charm route choice + 2nd off-center charm → 3-star completion |
| `docs/recordings/escape_puzzles/puzzle_03_above_the_mahala.mp4` | **29.1 s** | 5.0 MB | **Lv 3 — Above the Mahala:** uneven hillside heights, intentional uphill overshoot + instant free retry → High Tower Terrace sequence + Roof Flow → 3-star completion |
| `docs/recordings/escape_puzzles/puzzle_04_the_missing_pieces.mp4` | **23.5 s** | 4.3 MB | **Lv 4 — The Missing Pieces:** 3 scattered charms across 2 deliberate forks + 1 leading-edge precision hold (default route skips #1 & #3) → 3-star completion |
| `docs/recordings/escape_puzzles/puzzle_05_light_of_bascarsija.mp4` | **26.3 s** | 5.1 MB | **Lv 5 — Light of Baščaršija:** night bazaar lantern routing across 2 lantern forks (5/5 lanterns lit) → illuminated Sebilj pavilion finale |

### Visual Inspection Stills (`docs/screenshots/escape_puzzles/`)
- `01_menu_escape_puzzles.png` — Main Menu with `★ Sarajevo Puzzles`, build tag `v2.1-proto · b17 · Escape & Puzzles`, and inline `[ Flow | Rush | Classic ]` selector
- `02_escape_flow_cracking.png` — Escape Flow Roof 5 cracking roof under cat vs calm target roof ahead + `RADIANT ×5` badge (no permanent countdown)
- `03_escape_flow_collapsed_gameover.png` — `Roof collapsed` Game Over with instant `Play again` and 1-tap `Try Escape · Rush` switch
- `04_escape_rush_imminent.png` — Escape Rush Roof 14 Stage 2 imminent crimson cracks + diegetic perimeter fuse arc + cool calm target roof ahead
- `05_puzzle_02_hidden_charm.png` — Lv 2 converging fork (`Safe Roof` vs `Charm Route ★`) with zero hint-text overlap
- `06_puzzle_03_elevation.png` — Lv 3 stepped hillside fork (`Low Courtyard` vs `High Terrace ★`)
- `07_puzzle_04_missing_pieces.png` — Lv 4 Fork 1 with two upcoming scattered charms visible across rooftops
- `08_puzzle_05_bascarsija.png` — Lv 5 nighttime bazaar Fork 2 with glowing lit lanterns behind, unlit Coppersmith lantern ahead, and the Sebilj finale visible

*(Re-record any or all scenarios anytime via `GODOT_BIN=<godot> bash tools/record_escape_puzzles.sh [all|escape_flow|escape_rush|puzzle_01..05]`.)*

---

## 3. Automated QA & 10,000-Jump Fairness Verification

All **16 automated test suites** in `tools/run_tests.sh` passed with **0 failures**:
- **Unit tests (`tests/test_runner.tscn`):** `135/135 passed` (`51,681` assertions), including:
  - **10,000-jump Monte Carlo Escape fairness simulation** (`20` seeds × `250` steps × `2` variants = `5,000` Flow + `5,000` Rush): **0 unfair or impossible transitions**, verified worst-case corner-to-center charge + reaction margin on every roof, substantial elevation variation (`>2,500` step changes), `>=6` distinct roof widths, and balanced short/long gap cadence.
  - **EscapeBook save isolation:** Flow, Rush, Assisted Flow, Assisted Rush, and legacy `Save` (`endless`) persisted cleanly in separate slots with zero cross-contamination.
  - **5 Sarajevo Rooftop Puzzles validation:** 0 tuning, overlap, or collectible-bounds warnings across all primary + alternate branch legs; 0 softlocks.
- **Escape live integration (`tests/escape_integration.tscn`):** `33/33 passed` — calm Roof 0 stability, contact-triggered timer (never airborne), flight-buffered immediate charging (zero animation lock), interrupted touch cancel, 300ms frame-stall clamp (`<= 50ms`), pause/resume timer freeze, natural `roof_collapsed` with steady camera & untouched adjoining roofs, once-per-run voluntary continue + grace window + assisted score isolation, Flow ↔ Rush 1-tap switch, reduced motion, and bounded roof node memory across 15+ roofs.
- **Sarajevo Puzzles live integration (`tests/v2_integration.tscn`):** `47/47 passed` — full playthrough of all 5 evolved puzzles (branching, off-center charms, Roof Flow, route-dependent 3/4/5 lanterns, instant free retry, and keepsake persistence).
- **All 13 legacy regression suites:** `UI_SMOKE` (`116/116`), `AUTOPILOT` (`70/70`), `ENDLESS_INTEGRATION` (`1,691/1,691`), `CHALLENGE_INTEGRATION` (`39/39`), `RANKED_INTEGRATION` (`787/787`), `CAT_INTEGRATION` (`119/119`), `CHARGE_TIMING` (`260/260`), `CHARGE_CLOCK` (`16/16`), `CHARGE_REALTIME` (`20/20`), `E2E_PROBE_CHECK` (`304/304`), `DECOR_LIFECYCLE` (`865/865`), `MONETIZATION_QA` (`60/60`), `LEDGE_SAVE_QA` (`22/22`).

---

## 4. Playing & Switching Prototypes (Web & Physical iPhone Side-by-Side)

### A. In-App Prototype Switching (No Duplicate Menus)
- **Main Menu:**
  - Tap **`★ Sarajevo Puzzles`** (golden pill under title) for the 5 handcrafted Sarajevo Rooftop Puzzles.
  - Tap **`Flow` | `Rush` | `Classic`** directly below the main Escape/Endless button to switch variants in 1 tap (persists preference in `EscapeBook`, never touches legacy saves).
- **Escape Game Over:**
  - Tap **`Play again`** for instant zero-fade restart, or **`Try Escape · Rush`** / **`Try Escape · Flow`** for direct 1-tap A/B comparison.

### B. Local Web Preview (Isolated — Production `builds/web/` Untouched)
Already built into `builds/web-escape-puzzles-preview/` (gitignored):
- `index.pck`: `13.23 MB` raw / `12.73 MB` gzip (est.)
- `index.wasm`: `32.01 MB` raw / `9.56 MB` gzip (est.)
- `index.js`: `283 KB` raw / `70 KB` gzip (est.)

Run locally on your machine:
```bash
python3 -m http.server 8090 --directory builds/web-escape-puzzles-preview
# Open http://localhost:8090
```

### C. Physical iPhone Side-by-Side Install (Preserves Existing Builds & Saves)
A dedicated export preset **`"iOS Proto"`** (`export_presets.cfg`, `[preset.3]`) and one-command deploy script **`tools/ios_deploy_proto.sh`** are included:
- **Bundle ID:** `com.ismailalibegovic.krovovi.escape` (completely separate from `com.ismailalibegovic.krovovi`)
- **Home Screen Name:** **`Krovovi E&P`** (`v2.1.0-proto`, build `17`)
- **Save sandbox:** Completely isolated iOS app container — installing, updating, or deleting `Krovovi E&P` **never overwrites** your other KROVOVI builds or deletes existing saves.

On your Mac (with `tools/local-signing.cfg` already configured and iPhone connected):
```bash
git checkout feature/krovovi-escape-and-puzzles
tools/ios_deploy_proto.sh
```
*(Note: In this Linux container, the `"iOS Proto"` preset pack exported cleanly to verify config integrity, while full Xcode `.xcodeproj` compilation & physical iPhone installation must run on your Mac.)*

---

## 5. Human Playtest Checklist (`PENDING — Human Approval Required`)

Do **not** merge, push, or expand to Istanbul / Paris / 60 levels until these human checks are answered on real hardware:

### Priority 1 — Core Fun & Retention
- [ ] **Voluntary Retry Test:** After dying in Escape Flow and Escape Rush, did you *instinctively* want to tap **Play again** immediately?
- [ ] **Preference vs Legacy:** Play 3 runs of Classic Endless, then 3 runs of Escape Flow, then 3 runs of Escape Rush. Do you genuinely prefer Escape over legacy KROVOVI?
- [ ] **Flow vs Rush Feel:** Which balance feels better as the default Endless experience? Does Flow feel too gentle or nicely rhythmic? Does Rush feel exhilarating or stressful too early?

### Priority 2 — Fairness, Readability & Feel (Physical iPhone Touch)
- [ ] **Failure Clarity:** On every `Roof collapsed` death, did you immediately understand *why* you fell and feel you had a fair chance to react?
- [ ] **Input Responsiveness:** Does holding during flight to pre-charge on landing feel crisp with zero sticky delay?
- [ ] **Visual & Audio Warnings:** Without staring at a timer, do cracks + amber/crimson rim glow + falling chips + ceramic crack SFX + haptics communicate urgency early enough?
- [ ] **Camera & Adjoining Roofs:** Does a collapsing roof feel physically satisfying without shaking the camera or distorting nearby buildings?
- [ ] **Accessibility:** Toggle **Reduced Motion** in Settings — is the diegetic perimeter fuse arc + cracks still clearly readable while muted?

### Priority 3 — 5 Sarajevo Rooftop Puzzles
- [ ] **Level 1 (*First Crossing*):** Does the fading guide teach hold-and-release cleanly and disappear at the right moment?
- [ ] **Level 2 (*The Hidden Charm*):** Did the Safe vs narrow elevated Charm fork feel like a real risk/reward choice?
- [ ] **Level 3 (*Above the Mahala*):** Did the uneven heights + Low Courtyard vs High Terrace decision feel distinct from flat hopping?
- [ ] **Level 4 (*The Missing Pieces*):** Did hunting all 3 scattered charms across the 2 forks + leading-edge hold reward planning?
- [ ] **Level 5 (*Light of Baščaršija*):** Did choosing lantern detours and reaching the glowing Sebilj finale feel like a memorable chapter climax?
- [ ] **Puzzle Failure Loop:** After a miss, was the coaching accurate and the free retry effortless?
