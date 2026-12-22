# KROVOVI · ROOFTOPS

A minimalist one-thumb rooftop jumping game about a small black cat crossing the
roofs of a Sarajevo-inspired old town at dusk.

**Hold. Release.** Charge the jump for as long as you need, let go, and the cat
leaps toward the next roof. Land near the painted mark for a *PERFECT*, build a
streak of three for a bonus, and try not to think too hard about the gaps. You
can chain jumps without waiting: press while still in the air and the next
charge starts the moment the paws touch the roof.

- **Engine:** Godot 4.8 stable, GDScript only, GL Compatibility renderer
- **Platforms:** Web first (desktop + mobile browsers), portrait 9:16, designed
  at 720×1280 with resolution-independent "expand" stretch. Architecture is
  ready for native Android/iOS exports.
- **Languages:** Bosnian/Croatian/Serbian (`bs`) and English (`en`), switched
  live in the menu and pause screen without a reload
- **Content:** handcrafted 12-jump route over 13 rooftop placements, 7 rooftop
  designs in 6 visual styles, 11 cat animation states, original procedural art
  and fully synthesised original audio

![KROVOVI – route complete](tests/screenshots/10_route_complete.png)

---

## Play

The exported web build lives in [`builds/web/`](builds/web). It must be served
over HTTP (browsers block WebAssembly from `file://`):

```bash
cd builds/web
python3 -m http.server 8080
# open http://localhost:8080/
```

Any static host works (Vercel, Netlify, GitHub Pages, S3…). For deployment on
Vercel either drag `builds/web` into the dashboard, or — after `vercel login` —
run `vercel deploy builds/web --prod`.

### Routes and records

**Endless:** a fresh seeded Sarajevo route on each retry, with increasing
variety, perfect landings and an independent persistent record.

**Classic main route:** 12 jumps. Only the next target pulses; the first two jumps have
a slightly wider safe landing zone without enlarging the perfect zone.
**Bonus route:** six new jumps with real elevation changes. The bonus unlocks
after any successful main-route finish, including a normal final landing.
Its score and local best are separate from the main route. Existing records
are preserved, and existing main completions also unlock the bonus.

All modes report short, long or edge misses from landing geometry, and show
jump count and perfect landings alongside the score at the end of a run.

See the [1.0 design and release gates](docs/KROVOVI-1.0.md) and the
[Endless playtest evidence](docs/ENDLESS.md).

### Collection, Trails & Daily Rewards

Preview three city themes, six cat coats, seven luxury scarves and five animated jump trails (`Classic Air`, `Amber Sparks`, `Moonlight Stardust`, `Rose Petals`, `Royal Gold Ribbon`). Earn coins across Endless, Journey, Classic, Bonus, Daily/Weekly challenges, achievements, and the **7-Day Daily Gift** streak. Sarajevo is free and remains the home of Classic. See
[the M2 collection, save design and screenshot comparison](docs/COLLECTION.md).

### Challenges and sharing

Daily/weekly challenges work offline with UTC seeds. Share a local Endless or
Daily score as a 9:16 or square PNG, or copy a code for unranked practice. See
[the M3 challenge rules, screenshots, and verification](docs/CHALLENGES.md).

### Optional online test mode

The game is offline by default. [M4 setup and QA](docs/online/M4.md) describes
private test configuration, server-verified replays, cloud backup and scores.
No privileged keys belong in game builds.

### Commercial Monetization (Ads & In-App Purchases)

KROVOVI ships with a full hybrid monetization stack ready for **Google Play**, **Apple App Store**, and **Web** (AdSense H5 Games Ads, Poki, CrazyGames, Web Checkout):
- **Shop & 8 IAP SKUs:** Starter Pack ($1.99), Remove Break Ads ($2.99), Grand Tour Pass ($2.99), Royal Cat Wardrobe ($3.99), Founder's Complete Edition ($7.99), and three Coin Packs ($0.99 / $2.99 / $6.99) with persistent entitlements and purchase restoration.
- **Opt-In Rewarded Video Placements:** Second Chance Continue (Endless & Journey), 2× Run Coins, 2× Daily Gift, Lucky Lantern Free Coins (+25 coins, 5/day), and Free 1-Run Cosmetic Trials.
- **Respectful Natural-Break Interstitials:** Strictly paced (first 5 rounds & 5 minutes free, 120s+ cooldown, 180s grace after rewarded video) and permanently removed by Starter Pack, Remove Ads, or Founder's Edition.
- See [docs/MONETIZATION_LAUNCH.md](docs/MONETIZATION_LAUNCH.md) for the step-by-step live store & ad setup guide, and [docs/online/M5.md](docs/online/M5.md) for QA harness details.

### Controls

