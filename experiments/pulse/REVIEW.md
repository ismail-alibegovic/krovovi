# Does the cat get a second run?

**Recommendation • Test this one build with eight new players before making more levels.** The strongest moment is the opening. The cat can land three times in two thirds of a second from first contact, then needs a conspicuously longer hold. A player who recognizes that change earns a real advantage over the collapse. Whether someone comes back after misjudging it is still unknown.

## What changed and why

I checked the remote branch tips and the worktree before editing. The Cloud workspace started empty. After cloning, I checked out build 17 from `feature/krovovi-escape-and-puzzles` at `25e68f9` in the only local worktree. Main was `94aeff4`. This experiment lives entirely under `experiments/pulse` on a local branch. No other machine's unsynced worktrees were available.

| Prior experiment | What survived the comparison |
|---|---|
| A–E, archived at `ec536db` | A is the baseline. B's in-flight press **and release** survives touchdown. C and D give height a real cost. E's rescue idea belongs in Journey. |
| E+ and E+ Tempo | Tempo cut flight to 90% or 86% when linked, while preserving the old hold. I kept the handoff and made short holds faster too. Consecutive Perfects now buy time instead of unlocking another control. |
| F–I | The experiments in shortening the guide made roof identification worth keeping. A rim and chevron identify the available roof. Neither responds to charge. |
| J–M | L's paws-first landing and crouch read well. A landing pose can be interrupted immediately. Automated follow-ups, extra inertia and a running start would obscure the player's release. |
| Arcade N/O/P at `1466937` | O's queued action is the strongest idea here. N's wall saves and P's automatic bounce change the input. The current cat stays still until the player releases. |
| Main and build 17 | The single-pointer controller, charge clock, painted poses, arc and landing math, sound, skyline, roof art and local fracture effects are reused. Build 17 accepted a held finger on contact, lost an early release, and collapsed the previous building at takeoff. The new wave keeps moving through flights. |

