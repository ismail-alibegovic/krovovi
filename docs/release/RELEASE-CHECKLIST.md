# KROVOVI 1.0 — closed-beta release checklist

Release candidate **1.0.0-rc2** (Android versionCode 7, iOS 1.0.0 build 7),
for **internal testing on physical devices**, not a public release. RC1
(`b3985be`) is kept as the reference. Status on
`feature/krovovi-1.0-finalization` (draft PR #9 → `polish/krovovi-1.0` →
PR #8 → `main`). Evidence and exact commands:
[1.0-FINALIZATION.md](1.0-FINALIZATION.md) (RC2 section),
[FPS-CHARGE-STUDY.md](FPS-CHARGE-STUDY.md) and
[PERFORMANCE-RC2.md](PERFORMANCE-RC2.md).

Legend: **done** = verified in this branch · **owner** = needs the owner's
machine, account or decision · **device** = needs a physical phone.

## 1. Code and gameplay

| Item | Status |
|---|---|
| Classic 12-jump route, physics, controls, scoring unchanged (Sarajevo fingerprint identical to `559d5e9`, re-checked on RC1 and RC2) | done |
| All automated suites green (unit, UI smoke, integration, Endless, Daily, Ranked parity, six cats, charge timing/clock/real loop, E2E probe window, Decor lifecycle, Monetization mock) | done (RC2 final run) |
| Endless ≥ 100 jumps per city, decor bounded, no accumulation across rebases | done (RC1: 110 jumps × 3 seeds × 3 cities, plus one 330-jump run) |
| RC1 art: continuous street floor, raised horizon (Blender skylines in all three cities), street life, six fully animated cats | done (see the RC1 section of 1.0-FINALIZATION.md) |
| All six cats play identically (same path, outcomes, score) | done (`tests/cat_integration.tscn`) |
| Charge clock keeps time held through frames > 133 ms; unchanged below; Ranked untouched | done (`FPS-CHARGE-STUDY.md`); owner may revert `b40b32e` |
| RC2: a stall that ends right before the release is counted (no double count, unchanged at normal frame rates) | done (`211e2cb`; deterministic, real-clock and real-loop suites) |
| Web E2E checks game state, with landing, real input and loss as separate tests; undecidable checks reported as BLOCK | done (`dde1440`); a full pass needs hardware WebGL |
| ~~Decor render cost back at the M5 level~~ *Corrected in RC2:* RC1 was compared with `ceb5b29`, not M5. Draw calls are 3.0–3.6× M5 (roof houses plus street ground), measured for all three cities | measured; batching proposal waits for the **owner** ([PERFORMANCE-RC2.md](PERFORMANCE-RC2.md)) |
| Ranked server replay untouched (787 parity checks) | done |
| No console warnings in suites (except documented environment / intentional lines) | done |
| Merge PR #9 into `polish/krovovi-1.0`, then PR #8 into `main` | **owner** (approval) |

## 2. Builds

| Item | Status |
|---|---|
| Web export from a fresh clone, versioned in `builds/web` | done |
| Android debug APK from a fresh clone (debug keystore) | done — not committed |
| iOS unsigned Xcode project from a fresh clone | done — not committed |
| RC version: Android `1.0.0-rc2` / code 7 (installs over RC1 and M5), iOS `1.0.0` build 7, Godot `config/version` `1.0.0-rc2`; app identity unchanged | done |
| Android release keystore (never in git), AAB via Gradle build with the real Android SDK | **owner** |
| iOS signing (team `6UA266Z942`), archive in Xcode, TestFlight upload | **owner** |
| Make sure no `krovovi-online.cfg` / `krovovi-monetization-qa.cfg` sits in the project root when exporting a beta (the Android preset's include filter would package it) | **owner** at each export |

## 3. Devices (none verified here)

Follow [IOS-PLAYTEST.md](../IOS-PLAYTEST.md) and the same list on Android:

| Item | Status |
|---|---|
| Cold start ×5, tap-to-menu time | **device** |
| Hold/release feel, delayed release, two fingers, system gestures | **device** |
| Release right after a hitch (e.g. pull the notification shade or let a notification arrive while holding): the jump keeps the time held | **device** |
| Notch / Dynamic Island / home indicator clearance, small and tall phones, a tablet | **device** |
| Background during charge and flight → paused, no phantom jump | **device** |
| Audio mix by ear, haptics on a supported phone | **device** |
| 10-minute session: sustained FPS, memory, no growth between restarts (Xcode Instruments / Android Studio profiler) | **device** |
| Istanbul and Paris Endless for ≥ 100 roofs on a mid-range Android (per-pixel street floor shader, ~2 100 overlay tiles, ≤ ~170 street-life props; watch fill rate and draw calls: 4,700–6,700 per frame vs 1,500–2,900 in M5) | **device**, then the **owner** decides on the batching proposal |
| iOS Safari web build (WebGL 2, audio unlock, touch) | **device** |

## 4. Services that stay off for the closed beta

| Item | State in this RC |
|---|---|
| Ads | off — `Monetization.mode = "off"` unless the gitignored QA config is present; no production ad IDs anywhere |
| Billing | off — mock products only, never reachable in a default build |
| Telemetry / analytics | none — no collector, no SDK |
| Online (Supabase) | off — disabled unless a gitignored `krovovi-online.cfg` exists; no endpoint or key in exports |

Before any of these is switched on (separate approval each):
[M4](../online/M4.md) and [M5-commercial](../online/M5-commercial.md) list the
requirements — hosted Supabase project with RLS migrations, verifier worker
with TLS and secret, CAPTCHA / anti-abuse on anonymous auth, durable
token storage, cross-device ranked parity, store receipt validation,
Families / age classification, consent and ATT review, privacy labels.

## 5. Store and legal (owner)

- App name, description, screenshots per store size (the UI gallery harness
  `tests/visual/ui_gallery.tscn` produces 19 states in EN/BS at any size).
- Privacy policy URL and data-safety / privacy-nutrition answers (currently:
  no data collected; online features off).
- Age rating questionnaires.
- Credits and licences: [CREDITS.md](../CREDITS.md) (all art original or
  generated from repo sources; fonts and audio as listed there).

## 6. GO / NO-GO

**GO for internal testing of 1.0.0-rc2 on physical devices** (owner-signed
builds on the owner's own iPhone and Android phones, or the web build behind
a private link). Nothing has to be merged for that. The device rows in
section 3 are the test plan.

**GO for a closed beta** only after the owner has (1) passed the device rows
in section 3 on at least one iPhone and one mid-range Android, (2) decided on
the draw-call proposal, (3) approved and merged the PRs and (4) signed the
builds.

**NO-GO for a public store release** at this point: no physical-device
results exist yet, release signing and store listings are not prepared, and
online, ads, billing and telemetry are intentionally off and unreviewed for
production.

Known, accepted for the beta:

- Web E2E in software-rendered Chromium (gameplay at 1.6–2.9 fps at native
  pixel ratios, about 5 fps at DPR 1) passes every check it can decide: 52 / 61
  at native DPR and 56 / 61 at DPR 1, with 0 failures. At DPR 1 both mobile
  profiles land a real jump. The landing and hold-precision checks it cannot
  decide (9 and 5) are reported as BLOCK with the measured frame time, never
  as passes. A full pass needs a hardware-GL run (M5 on macOS: 40 / 40). See
  1.0-FINALIZATION.md, RC2.
- Façade variety stays at the Phase 2 level (no new building types in RC1).
- Headless Godot 4.8 prints `Stack underflow!` / `exit_function` lines at
  shutdown; `tools/run_tests.sh` filters only those two harmless patterns.
