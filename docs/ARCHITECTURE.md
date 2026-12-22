# Architecture

KROVOVI is a small, self-contained Godot 4.8 project. Everything visible in the
game — the cat, the rooftops, the skyline, the painterly particles, the UI cards
and buttons, the icon — is **drawn procedurally in GDScript** from a single
seven-colour palette. Only fonts and audio are external files. There are no
textures, atlases, shaders or add-ons to keep in sync.

This document describes how the pieces fit together. For tuning values and
authoring workflows see [TUNING.md](TUNING.md); for test coverage see
[TESTING.md](TESTING.md).

---

## 1. Top-level scene graph

`scenes/main/main.tscn` is the only scene in `run/main_scene`. Its root node
carries `scripts/ui/main.gd`, which builds the whole application tree in code:

```
Main (Control, full rect)                         scripts/ui/main.gd
├── Backdrop (Control)                            scripts/gameplay/backdrop.gd
├── Game (Node2D, hidden on menu)                 scripts/gameplay/game.gd
│   ├── world (Node2D)        camera pan/zoom applied here
│   │   ├── rooftops (Node2D) 13 placements, z ≈ 100
│   │   ├── shadow (CatShadow, z = 999)
│   │   ├── cat (Cat, z = 1000)
│   │   ├── fx (FeedbackFx, z = 1100)
│   │   └── rooftop motion (smoke, string lights) on each roof
│   ├── input (InputController, child of Game, always processes)
│   └── camera (CameraRig, plain RefCounted)
├── Hud (Control, z = 2000)                       scripts/ui/hud.gd
├── MainMenu (Control, z = 2000)                  scripts/ui/main_menu.gd
│   └── Stage (Node2D) + MenuRoof (Rooftop) + Cat (resting)
├── PauseMenu (ModalOverlay, z = 2100)            scripts/ui/pause_menu.gd
├── GameOver (ModalOverlay, z = 2100)             scripts/ui/game_over_screen.gd
├── Completion (ModalOverlay, z = 2100)           scripts/ui/completion_screen.gd
└── Fade (ColorRect, z = 3000)                    transition curtain
```

The `.tscn` files under `scenes/` are deliberately thin: each holds one root
node with its script. `Main` adds the UI layers above the gameplay world with
explicit `z_index` values because the world uses z-indices for isometric depth.
`Fade` is topmost and blocks input while a screen transition is running.

### Why one canvas?

The project is 2D with a fixed design resolution of **720 × 1280** and stretch
mode `canvas_items` / aspect `expand` (`project.godot`). With `expand`, the
game always fills the screen on any aspect ratio: portrait phones get extra
height (e.g. 720 × 1558 on a 390 × 844 CSS viewport), desktops and tablets get
extra width (e.g. 2048 × 1280 in a 1280 × 800 browser). All layout code reads
`size` instead of assuming 720 × 1280:
`Main._layout()` pushes the safe top/bottom margins to the HUD and the view
size to the game; the menu centres its bottom block; overlays centre their
cards; the camera frames the two active rooftops inside the visible viewport.

World and UI live in the same canvas so a single coordinate space is used for
hit-testing and transitions; the world never uses `Camera2D` (see §5).

---

## 2. Autoloads

Declared in `project.godot`, in this order:

| Autoload | Script | Responsibility |
|---|---|---|
| `Save` | `scripts/systems/save_data.gd` | Persistent data and settings in a `ConfigFile` at `user://krovovi_save.cfg` (IndexedDB-backed on web). Signals `setting_changed`, `best_changed`. `save_path` is overridable so tests never touch player data. |
| `Loc` | `scripts/systems/localization_manager.gd` | Loads `res://localization/<code>.json`, exposes `Loc.t(key, args)`, `set_language`, `toggle_language`, signal `language_changed`. Missing keys fall back to English and then to the key itself. |
| `Audio` | `scripts/systems/audio_manager.gd` | Original SFX one-shot pool, charge/air loops, ambient `dusk_theme.ogg`; separate `Music` and `SFX` audio buses; fade in/out; `notify_user_gesture()` unlocks web audio on the first input; optional haptics through `Input.vibrate_handheld` where supported. |

