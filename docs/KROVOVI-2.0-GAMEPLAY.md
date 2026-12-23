# KROVOVI 2.0 — Gameplay Design & Implementation Rationale

**Experimental Slice:** Sarajevo 2.0 (5 hand-authored levels on branch `feature/krovovi-2.0-gameplay-evolution`)  
**Core philosophy:** Keep KROVOVI's iconic **one-thumb hold-and-release jump**, deterministic `JumpTuning` physics (`resources/tuning/jump_tuning.tres`), and cozy painted cat identity — while elevating every jump from a passive distance guess into a readable, expressive, decision-rich rooftop run.

---

## 1. What Changed vs. Legacy KROVOVI (v1.3.1)

| Dimension | Legacy Sarajevo Journey (Levels 1–5) | KROVOVI 2.0 Sarajevo Slice (Levels 1–5) |
|---|---|---|
| **First-jump onboarding** | Static `"Hold and release"` text; no ground-projected landing preview | Auto-fading ground-projected charge guide (`1.0 → 0.55 → 0.25 → 0.0` across Level 1 jumps 1–3) + pulsing target reticle & warm walkable rim glow; optional permanent guide toggle in Settings (`v2_charge_guide`) |
| **Miss feedback & retry** | Generic failure banner without corrective guidance | Actionable coaching tied to exact failure geometry (`too_short` → hold longer, `too_far` → release earlier, `missed` → aim for warm center) + instant free Retry as the primary action |
| **Core loop depth** | Linear single-target chain; 0/60 Journey levels use elevation | **Roof Flow** 5-tier momentum state, off-center **Copper Charms**, deterministic **one-thumb diamond route branching** (`Safe Roof` vs. `Risk Shortcut ★`), interactive **Baščaršija Lanterns**, real elevation step-ups (`+0.35..+0.85`), and a **Sebilj pavilion** finale |
| **Objective variety** | 4 passive types across all 60 levels (`COMPLETE`, `SCORE`, `PERFECTS`, `STREAK`) | 7 live-tracked objective types (`COMPLETE`, `SCORE_AT_LEAST`, `PERFECTS_AT_LEAST`, `COLLECT_AT_LEAST`, `FLOW_STREAK_AT_LEAST`, `BRANCH_TAKEN`, `LANTERNS_LIT`) displayed as live HUD chips |
| **World readability & depth** | Playable houses on a wide open cobble plane; plain `NONE` boxes beside `MAHALA` facades | Full Sarajevo facade styling on every playable roof + cached hillside `V2DioramaLayer` (hipped-roof Bosnian houses with stone plinths, timber eaves, framed warm windows, *avlija* stone-walled courtyards, cypress/linden groves, overhead bazaar festoons) |
| **Emotional progression** | Anonymous cat; shared Journey ledger | Optional local **Cat Name** (`LineEdit` + Bosnian/cozy preset Shuffle), personalized completion celebration, 5 Sarajevo **Keepsakes** awarded exactly once in an isolated `krovovi2` ledger section |

---

## 2. Core Mechanics Specification

### 2.1 Authoritative Charge Physics & Tuning Sync
- `resources/tuning/jump_tuning.tres` (`max_distance = 10.0`, `charge_exponent = 1.06`, `perfect_radius = 0.60`, `edge_margin = 0.20`) remains **100% unchanged** so legacy Journey, Classic, Bonus, Endless, and Ranked replay verification are unaffected.
- `tools/gen_journey.py` now parses `resources/tuning/jump_tuning.tres` directly instead of hardcoding `1.2`, and `docs/TUNING.md` has been synchronized to `1.06`.
- Every KROVOVI 2.0 level is validated programmatically against live `JumpTuning` in `V2Level.validate()` (back-corner reachability, front-edge non-overshoot, rooftop non-overlap, collectible safe-bounds, and objective attainability).

