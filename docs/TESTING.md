# Testing

**Current playtest candidate:** see [the updated verification matrix](PLAYTEST.md).
The original macOS runs and their test-case descriptions are preserved below
for baseline comparison; the old totals are not the results of the new build.

Three automated suites cover the game: pure-logic **unit tests**, a **headless
integration autopilot** that drives the real game scene with real input events,
and a **Playwright end-to-end test** of the exported web build in Chromium. A
fourth mode of the autopilot (windowed) regenerates the native 720×1280
screenshots.

Everything below was actually run on this workstation (macOS arm64, Godot
`4.8.stable.official.6b1d9928d`) before writing this file. Nothing in this
document describes a test that was not executed. What was **not** tested is
listed explicitly at the end.

**1.0 finalization additions** (see [release/1.0-FINALIZATION.md](release/1.0-FINALIZATION.md)):
`tests/decor_lifecycle.tscn` (city ground / horizon / fade consistency across
every mode and transition, seeded Endless streaming stability; part of
`tools/run_tests.sh`), `tests/visual/city_tour.tscn` (per-city captures and
100+ jump Endless soaks), `tests/visual/ui_gallery.tscn` (19 UI states in any
language and window size). Tests quit through `tests/test_exit.gd`.

**1.0.0-rc1 additions:** `tests/cat_integration.tscn` (all six cats through
real jumps: every key pose shown, identical trace) and `tests/charge_clock.tscn`
(charge clock under long frames), both in `tools/run_tests.sh`;
`tests/unit/test_cat_art.gd`. These tools are not part of the default run,
because they depend on host timing or a GL driver:
`tests/visual/cat_sheet.tscn` (animation sheet of all six cats),
`tests/visual/render_probe.tscn` (frame time, primitives and draw calls per
decor layer), `tests/visual/charge_hitch_probe.tscn` (real-loop charge vs.
key hold with injected long frames) and `tools/fps_charge_study.gd`
(deterministic charge-clock model).

**1.0.0-rc2 additions** (all in `tools/run_tests.sh` unless noted):

| Suite | What it checks |
|---|---|
| `tests/unit/test_charge_timer.gd` | `ChargeTimer` on a manual clock: steady and jittered rates give the shipped hold, the stall-before-release rule and its threshold, mid-hold and multiple stalls, the clamp |
| `tests/charge_timing.tscn` | Deterministic: the real `Game` and `InputController` with a controlled clock and test-driven frames. Normal charging, stalls in the middle and right before the release, several stalls, max charge, focus loss and interrupted input, pause and resume, meter = jump (216 checks) |
| `tests/charge_clock.tscn` | Same as RC1 plus the reviewer's 250 ms stall-before-release case on the real wall clock |
| `tests/charge_realtime.tscn` | Real engine loop without `--fixed-fps`, real key events, stalls with `OS.delay_msec`; game hold vs press/release handler time (run with `--max-fps 60`) |
| `tests/e2e_probe_check.tscn` | The landing window that the Web E2E aims at (`E2EProbe.success_window`) agrees with the real game: holds just inside both ends land, holds just outside do not (Classic and Endless, 4 jumps each) |
| `tests/visual/draw_probe.tscn`, `tests/visual/layer_probe.tscn` | Not in the default run (need a GL driver): draw calls per frame and per layer, comparable across commits; see `release/PERFORMANCE-RC2.md` |

The Web E2E was rewritten for RC2; see section 4, "Since RC2".

---

## Original baseline results

| Suite | Command | Result | Report |
|---|---|---|---|
| Unit tests | `godot --headless --path . res://tests/test_runner.tscn` | **71 tests, 71 passed, 0 failed, 1046 assertions** (32 ms) | `tests/reports/last_run.txt` |
| Integration autopilot | `godot --headless --path . res://tests/autopilot.tscn -- --mode=integration` | **52 checks, 0 failed**, `AUTOPILOT_DONE mode=integration failures=0` | `tests/reports/integration_run.txt` |
| Web end-to-end | `NODE_PATH=… /opt/homebrew/bin/node tools/webtest/web_test.js` | **40 checks, 0 failed** across iPhone 13 / Pixel 5 / desktop profiles | `tests/reports/web_test_report.txt` |
| Screenshot suite | `godot --path . --resolution 720x1280 --position 40,20 res://tests/autopilot.tscn -- --mode=shots` | 10 / 10 screenshots captured; touch auto-play `landed=11 completed=true score=36` | — |

