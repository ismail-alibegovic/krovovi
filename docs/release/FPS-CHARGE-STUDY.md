# FPS and charge timing: isolated study (1.0.0-rc1)

**Outcome: no gameplay change.** The shipped charge clock stays as it is. A
switch to timestamps measured no gain in accuracy and would make the charge
meter disagree with the jump. Changing the clock would need your approval
anyway (RC1 brief, section 10). This study is the case for leaving it alone.

## The two clocks in the game today

| Mode | How the hold is measured | Code |
|---|---|---|
| Classic, Endless, Daily, Bonus, Practice | Sum of `_process(delta)` while charging, clamped to `max_charge_time` | `game.gd` `_update_charge` |
| Ranked | `Time.get_ticks_msec()` read when the press and the release are handled; the pair is also stored in `ranked_inputs` for the server replay | `game.gd` `_on_pressed` / `_on_released` |

Both are real time. Godot's process `delta` is the real time since the previous
frame. Neither clock counts frames. What differs is *which* frame boundaries
they use. Godot passes input to the game at the start of a frame, so:

* dt clock: hold = `S[R-1] - S[P-1]`. The press frame adds its own delta and
  the release frame adds nothing.
* timestamp clock: hold = `S[R] - S[P]`, cut to whole milliseconds.

Here `S[k]` is the start time of frame k, P is the frame that handles the
press and R is the frame that handles the release. Neither clock can see the
moment the finger actually moved. Godot 4 gives input events no timestamp. So
each clock is off from the true hold by up to one frame at each end.

## Method

`tools/fps_charge_study.gd` is a deterministic Monte Carlo: 40,000 presses per
profile, fixed seed, run on the shipped `jump_tuning.tres`. Each press aims at
the exact hold for a random target distance and happens at a random moment in
a simulated frame stream. The study then compares what each clock would
launch.

```
godot --headless --path . --script res://tools/fps_charge_study.gd
```

The metrics are: absolute hold error (ms), absolute distance error (ground
units), and the share of perfectly aimed presses that frame timing alone
pushes out of the Perfect radius (0.6). The last column, "meter !=", is the
share of jumps whose launched distance differs from the charge the meter
showed on the last frame drawn.

## Results (seed 20261218)

```
profile                  | clock |  mean ms   p95 ms   max ms |  mean du   p95 du | perf lost |  meter!=
steady 120               | dt    |     2.78     6.45     8.31 |    0.018    0.044 |    0.00% |    0.00%
steady 120               | stamp |     2.79     6.47     8.97 |    0.019    0.044 |    0.00% |    0.00%
steady 60                | dt    |     5.56    12.98    16.51 |    0.037    0.088 |    0.00% |    0.00%
steady 60                | stamp |     5.57    13.00    17.15 |    0.037    0.088 |    0.00% |    0.00%
steady 30                | dt    |    11.19    25.84    33.26 |    0.075    0.176 |    0.00% |    0.00%
steady 30                | stamp |    11.19    25.85    33.51 |    0.075    0.176 |    0.00% |    0.00%
steady 24                | dt    |    13.93    32.26    41.35 |    0.093    0.219 |    0.00% |    0.00%
steady 24                | stamp |    13.93    32.27    42.02 |    0.093    0.219 |    0.00% |    0.00%
60 +-25% jitter          | dt    |     5.87    13.79    20.70 |    0.039    0.094 |    0.00% |    0.00%
60 +-25% jitter          | stamp |     5.87    13.85    20.62 |    0.039    0.094 |    0.00% |   66.66%
60 + 2% 80 ms hitches    | dt    |    12.53    63.03    96.18 |    0.084    0.412 |    0.62% |    0.00%
60 + 2% 80 ms hitches    | stamp |    12.59    63.68    97.19 |    0.084    0.415 |    0.68% |   44.22%
30 +-35% jitter          | dt    |    12.32    29.34    44.09 |    0.082    0.199 |    0.00% |    0.00%
30 +-35% jitter          | stamp |    12.31    29.22    44.36 |    0.082    0.199 |    0.00% |   87.10%
24 + 5% 120 ms hitches   | dt    |    29.00   110.93   165.70 |    0.193    0.739 |    8.86% |    0.00%
24 + 5% 120 ms hitches   | stamp |    29.20   111.93   166.48 |    0.195    0.749 |    8.77% |   87.55%
```

## Reading

1. **Accuracy is the same.** Hold and distance errors match to within
   sampling noise in every profile, steady or jittered. The error is bounded
   by the frames around the press and the release. Both clocks are bounded by
   the same frames. They are just mirror images of each other.
2. **Steady frame rate is not a problem.** At 24 fps a perfectly aimed press
   lands within 0.22 units (p95) of the target, against a Perfect radius of
   0.6. No Perfect is lost from 24 to 120 fps.
3. **Hitches are the only real risk**, and they hurt both clocks equally.
   The test was a device at 24 fps with a 120 ms hitch on 5% of frames. On
   that device about 9% of perfectly aimed presses miss Perfect with either
   clock. Timestamps cannot fix this, because the input event itself arrives
   late. The fix is to avoid hitches. RC1 keeps decoration streaming bounded
   for exactly this reason (see the decor lifecycle numbers in
   `1.0-FINALIZATION.md`).
4. **The dt clock matches what the player sees.** The jump always uses the
   exact charge shown on the last frame drawn. With timestamps, 44–88% of
   jumps on uneven frame pacing would launch a slightly different distance
   than the meter showed.
5. **Ranked replay parity is unaffected.** Ranked already uses timestamps,
   and the server replays exactly the stored `[press_ms, release_ms]` pairs
   (`ranked_replay.gd`). Nothing in this study touches that path. A Ranked
   run and a Classic run with the same physical input differ by at most the
   one-frame mirror described above.
6. **Switching would break deterministic verification.** The Endless soak,
   the decor lifecycle run, the six-cat integration test and the gameplay
   fingerprint drive `Game._process(STEP)` with synthetic deltas. A
   wall-clock charge would make all of them depend on host timing.

## Existing guards

* `tests/unit/test_frame_rate.gd` checks charge, distance and landing result
  at 24–144 fps, within one frame of quantisation.
* `tests/ranked_integration.gd` (the "Ranked replay parity" suite in
  `tools/run_tests.sh`) checks that the Ranked timestamps replay to the same
  score on the reference verifier.

## If you still want a change

The only change that would pay off is reducing hitches, not changing the
clock. If you ever want Classic to use the Ranked clock, so that both read
input the same way, the switch is about 10 lines in `game.gd`. It would also
need a deterministic clock seam for the test harnesses. It is not done in
RC1, because the brief asks for proven benefit before any change, and none
was measured.
