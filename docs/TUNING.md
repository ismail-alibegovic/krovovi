# Tuning and authoring guide

Everything that affects jump feel, landing leniency, scoring, rooftops and the
route is data-driven. No gameplay code needs editing for balancing.

---

## 1. Jump tuning resource

File: `resources/tuning/jump_tuning.tres` (class `JumpTuning`,
`scripts/gameplay/jump_tuning.gd`). `Game` loads it in `_ready()`; tests load the
same file. Edit it in the Godot Inspector (all fields have ranges) or in text.

| Field | Shipped value | Range | Meaning |
|---|---|---|---|
| `max_charge_time` | **1.4 s** | 0.3 – 3.0 | Hold time for a full charge. Longer holds have no effect. |
| `min_distance` | **1.0** | 0.0 – 6.0 | Ground distance of the shortest possible tap. |
| `max_distance` | **10.0** | 2.0 – 16.0 | Ground distance of a full charge. |
| `charge_exponent` | **1.06** | 0.5 – 3.0 | Shape of the charge curve (1.0 linear, >1 gentle ease-in; synchronized with `resources/tuning/jump_tuning.tres`). |
| `apex_min` | **1.55** | 0.5 – 5.0 | Arc height (z units) for the shortest jumps. |
| `apex_max` | **2.35** | 0.5 – 6.0 | Arc height for full-distance jumps. |
| `air_time_min` | **0.42 s** | 0.15 – 1.5 | Time in the air for the shortest jumps. |
| `air_time_max` | **0.62 s** | 0.15 – 1.5 | Time in the air for full-distance jumps. |
| `perfect_radius` | **0.6** | 0.1 – 2.0 | Radius around the landing mark that scores PERFECT. |
| `edge_safe` | **0.18** | 0.0 – 1.0 | Rim margin inside the landing rect; inside it but closer to the rim = teeter. |
| `teeter_band` | **0.34** | 0.0 – 1.0 | Outside the landing rect: within this distance the paws catch the rim (teeter); beyond it the cat falls. |

> The resource value `max_distance = 10.0` is what the game uses. The script's
> own default for a newly created `JumpTuning` is also 10.0.

### Formulas

All of these live in `JumpTuning` and `JumpCalculator` and are covered by unit
tests.

```
ratio(t)          = clamp(t / max_charge_time, 0, 1)
distance(t)       = lerp(min_distance, max_distance, ratio(t) ^ charge_exponent)

normalised(d)     = clamp((d - min_distance) / (max_distance - min_distance), 0, 1)
apex(d)           = lerp(apex_min, apex_max, normalised(d))
air_time(d)       = lerp(air_time_min, air_time_max, normalised(d))

inverse: t(d)     = max_charge_time * ((d - min_distance) / (max_distance - min_distance)) ^ (1 / charge_exponent)
```

`JumpTuning.charge_time_for_distance(d)` returns a value larger than
`max_charge_time` when `d > max_distance`. `time_window_for_radius(d, r)`
returns the hold-time window `[t(d - r), min(t(d + r), max_charge_time)]` that
lands within `r` ground units of distance `d` — useful for checking how
generous a target is.

The jump arc uses normalised time `k = elapsed / air_time` in `[0, 1]`:

```
ground(k) = from_ground + direction * jump_distance * k
z(k)      = 4 * apex * k * (1 - k)          # parabola through apex at k = 0.5
```

Because `jump_distance`, `apex`, `air_time` and `landing_ground` are all fixed
at the moment of release and position is evaluated analytically from elapsed
time, the outcome does not depend on frame rate (verified in the unit tests and
in the integration suite at different simulated frame rates).

### Worked examples (shipped values)

| Hold time | Ratio | Distance (ground units) |
|---|---|---|
| 0.00 s (tap) | 0.00 | 1.00 |
| 0.35 s | 0.25 | 3.24 |
| 0.70 s | 0.50 | 5.61 |
| 1.05 s | 0.75 | 8.09 |
| 1.40 s (full) | 1.00 | 10.00 |
| 2.00 s (overhold) | 1.00 | 10.00 |

Around the first target (landing centres roughly 3.8 units apart for the first
jump), a hold of about 0.42 s lands on the mark; the perfect window
(`perfect_radius = 0.6`, i.e. distance 3.2 – 4.4) corresponds to roughly
0.35 – 0.49 s. These are indicative values — the exact numbers depend on the
route geometry (see `RouteManager.center_distance(i)`).

### Changing the feel