Convenience wrapper: `tools/run_tests.sh` (unit + integration),
`tools/run_tests.sh --shots` (also regenerates screenshots),
`tools/run_tests.sh --web` (also runs the Playwright suite; requires Node with
Playwright available and `builds/web/index.html` built). Set `GODOT_BIN` if
`godot` is not on `PATH`; set `NODE_BIN_OVERRIDE` to pick a specific Node
binary.

> Godot 4.8 headless prints `Stack underflow!` / `exit_function` chatter on
> shutdown. It is harmless and filtered out by the scripts and in the commands
> below with `grep -v "Stack underflow\|exit_function"`.

---

## 1. Unit tests — `tests/unit/test_*.gd`

`tests/test_runner.tscn` runs `tests/test_runner.gd`, which preloads each
`tests/unit/test_*.gd` script (extending `tests/test_case.gd`) and calls every
`test_*` method. 71 tests, 1046 assertions, no scene tree needed, runs in
milliseconds.

| File | Tests | Covers |
|---|---|---|
| `test_tuning.gd` | 8 | Resource loads with the shipped values; `charge_ratio` clamping (negative, zero, half, full, over-hold); distance endpoints; distance strictly increasing with hold; ease-in curve shape; inverse consistency; apex/air-time scaling with distance; positive time windows |
| `test_jump_calculator.gd` | 7 | Required jump length and direction; zero-length jump is safe; landing point = start + distance; arc starts and ends on the ground plane; apex at the midpoint; symmetric arc with clamped progress; vertical speed sign |
| `test_landing_evaluator.gd` | 11 | Centre is perfect; perfect boundary; normal landing region; rim inside the surface teeters; rim just outside the surface catches the edge then teeters; far miss falls; lateral miss falls; the decorative strip is not landable; landing-rect boundaries; tuning changes are respected |
| `test_score_manager.gd` | 10 | Constants; normal +1; perfect +2; three consecutive perfects give the +3 bonus and reset the streak; a normal landing resets the streak; six perfects trigger two bonuses and score 18; reset clears state; 12 perfects score 36; worst case (12 normals) scores 12 |
| `test_route.gd` | 11 | Route has 12 jumps; passes `RouteManager.validate(tuning)`; at least six distinct rooftop styles and several designs; varied distances and directions; steps are cardinal with non-negative gaps; consecutive rooftops never overlap; every jump can be perfected from the previous centre; route stays completable after landing near the arrival edge; the first three jumps are the most forgiving; a tap is always too short; holding past max overshoots |
| `test_save_data.gd` | 8 | Defaults on a fresh save; corrupt values fall back to defaults; first positive scoring run sets a record; a record requires a strictly higher score; run counters; best score persists across reload; settings persist and emit `setting_changed`; `reset_all` restores defaults (all against an isolated test file) |
| `test_localization.gd` | 10 | Supported languages; both tables have the same keys and no empty strings; brand and tutorial strings; Bosnian diacritics; placeholder formatting; unknown key falls back to the key; fallback to English when Bosnian lacks a key; switching emits a signal and persists; unsupported language is rejected; auto-detection maps regional locales to Bosnian |
| `test_frame_rate.gd` | 6 | Charge clamps at the maximum hold; identical charge time gives identical distance at any simulated fps; measured hold matches real time within one frame; jump distance and landing result identical across frame rates; analytic landing does not drift with step size |

Run:

```bash
GODOT="$HOME/Documents/tools/godot/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path . res://tests/test_runner.tscn 2>&1 \
  | grep -v "Stack underflow\|exit_function" | tail -n 3
```

---

