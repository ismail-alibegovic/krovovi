extends Node
## Journey Mode visual tour: renders the menu, the chapter screen, the start of
## every Sarajevo level, the star card, the postcard reveal and the journal
## with the real Main scene and an isolated save.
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


func _tour() -> void:
	await _wait(1.2)
	await _shot("01_menu")
	main._open_journey()
	await _wait(0.8)
	await _shot("02_chapter_fresh")
	for n in range(1, 6):
		var level := JourneyCatalog.level("sarajevo_%02d" % n)
		var next := Collection.ledger.state.duplicate(true)
		if n > 1:
			JourneyBook.record(next, JourneyCatalog.level("sarajevo_%02d" % (n - 1)), {"completed": true, "score": 8 + n, "perfects": 2 + n % 3, "streak": n % 4})
			Collection.ledger.commit(next)
		main._start_journey(String(level.id))
		await _wait(1.4)
		await _shot("1%d_level_%d_start" % [n, n])
	main.game.score.score = 16
	main.game.score.perfects = 6
	main.game.score.best_streak = 3
	main.game.index = main.game.route_manager.jump_count()
	main.game._finish_run("complete", true)
	await _wait(1.6)
	await _shot("20_result_finale")
	main._on_journey_action("postcard")
	await _wait(0.9)
	await _shot("21_postcard")
	main.postcard_screen.close_immediately()
	await main._show_menu(true)
	await _wait(0.8)
	main.journey_screen._on_level_selected(3)
	await _wait(0.3)
	await _shot("22_chapter_progress")
	main.journal_screen.show_journal()
	await _wait(0.8)
	await _shot("23_journal")
	main.journal_screen.close_immediately()
	main.journey_screen.close_immediately()
	await _wait(0.5)
	await _shot("24_menu_after")
	Loc.set_language("bs")
	main.journey_screen.show_screen()
	await _wait(0.8)
	await _shot("25_chapter_bs")
	TestExit.quit(self, 0)
