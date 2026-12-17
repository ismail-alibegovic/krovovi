extends SceneTree

## QA only: deterministic legal inputs, never a client path.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seed := int(args[0]) if not args.is_empty() else 1234
	var course := EndlessCourse.new(seed)
	var roof := course.first()
	var pos := roof.landing_center
	var t := RankedReplay.TUNING
	var events: Array = []
	for n in 12:
		var next := course.next(roof,t)
		var from_time := n * 2550
		var hold_ms := roundi(t.charge_time_for_distance(pos.distance_to(next.landing_center))*1000.0)
		events.append([from_time,from_time+hold_ms])
		pos = JumpCalculator.landing_point(pos,pos.direction_to(next.landing_center),t.distance_for_charge(hold_ms/1000.0))
		roof = next
	print("K4_FIXTURE:" + JSON.stringify(events))
	quit()
