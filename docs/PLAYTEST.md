# KROVOVI: first playtest candidate

No redesign or monetization changes. The artwork, existing 12-jump route,
and one-input mechanic are retained.

- The next roof alone pulses; other landing marks are dimmed. A success moves
  the highlight, and the two introductory jumps allow a slightly wider safe
  landing while preserving the original perfect zone and maximum charge.
- The miss reason comes from the actual position relative to the landing
  rectangle and jump axis. Both languages show a practical retry hint plus
  roof count, perfect count, score and local best.
- A normal last-roof landing now finishes the course as well as a perfect one.
  The six-jump bonus adds different gaps and elevations. Height changes the
  visible launch/landing plane; the horizontal input and landing rules stay
  deterministic. Save v2 preserves prior main records and tracks the bonus
  unlock and record separately.
- The native shell recalculates safe-area margins on resuming and explicitly
  pauses a run when backgrounded, even during its start transition.

## Reproduced on the candidate

| Check | Result |
|---|---|
| Godot unit tests | 76/76, 1,157 assertions; includes miss classification, bonus geometry and legacy save migration |
| Godot integration, fixed 60 Hz simulation | 62/62 with actual Godot input events; main 12/12 (11 perfect, normal final; score 32), bonus 6/6 (6 perfect, score 18). Covers pause/cancel, restart, persistent unlock and separate records |
| UI smoke | 20/20; lock state, stats, all three localized reason bindings and retry retaining bonus selection |
| Chromium | Local compressed export; 390×844 simulated touch to enter, keyboard jump, score/progress update and deliberate Too short; a simulated touch hold also scored a perfect jump at 320×568 |
| Linux WebKit | Local compressed export; mouse/keyboard, successful jump and Too short. Pausing/resuming and resizing exercised; renderer emits a WebGL framebuffer warning also reproduced with the old build. Not an iOS Safari test |
| Firefox | Loader reached in Firefox; WebGL 2 context unavailable in the cloud browser. Gameplay not verified |
| iOS export | Generated unsigned Xcode project and resource PCK using the existing iOS preset. Xcode signing, install and launch on hardware were not performed |

Run suites from a fresh checkout after importing the assets:

```sh
godot --headless --path . --editor --import
tools/run_tests.sh
godot --headless --fixed-fps 60 --path . res://tests/autopilot.tscn -- --mode=integration
WEB_TEST_ENGINE=chromium WEB_TEST_DPR=1 node tools/webtest/web_test.js
```

For the browser harness use a local Playwright installation or add its packages
to `NODE_PATH`. Select `firefox` or `webkit` through `WEB_TEST_ENGINE`;
`WEB_TEST_ARTIFACT_DIR` keeps generated captures and reports out of the
versioned baseline screenshots. Browser automation is not a substitute for
handling background, haptics or audio on a real phone.

## Web transfer and screenshots

The Godot WebAssembly engine remains unchanged (32,012,415 bytes raw).
The PCK only grew by about 11 KB. The three core files (WASM, PCK, JS) total
about 34.1 MB raw or 11.3 MB with gzip at level 6. The local test server
negotiates gzip, preserves the WASM MIME type and varies the response on
`Accept-Encoding`. Keep host compression enabled for WASM/PCK and verify
`Content-Encoding` and `Vary` on the actual deployed host. Do not measure
cold-load performance using the uncompressed development server. Keeping
the core art and audio was prioritized over custom engine stripping. This
branch does not deploy or change production.

Candidate screenshots at portrait 390×844 CSS pixels:
[locked bonus](screenshots/01-bonus-locked.png),
[next target and HUD](screenshots/02-next-roof-progress.png),
[short jump and stats](screenshots/03-short-jump.png),
[perfect jump at 320×568](screenshots/04-small-portrait.png).

## Before calling it device-ready

Follow [the iPhone install and physical-device checklist](IOS-PLAYTEST.md).
Audio levels, vibration, actual notch layout, memory, launch latency and
sustained FPS remain device checks, not confirmed results. Then give the game
to several new players without instructions and observe first jump, first
successful landing and voluntary replay.
