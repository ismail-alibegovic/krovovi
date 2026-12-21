extends Node
## UI gallery: opens every screen of the real Main scene with a throwaway save
## and captures it, for UI/UX review across languages and aspect ratios.
##
##   godot --fixed-fps 60 --path . --resolution 720x1280 res://tests/visual/ui_gallery.tscn -- \
##       --lang=bs --out=/abs/dir
##
## Prints UI_GALLERY {json}; exits 1 if a screen fails to open or capture.
## Captures need a display (Xvfb works); headless runs only check the flow.
class GalleryMain extends Main:
	func _auto_pause() -> void:
		pass

var main: Main
var out := ""
var lang := "en"
var capture := false
var errors: Array[String] = []
var shots: Array[String] = []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"out": out = kv[1]
			"lang": lang = kv[1]
	capture = DisplayServer.get_name() != "headless" and not out.is_empty()
	if capture:
		DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _settle(seconds: float = 0.7) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot(tag: String, ok: bool = true) -> void:
	if not ok:
		errors.append("not open: " + tag)
	await _settle()
	shots.append(tag)
	if not capture:
		return
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if im == null or im.save_png(out.path_join("%02d-%s.png" % [shots.size(), tag])) != OK:
		errors.append("capture " + tag)


func _run() -> void:
	Save.save_path = "user://ui_gallery.cfg"
	Save.reset_all()
	Collection.ledger.path = "user://ui_gallery_inventory"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Loc.set_language(lang)
	seed(4242)
	main = GalleryMain.new()
	add_child(main)
	await _settle(1.2)
	await _shot("menu")

	main.menu.collection_pressed.emit()
	var screen := main.collection_screen
	await _shot("collection-city", screen.is_open())
	screen._move(1)
	await _shot("collection-city-locked", screen.current_item == "istanbul")
	screen._select_group("cat")
	await _shot("collection-cat", screen.is_open())
	screen._select_group("scarf")
	await _shot("collection-scarf", screen.is_open())
	screen.close_immediately()

	main.menu.challenges_pressed.emit()
	var ch := main.challenge_screen
	await _shot("challenges", ch.is_open())
	ch._set_tab("stats")
	await _shot("challenges-stats")
	ch._set_tab("achievements")
	await _shot("challenges-achievements")
	ch.online_requested.emit()
	await _shot("online", main.online_screen.is_open())
	main.online_screen.close_immediately()
	ch.close_immediately()

	main.ad_lab.present()
	await _shot("test-shop", main.ad_lab.is_open())
	main.ad_lab.close_immediately()

	await main._start_run()
	await _shot("hud-classic-start", main.hud.visible)
	main._open_pause()
	await _shot("pause", main.pause_menu.is_open())
	main.pause_menu.close_immediately()
	main.game.set_paused(false)
	main._on_run_ended("fall", {"jumps": 4, "total_jumps": 12, "perfects": 2, "score": 9, "best": 14,
		"new_record": false, "failure_reason": "too_short", "coins_earned": 3})
	await _shot("game-over", main.game_over.is_open())
	main.game_over.close_immediately()
	main._on_run_ended("fall", {"jumps": 7, "total_jumps": 12, "perfects": 5, "score": 21, "best": 21,
		"new_record": true, "failure_reason": "too_far", "coins_earned": 6})
	await _shot("game-over-record", main.game_over.is_open())
	main.game_over.close_immediately()
	main._on_run_ended("complete", {"jumps": 12, "total_jumps": 12, "perfects": 12, "score": 36, "best": 36,
		"new_record": true, "coins_earned": 12})
	await _shot("route-complete", main.completion.is_open())
	main.completion.close_immediately()
	main.game.abandon_run()

	main._route_id = "endless"
	await main._start_run(true)
	await _settle(0.5)
	await _shot("hud-endless", main.hud.visible)
	var summary := {"jumps": 23, "total_jumps": 0, "perfects": 9, "score": 58, "best": 58, "new_record": true,
		"failure_reason": "missed_edge", "coins_earned": 11, "seed": 4242, "mode": "endless", "city": "sarajevo"}
	main._on_run_ended("fall", summary)
	await _shot("endless-game-over", main.game_over.is_open())
	main._on_result_action("share")
	await _shot("share-story", main.share_screen.is_open())
	main.share_screen._action("format")
	await _shot("share-square", main.share_screen.is_open())
	main.share_screen.close_immediately()
	main.game_over.close_immediately()
	main.game.abandon_run()

	print("UI_GALLERY ", JSON.stringify({"lang": lang, "size": get_viewport().get_visible_rect().size,
		"shots": shots.size(), "error": errors}))
	TestExit.quit(self, 0 if errors.is_empty() else 1)