## 2. Integration autopilot — `tests/autopilot.tscn -- --mode=integration`

The autopilot instantiates the **real** `scenes/main/main.tscn`, points `Save`
at an isolated file (`user://krovovi_autopilot.cfg`), forces English, mutes
audio and drives the game exclusively through **real input events**
(`Input.parse_input_event` with `InputEventScreenTouch`, `InputEventScreenDrag`,
`InputEventMouseButton`, `InputEventKey`), plus the same focus notifications the
engine sends (`NOTIFICATION_APPLICATION_FOCUS_OUT`). It never calls gameplay
functions directly to perform a jump.

It writes each check to `tests/reports/integration_run.txt` as it goes. Latest
run: **52 checks, 0 failed**. The checks, in order:

**Menu & settings**
- `menu_visible_at_start`, `menu_brand_text`
- `language_switch_menu` (Play → Igraj) and `language_switch_back`
- `music_toggle_on/off`, `sfx_toggle_on/off` via real clicks on the settings rows

**First run & failure path**
- `play_button_starts_run` (click Play)
- `tutorial_shown_first_run` ("Hold. Release." visible)
- `rapid_tap_launches_short_jump state=2 dist=1.03` — a quick tap with Space
  performs the *shortest* jump and lands short of the first target
- `short_jump_ends_in_game_over`, `game_over_score_zero`
- `tutorial_not_marked_after_failure` — the hint stays for a failed first attempt
- `play_again_starts_fresh_run`, `tutorial_shown_again`

**Touch semantics**
- `touch_starts_charge` (touch down enters CHARGING)
- `second_touch_ignored` (a second finger does not restart or alter the charge)
- `touch_cancel_aborts_charge` (`InputEventScreenTouch.canceled` cancels without jumping)

**First success, tutorial retirement, HUD**
- `space_jump_lands_perfect state=4 score=2` (Space hold of the tuned window lands PERFECT)
- `tutorial_done_after_first_success`, `hud_score_updated`, `hud_best_live`
- `perfect_hint_on_second_jump` (the next hint teaches the perfect zone)

**Pause / resume / focus loss**
- `pause_button_opens_pause`, `input_ignored_while_paused`, `resume_restores_game`, `score_kept_after_resume`
- `no_phantom_jump_after_resume` (index stays 1)
- `space_charge_after_pause_resume` (Space still charges after resume)
- `space_charge_cancelled_cleanly`
- `focus_loss_auto_pauses`, `resume_after_focus_loss`, `charge_before_focus_loss`
- `focus_loss_mid_charge_pauses_and_cancels`, `resume_after_cancelled_charge_idle`, `charge_works_after_resume`
- `abort_charge_returns_to_idle` (pause cancels a charge; there is no stuck charge)

**Navigation**
- `pause_restart_resets_run`, `pause_menu_returns_to_menu`, `entered_run_after_menu`
- `returning_player_has_no_tutorial` (hint does not come back once the save says the first jump succeeded)

**Full route & persistence**
- `full_route_completes j1:P(s=2) … j12:P(s=36)` — every jump of the 12-jump
  route performed with real Space holds, each landing PERFECT
- `full_route_score_math score=36 expected=36 perfects=12 streak=0`
- `completion_shows_score`, `completion_perfect_count`
- `best_persisted`, `new_record_flagged`, `run_counted_as_completed`
- `completion_replay_resets`, `menu_shows_persisted_best`, `repeated_restart_stable`

Run (takes a few minutes because it plays the full route in real time):

```bash
"$GODOT" --headless --path . res://tests/autopilot.tscn -- --mode=integration 2>&1 \
  | grep -v "Stack underflow\|exit_function" | grep -E "FAIL|checks,|AUTOPILOT_DONE"
```

Note: the headless display server reports an expanded 1280×1280 canvas (or
similar), so screenshots are not taken in this mode. Layout is still exercised
by the UI checks (button clicks are resolved from real control rectangles).

---

## 3. Screenshot suite — `tests/autopilot.tscn -- --mode=shots`

