extends Node

var _failures := 0
var _checks := 0
var game: Game
const STEP := 1.0 / 60.0


func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		if _failures <= 8:
			push_error(label)


func frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func wait_idle() -> bool:
	for _i in 180:
		if game.state == Game.State.IDLE or not game.is_running():
			break
		game._process(STEP)
	return game.is_running() and game.state == Game.State.IDLE


func jump(offset: float = 0.0) -> void:
	var expected := game.tuning.charge_time_for_distance(game._next_center_distance() + offset)
	key(true)
	for _i in 120:
		game._process(STEP)
		if game._hold >= expected - 0.5 * STEP:
			break
	key(false)
	game._process(STEP)


func _run() -> void:
	var long_run := "--soak" in OS.get_cmdline_user_args()
	var count := 3200 if long_run else 240
	var seed_value := 1729
	var portrait := Vector2(720,1280)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-seed="):
			seed_value = int(arg.get_slice("=",1))
		elif arg == "--narrow":
			portrait = Vector2(720, 1715)
	Collection.ledger.path = "user://test_endless_collection.cfg"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Save.save_path = "user://test_endless_integration.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	Save.submit_run(13, 5, true, "main")
	Save.submit_run(20, 4, true, "bonus")
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	await frames(2)
	game.start_run("endless", seed_value)
	game.set_view_size(portrait)
	# Advance the actual scene state machine at 60 Hz without tying test
	# duration to a monitor. Engine still handles real keyboard events.
	game.set_process(false)
	check(game.route_id == "endless" and game.course.seed_value == seed_value, "seed routed")
	var first_center: Vector2 = game._next_roof().center
	var warm_bytes := 0
	var warm_nodes := 0
	var peak_world := 0
	for step in range(1, count + 1):
		# Exercise non-perfect landings as well, including immediately before rebases.
		jump(-0.75 if step % 8 == 0 else 0.0)
		var idle := wait_idle()
		await frames(1)
		check(idle and game.index == step, "land step %d: index=%d cause=%s" % [step, game.index, game._failure_reason])
		if not idle:
			break
		peak_world = maxi(peak_world, game.world.get_child_count())
		check(game.rooftops.size() <= 5 and game.world.get_child_count() <= 64, "bounded authoritative/visual scene at %d" % step)
		var rect := CameraRig.top_bounds(game._next_roof())
		var lo := game.camera.world_to_view(rect.position)
		var hi := game.camera.world_to_view(rect.end)
		check(lo.x >= 25.0 and lo.y >= game.camera.safe_top and hi.x <= portrait.x - 25.0 and hi.y <= portrait.y - game.camera.safe_bottom, "target fully visible at idle %d" % step)
		check(absf(game.world.scale.x - game.world.scale.y) < 0.0001 and is_zero_approx(game.world.rotation), "rigid world transform %d" % step)
		check(game.cat.position.distance_to(Iso.project(game.current_ground, game._current_elevation())) < 0.01, "paws anchor on contact %d" % step)
		check(game._next_roof() != null and game.current_ground.length() < 260.0, "stable local coordinates at %d" % step)
		if step == 512:
			warm_bytes = int(Performance.get_monitor(Performance.MEMORY_STATIC))
			warm_nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		check(game._roof(step + 1)._inlay_strength == 1.0 and game._roof(step)._inlay_strength < 1.0, "next inlay only")
	if long_run:
		var final_bytes := int(Performance.get_monitor(Performance.MEMORY_STATIC))
		var final_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		print("ENDLESS_SOAK: %d landed, engine static bytes warm=%d final=%d, nodes warm=%d final=%d" % [game.index, warm_bytes, final_bytes, warm_nodes, final_nodes])
		check(final_nodes <= warm_nodes + 2 and final_bytes <= warm_bytes + 2097152, "bounded growth after warmup")
	print("B_STREAM: seed=%d visible_in=%d visible_out=%d peak_world=%d" % [seed_value, game.stream_visible_insertions, game.stream_visible_removals, peak_world])
	check(game.stream_visible_insertions == 0 and game.stream_visible_removals == 0, "no visible stream mutation")
	check(game.score.normals >= 20 and game.score.perfects >= 180 and game.score.score > 480, "real landing and combo counts")
	var result: Array = []
	game.run_ended.connect(func(kind: String, summary: Dictionary): result.append([kind, summary]))
	key(true)
	game._process(STEP)
	game._process(STEP)
	key(false)
	for _i in 150:
		game._process(STEP)
	check(result.size() == 1, "one natural end")
	if result.size() == 1:
		var summary: Dictionary = result[0][1]
		check(result[0][0] == "fall" and summary["failure_reason"] == "too_short", "explains a real miss")
		check(summary["jumps"] == count and summary["total_jumps"] == 0 and summary["seed"] == seed_value and summary["new_record"], "complete endless summary")
		check(summary["best"] == game.score.score, "separate record")
		check(int(summary.get("coins_earned", 0)) > 0, "first reward logged")
	Collection.ledger.read()
	check(Collection.balance() > 0, "reward survives reload")
	Save.load_data()
	check(Save.best_score("main") == 13 and Save.best_score("bonus") == 20 and Save.best_score("endless") > 480, "persistent and isolated")
	game.start_run("endless", seed_value)
	game.set_view_size(portrait)
	check(game.score.score == 0 and game.index == 0 and game._next_roof().center == first_center, "immediate deterministic reset")
	game.stop_run()
	game.queue_free()
	await frames(2)
	print("ENDLESS_INTEGRATION: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)