- **More forgiving timings:** raise `perfect_radius`, or reduce
  `charge_exponent` toward 1.0 and/or `max_distance` so distance changes more
  slowly per second of hold.
- **Faster, snappier jumps:** lower `air_time_min/max` and/or `apex_min/max`.
- **Harder endings:** lower `edge_safe` and `teeter_band` (more landings fall);
  raise `perfect_radius` for the opposite.
- **After any change:** run `tools/run_tests.sh`. The route unit tests validate
  that every step is reachable and perfectable with the shipped route; if you
  tighten the tuning, the validator will tell you which jump is no longer fair
  (`RouteManager.validate`).

---

## 2. Landing evaluation

`LandingEvaluator.evaluate(landing_ground, roof, tuning, direction)` returns a
`LandingResult` with `outcome`, `off_center`, `landing_ground`,
`resolved_ground`, `fall_kind` and `radial_dir`. Rules, in order:

1. Let `rect` be the roof's landable rectangle in ground space
   (`RooftopGeometry.landing_rect`), `center` its centre (`landing_center`),
   and `off_center = |landing_ground − center|`.
2. If `rect.has_point(landing_ground)`:
   - `off_center <= perfect_radius` → **PERFECT** (+2).
   - else if `(rect grown by −edge_safe).has_point(landing_ground)` →
     **NORMAL** (+1).
   - else → **TEETER** (inside the surface but within `edge_safe` of the rim).
3. Otherwise, let `miss` be the distance from the landing point to the closest
   point of `rect`:
   - `miss <= teeter_band` → **TEETER**, resolved to that closest rim point.
   - else → **FALL**; `fall_kind = SHORT` when the landing point is behind the
     centre along the jump direction, `OVERSHOOT` otherwise.

The landing rect excludes the decorative strips along the far edges of each
roof (see `RooftopDef.landing_inset_u/v`), so the geometry the player sees
(chimney base, planters, skylight borders) matches the area they can safely
land on. The centre of the landing rect is painted with the diamond mark; the
PERFECT zone is the region around that mark.

---

## 3. Scoring

`ScoreManager` (`scripts/gameplay/score_manager.gd`), constants at the top:

| Constant | Value |
|---|---|
| `POINTS_NORMAL` | 1 |
| `POINTS_PERFECT` | 2 |
| `POINTS_STREAK_BONUS` | 3 |
| `STREAK_LENGTH` | 3 |

- Normal landing: +1, perfect streak resets to 0.
- Perfect landing: +2 and streak +1.
- When the streak reaches 3: +3 bonus on the same landing, and the streak
  resets to 0. (So four groups of three perfects = 4 × (2+2+2+3) = 36.)
- `register_landing(perfect)` returns
  `{perfect, base, bonus, gained, streak_before, streak_after, streak_bonus}`
  for the HUD banner and tests.