Runs the real game in a **720×1280 window** (canvas == window), which makes
window mode effectively a native-resolution run of the Game, HUD, overlays,
Backdrop and transitions, and saves ten PNGs to `tests/screenshots/`:

| File | Moment |
|---|---|
| `01_menu.png` | Main menu: wordmark, resting cat on the roof, Play, best chip, settings |
| `02_gameplay_start.png` | First jump: HUD, tutorial "Hold. Release.", cat IDLE with target preview |
| `03_pause.png` | Pause card with Resume / Restart / Main menu and settings |
| `04_charging.png` | Mid-charge: crouched cat, internal charge feedback (no power meter) |
| `05_airborne.png` | Mid-air arc |
| `06_perfect.png` | Perfect landing feedback ("PERFECT" banner, sparkles) |
| `07_perfect_streak.png` | Third consecutive perfect: streak bonus banner |
| `08_gameplay_second_roof.png` | On the second roof after the camera has moved on |
| `09_game_over.png` | Game over card after an overcharged jump: score, best, New best chip, buttons |
| `10_route_complete.png` | Route complete card: score 36, best 36, 12 / 12 perfect landings |

After saving the ten screenshots the same run lets a touch-input auto-player
finish the route; it reports `touch auto-play landed=11 completed=true score=36`
(the 12th landing triggers the completion screen, hence 11 "landed" returns
before the celebration ends).

```bash
"$GODOT" --path . --resolution 720x1280 --position 40,20 res://tests/autopilot.tscn -- --mode=shots 2>&1 \
  | grep -E "screenshot |touch auto|AUTOPILOT_DONE|SCRIPT ERROR"
```

---

## 4. Web end-to-end — `tools/webtest/web_test.js`

### Since RC2: state-based checks

The build is opened with `?e2e=1`. Only then does
`scripts/systems/e2e_probe.gd` publish a read-only snapshot of the game to
`window.krovoviE2E` once per frame:

* screen and game state, route, jumps, score;
* landings and their outcome, charge, the landing window;
* the launch hold;
* wall-clock frame time;
* run ends;
* the centres of the menu's Journey button and the chapter screen's Classic
  button (`ui`), so the test taps the real buttons instead of guessed
  coordinates.

Without the parameter the probe does not exist. It never sends input or
changes state.

