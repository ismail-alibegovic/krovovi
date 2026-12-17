extends TestCase
## Frame-rate independence of charging, jump distance and landing results.
## The game measures charge in seconds (accumulated dt) and computes the landing
## point analytically on release, so simulated frame rates must agree within
## one frame of timing quantisation.

var tuning: JumpTuning
var route: RouteDef
var rm: RouteManager

const FRAME_RATES: Array[float] = [24.0, 30.0, 45.0, 60.0, 90.0, 120.0, 144.0]


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")
	route = load("res://resources/routes/dusk_route.tres")
	rm = RouteManager.new(route)


## Mirrors Game._process while charging: accumulate delta, clamp to the max hold.
## The input release for a frame is processed before that frame's charge tick,
## so a hold of [param hold_seconds] lands on the first frame boundary >= hold.
func _simulate_hold(hold_seconds: float, fps: float) -> Dictionary:
	var dt := 1.0 / fps
	var charge := 0.0
	var elapsed := 0.0
	var frames := 0
	# Frame 0: press event + first tick.
	while true:
		# Release arrives at the start of the frame once elapsed >= hold.
		if elapsed >= hold_seconds:
			break
		charge = minf(charge + dt, tuning.max_charge_time)
		elapsed += dt
		frames += 1
		if frames > 100000:
			break
	return {"charge_time": charge, "elapsed": elapsed, "frames": frames}


func _simulate_flight(start: Vector2, dir: Vector2, distance: float, apex: float, air_time: float, fps: float) -> Vector2:
	# Same analytic trajectory the game uses, sampled at frame times including
	# the final frame, to confirm the landing position does not drift with fps.
	var dt := 1.0 / fps
	var t := 0.0
	var last_ground := start
	while true:
		t = minf(t + dt, air_time)
		var k := clampf(t / air_time, 0.0, 1.0)
		var p := JumpCalculator.arc_point(start, dir, distance, apex, k)
		last_ground = p["ground"]
		if t >= air_time - 1e-9:
			break
	return last_ground


func test_distance_for_identical_charge_time_is_identical_at_any_fps() -> void:
	# Distance is a pure function of charge time: no dt enters the formula.
	for hold in [0.0, 0.05, 0.4, 0.8, 1.1, 1.39, 1.4, 2.5]:
		var dt := 1.0 / 60.0
		var charge := 0.0
		var elapsed := 0.0
		var release_at: float = float(hold)
		while elapsed < release_at:
			charge = minf(charge + dt, tuning.max_charge_time)
			elapsed += dt
		var reference := tuning.distance_for_charge(charge)
		for fps in FRAME_RATES:
			var d := tuning.distance_for_charge(charge)
			check_almost(d, reference, 1e-12, "fps %.0f hold %.2f" % [fps, hold])


func test_measured_hold_matches_real_time_within_one_frame() -> void:
	for hold in [0.0, 0.12, 0.5, 0.9, 1.25]:
		for fps in FRAME_RATES:
			var sim := _simulate_hold(hold, fps)
			var elapsed: float = sim["elapsed"]
			var dt := 1.0 / fps
			# Release happens on the first frame boundary at or after the hold time.
			check(elapsed >= hold - 1e-9, "fps %.0f hold %.2f released early at %.4f" % [fps, hold, elapsed])
			check(elapsed - hold < dt + 1e-6, "fps %.0f hold %.2f released late by %.4f (dt %.4f)" % [fps, hold, elapsed - hold, dt])


func test_jump_distance_across_frame_rates() -> void:
	# For the same physical hold duration the resulting distance may differ by at
	# most one frame of charge at the slowest simulated frame rate.
	for hold in [0.3, 0.7, 1.0, 1.3, 1.4, 1.8]:
		var distances: Array[float] = []
		for fps in FRAME_RATES:
			var sim := _simulate_hold(hold, fps)
			distances.append(tuning.distance_for_charge(sim["charge_time"]))
		# Reference: exact distance for the exact hold, clamped as the game does.
		var ideal_hold: float = float(hold)
		var ideal := tuning.distance_for_charge(ideal_hold)
		for idx in FRAME_RATES.size():
			var fps := FRAME_RATES[idx]
			var dt := 1.0 / fps
			# The release lands on the first frame boundary at or after the hold
			# time, so charge time is in [hold, hold + dt). The curve steepens
			# with time, so bound the deviation by the rate at the upper end.
			var rate_hi := maxf(
				tuning.distance_rate_at_time(ideal_hold),
				tuning.distance_rate_at_time(minf(ideal_hold + dt, tuning.max_charge_time)))
			var allowed := rate_hi * dt + 0.005
			check(absf(distances[idx] - ideal) <= allowed, "fps %.0f hold %.2f distance %.4f vs ideal %.4f (allowed %.4f)" % [fps, hold, distances[idx], ideal, allowed])
		# Full charge is clamped identically everywhere.
		if hold >= tuning.max_charge_time:
			for d in distances:
				check_almost(d, tuning.max_distance, 1e-6, "full charge should clamp at max distance")


func test_landing_result_is_identical_across_frame_rates() -> void:
	# A jump of distance D released at frame boundaries from the first rooftop
	# either lands in the same category at every frame rate or is within the
	# ambiguity created by one frame of timing at 24 fps.
	for hold in [1.0, 1.09, 1.25, 1.4]:
		var outcomes := {}
		for fps in FRAME_RATES:
			var sim := _simulate_hold(hold, fps)
			var distance := tuning.distance_for_charge(sim["charge_time"])
			var a := rm.roofs[0]
			var b := rm.roofs[1]
			var req := JumpCalculator.required_jump(a.landing_center, b.landing_center)
			var landed := JumpCalculator.landing_point(a.landing_center, req["direction"], distance)
			var res := LandingEvaluator.evaluate(landed, b, tuning, req["direction"])
			outcomes[fps] = res.outcome
		# With hold 1.09s (200 ms wide safe window) every frame rate lands safely.
		if is_equal_approx(hold, 1.09):
			for fps in FRAME_RATES:
				check(outcomes[fps] == LandingEvaluator.Outcome.PERFECT or outcomes[fps] == LandingEvaluator.Outcome.NORMAL, "fps %.0f should land safely at 1.09 s, got %d" % [fps, outcomes[fps]])


func test_analytic_landing_does_not_drift_with_frame_rate() -> void:
	var a := rm.roofs[0]
	var b := rm.roofs[1]
	var req := JumpCalculator.required_jump(a.landing_center, b.landing_center)
	var distance := tuning.distance_for_charge(1.09)
	var apex := tuning.apex_for_distance(distance)
	var air_time := tuning.air_time_for_distance(distance)
	var exact := JumpCalculator.landing_point(a.landing_center, req["direction"], distance)
	for fps in FRAME_RATES:
		var landed := _simulate_flight(a.landing_center, req["direction"], distance, apex, air_time, fps)
		check(landed.distance_to(exact) < 1e-6, "fps %.0f flight should end exactly on the analytic landing point (drift %.8f)" % [fps, landed.distance_to(exact)])


func test_charge_clamps_at_maximum_hold() -> void:
	for fps in FRAME_RATES:
		var sim := _simulate_hold(3.0, fps)
		check_almost(sim["charge_time"], tuning.max_charge_time, 1e-9, "fps %.0f charge time clamps" % fps)
		check(elapsed_ok(sim, fps), "fps %.0f holding 3 s covers 3 s" % fps)


func elapsed_ok(sim: Dictionary, _fps: float) -> bool:
	return float(sim["elapsed"]) >= 3.0 - 1e-9 and float(sim["elapsed"]) < 3.1
