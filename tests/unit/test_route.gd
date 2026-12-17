extends TestCase
## Handcrafted route: geometry, variety, fairness and completability.

var tuning: JumpTuning
var route: RouteDef
var rm: RouteManager


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")
	route = load("res://resources/routes/dusk_route.tres")
	rm = RouteManager.new(route)


func test_route_has_twelve_jumps() -> void:
	check(route != null, "route resource loads")
	check_eq(route.steps.size(), 13, "start roof + 12 jumps")
	check_eq(rm.roofs.size(), 13)
	check_eq(rm.jump_count(), 12)
	check_eq(route.jump_count(), 12)


func test_route_passes_tuning_validation() -> void:
	var warnings := rm.validate(tuning)
	check(warnings.is_empty(), "route should validate cleanly, got: %s" % ", ".join(warnings))


func test_at_least_six_distinct_rooftop_styles_and_many_designs() -> void:
	var styles := {}
	var ids := {}
	for roof in rm.roofs:
		styles[roof.def.style] = true
		ids[roof.def.id] = true
	check(styles.size() >= 6, "expected at least 6 distinct rooftop styles, got %d" % styles.size())
	check(ids.size() >= 6, "expected at least 6 distinct rooftop designs, got %d" % ids.size())


func test_varied_distances_and_directions() -> void:
	var dirs := {}
	var min_d := INF
	var max_d := 0.0
	for i in rm.jump_count():
		dirs[route.steps[i + 1].direction] = true
		var d := rm.center_distance(i)
		min_d = minf(min_d, d)
		max_d = maxf(max_d, d)
	check(dirs.size() >= 3, "expected at least 3 distinct jump directions, got %d" % dirs.size())
	check(max_d - min_d >= 2.0, "route should vary jump distance (min %.2f max %.2f)" % [min_d, max_d])


func test_steps_are_cardinal_and_positive_gap() -> void:
	for i in range(1, route.steps.size()):
		var s := route.steps[i]
		var a := route.steps[i - 1].rooftop
		var b := s.rooftop
		check(absi(s.direction.x) + absi(s.direction.y) == 1, "step %d direction cardinal" % i)
		check(s.gap > 0.0, "step %d gap positive" % i)
		# Ground centre separation equals half widths + gap + half widths.
		var expected := a.half_extent(s.direction) + s.gap + b.half_extent(s.direction)
		var actual := rm.roofs[i].center.distance_to(rm.roofs[i - 1].center)
		check_almost(actual, expected, 1e-4, "step %d centre spacing" % i)


func test_consecutive_rooftops_do_not_overlap() -> void:
	for i in range(1, rm.roofs.size()):
		var prev_rect := Rect2(rm.roofs[i - 1].center + rm.roofs[i - 1].def.top_rect_local().position, rm.roofs[i - 1].def.top_rect_local().size)
		var cur_rect := Rect2(rm.roofs[i].center + rm.roofs[i].def.top_rect_local().position, rm.roofs[i].def.top_rect_local().size)
		check(not prev_rect.intersects(cur_rect), "roofs %d and %d must not overlap" % [i - 1, i])


func test_every_jump_can_be_perfected_from_the_previous_centre() -> void:
	for i in rm.jump_count():
		var a := rm.roofs[i]
		var b := rm.roofs[i + 1]
		var req := JumpCalculator.required_jump(a.landing_center, b.landing_center)
		var d: float = req["distance"]
		check(d + tuning.perfect_radius <= tuning.max_distance, "jump %d reachable" % (i + 1))
		var t := tuning.charge_time_for_distance(d)
		check(t <= tuning.max_charge_time, "jump %d hold time %.3f within limit" % [i + 1, t])
		check(t >= 0.2, "jump %d is not a trivial tap (%.3fs)" % [i + 1, t])
		var landed := JumpCalculator.landing_point(a.landing_center, req["direction"], tuning.distance_for_charge(t))
		var res := LandingEvaluator.evaluate(landed, b, tuning, req["direction"])
		check_eq(res.outcome, LandingEvaluator.Outcome.PERFECT, "jump %d at required hold should be perfect" % (i + 1))
		var window := tuning.time_window_for_radius(d, tuning.perfect_radius)
		check(window.y - window.x >= 0.14, "jump %d perfect window %.3fs should be at least 140 ms" % [i + 1, window.y - window.x])


