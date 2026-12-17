# M3 · Challenges and share cards

## Play

Open **Challenges** from the main menu. The Daily route has 12 roofs, one globally reproducible UTC seed, the same Sarajevo physics/tuning, a local high score and a countdown. Retry is free; clear the route once for 20 coins. The five Monday-UTC weekly objectives rotate: land on 35 roofs, chain 3 perfects, beat an Endless score, earn 45 base Endless coins, or clear a deterministic 10-roof weekly route. Any progress rolls over silently after the boundary. There are no streak penalties, notifications, ads or account requirements.

**Local, not ranked:** the period and ruleset are derived from the device UTC clock. Settling a begun run after its period closes still records lifetime statistics but does not give the expired period's reward. The highest seen awarded periods are retained to prevent claiming the same day/week again after moving the clock backwards. The database never trusts these offline scores for an online rank; a changed clock can still simulate a future date offline. Only server-verified submissions should appear in global rankings. The future verifier can rederive ruleset, seed, UTC period and goal from server time, validate replay inputs, and grant a reward via a unique server idempotency key. No leaderboard endpoint or client network dependency has been added.

Inventory and statistics commit together with run settlement, period claim, achievements and balance; two verified local snapshots still protect an interrupted write. The M2 collection, coins and selection are retained. Known pre-M3 round counts and Classic/bonus completions migrate once; old roof/perfect histories were never stored and cannot be reconstructed. Achievements are 16 distinct local milestones with icon, description and count; qualifying ones give a one-time 3–10 bonus. Friend codes reproduce the sequence from the first roof as **practice**; they do not submit a score, add stats or issue coins.

## Cards and screens

A finished Endless or Daily attempt can render a local PNG: **1080×1920** story or **1080×1080** square. The scene uses the actual cat coat and scarf, city backdrop, rooftop illustration, wordmark, game mode, score, roofs, perfect count and shareable seed. It includes no account, device identifier, or private player data.

- Actual downloaded PNGs: [Story](screenshots/m3-card-story.jpg) and [Square](screenshots/m3-card-square.jpg).
- Actual game: [Challenges](screenshots/m3-challenge.jpg), [Daily in play](screenshots/m3-daily.jpg), [Statistics](screenshots/m3-stats.jpg), [Achievements](screenshots/m3-achievements.jpg), [small-screen challenge UI](screenshots/m3-small.jpg).
- Chromium PNG download proved both dimensions. Browser-native file sharing is conditional on Web Share support. Android uses ACTION_SEND with a read-granted FileProvider URI; native image chooser is implemented but not exercised on a physical phone. iOS project config enables Files export, from which the player can invoke the system share sheet; direct in-game iOS share sheet is not bundled or tested. Neither mobile build was installed on hardware.
- Istanbul has projecting timber lattice and Paris has stone bands and iron balcony details on the buildings themselves; these are purely visual, not collision changes. Collection's small-screen item progress has larger, higher-contrast text.

## Pacing

Run `python tools/progression_model.py`: deterministic scenarios, one session/day, three Endless runs each, no achievement bonuses. Beginner models 2/4/5 landed roofs and 12 base coins/session; regular 7/11/15 and 46; advanced 25/33/44 and 143. The optional scenario assumes 0/3/6 Daily finishes per week and pays only the modeled weekly goal when reached. No price changed.

| Profile | First ginger coat, sessions | Istanbul then Paris, no challenges | Istanbul then Paris, modeled challenges |
|---|---:|---:|---:|
| Beginner | 2 | 15 / 40 | 12 / 33 |
| Regular | 1 | 4 / 11 | 3 / 8 |
| Advanced | 1 | 2 / 4 | 1 / 3 |

After ginger, this table prioritizes cities; buying every unlockable coat before the cities makes the beginner's wait much longer (41/66 sessions without challenges). Don't lower everything blindly: measure actual first-landing time, retry, time to first unlock and offline/force-quit restore in an 8–10 minute no-coaching playtest. This simulation and the previous soak do not prove engagement or balance with real players.

## Verification

- Before merging #4, the original M2 branch reran green: 82 unit, 26 UI, 62 Classic/bonus and 970 Endless checks.
- M3: 88 unit tests, 29 UI smoke, 62 Classic/bonus integration, 970 Endless scene checks and 39 Daily scene checks. Daily scene integration completes twelve real landings twice at 60 Hz, captures first award, verifies second result awards zero and reloads lifetime/local daily data. Unit tests cover UTC, Monday boundary, all rotating goals, duplicate/late attempts, offline rewind, friend codes and M2 migration.
- Fresh official Godot 4.8 single-thread web export, Android debug APK code 3 (min SDK 24, target 36, V2/V3 signature verified, no INTERNET permission), and unsigned iOS Xcode project ZIP with Files export enabled. The Android test key differs from the prior cloud-export key: don't uninstall an existing test APK that has valued progress just to bypass the signature mismatch. No production deployment, native store submission, ad SDK, analytics or payments.
