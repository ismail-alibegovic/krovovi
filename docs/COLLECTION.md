# M2 · Collection and cities

## Player experience

Sarajevo and the original black cat with terracotta scarf are free. All modes retain their art direction; Classic and its bonus always use Sarajevo. Endless uses the city selected in Collection. City silhouettes are artistically inspired by the Sebilj and Sarajevo's hills, Istanbul's layered domes/minarets, and Paris's iron tower and slate/cream roof palette. Istanbul (160 coins) and Paris (300) can be previewed before purchase. The geometry is exactly the same for a given seed across these themes. No weather or separate ambient audio ships with this build; the existing dusk audio is retained. Other cities are not selectable.

Six coats reuse the actual cat animation: black (free), ginger (18), white (45), tabby (65), Siamese (85), and calico (110). Terracotta scarf is free, indigo costs 32. No item changes distance, input, physics or score.

The user earns coins at a natural Endless round end starting at three landed roofs. Grant = one per roof, two per completed perfect triple, plus three if at least five roofs. For example, 4 + 5 + 5 landed roofs across three attempts give 4 + 8 + 8 = 20 coins before any perfect bonuses. Short failed attempts below three roofs, quit, ads and in-app purchases do not grant currency. The reviewed path to unlock is a simulation of three short attempts, not a retention claim from actual users.

## Storage and integrity

The offline inventory works independently of the existing score/settings file and keeps old saves. Two checksummed versioned snapshots alternate, with verification on write and fallback to the newest readable slot. The run number is reserved before play and consumed once in the same commit that grants coins. Cosmetic purchase debits and equips in the same commit, reselecting never charges again. Invalid ids, duplicate/stale awards and insufficient balance are rejected. If both slots are unreadable, the store fails closed instead of overwriting them. The checksum detects corruption, not intentional edits. Browser storage can be purged by the player or system; unfinished rounds and full filesystem loss are not recoverable. This is offline game progress, not a trusted competitive-backend balance.

## Visual comparison (actual Chromium game)

- [M1 menu](screenshots/m2-before.jpg) → [M2 menu](screenshots/m2-after.jpg): same wordmark, cat, material and dusk palette; Collection entry sits below the record, above the existing stage.
- City previews: [Sarajevo](screenshots/m2-sarajevo.jpg), [Istanbul](screenshots/m2-istanbul.jpg), [Paris](screenshots/m2-paris.jpg).
- [Cat tab](screenshots/m2-cat.jpg), [locked ginger coat](screenshots/m2-cat-locked.jpg), [scarf tab](screenshots/m2-scarf.jpg).
- [320×568 Collection](screenshots/m2-small.jpg); the other captures are 390×844, as played with browser touch emulation.

## Verification and artifacts

- Godot full suite: 82/82 unit, 26/26 UI smoke, 62/62 Classic/bonus integration and 970/970 ordinary Endless integration. Tests exercise an actual Collection scene, first purchase and equip, disk recovery, idempotent grants, and separate records.
- 28,800 seeded generator transitions from the existing analytical test. Separate soak on Godot at a fixed 60 Hz simulation: 3,200 real landing resolutions, 12,811/12,811 checks, including maximum difficulty (after jump 35). Scene budget remains five live roof nodes; Godot static memory was 57,749,490 bytes at landing 512 and 57,820,054 at landing 3,200 (+70,564), and monitored node counts were 31 and 30. This is headless engine instrumentation, not real-device FPS, GPU memory or startup data. Godot reports the known dummy audio-driver shutdown warnings.
- Official Godot 4.8 release Web export, same single-thread WASM as M1. Native outputs are distributed privately only. Android debug APK built and signature V2/V3 verified by apksigner, min SDK 24, target SDK 36, arm64 and x86_64; manifest requests only VIBRATE. No AAB built in this milestone. On Android, preserve signing-key continuity before an update to avoid having to uninstall (which can remove the offline collection). iOS uses the existing project-only preset; Xcode project ZIP integrity verified, not signed, run or installed. Physical playtest, native feel, thermals and retention are unverified.
