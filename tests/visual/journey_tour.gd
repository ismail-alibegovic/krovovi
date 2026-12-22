extends Node
## Journey Mode visual tour: renders the menu, the chapter screens for all
## three cities, representative levels (Sarajevo, Istanbul, Paris), the three
## finale cards and postcards, the travel journal and Bosnian strings with the
## real Main scene and an isolated save.
##
##   godot --path . --resolution 720x1560 res://tests/visual/journey_tour.tscn -- --out=/abs/dir

var out := "/tmp/krovovi_journey_tour"
var main: Main


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	Save.save_path = "user://krovovi_journey_tour.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.set_value("tutorial_done", true, false)
	Collection.ledger.path = "user://krovovi_journey_tour_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language("en")
	main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(main)
	_tour.call_deferred()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot_name])
	print("shot ", shot_name)


## Marks the first [param count] levels of [param city] cleared in the ledger.
func _seed(city: String, count: int) -> void:
	var next := Collection.ledger.state.duplicate(true)
	for n in range(1, count + 1):
		var level := JourneyCatalog.level("%s_%02d" % [city, n])
		JourneyBook.record(next, level, {"completed": true, "score": level.jump_count(), "perfects": 0, "streak": 0})
	Collection.ledger.commit(next)


func _finish_route() -> void:
	main.game.index = main.game.route_manager.jump_count()
	main.game._finish_run("complete", true)
	await _wait(1.6)


func _tour() -> void:
	await _wait(1.2)
	await _shot("01_menu")
	main._open_journey()
	await _wait(0.8)
	await _shot("02_chapter_fresh")

	# --- Sarajevo: the authored opening and the lantern milestone.
	for n in range(1, 6):
		if n > 1:
			_seed("sarajevo", n - 1)
		main._start_journey("sarajevo_%02d" % n)
		await _wait(1.4)
		await _shot("03_sarajevo_%02d" % n)
	_seed("sarajevo", 19)
	main._start_journey("sarajevo_20")
	await _wait(1.4)
	await _shot("04_sarajevo_20_finale")
	main.game.score.score = 17
	main.game.score.perfects = 4
	main.game.score.best_streak = 3
	await _finish_route()
	await _shot("05_result_sarajevo_finale")
	main._on_journey_action("postcard")
	await _wait(1.7)
	await _shot("06_postcard_sarajevo")
	main.postcard_screen.turn_over()
	await _wait(0.8)
	await _shot("07_postcard_sarajevo_back")
	main.postcard_screen.close_immediately()
	main.journey_result.close_immediately()

	# A cleared chapter passes the baton to Istanbul.
	await main._show_menu(true)
	await _wait(0.9)
	await _shot("08_chapter_istanbul")
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("09_journal_istanbul_sealed")
	main.journal_screen.close_immediately()
	main.journey_screen._select_city("sarajevo")
	main.journey_screen._on_level_selected(20)
	await _wait(0.4)
	await _shot("10_chapter_sarajevo_complete")
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("11_journal_sarajevo_complete")
	main.journal_screen.close_immediately()
	main.journey_screen.close_immediately()

	# --- Istanbul: domes, minarets, rain and the letter.
	main._start_journey("istanbul_01")
	await _wait(1.5)
	await _shot("12_istanbul_01")
	_seed("istanbul", 3)
	main._start_journey("istanbul_04")
	await _wait(1.5)
	await _shot("13_istanbul_04_rain")
	_seed("istanbul", 9)
	main._start_journey("istanbul_10")
	await _wait(1.5)
	await _shot("14_istanbul_10_storm")
	_seed("istanbul", 19)
	main._start_journey("istanbul_20")
	await _wait(1.5)
	await _shot("15_istanbul_20_finale")
	main.game.score.score = 17
	await _finish_route()
	await _shot("16_result_istanbul_finale")
	main._on_journey_action("postcard")
	await _wait(1.7)
	await _shot("17_postcard_istanbul")
	main.postcard_screen.close_immediately()
	main.journey_result.close_immediately()

	# Istanbul clears -> Paris opens; show its chapter.
	main.journey_screen.city = "istanbul"
	await main._show_menu(true)
	await _wait(0.9)
	if main.journey_screen.city != "paris":
		main.journey_screen._select_city("paris")
		await _wait(0.4)
	await _shot("18_chapter_paris")

	# --- Paris: Sacré-Cœur, Notre-Dame, the tower, leaves, snow and rain.
	_seed("paris", 1)
	main._start_journey("paris_02")
	await _wait(1.5)
	await _shot("19_paris_02_rain")
	_seed("paris", 2)
	main._start_journey("paris_03")
	await _wait(1.5)
	await _shot("20_paris_03_sacre_coeur")
	_seed("paris", 5)
	main._start_journey("paris_06")
	await _wait(1.5)
	await _shot("21_paris_06_snow")
	_seed("paris", 19)
	main._start_journey("paris_20")
	await _wait(1.5)
	await _shot("22_paris_20_finale")
	main.game.score.score = 17
	await _finish_route()
	await _shot("23_result_paris_finale")
	main._on_journey_action("postcard")
	await _wait(1.7)
	await _shot("24_postcard_paris")
	main.postcard_screen.turn_over()
	await _wait(0.8)
	await _shot("25_postcard_paris_back")
	main.postcard_screen.close_immediately()
	main.journey_result.close_immediately()

	await main._show_menu(true)
	await _wait(0.9)
	Loc.set_language("bs")
	main.journey_screen._select_city("istanbul")
	main.journey_screen._on_level_selected(12)
	await _wait(0.5)
	await _shot("26_chapter_bs_istanbul")
	main.journey_screen.journal_pressed.emit()
	await _wait(0.9)
	await _shot("27_journal_bs_istanbul")
	main.journal_screen.close_immediately()
	main.journey_screen.close_immediately()
	await _wait(0.5)
	await _shot("28_menu_after")
	TestExit.quit(self, 0)