| Input | Action |
|---|---|
| Touch (hold) | Charge the jump. Release to jump. |
| Mouse (hold) | Same as touch. |
| Space (hold) | Same as touch. |
| Pause button (top right) | Pause / settings. The game also pauses itself when the tab or window loses focus. |

There is no permanent power meter: the cat's crouch, ears, tail, fur standing
on end, the target hint and the charging sound tell you how much power is
stored. A full charge takes 1.4 s; holding longer does nothing.

### Rules

| Outcome | Points | Notes |
|---|---|---|
| Perfect landing | **+2** | Within 0.6 ground units of the roof's landing mark |
| Normal landing | **+1** | Safely on the roof, away from the rim |
| Third consecutive perfect | **+3 bonus** | Awarded on top of the +2; the perfect streak restarts |
| Normal landing | — | Resets the perfect streak |
| Teeter / short / overshoot | 0 | The run ends; teetering loses balance, missing falls |

A clean run of 12 perfect landings scores **36** (four groups of 2+2+2+3).
Your personal best is stored locally and shown on the menu, in the HUD and on
the game-over / completion cards.

The first three jumps teach the game without a tutorial screen:

1. **"Hold. Release." / "Drži. Pusti."** stays on screen until your first
   successful landing (it is hidden once completed and restored if you fail).
2. After the first landing a hint explains the perfect zone: *"Land on the mark
   for PERFECT"*.
3. After the second landing: *"Three perfects in a row earn +3"*.

### Screenshots

All screenshots in [`tests/screenshots/`](tests/screenshots) are produced by the
automated suites described in [docs/TESTING.md](docs/TESTING.md).

| | | |
|---|---|---|
| ![Menu](tests/screenshots/01_menu.png) | ![Charging](tests/screenshots/04_charging.png) | ![Airborne](tests/screenshots/05_airborne.png) |
| Menu | Charging | Airborne |
| ![Perfect](tests/screenshots/06_perfect.png) | ![Streak](tests/screenshots/07_perfect_streak.png) | ![Pause](tests/screenshots/03_pause.png) |
| Perfect landing | Streak bonus banner | Pause |
| ![Game over](tests/screenshots/09_game_over.png) | ![Route complete](tests/screenshots/10_route_complete.png) | ![Mobile menu](tests/screenshots/web_iphone_01_menu.png) |
| Game over | Route complete | Mobile web (Chromium, iPhone 13 emulation) |

More: `web_iphone_*`, `web_android_*` and `web_desktop_*` in `tests/screenshots/`
show the exported web build booting, auto-pausing on tab hide, jumping,
resuming, the game-over card and desktop layout.

---

## Running from source

Requirements: **Godot 4.8 stable** (the project was built and tested with
`4.8.stable.official.6b1d9928d`). No plugins, no C#, no third-party add-ons.

```bash
# open the project in the editor
godot --path krovovi -e

# or run the game directly
godot --path krovovi --resolution 720x1280
```

On macOS this workstation has Godot at
`~/Documents/tools/godot/Godot.app/Contents/MacOS/Godot`.

### Exporting the web build

Web export templates must be installed for the matching Godot version. The
project ships with the **Web** preset in `export_presets.cfg` using the
single-threaded (`thread_support=false`) variant, so it runs on Safari/iOS and
hosts without cross-origin isolation headers.

```bash
# one-shot rebuild (export + mobile-friendly HTML post-processing)
tools/build_web.sh
```

or manually:

```bash
godot --headless --path . --export-release "Web" builds/web/index.html
python3 tools/postprocess_web.py builds/web/index.html
```

`tools/postprocess_web.py` keeps Godot's loader and progress wiring intact, and
replaces the page head and stylesheet with KROVOVI's own:

- `viewport-fit=cover`, no zoom, standalone web-app meta tags, theme colour
- fixed, non-scrolling (`touch-action: none`, `overscroll-behavior: none`),
  non-selectable, non-zoomable page with safe-area padding
- a branded midnight-blue loading screen (wordmark, subtitle, amber progress bar)
- an error card style for the engine's `#status-notice` element

The web build **is committed** in `builds/web/` so it can be served or deployed
without a local Godot install. `builds/.gdignore` keeps Godot from importing the
exported files back into the project.

### Native iOS (free Apple ID)

An **iOS** preset is included in `export_presets.cfg`. It exports an Xcode
project (`builds/ios/Krovovi.xcodeproj`) rather than a signed `.ipa`, so Xcode
handles signing. This works with a normal (free) Apple ID — no paid Developer
Program is needed for installing on your own iPhone, though the install expires
after 7 days and TestFlight is unavailable.

One-time setup:

1. Install the matching Godot **export templates** (Editor → Manage Export
   Templates).
