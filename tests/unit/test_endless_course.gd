extends TestCase

const TUNING := preload("res://resources/tuning/jump_tuning.tres")


func test_seed_replays_and_varies() -> void:
	var a := EndlessCourse.new(736)
	var b := EndlessCourse.new(736)
	var c := EndlessCourse.new(737)
	var x := a.first()
	var y := b.first()
	var z := c.first()
	var different := false
	var axes := {}
	var variants := {}
	for _i in 192:
		var from := x.center
		x = a.next(x, TUNING)
		y = b.next(y, TUNING)
		z = c.next(z, TUNING)
		if x == null or y == null or z == null:
			check(false, "a seeded default rooftop was unavailable")
			return
		check(x.center.is_equal_approx(y.center) and x.def.id == y.def.id and is_equal_approx(x.elevation, y.elevation), "equal seed replays")
		axes[int(is_equal_approx(x.center.x, from.x))] = true
		variants[x.def.id] = true
		different = different or not x.center.is_equal_approx(z.center)
	check(different, "different seed changes course")
	check_eq(axes.size(), 2)
	check(variants.size() >= 6, "visual styles")
	check_eq(EndlessCourse.difficulty(1), 0.0)
	check_eq(EndlessCourse.difficulty(3500), 1.0)


func test_physical_margin_from_every_rim_corner() -> void:
	for raw_seed in 72:
		var course := EndlessCourse.new(raw_seed * 104729)
		var roof := course.first()
		for step in range(1, 401):
			var target := course.next(roof, TUNING)
			if target == null:
				check(false, "no course at seed %d step %d" % [raw_seed, step])
				return
			var r := roof.landing_rect
			var valid := true
			for start: Vector2 in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.get_center()]:
				var distance := start.distance_to(target.landing_center)
				var frames := roundf(TUNING.charge_time_for_distance(distance) * 30.0)
				var actual := TUNING.distance_for_charge(frames / 30.0)
				var direction := start.direction_to(target.landing_center)
				var outcome := LandingEvaluator.evaluate(JumpCalculator.landing_point(start, direction, actual), target, TUNING, direction)
				valid = valid and outcome.is_perfect()
			if not valid or not EndlessCourse.has_safe_window(roof, target, TUNING):
				check(false, "unsafe seed %d step %d" % [raw_seed, step])
				return
			check(true,"reachability")
			roof = target
			# Mirror the translation in the long-running scene.
			if step % 32 == 0:
				roof = RooftopGeometry.new(roof.def, Vector2.ZERO, step, roof.elevation)
