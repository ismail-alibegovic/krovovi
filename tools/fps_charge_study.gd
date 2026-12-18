extends SceneTree
## Isolated study for the 1.0-rc1 FPS check: how much does frame timing move the
## jump, comparing the charge clocks?
##
##   dt      (Classic, Endless, Daily, Bonus, Practice up to M5): the hold is the sum of
##           the _process deltas of the frames spent charging. The press frame
##           adds its own delta, the release frame adds nothing, so the hold is
##           S[R-1] - S[P-1] where S[k] is the start of frame k. Godot keeps
##           process time in step with physics, so one delta never exceeds
##           max_physics_steps_per_frame / physics_ticks_per_second (8/60 s by
##           default; measured 0.13-0.15 s with the jitter fix): a longer
##           frame loses the rest.
##   rc1     dt, plus a wall-clock twin (the press frame's delta, then the time
##           between charge ticks, S[R-1] - S[P]); once a delta reaches the cap
##           the hold is the larger of the two (game.gd _update_charge).
##   stamp   (Ranked): the hold is the difference of Time.get_ticks_msec() read
##           when the press and release events are handled, S[R] - S[P],
##           truncated to whole milliseconds as ranked_inputs stores them. The
##           meter would still be drawn from the frame clock.
##
## Godot hands input events to the game at the start of a frame, so neither
## clock sees the moment the finger moved: both are quantised by the frames
## around the press and the release. The study draws real presses at random
## moments in a simulated frame stream (steady, jittered and hitching), aims
## each one at the exact hold for a target distance and measures the error in
## hold, distance and Perfect landings. It also counts how often the launched
## distance differs from the charge the meter showed on the last drawn frame.
##
## Run: godot --headless --path . --script res://tools/fps_charge_study.gd
## Deterministic: fixed seed, no engine timing involved.

const SAMPLES := 40000
const CLOCKS := ["dt", "rc1", "stamp"]
const SEED := 20261218

## [name, nominal fps, relative jitter (uniform +-), hitch chance per frame, hitch ms]
const PROFILES := [
	["steady 120", 120.0, 0.0, 0.0, 0.0],
	["steady 60", 60.0, 0.0, 0.0, 0.0],
	["steady 30", 30.0, 0.0, 0.0, 0.0],
	["steady 24", 24.0, 0.0, 0.0, 0.0],
	["60 +-25% jitter", 60.0, 0.25, 0.0, 0.0],
	["60 + 2% 80 ms hitches", 60.0, 0.10, 0.02, 80.0],
	["30 +-35% jitter", 30.0, 0.35, 0.0, 0.0],
	["24 + 5% 120 ms hitches", 24.0, 0.20, 0.05, 120.0],
	["60 + 1% 250 ms hitches", 60.0, 0.10, 0.01, 250.0],
	["10 fps", 10.0, 0.10, 0.0, 0.0],
	["4 fps (Web E2E at DPR 3)", 4.0, 0.10, 0.0, 0.0],
]

var tuning: JumpTuning
var rng := RandomNumberGenerator.new()
## Longest process delta Godot reports (see header).
var delta_cap := 0.0


func _initialize() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")
	rng.seed = SEED
	delta_cap = float(Engine.max_physics_steps_per_frame) / float(Engine.physics_ticks_per_second)
	print("FPS_CHARGE_STUDY samples=%d seed=%d max_charge=%.2fs distance=%.1f..%.1f perfect_radius=%.2f delta_cap=%.4fs" % [
		SAMPLES, SEED, tuning.max_charge_time, tuning.min_distance, tuning.max_distance, tuning.perfect_radius, delta_cap])
	print("%-24s | %-5s | %8s %8s %8s | %8s %8s | %8s | %8s" % [
		"profile", "clock", "mean ms", "p95 ms", "max ms", "mean du", "p95 du", "perf lost", "meter!="])
	for profile in PROFILES:
		var result := _run(profile)
		for clock in CLOCKS:
			var r: Dictionary = result[clock]
			print("%-24s | %-5s | %8.2f %8.2f %8.2f | %8.3f %8.3f | %7.2f%% | %7.2f%%" % [
				profile[0], clock, r["mean_ms"], r["p95_ms"], r["max_ms"], r["mean_du"], r["p95_du"],
				r["perfect_lost"] * 100.0, r["meter_mismatch"] * 100.0])
	tuning = null
	quit(0)