Other timings live as constants in `scripts/gameplay/game.gd`:
`LANDING_HOLD = 0.26` (NORMAL pose), `PERFECT_HOLD = 0.62`, `TEETER_TIME = 0.9`,
`FALL_TIME = 1.02`, `CELEBRATE_TIME = 1.75`, `CAMERA_DELAY = 0.3`. The landing
pose is not a lockout: a press during `LANDING`/`PERFECT` starts the next
charge at once, and a pointer held through the flight starts it on the landing
frame (see [ARCHITECTURE.md](ARCHITECTURE.md#7-gameplay-state-machine)). The
hold is measured from the moment charging begins, so the timings above only
shape the animation and the hints when the player waits.

---

## 4. Rooftop definitions

Files: `resources/rooftops/*.tres`, class `RooftopDef`
(`scripts/gameplay/rooftop_def.gd`).

| Resource | Display name | Style | Width × depth | Used in route |
|---|---|---|---|---|
| `terracotta_wide.tres` | Wide terracotta roof | TERRACOTTA (0) | 5.2 × 3.8 | start, step 1, menu |
| `flat_chimney.tres` | Flat roof with chimney | FLAT_CHIMNEY (2) | 3.6 × 3.4 | steps 2, 7 |
| `garden.tres` | Rooftop garden | GARDEN (3) | 4.6 × 4.2 | steps 3, 9 |
| `terracotta_small.tres` | Little tiled roof | TERRACOTTA (0) | 3.0 × 3.4 | steps 4, 10 |
| `skylight_hall.tres` | Hall of skylights | SKYLIGHT (4) | 5.0 × 3.8 | step 5 |
| `townhouse.tres` | Narrow townhouse | TOWNHOUSE (1) | 2.5 × 4.6 | steps 6, 11 |
| `old_tower.tres` | Old-town tower | TOWER (5) | 3.0 × 3.0 | steps 8, 12 |

Fields:

- `width`, `depth` — visual top surface in ground units along u and v.
- `facade_depth` — height of the visible wall below the top (z units).
- `landing_inset_u`, `landing_inset_v` — strips along the far (−u / −v) edges
  reserved for raised or furnished decoration. They are **not** landable; the
  landing area always reaches the near edges.
  `landing_rect_local()` = `Rect2(-w/2 + inset_u, -d/2 + inset_v, w/2 - u0, d/2 - v0)`
  in roof-local ground space.
- `roof_color`, `roof_color_alt`, `wall_color`, `accent_color` — palette
  overrides; `decor_seed` drives deterministic window/decoration variation;
  `has_smoke` enables chimney puffs (visual only).

To add a rooftop: duplicate a `.tres`, change `id`, dimensions, style, colours
and insets, then add it to a route step. Check in the game that the landing
mark sits in the middle of the open area and that no decoration covers the
landing rectangle.

---

## 5. Route authoring

File: `resources/routes/dusk_route.tres`, class `RouteDef` containing an array
of `RouteStep` resources (`rooftop`, `direction: Vector2i`, `gap: float`).

- Step 0 is the starting roof at ground `(0, 0)`.
- Each later step is placed relative to the previous roof:
  `cursor += dir * (prev.half_extent(dir) + gap + next.half_extent(dir))`,
  where `dir` is the cardinal direction (1,0), (-1,0), (0,1) or (0,-1) and
  `half_extent` is half the visual width/depth along that axis.
- `gap` is the empty space between the **visual** top edges (0.0 means the
  roofs touch; the cat still jumps to the next landing mark).
- The landing distance for jump *i* is the distance between the two landing
  centres (`RouteManager.center_distance(i)`), which may be slightly larger
  than `gap` plus half-widths when a roof has landing insets.

To change the route: edit the `steps` array in the Inspector or duplicate the
resource. Then:

1. Make sure every required distance lies between `min_distance` and
   `max_distance` with some margin (the validator checks both reachability from
   the centre and that any safe landing on the previous roof that is in reach
   can still reach/perf the next one).
2. Update the expected perfect-run score in tests if the number of jumps
   changes (`tests/unit/test_route.gd`, `tests/autopilot.gd` assume 13
   placements / 12 jumps / score 36).
3. Update `docs/ARCHITECTURE.md` route table and README if the content counts
   change.

Adding a second route is just another `RouteDef` resource plus pointing
`Game.ROUTE_PATH` (or a future route selector) at it.

---

## 6. Adding or changing text and languages

Translations are plain JSON dictionaries in `localization/en.json` and
`localization/bs.json` (UTF-8, no nesting; keys such as `menu.play`,
`tutorial.hold_release`, `feedback.streak_bonus` with Python-style `%d`/`%s`
placeholders). `Loc.t(key, args)` substitutes `args`.

- To add a language: copy `en.json` to `<code>.json`, translate values, add the
  code to `Loc.SUPPORTED` (in `scripts/systems/localization_manager.gd`), and
  extend the language toggle if you want more than two languages.
- `Loc.set_language(code)` rejects unsupported codes, persists the choice in
  `Save`, and emits `language_changed`; the menu, HUD, open overlays and
  settings panel refresh live. The first launch uses `en`.
- `export_presets.cfg` includes `localization/*.json` in the web export; new
  files are picked up automatically by the filter.

Brand text that is intentionally not translated: "KROVOVI" and "ROOFTOPS"
(subtitle is `brand.subtitle`, currently the same in both languages).

---

## 7. Audio and visuals

- **Audio:** regenerate with `python3 tools/generate_audio.py` (needs numpy and
  ffmpeg). Outputs 12 WAVs to `assets/audio/sfx/` and `dusk_theme.ogg` to
  `assets/audio/music/`. Volumes and fades live in
  `scripts/systems/audio_manager.gd` (`MUSIC_GAIN_DB = -5.0`, bus gains in
  `_setup_buses`, loop volumes in `play_sfx` calls from `Game`).
- **Palette:** edit `scripts/utilities/palette.gd` only. All procedural art and
  UI draw from those anchors; no literal colours are needed elsewhere.
- **Camera:** `scripts/gameplay/camera_rig.gd` constants (zoom limits, focus
  rates, arc headroom, side margin) control framing and smoothness.
- **Landing mark & tutorial hints:** strings and feedback copy are in the
  localization JSON; the first-run hint choice is in `Game._land_success`.