### 2.2 First-Jump Micro-Onboarding & Fading Charge Guide (`scripts/v2/v2_world_overlay.gd`, `scripts/gameplay/game.gd`)
- While holding on a KROVOVI 2.0 roof, `V2WorldOverlay` projects the **exact** `JumpCalculator.landing_point()` preview onto the destination roof plane (dotted arc + ground reticle that turns bright gold inside `perfect_radius`).
- **Fade curve (Level 1 — *First Paws*):**
  - Jump 0: `alpha = 1.00`
  - Jump 1: `alpha = 0.55`
  - Jump 2: `alpha = 0.25`
  - Jumps 3+ and Levels 2–5: `alpha = 0.00` (pure skill), unless the player explicitly enables **"Charge landing guide"** (`v2_charge_guide`) in Settings.
- All playable destination roofs also display a subtle walkable-rim highlight and center target medallion so the true landable surface is immediately distinguishable from decorative eaves, chimneys, and hillside diorama houses.

### 2.3 Roof Flow Momentum System (`scripts/v2/roof_flow.gd`)
A deterministic, pure-logic momentum state (`RoofFlow`) rewards consecutive Perfect landings without altering jump physics or creating unfair speed spikes:
- **States (Tier `0..4`):**
  - `0` (*Calm*): default.
  - `1..2` (*Building*): 1–2 consecutive Perfect landings (`FLOW 1/3`, `FLOW 2/3` compact HUD meter).
  - `3` (*Roof Flow Active*): reached at **3 consecutive Perfects** — grants `+2` Flow Surge bonus per Perfect, warm golden cat aura (`Cat.flow_tier = 3`), harmonic ascending pentatonic chime (`Audio.play_v2_flow()`), and glowing `★ ROOF FLOW ×N` HUD pill.
  - `4` (*Radiant Flow*): reached at **5+ consecutive Perfects** — grants `+3` Flow Surge bonus per Perfect and heightened golden shimmer (`Cat.flow_tier = 4`).
- **Graceful cool-down (never brutal):** A non-Perfect safe landing cools active Flow (`tier >= 3`) gently down to `tier = 1` (preserving momentum awareness rather than wiping to zero); a subsequent non-Perfect cools `1 -> 0`. Only a fall resets `streak = 0, tier = 0`.
- **Accessibility:** Honors `UiTokens.reduced_motion()` (static golden tint, no pulsing glow or particles).

### 2.4 Optional Precision Collectibles — Copper Charms (`scripts/v2/v2_step.gd`, `scripts/v2/v2_world_overlay.gd`)
- Hovering filigree **Copper Charms** sit at **deterministic off-center offsets** (`charm_offset`) along the jump axis on selected roofs (always verified inside `[half_size - 0.35]` so collecting them never forces a ledge fall).
- Each charm casts a ground-plane contact ring onto the roof tiles so players can read its exact landing depth in isometric projection.
- **Risk/reward trade-off:** Aiming dead-center gives a safe Perfect landing; adjusting hold slightly short or long sweeps the Copper Charm (`pickup_radius = 0.62`, awarding `+2` score and `Audio.play_v2_charm()`). Players can finish every level without touching a single charm, or replay to collect all charms for 3-star mastery.

### 2.5 Deterministic One-Thumb Diamond Route Branching (`scripts/v2/v2_level.gd`, `scripts/v2/v2_hud_bar.gd`)
On branching steps (Levels 4 and 5), the cat faces two distinct, simultaneously visible roofs:
- **Safe Roof (Default):** Placed along primary cardinal axis `dir` (`dx`), broader landing pad, no surprise aim shift if the player simply holds and releases.
- **Risk Shortcut ★ (Alternate):** Placed along orthogonal cardinal axis `alt_dir` (`dy`), narrower pad and/or longer gap, carrying a Copper Charm or Bazaar Lantern (`+2` reward).
- **Exact Diamond Convergence:** The subsequent convergence roof sits at `origin + dx + dy`, ensuring **pure cardinal jumps** into convergence from **both** the Safe and Risk roofs with zero overlap and clean portrait framing.
- **Zero-misfire one-thumb controls:**
  1. Lower thumb-zone toggle pill `[ Safe Roof | Risk Shortcut ★ ]` (`V2HudBar`) sits outside the playfield press surface (`MOUSE_FILTER_STOP`) so tapping it switches target without starting a jump charge.
  2. Players can also tap directly on the alternate roof in the world (`InputController.last_press_pos`) or press `Tab` / `Left` / `Right` on keyboard.
  3. Switching direction updates the cat's facing direction (`facing_override`), world aim tether, camera midpoint framing, and audio confirmation (`Audio.play_v2_branch_toggle()`).

