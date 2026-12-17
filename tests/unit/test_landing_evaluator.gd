extends TestCase
## LandingEvaluator: perfect / normal / teeter / fall boundaries.

var tuning: JumpTuning
var wide: RooftopGeometry
var flat: RooftopGeometry
var tower: RooftopGeometry


func setup() -> void:
	tuning = load("res://resources/tuning/jump_tuning.tres")
	wide = RooftopGeometry.new(load("res://resources/rooftops/terracotta_wide.tres"), Vector2(10, 20), 0)
	flat = RooftopGeometry.new(load("res://resources/rooftops/flat_chimney.tres"), Vector2(0, 0), 0)
	tower = RooftopGeometry.new(load("res://resources/rooftops/old_tower.tres"), Vector2(0, 0), 0)


func _eval(point: Vector2, roof: RooftopGeometry, dir: Vector2 = Vector2(1, 0)) -> LandingEvaluator.LandingResult:
	return LandingEvaluator.evaluate(point, roof, tuning, dir)


func test_center_is_perfect() -> void:
	var r := _eval(wide.landing_center, wide)
	check_eq(r.outcome, LandingEvaluator.Outcome.PERFECT)
	check_almost(r.off_center, 0.0, 1e-6)


func test_perfect_boundary() -> void:
	var c := wide.landing_center
	check_eq(_eval(c + Vector2(tuning.perfect_radius - 0.001, 0), wide).outcome, LandingEvaluator.Outcome.PERFECT, "just inside radius")
	check_eq(_eval(c + Vector2(tuning.perfect_radius, 0), wide).outcome, LandingEvaluator.Outcome.PERFECT, "exactly on radius")
	check_eq(_eval(c + Vector2(tuning.perfect_radius + 0.001, 0), wide).outcome, LandingEvaluator.Outcome.NORMAL, "just outside radius")
	check_eq(_eval(c + Vector2(0, -(tuning.perfect_radius + 0.01)), wide).outcome, LandingEvaluator.Outcome.NORMAL, "outside radius on v axis")
	# Diagonal distance is circular, not square.
	var diag := Vector2(0.43, 0.43)
	check(diag.length() > tuning.perfect_radius, "diagonal sample is outside the circle")
	check_eq(_eval(c + diag, wide).outcome, LandingEvaluator.Outcome.NORMAL, "diagonal beyond radius is normal")


func test_normal_landing_region() -> void:
	var c := wide.landing_center
	# Wide roof spans +-2.6 in u and +-1.9 in v around its centre.
	check_eq(_eval(c + Vector2(2.3, 0), wide).outcome, LandingEvaluator.Outcome.NORMAL, "far but safe")
	check_eq(_eval(c + Vector2(0, 1.6), wide).outcome, LandingEvaluator.Outcome.NORMAL, "near v edge but safe")


func test_rim_inside_surface_teeters() -> void:
	var c := wide.landing_center
	check_eq(_eval(c + Vector2(2.6 - tuning.edge_safe + 0.01, 0), wide).outcome, LandingEvaluator.Outcome.TEETER, "inside rim band")
	check_eq(_eval(c + Vector2(0, -(1.9 - tuning.edge_safe + 0.01)), wide).outcome, LandingEvaluator.Outcome.TEETER, "inside rim band on v")


func test_rim_outside_surface_catches_edge_then_teeters() -> void:
	var c := wide.landing_center
	var just_out := c + Vector2(2.6 + tuning.teeter_band * 0.5, 0)
	var r := _eval(just_out, wide)
	check_eq(r.outcome, LandingEvaluator.Outcome.TEETER, "just beyond rim catches edge")
	check_almost(r.resolved_ground.x, wide.landing_rect.end.x, 1e-5, "resolved onto rim")
	check_almost(r.resolved_ground.y, c.y, 1e-5)
	check(not r.is_success(), "teeter is not a success")


func test_far_miss_falls() -> void:
	var c := wide.landing_center
	var short_miss := c + Vector2(-2.6 - tuning.teeter_band - 0.5, 0)
	var r_short := _eval(short_miss, wide, Vector2(1, 0))
	check_eq(r_short.outcome, LandingEvaluator.Outcome.FALL)
	check_eq(r_short.fall_kind, LandingEvaluator.FallKind.SHORT, "fall before the roof is SHORT")
	var long_miss := c + Vector2(2.6 + tuning.teeter_band + 0.5, 0)
	var r_long := _eval(long_miss, wide, Vector2(1, 0))
	check_eq(r_long.outcome, LandingEvaluator.Outcome.FALL)
	check_eq(r_long.fall_kind, LandingEvaluator.FallKind.OVERSHOOT, "fall beyond the roof is OVERSHOOT")


func test_lateral_miss_falls() -> void:
	var c := wide.landing_center
	var r := _eval(c + Vector2(0, 1.9 + 1.0), wide)
	check_eq(r.outcome, LandingEvaluator.Outcome.FALL, "miss off the side")


