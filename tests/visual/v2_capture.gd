extends Node
## Visual QA & performance telemetry capture for KROVOVI 2.0 before/after comparison.
## Clearly labels simulated/autopilot captures and prints real Godot Performance metrics.
##
## Usage:
##   xvfb-run -a godot --path . --resolution 585x1266 --fixed-fps 60 res://tests/visual/v2_capture.tscn -- --mode=baseline --lang=en --out=/abs/dir

var _out := "/tmp/krovovi_v2_capture"
var _lang := "en"
var _mode := "baseline"
var _main: Main


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			match kv[0]:
				"out": _out = kv[1]
				"lang": _lang = kv[1]
				"mode": _mode = kv[1]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _settle(frames: int = 12) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(14)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var fps := Performance.get_monitor(Performance.TIME_FPS)
	if img != null:
		img.save_png(_out.path_join(tag + ".png"))
		print("V2_SHOT tag=%s size=%dx%d draws=%d prims=%d proc_ms=%.2f fps=%.1f" % [
			tag, img.get_width(), img.get_height(), draw_calls, primitives, process_ms, fps])


func _seed_legacy_unlocks() -> void:
	var next := Collection.ledger.state.duplicate(true)
	next["coins"] = 180
	for n in range(1, 6):
		JourneyBook.record(next, JourneyCatalog.level("sarajevo_%02d" % n), {"completed": true, "score": 14, "perfects": 3, "streak": 2})
	Collection.ledger.commit(next)


func _run() -> void:
	ChargeTimer.use_wall_clock = false
	var tag_hash := _out.md5_text().substr(0, 8)
	Save.save_path = "user://krovovi_v2_cap_%s.cfg" % tag_hash
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://krovovi_v2_cap_%s_ledger" % tag_hash
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	_seed_legacy_unlocks()
	Loc.set_language(_lang)

	_main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(_main)
	await _settle(16)

	if _mode == "baseline":
		await _capture_baseline()
	elif _mode == "v2":
		await _capture_v2()
	elif _mode == "v2_tail":
		await _capture_v2_tail()

	print("V2_CAPTURE_DONE mode=%s lang=%s out=%s" % [_mode, _lang, _out])
	await TestExit.quit(self, 0)


func _capture_baseline() -> void:
	_main._open_journey()
	await _settle(12)
	await _shot("baseline_journey_map")
	_main.journey_screen.close_immediately()

	for n in [1, 2, 3, 4, 5]:
		var lid := "sarajevo_%02d" % n
		_main._start_journey(lid)
		while _main._busy:
			await get_tree().process_frame
		await _settle(12)
		await _shot("baseline_sarajevo_%02d_start" % n)
		if n == 1:
			_main.game.input.pressed.emit()
			await _settle(26)
			await _shot("baseline_sarajevo_01_charging")
			_main.game.input.released.emit()
			await _settle(45)
			await _shot("baseline_sarajevo_01_landed")
		_main.game.stop_run()
		await _settle(4)

	_main._start_endless()
	while _main._busy:
		await get_tree().process_frame
	await _settle(12)
	await _shot("baseline_endless_start")
	_main.game.stop_run()


