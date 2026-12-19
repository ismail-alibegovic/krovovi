# Draw calls and render cost: RC2 investigation

**Status: measured and explained. Nothing in rendering changed for RC2.** The
brief allows no visual changes, and every reduction found so far changes
pixels, if only slightly. A batching proposal with a working prototype is at
the end of this document. **It waits for the owner's approval.**

## Summary

* **The independent analysis reproduces exactly.** Sarajevo Endless, first
  IDLE frame: **5,412** draw calls in RC1 and RC2, **1,506** in M5
  (`41e5173`). The reviewer reported 5,410 and 1,514.
* **The increase came in before RC1.** It arrived with the approved visual
  polish of PR #8, between M5 (`41e5173`) and `ceb5b29`, the last commit
  before RC1. Over that range Sarajevo Endless went from 1,506 to 6,106 draw
  calls. RC1 brought it down to 5,412. RC2 renders exactly what RC1 renders:
  every count below is identical for the two.
* **Correction.** The RC1 report compared RC1 with `ceb5b29` and called it
  "M5". That was wrong. M5 is `41e5173` (`main`, the merge of PR #7). It also
  concluded that the draw calls were "the same order as M5". Measured against
  the real M5, RC1 and RC2 draw **3.0–3.6 times as many**. Both statements are
  corrected in [1.0-FINALIZATION.md](1.0-FINALIZATION.md).
* **Where the draw calls come from.** About half come from the roof houses:
  21 `Rooftop` nodes in the world instead of 3, each 170–480 draw calls. The
  other half come from the new street ground's detail and ambient layers,
  about 2,400 (Sarajevo) to 3,000 (Paris). The cat and the backdrop became
  cheaper than in M5.
* **Why so many.** Godot 4.8's GL Compatibility canvas renderer merges only
  *consecutive commands of the same kind* into one draw call. Every
  `draw_colored_polygon`, `draw_polyline` and `draw_circle` is a draw call of
  its own. Alternating a rectangle and a polygon breaks the batch every time.
  The façades and the street are drawn as hundreds of small mixed commands.
* **What it costs.** On a software renderer the frame time is 1.3–2.0 times
  M5's. On an idle CPU, Mesa llvmpipe at 720×1280 takes 47–61 ms per frame
  for M5 and 77–112 ms for RC2. The browser test (SwiftShader) runs gameplay
  at 1.6–2.9 fps at native pixel ratios (5 fps at DPR 1). **There are no
  device numbers.** Whether this matters on a mid-range phone is the first
  thing to measure in internal device testing (see the checklist).

## Method

Two probe scenes, committed with RC2 and not part of `tools/run_tests.sh`:

```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 --fixed-fps 60 \
    res://tests/visual/draw_probe.tscn -- --city=sarajevo --mode=endless
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 --fixed-fps 60 \
    res://tests/visual/layer_probe.tscn -- --city=sarajevo --mode=endless
```

* `draw_probe` starts a run through `Main` the way the player does (seed
  4242) and measures two moments: IDLE before the first jump, and IDLE after
  four perfect jumps. For each it reports Godot's draw-call, primitive and
  object counters (median of 8 frames) and the mean wall-clock frame time
  over 30 frames.
* `layer_probe` hides one layer at a time on the same frame and reports how
  many draw calls disappear.
* Builds: M5 `41e5173`; `ceb5b29` (end of the PR #8 polish, before RC1); RC1
  `b3985be`; RC2 (this branch). For the older commits, the two scenes were
  copied into worktrees.
* The counts are deterministic: reruns give identical numbers. The frame
  times are noisy and only compare builds on the same machine. They are not
  device frame rates.

## Draw calls per city

Draw calls at IDLE before jump 1 / after 4 jumps (Godot counter, llvmpipe,
720×1280):

| Scene | M5 `41e5173` | `ceb5b29` (before RC1) | RC1 `b3985be` | RC2 | RC2 vs M5 |
|---|---|---|---|---|---|
| Sarajevo Classic | 2,442 / 2,904 | 6,275 / 6,742 | 6,212 / 6,105 | 6,212 / 6,105 | 2.5× / 2.1× |
| Sarajevo Endless | 1,506 / 1,889 | 6,106 / 7,858 | 5,412 / 6,736 | 5,412 / 6,736 | 3.6× / 3.6× |
| Istanbul Endless | 1,533 / 1,917 | 8,860 / 11,447 | 5,306 / 6,615 | 5,306 / 6,615 | 3.5× / 3.5× |
| Paris Endless | 1,506 / 1,890 | 7,542 / 9,809 | 4,733 / 5,808 | 4,733 / 5,808 | 3.1× / 3.1× |

Primitives at IDLE before jump 1 (M5 → RC2): Sarajevo Classic 67,450 →
87,041; Sarajevo Endless 40,380 → 73,825; Istanbul 43,783 → 104,327; Paris
42,853 → 66,352. Canvas objects: 6,500–9,900 in M5, 31,000–49,600 in RC2.

## Where the draw calls are

Draw calls that disappear when one layer is hidden (Endless, IDLE before
jump 1):

| Layer | Sarajevo M5 | Sarajevo RC2 | Istanbul M5 | Istanbul RC2 | Paris M5 | Paris RC2 |
|---|---|---|---|---|---|---|
| Roof houses (`Rooftop` nodes in the world) | 968 (3) | 2,838 (21) | 968 (3) | 2,334 (21) | 968 (3) | 1,516 (21) |
| Street ground: details | — | 1,429 | — | 1,628 | — | 1,588 |
| Street ground: ambient squares | — | 971 | — | 1,167 | — | 1,457 |
| Backdrop (sky, distant city) | 273 | 151 | 300 | 153 | 273 | 151 |
| Cat | 235 | 19 | 235 | 19 | 235 | 20 |
| HUD | 11 | 21 | 11 | 21 | 11 | 22 |
| **Frame total** | **1,506** | **5,412** | **1,533** | **5,306** | **1,506** | **4,733** |

* A single roof house costs about the same as in M5: 250–480 draw calls in
  Sarajevo (M5: 251–384), 266–339 in Istanbul and about 170 in Paris. Roofs
  off screen are culled (1–3 draw calls each). The roof increase comes from
  the approved composition: about three times as many houses are in view.
* The street ground did not exist in M5. Its two layers mix lines, polygons,
  rectangles and textured quads (discs, light pools), and that ordering
  defeats batching:
  * details: eave walkways, alley lanes, stone plinths, contact shadows,
    lamps, trees and street furniture;
  * ambient: the small squares between blocks, with parks, café terraces,
    market stalls, fountains and benches.
* The painted cat replaced a procedurally drawn one (235 → 19), and the
  backdrop got cheaper.

## Why the commands do not batch

Measured in a scratch project, Godot 4.8 stable, GL Compatibility, 100
commands of each kind on one `CanvasItem`:

| 100 × command | Draw calls |
|---|---|
| `draw_rect` (filled) | 1 |
| `draw_primitive` (3 or 4 points), `draw_line` (any width, AA or not) | 1 |
| `draw_set_transform` + `draw_rect` | 1 |
| `draw_colored_polygon` (4 or 6 points) | 100 |
| `draw_circle` | 100 |
| `draw_polyline` width 2 | 100 (300 with antialiasing) |
| `draw_rect` and `draw_colored_polygon` alternating | 200 |
| `draw_rect` and `draw_primitive` alternating | 200 |
| `draw_primitive` 4 points and 3 points alternating | 200 |

Only consecutive commands of the same type batch, and for primitives only
with the same point count. Polygons, polylines and circles never batch.

## Frame time (software renderer, for comparison only)

Mean wall-clock ms per frame, llvmpipe 720×1280, IDLE before jump 1 / after
4 jumps. Two runs:

* **Run A**, idle container: M5 and RC2 back to back.
* **Run B**, the first run with all four builds: other work was running at
  the same time, so read it as ±10 ms.

The draw counts were identical in both runs.

| Scene | M5 (A) | RC2 (A) | RC2 / M5 (A) | Run B: M5 / `ceb5b29` / RC1 / RC2 |
|---|---|---|---|---|
| Sarajevo Classic | 58 / 61 | 80 / 79 | 1.4× / 1.3× | 49 / 66 / 96 / 96 (start) |
| Sarajevo Endless | 47 / 52 | 77 / 86 | 1.6× / 1.6× | 40 / 76 / 96 / 92 (start) |
| Istanbul Endless | 52 / 56 | 86 / 112 | 1.7× / 2.0× | 42 / 83 / 105 / 108 (start) |
| Paris Endless | 49 / 53 | 79 / 92 | 1.6× / 1.7× | 43 / 111 / 96 / 98 (start) |

The browser test measures its own frame time per profile in the same
container (Chromium, SwiftShader). Median gameplay frames in the final runs:

| Profile | Native DPR | DPR 1 |
|---|---|---|
| iPhone 13 emulation | 614 ms (DPR 3) | 195 ms |
| Pixel 5 emulation | 556 ms (DPR 2.75) | 191 ms |
| Desktop 1280×800 | 350 ms (DPR 1) | 348 ms |

The desktop canvas is wider (design 2048×1280), so more of the city is in
view. See the RC2 section of 1.0-FINALIZATION.md.

The software renderer pays for every draw call on the CPU, so it exaggerates
their cost compared with a phone GPU driver. But a mid-range Android GL ES
driver also pays CPU time per draw call. Around 5,000–6,700 per frame is a
real risk at 60 fps. Only a device can say how much.

## What RC2 changes and what it does not

* **No rendering change.** The counts above are identical for RC1 and RC2.
  The charge fix, the probes and the tests do not touch drawing.
* The two probe scenes are committed, so the comparison can be repeated on
  any commit. The Web E2E reports the measured browser frame time for each
  profile.
* `1.0-FINALIZATION.md`: the "M5" label on `ceb5b29` and the statement that
  the draw calls are "the same order as M5" are corrected.

## Post-RC2 owner-approved batching follow-up

**A. Batch solid fills as primitives (approved and implemented in this branch).**
`draw_rect`, `draw_colored_polygon` and untextured `draw_polygon` now use
helpers that emit `CanvasItem.draw_primitive` quads/triangles:

* convex quads are emitted directly;
* triangles use three vertices;
* other polygons are split with `Geometry2D.triangulate_polygon`.

Lines, textures, outlines, draw order, landing geometry and input handling are
unchanged. This applies to rooftop fills and the city-ground detail fills in
Sarajevo, Istanbul and Paris. It is a rendering change: triangle-edge
rasterization is not bit-identical, so before/after captures were checked.

### Local before/after probe

Same Godot 4.8 build, Apple M6 / OpenGL Compatibility, 720×1280, seed 4242,
median draw calls over 8 frames and wall time over 30 frames. These are local
Mac measurements, **not iPhone/Android frame-rate measurements**.

| City / Endless | RC2 draws start → after 4 | Batched draws start → after 4 | RC2 ms start → after 4 | Batched ms start → after 4 |
|---|---:|---:|---:|---:|
| Sarajevo | 5,408 → 6,727 | 2,901 → 3,450 | 11.1 → 14.0 | 8.5 → 8.3 |
| Istanbul | 5,302 → 6,604 | 2,750 → 3,314 | 11.9 → 14.6 | 8.3 → 8.8 |
| Paris | 4,729 → 5,776 | 1,864 → 1,961 | 10.0 → 13.3 | 8.3 → 8.4 |

On these local probes that is **46–66% fewer draw calls** and **17–41% lower
measured frame time**. The visual probe compared deterministic start and
post-four-advance views for all three cities: maximum channel difference was
6/255, with no pixel above 8/255. Most changed pixels are antialiased polygon
edges. Side-by-side captures and exact commands are recorded in
[`evidence/rc2/batching-results.txt`](evidence/rc2/batching-results.txt) and
[`evidence/rc2/batching/`](evidence/rc2/batching/). These are local desktop
measurements. The batched build is installed and launched on the iPhone 15 Pro;
the captured screen was Classic at roof 3/12, so the reported Endless
post-landing hitch has not yet been rechecked on device. No device FPS or
thermal measurement is claimed.

**B. Cache each roof house as a texture** (bigger change). Draw the static
façade once into a texture when the roof spawns and draw that texture after
that. A roof then costs 1–3 draw calls instead of 170–480. The costs:

* texture memory, about 21 textures of up to 0.5–1 MB each;
* a one-off render per spawned roof;
* filtering and scaling must reproduce the approved look exactly.

This still needs its own design note and visual sign-off.

**C. Bake the static street details into meshes per streamed chunk**
(`ArrayMesh`, one or a few draw calls per chunk). The same trade-offs as B,
for the ground.

**Next step:** measure the installed batching build on the physical iPhone and
an Android device. Consider B or C only if those devices still show a problem.
