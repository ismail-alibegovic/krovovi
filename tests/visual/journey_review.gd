extends Node
## Creative-review gallery for the Journey slice. Drives the real Main scene
## with real Space-key jumps (isolated save) and captures every Journey screen:
## menu, chapter, level cards, in-game HUD, the star animation frame by frame,
## falls, the journal, the postcard and the Bosnian versions. Writes an
## index.html next to the PNGs.
##
##   godot --path . --resolution 720x1561 res://tests/visual/journey_review.tscn -- --out=/abs/dir

var out := "/tmp/krovovi_journey_review"
var main: Main
var game: Game
var _shots: Array[Array] = [] # [file, section, caption]
var _section := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	Save.save_path = "user://krovovi_journey_review.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://krovovi_journey_review_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language("en")
	main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	game = main.game
	_tour.call_deferred()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _wait_until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > timeout:
			return false
	return true


func _shot(file: String, caption: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, file])
	_shots.append([file, _section, caption])
	print("shot ", file)


func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	ev.pressed = pressed
	Input.parse_input_event(ev)


## One real jump: hold Space until the charge reaches the distance to the
## next landing centre (plus [param overshoot] ground units), then release.
## Optional shots mid-charge, mid-air and on landing.
func _jump(overshoot: float = 0.0, prefix: String = "", caption: String = "") -> void:
	await _wait_until(func() -> bool: return game.is_running() and game.state == Game.State.IDLE, 6.0)
	var tuning := game.tuning
	var target := clampf(tuning.charge_time_for_distance(game._next_center_distance() + overshoot) / tuning.max_charge_time, 0.0, 1.0)
	_key(true)
	var charge_taken := prefix == ""
	while game.charge_ratio() < target - 0.002:
		await get_tree().process_frame
		if not charge_taken and game.charge_ratio() >= target * 0.6:
			charge_taken = true
			await _shot(prefix + "a_charging", caption + " — charging (hold)")
	_key(false)
	if prefix != "":
		await _wait_until(func() -> bool: return game.state != Game.State.AIRBORNE or game._flight_t >= game._flight_time * 0.45, 2.0)
		await _shot(prefix + "b_airborne", caption + " — in the air")
		await _wait_until(func() -> bool: return game.state in [Game.State.PERFECT, Game.State.LANDING, Game.State.TEETER, Game.State.FALLING], 2.0)
		await _wait(0.12)
		await _shot(prefix + "c_landing", caption + " — landing feedback")


func _play_level(level_id: String) -> void:
	main.journey_screen.close_immediately()
	main._start_journey(level_id)
	await _wait_until(func() -> bool: return game.is_running() and not main._busy, 5.0)
	await _wait(0.9)


func _seed_clear(level_id: String, score: int, perfects: int, streak: int) -> void:
	var next := Collection.ledger.state.duplicate(true)
	JourneyBook.record(next, JourneyCatalog.level(level_id), {"completed": true, "score": score, "perfects": perfects, "streak": streak})
	Collection.ledger.commit(next)


