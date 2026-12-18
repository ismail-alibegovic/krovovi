# KROVOVI 1.0 — closed-beta release checklist

Release candidate **1.0.0-rc1** (Android versionCode 6, iOS 1.0.0 build 6).
Status on `feature/krovovi-1.0-finalization`
(draft PR #9 → `polish/krovovi-1.0` → PR #8 → `main`). Evidence and exact
commands: [1.0-FINALIZATION.md](1.0-FINALIZATION.md).

Legend: **done** = verified in this branch · **owner** = needs the owner's
machine, account or decision · **device** = needs a physical phone.

## 1. Code and gameplay

| Item | Status |
|---|---|
| Classic 12-jump route, physics, controls, scoring unchanged (Sarajevo fingerprint identical to `559d5e9`, re-checked on RC1) | done |
| All automated suites green (unit, UI smoke, integration, Endless, Daily, Ranked parity, six cats, charge clock, Decor lifecycle, Monetization mock) | done (RC1 final run) |
| Endless ≥ 100 jumps per city, decor bounded, no accumulation across rebases | done (RC1: 110 jumps × 3 seeds × 3 cities, plus one 330-jump run) |
| RC1 art: continuous street floor, raised horizon (Blender skylines in all three cities), street life, six fully animated cats | done (see the RC1 section of 1.0-FINALIZATION.md) |
| All six cats play identically (same path, outcomes, score) | done (`tests/cat_integration.tscn`) |
| Charge clock keeps time held through frames > 133 ms; unchanged below; Ranked untouched | done (`FPS-CHARGE-STUDY.md`); owner may revert `b40b32e` |
| Decor render cost back at the M5 level after the RC1 street life (primitive counts) | done (`tests/visual/render_probe.tscn`) |
| Ranked server replay untouched (787 parity checks) | done |
| No console warnings in suites (except documented environment / intentional lines) | done |
| Merge PR #9 into `polish/krovovi-1.0`, then PR #8 into `main` | **owner** (approval) |

## 2. Builds

| Item | Status |
|---|---|
| Web export from a fresh clone, versioned in `builds/web` | done |
| Android debug APK from a fresh clone (debug keystore) | done — not committed |
| iOS unsigned Xcode project from a fresh clone | done — not committed |
| RC version: Android `1.0.0-rc1` / code 6 (installs over M5), iOS `1.0.0` build 6, Godot `config/version` `1.0.0-rc1`; app identity unchanged | done |
| Android release keystore (never in git), AAB via Gradle build with the real Android SDK | **owner** |
| iOS signing (team `6UA266Z942`), archive in Xcode, TestFlight upload | **owner** |
| Make sure no `krovovi-online.cfg` / `krovovi-monetization-qa.cfg` sits in the project root when exporting a beta (the Android preset's include filter would package it) | **owner** at each export |

## 3. Devices (none verified here)

Follow [IOS-PLAYTEST.md](../IOS-PLAYTEST.md) and the same list on Android:

| Item | Status |
|---|---|
| Cold start ×5, tap-to-menu time | **device** |
| Hold/release feel, delayed release, two fingers, system gestures | **device** |
| Notch / Dynamic Island / home indicator clearance, small and tall phones, a tablet | **device** |
| Background during charge and flight → paused, no phantom jump | **device** |
| Audio mix by ear, haptics on a supported phone | **device** |
| 10-minute session: sustained FPS, memory, no growth between restarts (Xcode Instruments / Android Studio profiler) | **device** |
| Istanbul and Paris Endless for ≥ 100 roofs on a mid-range Android (per-pixel street floor shader, ~2 100 overlay tiles, ≤ ~170 street-life props; watch fill rate and draw calls) | **device** |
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

**GO for a closed beta of 1.0.0-rc1** (TestFlight internal / Play internal
testing, or the web build behind a private link), once the owner has
(1) approved and merged the PRs, (2) signed the builds on their machines,
and (3) passed the device rows in section 3 on at least one iPhone and one
mid-range Android.

**NO-GO for a public store release** at this point: no physical-device
results exist yet, release signing and store listings are not prepared, and
online, ads, billing and telemetry are intentionally off and unreviewed for
production.

Known, accepted for the beta:

- Web E2E in software-rendered Chromium (about 1–4 fps in gameplay) is not
  conclusive here. The desktop profile now passes. The mobile hold checks
  land on either side of the target from run to run, with either charge
  clock. It needs a hardware-GL run (M5 on macOS: 40 / 40). See
  1.0-FINALIZATION.md, RC1, and FPS-CHARGE-STUDY.md.
- Façade variety stays at the Phase 2 level (no new building types in RC1).
- Headless Godot 4.8 prints `Stack underflow!` / `exit_function` lines at
  shutdown; `tools/run_tests.sh` filters only those two harmless patterns.
