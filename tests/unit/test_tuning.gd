extends TestCase
## JumpTuning: charge curve, inverse, arc ranges.

var tuning: JumpTuning


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")


func test_resource_loads_with_expected_defaults() -> void:
	check(tuning != null, "tuning resource should load")
	check_almost(tuning.max_charge_time, 1.4, 0.0001, "max charge time")
	check(tuning.min_distance > 0.0, "min distance positive")
	check(tuning.max_distance > tuning.min_distance, "max distance above min")
	check(tuning.charge_exponent > 1.0, "ease-in charge curve")
	check(tuning.perfect_radius > 0.0, "perfect radius positive")


func test_charge_ratio_clamps() -> void:
	check_almost(tuning.charge_ratio(-1.0), 0.0)
	check_almost(tuning.charge_ratio(0.0), 0.0)
	check_almost(tuning.charge_ratio(tuning.max_charge_time * 0.5), 0.5)
	check_almost(tuning.charge_ratio(tuning.max_charge_time), 1.0)
	check_almost(tuning.charge_ratio(tuning.max_charge_time + 5.0), 1.0)


func test_distance_endpoints() -> void:
	check_almost(tuning.distance_for_charge(0.0), tuning.min_distance, 1e-6, "zero hold = min distance")
	check_almost(tuning.distance_for_charge(-0.5), tuning.min_distance, 1e-6, "negative hold clamped")
	check_almost(tuning.distance_for_charge(tuning.max_charge_time), tuning.max_distance, 1e-6, "full hold = max distance")
	check_almost(tuning.distance_for_charge(tuning.max_charge_time * 3.0), tuning.max_distance, 1e-6, "overhold clamped")


func test_distance_is_strictly_increasing() -> void:
	var last := -1.0
	for i in 141:
		var d := tuning.distance_for_charge(i * 0.01)
		check(d > last or i == 0, "distance must increase at t=%.2f" % (i * 0.01))
		last = d


func test_curve_is_ease_in() -> void:
	# With exponent > 1 the first half of the charge covers less than half the range.
	var half := tuning.distance_for_charge(tuning.max_charge_time * 0.5)
	var linear_mid := (tuning.min_distance + tuning.max_distance) * 0.5
	check(half < linear_mid, "ease-in curve should be below linear at half charge")


func test_inverse_is_consistent() -> void:
	for i in 41:
		var d := tuning.min_distance + (tuning.max_distance - tuning.min_distance) * i / 40.0
		var t := tuning.charge_time_for_distance(d)
		check_almost(tuning.distance_for_charge(t), d, 0.0001, "inverse at d=%.3f" % d)
	check_almost(tuning.charge_time_for_distance(tuning.min_distance), 0.0, 1e-6)
	check(tuning.charge_time_for_distance(tuning.max_distance + 1.0) > tuning.max_charge_time, "unreachable distances need over-hold")


func test_apex_and_air_time_scale_with_distance() -> void:
	check_almost(tuning.apex_for_distance(tuning.min_distance), tuning.apex_min)
	check_almost(tuning.apex_for_distance(tuning.max_distance), tuning.apex_max)
	check_almost(tuning.air_time_for_distance(tuning.min_distance), tuning.air_time_min)
	check_almost(tuning.air_time_for_distance(tuning.max_distance), tuning.air_time_max)
	var mid_apex := tuning.apex_for_distance((tuning.min_distance + tuning.max_distance) * 0.5)
	check(mid_apex > tuning.apex_min and mid_apex < tuning.apex_max, "apex interpolates")


func test_time_windows_are_positive() -> void:
	for d in [3.0, 5.0, 6.8, 7.8]:
		var window := tuning.time_window_for_radius(d, tuning.perfect_radius)
		check(window.y > window.x, "perfect window at d=%.2f should have positive width" % d)
		var seconds := window.y - window.x
		check(seconds > 0.12 and seconds < 0.3, "perfect window at d=%.2f is %.3fs" % [d, seconds])