`Save.DEFAULTS` is the authoritative schema:

```gdscript
save_version, best_score, best_perfects, runs_played, route_completions,
tutorial_done, language ("", "en", "bs"), music_on, sfx_on, haptics_on
```

`Save.submit_run(score, perfects, completed)` returns
`{score, previous_best, best, new_record}` and increments `runs_played`
(and `route_completions` on a finished route). `new_record` is true when
`score > previous_best` and `score > 0`.

`Save` is loaded lazily on first access and written immediately on every
mutating call, so a closed tab never loses a best score or a setting.

---

## 3. Coordinates and isometric projection

Gameplay never works in pixels. Positions are **ground coordinates**
`Vector2(u, v)` in gameplay units, plus a height `z`:

```
Iso.project(ground, z):
    x = (u - v) * 46
    y = (u + v) * 46 * 0.55 * 0.5 - z * 50
```

(`scripts/utilities/iso.gd`: `UNIT = 46`, `SLOPE = 0.55`, `Z_SCALE = 50`.)
This is a 2:1 dimetric projection: one ground unit along `u` or `v` moves 23 px
vertically and 46 px horizontally. `Iso.unproject` is the inverse for a known
height.

Consequences:

- **Jump math, landing tests, route geometry and the camera framing are all in
  ground/height units**, independent of resolution, pixel density or zoom.
- Rooftops are axis-aligned rectangles in ground space (`RooftopDef.top_rect_local`,
  `landing_rect_local`), so landing checks are simple `Rect2.has_point` and
  distance-to-rectangle calculations.
- A `RooftopGeometry` (`scripts/gameplay/rooftop_geometry.gd`) combines a
  `RooftopDef` with its ground-plane centre and converts to world pixels with
  `to_world(ground, z)`. `Rooftop` (the `Node2D`) draws itself from the same
  geometry; `Cat` and `FeedbackFx` are positioned via `Iso.project`.

---

## 4. Route, rooftops and world

### Data resources

- **`RooftopDef`** (`resources/rooftops/*.tres`, 7 files): id, display name,
  style (`TERRACOTTA`, `TOWNHOUSE`, `FLAT_CHIMNEY`, `GARDEN`, `SKYLIGHT`,
  `TOWER`), width/depth, facade depth, landing insets, palette overrides,
  decoration seed and optional chimney smoke.
- **`RouteStep`**: a destination rooftop, a cardinal `direction` (`Vector2i`)
  and a `gap` between the visual top edges.
- **`RouteDef`** (`resources/routes/dusk_route.tres`): an id, display name and
  ordered list of steps. Step 0 is the starting roof; every following step is
  one jump. `dusk_route` has 13 steps = **12 jumps**.

| # | Rooftop | Style | Direction | Gap | Perfect-only score |
|---|---|---|---|---|---|
| 0 | terracotta_wide | Wide terracotta roof | — | — | — |
| 1 | terracotta_wide | Wide terracotta roof | (1, 0) | 0.0 | 2 |
| 2 | flat_chimney | Flat roof with chimney | (1, 0) | 1.6 | 4 |
| 3 | garden | Rooftop garden | (0, 1) | 0.7 | 9 |
| 4 | terracotta_small | Little tiled roof | (1, 0) | 1.5 | 11 |
| 5 | skylight_hall | Hall of skylights | (0, 1) | 3.0 | 13 |
| 6 | townhouse | Narrow townhouse | (-1, 0) | 1.2 | 18 |
| 7 | flat_chimney | Flat roof with chimney | (0, 1) | 2.2 | 20 |
| 8 | old_tower | Old-town tower | (1, 0) | 3.0 | 22 |
| 9 | garden | Rooftop garden | (0, 1) | 3.2 | 27 |
| 10 | terracotta_small | Little tiled roof | (-1, 0) | 2.2 | 29 |
| 11 | townhouse | Narrow townhouse | (0, 1) | 3.4 | 31 |
| 12 | old_tower | Old-town tower | (-1, 0) | 3.3 | 36 |

(Directions and gaps shown for step *i* describe how it is placed relative to
step *i − 1*; scores are cumulative for an all-perfect run: +2 each, +3 bonus
on every third consecutive perfect.)

