extends Node

func _ready() -> void:
	var t := load("res://resources/tuning/jump_tuning.tres") as JumpTuning
	for l in JourneyCatalog.all_levels():
		var route := RouteManager.new(l.route)
		var a = []
		var mins = []
		var maxs = []
		var total := 0.0
		for j in route.jump_count():
			var d := route.center_distance(j)
			var air := t.air_time_for_distance(d)
			var hold := t.charge_time_for_distance(d)
			total += air + hold
			var r := route.roofs[j].landing_rect.grow(-t.edge_safe + (0.14 if l.intro_relief and j in [1,2] else 0.0))
			var pos := route.roofs[j+1].landing_center
			var peak := 0.0
			var low := 2.0
			for pt in [r.position,r.end,Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y)]:
				low = minf(low, t.charge_time_for_distance(pos.distance_to(pt)))
				peak = maxf(peak, t.charge_time_for_distance(pos.distance_to(pt)))
			a.append(roundi(1000*hold))
			maxs.append(roundi(1000*peak))
			mins.append(roundi(1000*low))
			if j == 0 and l.number==1: print(d, " hold ", hold," air ", air, " window ",t.time_window_for_radius(d,t.perfect_radius))
		print(l.number, " centres ",a, " sum ",total," + ", .62*(route.jump_count()-1),"\n   min ",mins, "\n   max ", maxs)
	await preload("res://probe_tests/exit.gd").quit(self)
