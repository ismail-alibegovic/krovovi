extends TestCase
## JumpCalculator: pure jump math on the ground plane and parabolic arc.


func test_required_jump_length_and_direction() -> void:
	var r := JumpCalculator.required_jump(Vector2(1, 2), Vector2(4, 6))
	check_almost(r["distance"], 5.0, 1e-5, "3-4-5 distance")
	check_almost(r["direction"].x, 0.6, 1e-5)
	check_almost(r["direction"].y, 0.8, 1e-5)


func test_required_jump_zero_length_is_safe() -> void:
	var r := JumpCalculator.required_jump(Vector2(2, 2), Vector2(2, 2))
	check_almost(r["distance"], 0.0, 1e-6)
	check_eq(r["direction"], Vector2.ZERO)


func test_landing_point_is_start_plus_distance() -> void:
	var p := JumpCalculator.landing_point(Vector2(1, 1), Vector2(0, 1), 4.5)
	check_almost(p.x, 1.0, 1e-6)
	check_almost(p.y, 5.5, 1e-6)


func test_arc_starts_and_ends_on_the_ground_plane() -> void:
	var a := JumpCalculator.arc_point(Vector2(2, 3), Vector2(1, 0), 6.0, 2.0, 0.0)
	var b := JumpCalculator.arc_point(Vector2(2, 3), Vector2(1, 0), 6.0, 2.0, 1.0)
	check_almost(a["z"], 0.0, 1e-6, "z at start")
	check_almost(b["z"], 0.0, 1e-6, "z at end")
	check(a["ground"].is_equal_approx(Vector2(2, 3)), "ground at start")
	check(b["ground"].is_equal_approx(Vector2(8, 3)), "ground at end")


func test_arc_apex_at_midpoint() -> void:
	var mid := JumpCalculator.arc_point(Vector2.ZERO, Vector2(0, 1), 5.0, 2.35, 0.5)
	check_almost(mid["z"], 2.35, 1e-6, "apex height")
	check_almost(mid["ground"].y, 2.5, 1e-6, "halfway along ground")
	var q := JumpCalculator.arc_point(Vector2.ZERO, Vector2(0, 1), 5.0, 2.35, 0.25)
	check_almost(q["z"], 0.75 * 2.35, 1e-6, "parabola at quarter time")


func test_arc_is_symmetric_and_clamps_progress() -> void:
	var p1 := JumpCalculator.arc_point(Vector2.ZERO, Vector2(1, 0), 5.0, 2.0, 0.3)
	var p2 := JumpCalculator.arc_point(Vector2.ZERO, Vector2(1, 0), 5.0, 2.0, 0.7)
	check_almost(p1["z"], p2["z"], 1e-6, "symmetric heights")
	check_almost(p1["ground"].x + p2["ground"].x, 5.0, 1e-6, "symmetric ground")
	var over := JumpCalculator.arc_point(Vector2.ZERO, Vector2(1, 0), 5.0, 2.0, 1.4)
	check_almost(over["ground"].x, 5.0, 1e-6, "progress clamps to 1")
	check_almost(over["z"], 0.0, 1e-6)


func test_vertical_speed_sign() -> void:
	check(JumpCalculator.vertical_speed(2.0, 0.5, 0.0) > 0.0, "rising at start")
	check_almost(JumpCalculator.vertical_speed(2.0, 0.5, 0.5), 0.0, 1e-6, "zero at apex")
	check(JumpCalculator.vertical_speed(2.0, 0.5, 1.0) < 0.0, "falling at end")