### Placement

`RouteManager.build()` places step *i* by moving from the previous roof's
centre along `direction` by
`prev.half_extent(dir) + gap + next.half_extent(dir)`, where `half_extent` is
half the visual top width/depth along that cardinal axis. The route therefore
touches or separates the visual roof tops exactly by `gap`; the landing surfaces
sit inside those tops (decorative strips on far edges are excluded through
`landing_inset_u/v`).

`RouteManager.validate(tuning)` reports human-readable warnings when a step
cannot be reached or perfected with the given tuning; tests call it on the
shipped route.

### Drawing

`Rooftop` draws the facade, windows (some lit, some dark, deterministic from the
roof seed), roof tiles or gravel or checkerboard top, cornice, the landing
inlay (a small diamond mark at the landing centre), chimneys, skylights, trees,
planters, string lights, domes/tower details — all with `draw_polygon`,
`draw_rect`, `draw_circle`, `draw_line`, `draw_arc` and gradients. Ambient
animation (`RooftopMotion`) adds slow smoke puffs and twinkling lights; it is
purely visual and never touches gameplay state.

`Backdrop` (`scripts/gameplay/backdrop.gd`) paints the dusk gradient, stars,
low amber sun with halo, drifting clouds, birds, distant hills and four
parallax skyline layers (domes, minarets, spires, towers, lit windows). It pans
with the gameplay camera through `Backdrop.set_pan(game.camera_pan())` and eases
back to zero on the menu. A soft haze band grounds the bottom of the scene.

---

## 5. Camera

`CameraRig` (`scripts/gameplay/camera_rig.gd`) is a plain `RefCounted` that
computes a pan/zoom transform applied by `Game` to its `world` node. It does not
use `Camera2D` and never rotates.

- **Framing:** `set_target(roofs)` is given the current and next rooftop while
  playing (the full remaining pair during celebration). `_frame()` projects the
  rooftops' corners and an arc headroom (`ARC_HEADROOM = 96 px`) into view
  space and computes the pan and zoom (`MIN_ZOOM = 0.52`, `MAX_ZOOM = 1.14`,
  `SIDE_MARGIN = 40`) that keep both roofs inside the viewport below the HUD
  safe area and above the tutorial/hint area.
- **Smoothing:** pan and zoom move exponentially toward the target
  (`FOCUS_RATE = 3.6`, `ZOOM_RATE = 3.0` in `update(delta)`), frame-rate
  independent.
- **Feedback:** `pulse(strength)` and `bump(strength)` add a short springy
  zoom kick on perfect landings and takeoffs without rotating or jarring the
  framing.
- **Ordering:** `Game` schedules the camera move `CAMERA_DELAY = 0.3 s` after a
  successful landing (0.34 s after the final roof of the route) so the landing
  animation reads before the view slides to the next pair.

The menu roof and cat are independent of the camera rig (they sit in the menu's
own `Stage` node centred in the lower half of the screen).

---

## 6. Input

`InputController` (`scripts/gameplay/input_controller.gd`) turns touch, mouse
and keyboard into a single logical input:

- **Touch:** first finger press starts a charge, its release jumps; additional
  fingers are ignored; `InputEventScreenTouch.canceled` (or a cancel from the OS)
  aborts the charge without jumping.
- **Mouse:** left button press/release (desktop only, for web/desktop testing
  and play). `emulate_mouse_from_touch` and `emulate_touch_from_mouse` are both
  off in `project.godot`, so a touch can never be double-counted as a mouse
  event and vice versa.
- **Keyboard:** Space press/release; `InputEventKey.echo` is ignored.
- **Stuck key/button safety:** focus loss and pause call `force_release()` which
  clears the held state and emits cancel if needed; the controller resets its
  state whenever the game leaves a run.

The controller emits `pressed`, `released`, `cancelled`; `Game` ignores them
unless it is running and in the right state. Pausing cancels a charge rather
than resuming it mid-hold (verified by the integration suite).

The HUD pause button and overlay buttons never take keyboard focus while a run
is active (HUD pause button is `FOCUS_NONE`) and every screen transition
releases viewport focus before hiding a button, so Space can never re-trigger a
hidden menu button and hidden buttons cannot receive synthetic clicks.

