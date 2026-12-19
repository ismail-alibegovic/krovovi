extends Node
## Drives the original input path with and without the decorative layer.
class CaptureMain extends Main:
	func _auto_pause() -> void:
		pass

const SEED := 1729
var game: Game
var main: Main
var result: Array = []
var errors: Array[String] = []
var save_folder := ""
var capture := false


func _ready() -> void:
	# Runs under --fixed-fps: the charge follows engine time only, so jumps
	# do not depend on how long this host takes to draw a frame.
	ChargeTimer.use_wall_clock = false
	_run.call_deferred()


func _wait_for(condition: Callable, duration: float = 6) -> bool:
	var elapsed := 0.0
	while elapsed < duration:
		if condition.call():
			return true
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return bool(condition.call())


func _button(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _shot(tag: String) -> void:
	if not capture:
		return
	RenderingServer.force_draw()
	var im := get_viewport().get_texture().get_image()
	if not is_instance_valid(im) or im.save_png(save_folder.path_join(tag+".png")) != OK:
		errors.append("screenshot " + tag)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	capture = DisplayServer.get_name() != "headless"
	save_folder = args[0] if args.size()>0 else OS.get_user_data_dir()
	var polish := not args.has("baseline")
	Save.save_path = "user://sarajevo_finish_test.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("haptics_on",false)
	Save.set_value("music_on",false)
	Collection.ledger.path = "user://sarajevo_finish_test_inventory"
	for ending in [".0",".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + ending)
	Collection.ledger.read()
	main = CaptureMain.new()
	add_child(main)
	await get_tree().create_timer(.20).timeout
	game = main.game
	game.city_decor_enabled = polish
	main._route_id = "main"
	main.menu.hide()
	main.menu.release_menu_focus()
	main.hud.endless = false
	main.hud.reset()
	main.hud.show()
	main.hud.set_pause_enabled(true)
	main.backdrop.set_city("sarajevo")
	game.start_run("main",SEED,1797558000)
	main._sync_city_horizon()
	var geometry_before: Array = []
	for r in game.route_manager.roofs:
		geometry_before.append([r.center.x,r.center.y,r.elevation,r.landing_rect.position.x,r.landing_rect.position.y,r.landing_rect.size.x,r.landing_rect.size.y])
	if (game.city_ground() != null) != polish:
		errors.append("wrong decor state")
	elif not is_instance_valid(main.sarajevo_horizon) or main.sarajevo_horizon.get_parent() != main.backdrop:
		errors.append("horizon missing from backdrop")
	elif main.sarajevo_horizon.original != main.backdrop:
		errors.append("horizon not bound to backdrop")
	elif main.sarajevo_horizon.visible != polish:
		errors.append("wrong horizon state")
	elif main.backdrop.is_sky_fade_enabled() != polish:
		errors.append("wrong backdrop fade state")
	elif (main.backdrop.material != null) != polish:
		errors.append("wrong backdrop material state")
	else:
		await get_tree().create_timer(.45).timeout
		_shot("00-ready")
		for i in range(1,game.route_manager.roofs.size()):
			if not await _wait_for(func() -> bool: return game.state == Game.State.IDLE):
				errors.append("idle timeout %d" % i)
				break
			var charge := game.tuning.charge_time_for_distance(game._next_center_distance())
			_button(true)
			var charged := await _wait_for(func() -> bool: return game._hold >= charge - .5/60.0)
			_button(false)
			if not charged:
				errors.append("charge timeout %d" % i)
				break
			if i == 3 and capture:
				await get_tree().create_timer(.23).timeout
				_shot("03-airborne")
			if not await _wait_for(func() -> bool: return game.index >= i or not game.is_running()) or game.index != i:
				errors.append("miss %d %s" % [i,game._failure_reason])
				break
			result.append([i,game.score.score])
			if i in [1,3,5,8,11] and capture:
				await get_tree().create_timer(.62).timeout
				_shot("%02d-landed" % i)
		var after: Array = []
		for r in game.route_manager.roofs:
			after.append([r.center.x,r.center.y,r.elevation,r.landing_rect.position.x,r.landing_rect.position.y,r.landing_rect.size.x,r.landing_rect.size.y])
		if geometry_before != after:
			errors.append("authoritative geometry changed")
	print("FINISH_REVIEW ",JSON.stringify({"polish":polish,"horizon":main.sarajevo_horizon.visible,"landed":result,"geometry":geometry_before,"error":errors}))
	TestExit.quit(self, 0 if errors.is_empty() and result.size()==12 else 1)
