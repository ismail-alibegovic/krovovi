extends Node
## Every cat through real jumps: a Perfect, a normal landing and a miss, with
## the real Game state machine at 60 Hz. Checks that each coat shows painted
## key poses for every phase (charge, push-off, flight, pre-landing, landing,
## fall) and that the coat changes nothing in play: the cat's path, outcomes
## and score are identical for all six.

var _failures := 0
var _checks := 0
var game: Game
const STEP := 1.0 / 60.0
const NEEDED := ["idle", "charge", "takeoff", "airborne", "descend", "land", "perfect", "fall"]


func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		if _failures <= 12:
			push_error(label)


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tick(trace: PackedStringArray, poses: Dictionary) -> void:
	game._process(STEP)
	# The loop is synchronous, so the cat's own animation clock is advanced
	# here too (it only affects drawing, never the jump).
	game.cat._process(STEP)
	var pose := game.cat.sprite_pose()
	poses[pose] = true
	trace.append("%s|%d|%.2f,%.2f" % [pose, game.cat.state, game.cat.position.x, game.cat.position.y])


func _settle(trace: PackedStringArray, poses: Dictionary) -> void:
	for _i in 200:
		if game.state == Game.State.IDLE or not game.is_running():
			break
		_tick(trace, poses)
	# Let the landing pose play out into idle.
	for _i in 30:
		if not game.is_running():
			break
		_tick(trace, poses)


func _jump(offset: float, trace: PackedStringArray, poses: Dictionary) -> void:
	var expected := game.tuning.charge_time_for_distance(game._next_center_distance() + offset)
	key(true)
	for _i in 120:
		_tick(trace, poses)
		if game._hold >= expected - 0.5 * STEP:
			break
	key(false)
	_tick(trace, poses)
	_settle(trace, poses)


func _run() -> void:
	Collection.ledger.path = "user://test_cat_collection.cfg"
	for slot in [".0", ".1"]:
		DirAccess.remove_absolute(Collection.ledger.path + slot)
	Collection.ledger.read()
	Save.save_path = "user://test_cat_integration.cfg"
	Save.reset_all()
	Save.set_value("music_on", false)
	Save.set_value("sfx_on", false)
	Save.set_value("haptics_on", false)
	game = preload("res://scenes/gameplay/game.tscn").instantiate() as Game
	add_child(game)
	for _i in 2:
		await get_tree().process_frame
	game.set_process(false)
	var reference := ""
	var reference_cat := ""
	for cat_id: String in CollectionCatalog.CATS:
		game.start_run("main", 0)
		game.set_view_size(Vector2(720, 1280))
		game.cat.set_costume(cat_id, "dusk")
		var trace := PackedStringArray()
		var poses := {}
		for _i in 20:
			_tick(trace, poses)
		_jump(0.0, trace, poses)          # Perfect
		_jump(-0.75, trace, poses)        # normal landing, off centre
		var landed := game.index
		var result: Array = []
		var on_end := func(kind: String, summary: Dictionary): result.append([kind, summary])
		game.run_ended.connect(on_end)
		key(true)                         # a tap: far too short
		_tick(trace, poses)
		_tick(trace, poses)
		key(false)
		for _i in 150:
			if not result.is_empty():
				break
			_tick(trace, poses)
		game.run_ended.disconnect(on_end)
		check(landed == 2, "%s lands the Perfect and the normal jump (index %d)" % [cat_id, landed])
		check(result.size() == 1 and result[0][0] == "fall" and result[0][1]["failure_reason"] == "too_short", "%s misses the short tap" % cat_id)
		check(game.cat.has_painted_art(), "%s draws painted art" % cat_id)
		var frames: Dictionary = CatArt.CATS[cat_id].frames
		for pose: String in NEEDED:
			check(poses.has(pose), "%s shows the %s key pose in play" % [cat_id, pose])
		for pose: String in poses:
			check(frames.has(pose) and load(str(frames[pose].path)) is Texture2D, "%s has art for %s" % [cat_id, pose])
		var fingerprint := "%s#%d#%d" % ["\n".join(trace), game.score.score, game.index]
		if reference.is_empty():
			reference = fingerprint
			reference_cat = cat_id
		else:
			check(fingerprint == reference, "%s plays exactly like %s (%d vs %d frames)" % [cat_id, reference_cat, trace.size(), reference.count("\n") + 1])
		print("CAT %s frames=%d poses=%s score=%d" % [cat_id, trace.size(), ",".join(PackedStringArray(poses.keys())), game.score.score])
		game.stop_run()
	game.queue_free()
	for _i in 2:
		await get_tree().process_frame
	print("CAT_INTEGRATION: %d checks, %d failed" % [_checks, _failures])
	TestExit.quit(self, 0 if _failures == 0 else 1)
