extends Node
## Record one uninterrupted real scene run. Never shipped with the Web preset.
const RUN := 24
const SEED := 1729
var main: Main
var game: Game
var _checks: Array[String] = []
var hops: Array[float] = []


func _ready() -> void:
	# Runs under --fixed-fps: the charge follows engine time only, so jumps
	# do not depend on how long this host takes to draw a frame.
	ChargeTimer.use_wall_clock = false
	_run.call_deferred()


func frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func send_space(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func save_frame(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 else OS.get_user_data_dir()
	im.save_png(folder.path_join(label + ".png"))


func _run() -> void:
	Save.save_path = "user://krovovi_b_record.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("haptics_on", false)
	Save.set_value("music_on", false)
	Collection.ledger.path = "user://krovovi_b_record_inventory"
	for marker in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + marker)
	Collection.ledger.read()
	Loc.set_language("en")
	main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	await frames(45)
	main._route_id = "endless"
	main.menu.hide()
	main.menu.release_menu_focus()
	main.hud.endless = true
	main.hud.reset()
	main.hud.show()
	main.hud.set_pause_enabled(true)
	main.backdrop.set_city("sarajevo")
	game = main.game
	game.start_run("endless", SEED)
	await frames(26)
	await save_frame("01-ready")
	for i in range(1, RUN + 1):
		if game.index != i - 1 or game.state != Game.State.IDLE:
			_checks.append("bad starting index/state at %d" % i)
			break
		var distance := game._next_center_distance()
		hops.append(distance)
		var target_charge := game.tuning.charge_time_for_distance(distance - (0.74 if i % 5 == 0 else 0.0))
		send_space(true)
		for _k in 110:
			if game._hold >= target_charge - 0.5 / 60.0:
				break
			await frames(1)
		send_space(false)
		if i == 1:
			await frames(14)
			await save_frame("02-flight")
		for _k in 110:
			if game.state == Game.State.IDLE or not game.is_running():
				break
			await frames(1)
		if game.index != i:
			_checks.append("missed at %d (%s)" % [i, game._failure_reason])
			break
		if i in [1, 12, 20, RUN]:
			await save_frame("%02d-landed" % i)
		await frames(8)
	print("B_CLIP: seed=%d rooftops=%d score=%d distance=%.3f..%.3f visible_in=%d visible_out=%d errors=%s" %
		[SEED, game.index, game.score.score, hops.min(), hops.max(),
		 game.stream_visible_insertions, game.stream_visible_removals, str(_checks)])
	await frames(30)
	TestExit.quit(self, 0 if game.index == RUN and _checks.is_empty() else 1)
