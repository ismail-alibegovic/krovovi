extends Node
## Autopilot: drives the real game with real input events (mouse, touch, keys)
## to produce the screenshot suite and to run integration checks end-to-end.
##
##   Godot --path . res://tests/autopilot.tscn -- --mode=shots
##   Godot --headless --path . res://tests/autopilot.tscn -- --mode=integration
##
## Screenshots are written to res://tests/screenshots/, the integration report
## to res://tests/reports/integration_run.txt.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
const SHOT_DIR := "res://tests/screenshots/"
const REPORT_PATH := "res://tests/reports/integration_run.txt"

var main: Main
var mode: String = "shots"
var _log: Array[String] = []
var _failures: int = 0
var _checks: int = 0
var _done: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	# Runs under --fixed-fps: the charge follows engine time only, so jumps
	# do not depend on how long this host takes to draw a frame.
	ChargeTimer.use_wall_clock = false
	process_priority = 100
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/reports/"))
	# Isolated save file so autopilot runs never touch the player's real save.
	Save.save_path = "user://krovovi_autopilot.cfg"
	Save.load_data()
	# Same for the collection / Journey ledger: every run starts fresh.
	Collection.ledger.path = "user://krovovi_autopilot_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Loc.set_language("en")
	main = MAIN_SCENE.instantiate() as Main
	add_child(main)
	if mode == "integration":
		var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string("integration run started\n")
			f.close()
	_run.call_deferred()


func _process(delta: float) -> void:
	_elapsed += delta
	if not _done and _elapsed > 260.0:
		_done = true
		_log.append("WATCHDOG timeout")
		_flush_log()
		for line in _log:
			print(line)
		TestExit.quit(self, 2)


func _flush_log() -> void:
	if mode != "integration":
		return
	var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_log) + "\n")
		f.close()


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if mode == "shots":
		await _run_shots()
	elif mode == "integration":
		await _run_integration()
	else:
		_log.append("Unknown mode: " + mode)
		_finish()


# ---------------------------------------------------------------------------
# Input helpers (real engine events)
# ---------------------------------------------------------------------------
func _mouse(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)


func _click(pos: Vector2) -> void:
	_mouse(pos, true)
	await _wait(0.06)
	_mouse(pos, false)
	await _wait(0.06)


