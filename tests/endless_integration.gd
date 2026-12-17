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
	game.start_run("endless", 1729)
	# Advance the actual scene state machine at 60 Hz without tying test
	# duration to a monitor. Engine still handles real keyboard events.
	game.set_process(false)
	check(game.route_id == "endless" and game.course.seed_value == 1729, "seed routed")
	var first_center: Vector2 = game._next_roof().center
	for step in range(1, 241):
		# Exercise non-perfect landings as well, including immediately before rebases.
		jump(-0.75 if step % 8 == 0 else 0.0)
		var idle := wait_idle()
		await frames(1)
		check(idle and game.index == step, "land step %d: index=%d cause=%s" % [step, game.index, game._failure_reason])
		if not idle:
			break
		check(game.rooftops.size() <= 5 and game.world.get_child_count() <= 8, "bounded scene at %d" % step)
		check(game._next_roof() != null and game.current_ground.length() < 260.0, "stable local coordinates at %d" % step)
		check(game._roof(step + 1)._inlay_strength == 1.0 and game._roof(step)._inlay_strength < 1.0, "next inlay only")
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
		check(summary["jumps"] == 240 and summary["total_jumps"] == 0 and summary["seed"] == 1729 and summary["new_record"], "complete endless summary")
		check(summary["best"] == game.score.score, "separate record")
	Save.load_data()
	check(Save.best_score("main") == 13 and Save.best_score("bonus") == 20 and Save.best_score("endless") > 480, "persistent and isolated")
	game.start_run("endless", 1729)
	check(game.score.score == 0 and game.index == 0 and game._next_roof().center == first_center, "immediate deterministic reset")
	game.stop_run()
	game.queue_free()
	await frames(2)
	print("ENDLESS_INTEGRATION: %d checks, %d failed" % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