2. In Xcode → Settings → Accounts, add your Apple ID. This creates a Personal
   Team with a 10-character Team ID.
3. Use the existing iOS preset in `export_presets.cfg`. It already contains a
   Team ID and the bundle identifier `com.ismailalibegovic.krovovi`.
   If testing with a different account, use your Personal Team and a unique
   bundle ID in Xcode; keep account-specific changes local.
4. Export from Godot:

   ```bash
   mkdir -p builds/ios
   godot --headless --path . --editor --import
   godot --headless --path . --export-debug "iOS" builds/ios/Krovovi.xcodeproj
   ```

5. Open `builds/ios/Krovovi.xcodeproj` in Xcode, select your iPhone (USB),
   choose your Personal Team under *Signing & Capabilities*, turn on
   *Automatically manage signing*, and press Run. Accept device trust and turn
   on Developer Mode if prompted. See [the physical-device checklist](docs/IOS-PLAYTEST.md).

`builds/ios/` is ignored by Git because the generated Xcode project contains
machine-specific signing state. See [docs/TESTING.md](docs/TESTING.md) for what
remains unverified on real hardware.

### Native Android

The project is written for native exports (touch input, safe-area layout,
haptics on native mobile, `user://` save storage), but there is **no Android
preset or device build** yet. Add one in the editor after installing the export
templates.

---

## Project layout

```
krovovi/
├── project.godot              # Godot 4.8, GL Compatibility, portrait 720×1280
├── export_presets.cfg         # Web (single-threaded) export preset
├── scenes/                    # thin .tscn roots; all content is built in code
│   ├── main/main.tscn         # application shell
│   ├── gameplay/game.tscn     # gameplay controller
│   ├── player/cat.tscn        # procedural black cat
│   ├── rooftops/rooftop.tscn  # procedural rooftop
│   └── ui/{main_menu,hud,pause_menu,game_over_screen,completion_screen}.tscn
├── scripts/
│   ├── gameplay/              # game, cat, rooftop, backdrop, camera, input,
│   │                          # jump math, landing evaluation, route, scoring
│   ├── systems/               # Save, Loc, Audio autoloads
│   ├── ui/                    # shell, menu, HUD, overlays, settings, drawing
│   └── utilities/             # isometric projection, palette
├── resources/
│   ├── tuning/jump_tuning.tres
│   ├── rooftops/*.tres        # 7 rooftop definitions
│   └── routes/dusk_route.tres # 13 placements = 12 jumps
├── localization/{en,bs}.json
├── assets/
│   ├── fonts/                 # Fraunces, Marcellus, Poppins (all OFL)
│   ├── audio/sfx/*.wav        # synthesised 44.1 kHz 16-bit PCM
│   ├── audio/music/dusk_theme.ogg
│   └── ui/                    # original icon + splash (SVG/PNG)
├── tests/
│   ├── test_runner.tscn       # 71 unit tests / 1046 assertions
│   ├── unit/                  # jump math, landing, scoring, route, save, i18n…
│   ├── autopilot.tscn/.gd     # 52-check integration autopilot + screenshot suite
│   ├── reports/               # latest test reports
│   └── screenshots/           # generated screenshots (windowed + web)
├── tools/
│   ├── generate_audio.py      # original audio synthesiser (numpy + ffmpeg)
│   ├── postprocess_web.py     # mobile-friendly HTML/CSS post-processing
│   ├── build_web.sh           # export + post-process
│   ├── run_tests.sh           # run unit + integration (+ web) suites
│   └── webtest/web_test.js    # Playwright end-to-end test of the web build
├── builds/web/                # playable exported web build
└── docs/
    ├── ARCHITECTURE.md
    ├── TUNING.md
    ├── TESTING.md
    └── CREDITS.md
```

### Documentation

- **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** – scenes, autoloads, state
  machine, coordinate system, camera, input, web shell.
- **[docs/TUNING.md](docs/TUNING.md)** – jump/landing tuning resource, scoring
  constants, rooftop and route authoring, how to add a language or sound.
- **[docs/TESTING.md](docs/TESTING.md)** – every suite, how to run it, the latest
  results, what was tested how, and what was *not* verified.
- **[docs/CREDITS.md](docs/CREDITS.md)** – asset provenance, fonts and licences.

---

## Tuning at a glance

`resources/tuning/jump_tuning.tres` holds every jump and landing value:

| Field | Value | Meaning |
|---|---|---|
| `max_charge_time` | 1.4 s | hold time to reach full charge |
| `min_distance` | 1.0 | ground units for the shortest hop |
| `max_distance` | 10.0 | ground units for a full charge |
| `charge_exponent` | 1.2 | `distance = lerp(min, max, ratio^exponent)` (ease-in) |
| `apex_min` / `apex_max` | 1.55 / 2.35 | jump arc height (height units) |
| `air_time_min` / `air_time_max` | 0.42 / 0.62 s | time in the air |
| `perfect_radius` | 0.6 | radius around the landing mark for PERFECT |
| `edge_safe` | 0.18 | rim margin; landing closer to the rim teeters |
| `teeter_band` | 0.34 | outside the surface: catch the rim within this, else fall |