func test_decor_strip_is_not_landable() -> void:
	# flat_chimney keeps 0.8 units of its far (-u, -v) edges for the chimney.
	var rect := flat.landing_rect
	check_almost(rect.position.x, -1.0, 1e-5, "landing rect u start")
	check_almost(rect.position.y, -0.9, 1e-5, "landing rect v start")
	check_almost(rect.end.x, 1.8, 1e-5, "landing rect u end")
	check_almost(rect.end.y, 1.7, 1e-5, "landing rect v end")
	check_almost(flat.landing_center.x, 0.4, 1e-5, "landing centre u")
	check_almost(flat.landing_center.y, 0.4, 1e-5, "landing centre v")
	# A landing in the decorative strip (inside the visual roof, outside the landing rect).
	var decor_point := Vector2(-1.4, -1.3)
	check(flat.def.top_rect_local().has_point(decor_point), "sample is on the visual roof")
	check(not rect.has_point(decor_point), "sample is outside the landing rect")
	var r := _eval(decor_point, flat)
	check(r.outcome == LandingEvaluator.Outcome.TEETER or r.outcome == LandingEvaluator.Outcome.FALL, "decor strip is never a safe landing")
	# Landing centre of inset roofs is recognised as perfect.
	check_eq(_eval(flat.landing_center, flat).outcome, LandingEvaluator.Outcome.PERFECT, "inset roof centre is perfect")


func test_landing_rect_boundaries() -> void:
	var rect := tower.landing_rect
	# tower: 3.0 x 3.0 with 0.3 insets -> landing rect x in [-1.2, 1.5], y in [-1.2, 1.5]
	var inside := Vector2(rect.end.x - 0.001, rect.position.y + 0.001)
	var outside := Vector2(rect.end.x + 0.001, rect.position.y + 0.5)
	check_eq(_eval(inside, tower).outcome, LandingEvaluator.Outcome.TEETER, "corner inside rim teeters")
	check_eq(_eval(outside, tower).outcome, LandingEvaluator.Outcome.TEETER, "0.001 beyond rim catches edge")
	var far := Vector2(rect.end.x + tuning.teeter_band + 0.05, 0.15)
	check_eq(_eval(far, tower).outcome, LandingEvaluator.Outcome.FALL, "beyond teeter band falls")
	var far_short := Vector2(rect.position.x - tuning.teeter_band - 0.05, 0.15)
	check_eq(_eval(far_short, tower, Vector2(1, 0)).outcome, LandingEvaluator.Outcome.FALL)
	check_eq(_eval(far_short, tower, Vector2(1, 0)).fall_kind, LandingEvaluator.FallKind.SHORT)


func test_tuning_changes_are_respected() -> void:
	var custom: JumpTuning = tuning.duplicate()
	custom.perfect_radius = 0.1
	custom.edge_safe = 0.05
	var c := wide.landing_center
	check_eq(LandingEvaluator.evaluate(c + Vector2(0.2, 0), wide, custom).outcome, LandingEvaluator.Outcome.NORMAL, "smaller perfect radius")
	check_eq(LandingEvaluator.evaluate(c + Vector2(2.5, 0), wide, custom).outcome, LandingEvaluator.Outcome.NORMAL, "smaller edge band stays safe")
	custom.teeter_band = 0.0
	var r := LandingEvaluator.evaluate(c + Vector2(2.6 + 0.01, 0), wide, custom)
	check_eq(r.outcome, LandingEvaluator.Outcome.FALL, "zero teeter band falls immediately")


func test_every_route_landing_at_centre_is_perfect() -> void:
	var route: RouteDef = load("res://resources/routes/dusk_route.tres")
	var rm := RouteManager.new(route)
	for roof in rm.roofs:
		var r := LandingEvaluator.evaluate(roof.landing_center, roof, tuning)
		check_eq(r.outcome, LandingEvaluator.Outcome.PERFECT, "roof %d (%s) centre" % [roof.step_index, roof.def.id])


func test_failure_messages_follow_landing_geometry() -> void:
	var c := wide.landing_center
	check_eq(_eval(c - Vector2(4, 0), wide).failure_key(), "too_short")
	check_eq(_eval(c + Vector2(4, 0), wide).failure_key(), "too_far")
	check_eq(_eval(c + Vector2(0, 4), wide).failure_key(), "missed_edge")
	check_eq(_eval(c + Vector2(2.58, 0), wide).failure_key(), "missed_edge")
	check_eq(_eval(c + Vector2(4, 0), wide, Vector2.LEFT).failure_key(), "too_short")
	check_eq(_eval(c, wide).failure_key(), "")


func test_early_assist_is_only_inside_playable_roof_and_preserves_perfect_radius() -> void:
	var edge := wide.landing_rect.end.x
	var new_safe_point := Vector2(edge - tuning.edge_safe + 0.05, wide.landing_center.y)
	check_eq(_eval(new_safe_point, wide).outcome, LandingEvaluator.Outcome.TEETER)
	var assisted := LandingEvaluator.evaluate(new_safe_point, wide, tuning, Vector2.RIGHT, 0.14)
	check_eq(assisted.outcome, LandingEvaluator.Outcome.NORMAL)
	var outside := Vector2(edge + 0.03, wide.landing_center.y)
	check(not LandingEvaluator.evaluate(outside, wide, tuning, Vector2.RIGHT, 0.14).is_success(), "assist never accepts points outside the roof")
	var c := wide.landing_center
	var safe_but_not_perfect := c + Vector2(tuning.perfect_radius + 0.01, 0)
	check_eq(LandingEvaluator.evaluate(safe_but_not_perfect, wide, tuning, Vector2.RIGHT, 0.14).outcome, LandingEvaluator.Outcome.NORMAL)
