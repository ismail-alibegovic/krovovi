extends Node
## Compare the same real Godot frame with three non-gameplay street studies.
const RUN := 3
const SEED := 1729
const Streets = preload("res://tests/visual/e1_streets.gd")
class CaptureMain extends Main:
	# Don't interrupt capture when the review window itself loses desktop focus.
	func _auto_pause() -> void:
		pass

var main: Main
var game: Game
var _checks: Array[String] = []
var hops: Array[float] = []


func _ready() -> void:
	_run.call_deferred()


func frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func send_space(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func save_frame(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	var im := get_viewport().get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if args.size() > 0 else OS.get_user_data_dir()
	im.save_png(folder.path_join(label + ".png"))


func _run() -> void:
	Save.save_path = "user://krovovi_e1_record.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("haptics_on", false)
	Save.set_value("music_on", false)
	Collection.ledger.path = "user://krovovi_e1_record_inventory"
	for marker in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + marker)
	Collection.ledger.read()
	Loc.set_language("en")
	main = CaptureMain.new()
	add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await frames(45)
	main._route_id = "main"
	main.menu.hide()
	print("E1: starting Classic")
	main.menu.release_menu_focus()
	main.hud.endless = false
	main.hud.reset()
	main.hud.show()
	main.hud.set_pause_enabled(true)
	main.backdrop.set_city("sarajevo")
	game = main.game
	game.start_run("main", SEED)
	game.show()
	var houses := {2: Rooftop.SarajevoFacade.BAZAAR, 3: Rooftop.SarajevoFacade.MAHALA,
		4: Rooftop.SarajevoFacade.AVLIJA, 5: Rooftop.SarajevoFacade.DOKSAT,
		6: Rooftop.SarajevoFacade.TOWNHOUSE}
	for i in game.route_manager.roofs.size():
		var roof := game._roof(i)
		var original := game.route_manager.roofs[i]
		if roof.sarajevo_facade != houses.get(i, Rooftop.SarajevoFacade.NONE):
			_checks.append("unexpected facade at %d" % i)
		if roof.geometry != original or roof.def != original.def:
			_checks.append("changed authoritative geometry at %d" % i)
	await frames(26)
	for i in range(1, RUN + 1):
		if game.index != i - 1 or game.state != Game.State.IDLE:
			_checks.append("bad starting index/state at %d" % i)
			break
		print("E1: jumping ", i)
		var distance := game._next_center_distance()
		hops.append(distance)
		var target_charge := game.tuning.charge_time_for_distance(distance)
		send_space(true)
		for _k in 1800:
			if game._hold >= target_charge - 0.5 / 60.0:
				break
			await frames(1)
		send_space(false)
		for _k in 1800:
			if game.state == Game.State.IDLE or not game.is_running():
				break
			await frames(1)
		if game.index != i:
			_checks.append("missed at %d (%s)" % [i, game._failure_reason])
			break

		await frames(8)
	await get_tree().create_timer(0.85).timeout
	print("E1: capture ", game.index)
	get_tree().paused = true
	await save_frame("00-Odobrena-osnova")
	var decor := Streets.new()
	decor.roofs = game.route_manager.roofs
	decor.focus = Iso.unproject(game.world.to_local(Vector2(360, 867)), decor.level)
	game.world.add_child(decor)
	for v in 3:
		decor.variant = v
		decor.queue_redraw()
		await frames(2)
		await save_frame(["A-Kaldrma", "B-Plavi-sat", "C-Kamene-terase"][v])
	print("E1_CLIP: seed=%d rooftops=%d score=%d distance=%.3f..%.3f visible_in=%d visible_out=%d errors=%s" %
		[SEED, game.index, game.score.score, hops.min(), hops.max(),
		 game.stream_visible_insertions, game.stream_visible_removals, str(_checks)])
	var ok := game.index == RUN and _checks.is_empty()
	get_tree().paused = false
	main.queue_free()
	await frames(2)
	get_tree().quit(0 if ok else 1)
