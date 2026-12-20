extends Node
const Trial := preload("res://ritam.gd")

func _ready() -> void:
	var t := load("res://resources/tuning/jump_tuning.tres") as JumpTuning
	var points := 0
	var issues := 0
	for n in range(1,6):
		var l := Trial.test_level(n,2)
		var route := RouteManager.new(l.route)
		assert(route.validate(t).is_empty())
		for i in route.jump_count():
			var a := route.roofs[i]
			var b := route.roofs[i+1]
			var cost := Trial.SECONDS_PER_RISE * (b.elevation - a.elevation)
			var edge := t.edge_safe - (0.14 if l.intro_relief and i in [1,2] else 0.0)
			var r := a.landing_rect.grow(-edge)
			for pos: Vector2 in [r.get_center(),r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
				var path := b.landing_center - pos
				var aim := t.charge_time_for_distance(path.length()) + cost
				var actual := clampf(aim,0,t.max_charge_time)
				var landing := JumpCalculator.landing_point(pos, path.normalized(), t.distance_for_charge(actual - cost))
				if not LandingEvaluator.evaluate(landing,b,t,path.normalized()).is_perfect() or actual != aim or actual <= Trial.ACCIDENTAL_TAP:
					print("FAIL ", n," ",i," ",pos," ",aim)
					issues += 1
				points += 1
			assert(JourneyCatalog.level("sarajevo_%02d"%n).route.steps[i+1].elevation == 0)
	print("HEIGHTS ", points, " points, ",issues," issues")
	await get_tree().process_frame
	await preload("res://probe_tests/exit.gd").quit(self, issues)
