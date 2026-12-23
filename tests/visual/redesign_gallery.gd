extends Node
## Comprehensive visual QA gallery for KROVOVI: captures Home, Settings, Daily
## Gift, Shop, full-screen Wardrobe (Cities, Cats, Scarves, Trails), Journey
## atlases for all three cities (Sarajevo, Istanbul, Paris, collapsed & locked),
## Travel Journal, Gameplay (Sarajevo, Istanbul, Paris), Pause, and Game Over.
##
##   godot --path . --resolution 720x1280 --fixed-fps 60 res://tests/visual/redesign_gallery.tscn -- --lang=en --out=/abs/dir

var _out := "/tmp/krovovi_redesign_qa"
var _lang := "en"
var _main: Main


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			match kv[0]:
				"out": _out = kv[1]
				"lang": _lang = kv[1]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _settle(frames: int = 10) -> void:
	for i in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(12)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out.path_join(tag + ".png"))
		print("QA_SHOT ", tag, " ", img.get_width(), "x", img.get_height())


func _seed_progress() -> void:
	var next := Collection.ledger.state.duplicate(true)
	next["coins"] = 240
	for n in range(1, 21):
		var perf := 6 if n <= 4 else (3 if n <= 12 else 1)
		JourneyBook.record(next, JourneyCatalog.level("sarajevo_%02d" % n), {"completed": true, "score": 18, "perfects": perf, "streak": 3 if perf >= 3 else 1})
	for n in range(1, 21):
		var perf := 5 if n <= 5 else 2
		JourneyBook.record(next, JourneyCatalog.level("istanbul_%02d" % n), {"completed": true, "score": 16, "perfects": perf, "streak": 2})
	for n in range(1, 5):
		JourneyBook.record(next, JourneyCatalog.level("paris_%02d" % n), {"completed": true, "score": 16, "perfects": 4, "streak": 2})
	Collection.ledger.commit(next)
	Save.submit_run(47, 12, false, "endless")


func _run() -> void:
	Save.save_path = "user://krovovi_qa_redesign.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://krovovi_qa_redesign_ledger"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	_seed_progress()
	Loc.set_language(_lang)

	_main = preload("res://scenes/main/main.tscn").instantiate() as Main
	add_child(_main)
	await _settle(18)
	_main.menu.refresh()
	await _shot("01_home")
	var paris_state := Collection.ledger.state.duplicate(true)
	if not paris_state.owned.city.has("paris"):
		paris_state.owned.city.append("paris")
	if not paris_state.owned.cat.has("tabby"):
		paris_state.owned.cat.append("tabby")
	paris_state.selected.city = "paris"
	paris_state.selected.cat = "tabby"
	Collection.ledger.commit(paris_state)
	_main._refresh_collection()
	await _shot("01b_home_paris")
	var reset_state := Collection.ledger.state.duplicate(true)
	reset_state.selected.city = "sarajevo"
	reset_state.selected.cat = "black"
	Collection.ledger.commit(reset_state)
	_main._refresh_collection()

	_main.menu.settings_pressed.emit()
	await _shot("02_settings")
	_main.settings_screen.close_immediately()

	_main.menu.daily_gift_pressed.emit()
	await _shot("03_daily_gift")
	_main.daily_reward_screen.close_immediately()

	_main.menu.shop_pressed.emit()
	await _shot("04_shop")
	_main.shop_screen.close_immediately()

	_main.menu.collection_pressed.emit()
	await _settle(14)
	await _shot("05_collection_cities")
	_main.collection_screen._select_group("cat")
	await _settle(8)
	_main.collection_screen._select_item("tabby")
	await _shot("06_collection_cats_tabby")
	_main.collection_screen._select_group("scarf")
	await _shot("07_collection_scarves")
	_main.collection_screen._select_group("trail")
	await _settle(12)
	await _shot("08_collection_trails")
	_main.collection_screen.close_immediately()

	_main.menu.challenges_pressed.emit()
	await _settle(12)
	await _shot("08b_challenges")
	_main.challenge_screen._set_tab("stats")
	await _settle(8)
	await _shot("08c_statistics")
	_main.challenge_screen._set_tab("achievements")
	await _settle(8)
	await _shot("08d_milestones")
	_main.challenge_screen.close_immediately()

	_main._open_journey()
	await _settle(18)
	_main.journey_screen._select_city("sarajevo")
	await _settle(12)
	await _shot("09_journey_sarajevo")
	_main.journey_screen._toggle_sheet()
	await _shot("10_journey_sarajevo_collapsed")
	_main.journey_screen._toggle_sheet()
	_main.journey_screen._select_city("istanbul")
	await _settle(12)
	await _shot("11_journey_istanbul")
	_main.journey_screen._select_city("paris")
	await _settle(12)
	await _shot("12_journey_paris")
	_main.journey_screen._on_level_selected(8)
	await _shot("13_journey_paris_locked")
	_main.journey_screen.journal_pressed.emit()
	await _settle(12)
	await _shot("14_journal")
	_main.journal_screen.close_immediately()
	_main.journey_screen.close_immediately()

	_main._start_journey("sarajevo_01")
	await _settle(24)
	await _shot("15_gameplay_sarajevo")
	_main._start_journey("istanbul_01")
	await _settle(24)
	await _shot("16_gameplay_istanbul")
	_main._start_journey("paris_01")
	await _settle(24)
	await _shot("17_gameplay_paris")
	_main._open_pause()
	await _shot("18_pause")
	_main.pause_menu.close_immediately()
	_main.game.set_paused(false)
	_main._on_run_ended("fall", {"jumps": 5, "total_jumps": 12, "perfects": 3, "score": 13, "best": 21,
		"new_record": false, "failure_reason": "too_short", "coins_earned": 4})
	await _shot("19_game_over")
	_main.game_over.close_immediately()
	_main.game.abandon_run()

	TestExit.quit(self, 0)
