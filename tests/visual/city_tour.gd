extends Node
## City tour: drives the real Main scene through the normal _start_run path with
## real Space-key input and perfect charge timing, for any city and mode.
## Used for visual evidence (screenshots / frame sequences for short clips) and
## for long Endless soaks that watch decoration node counts and rebase.
##
##   godot --fixed-fps 60 --path . --resolution 720x1280 res://tests/visual/city_tour.tscn -- \
##       --city=istanbul --mode=endless --jumps=12 --seed=4242 --out=/abs/dir [--shots=1,3,5] [--frames] [--cat=siamese]
##   godot --headless --fixed-fps 60 --path . res://tests/visual/city_tour.tscn -- --city=paris --jumps=100
##
## Prints one CITY_TOUR {json} line; exit code 0 only when every jump landed and
## the decor stayed bounded. Captures are skipped in headless mode.
class TourMain extends Main:
	func _auto_pause() -> void:
		pass

const MAX_DECOR_NODES := 3
const MAX_TILES := 3800

var main: Main
var game: Game
var city := "sarajevo"
var cat_id := ""
var mode := "endless"
var jumps := 12
var seed_value := 4242
var out := ""
var shots: Array[int] = []
var frames := false
var capture := false
var errors: Array[String] = []
var samples: Array = []
var _frame := 0
var _recording := false


func _ready() -> void:
	# Runs under --fixed-fps: the charge follows engine time only, so jumps
	# do not depend on how long this host takes to draw a frame.
	ChargeTimer.use_wall_clock = false
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"city": city = kv[1]
			"cat": cat_id = kv[1]
			"mode": mode = kv[1]
			"jumps": jumps = int(kv[1])
			"seed": seed_value = int(kv[1])
			"out": out = kv[1]
			"frames": frames = true
			"shots":
				for s in kv[1].split(","):
					shots.append(int(s))
	capture = DisplayServer.get_name() != "headless" and not out.is_empty()
	if capture:
		DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _process(_delta: float) -> void:
	if _recording and capture and frames:
		_frame += 1
		if _frame % 2 == 0:
			_save("frame_%05d" % (_frame / 2))


func _save(tag: String) -> void:
	var im := get_viewport().get_texture().get_image()
	if im == null or im.save_png(out.path_join(tag + ".png")) != OK:
		errors.append("capture " + tag)


func _shot(tag: String) -> void:
	if not capture:
		return
	await RenderingServer.frame_post_draw
	_save(tag)


func _wait_for(condition: Callable, limit: float = 8.0) -> bool:
	var elapsed := 0.0
	while elapsed < limit:
		if condition.call():
			return true
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return bool(condition.call())


func _space(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _decor_nodes() -> int:
	var n := 0
	for child in game.world.get_children():
		if not (child is Rooftop) and child != game.cat and child != game.shadow and child != game.fx:
			n += 1
	return n


func _sample(i: int) -> Dictionary:
	# Falls back to the pre-1.0-finalization field so baselines can be captured
	# from older commits with the same harness.
	var ground: Node2D = game.city_ground() if game.has_method("city_ground") else game.get("_sarajevo_ground")
	if not is_instance_valid(ground):
		ground = null
	var tiles := 0 if ground == null else int(ground.tiles.size())
	return {"jump": i, "score": game.score.score, "roofs": game.rooftops.size(),
		"preview": game._preview_roofs.size(), "retired": game._retired_roofs.size(),
		"retired_visible": game._retired_roofs.filter(func(r: Rooftop) -> bool: return game.camera.roof_intersects_view(r.geometry)).size(),
		"world": game.world.get_child_count(), "decor": _decor_nodes(), "tiles": tiles,
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}


func _run() -> void:
	Save.save_path = "user://city_tour.cfg"
	Save.reset_all()
	Save.mark_tutorial_done()
	Save.set_value("haptics_on", false, false)
	Save.set_value("music_on", false, false)
	Save.set_value("sfx_on", false, false)
	Collection.ledger.path = "user://city_tour_inventory"
	for ending in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + ending)
	Collection.ledger.read()
	var grant := Collection.ledger.state.duplicate(true)
	grant.coins = 5000
	Collection.ledger.commit(grant)
	if not Collection.choose("city", city, true):
		errors.append("cannot select city " + city)
	if not cat_id.is_empty() and not Collection.choose("cat", cat_id, true):
		errors.append("cannot select cat " + cat_id)
	if mode == "bonus":
		Save.submit_run(12, 0, true, "main") # a finished main route unlocks Bonus
	Loc.set_language("en")
	main = TourMain.new()
	add_child(main)
	await get_tree().create_timer(0.3).timeout
	game = main.game
	main._route_id = mode
	seed(seed_value) # Endless draws its course seed from the global RNG
	await main._start_run(true)
	# Classic, Daily, Weekly and friend runs are always Sarajevo; other cities are Endless-only.
	if game.city_id != city:
		errors.append("city mismatch: asked %s, running %s" % [city, game.city_id])
	await get_tree().create_timer(0.5).timeout
	await _shot("00-start")
	_recording = true
	var landed := 0
	var worst := {"decor": 0, "tiles": 0, "world": 0, "retired_visible": 0}
	var first_objects := -1
	for i in range(1, jumps + 1):
		if not await _wait_for(func() -> bool: return game.state == Game.State.IDLE or not game.is_running()):
			errors.append("idle timeout %d" % i)
			break
		if not game.is_running():
			errors.append("run ended before jump %d" % i)
			break
		var charge := game.tuning.charge_time_for_distance(game._next_center_distance())
		_space(true)
		var charged := await _wait_for(func() -> bool: return game._hold >= charge - 0.5 / 60.0)
		_space(false)
		if not charged:
			errors.append("charge timeout %d" % i)
			break
		if not await _wait_for(func() -> bool: return game.index >= i or not game.is_running()) or game.index != i:
			errors.append("miss %d %s" % [i, game._failure_reason])
			break
		landed = i
		var s := _sample(i)
		samples.append(s)
		if first_objects < 0 and i >= 12:
			first_objects = int(s.objects)
		for k in worst.keys():
			worst[k] = maxi(int(worst[k]), int(s[k]))
		if int(s.decor) > MAX_DECOR_NODES:
			errors.append("decor nodes %d at %d" % [s.decor, i])
		if int(s.tiles) > MAX_TILES:
			errors.append("tiles %d at %d" % [s.tiles, i])
		if i in shots:
			await get_tree().create_timer(0.55).timeout
			await _shot("%03d-landed" % i)
		if mode != "endless" and game._at_route_end():
			break
	_recording = false
	await get_tree().create_timer(0.3).timeout
	var last: Dictionary = samples.back() if not samples.is_empty() else {}
	var growth := int(last.get("objects", 0)) - first_objects if first_objects >= 0 else 0
	print("CITY_TOUR ", JSON.stringify({"city": game.city_id, "mode": mode, "seed": seed_value, "landed": landed,
		"score": game.score.score, "worst": worst, "object_growth_after_12": growth,
		"horizon": main.city_horizon_visible() if main.has_method("city_horizon_visible") else main.sarajevo_horizon.visible, "sky_fade": main.backdrop.is_sky_fade_enabled(),
		"error": errors}))
	TestExit.quit(self, 0 if errors.is_empty() and landed > 0 else 1)