func _capture_v2() -> void:
	var next := Collection.ledger.state.duplicate(true)
	var v2 := V2Book.sanitize(next.get("krovovi2"))
	v2["cat_name"] = "Ćiro"
	next["krovovi2"] = v2
	for lid in V2Catalog.LEVEL_IDS:
		var lv := V2Catalog.level(lid)
		V2Book.record(next, lv, {"completed": true, "score": 14, "perfects": 3, "jumps": lv.jump_count(), "peak_flow_streak": 3, "collectibles": 2, "lanterns_lit": 4, "branches_taken": 1})
	Collection.ledger.commit(next)
	_main.menu.refresh()
	await _settle(10)
	await _shot("v2_home")

	_main._open_v2_chapter()
	await _settle(10)
	await _shot("v2_chapter")
	_main.v2_chapter_screen.close_immediately()

	# Level 1 — First Paws: start, charging with fading guide, landed, fall coaching, + complete card!
	_main._start_v2("v2_sarajevo_01", true)
	await _settle(10)
	await _shot("v2_sarajevo_01_start")
	_main.game.input.last_press_pos = Vector2.INF
	_main.game.input.pressed.emit()
	await _settle(12)
	await _shot("v2_sarajevo_01_charging")
	_main.game.input.released.emit()
	await _settle(45)
	await _shot("v2_sarajevo_01_landed")
	# Intentional short tap from Roof 1 to capture actionable miss coaching modal.
	_main.game.input.last_press_pos = Vector2.INF
	_main.game.input.pressed.emit()
	await _settle(2)
	_main.game.input.released.emit()
	var fall_safety := 0
	while not _main.v2_result_screen.is_open() and fall_safety < 180:
		await get_tree().process_frame
		fall_safety += 1
	await _settle(10)
	await _shot("v2_result_fall")
	# Instant retry -> complete Level 1 cleanly for the named-cat completion card!
	_main._on_v2_result_action("primary")
	await _settle(8)
	for _i in _main.game.v2_level.jump_count():
		await _jump_exact(_main.game._next_roof().landing_center)
	var done_safety := 0
	while not _main.v2_result_screen.is_open() and done_safety < 220:
		await get_tree().process_frame
		done_safety += 1
	await _settle(10)
	await _shot("v2_result_complete")
	_main.v2_result_screen.close_immediately()
	_main.game.stop_run()

	# Level 2 — Above the Mahala: Copper Charms visible.
	_main._start_v2("v2_sarajevo_02", true)
	await _settle(10)
	await _shot("v2_sarajevo_02_start")
	_main.game.stop_run()

	# Level 3 — Golden Hour: perform 3 Perfect jumps to ignite Roof Flow!
	_main._start_v2("v2_sarajevo_03", true)
	await _settle(10)
	for _j in 3:
		await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	await _shot("v2_sarajevo_03_flow")
	_main.game.stop_run()

	# Level 4 — Between the Minarets: advance to Fork 1, select Risk★ branch!
	_main._start_v2("v2_sarajevo_04", true)
	await _settle(10)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	_main.game.set_v2_branch(true)
	await _settle(8)
	await _shot("v2_sarajevo_04_branch")
	_main.game.stop_run()

	# Level 5 — Lanterns over Baščaršija: light 2 lanterns & show glowing bazaar + Sebilj ahead!
	_main._start_v2("v2_sarajevo_05", true)
	await _settle(10)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	await _shot("v2_sarajevo_05_lanterns")
	_main.game.stop_run()


func _capture_v2_tail() -> void:
	var next := Collection.ledger.state.duplicate(true)
	var v2 := V2Book.sanitize(next.get("krovovi2"))
	v2["cat_name"] = "Ćiro"
	next["krovovi2"] = v2
	for lid in V2Catalog.LEVEL_IDS:
		var lv := V2Catalog.level(lid)
		V2Book.record(next, lv, {"completed": true, "score": 14, "perfects": 3, "jumps": lv.jump_count(), "peak_flow_streak": 3, "collectibles": 2, "lanterns_lit": 4, "branches_taken": 1})
	Collection.ledger.commit(next)
	_main._open_v2_chapter()
	await _settle(10)
	await _shot("v2_chapter")
	_main.v2_chapter_screen.close_immediately()

	_main._start_v2("v2_sarajevo_03", true)
	await _settle(10)
	for _j in 3:
		await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	await _shot("v2_sarajevo_03_flow")
	_main.game.stop_run()

	_main._start_v2("v2_sarajevo_04", true)
	await _settle(10)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	_main.game.set_v2_branch(true)
	await _settle(8)
	await _shot("v2_sarajevo_04_branch")
	_main.game.stop_run()

	_main._start_v2("v2_sarajevo_05", true)
	await _settle(10)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _jump_exact(_main.game._next_roof().landing_center)
	await _settle(8)
	await _shot("v2_sarajevo_05_lanterns")
	_main.game.stop_run()


func _jump_exact(target: Vector2) -> void:
	var g := _main.game
	var dist := g.current_ground.distance_to(target)
	var hold := g.tuning.charge_time_for_distance(dist)
	g.input.last_press_pos = Vector2.INF
	g.input.pressed.emit()
	var safety_hold := 0
	while g.state == Game.State.CHARGING and g._hold < hold - 0.004 and safety_hold < 400:
		await get_tree().process_frame
		safety_hold += 1
	g.input.released.emit()
	var safety := 0
	while g.is_running() and g.state in [Game.State.AIRBORNE, Game.State.LANDING, Game.State.PERFECT] and safety < 240:
		await get_tree().process_frame
		safety += 1

