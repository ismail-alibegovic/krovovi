extends Node
## Deterministic scene-level integration test for all 5 Sarajevo 2.0 levels:
##   - Level 1: first-jump fading guide, actionable miss coaching, instant free
##     retry, completion & keepsake unlock, zero legacy record mutation
##   - Level 2: off-center precision Copper Charm collection (3/3)
##   - Level 3: Roof Flow activation (tier >= 3, cat aura, surge points)
##   - Level 4: one-thumb diamond branch toggle (Safe default -> Risk★),
##     shortcut charm collection, and clean convergence
##   - Level 5: interactive Night Bazaar Lanterns (5/5 including Risk branch
##     lantern), diorama warmth progression, and Sebilj finale keepsake
##   - EN/BS language switch & reduced-motion safety across V2 UI

var checks := 0
var failures := 0
var _main: Main


func _check(cond: bool, desc: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error("V2_INTEGRATION FAIL: " + desc)


func _ready() -> void:
	_run.call_deferred()


func _step_frames(n: int = 1) -> void:
	for _i in n:
		await get_tree().process_frame


func _perform_jump_to(target_point: Vector2) -> void:
	var g := _main.game
	var from := g.current_ground
	var dist := from.distance_to(target_point)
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


func _wait_result() -> void:
	var safety := 0
	while not _main.v2_result_screen.is_open() and safety < 240:
		await get_tree().process_frame
		safety += 1


func _run() -> void:
	ChargeTimer.use_wall_clock = false
	Save.save_path = "user://krovovi_v2_integ.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.submit_run(25, 7, true, "main")
	Collection.ledger.path = "user://krovovi_v2_integ_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language("en")

	_main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(_main)
	await _step_frames(4)

	# 1. Open Sarajevo 2.0 chapter screen & test local cat naming.
	_main.menu.v2_pressed.emit()
	await _step_frames(4)
	_check(_main.v2_chapter_screen.is_open(), "V2 chapter screen opens from MainMenu")
	Collection.set_v2_cat_name("Ćiro")
	Collection.ledger.read()
	_check(Collection.v2_cat_name() == "Ćiro", "Local cat name persists across reload")

	# 2. Level 1 — First Paws: fading guide, intentional short miss + coaching + instant retry, then clear.
	_main._start_v2("v2_sarajevo_01", true)
	await _step_frames(4)
	_check(_main.game.route_id == "v2" and _main.game.v2_level.id == "v2_sarajevo_01", "Level 1 starts in v2 mode")
	_check(absf(_main.game._v2_guide_alpha() - 1.0) < 0.01, "Level 1 Jump 0 guide alpha is 1.0")
	_check(_main.hud.v2_bar.visible and not _main.hud._progress_label.visible, "V2 HUD bar replaces plain counter")

	# Intentional short fall to verify actionable miss coaching + instant free retry.
	_main.game.input.last_press_pos = Vector2.INF
	_main.game.input.pressed.emit()
	await _step_frames(2)
	_main.game.input.released.emit()
	await _wait_result()
	_check(_main.v2_result_screen.is_open() and _main.v2_result_screen.mode == "fall", "Fall opens V2ResultScreen")
	_check(_main.v2_result_screen._coach_note.text == Loc.t("v2.coach.too_short"), "Short miss shows actionable coaching tip")
	_main._on_v2_result_action("primary")
	await _step_frames(4)
	_check(_main.game.is_running() and _main.game.index == 0 and not _main.v2_result_screen.is_open(), "Instant free retry returns cleanly to Roof 0")

	# Complete all 5 jumps of Level 1 and verify guide fade.
	var expected_alphas := [1.0, 0.55, 0.25, 0.0, 0.0]
	for j in _main.game.v2_level.jump_count():
		_check(absf(_main.game._v2_guide_alpha() - expected_alphas[j]) < 0.01, "Lv1 jump %d guide alpha matches fade" % j)
		await _perform_jump_to(_main.game._next_roof().landing_center)
	await _wait_result()
	_check(_main.v2_result_screen.is_open() and _main.v2_result_screen.mode == "complete", "Lv1 completes cleanly")
	_check("Ćiro" in _main.v2_result_screen._title.text, "Completion celebrates named cat")
	_check(V2Book.stars(Collection.v2(), "v2_sarajevo_01") == 3, "Lv1 earned 3 stars")
	_check(V2Book.has_keepsake(Collection.v2(), "warm_tile"), "Lv1 unlocked warm_tile keepsake")
	_check(Save.best_score("main") == 25 and JourneyBook.total_stars(Collection.journey()) == 0, "Legacy Classic & Journey completely untouched")

	# 3. Level 2 — The Hidden Charm: take the narrow Charm Route ★ branch + off-center charm!
	_main._start_v2("v2_sarajevo_02", true)
	await _step_frames(4)
	var lv2 := _main.game.v2_level
	for j in lv2.jump_count():
		if _main.game.has_v2_branch_choice():
			_main.game.set_v2_branch(true)
		var next_step_i := j + 1
		var target := _main.game._next_roof().landing_center
		for c: Dictionary in _main.game._v2_collectibles:
			if int(c.step_index) == next_step_i and bool(c.on_alt) == _main.game.is_v2_alt_selected():
				target = c.ground as Vector2
				break
		await _perform_jump_to(target)
	await _wait_result()
	_check(_main.game._v2_collectibles_got == 2, "Lv2 collected both the Hidden Charm and off-center charm")
	_check(V2Book.stars(Collection.v2(), "v2_sarajevo_02") == 3, "Lv2 earned 3 stars")
	_check(V2Book.has_keepsake(Collection.v2(), "copper_charm"), "Lv2 unlocked copper_charm keepsake")

	# 4. Level 3 — Above the Mahala: choose High Terrace elevation sequence + ignite Roof Flow!
	_main._start_v2("v2_sarajevo_03", true)
	await _step_frames(4)
	var saw_flow := false
	for j in _main.game.v2_level.jump_count():
		if _main.game.has_v2_branch_choice():
			_main.game.set_v2_branch(true)
		await _perform_jump_to(_main.game._next_roof().landing_center)
		if _main.game.v2_flow.is_active() and _main.game.cat.flow_tier >= 3:
			saw_flow = true
	await _wait_result()
	_check(saw_flow, "Lv3 ignited active Roof Flow & cat Flow aura")
	_check(_main.game._v2_collectibles_got == 1, "Lv3 collected High Terrace charm")
	_check(V2Book.stars(Collection.v2(), "v2_sarajevo_03") == 3, "Lv3 earned 3 stars")
	_check(V2Book.has_keepsake(Collection.v2(), "golden_feather"), "Lv3 unlocked golden_feather keepsake")

	# 5. Level 4 — The Missing Pieces: plan BOTH forks + off-center pocket for all 3 charms!
	_main._start_v2("v2_sarajevo_04", true)
	await _step_frames(4)
	var toggled_count := 0
	for j in _main.game.v2_level.jump_count():
		if _main.game.has_v2_branch_choice():
			_check(not _main.game.is_v2_alt_selected(), "Branch defaults to Direct roof before selection")
			_check(_main.hud.v2_bar._branch_bar.visible, "Thumb branch bar visible on branching step")
			_check(_main.game.set_v2_branch(true), "Switching to Charm Route ★ branch succeeds")
			_check(_main.game.is_v2_alt_selected(), "Alt branch selected")
			toggled_count += 1
		var next_step_i := j + 1
		var target := _main.game._next_roof().landing_center
		for c: Dictionary in _main.game._v2_collectibles:
			if int(c.step_index) == next_step_i and bool(c.on_alt) == _main.game.is_v2_alt_selected():
				target = c.ground as Vector2
				break
		await _perform_jump_to(target)
	await _wait_result()
	_check(toggled_count == 2, "Lv4 presented 2 diamond branch forks")
	_check(_main.game._v2_branches_taken == 2, "Both Charm Route ★ branches recorded")
	_check(_main.game._v2_collectibles_got == 3, "All 3 Missing Pieces collected (2 forks + 1 off-center)")
	_check(V2Book.stars(Collection.v2(), "v2_sarajevo_04") == 3, "Lv4 earned 3 stars")

	# 6. Level 5 — Light of Baščaršija: choose both Lantern Roof forks -> 5/5 lanterns + Sebilj finale!
	_main._start_v2("v2_sarajevo_05", true)
	await _step_frames(4)
	var lv5_forks := 0
	for j in _main.game.v2_level.jump_count():
		if _main.game.has_v2_branch_choice():
			_main.game.set_v2_branch(true)
			lv5_forks += 1
		await _perform_jump_to(_main.game._next_roof().landing_center)
	await _wait_result()
	_check(lv5_forks == 2, "Lv5 presented 2 route-dependent lantern forks")
	_check(_main.game._v2_lanterns_lit == 5, "Lv5 lit all 5 Baščaršija lanterns")
	_check(_main.game._v2_overlay.sebilj_arrived, "Lv5 triggered Sebilj pavilion arrival")
	_check(V2Book.stars(Collection.v2(), "v2_sarajevo_05") == 3, "Lv5 earned 3 stars")
	_check(V2Book.has_keepsake(Collection.v2(), "sebilj_lantern"), "Lv5 unlocked sebilj_lantern keepsake")
	_check(V2Book.total_stars(Collection.v2()) == 15, "All 15/15 Sarajevo Puzzle stars earned")

	# 7. Language switch (BS) & reduced motion verification.
	Loc.set_language("bs")
	Save.set_value("reduced_motion", true, false)
	_main.v2_result_screen.refresh_texts()
	_check("Bravo, Ćiro!" == _main.v2_result_screen._title.text, "BS localized named celebration renders cleanly")
	_main.v2_result_screen.close_immediately()
	_main.v2_chapter_screen.show_chapter()
	await _step_frames(4)
	_check(_main.v2_chapter_screen._heading.text == "Sarajevske zagonetke", "BS puzzle chapter heading renders cleanly")

	# Final legacy zero-regression check.
	_check(Save.best_score("main") == 25, "Classic record still 25 after full 5-level puzzle playthrough")
	_check(JourneyBook.total_cleared(Collection.journey()) == 0, "Legacy Journey still 0 cleared")

	print("V2_INTEGRATION: %d checks, %d failed" % [checks, failures])
	await TestExit.quit(self, 0 if failures == 0 else 1)