# ---------------------------------------------------------------------------
# Tour
# ---------------------------------------------------------------------------
func _tour() -> void:
	await _wait(1.4)
	_section = "1. Main menu"
	await _shot("01_menu_fresh", "Main menu, fresh install: Endless + Journey, Journey star progress line")

	_section = "2. Journey chapter selection"
	main._open_journey()
	await _wait(0.9)
	await _shot("02_chapter_fresh", "Chapter screen, fresh: level 1 current (pulsing ring), 2–20 locked")

	_section = "3. Level cards"
	await _shot("03_card_level1_fresh", "Level 1 card: story, three objectives, Play")
	main.journey_screen._on_level_selected(2)
	await _wait(0.3)
	await _shot("04_card_level2_locked", "Locked level card: 'Finish level 1 to open', Play disabled")
	main.journey_screen._on_level_selected(5)
	await _wait(0.3)
	await _shot("05_card_level5_locked_milestone", "Milestone level (5) while locked")

	_section = "6. Travel journal"
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("06_journal_fresh_sealed", "Journal on a fresh save: empty stamps, sealed postcard slot")
	main.journal_screen.close_immediately()

	# --- First Paws with the first-run tutorial, real input, all Perfect.
	_section = "4. In-game (HUD, objectives, feedback)"
	main.journey_screen._on_level_selected(1)
	await _play_level("sarajevo_01")
	await _shot("10_l1_start_tutorial", "First Paws start, first-run tutorial hint. NOTE: objectives are not shown in-game today")
	await _jump(0.0, "11_l1_jump1_", "First Paws jump 1")
	await _jump(0.0, "12_l1_jump2_", "First Paws jump 2 (hint, Perfect banner)")
	await _jump(0.0, "13_l1_jump3_", "First Paws jump 3 (third Perfect: streak bonus)")
	for i in 3:
		await _jump()

	_section = "5. Level completion and star animation"
	await _wait_until(func() -> bool: return main.journey_result.is_open(), 6.0)
	for t: float in [0.05, 0.4, 0.62, 0.84, 1.1, 1.6, 2.6]:
		await _wait_until(func() -> bool: return main.journey_result._star_clock >= t, 4.0)
		await _shot("20_result_l1_t%04d" % int(t * 1000.0), "Star animation, First Paws 3 new stars, t = %.2f s" % t)

	# --- Level 2: a deliberate overshoot to show the Journey fall card.
	main._on_journey_action("next")
	await _wait_until(func() -> bool: return game.is_running() and not main._busy and game.journey_level.number == 2, 5.0)
	await _wait(0.9)
	_section = "4. In-game (HUD, objectives, feedback)"
	await _shot("14_l2_start", "Above the Mahala start (narrow townhouse next)")
	await _jump(0.0, "15_l2_jump1_", "Above the Mahala jump 1")
	await _jump(3.0)
	await _wait_until(func() -> bool: return main.journey_result.is_open(), 6.0)
	await _wait(0.8)
	_section = "5. Level completion and star animation"
	await _shot("21_l2_fall_card", "Journey fall: stays on the Journey card with the level, progress and Try again")

	# --- Levels 2-4 completed with mixed stars, level starts for 3-5.
	_seed_clear("sarajevo_02", 12, 4, 2)
	_seed_clear("sarajevo_03", 12, 3, 1)
	_seed_clear("sarajevo_04", 14, 2, 1)
	_section = "4. In-game (HUD, objectives, feedback)"
	for n in [3, 4, 5]:
		main.journey_result.close_immediately()
		await _play_level("sarajevo_%02d" % n)
		await _shot("1%d_l%d_start" % [n + 3, n], "%s start" % JourneyCatalog.level("sarajevo_%02d" % n).title())
	# Level 5 is the lantern milestone, played for real.
	await _jump(0.0, "19_l5_jump1_", "Lanterns over Baščaršija jump 1")
	for i in 8:
		await _jump()
	await _wait(0.6)
	await _shot("19d_l5_destination", "Milestone: a lantern glows on the last roof")
	await _jump()
	await _wait(0.5)
	await _shot("19e_l5_arrival", "Milestone: the lantern lifts away as the cat arrives")
	_section = "5. Level completion and star animation"
	await _wait_until(func() -> bool: return main.journey_result.is_open(), 6.0)
	await _wait(1.2)
	await _shot("22_result_l5_milestone", "Milestone card: next level offered, no postcard yet")

	# Seed 5-19 as cleared, then play the Sarajevo finale (level 20) for real.
	for n in range(5, 20):
		_seed_clear("sarajevo_%02d" % n, 10, 2, 1)
	main.journey_result.close_immediately()
	await _play_level("sarajevo_20")
	await _shot("19f_l20_start", "A Letter from Sarajevo start")
	await _jump(0.0, "19g_l20_jump1_", "A Letter from Sarajevo jump 1")
	for i in 8:
		await _jump()
	await _wait(0.6)
	await _shot("19h_l20_destination", "Finale: the letter waits on the last roof")
	await _jump()
	await _wait(0.5)
	await _shot("19i_l20_arrival", "Finale: the letter lifts away as the cat arrives")
	_section = "5. Level completion and star animation"
	await _wait_until(func() -> bool: return main.journey_result.is_open(), 6.0)
	await _wait(2.6)
	await _shot("22_result_l20_finale", "Finale card: chapter complete, postcard announcement")

	_section = "7. Sarajevo postcard"
	main._on_journey_action("postcard")
	await _wait(1.0)
	await _shot("30_postcard_reveal", "Postcard reveal after the finale ('Keep it in the journal')")
	main.postcard_screen.turn_over()
	await _wait(0.8)
	await _shot("30b_postcard_back", "Postcard back: the handwritten letter, stamp and postmark")
	main.postcard_screen.close_immediately()

	# A plain one-star completion card for contrast (replay of level 3).
	main.journey_result.close_immediately()
	await _play_level("sarajevo_03")
	game.score.score = 10
	game.score.perfects = 0
	game.score.best_streak = 0
	game.index = game.route_manager.jump_count()
	game._finish_run("complete", true)
	await _wait(2.6)
	_section = "5. Level completion and star animation"
	await _shot("23_result_l3_replay_no_new", "Replay result with no new star (Golden Hour, earlier 2 stars kept)")

	_section = "3. Level cards"
	await main._show_menu(true)
	await _wait(0.9)
	await _shot("07_chapter_complete", "Sarajevo chapter after all twenty levels (stars per stop)")
	for n in [1, 2, 3, 4, 5, 10, 15, 20]:
		main.journey_screen._on_level_selected(n)
		await _wait(0.35)
		await _shot("08_card_level%d" % n, "Level %d card with earned stars and best" % n)

	_section = "6. Travel journal"
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("31_journal_complete", "Journal after the chapter: twenty stamps, postcard collected")
	main.journal_screen._scroll.scroll_vertical = 2000
	await _wait(0.4)
	await _shot("31b_journal_postcard", "Journal, lower half: memories and the taped postcard")
	main.journal_screen.open_postcard.emit("sarajevo_letter")
	await _wait(1.0)
	_section = "7. Sarajevo postcard"
	await _shot("32_postcard_from_journal", "Postcard opened from the journal ('Close')")
	main.postcard_screen.close_immediately()
	main.journal_screen.close_immediately()
	main.journey_screen.close_immediately()
	await _wait(0.6)
	_section = "1. Main menu"
	await _shot("09_menu_progress", "Main menu with Journey progress")

	_section = "8. Bosnian"
	Loc.set_language("bs")
	main.journey_screen.show_screen()
	main.journey_screen._on_level_selected(3)
	await _wait(0.9)
	await _shot("40_bs_chapter", "Chapter screen in Bosnian")
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("41_bs_journal", "Journal in Bosnian")
	main.journal_screen.open_postcard.emit("sarajevo_letter")
	await _wait(1.0)
	await _shot("42_bs_postcard", "Postcard in Bosnian")
	main.postcard_screen.turn_over()
	await _wait(0.8)
	await _shot("43_bs_postcard_back", "Postcard back in Bosnian")
	Loc.set_language("en")
	_write_index()
	TestExit.quit(self, 0)


