extends Node
## Journey performance probe: plays the first jumps of every level with real
## input and the real renderer (vsync off) and reports frame time, draw calls
## and primitives per level, plus the map and journal pages. Run the same
## file against another checkout to compare builds.
##
##   godot --path . --resolution 720x1561 res://tests/visual/journey_perf.tscn -- --out=/abs/file.json

var out := "/tmp/krovovi_journey_perf.json"
var main: Main
var game: Game
var _samples: Array[float] = []
var _draws: Array[float] = []
var _prims: Array[float] = []
var _last := 0
var _recording := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Save.save_path = "user://krovovi_journey_perf.cfg"
	Save.reset_all()
	for key in ["music_on", "sfx_on"]:
		Save.set_value(key, false, false)
	Save.set_value("tutorial_done", true, false)
	Collection.ledger.path = "user://krovovi_journey_perf_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	# Every level open, so the probe can start any of them.
	var next := Collection.ledger.state.duplicate(true)
	for n in range(1, 5):
		JourneyBook.record(next, JourneyCatalog.level("sarajevo_%02d" % n), {"completed": true, "score": 1, "perfects": 0, "streak": 0})
	Collection.ledger.commit(next)
	main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	game = main.game
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last > 0:
		_samples.append(float(now - _last) / 1000.0)
		_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_last = now


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _jump() -> void:
	var t := 0.0
	while not (game.is_running() and game.state == Game.State.IDLE) and t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	var target := clampf(game.tuning.charge_time_for_distance(game._next_center_distance()) / game.tuning.max_charge_time, 0.0, 1.0)
	_key(true)
	while game.charge_ratio() < target - 0.002:
		await get_tree().process_frame
	_key(false)


func _begin() -> void:
	_samples.clear()
	_draws.clear()
	_prims.clear()
	_last = 0
	_recording = true


func _end(label: String) -> Dictionary:
	_recording = false
	var s := _samples.duplicate()
	s.sort()
	var n := maxi(s.size(), 1)
	var mean := 0.0
	for v in s:
		mean += v
	var draw_mean := 0.0
	for v in _draws:
		draw_mean += v
	var prim_mean := 0.0
	for v in _prims:
		prim_mean += v
	var row := {
		"label": label, "frames": s.size(),
		"frame_ms_mean": snappedf(mean / n, 0.01),
		"frame_ms_p95": snappedf(s[int(n * 0.95)] if s.size() > 0 else 0.0, 0.01),
		"draw_calls_mean": snappedf(draw_mean / maxi(_draws.size(), 1), 0.1),
		"draw_calls_max": int(_draws.max()) if _draws.size() > 0 else 0,
		"primitives_mean": int(prim_mean / maxi(_prims.size(), 1)),
	}
	print("PERF ", JSON.stringify(row))
	return row


func _run() -> void:
	await _wait(1.0)
	var rows: Array = []
	# Warm-up pass so shader compilation is not measured.
	main._start_journey("sarajevo_01")
	await _wait(1.5)
	for n in range(1, 6):
		var id := "sarajevo_%02d" % n
		main._start_journey(id)
		await _wait(1.2)
		_begin()
		await _wait(1.5)
		for i in 4:
			await _jump()
		await _wait(1.0)
		rows.append(_end(id))
	await main._show_menu(true)
	await _wait(1.2)
	_begin()
	await _wait(2.0)
	rows.append(_end("journey_screen"))
	main.journey_screen.journal_pressed.emit()
	await _wait(1.0)
	_begin()
	await _wait(2.0)
	rows.append(_end("journal"))
	rows.append({"label": "static_memory_mb", "value": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)})
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "  "))
	f.close()
	TestExit.quit(self, 0)
