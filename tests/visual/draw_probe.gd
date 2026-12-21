extends Node
## Comparable draw-call probe (RC2 performance investigation). Starts a run
## through Main like the player and measures the same two moments in every
## build: IDLE before jump 1, and IDLE after 4 perfect jumps. Reads Godot's
## draw-call, primitive and object counters (median of 8 frames) and the mean
## wall-clock frame time over 30 frames. The scene also runs on older commits
## (copy it into a worktree), which is how M5 and RC1 were compared:
##
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 \
##       res://tests/visual/draw_probe.tscn -- --city=sarajevo --mode=endless
##
## Prints one DRAW_PROBE JSON line; not part of tools/run_tests.sh. The counts
## are deterministic; frame_ms on a software renderer (Mesa llvmpipe) is only
## for comparing builds on the same machine, never a device frame rate.
class ProbeMain extends Main:
	func _auto_pause() -> void:
		pass

var main: Main
var game: Game
var city := "sarajevo"
var mode := "main"
var seed_value := 4242


func _ready() -> void:
	if ResourceLoader.exists("res://scripts/gameplay/charge_timer.gd"):
		var ct: GDScript = load("res://scripts/gameplay/charge_timer.gd")
		ct.set("use_wall_clock", false)
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"city": city = kv[1]
			"mode": mode = kv[1]
			"seed": seed_value = int(kv[1])
	_run.call_deferred()


func _info() -> Dictionary:
	var draws := []
	var prims := []
	var objs := []
	for _i in 8:
		await RenderingServer.frame_post_draw
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		prims.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		objs.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	draws.sort(); prims.sort(); objs.sort()
	var t0 := Time.get_ticks_usec()
	for _i in 30:
		await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec() - t0) / 30000.0
	return {"draws": draws[4], "prims": prims[4], "objects": objs[4], "frame_ms": snappedf(ms, 0.1)}


func _space(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _jump() -> bool:
	var t := 0
	while not (game.is_running() and game.state == Game.State.IDLE) and t < 600:
		await get_tree().process_frame
		t += 1
	var target := clampf(game.tuning.charge_time_for_distance(game._next_center_distance()) / game.tuning.max_charge_time, 0.0, 1.0)
	_space(true)
	await get_tree().process_frame
	while game.state == Game.State.CHARGING and game.charge_ratio() < target:
		await get_tree().process_frame
	_space(false)
	await get_tree().process_frame
	t = 0
	while game.state != Game.State.IDLE and t < 600:
		await get_tree().process_frame
		t += 1
	return game.is_running()


func _run() -> void:
	Save.save_path = "user://draw_probe.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://draw_probe_inventory"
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
	seed(seed_value)
	await main._start_run(true)
	for _i in 60:
		await get_tree().process_frame
	var start := await _info()
	var ok := true
	for _j in 4:
		ok = ok and await _jump()
	for _i in 30:
		await get_tree().process_frame
	var later := await _info()
	print("DRAW_PROBE ", JSON.stringify({"city": game.city_id, "mode": mode, "start": start, "after4": later, "landed4": ok}))
	get_tree().quit(0)  # not TestExit: M5 has none, and the probe must run there too