Checks wait on that state, not on pixel diffs or fixed sleeps. Waits are
budgeted in game seconds (the probe's process clock), so a slow renderer gets
the same game time, never a longer timeout. Navigation taps use the button
centres the probe reports (`ui`); pixels are only used to find the amber
primary button (Resume / Play again). All actions are real browser input: CDP
touch events, Playwright mouse and keyboard.

Per profile (iPhone 13 and Pixel 5 emulation; desktop 1280×800):

* **Boot and mobile guards.** The page boots to the menu. CSS guards and the
  viewport meta are in place. A drag does not scroll or zoom.
* **Starting and pausing.** Journey on the menu opens the chapter screen and
  Classic there starts the fixed route at IDLE.
  Visibility loss pauses (the HUD button on desktop). A tap outside the card
  does nothing. Resume returns to the game.
* **Successful landing (its own test).** The probe publishes the charge
  window that lands the next jump. `tests/e2e_probe_check.tscn` keeps that
  window honest against the real game. The test releases at the first frame
  where both the current charge and one more frame lie inside the window,
  because the release is handled at the next frame or the one after. On
  frames over ~333 ms the release rule can add one more frame, so the test
  leaves room for two. Checks:
  `landing_success`, `landing_matches_window` (inside lands, outside does
  not, at any frame rate) and `landing_scores_and_keeps_playing`.
* **Real input (its own test).** Press starts a charge with the right input
  kind, and release launches a jump. The game's hold is compared with the
  time between the page handling the press and the release, recorded in the
  capture phase before Godot. The tolerance is two of the longest frames seen
  during the hold, plus 10 ms. The events' own timestamps and the browser's
  delivery delay (timestamp to handling) are reported too.
* **Intentional loss (its own test).** Hold to full charge and 0.4 game
  seconds more. The run must end by a fall (*too far*) and the game over card
  must open. Play again restarts.
* **Clean run.** No console errors and no failed requests. The report logs
  the gameplay frame time measured in the browser.

**BLOCK.** Some checks cannot be decided on a slow host. When the measured
frame time makes a check meaningless, the check is reported as `BLOCK` with
the numbers:

* `landing_success`: the charge a release can still add is wider than the
  rest of the landing window, or the browser handed the release to the page
  more than one frame after creating it, so the game could not see it in
  time;
* `input_hold_matches_real_hold`: the tolerance exceeds a quarter of the
  maximum charge. `BLOCK` is not a pass: the
summary counts it separately and the script exits with code 2 (1 if any
check failed).

**What this is and is not.** "iPhone 13" and "Pixel 5" are Chromium device
emulation: viewport, DPR, touch and user agent, rendered by Chromium. They
are **not Safari, not WebKit and not a device**. The report says so in every
run and lists iOS Safari/WebKit, physical devices and hardware WebGL as not
covered. In the CI container only SwiftShader software WebGL is available.

The description below is the original pixel-based flow (M0–RC1), kept for
the baseline results.

### Original flow (until RC1)

A Node script using **Playwright 1.66 + Chromium 1255** (Chrome for Testing,
headless, software WebGL via `--use-angle=swiftshader --enable-unsafe-swiftshader`,
muted). It serves `builds/web/` from a local HTTP server, opens it and drives it
like a player. Screenshots go to `tests/screenshots/web_*.png`, the report to
`tests/reports/web_test_report.txt`; exit code is non-zero on any failure.

```bash
cd krovovi
export NODE_PATH="$HOME/Documents/tools/webtest/node_modules"
/opt/homebrew/bin/node tools/webtest/web_test.js
```

Run it after every `tools/build_web.sh`. Profiles (Chromium emulation, **not
real devices**):

| Profile | Viewport | DPR | Input | Checks |
|---|---|---|---|---|
| iPhone 13 | 390×844 | 3 | touch (`isMobile`, `hasTouch`, mobile Safari UA) | 15 |
| Pixel 5 | 393×851 | 2.75 | touch (Android Chrome UA) | 15 |
| Desktop | 1280×800 | 1 | mouse + keyboard | 10 |

**Mobile flow (iPhone 13 and Pixel 5, 15 checks each):**

- `css_touch_action_none`, `css_overscroll_and_select_blocked`, `viewport_meta_cover_no_zoom`
- `drag_does_not_scroll_or_zoom` — CDP touch drag across the canvas leaves `scrollX/Y = 0` and `visualViewport.scale = 1`
- `tap_play_enters_gameplay` + `no_modal_in_gameplay` — tapping the Play button (located from pixels: longest amber run) changes ≥ 10 % of the screen and no pause/result card is showing
- `visibility_hidden_pauses` — overrides `document.hidden`, dispatches `visibilitychange` on `document`, screen changes ≥ 10 % → pause card appears
- `pause_card_has_resume_button` — an amber primary button is found inside the pause card
- `tap_outside_pause_card_does_nothing` — tapping a corner outside the card leaves pause open
- `tap_resume_returns_to_game`
- `hold_release_lands_and_keeps_playing` — touch hold ≈ 0.97 s on the play area, release; verified that play continues (no game-over card)
- `score_region_changed_after_jump` — the HUD score crop changes (pixels differ)
- overcharged jump (hold 3 s, far beyond the 1.4 s cap → clamped to max distance → overshoot): `overcharged_jump_ends_in_game_over` with an amber Play-again button on the card
- `tap_play_again_restarts` (card disappears)
- `no_console_errors`, `no_failed_requests`

**Desktop flow (10 checks):** `click_play_enters_gameplay`,
`no_modal_in_gameplay`, `space_hold_release_jumps_and_keeps_playing`,
`score_region_changed_after_space_jump` (the 0.97 s Space hold lands PERFECT:
score +2, "PERFECT" ribbon visible in `web_desktop_03_after_space_jump.png`),
`hud_pause_button_opens_pause`, `click_resume_returns_to_game`, a second Space
jump, `setViewportSize(900, 1200)` then `no_console_errors`,
`no_failed_requests`.

**Why the web checks assert persistent outcomes:** under software WebGL a
single 3× DPR screenshot can take longer than the 0.5 s jump flight. Capturing
"mid-air" frames on the 390 px profile is therefore neither reliable nor
meaningful; instead the checks compare before/after screenshots, score-region
crops, modal presence and continued play. The mobile hold of ~0.97 s lands as a
NORMAL (+1) in the mobile profile (timing variance of the slow emulated
renderer), while the same hold on the faster desktop profile is PERFECT (+2) —
this is an artefact of software-rendered emulation, not of the landing logic
(the analytic jump math is independent of frame rate and is covered by unit
tests and the windowed suite).

---

## 5. Manual / visual review performed

- All 10 native screenshots were opened and inspected after the final
  regeneration (menu, gameplay start, pause, charging, airborne, perfect,
  streak banner, game over, route complete).
- Web screenshots were opened and inspected: branded loading screen, iPhone
  menu, charging, game-over card, Android game over, desktop menu, pause and
  the 900×1200 resize. During review the pause/game-over horizon haze edge was
  found to be a hard rectangle and replaced with a soft gradient
  (`scripts/gameplay/backdrop.gd`); the loading-screen text order/animation and
  the haptics row visibility were also adjusted from review findings.

---

## 6. What was NOT verified (read before claiming "done")

- **Real devices.** No physical iPhone, iPad, Android phone or real Safari /
  Firefox / Edge / desktop Chrome was used. "iPhone 13" and "Pixel 5" are
  Chromium emulation profiles (viewport, DPR, touch events, UA). iOS Safari
  specifically uses a different browser engine and audio/touch quirks that this
  suite cannot reproduce; the single-threaded WebAssembly build was chosen to
  avoid the SharedArrayBuffer requirement, but that has not been confirmed on
  real iOS hardware.
- **Audio output.** The browser was launched with `--mute-audio`, and unit /
  integration runs disable audio. Tracks and effects exist, load without
  errors, and the code paths run, but the mix and character have not been
  listened to on a phone (or verified here by ear).
- **Haptics.** `Input.vibrate_handheld` is not available in headless Chromium
  or the desktop run, so vibration was not observed on hardware. The Haptics
  row is hidden on platforms where `Audio.haptics_supported()` is false
  (desktop, web non-Android, iOS) and shown on native mobile / Android web.
- **Real tab-switch behaviour.** Auto-pause on visibility loss was verified by
  dispatching the real `visibilitychange` event with `document.hidden`
  overridden in Chromium, and the focused-out notification in the Godot
  autopilot. Backgrounding an actual mobile browser, locking the phone, or
  receiving a real incoming call during a charge was not tested.
- **Multi-touch beyond two fingers / palm rejection / OS gesture edges.** Only
  the second-touch-ignored and OS-cancel paths are tested.
- **Performance on low-end phones.** Software-rendered Chromium is far slower
  than a real GPU; no frame-time budgets were measured on mobile hardware.
- **Native Android / iOS exports.** Not built or run on hardware. An iOS preset
  exists and was verified to generate an Xcode project headlessly, but no Xcode
  build, signing, simulator run or device install was performed here. No
  Android preset is included.
- **Accessibility.** No screen-reader pass (VoiceOver/TalkBack), no automated
  contrast or reduced-motion audit. Button tooltips act as accessible
  descriptions in the UI, and touch targets are generous (primary buttons ≈
  400 × 90 design px, pause button 66 × 66), but that is design intent, not a
  certified audit.
- **Persistent storage on web across real browser restarts.** Saving is
  exercised in the Godot autopilot on desktop `user://`; the web build relies
  on Godot's IndexedDB-backed `user://`, which was not explicitly tested for
  persistence across a closed and reopened browser.
