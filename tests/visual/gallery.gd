extends Node
## Visual review gallery: renders every major screen to PNG at a portrait
## resolution so redesigns can be compared before/after.
##
##   Godot --path . --resolution 720x1280 res://tests/visual/gallery.tscn -- --out=res://docs/m55/after --size=720x1280
##
## Needs a real window (no --headless: the dummy renderer produces no pixels).
## Uses an isolated save and inventory, never the player's data. Written to
## run against older builds too (every newer hook is feature-tested).

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
var out_dir := "res://docs/m55/after"
var main: Main
var only := ""
var _allow_pause := false


func _process(_delta: float) -> void:
	# The capture window may lose focus; ignore the resulting auto-pause.
	if main != null and not _allow_pause and main.pause_menu.is_open():
		main._resume()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	Save.save_path = "user://krovovi_gallery.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.mark_tutorial_done()
	Collection.ledger.path = "user://gallery_inventory"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Collection.ledger.path + slot))
	Collection.ledger.read()
	Collection.ledger.settle(Collection.reserve_run(), 140)
	Loc.set_language("en")
	main = MAIN_SCENE.instantiate() as Main
	add_child(main)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(name: String) -> void:
	if not only.is_empty() and not name.contains(only):
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir.path_join(name + ".png")))
	print("gallery ", name)


func _set_city(city: String) -> void:
	# In-memory only: the gallery inventory is a throwaway file.
	Collection.ledger.state.selected.city = city
	if not Collection.ledger.state.owned.city.has(city):
		Collection.ledger.state.owned.city.append(city)


func _run() -> void:
	await _wait(1.2)
	await _shot("01_menu")
	if main.has_method("open_page"):
		main.call("open_page", "settings")
		await _wait(0.7)
		await _shot("02_settings")
		main.call("open_page", "home")
		await _wait(0.3)
	main.menu.collection_pressed.emit()
	await _wait(0.8)
	await _shot("03_collection_worlds")
	var screen = main.collection_screen
	if screen.has_method("_select_group"):
		screen.call("_select_group", "cat")
		await _wait(0.6)
		await _shot("04_collection_cats")
		screen.call("_select_group", "scarf")
		await _wait(0.6)
		await _shot("05_collection_wardrobe")
		if screen.has_method("_on_use_pressed"):
			screen.call("_select_group", "cat")
			screen.call("_pick", "tuxedo")
			screen.call("_on_use_pressed")
			await _wait(0.5)
			await _shot("07_collection_confirm")
			screen._confirm._yes.pressed.emit()
			await _wait(0.35)
			await _shot("08_collection_unlocked")
	if screen.has_method("close_immediately"):
		screen.call("close_immediately")
	if main.has_method("open_page"):
		main.call("open_page", "home")
	main.menu.challenges_pressed.emit()
	await _wait(0.8)
	await _shot("06_challenges")
	main.challenge_screen.close_immediately()
	if main.has_method("open_page"):
		main.call("open_page", "home")
	await _wait(0.4)
	# Gameplay shots use Midnight with the default scarf.
	Collection.ledger.state.selected.cat = "black"
	Collection.ledger.state.selected.scarf = "dusk"
	for city in ["sarajevo", "istanbul", "paris"]:
		_set_city(city)
		main._route_id = "endless"
		main._friend_seed = -1
		await main._start_run(true)
		await _wait(1.4)
		await _shot("10_gameplay_" + city)
		# Jump a few roofs with exact holds to show composition mid-route.
		for i in 3:
			var game: Game = main.game
			var next := game._next_roof()
			if next == null:
				break
			var need := game.current_ground.distance_to(next.landing_center)
			game._on_pressed()
			game._hold = game.tuning.charge_time_for_distance(need)
			game._on_released()
			await _wait(1.6)
		await _shot("11_gameplay_" + city + "_route")
		# Gameplay authority (RooftopGeometry) traced over the painted roofs.
		var overlay := LandingOverlay.new()
		overlay.game = main.game
		main.game.world.add_child(overlay)
		await _wait(0.1)
		await _shot("14_landing_overlay_" + city)
		overlay.queue_free()
		if city == "sarajevo":
			main.game.input.pressed.emit()
			await _wait(0.9)
			await _shot("12_charging")
			main.game.input.released.emit()
			await _wait(0.18)
			await _shot("13_airborne")
			await _wait(1.6)
		main.game.abandon_run()
	main._route_id = "endless"
	await main._start_run(true)
	await _wait(0.8)
	_allow_pause = true
	main._open_pause()
	await _wait(0.7)
	await _shot("20_pause")
	main.pause_menu.close_immediately()
	main.game.set_paused(false)
	_allow_pause = false
	main._on_run_ended("fall", {"jumps": 7, "total_jumps": 0, "perfects": 3, "score": 11, "best": 18, "new_record": false, "failure_reason": "too_far", "coins_earned": 9, "seed": 77, "city": "sarajevo"})
	await _wait(0.9)
	await _shot("21_game_over")
	main.game_over.close_immediately()
	main._route_id = "main"
	main._on_run_ended("complete", {"score": 31, "best": 31, "jumps": 12, "perfects": 9, "total_jumps": 12, "new_record": true, "coins_earned": 0})
	await _wait(0.9)
	await _shot("22_route_complete")
	main.completion.close_immediately()
	if main.share_screen.has_method("show_card"):
		main.share_screen.show_card({"score": 23, "best": 23, "route_id": "endless", "seed": 991, "city": "istanbul", "cat": "black", "scarf": "dusk", "jumps": 14, "perfects": 6})
		await _wait(1.2)
		await _shot("23_share")
	print("GALLERY_DONE")
	get_tree().quit(0)


## Debug trace of every landing rectangle exactly as the jump code sees it.
class LandingOverlay:
	extends Node2D
	var game: Game

	func _ready() -> void:
		z_as_relative = false
		z_index = 1600

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for roof: Rooftop in game.rooftops:
			var g := roof.geometry
			var r := g.landing_rect
			var pts := PackedVector2Array()
			for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]:
				pts.append(Iso.project(c, g.elevation))
			draw_polyline(pts, Color(0.1, 1.0, 0.55, 0.95), 2.5, true)
			for i in 4:
				draw_circle(pts[i], 4.0, Color(1.0, 0.2, 0.4))