---

## 7. Gameplay state machine

`Game` (`scripts/gameplay/game.gd`) is the single gameplay controller.

```gdscript
enum State { IDLE, CHARGING, AIRBORNE, LANDING, PERFECT, TEETER, FALLING, CELEBRATING }
```

```
IDLE ──press──▶ CHARGING ──release──▶ AIRBORNE ──▶ (resolve landing)
  ▲                │                                │
  │                └─cancel / pause──▶ IDLE         ├─ NORMAL ──▶ LANDING ──▶ IDLE (index+1)
  │                                                 ├─ PERFECT ─▶ PERFECT ──▶ IDLE (index+1)
  │                                                 ├─ TEETER ──▶ TEETER ──▶ FALLING ─▶ run_ended("fall")
  │                                                 └─ FALL ────▶ FALLING ─▶ run_ended("fall")
  └──────────────── after last roof ── CELEBRATING ─▶ run_ended("complete")

Any press during LANDING / PERFECT (except on the last roof) jumps straight to
CHARGING; a press made during AIRBORNE is remembered and starts CHARGING on the
landing frame (see "Instant re-charge").
```

Key behaviours:

- **Charging:** `_hold += delta` clamped to `max_charge_time`. `_charge_ratio`
  is published for the cat, camera preview and feedback; the cat moves through
  `CHARGING` to `FULL` (fur standing, ears flat, tail flicking). There is no
  permanent on-screen power bar. `Audio` cross-fades a rising charge loop that
  stops at full charge. A haptic tick fires at full charge.
- **Release → launch:** `_launch_jump()` computes the jump **once** from
  `JumpTuning` and the current target direction:
  - `ratio = clamp(hold / max_charge_time, 0, 1)`
  - `distance = lerp(min_distance, max_distance, ratio ^ charge_exponent)`
  - `apex = lerp(apex_min, apex_max, (distance - min_distance) / (max_distance - min_distance))`
  - `air_time = lerp(air_time_min, air_time_max, same normalised distance)`
  - `landing_ground = from_ground + direction * distance`

  During `AIRBORNE`, `_flight_t` advances by `delta` and the position is
  `JumpCalculator.arc_point(...)` evaluated at `progress = _flight_t / air_time`
  with `z = 4 * apex * k * (1 - k)`. Because both the landing point and the arc
  are closed-form functions of time, results are identical at any frame rate.
  If the charge is held past full, the distance is clamped to `max_distance`
  (an overhold jumps the maximum distance — the integration suite verifies it
  is handled, and overcharging past a shorter target falls long).