### 2.6 Interactive Night Bazaar Lanterns & Sebilj Finale (`scripts/v2/v2_world_overlay.gd`, `scripts/v2/v2_diorama_layer.gd`)
- Level 5 (*Lanterns over Baščaršija*) places unlit wrought-iron bazaar lanterns on 5 roofs (4 on the main path + 1 on the Risk★ branch).
- Landing on a lantern roof ignites its warm amber halo, triggers a lantern chime (`Audio.play_v2_lantern()`), and increments `_v2_diorama.set_warmth(lit / total)`, gradually illuminating nearby hillside windows and overhead bazaar festoon strings across the night scene.
- Reaching the final roof arrives beneath a stylized octagonal **Sebilj-inspired wooden pavilion** (layered timber eaves, copper cupola, and celebratory golden spark burst) — clearly marked as stylized Sarajevo architectural inspiration, not a geographically exact scale model.

---

## 3. Five-Level Sarajevo 2.0 Chapter Breakdown (`scripts/v2/v2_catalog.gd`)

Each level introduces one clear player decision or mechanic and has its own atmosphere, elevation profile, 3 star objectives, and permanent Sarajevo keepsake:

| # | ID & Title | Jumps | Elevation | Atmosphere | Signature Mechanic / Player Decision | 3-Star Objectives | Keepsake |
|---|---|---|---|---|---|---|---|
| 1 | `v2_sarajevo_01` **First Paws** | 5 | `0.0 → +0.35` | Golden afternoon dusk | Fading charge guide (`1.0 → 0.55 → 0.25 → 0.0`) + first gentle roof step-up | Cross every roof · 2 Perfects · Score 9+ | **Warm Tile** |
| 2 | `v2_sarajevo_02` **Above the Mahala** | 6 | `0.0 → +0.60` | Late afternoon amber | 3 off-center **Copper Charms** forcing short/long aim trade-offs vs. safe center | Cross every roof · 2 Charms · 3 Charms | **Copper Charm** |
| 3 | `v2_sarajevo_03` **Golden Hour** | 7 | `0.0 → +0.75` | Sunset gold | Short–medium–long rhythm built to ignite **Roof Flow** (`×3` Perfects → Surge points) | Cross every roof · Reach Roof Flow (×3) · Score 18+ | **Golden Feather** |
| 4 | `v2_sarajevo_04` **Between the Minarets** | 7 | `0.0 → +0.85` | Twilight indigo | **2 diamond route forks** (`Safe Roof` vs. narrower `Risk Shortcut ★` with charms) | Cross every roof · 1 Shortcut · 2 Charms | **Minaret Compass** |
| 5 | `v2_sarajevo_05` **Lanterns over Baščaršija** | 8 | `0.0 → +0.85` | Starry bazaar night | **5 interactive Bazaar Lanterns** (incl. 1 on a Risk★ fork) warming the city + **Sebilj finale** | Cross every roof · Light 4 Lanterns · Light all 5 Lanterns | **Sebilj Lantern** |

---

## 4. Living Miniature Sarajevo Diorama (`scripts/v2/v2_diorama_layer.gd`)