The first 30 seconds borrow two principles from the supplied descriptions. [Poinpy](https://play.google.com/store/apps/details?id=com.devolverdigital.poinpy) pairs one-handed movement with an immediate job under pursuit. Here the player buys space by linking jumps before the next long hold. [Crossy Road](https://www.crossyroad.com/crossy-road-classic-press-kit) changes the hazard while keeping one simple action. Three short steps, a reach, a narrow tower, a climb, a wide drop and a fork teach different timings with that same gesture. This is a design reading of the official materials. I did not run those games or copy assets.

## How to read the run

One profile. A 0.96 s hold reaches full strength. The distance curve is 2.12 to 10 ground units with exponent 0.96. Each unit of ascent increases effort by 13.5%, each unit of descent reduces it by 8.5%. Flight spans 0.29–0.45 s. Only the last 0.025 units of the landing rim are unsafe. The cat crouches, the pitch climbs and an arc fills at its paws. No trajectory or predicted touchdown is displayed.

| Flat centre jump | Build 17 hold + flight | Pulse hold + flight |
|---|---:|---:|
| 4.15 units | 520 + 490 ms | 234 + 331 ms |
| 7.30 units | 1,000 + 560 ms | 620 + 395 ms |

These are matched-distance calculations from the two tuning curves. Actual consecutive contacts below include decisions, errors, changes of height and overlapping gestures.

The first roof waits indefinitely. Once the player jumps, each building inherits its collapse time from the preceding building plus the course's expected travel time. Long flights consume time. Fast landings keep unused time up to a cap. The allowance falls from 220 ms above nominal pace to 90 ms below it over 38 roofs, with a reaction floor on every landing. Every Perfect from the second in a row adds 180 ms, the wide drop adds 460 ms and the shortcut adds 360 ms. Each visited house cracks, sheds chips, shakes and drops independently. The camera follows the logical roofs. A slow frame costs at most 50 ms of wave time.

**Watch the 67-second automated recording.** It is a continuous 30 FPS Godot Movie Maker run with game audio, driven by scripted touches. It contains no human player, edited transitions or sped-up sections.

| Time | Moment |
|---|---|
| 0–5 s | Two buffered hops follow the opening jump. The fourth landing demands a longer hold. |
| 9–13 s | The left route takes two broad steps to reach the shared roof. |
| 17.4 s | The cat hesitates on roof 17. The building gives way. A new touch restarts 17 frames later. |
| 27–30 s | The right route skips a step on a single narrow tower. It reaches the shared roof in 2.60 s versus 2.97 s in the earlier example. |
| 42.5 s | Deliberate overshoot, then another restart after 17 frames. |
| 44–67 s | The last run shows the same controls as the pace rises. |

## Validation and limits

| Fixed simulation | Successful landings | Mean between contacts | Failure points |
|---|---:|---:|---|
| 30 FPS | 67 | 0.9245 s | Collapse at 17, overshoot at 27 |
| 60 FPS | 67 | 0.9201 s | Same |
| 120 FPS | 67 | 0.9141 s | Same |

Each mean covers 64 adjacent successful pairs within three runs. The pilot uses target geometry and 19 airborne preparations. These figures are an achievable cadence, not an estimate of novice performance. Fixed FPS tests measure simulation consistency. The recorder took 94 s to render the clip on software OpenGL.

- **Input.** An airborne release launched on the contact tick, with zero extra simulation frames. A held press retained its charge. The controlled 100 ms press plus a 200 ms pre-release stall resolved to 300 ms at all three rates. Second fingers, interrupted touches on ground and in flight, pause, instant retry and a 300 ms wave stall passed. A queued release still waits for the previous flight to finish.
- **Reach and visibility.** Across 50 seeds and 12,000 legs including both fork exits and rejoins, worst corner-to-centre hold was 894 ms, minimum conservative safe window 204 ms. The first pass found masking after a drop and at a loop boundary. Changing the turn and terrace heights yielded a minimum 9.8 projected world pixels of separation between overlapping horizontal spans of the previous and upcoming roof surfaces. In the portrait recording the target surface stayed inside the play area in all 1,973 checked frames, with 37.7 logical pixels minimum side clearance. The camera pans in flight and reaches its next frame by 93% of flight. These checks concern roof geometry. They cannot tell whether a player noticed the correct exit.
- **Warnings.** On arrival the game reserves at least 720 ms beyond the slower available centre hold from the actual paws. Crack onset through collapse measured 1.058–1.067 s on the controlled hesitation across three rates. The last 440 ms carries an urgent sound. The controlled fall preserved the neighboring roof and camera transform. A separate 320-landing stress run retained at least 720 ms beyond required charge, repositioned the world three times and kept at most 16 live roof nodes. Late voluntary input can still lose.
- **Web timing.** In a 390 × 844 Chromium touch emulation run with software WebGL, nine ground releases took a median **34.8 ms** from the end of Godot's release callback to the first rendered frame with a changed cat position. From the browser touch-end timestamp the same frames took **142.1 ms** median, range 63–194 ms. The second figure includes event delivery. Neither includes physical touch sensing or display scanout. Godot logged 24.1 FPS over 300 frames after warmup, median frame 38.8 ms and 95th percentile 71.7 ms. The original uncached scene was unusable in this setup. Caching static facades and the distant valley made the nine-jump run possible. A clean export also reached roof 9, collapsed and restarted. Under heavy CPU load a separate browser run overshot early. This preview remains sensitive to browser stalls.
- **Regression and device status.** All 16 original suites passed, including 135 unit tests, 787 Ranked checks and 33 original Escape checks. The staged game uses Godot 4.7.2, while the repo declares 4.8. The unsigned Xcode export has a distinct bundle ID and build 18. Linux cannot build or sign the IPA. No phone, native touch latency, hardware FPS or thermal behavior was tested.

## What still feels weak

The cat's quick rebound and the decision to hold through a landing are the strongest changes. The narrow tower offers an actual trade. The weak point is judging depth when two diagonals look similar but the height or the cat's last landing changes the hold. The first long miss can feel arbitrary. The short sequence also becomes predictable on repeated runs. A skilled player can outrun the most dramatic part of the wave. I would keep hold-and-release for the blind test. It becomes the leading suspect if people read the right target and warning but still cannot predict whether a longer or shorter press would help.

Give eight new players the start screen with no explanation. Record time to first successful landing, their first failure, whether they restart unprompted and elapsed time to retry. Wait for their choice before asking what caused the miss and what they would do differently. Count a voluntary restart only when they start playing again. A tap that merely returns to the start screen is insufficient. **Six of eight** is the decision threshold for continuing. No human results have been collected. If the threshold is missed, separate control confusion, unreadable height and indifference after a clearly understood death before spending more time on content.

## Journey proposals for review only

1. **Carry me home.** A kitten meows on the far chimney. Its basket glows at the start. The cat can leap 4.5 units alone, only 3 while carrying. The easy outward route uses two brittle 2.6-unit steps that fall away on departure. A longer way around includes a 4-unit jump. Using the short steps first leaves no way to get the kitten home. The empty gap and the kitten weighing down the crouch explain why the longer outward route saves the rescue.
2. **The two shutters.** Two colored shutters bar a lit passage. The mill roof lifts the blue shutter and the bell roof lifts the red one. Their shared counterweight lowers the other whenever it is free. A third roof slides a bolt through a visible socket in the raised blue shutter. Each mechanism can be revisited from the central courtyard. Hitting both lifts in succession just swaps the obstruction. Lift blue, cross to the bolt while the holes align, then raise red. The sliding rope and bolt show what changed after each move.
3. **Under the lookout.** A lit attic at height 4 sits behind a projecting wooden lookout. The cat can climb one storey at a time and can drop farther. Every roof falls on departure. From the height-3 start, reach the lookout directly across a wide gap or take a short detour over the height-2 saddle. Leaving the lookout clears the obstruction but forces a drop to the height-1 awning. The only climb back runs through the saddle, then a height-3 bell roof. Spending the saddle on the way in leaves an impossible two-storey climb. The player can see its rubble and retry with the direct opening jump.

These three concepts have no implemented levels or progression changes.