- **Landing resolution:** at `progress >= 1`, `LandingEvaluator.evaluate()`
  classifies the landing (see [TUNING.md](TUNING.md#landing-evaluation) for the
  exact geometric rules):
  - `PERFECT`: inside the landing rect and within `perfect_radius` of the
    landing centre → `ScoreManager.register_landing(true)`, `PERFECT` state,
    sparkles, ring pulse, camera pulse, perfect sound, `perfect_feedback`.
  - `NORMAL`: inside the landing rect and inside the rect shrunk by
    `edge_safe` → `register_landing(false)` (resets streak), `LANDING` state,
    dust puff, landing sound.
  - `TEETER`: inside the landing rect but within `edge_safe` of the rim, or
    outside it by at most `teeter_band` (paws catch the rim) → cat wobbles on
    the rim, `TEETER_TIME = 0.9 s`, then falls.
  - `FALL`: anything else → `FALLING` with `FallKind.SHORT` or `OVERSHOOT`
    (from the sign of the landing offset along the jump direction);
    `FALL_TIME = 1.02 s` of tumble, then the run ends.
- **After a successful landing:** `index` advances, `tutorial_done` is persisted
  on the first successful landing, first-run hints are chosen for the next jump
  (`hint.perfect` after the first landing, `hint.streak` after the second), the
  cat returns to `IDLE` once the landing pose has played (`LANDING` 0.26 s,
  `PERFECT` 0.62 s), and after `CAMERA_DELAY` the camera focuses the new pair
  of roofs.
- **Instant re-charge (no landing pause):** the landing pose is never a lockout.
  A press during `LANDING` or `PERFECT` calls `_begin_charge()` immediately
  (the pose's feedback — dust, popups, sound, score — still fires). A press
  made while `AIRBORNE` sets `_pending_press`; if the pointer is still down at
  the landing, `_land_success()` starts the next charge on that same frame, and
  the hold counts from the landing, not from the mid-air press. Letting go
  before the landing, cancelling, pausing or falling clears the pending press.
  On the last roof no charge starts: the pose still leads into `CELEBRATING`.
  `ChargeTimer.press()` is called at the moment charging really begins, so the
  hold, the displayed meter and the Ranked input timestamps stay the same
  clock.
- **Route completion:** landing on the final roof (index 12) enters
  `CELEBRATING` (`CELEBRATE_TIME = 1.75 s`) and emits `run_ended("complete", summary)`.
- **Run end:** `_finish_run(kind, emit_signal)` submits the score through
  `Save.submit_run(score.score, perfects, completed)`, optionally plays the
  new-best or complete sting, updates audio loops and emits `run_ended` with
  `{score, best, new_record, perfects, total_jumps, completed}`.
- **Pause:** `set_paused(true)` forces input release, aborts a charge back to
  `IDLE`, stops the charge/air loops, and sets `process_mode = DISABLED`.
  `set_paused(false)` re-enables processing and restarts the air loop only if
  the cat was already airborne (so an interrupted charge is never resumed).
  The `InputController` is a child of `Game` and is disabled with it.

### Signals emitted by `Game`

| Signal | When | Consumer |
|---|---|---|
| `score_changed(score, best)` | every successful landing | HUD score + best |
| `perfect_feedback(streak_count, bonus)` | every perfect landing | HUD banner (`PERFECT`, `PERFECT ×2`, `PERFECT ×3 +3`) |
| `hints_changed(tutorial_visible, tutorial_text, hint_text)` | state / hint changes | HUD tutorial + hint |
| `run_ended(kind, summary)` | fall or completion | Main → GameOver / Completion |

### Cat animation

`Cat` (`scripts/gameplay/cat.gd`) draws the black cat entirely with polygons,
beziers and circles, driven by spring-damped pose parameters (crouch amount,
body tilt, head, ear angle, leg compression, tail curve, fur spikes, eye
openness). Its states:

```gdscript
enum State { RESTING, IDLE, CHARGING, FULL, TAKEOFF, AIRBORNE, LANDING, PERFECT, TEETER, FALLING, CELEBRATE }
```

`RESTING` is used on the menu (curled, tail wrapped); the other ten cover
gameplay. `CatShadow` follows the ground point under the cat and scales/fades
with height, reinforcing depth in the isometric view. `FeedbackFx` provides
dust puffs, perfect sparkles, teeter pebbles and floating score popups; it only
redraws while particles exist.

---

## 8. UI layer

### Shell and flow (`scripts/ui/main.gd`)

- `_start_run()`: guards re-entry with `_busy`; releases viewport focus; fades
  to midnight (0.2 s); closes overlays; hides menu; shows HUD + game; calls
  `game.start_run()`; fades back (0.36 s).
- `_show_menu()`: fades; `game.stop_run()`; hides HUD/game; closes overlays;
  shows and refreshes the menu; recentres the backdrop; fades back.
- `_open_pause()` / `_resume()`: pause the game and open/close `PauseMenu`.
- `_on_pause_action(action)`: `resume`, `restart` (abandon + `_start_run`),
  `menu` (abandon + `_show_menu`).
- `_on_result_action(action)`: `play_again` (close overlays + `_start_run`) and
  `menu` (`_show_menu`) are shared by GameOver and Completion.
- Auto-pause on focus loss: `_notification(NOTIFICATION_APPLICATION_FOCUS_OUT
  | NOTIFICATION_WM_WINDOW_FOCUS_OUT)` and, on web, a JavaScriptBridge listener
  on `document`'s `visibilitychange` event (`document.hidden`), both calling
  `_auto_pause()`, which only acts while a run is active and no overlay is open.
- First user gesture (`_input`) calls `Audio.notify_user_gesture()` once,
  unlocking HTML5 audio autoplay restrictions on web.

### Menu (`scripts/ui/main_menu.gd`)

- Overline "SARAJEVO · DUSK", auto-fitted **KROVOVI** wordmark (Fraunces with
  letter spacing, sized so it always fits `width − 44`), "ROOFTOPS" subtitle,
  best-score chip, Play button, and a settings card (Music, Effects, Language).
- Behind it: the living `Backdrop`, a `Rooftop` built from
  `terracotta_wide.tres` with the cat `RESTING` on it, and slow ambient motion.
- `release_menu_focus()` drops focus from menu buttons before the menu hides.

### HUD (`scripts/ui/hud.gd`)

Only what the brief allows: score caption + numeral (top-left, with a springy
pop on change), personal best (top-right), a small pause button (top-right,
icon-only, 66×66), the tutorial text (bottom centre, softly pulsing while
visible), a one-line hint (bottom centre), and the temporary perfect banner
drawn in `_draw()` (dark ribbon, amber lines/diamonds, springy pop, sparkles;
fades in ~1.05 s). `safe_top` / `safe_bottom` are set by `Main` from the
viewport size.

### Modal overlays

`ModalOverlay` (`scripts/ui/modal_overlay.gd`) is the shared base for
`PauseMenu`, `GameOverScreen` and `CompletionScreen`:

- Dims the scene, pops the card in with a small scale/alpha animation
  (`_appear`), closes with the reverse and hides itself when fully closed.
- `add_title`, `add_subtitle`, `add_spacer`, `add_inset`, `add_separator`,
  `add_button(text, kind, action, height, font_size, sound)` build content
  declaratively from each subclass's `_build_content()`.
- Layout: `CardPanel` has a fixed max width (`_max_width`, 520 or 540 px);
  `_layout_card()` computes the card's content height from children minimum
  sizes, clamps it to the safe viewport height, centres it, and lets children
  settle. `_queue_layout()` / `_finalize_layout()` re-run the pass over two
  frames because wrapped labels settle their minimum size one frame later.
- `open()` / `close()` animate; `close_immediately()` releases focus and hides
  at once (used before fade transitions).
- Each overlay exposes `refresh_texts()` driven by `Loc.t()`; language changes
  refresh any open overlay live.

**PauseMenu** (`_max_width = 520`): Paused / subtitle / Resume (primary),
Restart, Main menu, separator, settings inset (Music, Effects, Haptics where
supported, Language).

**GameOverScreen**: "Down you go" / "The rooftops are still waiting.", optional
New best chip, two-column score/best panel, Play again (primary), Main menu.

**CompletionScreen**: "Route complete" / "The old tower is yours tonight.",
optional New best chip, score/best panel, "Perfect landings N / 12",
Play again, Main menu.

**SettingsPanel**: shared by menu (music, effects, language) and pause
(music, effects, haptics where `Audio.haptics_supported()`, language). Rows
toggle the save keys; the language row calls `Loc.toggle_language()`. Every
row refreshes live on `Save.setting_changed` / `Loc.language_changed`.

### Drawing helpers

- `Palette` (`scripts/utilities/palette.gd`) holds the seven brand anchors —
  Midnight `#18243B`, Twilight `#344563`, Muted lavender `#777994`, Terracotta
  `#B86C52`, Warm amber `#F4C77D`, Cream `#F4E9D7`, Charcoal `#202127` — plus
  derived deep-navy/dusk tints and `mix`/`with_alpha` helpers. Every colour in
  the game comes from these.
- `UiDraw` (`scripts/ui/ui_draw.gd`) has rounded-rectangle, diamond, sparkle,
  line and shadow helpers used by cards, buttons and HUD.
- `CardPanel` draws the midnight glass card with terracotta edge light and
  corner arcs; `SoftButton` draws four button kinds (`PRIMARY`, `SECONDARY`,
  `GHOST`, `ON/OFF`, plus `ICON`) with rounded fills, bevel, pressed/hover/
  focus states and an optional icon; `BestChip` / `RecordChip` draw the
  best-score and new-best pills; `Typo` (`scripts/ui/typography.gd`) loads the
  font files and builds cached `FontVariation`s (weight, slant, letter spacing,
  shadow).

---

## 9. Audio

`Audio` (`scripts/systems/audio_manager.gd`) creates `Music` and `SFX` buses
routed to `Master`. It loads streams from `res://assets/audio/`:

- **SFX one-shots** (pooled `AudioStreamPlayer`s): `takeoff`, `landing`,
  `perfect`, `perfect_combo`, `teeter`, `fall`, `new_best`, `complete`,
  `ui_click`, `ui_confirm`.
- **Loops:** `charge_loop` (pitch/volume rise with charge) and `air_loop`
  (airborne), configured as forward loops over the whole generated file.
- **Music:** `dusk_theme.ogg`, looping, target gain −5 dB on the `Music` bus.

`music_on` and `sfx_on` are independent (`set_music_enabled` /
`set_sfx_enabled` via the `Music`/`SFX` bus mute and fading); both default to
on and the game is fully playable with both off. The manager also owns
`haptics_supported()` / `haptic(kind)` so native mobile and Android browsers
can vibrate on full charge, landings, perfects, falls and UI presses.

Every sound is original and synthesised from scratch by
`tools/generate_audio.py` (numpy; ffmpeg is used only to encode the OGG music
file). Regenerating is deterministic-ish and requires no third-party samples.
See [CREDITS.md](CREDITS.md).

---

## 10. Web export

- `export_presets.cfg` defines a single **Web** preset:
  `variant/thread_support = false` (single-threaded; no SharedArrayBuffer /
  COOP+COEP headers needed, so iOS Safari and plain static hosts work),
  `variant/extensions_support = false`, `export_filter = all_resources`,
  `include_filter = "localization/*.json, assets/fonts/*.txt"`,
  `exclude_filter = "tests/*,tools/*,docs/*,builds/*,*.md"`,
  `export_path = builds/web/index.html`.
- `tools/postprocess_web.py` rewrites the exported page head and stylesheet
  (see README). Godot's loader, WASM, PCK and audio worklets are unchanged.
- `builds/.gdignore` prevents the exported directory from being imported back
  into the project. The build directory is committed so it can be served
  directly.
- The single-threaded template was chosen for compatibility; the game itself is
  light (procedural 2D, no textures beyond fonts, no physics bodies), so CPU
  cost is mostly GDScript `_draw()` work and should scale to phones.

### Web/mobile hardening in the project

- `window/handheld/orientation = 1` (portrait), `window/scroll_elimination =
  true`, `emulate_touch_from_mouse = false`, `emulate_mouse_from_touch = false`.
- Post-processed HTML: `viewport-fit=cover`, `user-scalable=no`,
  `touch-action: none`, `overscroll-behavior: none`, `position: fixed`,
  `user-select: none`, `-webkit-touch-callout: none`, theme colour, standalone
  web-app meta tags, safe-area padding on the loader.
- Fonts referenced by `res://` are bundled by Godot; no network requests are
  made at runtime, so the build works offline once cached.

---

## 11. Testing architecture

- `tests/test_runner.tscn` (`tests/test_runner.gd`, `tests/test_case.gd`)
  discovers and runs every `tests/unit/test_*.gd` script, prints per-test
  lines and writes `tests/reports/last_run.txt`.
- `tests/autopilot.tscn` (`tests/autopilot.gd`) runs the real `Main` scene with
  an isolated save file (`user://krovovi_autopilot.cfg`), `Loc.set_language("en")`
  and muted audio:
  - `--mode=integration` (headless): 52 scenario checks using real input events
    (`Input.parse_input_event`) — touch, mouse, keyboard, focus notifications.
    It writes `tests/reports/integration_run.txt` after every check.
  - `--mode=shots` (windowed 720×1280): drives the game through the route with
    real input and saves the ten design screenshots to `tests/screenshots/`.
- `tools/webtest/web_test.js` (Playwright) serves `builds/web/` locally and
  drives it in Chromium with iPhone, Pixel and desktop profiles; it writes
  screenshots to `tests/screenshots/web_*.png` and the report to
  `tests/reports/web_test_report.txt`.

See [TESTING.md](TESTING.md) for the complete coverage list and results.
