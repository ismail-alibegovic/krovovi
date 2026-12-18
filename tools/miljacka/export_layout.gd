extends SceneTree
func _initialize() -> void:
	var route := RouteManager.new(load("res://resources/routes/dusk_route.tres") as RouteDef)
	var entries := []
	if route.roofs.is_empty():
		quit(1)
		return
	for r in route.roofs:
		entries.append({"i": r.step_index, "u": r.center.x, "v": r.center.y,
			"z":r.elevation, "w":r.def.width, "d":r.def.depth,
			"lu":r.landing_center.x, "lv":r.landing_center.y, "style":r.def.style})
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0],FileAccess.WRITE)
	f.store_string(JSON.stringify(entries,"\t"))
	f.close()
	print("Exported ",entries.size()," unchanged roof footprints")
	quit(0)
