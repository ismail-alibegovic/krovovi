# M1 Endless playtest

**Modes.** Endless picks a fresh local seed on retry. For QA, start the Game scene with `game.start_run("endless", 1729)` for the recorded test seed. Classic and its unlockable bonus keep separate local records; old save keys remain readable. The end-of-run payload carries seed and ruleset version 2 (bumped in v1.2.1 when charge tuning and course generation changed, so ruleset 1 replays are rejected). No ads, marketplaces, logins, telemetry or backends are wired.

**Fair routes.** Deterministic generator reuses the original roof types. The candidate search bounds both the closest and farthest possible departure points over the prior landing surface. Each accepted target has room for the original perfect radius and an extra reach margin at both charge limits. Dimensions, gaps and elevations vary with a capped 34-roof progression. One of two forward ground axes is chosen; the previous roof's footprint never overlaps the target's footprint. This applies to the existing kinematic hold/release model, not simulation of collisions with decorative meshes.

**Runtime.** Only two roofs behind and two ahead are kept with the current roof. Old scene nodes and geometry are released; the position of roofs, camera and effects is rebased every 32 landings. Legacy visuals, target pulse and scoring feedback are reused. Endless retry bypasses the normal menu fade.

**Verification.**

- Unit: 78/78, including 28,800 route steps tested from all four prior roof corners and center using 30 Hz charge rounding.
- Integration: 62/62 Classic/bonus checks, 20/20 UI smoke checks, 968/968 Endless integration checks. The Endless test feeds engine keyboard events and steps the actual state machine at 60 Hz through 240 successful jumps, normal/perfect combos, seven rebases and a natural short jump. Keeps at most five roof nodes and verifies a saved record that is independent of both legacy routes. This is a node/frame logic budget, not a physical FPS or memory benchmark.
- Chromium/SwiftShader: visually inspected [320×568 menu](screenshots/m1-menu-small.jpg), [390×844 active target after touch landing](screenshots/m1-landing.jpg), [natural miss and record](screenshots/m1-result.jpg), and [touch retry with score reset and record retained](screenshots/m1-retry.jpg). Classic auto-pause remains covered by Godot integration. Native audio, haptics, physical safe-area, battery, FPS, store payments and device builds were not reverified in M1.
- Re-exported the single-thread Web target using official Godot 4.8 release templates. WASM unchanged (32,012,415 raw bytes); core WASM/PCK/launcher approximately 11.34 MB estimated with gzip level 6, before HTTP overhead. No production host was changed.
