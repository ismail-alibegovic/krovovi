# KROVOVI development workflow

The Godot project is the single source of truth. `builds/ios/`, `builds/ios-derived/`
and `builds/android/` are disposable outputs, regenerated from `export_presets.cfg`
and never edited by hand.

## One-time machine setup

```sh
cp tools/local-signing.cfg.example tools/local-signing.cfg   # gitignored
# fill in KROVOVI_TEAM_ID and the device UDIDs (xcrun devicectl list devices)
```

- Godot 4.8 + export templates: `~/Documents/tools/godot/Godot.app` (or set `GODOT_BIN`).
- iOS: an Apple account in Xcode → Settings → Accounts for `KROVOVI_TEAM_ID`;
  Developer Mode on each iPhone. Personal Team profiles expire after 7 days:
  rerun `tools/ios_deploy.sh` to renew.
- Android: JDK 17, the Android SDK (build-tools, platform-tools) and a debug
  keystore at the paths in Godot → Editor Settings → Export → Android.

## Daily loop

1. Branch per feature (from `dev/krovovi-workflow`).
2. Change only Godot source (`scripts/`, `scenes/`, `resources/`, `assets/`,
   `localization/`) and add tests under `tests/`.
3. `tools/run_tests.sh`: every suite must stay at 0 failed.
4. `tools/ios_deploy.sh`: export → post-export patches → build → install →
   launch on the primary iPhone (falls back to the secondary).
   `--device secondary`, `--no-export`, `--build-only`, `--export-only`,
   `--console` and `--release` are available.
5. `tools/android_export.sh` before merging (`--install` with a connected phone).
6. Commit only after review; nothing is pushed or merged without approval.

## Rules

- Native iOS/Android settings belong in `export_presets.cfg` or a post-export
  step in `tools/ios_deploy.sh`, never in the generated project, so they
  survive every export.
- The preset keeps the owner's distribution team (`6UA266Z942`); the deploy
  script re-points only the generated project at the local `KROVOVI_TEAM_ID`.
- Platform services (ads, purchases, sharing) sit behind GDScript interfaces
  with mock fallbacks so headless tests, Web and Android keep working.
- Debugging and profiling: open `builds/ios/Krovovi.xcodeproj` in Xcode
  (Instruments, Console), but make the fix in Godot source and re-export.

## Baselines

Local annotated tags (not pushed): `rc2-baseline` → `41e0985` (original
1.0.0-rc2), `rc2-reviewed` → `7e51e53` (reviewed HEAD with Endless batching).
