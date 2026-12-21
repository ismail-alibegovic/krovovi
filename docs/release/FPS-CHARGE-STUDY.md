# FPS and charge timing: isolated study (1.0.0-rc1, completed in RC2)

> **RC2 update.** The independent analysis of RC1 found one case the RC1 clock
> missed: a stall that ends right before the release. RC2 fixes that case and
> adds deterministic tests. See [RC2](#rc2-a-stall-right-before-the-release)
> below. The RC1 text that follows is unchanged except for this note. The
> clock code moved from `game.gd` into `scripts/gameplay/charge_timer.gd`
> (`ChargeTimer`), with the same arithmetic.

**Outcome: one narrow fix, in its own commit.** Frames under 133 ms play
exactly as before. Above that, frames had been cutting time out of the
charge. For example, a 250 ms hitch while holding took about 200 ms off the
hold, enough to turn a Perfect into *Too short*. RC1 fills in the missing time
from the wall clock. Ranked, the tuning, the range and the charge meter are
unchanged.

RC1 brief, section 10, requires proof of unchanged feel, range, balance and
Ranked parity before any change. The evidence follows. If you would rather
keep the M5 clock, revert the single commit *"Charge clock keeps the time held
through long frames"*.

## RC2: a stall right before the release

**The gap.** RC1 only tops the hold up from the wall clock in a charge
*update* (`_update_charge`, once per frame). The release is handled at the
start of the next frame, before that frame's update. A stall that ends right
before the release was therefore never seen by any update. The reviewer
measured a 250.3 ms stall between the last update and the release. The hold
counted only the previous frame's 33.3 ms and lost the rest, about 217 ms
(*Too short* instead of Perfect).

**The fix** (`ChargeTimer.release()`, commit `211e2cb`). On release, the timer
reads the wall-clock gap since the last charge update. If the gap is longer
than 2.5 normal frames, it replaces the press frame's stand-in delta with the
real gap:

    normal = max(min(first delta, last delta), 1/240 s)
    gap ≥ 2.5 × normal  and  gap > first delta
        →  hold = base − first delta + gap        (still clamped to max)

The rule follows from how the plain hold is built:

* **No double counting.** The plain sum `S[R-1] − S[P-1]` contains the press
  frame's delta as a stand-in for the last frame of the hold, the one the
  release interrupts. The fix swaps that stand-in for the measured gap
  instead of adding the gap on top. A stall in the middle of the hold is
  still handled by the RC1 twin. A stall before the release is handled here.
  Both can happen in one hold (tested).
* **No change at normal frame rates.** 2.5 normal frames is above ordinary
  jitter and one dropped frame: 60 ± 2 ms patterns, a dropped frame at 60 or
  30 fps, and 120 Hz all give zero corrections (unit tests and model). Below
  the threshold the hold is the RC1 hold to the last bit.
* **Unchanged:** Ranked (its timestamps overwrite the hold; the server replays
  them), physics, jump parameters, route geometry, scoring, the meter during
  the hold, and every `--fixed-fps` harness (`ChargeTimer.use_wall_clock =
  false` in the visual and autopilot harnesses, so the fingerprint stays
  byte-identical).
* **The meter.** No frame is drawn during a stall, so the last meter frame
  shows the charge from before it. The jump uses the time actually held. RC1
  did the opposite and dropped the stall: that was the bug.
* **Very slow hosts.** Deltas are capped at 133 ms, so "normal" cannot exceed
  133 ms. When every frame takes longer than 333 ms (under 3 fps), every
  release therefore qualifies, and the hold becomes the press-to-release time
  on the wall clock. The software-WebGL desktop E2E shows this at about
  2.9 fps (348 ms frames): the game held 0.702 s, and the page handled the
  key press and release 0.704 s apart (0.222 s added at release). At 4 fps
  (250 ms frames) the rule does not trigger; see the model's 4 fps row.

**Evidence.**

1. Model (`tools/fps_charge_study.gd`, new `rc2` clock and two new profiles,
   40,000 presses each):

   ```
   profile                          | clock |  mean ms   p95 ms   max ms |  mean du   p95 du | perf lost |  meter!=
   60 + 250 ms stall, then release  | rc1   |   228.77   261.10   267.19 |    1.499    1.884 |   89.81% |    0.00%
   60 + 250 ms stall, then release  | rc2   |    12.76    48.97   132.98 |    0.077    0.238 |    0.59% |   89.22%
   30 + 120 ms stall, then release  | rc1   |   116.97   142.74   154.29 |    0.770    1.004 |   88.94% |    0.00%
   30 + 120 ms stall, then release  | rc2   |    16.33    31.44    51.05 |    0.108    0.217 |    0.00% |   96.99%
   ```

   At steady 24–120 fps, with ±25% and ±35% jitter, at 10 fps and at 4 fps,
   rc2 equals rc1 digit for digit. With random 80 ms, 120 ms and 250 ms
   hitches it is within noise of rc1 (lost Perfects 0.70 vs 0.67%, 6.67 vs
   6.51%, 11.77 vs 11.71%). There the hitch only sometimes falls right
   before the release, and then rc2 counts it. "meter !=" is the share of
   jumps whose hold differs from the last meter frame drawn. That is
   expected after a stall (see above).

2. Deterministic, controlled clock: `tests/charge_timing.tscn`, 216 checks.
   It drives the real `Game` and `InputController`, with a
   `ChargeTimer.ManualClock` injected and every frame driven by the test.
   It covers:
   * normal charging at 30/60/120 fps;
   * stalls of 100 and 250 ms in the middle of a hold;
   * the reviewer's case: the launch hold equals the press-to-release
     handler time, 0.266967 s, and nothing is counted twice when the release
     frame's update follows;
   * a dropped frame, which is not a stall;
   * several stalls in one hold;
   * the maximum charge, including a stall before the release;
   * focus loss, a cancelled touch and a second finger;
   * pause and resume;
   * the meter and the cat showing the hold, and the launch using it.

   Unit tests: `tests/unit/test_charge_timer.gd` (11 tests).

3. Real engine loop, real key events, no `--fixed-fps`:
   `tests/charge_realtime.tscn`. Stalls are made with `OS.delay_msec` at the
   right moment of the frame. Game hold vs the time between the press and
   release handlers:

   | Scenario | Game hold vs handlers (ms) | Added at release (ms) | RC1 code (mutation run) |
   |---|---|---|---|
   | Steady 60 fps | 666.8 vs 666.6 | 0 | same |
   | 250 ms stall mid-hold | 884.0 vs 884.1 | 0 | same (RC1 twin) |
   | 250 ms stall right before release | 283.9 vs 283.9 | 233.9 | −233.7 short |
   | 120 ms stall right before release | 520.7 vs 520.7 | 104.0 | −103.6 short |
   | Both kinds in one hold | 951.3 vs 951.4 | 183.9 | −183.9 short |

   The values are from the final `tools/run_tests.sh` run. Real-time runs
   vary by a few tenths of a millisecond. "RC1 code" is a separate mutation
   run with `release()` disabled. The three release-stall scenarios then
   fail, as do `charge_timing` and the unit tests, so the tests do detect the
   bug.

4. `tests/charge_clock.tscn` (real wall clock) gained the reviewer's
   scenario: 16 checks. The Sarajevo gameplay fingerprint is byte-identical
   to RC1, and Ranked replay parity is 787 / 0.

## What the game measured until M5

| Mode | How the hold is measured | Code |
|---|---|---|
| Classic, Endless, Daily, Bonus, Practice | Sum of `_process(delta)` while charging, clamped to `max_charge_time` | `game.gd` `_update_charge` |
| Ranked | `Time.get_ticks_msec()` read when the press and the release are handled; the pair is also stored in `ranked_inputs` for the server replay | `game.gd` `_on_pressed` / `_on_released` |

Godot passes input to the game at the start of a frame. Neither clock can see
the moment the finger moved (Godot 4 gives input events no timestamp), so
both are off by up to one frame at each end:

* dt clock: hold = `S[R-1] - S[P-1]`. The press frame adds its own delta and
  the release frame adds nothing.
* timestamp clock: hold = `S[R] - S[P]`.

Here `S[k]` is the start of frame k, P is the frame that handles the press
and R is the frame that handles the release.

**The hidden cap.** Godot keeps process time in step with physics. One
`delta` therefore never exceeds `max_physics_steps_per_frame /
physics_ticks_per_second` = 8/60 s = 133 ms. A 280 ms frame reports a delta
of 0.13–0.15 s (measured with a probe script). Until M5, any frame longer
than that silently dropped the rest of its time from the charge. This was
also the real cause of the Phase 5 Web E2E *Too short* landings at about
3.5 fps. Those failures were not frame counting.

## The RC1 clock

`game.gd` `_update_charge` keeps the plain sum of deltas, exactly as before.
Next to it runs a wall-clock twin: the press frame's delta, then the
`Time.get_ticks_usec()` interval between charge ticks. The rule:

* The twin is consulted only once a delta reaches 90% of the cap.
* From then on, the hold is the larger of the two values.
* The hold is still clamped to `max_charge_time`.

Taking the larger of two totals means a stall is never counted twice, wherever
it falls in the frame. When the stall falls also makes no difference.

Consequences:

* Frames under 133 ms, and every `--fixed-fps` run, give exactly the plain
  sum. Same arithmetic, same floating-point result. This covers every test
  harness and the gameplay fingerprint.
* Ranked still overwrites the hold on release with its timestamps, and the
  server replays the stored pairs. That path is unchanged.
* The meter shows `_hold`, and the jump launches with `_hold`, so the
  launched distance always matches the meter. After a stall the meter jumps
  ahead by the time actually held.
* Pause and focus loss abort the charge (`_abort_charge`, `InputController`),
  so the time spent in the background never reaches the twin.

## Evidence

### 1. Model: `tools/fps_charge_study.gd`

This is a deterministic Monte Carlo: 40,000 presses per profile, seed
20261218, run on the shipped `jump_tuning.tres`, with the delta cap modelled.
Each press aims at the exact hold for a random target. The metrics are:

* hold error (ms) and distance error (ground units);
* "perf lost": the share of perfectly aimed presses that timing alone pushes
  out of the Perfect radius (0.6);
* "meter !=": the share of jumps that launch a different distance from the
  charge the meter showed on the last frame drawn.

```
godot --headless --path . --script res://tools/fps_charge_study.gd
```

```
profile                  | clock |  mean ms   p95 ms   max ms |  mean du   p95 du | perf lost |  meter!=
steady 120               | dt    |     2.78     6.46     8.30 |    0.019    0.044 |    0.00% |    0.00%
steady 120               | rc1   |     2.78     6.46     8.30 |    0.019    0.044 |    0.00% |    0.00%
steady 120               | stamp |     2.79     6.49     8.92 |    0.019    0.044 |    0.00% |    0.00%
steady 60                | dt    |     5.54    12.93    16.62 |    0.037    0.087 |    0.00% |    0.00%
steady 60                | rc1   |     5.54    12.93    16.62 |    0.037    0.087 |    0.00% |    0.00%
steady 60                | stamp |     5.55    12.94    17.09 |    0.037    0.087 |    0.00% |    0.00%
steady 30                | dt    |    11.09    25.82    33.22 |    0.074    0.175 |    0.00% |    0.00%
steady 30                | rc1   |    11.09    25.82    33.22 |    0.074    0.175 |    0.00% |    0.00%
steady 30                | stamp |    11.09    25.84    33.74 |    0.074    0.176 |    0.00% |    0.00%
steady 24                | dt    |    13.96    32.36    41.57 |    0.093    0.220 |    0.00% |    0.00%
steady 24                | rc1   |    13.96    32.36    41.57 |    0.093    0.220 |    0.00% |    0.00%
steady 24                | stamp |    13.96    32.38    42.14 |    0.093    0.221 |    0.00% |    0.00%
60 +-25% jitter          | dt    |     5.85    13.76    20.28 |    0.039    0.093 |    0.00% |    0.00%
60 +-25% jitter          | rc1   |     5.85    13.76    20.28 |    0.039    0.093 |    0.00% |    0.00%
60 +-25% jitter          | stamp |     5.84    13.81    21.13 |    0.039    0.094 |    0.00% |   66.20%
60 + 2% 80 ms hitches    | dt    |    12.55    63.36    96.07 |    0.084    0.414 |    0.67% |    0.00%
60 + 2% 80 ms hitches    | rc1   |    12.55    63.36    96.07 |    0.084    0.414 |    0.67% |    0.00%
60 + 2% 80 ms hitches    | stamp |    12.59    63.01    95.84 |    0.084    0.415 |    0.71% |   44.48%
30 +-35% jitter          | dt    |    12.31    29.30    43.66 |    0.082    0.198 |    0.00% |    0.00%
30 +-35% jitter          | rc1   |    12.31    29.30    43.66 |    0.082    0.198 |    0.00% |    0.00%
30 +-35% jitter          | stamp |    12.30    29.21    44.10 |    0.082    0.199 |    0.00% |   86.60%
24 + 5% 120 ms hitches   | dt    |    36.92   110.35   270.31 |    0.250    0.750 |    9.30% |    0.00%
24 + 5% 120 ms hitches   | rc1   |    26.95    98.86   194.02 |    0.180    0.657 |    6.51% |    0.00%
24 + 5% 120 ms hitches   | stamp |    29.31   111.74   164.54 |    0.196    0.746 |    8.91% |   93.31%
60 + 1% 250 ms hitches   | dt    |    60.59   229.63   559.84 |    0.415    1.536 |   32.49% |    0.00%
60 + 1% 250 ms hitches   | rc1   |    28.31   151.23   392.57 |    0.188    1.006 |   11.71% |    0.00%
60 + 1% 250 ms hitches   | stamp |    34.90   199.07   265.98 |    0.233    1.315 |   15.39% |   61.36%
10 fps                   | dt    |    33.61    78.13   107.78 |    0.225    0.531 |    1.99% |    0.00%
10 fps                   | rc1   |    33.61    78.13   107.78 |    0.225    0.531 |    1.99% |    0.00%
10 fps                   | stamp |    33.62    78.19   108.80 |    0.225    0.531 |    1.92% |   84.86%
4 fps (Web E2E at DPR 3) | dt    |   355.81   634.34   772.61 |    2.371    4.514 |   88.42% |    0.00%
4 fps (Web E2E at DPR 3) | rc1   |   122.03   281.62   405.57 |    0.805    1.867 |   57.44% |    0.00%
4 fps (Web E2E at DPR 3) | stamp |    80.93   189.30   268.37 |    0.540    1.294 |   38.68% |  100.00%
```

How to read this table:

* **Under the cap, rc1 equals dt to the last digit.** That holds from 10 to
  120 fps, with jitter, and with hitches up to 80 ms. Feel, range and balance
  are unchanged wherever a device keeps its frames under 133 ms.
* **Long frames:** rc1 roughly halves the error and the lost Perfects
  compared with the M5 clock. It beats the timestamp clock on hitches. At
  4 fps a single frame is 250 ms, and no clock can hide that.
* **The timestamp clock is not the answer.** It is no more accurate under the
  cap, and it would make 44–100% of jumps launch something other than what
  the meter showed. Its error is not smaller, only mirrored: one frame at each
  end.

### 2. Real engine: `tests/visual/charge_hitch_probe.tscn`

This probe runs the real Game on the real frame loop, without
`--fixed-fps`. It holds Space for 900 ms of wall time and injects long
frames. 6 holds per scenario.

```
godot --headless --max-fps 60 --path . res://tests/visual/charge_hitch_probe.tscn
```

| Scenario | M5 clock: game hold − key hold (median, range) | RC1 clock (median, range) |
|---|---|---|
| 60 fps steady | +31.6 ms (−0.0 … +40.0)* | +0.4 ms (−0.4 … +23.5)* |
| 60 fps + 250 ms hitch every 15 frames | **−206.8 ms** (−211.0 … −200.0) | −0.1 ms (−0.2 … +0.0) |
| 60 fps + 120 ms hitch every 10 frames | −8.2 ms (−8.3 … +0.1) | −0.1 ms (−0.2 … −0.0) |
| ≈6 fps (160 ms every frame) | **−158.3 ms** (−166.6 … −154.7) | −12.0 ms (−18.4 … −10.7) |

Both runs were made back to back on an idle CPU (M5 means `game.gd` at
`9afa73e`).

\* The steady case runs identical code with both clocks. Repeated runs move
its median between +0 and +31 ms *with either clock*, so the spread comes from
the probe's own key timing (up to two frames at 60 fps), not from the game.

### 3. Determinism and parity

* New suite `tests/charge_clock.tscn` (in `tools/run_tests.sh`). It checks
  four things. Frames under the cap give exactly the plain delta sum, even
  when every frame takes 3× its delta of wall time. A capped frame keeps the
  300 ms actually held without counting it twice. The hold then continues in
  deltas. The hold still clamps at `max_charge_time`.
* All existing suites give the same counts as before the change, including
  the Ranked replay parity suite (787 / 0), Endless (1691 / 0) and the six-cat
  trace fingerprint. The Sarajevo gameplay fingerprint is identical. See
  `1.0-FINALIZATION.md`, RC1 section.
* `tests/unit/test_frame_rate.gd` (24–144 fps) still passes unchanged.

## What remains

The only real remedy for long frames is not to have them. RC1 keeps
decoration streaming bounded with this in mind: no pops, ambient props ≤ 166
at peak, about 2100 tiles. This must still be measured on the physical
low-end phones in the release checklist. The Web E2E profiles at DPR 3 in
software WebGL (about 3.5 fps) are still below what any clock can rescue.