Jump distance is computed once at release from the hold time and the landing
point is resolved analytically, so the outcome never depends on frame rate.
See [docs/TUNING.md](docs/TUNING.md) for the formulas and worked examples.

---

## Test results

Latest runs on this workstation (macOS arm64, Godot 4.8 stable):

| Suite | Result | Report |
|---|---|---|
| Unit tests (GDScript, headless) | **71 / 71 passed**, 1046 assertions | `tests/reports/last_run.txt` |
| Integration autopilot (GDScript, headless, real input events) | **52 / 52 passed** | `tests/reports/integration_run.txt` |
| Web end-to-end (Playwright 1.66 + Chromium 1255, software WebGL) | **40 / 40 passed** | `tests/reports/web_test_report.txt` |
| Screenshot suite (windowed 720×1280) | 10 / 10 captured, touch auto-play completed the route with score 36 | — |

**Honest scope of that evidence:**

- Everything above ran on a macOS workstation. The "iPhone 13", "Pixel 5" and
  desktop browsers are **Chromium emulation** driven by Playwright/CDP, not real
  devices. No physical iPhone, Android phone, Safari or Firefox run has been
  performed; audio output was muted in the automated browser (`--mute-audio`),
  and haptics have not been felt on hardware.
- The autopilot runs against Godot's headless display server (expanded
  1280×1280 canvas at 64×64 window) and injects real `InputEvent` objects through
  `Input.parse_input_event`; the screenshot suite runs in a real 720×1280 window.
- Details, coverage list and limitations: [docs/TESTING.md](docs/TESTING.md).

Run them yourself:

```bash
tools/run_tests.sh            # unit + integration
# web end-to-end (needs Node ≥ 18 with Playwright + Chromium, see tools/webtest)
export NODE_PATH="$HOME/Documents/tools/webtest/node_modules"
/opt/homebrew/bin/node tools/webtest/web_test.js
```

---

## Known limitations

- **Real-device coverage:** iOS Safari, Android Chrome on hardware, Firefox and
  desktop Safari are untested; only headless Chromium emulation profiles were
  run. The web build uses the single-threaded template to avoid the
  cross-origin-isolation requirement, but real-device performance (especially
  low-end phones) is unknown.
- **Audio:** all sounds and the music loop are original and generated, and the
  game is fully playable muted. Because automated browser runs are muted, the
  mix (levels of charge loop vs. music vs. effects) has only been verified by
  construction and on the desktop build, not by ear on a phone.
- **Haptics:** implemented for native mobile and Android browsers via
  `Input.vibrate_handheld` and hidden where unsupported, but not verified on a
  physical device. iOS Safari does not expose vibration, so the option is not
  shown there.
- **Browser focus pause:** the web build listens for `visibilitychange` on
  `document` and pauses when `document.hidden`; it was verified with a synthetic
  visibility event in Chromium, not by actually backgrounding a mobile browser.
- **Vercel deploy:** skipped — the Vercel CLI on this machine is logged out
  (`vercel whoami` → "Logged out") and no `VERCEL_TOKEN` is set.
- **Native builds:** an iOS preset is included but not exported/tested here; no
  Android preset or native binaries are included.
- **Accessibility:** buttons have tooltips (used as accessible names/descriptions
  in the UI) and generous hit targets, but there is no full screen-reader or
  remapping support; the game is intentionally single-input.
- **Content scope:** a 12-jump main route plus one unlockable six-jump bonus
  route with separate local records. No daily challenges, accounts,
  leaderboards, ads, purchases or backend.

## Next steps

1. Test the web build on real iOS Safari and Android Chrome devices; measure
   frame rate and touch latency on low-end hardware; verify the audio mix by ear.
2. Run the iOS build on a physical phone with the existing preset; use the
   checklist to measure input, haptics, launch, memory and sustained FPS.
3. Observe a small first playtest without explaining the controls. Note first
   successful jump, most common failure and unprompted replay.
4. If hosting the web build, serve compressed WASM/PCK and verify the
   response headers on the actual host. See [playtest notes](docs/PLAYTEST.md).

---

## Licence and credits

All code, artwork, sound effects and music were created for this project.
Text is set in **Fraunces**, **Marcellus** and **Poppins**, each under the SIL
Open Font License (licence texts in `assets/fonts/`). See
[docs/CREDITS.md](docs/CREDITS.md) for full provenance.
