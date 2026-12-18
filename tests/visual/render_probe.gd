extends Node
## Render cost probe for the city decor layers. Starts a real run through Main
## (like city_tour), then measures the mean wall-clock frame time with each
## decor layer switched off in turn. Use with a real or software GL driver and
## no --fixed-fps, e.g. on Mesa llvmpipe (close to the browser's SwiftShader):
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 \
##       res://tests/visual/render_probe.tscn -- --city=sarajevo --mode=main
##
## Prints RENDER_PROBE lines (ms per frame); not part of tools/run_tests.sh.
class ProbeMain extends Main:
	func _auto_pause() -> void:
		pass

const FRAMES := 90

var main: Main
var game: Game
var city := "sarajevo"
var mode := "main"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"city": city = kv[1]
			"mode": mode = kv[1]
	_run.call_deferred()


var info := {}


func _measure(tag: String = "") -> float:
	for _i in 10:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for _i in FRAMES:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / FRAMES
	if not tag.is_empty():
		info[tag] = "prims=%d draws=%d" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	return ms


func _run() -> void:
	Save.save_path = "user://render_probe.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://render_probe_inventory"
	for ending in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + ending)
	Collection.ledger.read()
	var grant := Collection.ledger.state.duplicate(true)
	grant.coins = 5000
	Collection.ledger.commit(grant)
	Collection.choose("city", city, true)
	Loc.set_language("en")
	main = ProbeMain.new()
	add_child(main)
	await get_tree().create_timer(0.3).timeout
	game = main.game
	main._route_id = mode
	seed(4242)
	await main._start_run(true)
	await get_tree().create_timer(0.8).timeout
	var ground: Node2D = game.city_ground()
	var horizon: Node2D = main.city_horizons.get(game.city_id) if "city_horizons" in main else null
	var results := {}
	results["all"] = await _measure("all")
	if ground != null:
		var mat: Material = ground.material
		ground.material = null
		results["floor_flat"] = await _measure()
		ground.material = mat
		for layer_name in ["_details", "_ambient_layer"]:
			var layer: CanvasItem = ground.get(layer_name)
			if layer != null:
				layer.visible = false
				results["no" + layer_name] = await _measure("no" + layer_name)
				layer.visible = true
		ground.visible = false
		results["no_ground"] = await _measure("no_ground")
		ground.visible = true
	if horizon != null:
		horizon.visible = false
		results["no_skyline"] = await _measure()
		horizon.visible = true
	game.world.visible = false
	results["no_world"] = await _measure()
	game.world.visible = true
	main.backdrop.visible = false
	results["no_backdrop"] = await _measure()
	main.backdrop.visible = true
	results["all_again"] = await _measure()
	var parts := PackedStringArray()
	for k in results:
		parts.append("%s=%.1f" % [k, results[k]])
	print("RENDER_PROBE city=%s mode=%s %s" % [game.city_id, mode, " ".join(parts)])
	for k in info:
		print("RENDER_INFO %s %s" % [k, info[k]])
	TestExit.quit(self, 0)