func _write_index() -> void:
	_shots.sort_custom(func(a: Array, b: Array) -> bool: return a[1] + a[0] < b[1] + b[0])
	var html := "<!doctype html><meta charset=utf-8><title>KROVOVI Journey V2 review</title>"
	html += "<style>body{background:#111a2e;color:#f4e9d7;font:15px -apple-system,sans-serif;margin:24px}h2{color:#f4c77d;margin-top:40px}"
	html += ".g{display:flex;flex-wrap:wrap;gap:18px}figure{margin:0;width:300px}img{width:300px;border-radius:12px;border:1px solid #344563}figcaption{margin-top:6px;opacity:.85}</style>"
	html += "<h1>KROVOVI · Journey V2 · Sarajevo 1–20</h1><p>Rendered by tests/visual/journey_review.gd at 720×1561 (iPhone 15 Pro aspect) with real jumps.</p>"
	var current := ""
	for s in _shots:
		if s[1] != current:
			if current != "":
				html += "</div>"
			current = s[1]
			html += "<h2>%s</h2><div class=g>" % current
		html += "<figure><a href='%s.png'><img src='%s.png'></a><figcaption><b>%s</b><br>%s</figcaption></figure>" % [s[0], s[0], s[0], s[2]]
	html += "</div>"
	var f := FileAccess.open(out + "/index.html", FileAccess.WRITE)
	f.store_string(html)
	f.close()
