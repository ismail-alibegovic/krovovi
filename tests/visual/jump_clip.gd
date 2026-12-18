extends Node
## Records the start of a Sarajevo Classic run and three uninterrupted jumps in
## the real 450x800 game window, playing like a person: look at the next roof,
## hold, release, watch the landing and the camera.
##
##   Godot --path . --write-movie /abs/clip.avi --fixed-fps 30 res://tests/visual/jump_clip.tscn
##
## Also logs, per frame, the camera and any roof or block that appears, moves
## or changes texture after landing, so a pop can be traced to its cause.

const MAIN_SCENE := preload("res://scenes/main/main.tscn")
var main: Main
var _frame := 0
var _log: Array[String] = []
var _roofs_seen := {}


func _ready() -> void:
	Save.save_path = "user://krovovi_clip.cfg"
	Save.reset_all()
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Save.mark_tutorial_done()
	Collection.ledger.path = "user://clip_inventory"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Collection.ledger.path + slot))
	Collection.ledger.read()
	Loc.set_language("en")
	main = MAIN_SCENE.instantiate() as Main
	add_child(main)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _process(_delta: float) -> void:
	_frame += 1
	if main == null or main.game == null or not main.game.is_running():
		return
	var game: Game = main.game
	for r in game.rooftops:
		var key := r.get_instance_id()
		if not _roofs_seen.has(key):
			_roofs_seen[key] = true
			_log.append("frame %d: roof %s added (art=%s)" % [_frame, r.name, r.call("uses_art") if r.has_method("uses_art") else false])


func _run() -> void:
	await _wait(1.0)
	# Works against the pre-M5.5 build too (Classic was its own button there).
	if main.menu.has_method("select_mode"):
		main.menu.select_mode("endless" if "--endless" in OS.get_cmdline_user_args() else "main")
		main.menu._go_btn.pressed.emit()
	else:
		main.menu._play_btn.pressed.emit()
	await _wait(1.6)
	var game: Game = main.game
	_log.append("frame %d: run started, roofs=%d" % [_frame, game.rooftops.size()])
	if "--overlay" in OS.get_cmdline_user_args():
		var o := Overlay.new()
		o.game = game
		game.world.add_child(o)
	for i in (6 if "--endless" in OS.get_cmdline_user_args() else 3):
		var next := game._next_roof()
		var need := game.current_ground.distance_to(next.landing_center)
		_log.append("frame %d: jump %d distance %.2f" % [_frame, i + 1, need])
		await _wait(1.1)  # the player judges the gap
		if "--overlay" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_user_data_dir().path_join("clip_overlay_%d.png" % (i + 1)))
		game.input.pressed.emit()
		await _wait(game.tuning.charge_time_for_distance(need))
		game.input.released.emit()
		_log.append("frame %d: released" % _frame)
		await _wait(2.0)
	_log.append("frame %d: done" % _frame)
	FileAccess.open("user://jump_clip_log.txt", FileAccess.WRITE).store_string("\n".join(_log) + "\n")
	print("\n".join(_log))
	get_tree().quit()


## Numbered landing rectangles (gameplay authority), for diagnosis runs only.
class Overlay:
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
			draw_string(ThemeDB.fallback_font, Iso.project(g.landing_center, g.elevation), str(g.step_index), HORIZONTAL_ALIGNMENT_CENTER, -1, 34, Color(1, 0.2, 0.4))