func _touch(index: int, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	ev.canceled = canceled
	Input.parse_input_event(ev)


func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_until(cond: Callable, timeout: float = 8.0) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(cond.call())


func _shot(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := SHOT_DIR + file_name + ".png"
	var err := img.save_png(path)
	_log.append("screenshot %s -> %s (%dx%d)" % [file_name, err == OK, img.get_width(), img.get_height()])


## Canvas coordinates -> window pixels (the window may be a different size than
## the 720x1280 design canvas because of the stretch mode).
func _to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p


func _center(ctrl: Control) -> Vector2:
	return _to_window(ctrl.get_global_rect().get_center())


## Menu → Journey chapter screen, waiting for the card to finish popping in
## so button positions are final.
func _open_journey_screen() -> bool:
	await _click(_center(main.menu._play_btn))
	return await _wait_until(func() -> bool: return main.journey_screen.is_open() and main.journey_screen._appear >= 1.0 and not main._busy, 3.0)


## Classic now starts from the Journey chapter screen (Classic routes row).
func _open_classic() -> void:
	if await _open_journey_screen():
		await _click(_center(main.journey_screen._classic_btn))


## A neutral spot in the play area, clear of every HUD control.
func _field_pos() -> Vector2:
	return _to_window(Vector2(360, 900))


func _target_ratio_for_perfect() -> float:
	var req := main.game._next_center_distance()
	var t := main.game.tuning.charge_time_for_distance(req)
	return clampf(t / main.game.tuning.max_charge_time, 0.0, 1.0)


## Holds the pointer (mouse or Space) until the charge reaches the ratio that
## lands on the next rooftop's centre, then releases. Optionally takes
## charging / airborne screenshots mid-jump.
func _auto_jump(use_space: bool, charge_shot: String = "", air_shot: String = "", perfect_shot: String = "") -> bool:
	var game := main.game
	var ok := await _wait_until(func() -> bool: return game.is_running() and game.state == Game.State.IDLE, 5.0)
	if not ok:
		_log.append("auto_jump: never reached IDLE (state=%d)" % game.state)
		return false
	var target := _target_ratio_for_perfect()
	var pos := _field_pos()
	if use_space:
		_key(true)
	else:
		_mouse(pos, true)
	await get_tree().process_frame
	var charge_taken := charge_shot == ""
	var shot_at := target * 0.55
	while game.state == Game.State.CHARGING:
		if not charge_taken and game.charge_ratio() >= shot_at:
			await _shot(charge_shot)
			charge_taken = true
			continue
		if game.charge_ratio() >= target:
			break
		await get_tree().process_frame
	if use_space:
		_key(false)
	else:
		_mouse(pos, false)
	await get_tree().process_frame
	if game.state != Game.State.AIRBORNE:
		_log.append("auto_jump: release did not start a jump (state=%d ratio=%.3f target=%.3f held=%s active=%s)" % [game.state, game.charge_ratio(), target, game.input.held_kind(), str(game._active)])
		return false
	if air_shot != "":
		await _wait_until(func() -> bool: return game.state != Game.State.AIRBORNE or game._flight_t >= game._flight_time * 0.42, 2.0)
		await _shot(air_shot)
	# Wait for the landing outcome.
	await _wait_until(func() -> bool: return game.state == Game.State.PERFECT or game.state == Game.State.LANDING, 2.0)
	if perfect_shot != "":
		await _wait(0.1)
		await _shot(perfect_shot)
	return true


# ---------------------------------------------------------------------------
# Screenshot suite
# ---------------------------------------------------------------------------
func _run_shots() -> void:
	# Start from a fresh profile so the tutorial and best score are visible.
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	main.menu.refresh()
	await _wait(1.4)
	await _shot("01_menu")

	# Tap Journey, then Classic.
	await _open_classic()
	await _wait_until(func() -> bool: return main.game.is_running() and main.hud.visible and not main._busy, 4.0)
	await _wait(0.6)
	await _shot("02_gameplay_start")

	# Pause from the HUD, screenshot, resume.
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	await _wait(0.55)
	await _shot("03_pause")
	await _click(_center(main.pause_menu._resume_btn))
	await _wait(0.5)

	# Charging preview: hold a touch, capture the crouch, then cancel it so the
	# jump is aborted cleanly (also exercises touch cancel on a real build).
	var game := main.game
	var demo_pos := _to_window(Vector2(360, 900))
	_touch(0, demo_pos, true)
	while game.state == Game.State.CHARGING and game.charge_ratio() < 0.5:
		await get_tree().process_frame
	await _shot("04_charging")
	_touch(0, demo_pos, false, true)
	await _frames(3)
	_log.append("charging demo aborted cleanly=%s" % str(game.state == Game.State.IDLE and game.index == 0))

	# Jump 1 (Space): perfect landing with the PERFECT banner.
	var r1 := await _auto_jump(true, "", "05_airborne", "06_perfect")
	_log.append("jump 1 ok=%s state=%d score=%d" % [r1, game.state, game.score.score])
	await _wait_until(func() -> bool: return game.state == Game.State.IDLE, 3.0)

	# Jump 2 (mouse): PERFECT streak banner.
	var r2 := await _auto_jump(false, "", "", "07_perfect_streak")
	_log.append("jump 2 ok=%s state=%d score=%d" % [r2, game.state, game.score.score])
	await _wait(1.1)
	await _shot("08_gameplay_second_roof")

	# Deliberate short tap -> fall -> game over.
	await _wait_until(func() -> bool: return game.state == Game.State.IDLE, 3.0)
	_mouse(_field_pos(), true)
	await _wait(0.05)
	_mouse(_field_pos(), false)
	await _wait_until(func() -> bool: return main.game_over.is_open(), 6.0)
	await _wait(0.5)
	await _shot("09_game_over")

	# Play again and finish the whole route with perfect jumps over touch.
	await _click(_center(main.game_over._again_btn))
	await _wait_until(func() -> bool: return game.is_running() and main.hud.visible and not main._busy, 5.0)
	await _wait(0.4)
	var total := game.route_manager.jump_count()
	var landed := 0
	var touch_index := 0
	while game.is_running() and landed < total + 1:
		if game.state == Game.State.IDLE:
			var target := _target_ratio_for_perfect()
			var pos := _to_window(Vector2(300 + (touch_index % 3) * 40, 880))
			_touch(touch_index, pos, true)
			await get_tree().process_frame
			var guard := 0
			while game.state == Game.State.CHARGING and guard < 200000:
				if game.charge_ratio() >= target:
					break
				await get_tree().process_frame
				guard += 1
			_touch(touch_index, pos, false)
			touch_index += 1
			await get_tree().process_frame
			await _wait_until(func() -> bool: return not game.is_running() or game.state == Game.State.IDLE or game.state == Game.State.TEETER or game.state == Game.State.FALLING, 3.0)
			if not game.is_running():
				break
			if game.state == Game.State.IDLE:
				landed += 1
			elif game.state == Game.State.TEETER or game.state == Game.State.FALLING:
				_log.append("touch auto-play failed on jump %d (state=%d)" % [landed, game.state])
				break
		else:
			await get_tree().process_frame
	await _wait_until(func() -> bool: return main.completion.is_open(), 6.0)
	await _wait(0.7)
	await _shot("10_route_complete")
	_log.append("touch auto-play landed=%d completed=%s score=%d" % [landed, main.completion.is_open(), game.score.score])
	if main.completion.is_open():
		await _click(_center(main.completion._menu_btn))
		await _wait_until(func() -> bool: return main.menu.visible and not main._busy, 5.0)
		await _shot("11_bonus_unlocked")
		if await _open_journey_screen():
			await _click(_center(main.journey_screen._bonus_btn))
		await _wait_until(func() -> bool: return main._route_id == "bonus" and main.game.is_running() and not main._busy, 5.0)
		await _wait(0.45)
		await _shot("12_bonus_start")
	_finish()


# ---------------------------------------------------------------------------
# Integration checks
# ---------------------------------------------------------------------------
func _check(name: String, cond: bool, detail: String = "") -> void:
	_checks += 1
	if cond:
		_log.append(("PASS  %s %s" % [name, detail]).strip_edges())
	else:
		_failures += 1
		_log.append(("FAIL  %s %s" % [name, detail]).strip_edges())
	if mode == "integration":
		_flush_log()


func _run_integration() -> void:
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	main.menu.refresh()
	await _wait(0.8)

	# Menu basics.
	_check("menu_visible_at_start", main.menu.visible and not main.hud.visible and not main.game.visible)
	main.journey_screen.refresh_texts()
	_check("bonus_locked_on_fresh_install", main.journey_screen._bonus_btn.disabled and not Save.bonus_unlocked())
	_check("menu_brand_text", main.menu._wordmark.text == "KROVOVI" and main.menu._subtitle.text == Loc.t("brand.subtitle") and main.menu._play_btn.text == Loc.t("menu.journey"))

	# Language switching updates the menu text immediately.
	var en_play := main.menu._play_btn.text
	Loc.toggle_language()
	await _frames(2)
	_check("language_switch_menu", main.menu._play_btn.text == Loc.t("menu.journey") and Loc.language == "bs" and main.menu._play_btn.text != en_play, "%s -> %s" % [en_play, main.menu._play_btn.text])
	Loc.toggle_language()
	await _frames(2)
	_check("language_switch_back", Loc.language == "en" and main.menu._play_btn.text == en_play)

	# Audio toggles persist and are respected by the Audio autoload.
	Save.set_value("music_on", true)
	_check("music_toggle_on", Audio.music_enabled())
	Save.set_value("music_on", false)
	_check("music_toggle_off", not Audio.music_enabled())
	Save.set_value("sfx_on", true)
	_check("sfx_toggle_on", Audio.sfx_enabled())
	Save.set_value("sfx_on", false)
	_check("sfx_toggle_off", not Audio.sfx_enabled())

	# Start Classic via the real Journey and Classic buttons.
	await _open_classic()
	var started := await _wait_until(func() -> bool: return main.game.is_running() and main.hud.visible and not main._busy, 4.0)
	_check("play_button_starts_run", started)
	await _wait(0.7)
	_check("tutorial_shown_first_run", main.hud._tutorial_on and main.hud._tutorial_label.text == Loc.t("tutorial.hold_release"))

	# Rapid tap: a very short hold still jumps (a tiny hop) and fails.
	var game := main.game
	_mouse(_field_pos(), true)
	await _frames(2)
	_mouse(_field_pos(), false)
	await _frames(2)
	_check("rapid_tap_launches_short_jump", game.state == Game.State.AIRBORNE and game._flight_dist < 1.9, "state=%d dist=%.2f" % [game.state, game._flight_dist])
	await _wait_until(func() -> bool: return main.game_over.is_open(), 6.0)
	_check("short_jump_ends_in_game_over", main.game_over.is_open())
	_check("short_message_matches_failed_jump", main.game_over._title.text == Loc.t("failure.too_short"))
	_check("zero_roofs_on_first_failure", main.game_over._progress.text == Loc.t("result.progress", [0, 12, 0]))
	_check("game_over_score_zero", main.game_over._score_value.text == "0")
	_check("tutorial_not_marked_after_failure", not Save.is_tutorial_done())

	# Play again, complete the tutorial with one perfect jump. (Wait for the card
	# pop-in to settle before reading button positions.)
	await _wait(0.5)
	await _click(_center(main.game_over._again_btn))
	var again_ok := await _wait_until(func() -> bool: return game.is_running() and main.hud.visible and game.state == Game.State.IDLE and not main._busy and not main.game_over.is_open(), 5.0)
	await _wait(0.3)
	_check("play_again_starts_fresh_run", again_ok and game.index == 0 and game.score.score == 0 and game.is_running())
	_check("tutorial_shown_again", main.hud._tutorial_on)

	# Interrupted touch / touch cancel aborts the charge without jumping.
	var touch_pos := _field_pos()
	_touch(0, touch_pos, true)
	await _frames(6)
	_check("touch_starts_charge", game.state == Game.State.CHARGING and game.charge_ratio() > 0.0)
	# A second finger must be ignored while the first is held.
	_touch(1, _to_window(Vector2(200, 700)), true)
	await _frames(2)
	_touch(1, _to_window(Vector2(200, 700)), false)
	await _frames(2)
	_check("second_touch_ignored", game.state == Game.State.CHARGING)
	_touch(0, touch_pos, false, true)
	await _frames(3)
	_check("touch_cancel_aborts_charge", game.state == Game.State.IDLE and game.charge_ratio() == 0.0 and Save.best_score() == 0)

	# Auto jump with the Space key -> perfect landing.
	var ok1 := await _auto_jump(true)
	await _frames(2)
	_check("space_jump_lands_perfect", ok1 and game.state == Game.State.PERFECT and game.score.score == 2, "state=%d score=%d" % [game.state, game.score.score])
	_check("tutorial_done_after_first_success", Save.is_tutorial_done() and not main.hud._tutorial_on and main.hud._tutorial_label.modulate.a < 1.0)
	_check("hud_roof_progress", main.hud._progress_jumps == 1 and main.hud._progress_total == 12)
	_check("hud_score_updated", main.hud._score_value.text == "2")
	_check("hud_best_live", main.hud._best_label.text.ends_with("2"))
	_check("perfect_hint_on_second_jump", main.game._hint == "hint.perfect")

	# Pause freezes the game clock while paused, and resume restores play.
	await _wait_until(func() -> bool: return game.state == Game.State.IDLE, 3.0)
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	_check("pause_button_opens_pause", main.pause_menu.is_open() and game.process_mode == Node.PROCESS_MODE_DISABLED)
	await _wait(0.35)
	var frozen_score := game.score.score
	_mouse(_field_pos(), true)
	var camera_before := game.camera.focus
	await _wait(0.35)
	_mouse(_field_pos(), false)
	_check("input_ignored_while_paused", game.state == Game.State.IDLE and game.process_mode == Node.PROCESS_MODE_DISABLED)
	await _click(_center(main.pause_menu._resume_btn))
	await _frames(2)
	_check("resume_restores_game", not main.pause_menu.is_open() and game.process_mode == Node.PROCESS_MODE_INHERIT)
	await _wait(0.6)
	await _wait_until(func() -> bool: return game.state == Game.State.IDLE, 2.0)
	_check("score_kept_after_resume", game.score.score == frozen_score)
	_check("no_phantom_jump_after_resume", game.index == 1, "index=%d" % game.index)
	# Keyboard input works again right after a mouse-driven pause/resume.
	_key(true)
	await _frames(6)
	_check("space_charge_after_pause_resume", game.state == Game.State.CHARGING and game.input.held_kind() == "key", "state=%d held=%s focus=%s" % [game.state, game.input.held_kind(), str(get_viewport().gui_get_focus_owner())])
	# Cancel the charge instead of releasing it, so the run continues.
	game.input.force_release()
	if game.state == Game.State.CHARGING:
		game._on_cancelled()
	_key(false)
	await _frames(2)
	_check("space_charge_cancelled_cleanly", game.state == Game.State.IDLE and game.index == 1 and game.is_running())

	# Focus loss auto-pauses a running game.
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	_check("focus_loss_auto_pauses", main.pause_menu.is_open() and game.process_mode == Node.PROCESS_MODE_DISABLED)
	await _click(_center(main.pause_menu._resume_btn))
	await _frames(2)
	_check("resume_after_focus_loss", not main.pause_menu.is_open() and game.process_mode == Node.PROCESS_MODE_INHERIT)

	# Losing focus while charging cancels the charge cleanly (no stuck pointer).
	# The fading pause overlay still intercepts clicks until it hides.
	await _wait_until(func() -> bool: return game.state == Game.State.IDLE and not main.pause_menu.visible, 3.0)
	var index_before := game.index
	# The synthetic clock runs much faster than InputController's wall clock.
	# Let the browser-style touch-to-mouse suppression expire before testing mouse.
	var mouse_ready_at := game.input._last_touch_ms + 650
	if Time.get_ticks_msec() < mouse_ready_at:
		OS.delay_msec(mouse_ready_at - Time.get_ticks_msec())
	_mouse(_field_pos(), true)
	await _frames(12)
	_check("charge_before_focus_loss", game.state == Game.State.CHARGING and game.charge_ratio() > 0.0)
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	_check("focus_loss_mid_charge_pauses_and_cancels", main.pause_menu.is_open() and game.state == Game.State.IDLE and game.charge_ratio() == 0.0)
	_mouse(_field_pos(), false)
	await _wait(0.35)
	await _click(_center(main.pause_menu._resume_btn))
	await _frames(4)
	await _wait(0.4)
	_check("resume_after_cancelled_charge_idle", game.state == Game.State.IDLE and game.index == index_before and not game.input.is_held())
	# A fresh charge after resume works normally.
	_mouse(_field_pos(), true)
	await _frames(6)
	_check("charge_works_after_resume", game.state == Game.State.CHARGING and game.charge_ratio() > 0.0)
	game.input.force_release()
	if game.state == Game.State.CHARGING:
		game._on_cancelled()
	await _frames(2)
	_check("abort_charge_returns_to_idle", game.state == Game.State.IDLE)

	# Pause -> Restart resets the run.
	await _wait(0.3)
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	await _wait(0.4)
	await _click(_center(main.pause_menu._restart_btn))
	var restarted := await _wait_until(func() -> bool: return game.is_running() and game.state == Game.State.IDLE and game.index == 0 and not main.pause_menu.is_open(), 5.0)
	_check("pause_restart_resets_run", restarted and game.score.score == 0 and main.hud._score_value.text == "0")

	# Pause -> Main menu.
	await _wait(0.6)
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	await _click(_center(main.pause_menu._menu_btn))
	var back := await _wait_until(func() -> bool: return main.menu.visible and not main.game.visible, 5.0)
	_check("pause_menu_returns_to_menu", back and not main.hud.visible)

	# Full route completion with real key presses, plus perfect boundaries.
	Save.set_value("tutorial_done", true, false)
	await _wait_until(func() -> bool: return not main._busy, 3.0)
	await _open_classic()
	var entered := await _wait_until(func() -> bool: return game.is_running() and game.state == Game.State.IDLE and main.hud.visible and not main._busy, 5.0)
	_check("entered_run_after_menu", entered, "running=%s busy=%s" % [str(game.is_running()), str(main._busy)])
	await _wait(0.3)
	_check("returning_player_has_no_tutorial", not main.hud._tutorial_on and not game._tutorial)
	var total_jumps := game.route_manager.jump_count()
	var expected_score := 0
	var expected_streak := 0
	var jump_log: Array[String] = []
	for j in total_jumps:
		var is_last := j == total_jumps - 1
		# Regression: clearing the last roof with a normal landing also finishes.
		var target := _target_ratio_for_perfect()
		if is_last:
			var normal_distance := game._next_center_distance() - 0.90
			target = game.tuning.charge_time_for_distance(normal_distance) / game.tuning.max_charge_time
		_key(true)
		await get_tree().process_frame
		var guard := 0
		while game.state == Game.State.CHARGING and guard < 200000:
			if game.charge_ratio() >= target:
				break
			await get_tree().process_frame
			guard += 1
		_key(false)
		await get_tree().process_frame
		var landed_state := await _wait_until(func() -> bool: return game.state == Game.State.PERFECT or game.state == Game.State.LANDING or game.state == Game.State.TEETER or game.state == Game.State.FALLING, 3.0)
		if is_last:
			expected_score += 1
			expected_streak = 0
			_check("final_main_landing_is_normal", game.state == Game.State.LANDING)
		else:
			expected_streak += 1
			var bonus := 0
			if expected_streak >= 3:
				bonus = 3
				expected_streak = 0
			expected_score += 2 + bonus
		jump_log.append("j%d:%s(s=%d)" % [j + 1, "P" if game.state == Game.State.PERFECT else ("N" if game.state == Game.State.LANDING else "X"), game.score.score])
		if not landed_state or (game.state != Game.State.PERFECT and game.state != Game.State.LANDING):
			break
		if j < total_jumps - 1:
			await _wait_until(func() -> bool: return game.state == Game.State.IDLE, 3.0)
	await _wait_until(func() -> bool: return main.completion.is_open(), 6.0)
	_check("full_route_completes", main.completion.is_open(), " ".join(jump_log))
	_check("full_route_score_math", game.score.score == expected_score and game.score.perfects == total_jumps - 1 and game.score.streak == expected_streak, "score=%d expected=%d perfects=%d streak=%d" % [game.score.score, expected_score, game.score.perfects, game.score.streak])
	_check("completion_shows_score", main.completion._score_value.text == str(expected_score))
	_check("completion_perfect_count", main.completion._perfect_label.text == Loc.t("complete.perfects", [total_jumps - 1, total_jumps]))
	_check("best_persisted", Save.best_score() == expected_score)
	_check("new_record_flagged", main.completion.is_open() and main.completion._record_chip.visible)
	_check("run_counted_as_completed", int(Save.get_value("route_completions")) == 1)

	# Replay from completion resets state instantly.
	await _wait(0.4)
	await _click(_center(main.completion._again_btn))
	var replay := await _wait_until(func() -> bool: return game.is_running() and game.index == 0 and game.score.score == 0 and not main.completion.is_open() and main.hud.visible and not main._busy, 5.0)
	_check("completion_replay_resets", replay)
	await _wait(0.5)

	# Returning to the menu and playing again keeps the best score.
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	await _click(_center(main.pause_menu._menu_btn))
	await _wait_until(func() -> bool: return main.menu.visible and not main.game.visible and not main._busy, 5.0)
	_check("menu_records_stay_separate", Save.best_score("main") == expected_score and main.menu._best_chip.value == Save.best_score("endless"))

	# Complete the bonus course through the actual menu and jump input, with an
	# independent record and persisted unlock.
	Save.load_data()
	main.menu.refresh()
	var journey_open := await _open_journey_screen()
	_check("bonus_unlock_survives_reload", journey_open and Save.bonus_unlocked() and not main.journey_screen._bonus_btn.disabled)
	await _click(_center(main.journey_screen._bonus_btn))
	var bonus_started := await _wait_until(func() -> bool: return main._route_id == "bonus" and game.is_running() and not main._busy, 5.0)
	var bonus_total := game.route_manager.jump_count()
	_check("bonus_starts_with_independent_score", bonus_started and bonus_total > 0 and bonus_total < total_jumps and game.score.score == 0 and Save.best_score("bonus") == 0)
	if bonus_started:
		for j in bonus_total:
			if not await _auto_jump(true):
				break
		await _wait_until(func() -> bool: return main.completion.is_open(), 6.0)
		_check("bonus_route_completes", main.completion.is_open() and game.index == bonus_total)
		_check("bonus_perfects_and_score", game.score.perfects == bonus_total and game.score.score == 2 * bonus_total + 3 * floori(float(bonus_total) / 3.0))
		var bonus_score := game.score.score
		Save.load_data()
		_check("separate_records_survive_reload", Save.best_score() == expected_score and Save.best_score("bonus") == bonus_score and bonus_score > 0)
		await _wait(0.45)
		await _click(_center(main.completion._menu_btn))
		await _wait_until(func() -> bool: return main.menu.visible and not main._busy, 5.0)

	# Repeated restart stability (10 quick cycles).
	for i in 10:
		await _wait_until(func() -> bool: return not main._busy, 3.0)
		await _wait(0.3)
		if main.menu.visible:
			await _open_classic()
		await _wait_until(func() -> bool: return game.is_running() and main.hud.visible and not main._busy, 4.0)
		await _frames(2)
		await _click(_center(main.hud._pause_btn))
		await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
		await _wait(0.3)
		await _click(_center(main.pause_menu._restart_btn))
		await _wait_until(func() -> bool: return game.is_running() and not main.pause_menu.is_open() and not main._busy, 4.0)
	await _wait(0.4)
	_check("repeated_restart_stable", game.is_running() and game.index == 0 and game.rooftops.size() == game.route_manager.roofs.size())
	await _run_journey_integration()
	_finish()


## Journey Mode through the real UI and real jump input: open the chapter,
## play First Paws with perfect holds, collect three stars, continue to level
## 2 from the result card, and check the progress survives a ledger reload.
func _run_journey_integration() -> void:
	var game := main.game
	await _click(_center(main.hud._pause_btn))
	await _wait_until(func() -> bool: return main.pause_menu.is_open(), 2.0)
	await _wait(0.3)
	await _click(_center(main.pause_menu._menu_btn))
	await _wait_until(func() -> bool: return main.menu.visible and not main._busy, 5.0)
	var opened := await _open_journey_screen()
	var screen := main.journey_screen
	_check("journey_screen_opens_on_level_1", opened and screen.selected_number == 1 and not screen._play_btn.disabled)
	await _click(_center(screen._play_btn))
	var started := await _wait_until(func() -> bool: return game.is_running() and game.route_id == "journey" and not main._busy, 5.0)
	_check("journey_level_1_starts_from_play", started and game.journey_level.id == &"sarajevo_01" and game.route_manager.jump_count() == 6)
	var landed := 0
	for j in 6:
		if not await _auto_jump(true):
			break
		landed += 1
	var done := await _wait_until(func() -> bool: return main.journey_result.is_open(), 6.0)
	_check("journey_level_1_completes_with_real_input", done and landed == 6 and game.index == 6, "landed=%d" % landed)
	_check("journey_perfect_run_scores_like_classic", game.score.perfects == 6 and game.score.score == 18, "score=%d perfects=%d" % [game.score.score, game.score.perfects])
	_check("journey_three_stars", JourneyBook.stars(Collection.journey(), "sarajevo_01") == 3 and main.journey_result._stars[2].earned)
	Collection.ledger.read()
	_check("journey_progress_persists", JourneyBook.is_unlocked(Collection.journey(), JourneyCatalog.level("sarajevo_02")) and JourneyBook.stars(Collection.journey(), "sarajevo_01") == 3)
	_check("journey_classic_records_untouched", Save.best_score("main") == Save.best_score())
	await _wait(0.6)
	await _click(_center(main.journey_result._next_btn))
	var next := await _wait_until(func() -> bool: return game.is_running() and game.journey_level != null and game.journey_level.id == &"sarajevo_02" and not main._busy, 5.0)
	_check("journey_next_level_button", next and game.route_manager.jump_count() == 8)


func _finish() -> void:
	if _done:
		return
	_done = true
	if mode == "integration":
		_log.append("")
		_log.append("%d checks, %d failed" % [_checks, _failures])
		_flush_log()
	for line in _log:
		print(line)
	print("AUTOPILOT_DONE mode=%s failures=%d" % [mode, _failures])
	await get_tree().process_frame
	await get_tree().process_frame
	TestExit.quit(self, 1 if _failures > 0 else 0)
