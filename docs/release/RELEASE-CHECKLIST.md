# KROVOVI 1.0 — closed-beta release checklist

Status of the release candidate on `feature/krovovi-1.0-finalization`
(draft PR #9 → `polish/krovovi-1.0` → PR #8 → `main`). Evidence and exact
commands: [1.0-FINALIZATION.md](1.0-FINALIZATION.md).

Legend: **done** = verified in this branch · **owner** = needs the owner's
machine, account or decision · **device** = needs a physical phone.

## 1. Code and gameplay

| Item | Status |
|---|---|
| Classic 12-jump route, physics, controls, scoring unchanged (Sarajevo fingerprint identical to `559d5e9`) | done |
| All automated suites green (unit, UI smoke, integration, Endless, Daily, Ranked parity, Decor lifecycle, Monetization mock) | done |
| Endless ≥ 100 jumps per city, decor bounded, no accumulation across rebases | done (110 jumps × 2 seeds × 3 cities) |
| Ranked server replay untouched (787 parity checks) | done |
| No console warnings in suites (except documented environment / intentional lines) | done |
| Merge PR #9 into `polish/krovovi-1.0`, then PR #8 into `main` | **owner** (approval) |

## 2. Builds

| Item | Status |
|---|---|
| Web export from a fresh clone, versioned in `builds/web` | done |
| Android debug APK from a fresh clone (debug keystore) | done — not committed |
| iOS unsigned Xcode project from a fresh clone | done — not committed |
| Decide RC version: Android `version/name` is still `1.0.0-m5` (code 5); iOS/Godot `1.0.0`. Suggest `1.0.0-rc1` / code 6 so testers can install over M5 builds | **owner** |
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
| Istanbul and Paris Endless for ≥ 100 roofs on a mid-range Android (street redraw cost is per landing, ~3 400 tiles) | **device** |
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

**GO for a closed beta** (TestFlight internal / Play internal testing, or the
web build behind a private link), once the owner has
(1) approved and merged the PRs, (2) chosen the RC version, (3) signed the
builds on their machines, and (4) passed the device rows in section 3 on at
least one iPhone and one mid-range Android.

**NO-GO for a public store release** at this point: no physical-device
results exist yet, release signing and store listings are not prepared, and
online, ads, billing and telemetry are intentionally off and unreviewed for
production.

Known, accepted for the beta:

- Web E2E in software-rendered Chromium lands short at very low frame rates
  (same on the baseline build); see the charge-timing proposal in
  1.0-FINALIZATION.md, Phase 5.
- Headless Godot 4.8 prints `Stack underflow!` / `exit_function` lines at
  shutdown; `tools/run_tests.sh` filters only those two harmless patterns.