func test_route_is_completable_after_landing_near_the_arrival_edge() -> void:
	# After any safe landing (even right at the near edge) the next rooftop's
	# centre must still be reachable with a normal charge.
	for i in range(1, rm.jump_count()):
		var prev := rm.roofs[i]
		var prev_step := route.steps[i]
		var arrival_dir := Vector2(prev_step.direction)
		var safe_back := prev.landing_half_extent(prev_step.direction) - tuning.edge_safe - 0.03
		var pos := prev.landing_center - arrival_dir * safe_back
		var arrival := LandingEvaluator.evaluate(pos, prev, tuning, arrival_dir)
		check(arrival.is_success(), "worst-case landing on jump %d should still be safe (%s)" % [i, str(arrival.outcome)])
		var next := rm.roofs[i + 1]
		var req := JumpCalculator.required_jump(pos, next.landing_center)
		var need: float = req["distance"]
		check(need <= tuning.max_distance - 0.05, "jump %d must stay reachable from a near-edge landing (needs %.2f, max %.2f)" % [i + 1, need, tuning.max_distance])
		var t := tuning.charge_time_for_distance(need)
		check(t < tuning.max_charge_time, "jump %d hold after edge landing stays under max" % (i + 1))


func test_first_three_jumps_are_the_most_forgiving() -> void:
	# Difficulty proxy: width of the landable window (along the jump axis) and
	# the perfect timing window. The tutorial jumps should be the easiest.
	var windows: Array[float] = []
	for i in rm.jump_count():
		var step := route.steps[i + 1]
		var target := rm.roofs[i + 1]
		var half := target.landing_half_extent(step.direction) - tuning.edge_safe
		windows.append(half * 2.0)
	check(windows[0] > windows[4], "jump 1 should be more forgiving than jump 5")
	check(windows[0] > windows[7], "jump 1 should be more forgiving than jump 8")
	check(windows[0] >= 4.0, "first landing window is wide (%.2f units)" % windows[0])
	check(windows[11] <= 2.5, "final tower landing is tight (%.2f units)" % windows[11])


func test_tap_is_always_too_short() -> void:
	# A rapid tap (minimum distance) must never reach the next rooftop's surface.
	for i in rm.jump_count():
		var a := rm.roofs[i]
		var b := rm.roofs[i + 1]
		var req := JumpCalculator.required_jump(a.landing_center, b.landing_center)
		var tap_landing := JumpCalculator.landing_point(a.landing_center, req["direction"], tuning.distance_for_charge(0.0))
		var res := LandingEvaluator.evaluate(tap_landing, b, tuning, req["direction"])
		check_eq(res.outcome, LandingEvaluator.Outcome.FALL, "tap on jump %d should fall short" % (i + 1))


func test_hold_past_max_overshoots() -> void:
	# Holding forever never helps: a full charge overshoots every centre target.
	for i in rm.jump_count():
		var a := rm.roofs[i]
		var b := rm.roofs[i + 1]
		var req := JumpCalculator.required_jump(a.landing_center, b.landing_center)
		var need: float = req["distance"]
		check(tuning.max_distance > need + tuning.perfect_radius + 0.5, "jump %d: max charge clearly overshoots" % (i + 1))


func test_bonus_route_reachable_and_has_varied_elevations() -> void:
	var bonus_route: RouteDef = load(RouteManager.BONUS_ROUTE_PATH)
	var bonus := RouteManager.new(bonus_route)
	check_eq(bonus.jump_count(), 6)
	var warnings := bonus.validate(tuning)
	check(warnings.is_empty(), str(warnings))
	var ascending := false
	var descending := false
	for i in bonus.jump_count():
		var a := bonus.roofs[i]
		var b := bonus.roofs[i + 1]
		var rise := b.elevation - a.elevation
		ascending = ascending or rise > 0.1
		descending = descending or rise < -0.1
		check(absf(rise) < tuning.apex_for_distance(bonus.center_distance(i)), "elevation within the jump arc")
		check(not Rect2(a.center + a.def.top_rect_local().position, a.def.top_rect_local().size).intersects(Rect2(b.center + b.def.top_rect_local().position, b.def.top_rect_local().size)), "roofs do not overlap")
	check(ascending and descending, "includes uphill and downhill jumps")