- **Problem identified in Audit:** Baseline playable roofs sat as a narrow strip on an expansive, mostly empty cobblestone grid, with plain unstyled boxes next to `MAHALA` facades.
- **Solution:**
  - All 5 Sarajevo 2.0 levels assign authentic Sarajevo facades (`MAHALA`, `BAZAAR`, `AUSTRO`, `COURTYARD`) to playable roofs — zero plain boxes.
  - `V2DioramaLayer` (`z_index = 40`, beneath playable roofs `120..880`) populates surrounding non-playable blocks along the corridor with steep hipped-roof Bosnian houses (muted sunlit limestone plaster, darker stone plinth bands, timber eaves trim, framed warm/shuttered windows), stone-walled *avlija* garden courtyards, cypress & linden tree clusters, and overhead night-bazaar festoon cables.
  - **Strict visual hierarchy:** Non-playable houses always have steep pitched roofs and cooler, lower-contrast palettes so players never mistake a background building for a flat walkable target roof.
  - **Performance discipline:** Layout geometry is computed once per level in `setup_level()` and drawn using batched `DrawBatch.colored_polygon()` calls; ambient festoon shimmer pauses automatically when `UiTokens.reduced_motion()` is enabled.

---

## 5. Isolated Progression, Personalization & Localization

- **Zero legacy pollution:** All KROVOVI 2.0 progress lives under `ledger["krovovi2"]` (`V2Book`, sanitized and checksum-protected by `ProgressionStore`'s existing two-slot atomic `.0`/`.1` save engine). Playing KROVOVI 2.0 never alters `Save` Classic/Bonus records, `JourneyBook` stars, Endless stats, Daily/Weekly challenges, Shop inventory, or Ranked leaderboards.
- **Local Cat Name & Keepsakes (`scripts/v2/v2_chapter_screen.gd`, `scripts/v2/v2_result_screen.gd`):** Players can name their cat locally (up to 16 chars, full Bosnian diacritics `č ć đ š ž` supported, plus one-tap preset Shuffle: *Ćiro*, *Maza*, *Burek*, *Saraj*, *Kesten*, *Zlatko*) and collect 5 Sarajevo keepsakes awarded idempotently on first level clear.
- **Full EN/BS Parity:** 72 matching `v2.*` localization keys added to both `localization/en.json` and `localization/bs.json`, verified by `test_krovovi_v2.gd :: test_v2_localization_en_bs_parity` and `test_localization.gd :: test_both_tables_have_the_same_keys_and_no_empty_strings`.

---

## 6. Architecture for Future Cities (Not Cloned Prematurely)

`V2Step`, `V2Level`, `V2Objective`, and `V2DioramaLayer` are intentionally decoupled from Sarajevo art so future chapters can plug in distinct identity **only after human playtesting validates this 5-level slice**:
- **Istanbul (future):** Wider Bosphorus-breeze gaps with deterministic, pre-telegraphed wind ribbons (visible before the hold begins) and striped bazaar awnings that act as predictable bounce/step-up pads.
- **Paris (future):** Mansard zinc roofs with deterministic, clearly marked rain-slick / sloped tiles (fixed extra slide distance shown on the charge guide) and courtyard skylight targets.

---

## 7. Asset Provenance

- **Existing repository assets reused cleanly:** All 6 painted cat sprite sets, Sarajevo `MAHALA`/`BAZAAR`/`AUSTRO`/`COURTYARD` facade textures, cobblestone ground, typography, UI tokens, and synthesized SFX/music banks.
- **New assets added:** Zero external third-party binaries or downloaded art. All new KROVOVI 2.0 visual layers (`V2DioramaLayer`, `V2WorldOverlay`, `V2HudBar`, `V2ChapterScreen`, `V2ResultScreen`) and harmonic chimes (`play_v2_charm`, `play_v2_lantern`, `play_v2_flow`, `play_v2_branch_toggle`) are 100% original procedural GDScript/vector rendering and existing-bank pitch-layered audio authored specifically for this branch.