## Frame start times covering [0, horizon] for one profile.
func _frames(profile: Array, horizon: float) -> PackedFloat64Array:
	var fps: float = profile[1]
	var jitter: float = profile[2]
	var hitch_chance: float = profile[3]
	var hitch_ms: float = profile[4]
	var starts := PackedFloat64Array()
	var t := -rng.randf() / fps
	starts.append(t)
	while t < horizon:
		var dt := (1.0 / fps) * (1.0 + rng.randf_range(-jitter, jitter))
		if hitch_chance > 0.0 and rng.randf() < hitch_chance:
			dt += hitch_ms / 1000.0
		t += dt
		starts.append(t)
	return starts


## Index of the first frame that starts at or after [param time].
func _frame_after(starts: PackedFloat64Array, time: float) -> int:
	var lo := 0
	var hi := starts.size() - 1
	while lo < hi:
		var mid := (lo + hi) / 2
		if starts[mid] >= time:
			hi = mid
		else:
			lo = mid + 1
	return lo


func _run(profile: Array) -> Dictionary:
	var errors := {"dt": [], "rc1": [], "stamp": []}
	var dist_errors := {"dt": [], "rc1": [], "stamp": []}
	var perfect_lost := {"dt": 0, "rc1": 0, "stamp": 0}
	var meter := {"dt": 0, "rc1": 0, "stamp": 0}
	for i in SAMPLES:
		# A target the player aims for exactly; the hold is what reaching it takes.
		var target := rng.randf_range(tuning.min_distance + 0.3, tuning.max_distance - 0.3)
		var hold := tuning.charge_time_for_distance(target)
		var press := rng.randf_range(0.6, 0.9)
		var release := press + hold
		var starts := _frames(profile, release + 0.5)
		var p := _frame_after(starts, press)
		var r := _frame_after(starts, release)
		if r <= p:
			r = p + 1
		var summed := 0.0
		var long_frame := false
		for k in range(p, r):
			var frame_delta := minf(starts[k] - starts[k - 1], delta_cap)
			summed += frame_delta
			long_frame = long_frame or frame_delta >= delta_cap * 0.9
		var wall := minf(starts[p] - starts[p - 1], delta_cap) + starts[r - 1] - starts[p]
		var rc1 := maxf(summed, wall) if long_frame else summed
		var held := {
			"dt": minf(summed, tuning.max_charge_time),
			"rc1": minf(rc1, tuning.max_charge_time),
			"stamp": minf((floorf(starts[r] * 1000.0) - floorf(starts[p] * 1000.0)) / 1000.0, tuning.max_charge_time),
		}
		for clock in CLOCKS:
			var h: float = held[clock]
			# What the charge meter showed on the last frame drawn before launch.
			var shown := minf(rc1 if clock == "rc1" else summed, tuning.max_charge_time)
			var err := h - hold
			errors[clock].append(absf(err) * 1000.0)
			var d := tuning.distance_for_charge(h)
			var de := absf(d - target)
			dist_errors[clock].append(de)
			if de > tuning.perfect_radius:
				perfect_lost[clock] += 1
			if absf(tuning.distance_for_charge(shown) - d) > 0.01:
				meter[clock] += 1
	var out := {}
	for clock in CLOCKS:
		var e: Array = errors[clock]
		var de: Array = dist_errors[clock]
		e.sort()
		de.sort()
		out[clock] = {
			"mean_ms": _mean(e), "p95_ms": e[int(e.size() * 0.95)], "max_ms": e.back(),
			"mean_du": _mean(de), "p95_du": de[int(de.size() * 0.95)],
			"perfect_lost": float(perfect_lost[clock]) / SAMPLES,
			"meter_mismatch": float(meter[clock]) / SAMPLES,
		}
	return out


func _mean(values: Array) -> float:
	var total := 0.0
	for v in values:
		total += float(v)
	return total / maxf(values.size(), 1.0)
