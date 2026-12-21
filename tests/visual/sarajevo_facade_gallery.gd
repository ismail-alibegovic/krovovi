extends Node
## Debug stills isolated from gameplay. Draws the real roof objects on their
## own with the same route definitions; no extra art or gameplay editing.


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else OS.get_user_data_dir()
	var route := RouteManager.new(load("res://resources/routes/dusk_route.tres"))
	var entries := [
		[2, Rooftop.SarajevoFacade.BAZAAR, "01-Bascarsija"],
		[3, Rooftop.SarajevoFacade.MAHALA, "02-Mahala"],
		[6, Rooftop.SarajevoFacade.TOWNHOUSE, "03-Gradska-kuca"],
		[4, Rooftop.SarajevoFacade.AVLIJA, "04-Avlija"],
		[5, Rooftop.SarajevoFacade.DOKSAT, "05-Doksat"],
	]
	var view := get_viewport().get_visible_rect().size
	var bg := ColorRect.new()
	bg.position = Vector2.ZERO
	bg.size = view
	bg.color = Color("20232c")
	add_child(bg)
	for entry in entries:
		var real: RooftopGeometry = route.roofs[entry[0]]
		var geom := RooftopGeometry.new(real.def, Vector2.ZERO, real.step_index, 0.0)
		var roof := Rooftop.new()
		roof.sarajevo_facade = entry[1]
		add_child(roof)
		roof.setup(geom)
		roof.set_jump_target(false)
		var bound := CameraRig.top_bounds(geom)
		bound.size.y += real.def.facade_depth * Iso.Z_SCALE
		bound = bound.grow(24)
		var k := minf(view.x * 0.91 / bound.size.x, view.y * 0.89 / bound.size.y)
		roof.position = view * 0.5 - bound.get_center() * k
		roof.scale = Vector2(k, k)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var frame := get_viewport().get_texture().get_image()
		var error := frame.save_png(folder.path_join(str(entry[2]) + ".png"))
		if error != OK:
			TestExit.quit(self, 1)
			return
		remove_child(roof)
		roof.queue_free()
	TestExit.quit(self)
